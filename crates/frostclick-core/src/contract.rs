use serde::{Deserialize, Serialize};

pub const SCHEMA_VERSION: u32 = 1;
pub const DEFAULT_MAX_PINNED: usize = 3;
pub const DEFAULT_MAX_REQUEST_AGE_MS: u64 = 30_000;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum LocalePreference {
    #[default]
    ZhHans,
    En,
    #[serde(other)]
    Unknown,
}

impl LocalePreference {
    pub fn is_chinese(self) -> bool {
        !matches!(self, Self::En)
    }

    pub fn brand_name(self) -> &'static str {
        if self.is_chinese() {
            "快捷扩展"
        } else {
            "Quick-Extensions"
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MenuStyleConfig {
    #[serde(default)]
    pub compact_submenu: bool,
    #[serde(default = "default_max_pinned")]
    pub max_pinned: usize,
}

fn default_max_pinned() -> usize {
    DEFAULT_MAX_PINNED
}

impl Default for MenuStyleConfig {
    fn default() -> Self {
        Self {
            compact_submenu: false,
            max_pinned: DEFAULT_MAX_PINNED,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum ActionKind {
    CreateText,
    OpenApp,
    OpenTerminal,
    CopyPath,
    CopyFilename,
    AddFavorite,
    OpenFavorite,
    OpenSettings,
    ChooseTarget,
    #[serde(other)]
    Unknown,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum ItemKind {
    File,
    Folder,
    #[serde(other)]
    Unknown,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum FavoriteStatus {
    #[default]
    Ready,
    Offline,
    NeedsAuth,
    Missing,
    #[serde(other)]
    Unknown,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ActionItem {
    pub id: String,
    pub kind: ActionKind,
    #[serde(rename = "ref", default, skip_serializing_if = "Option::is_none")]
    pub ref_id: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub label: Option<String>,
    #[serde(default = "default_true")]
    pub enabled: bool,
    #[serde(default)]
    pub pinned: bool,
    #[serde(default)]
    pub order: i32,
}

fn default_true() -> bool {
    true
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TemplateDef {
    pub id: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub label: Option<String>,
    pub stem: String,
    #[serde(default)]
    pub suffix: String,
    #[serde(default)]
    pub body: String,
    #[serde(default = "default_true")]
    pub reveal_in_finder: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AppDef {
    pub id: String,
    pub label: String,
    #[serde(default)]
    pub accepts: Vec<ItemKind>,
    #[serde(default)]
    pub multi: bool,
    #[serde(default = "default_true")]
    pub available: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FavoriteDef {
    pub id: String,
    pub label: String,
    #[serde(default = "default_true")]
    pub available: bool,
    #[serde(default)]
    pub status: FavoriteStatus,
}

/// Sanitized configuration snapshot shared with Finder Sync and menu preview.
/// Never stores security-scoped bookmarks, secrets, or arbitrary private paths.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ConfigSnapshot {
    #[serde(default = "default_schema_version")]
    pub schema_version: u32,
    #[serde(default)]
    pub revision: u64,
    #[serde(default)]
    pub locale: LocalePreference,
    #[serde(default)]
    pub menu_style: MenuStyleConfig,
    #[serde(default)]
    pub actions: Vec<ActionItem>,
    #[serde(default)]
    pub templates: Vec<TemplateDef>,
    #[serde(default)]
    pub apps: Vec<AppDef>,
    #[serde(default)]
    pub favorites: Vec<FavoriteDef>,
}

fn default_schema_version() -> u32 {
    SCHEMA_VERSION
}

impl Default for ConfigSnapshot {
    fn default() -> Self {
        Self {
            schema_version: SCHEMA_VERSION,
            revision: 1,
            locale: LocalePreference::ZhHans,
            menu_style: MenuStyleConfig::default(),
            actions: Vec::new(),
            templates: Vec::new(),
            apps: Vec::new(),
            favorites: Vec::new(),
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum MenuSource {
    #[default]
    FinderSync,
    FinderToolbar,
    Service,
    MenuBar,
    Preview,
    #[serde(other)]
    Unknown,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum TargetKind {
    ContainerEmpty,
    SingleFolder,
    SingleFile,
    MultiSelect,
    NoTarget,
    #[serde(other)]
    Unknown,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ContextCapabilities {
    #[serde(default = "default_true")]
    pub can_write: bool,
    #[serde(default = "default_true")]
    pub terminal_available: bool,
    #[serde(default = "default_max_submenu_depth")]
    pub max_submenu_depth: u8,
}

fn default_max_submenu_depth() -> u8 {
    2
}

impl Default for ContextCapabilities {
    fn default() -> Self {
        Self {
            can_write: true,
            terminal_available: true,
            max_submenu_depth: 2,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MenuContext {
    #[serde(default)]
    pub source: MenuSource,
    pub target_kind: TargetKind,
    #[serde(default)]
    pub selection_count: usize,
    #[serde(default)]
    pub item_kinds: Vec<ItemKind>,
    #[serde(default)]
    pub capabilities: ContextCapabilities,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MenuNode {
    pub id: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub action_id: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub kind: Option<ActionKind>,
    #[serde(rename = "ref", default, skip_serializing_if = "Option::is_none")]
    pub ref_id: Option<String>,
    pub label: String,
    pub enabled: bool,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub reason: Option<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub children: Vec<MenuNode>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MenuModel {
    pub schema_version: u32,
    pub revision: u64,
    pub target_kind: TargetKind,
    pub items: Vec<MenuNode>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ActionRequest {
    pub request_id: String,
    pub expected_revision: u64,
    pub action_id: String,
    pub context: MenuContext,
    pub issued_at_epoch_ms: u64,
    pub now_epoch_ms: u64,
    #[serde(default = "default_max_request_age_ms")]
    pub max_age_ms: u64,
}

fn default_max_request_age_ms() -> u64 {
    DEFAULT_MAX_REQUEST_AGE_MS
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "planKind", rename_all = "camelCase")]
pub enum ActionPlan {
    CreateText {
        action_id: String,
        template: TemplateDef,
    },
    OpenApp {
        action_id: String,
        app_id: String,
        label: String,
        multi: bool,
    },
    OpenFolder {
        action_id: String,
        favorite_id: String,
        label: String,
    },
    OpenTerminal {
        action_id: String,
    },
    CopyPath {
        action_id: String,
    },
    CopyFilename {
        action_id: String,
    },
    AddFavorite {
        action_id: String,
    },
    OpenSettings {
        action_id: String,
    },
    ChooseTarget {
        action_id: String,
    },
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CreatedFile {
    pub filename: String,
    pub bytes_written: usize,
    pub reveal_in_finder: bool,
}
