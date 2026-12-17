use crate::contract::{ConfigSnapshot, SCHEMA_VERSION};
use crate::error::{ErrorCode, FrostClickError};

/// Parses a JSON configuration snapshot while protecting against newer schema versions
/// and malformed configuration files. Never mutates or overwrites newer schemas.
pub fn parse_config_snapshot(raw_json: &str) -> Result<ConfigSnapshot, FrostClickError> {
    if raw_json.trim().is_empty() {
        return Err(FrostClickError::with_detail(
            ErrorCode::CorruptConfig,
            "configuration JSON is empty",
        ));
    }

    let snapshot: ConfigSnapshot = serde_json::from_str(raw_json)
        .map_err(|err| FrostClickError::with_detail(ErrorCode::CorruptConfig, err.to_string()))?;

    if snapshot.schema_version == 0 {
        return Err(FrostClickError::with_detail(
            ErrorCode::CorruptConfig,
            "schemaVersion cannot be 0",
        ));
    }

    if snapshot.schema_version > SCHEMA_VERSION {
        return Err(FrostClickError::with_detail(
            ErrorCode::UnsupportedSchemaVersion,
            format!(
                "schemaVersion {} is newer than supported {}",
                snapshot.schema_version, SCHEMA_VERSION
            ),
        ));
    }

    Ok(snapshot)
}
