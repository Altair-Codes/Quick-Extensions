pub mod create_text;
pub mod safe_path;

pub use create_text::{create_text_in_dir_fd, DEFAULT_MAX_CREATE_ATTEMPTS};
pub use safe_path::{ensure_directory_fd, open_subpath_nofollow};

#[cfg(test)]
mod tests {
    use std::collections::HashSet;
    use std::ffi::CString;
    use std::fs::{self, Permissions};
    use std::os::fd::AsRawFd;
    use std::os::unix::fs::{symlink, PermissionsExt};
    use std::path::Path;
    use std::sync::{Arc, Barrier};
    use std::thread;

    use frostclick_core::{ErrorCode, FrostClickError, TemplateDef};
    use tempfile::TempDir;

    use super::*;
    use crate::create_text::create_text_in_dir_fd_with_writer;

    fn md_template(stem: &str, body: &str) -> TemplateDef {
        TemplateDef {
            id: "md".into(),
            label: Some("Markdown".into()),
            stem: stem.into(),
            suffix: "md".into(),
            body: body.into(),
            reveal_in_finder: true,
        }
    }

    #[test]
    fn concurrent_20_creates_never_overwrite_and_keep_sentinel_intact() {
        let dir = TempDir::new().unwrap();
        let sentinel_path = dir.path().join("未命名.md");
        let sentinel_bytes = b"ORIGINAL_SENTINEL_DO_NOT_OVERWRITE\n";
        fs::write(&sentinel_path, sentinel_bytes).unwrap();

        let dir_file = fs::File::open(dir.path()).unwrap();
        let dir_fd = dir_file.as_raw_fd();
        let barrier = Arc::new(Barrier::new(20));

        let mut handles = Vec::new();
        for idx in 0..20 {
            let b = Arc::clone(&barrier);
            handles.push(thread::spawn(move || {
                b.wait();
                let tpl = md_template("未命名", &format!("note-{idx}\n"));
                create_text_in_dir_fd(dir_fd, &tpl, 200).unwrap()
            }));
        }

        let mut names = HashSet::new();
        for h in handles {
            let created = h.join().unwrap();
            names.insert(created.filename);
        }

        assert_eq!(names.len(), 20);
        assert!(!names.contains("未命名.md"));
        assert_eq!(fs::read(&sentinel_path).unwrap(), sentinel_bytes);
        // Verify dir_fd was NOT closed by Rust.
        assert!(ensure_directory_fd(dir_fd).is_ok());
    }

    #[test]
    fn handles_spaces_quotes_chinese_emoji_and_combining_chars() {
        let dir = TempDir::new().unwrap();
        let dir_file = fs::File::open(dir.path()).unwrap();
        let tpl = TemplateDef {
            id: "custom".into(),
            label: None,
            stem: "我的 \"笔记\" 'A' 🧊 e\u{0301}".into(),
            suffix: "md".into(),
            body: "# 快捷扩展\n".into(),
            reveal_in_finder: true,
        };
        let created = create_text_in_dir_fd(dir_file.as_raw_fd(), &tpl, 10).unwrap();
        assert_eq!(created.filename, "我的 \"笔记\" 'A' 🧊 e\u{0301}.md");
        assert_eq!(
            fs::read_to_string(dir.path().join(&created.filename)).unwrap(),
            "# 快捷扩展\n"
        );
    }

    #[test]
    fn rejects_invalid_names_and_keeps_symlinks_untouched() {
        let outer = TempDir::new().unwrap();
        let inner = TempDir::new().unwrap();
        let outside_target = outer.path().join("outside.txt");
        fs::write(&outside_target, b"PROTECTED").unwrap();

        // Pre-existing symlink and dangling symlink at target name
        symlink(&outside_target, inner.path().join("未命名.md")).unwrap();
        symlink(
            outer.path().join("nonexistent.txt"),
            inner.path().join("未命名 2.md"),
        )
        .unwrap();

        let dir_file = fs::File::open(inner.path()).unwrap();
        let created =
            create_text_in_dir_fd(dir_file.as_raw_fd(), &md_template("未命名", "safe"), 10)
                .unwrap();

        assert_eq!(created.filename, "未命名 3.md");
        assert_eq!(fs::read(&outside_target).unwrap(), b"PROTECTED");

        // Subpath symlink escape check
        symlink(outer.path(), inner.path().join("escape")).unwrap();
        let err = open_subpath_nofollow(dir_file.as_raw_fd(), Path::new("escape")).unwrap_err();
        assert_eq!(err.code, ErrorCode::SymlinkEscape);

        let dotdot_err =
            open_subpath_nofollow(dir_file.as_raw_fd(), Path::new("../outer")).unwrap_err();
        assert_eq!(dotdot_err.code, ErrorCode::OutOfScope);
    }

    #[test]
    fn readonly_directory_returns_permission_denied() {
        let dir = TempDir::new().unwrap();
        let sub = dir.path().join("ro");
        fs::create_dir(&sub).unwrap();
        fs::set_permissions(&sub, Permissions::from_mode(0o555)).unwrap();

        let dir_file = fs::File::open(&sub).unwrap();
        let res = create_text_in_dir_fd(dir_file.as_raw_fd(), &md_template("note", "hi"), 10);

        fs::set_permissions(&sub, Permissions::from_mode(0o755)).unwrap();
        let err = res.unwrap_err();
        assert_eq!(err.code, ErrorCode::PermissionDenied);
    }

    #[test]
    fn cleans_up_partial_file_on_write_failure_only_if_same_inode() {
        let dir = TempDir::new().unwrap();
        let dir_file = fs::File::open(dir.path()).unwrap();
        let tpl = md_template("fail", "content");

        // Case 1: write fails -> same inode is cleaned up
        let err = create_text_in_dir_fd_with_writer(dir_file.as_raw_fd(), &tpl, 10, |_, _| {
            Err(FrostClickError::new(ErrorCode::DiskFull))
        })
        .unwrap_err();
        assert_eq!(err.code, ErrorCode::DiskFull);
        assert!(!dir.path().join("fail.md").exists());

        // Case 2: file swapped during write failure -> replacement must NOT be deleted
        let path = dir.path().join("fail.md");
        let err2 = create_text_in_dir_fd_with_writer(dir_file.as_raw_fd(), &tpl, 10, |_file, _| {
            let c_name = CString::new("fail.md").unwrap();
            unsafe {
                libc::unlinkat(dir_file.as_raw_fd(), c_name.as_ptr(), 0);
            }
            fs::write(&path, b"REPLACEMENT_BY_USER").unwrap();
            Err(FrostClickError::new(ErrorCode::IoError))
        })
        .unwrap_err();
        assert_eq!(err2.code, ErrorCode::IoError);
        assert_eq!(fs::read(&path).unwrap(), b"REPLACEMENT_BY_USER");
    }
}
