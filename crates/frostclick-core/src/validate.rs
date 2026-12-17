use crate::contract::{
    ActionKind, ActionPlan, ActionRequest, ConfigSnapshot, TargetKind, SCHEMA_VERSION,
};
use crate::error::{ErrorCode, FrostClickError};
use crate::menu::app_accepts_context;
use crate::naming::validate_template_parts;

/// Validates an extension/menu action request against the latest host configuration snapshot.
/// Returns a constrained `ActionPlan` enum; arbitrary command strings are structurally impossible.
pub fn validate_action(
    request: &ActionRequest,
    latest: &ConfigSnapshot,
) -> Result<ActionPlan, FrostClickError> {
    if latest.schema_version > SCHEMA_VERSION {
        return Err(FrostClickError::with_detail(
            ErrorCode::UnsupportedSchemaVersion,
            format!(
                "latest schemaVersion={} > supported={SCHEMA_VERSION}",
                latest.schema_version
            ),
        ));
    }

    if request.request_id.trim().is_empty() {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidInput,
            "requestId is empty",
        ));
    }

    if request.expected_revision != latest.revision {
        return Err(FrostClickError::with_detail(
            ErrorCode::StaleRequest,
            format!(
                "revision mismatch: request={} latest={}",
                request.expected_revision, latest.revision
            ),
        ));
    }

    if request.now_epoch_ms < request.issued_at_epoch_ms {
        return Err(FrostClickError::with_detail(
            ErrorCode::StaleRequest,
            "clock skewed before request issue timestamp",
        ));
    }

    let age_ms = request.now_epoch_ms - request.issued_at_epoch_ms;
    if age_ms > request.max_age_ms {
        return Err(FrostClickError::with_detail(
            ErrorCode::StaleRequest,
            format!("request expired ({age_ms}ms > {}ms)", request.max_age_ms),
        ));
    }

    let ctx = &request.context;

    if let Some(fav_id) = request.action_id.strip_prefix("open.favorite.") {
        if let Some(explicit) = latest.actions.iter().find(|a| a.id == request.action_id) {
            if !explicit.enabled {
                return Err(FrostClickError::with_detail(
                    ErrorCode::StaleRequest,
                    format!("action '{}' is disabled", request.action_id),
                ));
            }
        } else {
            return validate_favorite_plan(&request.action_id, fav_id, latest, ctx);
        }
    }

    let action = latest
        .actions
        .iter()
        .find(|a| a.id == request.action_id && a.enabled)
        .ok_or_else(|| {
            FrostClickError::with_detail(
                ErrorCode::StaleRequest,
                format!("action '{}' is missing or disabled", request.action_id),
            )
        })?;

    match action.kind {
        ActionKind::CreateText => {
            if !matches!(
                ctx.target_kind,
                TargetKind::ContainerEmpty | TargetKind::SingleFolder
            ) {
                return Err(FrostClickError::new(ErrorCode::UnsupportedContext));
            }
            if !ctx.capabilities.can_write {
                return Err(FrostClickError::new(ErrorCode::ReadOnly));
            }
            let ref_id = action.ref_id.as_deref().ok_or_else(|| {
                FrostClickError::with_detail(ErrorCode::InvalidInput, "missing template ref")
            })?;
            let template = latest
                .templates
                .iter()
                .find(|t| t.id == ref_id)
                .ok_or_else(|| {
                    FrostClickError::with_detail(
                        ErrorCode::StaleRequest,
                        format!("template '{ref_id}' not found"),
                    )
                })?;
            validate_template_parts(&template.stem, &template.suffix)?;
            Ok(ActionPlan::CreateText {
                action_id: action.id.clone(),
                template: template.clone(),
            })
        }
        ActionKind::OpenApp => {
            let ref_id = action.ref_id.as_deref().ok_or_else(|| {
                FrostClickError::with_detail(ErrorCode::InvalidInput, "missing app ref")
            })?;
            let app = latest
                .apps
                .iter()
                .find(|a| a.id == ref_id)
                .ok_or_else(|| FrostClickError::new(ErrorCode::AppMissing))?;
            if !app.available {
                return Err(FrostClickError::new(ErrorCode::AppMissing));
            }
            if !app_accepts_context(app, ctx) {
                return Err(FrostClickError::new(ErrorCode::UnsupportedContext));
            }
            Ok(ActionPlan::OpenApp {
                action_id: action.id.clone(),
                app_id: app.id.clone(),
                label: app.label.clone(),
                multi: app.multi,
            })
        }
        ActionKind::OpenFavorite => {
            let ref_id = action.ref_id.as_deref().ok_or_else(|| {
                FrostClickError::with_detail(ErrorCode::InvalidInput, "missing favorite ref")
            })?;
            validate_favorite_plan(&action.id, ref_id, latest, ctx)
        }
        ActionKind::OpenTerminal => {
            if !matches!(
                ctx.target_kind,
                TargetKind::ContainerEmpty | TargetKind::SingleFolder | TargetKind::SingleFile
            ) {
                return Err(FrostClickError::new(ErrorCode::UnsupportedContext));
            }
            if !ctx.capabilities.terminal_available {
                return Err(FrostClickError::new(ErrorCode::AppMissing));
            }
            Ok(ActionPlan::OpenTerminal {
                action_id: action.id.clone(),
            })
        }
        ActionKind::CopyPath => {
            if !matches!(
                ctx.target_kind,
                TargetKind::ContainerEmpty
                    | TargetKind::SingleFolder
                    | TargetKind::SingleFile
                    | TargetKind::MultiSelect
            ) {
                return Err(FrostClickError::new(ErrorCode::NoTarget));
            }
            if ctx.target_kind == TargetKind::MultiSelect && ctx.selection_count == 0 {
                return Err(FrostClickError::new(ErrorCode::NoTarget));
            }
            Ok(ActionPlan::CopyPath {
                action_id: action.id.clone(),
            })
        }
        ActionKind::CopyFilename => {
            if !matches!(
                ctx.target_kind,
                TargetKind::SingleFolder | TargetKind::SingleFile
            ) {
                return Err(FrostClickError::new(ErrorCode::UnsupportedContext));
            }
            Ok(ActionPlan::CopyFilename {
                action_id: action.id.clone(),
            })
        }
        ActionKind::AddFavorite => {
            if !matches!(
                ctx.target_kind,
                TargetKind::ContainerEmpty | TargetKind::SingleFolder
            ) {
                return Err(FrostClickError::new(ErrorCode::UnsupportedContext));
            }
            Ok(ActionPlan::AddFavorite {
                action_id: action.id.clone(),
            })
        }
        ActionKind::OpenSettings => Ok(ActionPlan::OpenSettings {
            action_id: action.id.clone(),
        }),
        ActionKind::ChooseTarget => Ok(ActionPlan::ChooseTarget {
            action_id: action.id.clone(),
        }),
        ActionKind::Unknown => Err(FrostClickError::new(ErrorCode::UnsupportedContext)),
    }
}

fn validate_favorite_plan(
    action_id: &str,
    fav_id: &str,
    latest: &ConfigSnapshot,
    ctx: &crate::contract::MenuContext,
) -> Result<ActionPlan, FrostClickError> {
    if !matches!(
        ctx.target_kind,
        TargetKind::ContainerEmpty | TargetKind::SingleFolder | TargetKind::NoTarget
    ) {
        return Err(FrostClickError::new(ErrorCode::UnsupportedContext));
    }
    let fav = latest
        .favorites
        .iter()
        .find(|f| f.id == fav_id)
        .ok_or_else(|| FrostClickError::new(ErrorCode::NoTarget))?;
    if !fav.available {
        return Err(FrostClickError::new(ErrorCode::NoTarget));
    }
    match fav.status {
        crate::contract::FavoriteStatus::Offline => {
            Err(FrostClickError::new(ErrorCode::VolumeOffline))
        }
        crate::contract::FavoriteStatus::NeedsAuth => {
            Err(FrostClickError::new(ErrorCode::StaleBookmark))
        }
        crate::contract::FavoriteStatus::Missing => Err(FrostClickError::new(ErrorCode::NoTarget)),
        crate::contract::FavoriteStatus::Ready | crate::contract::FavoriteStatus::Unknown => {
            Ok(ActionPlan::OpenFolder {
                action_id: action_id.to_string(),
                favorite_id: fav.id.clone(),
                label: fav.label.clone(),
            })
        }
    }
}
