pub mod contract;
pub mod error;
pub mod menu;
pub mod migration;
pub mod naming;
pub mod validate;

pub use contract::{
    ActionItem, ActionKind, ActionPlan, ActionRequest, AppDef, ConfigSnapshot, ContextCapabilities,
    CreatedFile, FavoriteDef, FavoriteStatus, ItemKind, LocalePreference, MenuContext, MenuModel,
    MenuNode, MenuSource, MenuStyleConfig, TargetKind, TemplateDef, DEFAULT_MAX_PINNED,
    DEFAULT_MAX_REQUEST_AGE_MS, SCHEMA_VERSION,
};
pub use error::{ErrorCode, FrostClickError};
pub use menu::build_menu;
pub use migration::parse_config_snapshot;
pub use naming::{format_candidate_name, validate_single_filename, validate_template_parts};
pub use validate::validate_action;

#[cfg(test)]
mod tests {
    use std::time::Instant;

    use super::*;

    fn sample_snapshot() -> ConfigSnapshot {
        ConfigSnapshot {
            schema_version: 1,
            revision: 12,
            locale: LocalePreference::ZhHans,
            menu_style: MenuStyleConfig {
                compact_submenu: false,
                max_pinned: 3,
            },
            actions: vec![
                ActionItem {
                    id: "new.md".into(),
                    kind: ActionKind::CreateText,
                    ref_id: Some("md".into()),
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 10,
                },
                ActionItem {
                    id: "new.txt".into(),
                    kind: ActionKind::CreateText,
                    ref_id: Some("txt".into()),
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 11,
                },
                ActionItem {
                    id: "open.idea".into(),
                    kind: ActionKind::OpenApp,
                    ref_id: Some("idea".into()),
                    label: None,
                    enabled: true,
                    pinned: true,
                    order: 20,
                },
                ActionItem {
                    id: "open.sublime".into(),
                    kind: ActionKind::OpenApp,
                    ref_id: Some("sublime".into()),
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 25,
                },
                ActionItem {
                    id: "open.terminal".into(),
                    kind: ActionKind::OpenTerminal,
                    ref_id: None,
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 30,
                },
                ActionItem {
                    id: "copy.path".into(),
                    kind: ActionKind::CopyPath,
                    ref_id: None,
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 40,
                },
                ActionItem {
                    id: "copy.name".into(),
                    kind: ActionKind::CopyFilename,
                    ref_id: None,
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 45,
                },
                ActionItem {
                    id: "util.chooseTarget".into(),
                    kind: ActionKind::ChooseTarget,
                    ref_id: None,
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 90,
                },
                ActionItem {
                    id: "util.openSettings".into(),
                    kind: ActionKind::OpenSettings,
                    ref_id: None,
                    label: None,
                    enabled: true,
                    pinned: false,
                    order: 95,
                },
            ],
            templates: vec![
                TemplateDef {
                    id: "md".into(),
                    label: Some("Markdown".into()),
                    stem: "未命名".into(),
                    suffix: "md".into(),
                    body: String::new(),
                    reveal_in_finder: true,
                },
                TemplateDef {
                    id: "txt".into(),
                    label: Some("文本文档".into()),
                    stem: "未命名".into(),
                    suffix: "txt".into(),
                    body: String::new(),
                    reveal_in_finder: true,
                },
            ],
            apps: vec![
                AppDef {
                    id: "idea".into(),
                    label: "IDEA".into(),
                    accepts: vec![ItemKind::Folder],
                    multi: false,
                    available: true,
                },
                AppDef {
                    id: "sublime".into(),
                    label: "Sublime Text".into(),
                    accepts: vec![ItemKind::File, ItemKind::Folder],
                    multi: true,
                    available: true,
                },
            ],
            favorites: vec![FavoriteDef {
                id: "fav.demo".into(),
                label: "demo".into(),
                available: true,
                status: FavoriteStatus::Ready,
            }],
        }
    }

    #[test]
    fn four_contexts_and_no_target_filter_correctly() {
        let snap = sample_snapshot();

        let empty_ctx = MenuContext {
            source: MenuSource::FinderSync,
            target_kind: TargetKind::ContainerEmpty,
            selection_count: 0,
            item_kinds: vec![],
            capabilities: ContextCapabilities::default(),
        };
        let empty_menu = build_menu(&snap, &empty_ctx).unwrap();
        assert_eq!(empty_menu.items[0].id, "group.newFile");
        assert_eq!(empty_menu.items[0].children.len(), 2);
        assert!(empty_menu.items.iter().all(|n| n.id != "open.idea"));

        let folder_ctx = MenuContext {
            target_kind: TargetKind::SingleFolder,
            selection_count: 1,
            item_kinds: vec![ItemKind::Folder],
            ..empty_ctx.clone()
        };
        let folder_menu = build_menu(&snap, &folder_ctx).unwrap();
        assert_eq!(folder_menu.items[0].id, "open.idea");

        let file_ctx = MenuContext {
            target_kind: TargetKind::SingleFile,
            selection_count: 1,
            item_kinds: vec![ItemKind::File],
            ..empty_ctx.clone()
        };
        let file_menu = build_menu(&snap, &file_ctx).unwrap();
        assert_eq!(file_menu.items[0].id, "open.sublime");
        assert!(file_menu.items.iter().all(|n| n.id != "group.newFile"));

        let multi_ctx = MenuContext {
            target_kind: TargetKind::MultiSelect,
            selection_count: 2,
            item_kinds: vec![ItemKind::File, ItemKind::Folder],
            ..empty_ctx.clone()
        };
        let multi_menu = build_menu(&snap, &multi_ctx).unwrap();
        let ids: Vec<&str> = multi_menu.items.iter().map(|n| n.id.as_str()).collect();
        assert!(ids.contains(&"open.sublime"));
        assert!(ids.contains(&"copy.path"));
        assert!(!ids.contains(&"open.idea"));
        assert!(!ids.contains(&"open.terminal"));

        let no_target_ctx = MenuContext {
            source: MenuSource::MenuBar,
            target_kind: TargetKind::NoTarget,
            selection_count: 0,
            item_kinds: vec![],
            capabilities: ContextCapabilities::default(),
        };
        let no_target_menu = build_menu(&snap, &no_target_ctx).unwrap();
        let no_target_ids: Vec<&str> = no_target_menu.items.iter().map(|n| n.id.as_str()).collect();
        assert!(no_target_ids.contains(&"group.favorites"));
        assert!(no_target_ids.contains(&"util.chooseTarget"));
        assert!(no_target_ids.contains(&"util.openSettings"));
        assert!(!no_target_ids.contains(&"group.newFile"));
    }

    #[test]
    fn hides_disabled_actions_and_unavailable_apps() {
        let mut snap = sample_snapshot();
        snap.actions[0].enabled = false; // disable new.md
        snap.apps[0].available = false; // IDEA uninstalled

        let ctx = MenuContext {
            source: MenuSource::FinderSync,
            target_kind: TargetKind::SingleFolder,
            selection_count: 1,
            item_kinds: vec![ItemKind::Folder],
            capabilities: ContextCapabilities::default(),
        };
        let menu = build_menu(&snap, &ctx).unwrap();
        let all_ids: Vec<&str> = menu
            .items
            .iter()
            .flat_map(|n| {
                std::iter::once(n.id.as_str()).chain(n.children.iter().map(|c| c.id.as_str()))
            })
            .collect();
        assert!(all_ids.contains(&"new.txt"));
        assert!(!all_ids.contains(&"new.md"));
        assert!(!all_ids.contains(&"open.idea"));
    }

    #[test]
    fn rejects_future_schema_and_corrupt_config() {
        let future = r#"{"schemaVersion": 99, "revision": 1}"#;
        let err = parse_config_snapshot(future).unwrap_err();
        assert_eq!(err.code, ErrorCode::UnsupportedSchemaVersion);

        let corrupt = "{not valid json";
        let err2 = parse_config_snapshot(corrupt).unwrap_err();
        assert_eq!(err2.code, ErrorCode::CorruptConfig);
    }

    #[test]
    fn handles_unknown_enum_and_empty_config() {
        let json = r#"{
            "schemaVersion": 1,
            "revision": 3,
            "actions": [
                {"id":"future.act","kind":"brandNewKind","enabled":true,"order":1}
            ]
        }"#;
        let snap = parse_config_snapshot(json).unwrap();
        assert_eq!(snap.actions[0].kind, ActionKind::Unknown);

        let ctx = MenuContext {
            source: MenuSource::FinderSync,
            target_kind: TargetKind::ContainerEmpty,
            selection_count: 0,
            item_kinds: vec![],
            capabilities: ContextCapabilities::default(),
        };
        let menu = build_menu(&snap, &ctx).unwrap();
        assert!(menu.items.is_empty());
    }

    #[test]
    fn compact_submenu_respects_depth_limit() {
        let mut snap = sample_snapshot();
        snap.menu_style.compact_submenu = true;

        let ctx_depth_2 = MenuContext {
            source: MenuSource::FinderSync,
            target_kind: TargetKind::ContainerEmpty,
            selection_count: 0,
            item_kinds: vec![],
            capabilities: ContextCapabilities {
                can_write: true,
                terminal_available: true,
                max_submenu_depth: 2,
            },
        };
        let m2 = build_menu(&snap, &ctx_depth_2).unwrap();
        assert_eq!(m2.items.len(), 1);
        assert_eq!(m2.items[0].id, "group.root");
        assert_eq!(m2.items[0].label, "快捷扩展");
        // Depth 2 flattens grandchildren directly under group.root
        assert!(m2.items[0].children.iter().all(|c| c.children.is_empty()));
    }

    #[test]
    fn validates_action_expiration_and_revision() {
        let snap = sample_snapshot();
        let req = ActionRequest {
            request_id: "req-1".into(),
            expected_revision: 12,
            action_id: "new.md".into(),
            context: MenuContext {
                source: MenuSource::FinderSync,
                target_kind: TargetKind::ContainerEmpty,
                selection_count: 0,
                item_kinds: vec![],
                capabilities: ContextCapabilities::default(),
            },
            issued_at_epoch_ms: 1_000,
            now_epoch_ms: 5_000,
            max_age_ms: 30_000,
        };
        assert!(matches!(
            validate_action(&req, &snap).unwrap(),
            ActionPlan::CreateText { .. }
        ));

        let expired = ActionRequest {
            now_epoch_ms: 40_000,
            ..req.clone()
        };
        assert_eq!(
            validate_action(&expired, &snap).unwrap_err().code,
            ErrorCode::StaleRequest
        );

        let wrong_rev = ActionRequest {
            expected_revision: 11,
            ..req
        };
        assert_eq!(
            validate_action(&wrong_rev, &snap).unwrap_err().code,
            ErrorCode::StaleRequest
        );
    }

    #[test]
    fn perf_build_menu_100_actions() {
        let mut snap = sample_snapshot();
        snap.actions.clear();
        snap.templates.clear();
        for i in 0..100 {
            let tid = format!("t{i}");
            snap.templates.push(TemplateDef {
                id: tid.clone(),
                label: Some(format!("模板 {i}")),
                stem: format!("file_{i}"),
                suffix: "md".into(),
                body: String::new(),
                reveal_in_finder: true,
            });
            snap.actions.push(ActionItem {
                id: format!("new.{i}"),
                kind: ActionKind::CreateText,
                ref_id: Some(tid),
                label: None,
                enabled: true,
                pinned: i < 3,
                order: i,
            });
        }
        let ctx = MenuContext {
            source: MenuSource::FinderSync,
            target_kind: TargetKind::ContainerEmpty,
            selection_count: 0,
            item_kinds: vec![],
            capabilities: ContextCapabilities::default(),
        };

        // Warmup
        for _ in 0..50 {
            let _ = build_menu(&snap, &ctx).unwrap();
        }

        let mut samples_us = Vec::with_capacity(1000);
        for _ in 0..1000 {
            let start = Instant::now();
            let model = build_menu(&snap, &ctx).unwrap();
            std::hint::black_box(model);
            samples_us.push(start.elapsed().as_secs_f64() * 1000.0);
        }
        samples_us.sort_by(|a, b| a.total_cmp(b));
        let p50 = samples_us[500];
        let p95 = samples_us[950];
        let p99 = samples_us[990];
        println!("perf_build_menu_100_actions: p50={p50:.4}ms p95={p95:.4}ms p99={p99:.4}ms");
        assert!(p95 < 50.0, "unexpectedly slow debug/release p95={p95}ms");
    }
}
