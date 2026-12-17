use crate::error::{ErrorCode, FrostClickError};

/// Maximum UTF-8 byte length of a single macOS filename component.
pub const MAX_FILENAME_BYTES: usize = 255;

/// Validates a single filename segment (`stem` or `suffix`) and constructs candidate filenames.
pub fn validate_segment(segment: &str, allow_empty: bool) -> Result<(), FrostClickError> {
    if segment.is_empty() {
        if allow_empty {
            return Ok(());
        }
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidName,
            "filename segment is empty",
        ));
    }

    if segment == "." || segment == ".." {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidName,
            "dot segments are forbidden",
        ));
    }

    if segment
        .chars()
        .any(|c| c == '\0' || c == '/' || c == '\\' || c == ':' || c.is_control())
    {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidName,
            "filename contains disallowed control or separator character",
        ));
    }

    Ok(())
}

/// Validates template `stem` and `suffix` before formatting any filename.
pub fn validate_template_parts(stem: &str, suffix: &str) -> Result<(), FrostClickError> {
    validate_segment(stem, false)?;
    let normalized_suffix = suffix.strip_prefix('.').unwrap_or(suffix);
    validate_segment(normalized_suffix, true)?;
    if normalized_suffix.contains('.') {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidName,
            "suffix must not contain extra dots",
        ));
    }
    let first = format_candidate_name(stem, normalized_suffix, 1)?;
    validate_single_filename(&first)
}

/// Validates a complete single filename (never a path).
pub fn validate_single_filename(name: &str) -> Result<(), FrostClickError> {
    validate_segment(name, false)?;
    if name.trim().is_empty() {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidName,
            "filename cannot be whitespace only",
        ));
    }
    if name.len() > MAX_FILENAME_BYTES {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidName,
            "filename exceeds 255 UTF-8 bytes",
        ));
    }
    Ok(())
}

/// Produces the `attempt`-th candidate filename (`attempt == 1` -> `<stem>.<suffix>`,
/// `attempt == 2` -> `<stem> 2.<suffix>`, etc.).
pub fn format_candidate_name(
    stem: &str,
    suffix: &str,
    attempt: u32,
) -> Result<String, FrostClickError> {
    if attempt == 0 {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidInput,
            "attempt index starts at 1",
        ));
    }
    validate_segment(stem, false)?;
    let clean_suffix = suffix.strip_prefix('.').unwrap_or(suffix);
    validate_segment(clean_suffix, true)?;

    let base = if attempt == 1 {
        stem.to_string()
    } else {
        format!("{stem} {attempt}")
    };

    let full = if clean_suffix.is_empty() {
        base
    } else {
        format!("{base}.{clean_suffix}")
    };

    validate_single_filename(&full)?;
    Ok(full)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sequence_matches_plan_examples() {
        assert_eq!(
            format_candidate_name("未命名", "md", 1).unwrap(),
            "未命名.md"
        );
        assert_eq!(
            format_candidate_name("未命名", "md", 2).unwrap(),
            "未命名 2.md"
        );
        assert_eq!(
            format_candidate_name("未命名", "md", 3).unwrap(),
            "未命名 3.md"
        );
        assert_eq!(format_candidate_name("README", "", 1).unwrap(), "README");
        assert_eq!(format_candidate_name("README", "", 2).unwrap(), "README 2");
    }

    #[test]
    fn rejects_unsafe_names() {
        for bad in ["", ".", "..", "a/b", "a\\b", "a:b", "a\0b", "a\nb"] {
            assert!(
                validate_single_filename(bad).is_err(),
                "expected error for {bad:?}"
            );
        }
        assert!(validate_template_parts("", "md").is_err());
        assert!(validate_template_parts("..", "md").is_err());
        assert!(validate_template_parts("note", "md/txt").is_err());
    }

    #[test]
    fn accepts_unicode_quotes_spaces_and_combining_marks() {
        let name = format_candidate_name("项目 '笔记' 🚀 e\u{0301}", "md", 1).unwrap();
        assert_eq!(name, "项目 '笔记' 🚀 e\u{0301}.md");
    }
}
