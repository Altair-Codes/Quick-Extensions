import AppKit
import Foundation

enum FolderIconService {
    static func applyPreset(_ preset: FolderIconPreset, to folderURLs: [URL]) -> Int {
        let icon = FolderIconRenderer.renderFolderPresetIcon(preset, size: 512)
        var count = 0
        for url in folderURLs {
            if NSWorkspace.shared.setIcon(icon, forFile: url.path, options: []) {
                count += 1
            }
        }
        return count
    }

    static func applyCustomIcon(relativePath: String, to folderURLs: [URL], store: SharedContainerStore) -> Int {
        guard let iconsDir = try? store.iconsDirectoryURL() else { return 0 }
        let fileURL = iconsDir.appendingPathComponent(relativePath)
        guard let icon = NSImage(contentsOf: fileURL) else { return 0 }
        var count = 0
        for url in folderURLs {
            if NSWorkspace.shared.setIcon(icon, forFile: url.path, options: []) {
                count += 1
            }
        }
        return count
    }

    static func resetIcon(on folderURLs: [URL]) -> Int {
        var count = 0
        for url in folderURLs {
            if NSWorkspace.shared.setIcon(nil, forFile: url.path, options: []) {
                count += 1
            }
        }
        return count
    }

    static func importCustomIconImage(from sourceURL: URL, store: SharedContainerStore) throws -> CustomFolderIconItem {
        guard let image = NSImage(contentsOf: sourceURL),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else {
            throw FrostClickErrorDTO.local(
                "INVALID_INPUT",
                zh: "无法读取所选图片文件。",
                recoveryZh: "请选择有效的 PNG、JPG 或 ICNS 图片。",
                en: "Unable to load selected image.",
                recoveryEn: "Choose a valid PNG, JPG, or ICNS file."
            )
        }

        // Normalize to 512x512 PNG
        let canvas = NSImage(size: NSSize(width: 512, height: 512))
        canvas.lockFocus()
        let srcSize = rep.size
        let scale = min(512.0 / max(1, srcSize.width), 512.0 / max(1, srcSize.height))
        let drawW = srcSize.width * scale
        let drawH = srcSize.height * scale
        let rect = NSRect(x: (512 - drawW) / 2, y: (512 - drawH) / 2, width: drawW, height: drawH)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
        canvas.unlockFocus()

        guard let outTiff = canvas.tiffRepresentation,
              let outRep = NSBitmapImageRep(data: outTiff),
              let pngData = outRep.representation(using: .png, properties: [:]) else {
            throw FrostClickErrorDTO.local(
                "IO_ERROR",
                zh: "无法转换图标为 PNG 格式。",
                recoveryZh: "请更换图片重试。",
                en: "Failed to convert icon to PNG.",
                recoveryEn: "Try a different image."
            )
        }

        let iconsDir = try store.iconsDirectoryURL()
        let id = UUID().uuidString
        let filename = "\(id).png"
        let destURL = iconsDir.appendingPathComponent(filename)
        try pngData.write(to: destURL, options: [.atomic])

        let label = sourceURL.deletingPathExtension().lastPathComponent
        return CustomFolderIconItem(id: id, name: label, relativePath: filename)
    }
}
