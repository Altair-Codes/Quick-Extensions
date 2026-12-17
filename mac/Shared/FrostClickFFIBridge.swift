import Foundation
import CFrostClickFFI

private struct FFIEnvelope<T: Decodable>: Decodable {
    let ok: Bool
    let data: T?
    let error: FrostClickErrorDTO?
}

public enum FrostClickFFIBridge {
    public static var abiVersion: UInt32 {
        frostclick_abi_version()
    }

    public static func version() -> Result<RustVersionDTO, FrostClickErrorDTO> {
        let buf = frostclick_version()
        return decodeAndFree(buf, as: RustVersionDTO.self)
    }

    public static func buildMenu(snapshot: ConfigSnapshotDTO, context: MenuContextDTO) -> Result<MenuModelDTO, FrostClickErrorDTO> {
        let encoder = JSONEncoder()
        guard let snapData = try? encoder.encode(snapshot),
              let ctxData = try? encoder.encode(context) else {
            return .failure(.local(
                "INVALID_INPUT",
                zh: "无法序列化菜单请求数据。",
                recoveryZh: "请检查配置数据后重试。",
                en: "Failed to encode menu input.",
                recoveryEn: "Verify configuration and retry."
            ))
        }
        return buildMenu(snapshotData: snapData, contextData: ctxData)
    }

    public static func buildMenu(snapshotData: Data, contextData: Data) -> Result<MenuModelDTO, FrostClickErrorDTO> {
        let buf: FrostClickBuffer = snapshotData.withUnsafeBytes { snapRaw in
            contextData.withUnsafeBytes { ctxRaw in
                let snapPtr = snapRaw.bindMemory(to: UInt8.self).baseAddress
                let ctxPtr = ctxRaw.bindMemory(to: UInt8.self).baseAddress
                return frostclick_build_menu(snapPtr, snapshotData.count, ctxPtr, contextData.count)
            }
        }
        return decodeAndFree(buf, as: MenuModelDTO.self)
    }

    public static func validateAction(request: ActionRequestDTO, latest: ConfigSnapshotDTO) -> Result<ActionPlanDTO, FrostClickErrorDTO> {
        let encoder = JSONEncoder()
        guard let reqData = try? encoder.encode(request),
              let latestData = try? encoder.encode(latest) else {
            return .failure(.local(
                "INVALID_INPUT",
                zh: "无法序列化动作校验请求。",
                recoveryZh: "请重试。",
                en: "Failed to encode validation request.",
                recoveryEn: "Retry."
            ))
        }
        let buf: FrostClickBuffer = reqData.withUnsafeBytes { reqRaw in
            latestData.withUnsafeBytes { latestRaw in
                let reqPtr = reqRaw.bindMemory(to: UInt8.self).baseAddress
                let latestPtr = latestRaw.bindMemory(to: UInt8.self).baseAddress
                return frostclick_validate_action(reqPtr, reqData.count, latestPtr, latestData.count)
            }
        }
        return decodeAndFree(buf, as: ActionPlanDTO.self)
    }

    public static func createTextAtFD(dirFD: Int32, template: TemplateDefDTO) -> Result<CreatedFileDTO, FrostClickErrorDTO> {
        let encoder = JSONEncoder()
        guard let tplData = try? encoder.encode(template) else {
            return .failure(.local(
                "INVALID_INPUT",
                zh: "无法序列化文本模板。",
                recoveryZh: "请检查模板设置后重试。",
                en: "Failed to encode template.",
                recoveryEn: "Check template settings and retry."
            ))
        }
        let buf: FrostClickBuffer = tplData.withUnsafeBytes { tplRaw in
            let tplPtr = tplRaw.bindMemory(to: UInt8.self).baseAddress
            return frostclick_create_text_at_fd(dirFD, tplPtr, tplData.count)
        }
        return decodeAndFree(buf, as: CreatedFileDTO.self)
    }

    private static func decodeAndFree<T: Decodable>(_ buffer: FrostClickBuffer, as type: T.Type) -> Result<T, FrostClickErrorDTO> {
        defer { frostclick_free_buffer(buffer) }

        guard let ptr = buffer.ptr, buffer.len > 0 else {
            return .failure(.local(
                "IO_ERROR",
                zh: "Rust 核心返回空缓冲区。",
                recoveryZh: "请检查核心库版本后重试。",
                en: "Rust core returned an empty buffer.",
                recoveryEn: "Verify core library linkage and retry."
            ))
        }

        let data = Data(bytes: ptr, count: buffer.len)
        do {
            let envelope = try JSONDecoder().decode(FFIEnvelope<T>.self, from: data)
            if envelope.ok, let value = envelope.data {
                return .success(value)
            }
            if let error = envelope.error {
                return .failure(error)
            }
            return .failure(.local(
                "IO_ERROR",
                zh: "Rust 核心返回未知状态。",
                recoveryZh: "请重试。",
                en: "Rust core returned an unknown state.",
                recoveryEn: "Retry."
            ))
        } catch {
            return .failure(.local(
                "CORRUPT_CONFIG",
                zh: "无法解码 Rust 核心返回的数据。",
                recoveryZh: "请确认 Rust 与 Swift 契约版本一致。",
                en: "Failed to decode FFI JSON envelope.",
                recoveryEn: "Ensure Rust and Swift contract versions match.",
                detail: error.localizedDescription
            ))
        }
    }
}
