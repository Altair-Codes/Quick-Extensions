use std::cmp::Ordering;

use crate::contract::{
    ActionItem, ActionKind, AppDef, ConfigSnapshot, FavoriteDef, FavoriteStatus, ItemKind,
    LocalePreference, MenuContext, MenuModel, MenuNode, TargetKind, TemplateDef, SCHEMA_VERSION,
};
use crate::error::{ErrorCode, FrostClickError};

/// Builds a pure, deterministic menu model from a sanitized config snapshot and Finder context.
/// Never touches the filesystem, network, or host apps.
pub fn build_menu(
    snapshot: &ConfigSnapshot,
    context: &MenuContext,
) -> Result<MenuModel, FrostClickError> {
    if snapshot.schema_version > SCHEMA_VERSION {
        return Err(FrostClickError::with_detail(
            ErrorCode::UnsupportedSchemaVersion,
            format!(
                "snapshot schemaVersion={} > supported={SCHEMA_VERSION}",
                snapshot.schema_version
            ),
        ));
    }

    let is_zh = snapshot.locale.is_chinese();
    let mut actions: Vec<&ActionItem> = snapshot
        .actions
        .iter()
        .filter(|a| a.enabled && a.kind != ActionKind::Unknown)
        .collect();

    actions.sort_by(|a, b| {
        b.pinned
            .cmp(&a.pinned)
            .then_with(|| a.order.cmp(&b.order))
            .then_with(|| a.id.cmp(&b.id))
    });

    let mut top_candidates: Vec<MenuNode> = Vec::new();
    let mut new_file_children: Vec<MenuNode> = Vec::new();
    let mut favorite_children: Vec<MenuNode> = Vec::new();

    for action in actions {
        match action.kind {
            ActionKind::CreateText => {
                if let Some(node) = build_create_text_node(action, snapshot, context, is_zh) {
                    if action.pinned {
                        top_candidates.push(node);
                    } else {
                        new_file_children.push(node);
                    }
                }
            }
            ActionKind::OpenFavorite => {
                if let Some(node) = build_favorite_node(action, snapshot, context, is_zh) {
                    if action.pinned {
                        top_candidates.push(node);
                    } else {
                        favorite_children.push(node);
                    }
                }
            }
            _ => {
                if let Some(node) = build_standard_node(action, snapshot, context, is_zh) {
                    top_candidates.push(node);
                }
            }
        }
    }

    // Also surface configured favorites when targetKind supports them and no explicit OpenFavorite action listed them.
    if favorite_children.is_empty()
        && matches!(
            context.target_kind,
            TargetKind::ContainerEmpty | TargetKind::SingleFolder | TargetKind::NoTarget
        )
        && !snapshot.favorites.is_empty()
    {
        for fav in &snapshot.favorites {
            if let Some(node) = favorite_def_to_node(
                &format!("favorite.{}", fav.id),
                &format!("open.favorite.{}", fav.id),
                fav,
                None,
                is_zh,
            ) {
                favorite_children.push(node);
            }
        }
    }

    // Assemble ordered items before applying max_pinned / compactSubmenu.
    let mut assembled: Vec<MenuNode> = Vec::new();

    if !new_file_children.is_empty() {
        let group_enabled = new_file_children.iter().any(|n| n.enabled);
        let group_reason = if group_enabled {
            None
        } else {
            Some(ErrorCode::ReadOnly.as_str().to_string())
        };
        let group_node = MenuNode {
            id: "group.newFile".to_string(),
            action_id: None,
            kind: None,
            ref_id: None,
            label: if is_zh { "新建文件" } else { "New File" }.to_string(),
            enabled: group_enabled,
            reason: group_reason,
            children: new_file_children,
        };
        assembled.push(group_node);
    }

    assembled.extend(top_candidates);

    if !favorite_children.is_empty() {
        let fav_group = MenuNode {
            id: "group.favorites".to_string(),
            action_id: None,
            kind: None,
            ref_id: None,
            label: if is_zh { "常用目录" } else { "Favorites" }.to_string(),
            enabled: favorite_children.iter().any(|n| n.enabled),
            reason: None,
            children: favorite_children,
        };
        assembled.push(fav_group);
    }

    // Stabilize top-level order: group.newFile (if containerEmpty) / pinned items first, then remaining by original order.
    sort_top_level(&mut assembled, snapshot, context.target_kind);

    let max_pinned = if snapshot.menu_style.max_pinned == 0 {
        usize::MAX
    } else {
        snapshot.menu_style.max_pinned
    };

    let mut final_items = if assembled.len() > max_pinned {
        let mut head = assembled[..max_pinned].to_vec();
        let tail = assembled[max_pinned..].to_vec();
        head.push(MenuNode {
            id: "group.more".to_string(),
            action_id: None,
            kind: None,
            ref_id: None,
            label: if is_zh {
                "更多操作"
            } else {
                "More Actions"
            }
            .to_string(),
            enabled: tail.iter().any(|n| n.enabled),
            reason: None,
            children: tail,
        });
        head
    } else {
        assembled
    };

    if snapshot.menu_style.compact_submenu && !final_items.is_empty() {
        let root_label = snapshot.locale.brand_name().to_string();
        let root = MenuNode {
            id: "group.root".to_string(),
            action_id: None,
            kind: None,
            ref_id: None,
            label: root_label,
            enabled: final_items.iter().any(|n| n.enabled),
            reason: None,
            children: final_items,
        };
        final_items = vec![root];
    }

    let max_depth = context.capabilities.max_submenu_depth.max(1);
    final_items = enforce_max_depth(final_items, 1, max_depth);

    Ok(MenuModel {
        schema_version: snapshot.schema_version,
        revision: snapshot.revision,
        target_kind: context.target_kind,
        items: final_items,
    })
}

fn build_create_text_node(
    action: &ActionItem,
    snapshot: &ConfigSnapshot,
    context: &MenuContext,
    is_zh: bool,
) -> Option<MenuNode> {
    if !matches!(
        context.target_kind,
        TargetKind::ContainerEmpty | TargetKind::SingleFolder
    ) {
        return None;
    }

    let template_id = action.ref_id.as_deref()?;
    let template = snapshot.templates.iter().find(|t| t.id == template_id)?;

    let label = resolve_template_label(action, template, is_zh);
    let (enabled, reason) = if context.capabilities.can_write {
        (true, None)
    } else {
        (false, Some(ErrorCode::ReadOnly.as_str().to_string()))
    };

    Some(MenuNode {
        id: action.id.clone(),
        action_id: Some(action.id.clone()),
        kind: Some(ActionKind::CreateText),
        ref_id: Some(template.id.clone()),
        label,
        enabled,
        reason,
        children: Vec::new(),
    })
}

fn build_favorite_node(
    action: &ActionItem,
    snapshot: &ConfigSnapshot,
    context: &MenuContext,
    is_zh: bool,
) -> Option<MenuNode> {
    if !matches!(
        context.target_kind,
        TargetKind::ContainerEmpty | TargetKind::SingleFolder | TargetKind::NoTarget
    ) {
        return None;
    }
    let fav_id = action.ref_id.as_deref()?;
    let fav = snapshot.favorites.iter().find(|f| f.id == fav_id)?;
    favorite_def_to_node(&action.id, &action.id, fav, action.label.as_deref(), is_zh)
}

fn favorite_def_to_node(
    node_id: &str,
    action_id: &str,
    fav: &FavoriteDef,
    override_label: Option<&str>,
    is_zh: bool,
) -> Option<MenuNode> {
    let base_label = override_label.unwrap_or(&fav.label);
    let (enabled, reason, suffix) = match (fav.available, fav.status) {
        (false, _) | (_, FavoriteStatus::Missing) => (
            false,
            Some(ErrorCode::NoTarget.as_str().to_string()),
            if is_zh {
                "（不可用）"
            } else {
                " (Unavailable)"
            },
        ),
        (_, FavoriteStatus::Offline) => (
            false,
            Some(ErrorCode::VolumeOffline.as_str().to_string()),
            if is_zh {
                "（未连接）"
            } else {
                " (Offline)"
            },
        ),
        (_, FavoriteStatus::NeedsAuth) => (
            false,
            Some(ErrorCode::StaleBookmark.as_str().to_string()),
            if is_zh {
                "（需重新授权）"
            } else {
                " (Re-authorize)"
            },
        ),
        (true, FavoriteStatus::Ready | FavoriteStatus::Unknown) => (true, None, ""),
    };

    Some(MenuNode {
        id: node_id.to_string(),
        action_id: Some(action_id.to_string()),
        kind: Some(ActionKind::OpenFavorite),
        ref_id: Some(fav.id.clone()),
        label: format!("{base_label}{suffix}"),
        enabled,
        reason,
        children: Vec::new(),
    })
}

fn build_standard_node(
    action: &ActionItem,
    snapshot: &ConfigSnapshot,
    context: &MenuContext,
    is_zh: bool,
) -> Option<MenuNode> {
    match action.kind {
        ActionKind::OpenApp => {
            let app_id = action.ref_id.as_deref()?;
            let app = snapshot.apps.iter().find(|a| a.id == app_id)?;
            if !app.available {
                return None;
            }
            if !app_accepts_context(app, context) {
                return None;
            }
            let label = action
                .label
                .clone()
                .unwrap_or_else(|| format_open_app_label(&app.label, is_zh));
            Some(MenuNode {
                id: action.id.clone(),
                action_id: Some(action.id.clone()),
                kind: Some(ActionKind::OpenApp),
                ref_id: Some(app.id.clone()),
                label,
                enabled: true,
                reason: None,
                children: Vec::new(),
            })
        }
        ActionKind::OpenTerminal => {
            if !context.capabilities.terminal_available {
                return None;
            }
            if !matches!(
                context.target_kind,
                TargetKind::ContainerEmpty | TargetKind::SingleFolder | TargetKind::SingleFile
            ) {
                return None;
            }
            let label = action.label.clone().unwrap_or_else(|| {
                match (is_zh, context.target_kind) {
                    (true, TargetKind::SingleFile) => "在所在目录打开终端",
                    (true, _) => "在终端打开",
                    (false, TargetKind::SingleFile) => "Open Terminal at Enclosing Folder",
                    (false, _) => "Open in Terminal",
                }
                .to_string()
            });
            Some(MenuNode {
                id: action.id.clone(),
                action_id: Some(action.id.clone()),
                kind: Some(ActionKind::OpenTerminal),
                ref_id: None,
                label,
                enabled: true,
                reason: None,
                children: Vec::new(),
            })
        }
        ActionKind::CopyPath => {
            if !matches!(
                context.target_kind,
                TargetKind::ContainerEmpty
                    | TargetKind::SingleFolder
                    | TargetKind::SingleFile
                    | TargetKind::MultiSelect
            ) {
                return None;
            }
            let label = action.label.clone().unwrap_or_else(|| {
                match (is_zh, context.target_kind) {
                    (true, TargetKind::ContainerEmpty) => "复制当前目录路径",
                    (true, TargetKind::MultiSelect) => "复制全部路径",
                    (true, _) => "复制路径",
                    (false, TargetKind::ContainerEmpty) => "Copy Current Folder Path",
                    (false, TargetKind::MultiSelect) => "Copy All Paths",
                    (false, _) => "Copy Path",
                }
                .to_string()
            });
            Some(MenuNode {
                id: action.id.clone(),
                action_id: Some(action.id.clone()),
                kind: Some(ActionKind::CopyPath),
                ref_id: None,
                label,
                enabled: true,
                reason: None,
                children: Vec::new(),
            })
        }
        ActionKind::CopyFilename => {
            if !matches!(
                context.target_kind,
                TargetKind::SingleFile | TargetKind::SingleFolder
            ) {
                return None;
            }
            let label = action.label.clone().unwrap_or_else(|| {
                if is_zh {
                    "复制文件名"
                } else {
                    "Copy Name"
                }
                .to_string()
            });
            Some(MenuNode {
                id: action.id.clone(),
                action_id: Some(action.id.clone()),
                kind: Some(ActionKind::CopyFilename),
                ref_id: None,
                label,
                enabled: true,
                reason: None,
                children: Vec::new(),
            })
        }
        ActionKind::AddFavorite => {
            if !matches!(
                context.target_kind,
                TargetKind::ContainerEmpty | TargetKind::SingleFolder
            ) {
                return None;
            }
            let label = action.label.clone().unwrap_or_else(|| {
                if is_zh {
                    "加入常用目录"
                } else {
                    "Add to Favorites"
                }
                .to_string()
            });
            Some(MenuNode {
                id: action.id.clone(),
                action_id: Some(action.id.clone()),
                kind: Some(ActionKind::AddFavorite),
                ref_id: None,
                label,
                enabled: true,
                reason: None,
                children: Vec::new(),
            })
        }
        ActionKind::OpenSettings => {
            if context.target_kind != TargetKind::NoTarget {
                return None;
            }
            let label = action.label.clone().unwrap_or_else(|| {
                if is_zh {
                    "打开设置…"
                } else {
                    "Open Settings…"
                }
                .to_string()
            });
            Some(MenuNode {
                id: action.id.clone(),
                action_id: Some(action.id.clone()),
                kind: Some(ActionKind::OpenSettings),
                ref_id: None,
                label,
                enabled: true,
                reason: None,
                children: Vec::new(),
            })
        }
        ActionKind::ChooseTarget => {
            if context.target_kind != TargetKind::NoTarget {
                return None;
            }
            let label = action.label.clone().unwrap_or_else(|| {
                if is_zh {
                    "选择目标…"
                } else {
                    "Choose Target…"
                }
                .to_string()
            });
            Some(MenuNode {
                id: action.id.clone(),
                action_id: Some(action.id.clone()),
                kind: Some(ActionKind::ChooseTarget),
                ref_id: None,
                label,
                enabled: true,
                reason: None,
                children: Vec::new(),
            })
        }
        ActionKind::CreateText | ActionKind::OpenFavorite | ActionKind::Unknown => None,
    }
}

pub fn app_accepts_context(app: &AppDef, context: &MenuContext) -> bool {
    if app.accepts.is_empty() {
        return false;
    }
    match context.target_kind {
        TargetKind::SingleFolder => app.accepts.contains(&ItemKind::Folder),
        TargetKind::SingleFile => app.accepts.contains(&ItemKind::File),
        TargetKind::MultiSelect => {
            if !app.multi || context.selection_count == 0 || context.item_kinds.is_empty() {
                return false;
            }
            context
                .item_kinds
                .iter()
                .all(|kind| *kind != ItemKind::Unknown && app.accepts.contains(kind))
        }
        TargetKind::ContainerEmpty | TargetKind::NoTarget | TargetKind::Unknown => false,
    }
}

fn resolve_template_label(action: &ActionItem, template: &TemplateDef, is_zh: bool) -> String {
    if let Some(label) = &action.label {
        return label.clone();
    }
    if let Some(label) = &template.label {
        return label.clone();
    }
    if template.suffix.is_empty() {
        template.stem.clone()
    } else if is_zh && template.suffix.eq_ignore_ascii_case("md") {
        "Markdown".to_string()
    } else {
        template.suffix.to_uppercase()
    }
}

fn format_open_app_label(app_label: &str, is_zh: bool) -> String {
    if is_zh {
        format!("用 {app_label} 打开")
    } else {
        format!("Open with {app_label}")
    }
}

fn sort_top_level(nodes: &mut [MenuNode], snapshot: &ConfigSnapshot, target_kind: TargetKind) {
    nodes.sort_by(|a, b| {
        let pa = node_priority(a, snapshot, target_kind);
        let pb = node_priority(b, snapshot, target_kind);
        pa.cmp(&pb).then_with(|| a.id.cmp(&b.id))
    });
}

fn node_priority(node: &MenuNode, snapshot: &ConfigSnapshot, target_kind: TargetKind) -> (u8, i32) {
    if node.id == "group.newFile" {
        return match target_kind {
            TargetKind::ContainerEmpty => (0, -1000),
            _ => (2, 500),
        };
    }
    if node.id == "group.favorites" {
        return match target_kind {
            TargetKind::NoTarget => (0, -500),
            _ => (2, 600),
        };
    }
    if let Some(action_id) = &node.action_id {
        if let Some(action) = snapshot.actions.iter().find(|a| &a.id == action_id) {
            let pin_rank = if action.pinned { 0 } else { 1 };
            return (pin_rank, action.order);
        }
    }
    (3, 1000)
}

/// Flattens nested submenus whenever depth exceeds `max_depth` (e.g. Finder menu depth limit).
fn enforce_max_depth(nodes: Vec<MenuNode>, depth: u8, max_depth: u8) -> Vec<MenuNode> {
    let mut out = Vec::new();
    for mut node in nodes {
        if node.children.is_empty() {
            out.push(node);
            continue;
        }
        if depth >= max_depth {
            let mut flattened = flatten_leaves(node.children);
            out.append(&mut flattened);
        } else {
            node.children = enforce_max_depth(node.children, depth + 1, max_depth);
            out.push(node);
        }
    }
    out
}

fn flatten_leaves(nodes: Vec<MenuNode>) -> Vec<MenuNode> {
    let mut leaves = Vec::new();
    for node in nodes {
        if node.children.is_empty() {
            leaves.push(node);
        } else {
            leaves.extend(flatten_leaves(node.children));
        }
    }
    leaves
}

#[allow(dead_code)]
fn _cmp_locale_label(a: &LocalePreference, b: &LocalePreference) -> Ordering {
    a.brand_name().cmp(b.brand_name())
}
