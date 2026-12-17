use std::ffi::CString;
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd, RawFd};
use std::path::Path;

use frostclick_core::{ErrorCode, FrostClickError};

/// Validates that `dir_fd` is an open directory descriptor (borrowed; never closed).
pub fn ensure_directory_fd(dir_fd: RawFd) -> Result<(), FrostClickError> {
    if dir_fd < 0 {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidInput,
            "negative directory fd",
        ));
    }
    let mut stat_buf: libc::stat = unsafe { std::mem::zeroed() };
    let rc = unsafe { libc::fstat(dir_fd, &mut stat_buf) };
    if rc != 0 {
        return Err(map_os_error(std::io::Error::last_os_error()));
    }
    if (stat_buf.st_mode & libc::S_IFMT) != libc::S_IFDIR {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidInput,
            "fd does not refer to a directory",
        ));
    }
    Ok(())
}

/// Traverses a relative subpath step-by-step from `root_fd` using `O_DIRECTORY | O_NOFOLLOW`.
/// Rejects absolute paths, `.`, `..`, empty components, and any symlink along the path.
pub fn open_subpath_nofollow(root_fd: RawFd, rel_path: &Path) -> Result<OwnedFd, FrostClickError> {
    ensure_directory_fd(root_fd)?;

    if rel_path.is_absolute() {
        return Err(FrostClickError::with_detail(
            ErrorCode::OutOfScope,
            "subpath must be relative to authorized root",
        ));
    }

    let dup_fd = unsafe { libc::fcntl(root_fd, libc::F_DUPFD_CLOEXEC, 0) };
    if dup_fd < 0 {
        return Err(map_os_error(std::io::Error::last_os_error()));
    }
    let mut current = unsafe { OwnedFd::from_raw_fd(dup_fd) };

    for component in rel_path.components() {
        match component {
            std::path::Component::CurDir => continue,
            std::path::Component::Normal(part) => {
                let s = part.to_str().ok_or_else(|| {
                    FrostClickError::with_detail(ErrorCode::InvalidName, "non-UTF-8 path component")
                })?;
                if s.is_empty() || s.contains('\0') {
                    return Err(FrostClickError::new(ErrorCode::InvalidName));
                }
                let c_seg =
                    CString::new(s).map_err(|_| FrostClickError::new(ErrorCode::InvalidName))?;
                let next_fd = unsafe {
                    libc::openat(
                        current.as_raw_fd(),
                        c_seg.as_ptr(),
                        libc::O_RDONLY | libc::O_DIRECTORY | libc::O_NOFOLLOW | libc::O_CLOEXEC,
                    )
                };
                if next_fd < 0 {
                    let os_err = std::io::Error::last_os_error();
                    if os_err.raw_os_error() == Some(libc::ENOTDIR) {
                        let mut st: libc::stat = unsafe { std::mem::zeroed() };
                        let st_rc = unsafe {
                            libc::fstatat(
                                current.as_raw_fd(),
                                c_seg.as_ptr(),
                                &mut st,
                                libc::AT_SYMLINK_NOFOLLOW,
                            )
                        };
                        if st_rc == 0 && (st.st_mode & libc::S_IFMT) == libc::S_IFLNK {
                            return Err(FrostClickError::with_detail(
                                ErrorCode::SymlinkEscape,
                                "symlink component blocked by O_NOFOLLOW",
                            ));
                        }
                    }
                    return Err(map_os_error(os_err));
                }
                current = unsafe { OwnedFd::from_raw_fd(next_fd) };
            }
            std::path::Component::ParentDir
            | std::path::Component::RootDir
            | std::path::Component::Prefix(_) => {
                return Err(FrostClickError::with_detail(
                    ErrorCode::OutOfScope,
                    "parent or root component disallowed",
                ));
            }
        }
    }

    Ok(current)
}

pub fn map_os_error(err: std::io::Error) -> FrostClickError {
    match err.raw_os_error() {
        Some(libc::ELOOP) => {
            FrostClickError::with_detail(ErrorCode::SymlinkEscape, err.to_string())
        }
        Some(libc::EROFS) => FrostClickError::with_detail(ErrorCode::ReadOnly, err.to_string()),
        Some(libc::EACCES) | Some(libc::EPERM) => {
            FrostClickError::with_detail(ErrorCode::PermissionDenied, err.to_string())
        }
        Some(libc::ENOSPC) | Some(libc::EDQUOT) => {
            FrostClickError::with_detail(ErrorCode::DiskFull, err.to_string())
        }
        Some(libc::EEXIST) => {
            FrostClickError::with_detail(ErrorCode::NameConflict, err.to_string())
        }
        Some(libc::ENOENT) | Some(libc::ENOTDIR) => {
            FrostClickError::with_detail(ErrorCode::NoTarget, err.to_string())
        }
        Some(libc::ENXIO) | Some(libc::ENOTCONN) | Some(libc::EHOSTDOWN) => {
            FrostClickError::with_detail(ErrorCode::VolumeOffline, err.to_string())
        }
        _ => FrostClickError::with_detail(ErrorCode::IoError, err.to_string()),
    }
}
