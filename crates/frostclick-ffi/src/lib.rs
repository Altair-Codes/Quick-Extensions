use std::os::fd::RawFd;
use std::panic::{catch_unwind, AssertUnwindSafe};

use frostclick_core::{
    build_menu, parse_config_snapshot, validate_action, ActionRequest, ErrorCode, FrostClickError,
    MenuContext, TemplateDef,
};
use frostclick_fs::{create_text_in_dir_fd, DEFAULT_MAX_CREATE_ATTEMPTS};
use serde::Serialize;

pub const ABI_VERSION: u32 = 1;
pub const MAX_FFI_INPUT_BYTES: usize = 1024 * 1024; // 1 MiB

#[repr(C)]
#[derive(Debug, Clone, Copy)]
pub struct FrostClickBuffer {
    pub ptr: *mut u8,
    pub len: usize,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct Envelope<T: Serialize> {
    ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    data: Option<T>,
    #[serde(skip_serializing_if = "Option::is_none")]
    error: Option<FrostClickError>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct VersionInfo {
    crate_version: &'static str,
    abi_version: u32,
    core_schema_version: u32,
}

fn alloc_buffer(bytes: Vec<u8>) -> FrostClickBuffer {
    let len = bytes.len();
    let boxed: Box<[u8]> = bytes.into_boxed_slice();
    let ptr = Box::into_raw(boxed) as *mut u8;
    FrostClickBuffer { ptr, len }
}

fn ok_buffer<T: Serialize>(data: T) -> FrostClickBuffer {
    let env = Envelope {
        ok: true,
        data: Some(data),
        error: None,
    };
    match serde_json::to_vec(&env) {
        Ok(bytes) => alloc_buffer(bytes),
        Err(err) => err_buffer(FrostClickError::with_detail(
            ErrorCode::IoError,
            err.to_string(),
        )),
    }
}

fn err_buffer(err: FrostClickError) -> FrostClickBuffer {
    let env: Envelope<()> = Envelope {
        ok: false,
        data: None,
        error: Some(err),
    };
    let bytes = serde_json::to_vec(&env).unwrap_or_else(|_| {
        r#"{"ok":false,"error":{"code":"IO_ERROR","messageZh":"序列化错误","recoveryZh":"请重试","messageEn":"Serialization error","recoveryEn":"Retry"}}"#.as_bytes().to_vec()
    });
    alloc_buffer(bytes)
}

unsafe fn read_utf8_slice<'a>(
    ptr: *const u8,
    len: usize,
    field: &str,
) -> Result<&'a str, FrostClickError> {
    if ptr.is_null() {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidInput,
            format!("{field} pointer is null"),
        ));
    }
    if len == 0 {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidInput,
            format!("{field} length is 0"),
        ));
    }
    if len > MAX_FFI_INPUT_BYTES {
        return Err(FrostClickError::with_detail(
            ErrorCode::InvalidInput,
            format!("{field} exceeds {MAX_FFI_INPUT_BYTES} byte limit"),
        ));
    }
    let slice = std::slice::from_raw_parts(ptr, len);
    std::str::from_utf8(slice).map_err(|err| {
        FrostClickError::with_detail(ErrorCode::InvalidInput, format!("{field}: {err}"))
    })
}

fn run_guarded<F>(f: F) -> FrostClickBuffer
where
    F: FnOnce() -> Result<FrostClickBuffer, FrostClickError>,
{
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(Ok(buf)) => buf,
        Ok(Err(err)) => err_buffer(err),
        Err(_) => err_buffer(FrostClickError::with_detail(
            ErrorCode::IoError,
            "unexpected panic trapped at FFI boundary",
        )),
    }
}

#[no_mangle]
pub extern "C" fn frostclick_abi_version() -> u32 {
    ABI_VERSION
}

#[no_mangle]
pub extern "C" fn frostclick_version() -> FrostClickBuffer {
    run_guarded(|| {
        Ok(ok_buffer(VersionInfo {
            crate_version: env!("CARGO_PKG_VERSION"),
            abi_version: ABI_VERSION,
            core_schema_version: frostclick_core::SCHEMA_VERSION,
        }))
    })
}

/// # Safety
/// `snapshot_ptr` and `context_ptr` must be valid for `snapshot_len` and `context_len` bytes respectively.
#[no_mangle]
pub unsafe extern "C" fn frostclick_build_menu(
    snapshot_ptr: *const u8,
    snapshot_len: usize,
    context_ptr: *const u8,
    context_len: usize,
) -> FrostClickBuffer {
    run_guarded(|| {
        let snapshot_json = read_utf8_slice(snapshot_ptr, snapshot_len, "snapshot")?;
        let context_json = read_utf8_slice(context_ptr, context_len, "context")?;

        let snapshot = parse_config_snapshot(snapshot_json)?;
        let context: MenuContext = serde_json::from_str(context_json).map_err(|err| {
            FrostClickError::with_detail(ErrorCode::InvalidInput, format!("context: {err}"))
        })?;

        let menu = build_menu(&snapshot, &context)?;
        Ok(ok_buffer(menu))
    })
}

/// # Safety
/// `request_ptr` and `latest_ptr` must be valid for `request_len` and `latest_len` bytes respectively.
#[no_mangle]
pub unsafe extern "C" fn frostclick_validate_action(
    request_ptr: *const u8,
    request_len: usize,
    latest_ptr: *const u8,
    latest_len: usize,
) -> FrostClickBuffer {
    run_guarded(|| {
        let request_json = read_utf8_slice(request_ptr, request_len, "request")?;
        let latest_json = read_utf8_slice(latest_ptr, latest_len, "latest")?;

        let request: ActionRequest = serde_json::from_str(request_json).map_err(|err| {
            FrostClickError::with_detail(ErrorCode::InvalidInput, format!("request: {err}"))
        })?;
        let latest = parse_config_snapshot(latest_json)?;

        let plan = validate_action(&request, &latest)?;
        Ok(ok_buffer(plan))
    })
}

/// # Safety
/// `dir_fd` must be a valid open directory file descriptor borrowed by the caller; Rust never closes it.
/// `template_ptr` must be valid for `template_len` bytes of UTF-8 JSON.
#[no_mangle]
pub unsafe extern "C" fn frostclick_create_text_at_fd(
    dir_fd: i32,
    template_ptr: *const u8,
    template_len: usize,
) -> FrostClickBuffer {
    run_guarded(|| {
        let template_json = read_utf8_slice(template_ptr, template_len, "template")?;
        let template: TemplateDef = serde_json::from_str(template_json).map_err(|err| {
            FrostClickError::with_detail(ErrorCode::InvalidInput, format!("template: {err}"))
        })?;
        let created =
            create_text_in_dir_fd(dir_fd as RawFd, &template, DEFAULT_MAX_CREATE_ATTEMPTS)?;
        Ok(ok_buffer(created))
    })
}

/// # Safety
/// Must be called at most once for each `FrostClickBuffer` returned by this library.
#[no_mangle]
pub unsafe extern "C" fn frostclick_free_buffer(buf: FrostClickBuffer) {
    if !buf.ptr.is_null() && buf.len > 0 {
        let slice_ptr = std::ptr::slice_from_raw_parts_mut(buf.ptr, buf.len);
        drop(Box::from_raw(slice_ptr));
    }
}

#[cfg(test)]
mod tests {
    use std::fs;
    use std::os::fd::AsRawFd;

    use serde_json::Value;
    use tempfile::TempDir;

    use super::*;

    unsafe fn decode_and_free(buf: FrostClickBuffer) -> Value {
        assert!(!buf.ptr.is_null());
        assert!(buf.len > 0);
        let slice = std::slice::from_raw_parts(buf.ptr, buf.len);
        let val: Value = serde_json::from_slice(slice).unwrap();
        frostclick_free_buffer(buf);
        val
    }

    #[test]
    fn abi_version_and_version_envelope() {
        assert_eq!(frostclick_abi_version(), 1);
        let v = unsafe { decode_and_free(frostclick_version()) };
        assert_eq!(v["ok"], true);
        assert_eq!(v["data"]["abiVersion"], 1);
        assert_eq!(v["data"]["coreSchemaVersion"], 1);
    }

    #[test]
    fn rejects_null_oversized_and_bad_utf8() {
        let v1 = unsafe {
            decode_and_free(frostclick_build_menu(
                std::ptr::null(),
                0,
                std::ptr::null(),
                0,
            ))
        };
        assert_eq!(v1["ok"], false);
        assert_eq!(v1["error"]["code"], "INVALID_INPUT");

        let dummy = b"{}";
        let v2 = unsafe {
            decode_and_free(frostclick_build_menu(
                dummy.as_ptr(),
                MAX_FFI_INPUT_BYTES + 1,
                dummy.as_ptr(),
                dummy.len(),
            ))
        };
        assert_eq!(v2["ok"], false);
        assert_eq!(v2["error"]["code"], "INVALID_INPUT");

        let bad_utf8 = [0xff_u8, 0xfe_u8];
        let v3 = unsafe {
            decode_and_free(frostclick_build_menu(
                bad_utf8.as_ptr(),
                bad_utf8.len(),
                dummy.as_ptr(),
                dummy.len(),
            ))
        };
        assert_eq!(v3["ok"], false);
        assert_eq!(v3["error"]["code"], "INVALID_INPUT");

        // Freeing an empty buffer must be a safe no-op
        unsafe {
            frostclick_free_buffer(FrostClickBuffer {
                ptr: std::ptr::null_mut(),
                len: 0,
            });
        }
    }

    #[test]
    fn fixtures_parity_via_ffi_and_fd_create() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .parent()
            .unwrap()
            .parent()
            .unwrap();
        let fixtures = root.join("fixtures");

        let snap = fs::read(fixtures.join("snapshot_default.json")).unwrap();
        let cases = [
            (
                "context_container_empty.json",
                "expected/menu_container_empty.json",
            ),
            (
                "context_single_folder.json",
                "expected/menu_single_folder.json",
            ),
            ("context_single_file.json", "expected/menu_single_file.json"),
            ("context_multi_mixed.json", "expected/menu_multi_mixed.json"),
            ("context_no_target.json", "expected/menu_no_target.json"),
        ];

        for (ctx_file, expected_file) in cases {
            let ctx = fs::read(fixtures.join(ctx_file)).unwrap();
            let got = unsafe {
                decode_and_free(frostclick_build_menu(
                    snap.as_ptr(),
                    snap.len(),
                    ctx.as_ptr(),
                    ctx.len(),
                ))
            };
            assert_eq!(got["ok"], true, "failed for {ctx_file}");
            let expected: Value =
                serde_json::from_slice(&fs::read(fixtures.join(expected_file)).unwrap()).unwrap();
            assert_eq!(got["data"], expected, "mismatch for {ctx_file}");
        }

        let compact_snap = fs::read(fixtures.join("snapshot_compact.json")).unwrap();
        let folder_ctx = fs::read(fixtures.join("context_single_folder.json")).unwrap();
        let got_compact = unsafe {
            decode_and_free(frostclick_build_menu(
                compact_snap.as_ptr(),
                compact_snap.len(),
                folder_ctx.as_ptr(),
                folder_ctx.len(),
            ))
        };
        assert_eq!(got_compact["ok"], true);
        let expected_compact: Value = serde_json::from_slice(
            &fs::read(fixtures.join("expected/menu_compact_folder.json")).unwrap(),
        )
        .unwrap();
        assert_eq!(got_compact["data"], expected_compact);

        // Test create_text_at_fd
        let dir = TempDir::new().unwrap();
        let dir_file = fs::File::open(dir.path()).unwrap();
        let tpl =
            r#"{"id":"md","stem":"未命名","suffix":"md","body":"hello","revealInFinder":true}"#
                .as_bytes();
        let res1 = unsafe {
            decode_and_free(frostclick_create_text_at_fd(
                dir_file.as_raw_fd(),
                tpl.as_ptr(),
                tpl.len(),
            ))
        };
        assert_eq!(res1["ok"], true);
        assert_eq!(res1["data"]["filename"], "未命名.md");
    }
}
