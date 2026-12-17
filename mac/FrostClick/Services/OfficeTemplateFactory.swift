import Darwin
import Foundation

/// Creates binary, Office (OOXML), or user-imported template files safely without ever
/// overwriting existing files or following symlinks (`O_CREAT | O_EXCL | O_NOFOLLOW`).
enum OfficeTemplateFactory {
    static func createFile(
        in directory: URL,
        template: NewFileTemplateItem,
        overrideFullName: String? = nil,
        store: SharedContainerStore
    ) throws -> URL {
        let candidatePair: (stem: String, suffix: String)
        if let overrideFullName {
            candidatePair = splitFilename(overrideFullName)
        } else {
            candidatePair = (template.defaultStem, template.suffix)
        }

        let cleanStem = try sanitizedStem(candidatePair.stem)
        let cleanSuffix = candidatePair.suffix.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))

        let payloadData = try buildPayloadData(for: template, store: store)

        for attempt in 1...500 {
            let base = attempt == 1 ? cleanStem : "\(cleanStem) \(attempt)"
            let filename = cleanSuffix.isEmpty ? base : "\(base).\(cleanSuffix)"
            let destURL = directory.appendingPathComponent(filename, isDirectory: false)

            let fd = Darwin.open(
                destURL.path,
                O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC,
                0o644
            )
            if fd < 0 {
                let err = errno
                if err == EEXIST { continue }
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(err))
            }

            let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            do {
                try handle.write(contentsOf: payloadData)
                try handle.synchronize()
                return destURL
            } catch {
                try? FileManager.default.removeItem(at: destURL)
                throw error
            }
        }

        throw FrostClickErrorDTO.local(
            "NAME_CONFLICT",
            zh: "重名文件数量过多，无法自动创建。",
            recoveryZh: "请清理目录中的同名文件后重试。",
            en: "Too many filename conflicts.",
            recoveryEn: "Clean up conflicting files and retry."
        )
    }

    private static func splitFilename(_ raw: String) -> (String, String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let dot = trimmed.lastIndex(of: "."), dot != trimmed.startIndex else {
            return (trimmed, "")
        }
        let stem = String(trimmed[..<dot])
        let suffix = String(trimmed[trimmed.index(after: dot)...])
        return (stem, suffix)
    }

    private static func sanitizedStem(_ stem: String) throws -> String {
        let trimmed = stem.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "." || trimmed == ".." ||
            trimmed.contains("/") || trimmed.contains("\\") || trimmed.contains(":") || trimmed.contains("\0") {
            throw FrostClickErrorDTO.local(
                "INVALID_NAME",
                zh: "文件名不合法（禁止空名称、斜杠、冒号、点号或控制字符）。",
                recoveryZh: "请输入合法的单个文件名。",
                en: "Invalid filename.",
                recoveryEn: "Enter a valid single filename."
            )
        }
        return trimmed
    }

    private static func buildPayloadData(for template: NewFileTemplateItem, store: SharedContainerStore) throws -> Data {
        switch template.kind {
        case .importedFile:
            if let rel = template.importedRelativePath,
               let dir = try? store.templatesDirectoryURL() {
                let fileURL = dir.appendingPathComponent(rel)
                if FileManager.default.fileExists(atPath: fileURL.path) {
                    return try Data(contentsOf: fileURL)
                }
            }
            return Data()
        case .officeDocx:
            return try buildMinimalOOXMLPackage(kind: .docx)
        case .officeXlsx:
            return try buildMinimalOOXMLPackage(kind: .xlsx)
        case .officePptx:
            return try buildMinimalOOXMLPackage(kind: .pptx)
        case .binaryStub, .text, .customPrompt:
            return Data(template.body.utf8)
        }
    }

    private enum OOXMLKind {
        case docx, xlsx, pptx
    }

    private static func buildMinimalOOXMLPackage(kind: OOXMLKind) throws -> Data {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-ooxml-\(UUID().uuidString)", isDirectory: true)
        let zipURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-ooxml-\(UUID().uuidString).zip")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: tmpDir)
            try? FileManager.default.removeItem(at: zipURL)
        }

        let relsDir = tmpDir.appendingPathComponent("_rels", isDirectory: true)
        try FileManager.default.createDirectory(at: relsDir, withIntermediateDirectories: true)

        switch kind {
        case .docx:
            let wordDir = tmpDir.appendingPathComponent("word", isDirectory: true)
            try FileManager.default.createDirectory(at: wordDir, withIntermediateDirectories: true)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
              <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
              <Default Extension="xml" ContentType="application/xml"/>
              <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
            </Types>
            """.write(to: tmpDir.appendingPathComponent("[Content_Types].xml"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
              <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
            </Relationships>
            """.write(to: relsDir.appendingPathComponent(".rels"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
              <w:body><w:p><w:r><w:t></w:t></w:r></w:p><w:sectPr/></w:body>
            </w:document>
            """.write(to: wordDir.appendingPathComponent("document.xml"), atomically: true, encoding: .utf8)

        case .xlsx:
            let xlDir = tmpDir.appendingPathComponent("xl", isDirectory: true)
            let xlRels = xlDir.appendingPathComponent("_rels", isDirectory: true)
            let sheetsDir = xlDir.appendingPathComponent("worksheets", isDirectory: true)
            try FileManager.default.createDirectory(at: xlRels, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: sheetsDir, withIntermediateDirectories: true)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
              <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
              <Default Extension="xml" ContentType="application/xml"/>
              <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
              <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
            </Types>
            """.write(to: tmpDir.appendingPathComponent("[Content_Types].xml"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
              <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
            </Relationships>
            """.write(to: relsDir.appendingPathComponent(".rels"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
              <sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets>
            </workbook>
            """.write(to: xlDir.appendingPathComponent("workbook.xml"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
              <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
            </Relationships>
            """.write(to: xlRels.appendingPathComponent("workbook.xml.rels"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData/></worksheet>
            """.write(to: sheetsDir.appendingPathComponent("sheet1.xml"), atomically: true, encoding: .utf8)

        case .pptx:
            let pptDir = tmpDir.appendingPathComponent("ppt", isDirectory: true)
            let pptRels = pptDir.appendingPathComponent("_rels", isDirectory: true)
            let slidesDir = pptDir.appendingPathComponent("slides", isDirectory: true)
            try FileManager.default.createDirectory(at: pptRels, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: slidesDir, withIntermediateDirectories: true)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
              <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
              <Default Extension="xml" ContentType="application/xml"/>
              <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
              <Override PartName="/ppt/slides/slide1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>
            </Types>
            """.write(to: tmpDir.appendingPathComponent("[Content_Types].xml"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
              <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
            </Relationships>
            """.write(to: relsDir.appendingPathComponent(".rels"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <p:presentation xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
              <p:sldIdLst><p:sldId id="256" r:id="rId1"/></p:sldIdLst>
            </p:presentation>
            """.write(to: pptDir.appendingPathComponent("presentation.xml"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
              <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide1.xml"/>
            </Relationships>
            """.write(to: pptRels.appendingPathComponent("presentation.xml.rels"), atomically: true, encoding: .utf8)
            try """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"><p:cSld><p:spTree/></p:cSld></p:sld>
            """.write(to: slidesDir.appendingPathComponent("slide1.xml"), atomically: true, encoding: .utf8)
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        proc.arguments = ["-c", "-k", "--norsrc", tmpDir.path, zipURL.path]
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        try proc.run()
        proc.waitUntilExit()
        return try Data(contentsOf: zipURL)
    }
}
