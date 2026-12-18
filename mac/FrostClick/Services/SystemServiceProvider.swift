import AppKit
import Foundation

final class SystemServiceProvider: NSObject {
    var onReceiveFiles: (([URL]) -> Void)?

    @objc func handleOpenAtService(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urls = extractFileURLs(from: pboard)
        guard !urls.isEmpty else {
            error.pointee = "快捷扩展（Quick-Extensions）未从系统服务粘贴板收到有效的文件或文件夹路径。" as NSString
            return
        }
        DispatchQueue.main.async { [weak self] in
            self?.onReceiveFiles?(urls)
        }
    }

    private func extractFileURLs(from pboard: NSPasteboard) -> [URL] {
        if let objects = pboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL], !objects.isEmpty {
            return objects
        }

        if let paths = pboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] {
            return paths.map { URL(fileURLWithPath: $0) }
        }
        return []
    }
}
