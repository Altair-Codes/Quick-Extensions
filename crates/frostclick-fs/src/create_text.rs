use std::ffi::CString;
use std::fs::File;
use std::io::Write;
use std::os::fd::{FromRawFd, OwnedFd, RawFd};

use frostclick_core::{
    format_candidate_name, validate_template_parts, CreatedFile, ErrorCode, FrostClickError,
    TemplateDef,
};

use crate::safe_path::{ensure_directory_fd, map_os_error};

pub const DEFAULT_MAX_CREATE_ATTEMPTS: u32 = 1000;

/// Exclusively creates a UTF-8 text file inside the borrowed `dir_fd` using
/// `openat(..., O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o644)`.
///
/// Never closes `dir_fd`. Cleans up only if the failed file still matches `(st_dev, st_ino)`.
pub fn create_text_in_dir_fd(
    dir_fd: RawFd,
    template: &TemplateDef,
    max_attempts: u32,
) -> Result<CreatedFile, FrostClickError> {
    create_text_in_dir_fd_with_writer(dir_fd, template, max_attempts, |file, bytes| {
        file.write_all(bytes).map_err(map_os_error)?;
        file.sync_data().map_err(map_os_error)?;
        Ok(())
    })
}

pub(crate) fn create_text_in_dir_fd_with_writer<F>(
    dir_fd: RawFd,
    template: &TemplateDef,
    max_attempts: u32,
    mut writer: F,
) -> Result<CreatedFile, FrostClickError>
where
    F: FnMut(&mut File, &[u8]) -> Result<(), FrostClickError>,
{
    ensure_directory_fd(dir_fd)?;
    validate_template_parts(&template.stem, &template.suffix)?;

    let attempts = if max_attempts == 0 {
        DEFAULT_MAX_CREATE_ATTEMPTS
    } else {
        max_attempts
    };

    for attempt in 1..=attempts {
        let candidate = format_candidate_name(&template.stem, &template.suffix, attempt)?;
        let c_name = CString::new(candidate.as_str())
            .map_err(|_| FrostClickError::new(ErrorCode::InvalidName))?;

        let raw_file_fd = unsafe {
            libc::openat(
                dir_fd,
                c_name.as_ptr(),
                libc::O_WRONLY | libc::O_CREAT | libc::O_EXCL | libc::O_NOFOLLOW | libc::O_CLOEXEC,
                0o644,
            )
        };

        if raw_file_fd < 0 {
            let os_err = std::io::Error::last_os_error();
            match os_err.raw_os_error() {
                Some(libc::EEXIST) => {
                    // Check if a symlink sits at `c_name` (openat with O_CREAT|O_EXCL returns EEXIST for symlinks too).
                    // Either way, increment attempt so existing files/symlinks are never touched or followed.
                    continue;
                }
                _ => return Err(map_os_error(os_err)),
            }
        }

        let owned_fd = unsafe { OwnedFd::from_raw_fd(raw_file_fd) };
        let created_identity = fstat_identity(raw_file_fd)?;
        let mut file = File::from(owned_fd);
        let payload = template.body.as_bytes();

        if let Err(write_err) = writer(&mut file, payload) {
            drop(file);
            cleanup_if_same_identity(dir_fd, &c_name, created_identity);
            return Err(write_err);
        }

        return Ok(CreatedFile {
            filename: candidate,
            bytes_written: payload.len(),
            reveal_in_finder: template.reveal_in_finder,
        });
    }

    Err(FrostClickError::with_detail(
        ErrorCode::NameConflict,
        format!("exhausted {attempts} attempts"),
    ))
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
struct FileIdentity {
    dev: libc::dev_t,
    ino: libc::ino_t,
}

fn fstat_identity(fd: RawFd) -> Result<FileIdentity, FrostClickError> {
    let mut stat_buf: libc::stat = unsafe { std::mem::zeroed() };
    let rc = unsafe { libc::fstat(fd, &mut stat_buf) };
    if rc != 0 {
        return Err(map_os_error(std::io::Error::last_os_error()));
    }
    Ok(FileIdentity {
        dev: stat_buf.st_dev,
        ino: stat_buf.st_ino,
    })
}

fn cleanup_if_same_identity(dir_fd: RawFd, c_name: &CString, expected: FileIdentity) {
    let mut current: libc::stat = unsafe { std::mem::zeroed() };
    let rc = unsafe {
        libc::fstatat(
            dir_fd,
            c_name.as_ptr(),
            &mut current,
            libc::AT_SYMLINK_NOFOLLOW,
        )
    };
    if rc != 0 {
        return;
    }
    if current.st_dev == expected.dev && current.st_ino == expected.ino {
        unsafe {
            libc::unlinkat(dir_fd, c_name.as_ptr(), 0);
        }
    }
}
