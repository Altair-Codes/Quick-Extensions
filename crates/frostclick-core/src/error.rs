use serde::{Deserialize, Serialize};
use thiserror::Error;

/// Unified machine-readable error codes shared across Rust and Swift.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "SCREAMING_SNAKE_CASE")]
pub enum ErrorCode {
    NoTarget,
    OutOfScope,
    PermissionDenied,
    StaleBookmark,
    AppMissing,
    ReadOnly,
    NameConflict,
    DiskFull,
    StaleRequest,
    UnsupportedContext,
    InvalidName,
    SymlinkEscape,
    InvalidInput,
    CorruptConfig,
    UnsupportedSchemaVersion,
    VolumeOffline,
    IoError,
}

impl ErrorCode {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::NoTarget => "NO_TARGET",
            Self::OutOfScope => "OUT_OF_SCOPE",
            Self::PermissionDenied => "PERMISSION_DENIED",
            Self::StaleBookmark => "STALE_BOOKMARK",
            Self::AppMissing => "APP_MISSING",
            Self::ReadOnly => "READ_ONLY",
            Self::NameConflict => "NAME_CONFLICT",
            Self::DiskFull => "DISK_FULL",
            Self::StaleRequest => "STALE_REQUEST",
            Self::UnsupportedContext => "UNSUPPORTED_CONTEXT",
            Self::InvalidName => "INVALID_NAME",
            Self::SymlinkEscape => "SYMLINK_ESCAPE",
            Self::InvalidInput => "INVALID_INPUT",
            Self::CorruptConfig => "CORRUPT_CONFIG",
            Self::UnsupportedSchemaVersion => "UNSUPPORTED_SCHEMA_VERSION",
            Self::VolumeOffline => "VOLUME_OFFLINE",
            Self::IoError => "IO_ERROR",
        }
    }

    pub fn messages(self) -> (&'static str, &'static str, &'static str, &'static str) {
        match self {
            Self::NoTarget => (
                "未找到可操作的目标位置。",
                "请在 Finder 已授权目录内重试，或在菜单栏中手动选择目标。",
                "No target item or directory was found.",
                "Retry inside an authorized Finder folder or choose a target from the menu bar.",
            ),
            Self::OutOfScope => (
                "目标不在已授权的目录范围内。",
                "请在「通用与权限」中将该目录或其上层目录加入授权范围。",
                "The target is outside the authorized directory scope.",
                "Authorize this directory or a parent folder in General & Permissions.",
            ),
            Self::PermissionDenied => (
                "没有足够的权限访问或写入该位置。",
                "请检查目录权限，或重新授权该目录。",
                "Permission denied while accessing or writing to this location.",
                "Check directory permissions or re-authorize the folder.",
            ),
            Self::StaleBookmark => (
                "目录或应用的访问书签已失效。",
                "请重新选择该目录或应用以刷新系统授权书签。",
                "The security-scoped bookmark for this folder or app is stale.",
                "Re-select the folder or app to refresh its system bookmark.",
            ),
            Self::AppMissing => (
                "目标应用未安装或已移动。",
                "请在「快速打开」中重新选择该 .app。",
                "The configured application is missing or moved.",
                "Re-select the .app bundle in Quick Open.",
            ),
            Self::ReadOnly => (
                "该位置只读，无法创建或修改文件。",
                "请选择其他可写目录。",
                "This location is read-only and cannot be modified.",
                "Choose another writable directory.",
            ),
            Self::NameConflict => (
                "文件名冲突次数过多，未能自动分配可用名称。",
                "请清理重名文件或修改模板默认文件名后重试。",
                "Too many filename conflicts occurred while allocating a unique name.",
                "Clean up conflicting files or change the template filename.",
            ),
            Self::DiskFull => (
                "磁盘空间不足，无法写入文件。",
                "请释放磁盘空间后重试。",
                "Insufficient disk space to write the file.",
                "Free up disk space and retry.",
            ),
            Self::StaleRequest => (
                "操作请求已过期、已执行或配置版本已更新。",
                "请在 Finder 中重新打开右键菜单并重试。",
                "The action request expired, was already processed, or the config changed.",
                "Re-open the context menu in Finder and try again.",
            ),
            Self::UnsupportedContext => (
                "当前选中场景不支持该操作。",
                "请切换到合适的目录或文件选择后重试。",
                "This action is not supported for the current Finder selection context.",
                "Retry with a compatible folder or file selection.",
            ),
            Self::InvalidName => (
                "文件名包含非法字符或格式无效。",
                "请避免空名称、斜杠、冒号、NUL 字符及 . / ..。",
                "The filename is empty or contains disallowed characters.",
                "Avoid empty names, path separators, colons, NUL bytes, and . / ..",
            ),
            Self::SymlinkEscape => (
                "检测到符号链接越界，已阻止不安全写入。",
                "请直接在真实目标目录内操作，不要通过逃逸符号链接写入。",
                "A symbolic link escapes the authorized directory; operation blocked.",
                "Operate directly on a real folder without escaping symlinks.",
            ),
            Self::InvalidInput => (
                "输入参数或 UTF-8 数据无效。",
                "请检查请求数据结构后重试。",
                "Invalid input payload or malformed UTF-8 data.",
                "Verify the payload structure and retry.",
            ),
            Self::CorruptConfig => (
                "配置文件已损坏，已阻止覆盖写入。",
                "请修复或重置配置文件，不会自动删除用户数据。",
                "The configuration snapshot is corrupted; write operations are blocked.",
                "Repair or reset the configuration file. User files remain untouched.",
            ),
            Self::UnsupportedSchemaVersion => (
                "配置版本高于当前应用支持的版本。",
                "请升级快捷扩展（QuickExtensions），当前不会覆盖或降级你的配置。",
                "The configuration schema version is newer than this build supports.",
                "Update QuickExtensions. Your newer configuration has not been overwritten.",
            ),
            Self::VolumeOffline => (
                "目标卷当前未连接或不可达。",
                "请重新挂载外置盘或连接网络卷后重试。",
                "The target volume is currently offline or unreachable.",
                "Reconnect the external drive or network share and retry.",
            ),
            Self::IoError => (
                "执行文件操作时发生系统 I/O 错误。",
                "请检查目标状态并重试。",
                "A system I/O error occurred during the operation.",
                "Check the target location and try again.",
            ),
        }
    }
}

/// Structured error returned by core, fs, and FFI layers.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Error)]
#[serde(rename_all = "camelCase")]
#[error("{code:?}: {message_zh}")]
pub struct FrostClickError {
    pub code: ErrorCode,
    pub message_zh: &'static str,
    pub recovery_zh: &'static str,
    pub message_en: &'static str,
    pub recovery_en: &'static str,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub detail: Option<String>,
}

impl FrostClickError {
    pub fn new(code: ErrorCode) -> Self {
        let (message_zh, recovery_zh, message_en, recovery_en) = code.messages();
        Self {
            code,
            message_zh,
            recovery_zh,
            message_en,
            recovery_en,
            detail: None,
        }
    }

    pub fn with_detail(code: ErrorCode, detail: impl Into<String>) -> Self {
        let mut err = Self::new(code);
        err.detail = Some(detail.into());
        err
    }
}
