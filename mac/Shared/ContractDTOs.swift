import Foundation

public enum LocalePreference: Codable, Equatable, Sendable {
    case zhHans
    case en
    case unknown(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "zhHans": self = .zhHans
        case "en": self = .en
        default: self = .unknown(raw)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .zhHans: try container.encode("zhHans")
        case .en: try container.encode("en")
        case .unknown(let raw): try container.encode(raw)
        }
    }
}

public enum ActionKindDTO: Codable, Equatable, Sendable {
    case createText
    case openApp
    case openTerminal
    case copyPath
    case copyFilename
    case addFavorite
    case openFavorite
    case openSettings
    case chooseTarget
    case unknown(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "createText": self = .createText
        case "openApp": self = .openApp
        case "openTerminal": self = .openTerminal
        case "copyPath": self = .copyPath
        case "copyFilename": self = .copyFilename
        case "addFavorite": self = .addFavorite
        case "openFavorite": self = .openFavorite
        case "openSettings": self = .openSettings
        case "chooseTarget": self = .chooseTarget
        default: self = .unknown(raw)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .createText: try container.encode("createText")
        case .openApp: try container.encode("openApp")
        case .openTerminal: try container.encode("openTerminal")
        case .copyPath: try container.encode("copyPath")
        case .copyFilename: try container.encode("copyFilename")
        case .addFavorite: try container.encode("addFavorite")
        case .openFavorite: try container.encode("openFavorite")
        case .openSettings: try container.encode("openSettings")
        case .chooseTarget: try container.encode("chooseTarget")
        case .unknown(let raw): try container.encode(raw)
        }
    }
}

public enum ItemKindDTO: Codable, Equatable, Sendable {
    case file
    case folder
    case unknown(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "file": self = .file
        case "folder": self = .folder
        default: self = .unknown(raw)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .file: try container.encode("file")
        case .folder: try container.encode("folder")
        case .unknown(let raw): try container.encode(raw)
        }
    }
}

public enum FavoriteStatusDTO: Codable, Equatable, Sendable {
    case ready
    case offline
    case needsAuth
    case missing
    case unknown(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "ready": self = .ready
        case "offline": self = .offline
        case "needsAuth": self = .needsAuth
        case "missing": self = .missing
        default: self = .unknown(raw)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .ready: try container.encode("ready")
        case .offline: try container.encode("offline")
        case .needsAuth: try container.encode("needsAuth")
        case .missing: try container.encode("missing")
        case .unknown(let raw): try container.encode(raw)
        }
    }
}

public enum MenuSourceDTO: Codable, Equatable, Sendable {
    case finderSync
    case finderToolbar
    case service
    case menuBar
    case preview
    case unknown(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "finderSync": self = .finderSync
        case "finderToolbar": self = .finderToolbar
        case "service": self = .service
        case "menuBar": self = .menuBar
        case "preview": self = .preview
        default: self = .unknown(raw)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .finderSync: try container.encode("finderSync")
        case .finderToolbar: try container.encode("finderToolbar")
        case .service: try container.encode("service")
        case .menuBar: try container.encode("menuBar")
        case .preview: try container.encode("preview")
        case .unknown(let raw): try container.encode(raw)
        }
    }
}

public enum TargetKindDTO: Codable, Equatable, Sendable {
    case containerEmpty
    case singleFolder
    case singleFile
    case multiSelect
    case noTarget
    case unknown(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "containerEmpty": self = .containerEmpty
        case "singleFolder": self = .singleFolder
        case "singleFile": self = .singleFile
        case "multiSelect": self = .multiSelect
        case "noTarget": self = .noTarget
        default: self = .unknown(raw)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .containerEmpty: try container.encode("containerEmpty")
        case .singleFolder: try container.encode("singleFolder")
        case .singleFile: try container.encode("singleFile")
        case .multiSelect: try container.encode("multiSelect")
        case .noTarget: try container.encode("noTarget")
        case .unknown(let raw): try container.encode(raw)
        }
    }
}

public struct MenuStyleConfigDTO: Codable, Equatable, Sendable {
    public var compactSubmenu: Bool
    public var maxPinned: Int

    public init(compactSubmenu: Bool = false, maxPinned: Int = 3) {
        self.compactSubmenu = compactSubmenu
        self.maxPinned = maxPinned
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        compactSubmenu = try c.decodeIfPresent(Bool.self, forKey: .compactSubmenu) ?? false
        maxPinned = try c.decodeIfPresent(Int.self, forKey: .maxPinned) ?? 3
    }
}

public struct ActionItemDTO: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var kind: ActionKindDTO
    public var refId: String?
    public var label: String?
    public var enabled: Bool
    public var pinned: Bool
    public var order: Int

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case refId = "ref"
        case label
        case enabled
        case pinned
        case order
    }

    public init(
        id: String,
        kind: ActionKindDTO,
        refId: String? = nil,
        label: String? = nil,
        enabled: Bool = true,
        pinned: Bool = false,
        order: Int = 0
    ) {
        self.id = id
        self.kind = kind
        self.refId = refId
        self.label = label
        self.enabled = enabled
        self.pinned = pinned
        self.order = order
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = try c.decode(ActionKindDTO.self, forKey: .kind)
        refId = try c.decodeIfPresent(String.self, forKey: .refId)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        order = try c.decodeIfPresent(Int.self, forKey: .order) ?? 0
    }
}

public struct TemplateDefDTO: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var label: String?
    public var stem: String
    public var suffix: String
    public var body: String
    public var revealInFinder: Bool

    public init(
        id: String,
        label: String? = nil,
        stem: String,
        suffix: String = "",
        body: String = "",
        revealInFinder: Bool = true
    ) {
        self.id = id
        self.label = label
        self.stem = stem
        self.suffix = suffix
        self.body = body
        self.revealInFinder = revealInFinder
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        stem = try c.decode(String.self, forKey: .stem)
        suffix = try c.decodeIfPresent(String.self, forKey: .suffix) ?? ""
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        revealInFinder = try c.decodeIfPresent(Bool.self, forKey: .revealInFinder) ?? true
    }
}

public struct AppDefDTO: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var label: String
    public var accepts: [ItemKindDTO]
    public var multi: Bool
    public var available: Bool

    public init(
        id: String,
        label: String,
        accepts: [ItemKindDTO] = [],
        multi: Bool = false,
        available: Bool = true
    ) {
        self.id = id
        self.label = label
        self.accepts = accepts
        self.multi = multi
        self.available = available
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = try c.decode(String.self, forKey: .label)
        accepts = try c.decodeIfPresent([ItemKindDTO].self, forKey: .accepts) ?? []
        multi = try c.decodeIfPresent(Bool.self, forKey: .multi) ?? false
        available = try c.decodeIfPresent(Bool.self, forKey: .available) ?? true
    }
}

public struct FavoriteDefDTO: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var label: String
    public var available: Bool
    public var status: FavoriteStatusDTO

    public init(id: String, label: String, available: Bool = true, status: FavoriteStatusDTO = .ready) {
        self.id = id
        self.label = label
        self.available = available
        self.status = status
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = try c.decode(String.self, forKey: .label)
        available = try c.decodeIfPresent(Bool.self, forKey: .available) ?? true
        status = try c.decodeIfPresent(FavoriteStatusDTO.self, forKey: .status) ?? .ready
    }
}

public struct ConfigSnapshotDTO: Codable, Equatable, Sendable {
    public var schemaVersion: UInt32
    public var revision: UInt64
    public var locale: LocalePreference
    public var menuStyle: MenuStyleConfigDTO
    public var actions: [ActionItemDTO]
    public var templates: [TemplateDefDTO]
    public var apps: [AppDefDTO]
    public var favorites: [FavoriteDefDTO]

    public init(
        schemaVersion: UInt32 = 1,
        revision: UInt64 = 1,
        locale: LocalePreference = .zhHans,
        menuStyle: MenuStyleConfigDTO = MenuStyleConfigDTO(),
        actions: [ActionItemDTO] = [],
        templates: [TemplateDefDTO] = [],
        apps: [AppDefDTO] = [],
        favorites: [FavoriteDefDTO] = []
    ) {
        self.schemaVersion = schemaVersion
        self.revision = revision
        self.locale = locale
        self.menuStyle = menuStyle
        self.actions = actions
        self.templates = templates
        self.apps = apps
        self.favorites = favorites
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(UInt32.self, forKey: .schemaVersion) ?? 1
        revision = try c.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0
        locale = try c.decodeIfPresent(LocalePreference.self, forKey: .locale) ?? .zhHans
        menuStyle = try c.decodeIfPresent(MenuStyleConfigDTO.self, forKey: .menuStyle) ?? MenuStyleConfigDTO()
        actions = try c.decodeIfPresent([ActionItemDTO].self, forKey: .actions) ?? []
        templates = try c.decodeIfPresent([TemplateDefDTO].self, forKey: .templates) ?? []
        apps = try c.decodeIfPresent([AppDefDTO].self, forKey: .apps) ?? []
        favorites = try c.decodeIfPresent([FavoriteDefDTO].self, forKey: .favorites) ?? []
    }

    public static func defaultProbeSnapshot() -> ConfigSnapshotDTO {
        ConfigSnapshotDTO(
            schemaVersion: 1,
            revision: 1,
            locale: FrostClickLocalization.currentSystemPreference(),
            menuStyle: MenuStyleConfigDTO(compactSubmenu: false, maxPinned: 3),
            actions: [
                ActionItemDTO(id: "new.md", kind: .createText, refId: "md", enabled: true, pinned: false, order: 10),
                ActionItemDTO(id: "new.txt", kind: .createText, refId: "txt", enabled: true, pinned: false, order: 11),
                ActionItemDTO(id: "new.json", kind: .createText, refId: "json", enabled: true, pinned: false, order: 12),
                ActionItemDTO(id: "open.primaryApp", kind: .openApp, refId: "primaryApp", enabled: true, pinned: true, order: 20),
                ActionItemDTO(id: "open.terminal", kind: .openTerminal, enabled: true, pinned: false, order: 30),
                ActionItemDTO(id: "copy.path", kind: .copyPath, enabled: true, pinned: false, order: 40),
                ActionItemDTO(id: "copy.name", kind: .copyFilename, enabled: true, pinned: false, order: 45),
                ActionItemDTO(id: "util.chooseTarget", kind: .chooseTarget, enabled: true, pinned: false, order: 90),
                ActionItemDTO(id: "util.openSettings", kind: .openSettings, enabled: true, pinned: false, order: 95)
            ],
            templates: [
                TemplateDefDTO(id: "md", label: "Markdown", stem: "未命名", suffix: "md", body: "", revealInFinder: true),
                TemplateDefDTO(id: "txt", label: "TXT", stem: "未命名", suffix: "txt", body: "", revealInFinder: true),
                TemplateDefDTO(id: "json", label: "JSON", stem: "未命名", suffix: "json", body: "{}\n", revealInFinder: true)
            ],
            apps: [],
            favorites: []
        )
    }
}

public struct ContextCapabilitiesDTO: Codable, Equatable, Sendable {
    public var canWrite: Bool
    public var terminalAvailable: Bool
    public var maxSubmenuDepth: UInt8

    public init(canWrite: Bool = true, terminalAvailable: Bool = true, maxSubmenuDepth: UInt8 = 2) {
        self.canWrite = canWrite
        self.terminalAvailable = terminalAvailable
        self.maxSubmenuDepth = maxSubmenuDepth
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        canWrite = try c.decodeIfPresent(Bool.self, forKey: .canWrite) ?? true
        terminalAvailable = try c.decodeIfPresent(Bool.self, forKey: .terminalAvailable) ?? true
        maxSubmenuDepth = try c.decodeIfPresent(UInt8.self, forKey: .maxSubmenuDepth) ?? 2
    }
}

public struct MenuContextDTO: Codable, Equatable, Sendable {
    public var source: MenuSourceDTO
    public var targetKind: TargetKindDTO
    public var selectionCount: Int
    public var itemKinds: [ItemKindDTO]
    public var capabilities: ContextCapabilitiesDTO

    public init(
        source: MenuSourceDTO,
        targetKind: TargetKindDTO,
        selectionCount: Int = 0,
        itemKinds: [ItemKindDTO] = [],
        capabilities: ContextCapabilitiesDTO = ContextCapabilitiesDTO()
    ) {
        self.source = source
        self.targetKind = targetKind
        self.selectionCount = selectionCount
        self.itemKinds = itemKinds
        self.capabilities = capabilities
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = try c.decodeIfPresent(MenuSourceDTO.self, forKey: .source) ?? .finderSync
        targetKind = try c.decode(TargetKindDTO.self, forKey: .targetKind)
        selectionCount = try c.decodeIfPresent(Int.self, forKey: .selectionCount) ?? 0
        itemKinds = try c.decodeIfPresent([ItemKindDTO].self, forKey: .itemKinds) ?? []
        capabilities = try c.decodeIfPresent(ContextCapabilitiesDTO.self, forKey: .capabilities) ?? ContextCapabilitiesDTO()
    }
}

public struct MenuNodeDTO: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var actionId: String?
    public var kind: ActionKindDTO?
    public var refId: String?
    public var label: String
    public var enabled: Bool
    public var reason: String?
    public var children: [MenuNodeDTO]

    enum CodingKeys: String, CodingKey {
        case id
        case actionId
        case kind
        case refId = "ref"
        case label
        case enabled
        case reason
        case children
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        actionId = try c.decodeIfPresent(String.self, forKey: .actionId)
        kind = try c.decodeIfPresent(ActionKindDTO.self, forKey: .kind)
        refId = try c.decodeIfPresent(String.self, forKey: .refId)
        label = try c.decode(String.self, forKey: .label)
        enabled = try c.decode(Bool.self, forKey: .enabled)
        reason = try c.decodeIfPresent(String.self, forKey: .reason)
        children = try c.decodeIfPresent([MenuNodeDTO].self, forKey: .children) ?? []
    }
}

public struct MenuModelDTO: Codable, Equatable, Sendable {
    public var schemaVersion: UInt32
    public var revision: UInt64
    public var targetKind: TargetKindDTO
    public var items: [MenuNodeDTO]
}

public struct ActionRequestDTO: Codable, Equatable, Sendable {
    public var requestId: String
    public var expectedRevision: UInt64
    public var actionId: String
    public var context: MenuContextDTO
    public var issuedAtEpochMs: UInt64
    public var nowEpochMs: UInt64
    public var maxAgeMs: UInt64

    public init(
        requestId: String,
        expectedRevision: UInt64,
        actionId: String,
        context: MenuContextDTO,
        issuedAtEpochMs: UInt64,
        nowEpochMs: UInt64,
        maxAgeMs: UInt64 = FrostClickConstants.requestMaxAgeMs
    ) {
        self.requestId = requestId
        self.expectedRevision = expectedRevision
        self.actionId = actionId
        self.context = context
        self.issuedAtEpochMs = issuedAtEpochMs
        self.nowEpochMs = nowEpochMs
        self.maxAgeMs = maxAgeMs
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        requestId = try c.decode(String.self, forKey: .requestId)
        expectedRevision = try c.decode(UInt64.self, forKey: .expectedRevision)
        actionId = try c.decode(String.self, forKey: .actionId)
        context = try c.decode(MenuContextDTO.self, forKey: .context)
        issuedAtEpochMs = try c.decode(UInt64.self, forKey: .issuedAtEpochMs)
        nowEpochMs = try c.decode(UInt64.self, forKey: .nowEpochMs)
        maxAgeMs = try c.decodeIfPresent(UInt64.self, forKey: .maxAgeMs) ?? FrostClickConstants.requestMaxAgeMs
    }
}

public enum ActionPlanDTO: Codable, Equatable, Sendable {
    case createText(actionId: String, template: TemplateDefDTO)
    case openApp(actionId: String, appId: String, label: String, multi: Bool)
    case openFolder(actionId: String, favoriteId: String, label: String)
    case openTerminal(actionId: String)
    case copyPath(actionId: String)
    case copyFilename(actionId: String)
    case addFavorite(actionId: String)
    case openSettings(actionId: String)
    case chooseTarget(actionId: String)

    enum CodingKeys: String, CodingKey {
        case planKind
        case actionId = "action_id"
        case template
        case appId = "app_id"
        case label
        case multi
        case favoriteId = "favorite_id"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try c.decode(String.self, forKey: .planKind)
        let actionId = try c.decode(String.self, forKey: .actionId)
        switch kind {
        case "createText":
            let template = try c.decode(TemplateDefDTO.self, forKey: .template)
            self = .createText(actionId: actionId, template: template)
        case "openApp":
            let appId = try c.decode(String.self, forKey: .appId)
            let label = try c.decode(String.self, forKey: .label)
            let multi = try c.decode(Bool.self, forKey: .multi)
            self = .openApp(actionId: actionId, appId: appId, label: label, multi: multi)
        case "openFolder":
            let favoriteId = try c.decode(String.self, forKey: .favoriteId)
            let label = try c.decode(String.self, forKey: .label)
            self = .openFolder(actionId: actionId, favoriteId: favoriteId, label: label)
        case "openTerminal":
            self = .openTerminal(actionId: actionId)
        case "copyPath":
            self = .copyPath(actionId: actionId)
        case "copyFilename":
            self = .copyFilename(actionId: actionId)
        case "addFavorite":
            self = .addFavorite(actionId: actionId)
        case "openSettings":
            self = .openSettings(actionId: actionId)
        case "chooseTarget":
            self = .chooseTarget(actionId: actionId)
        default:
            throw DecodingError.dataCorruptedError(forKey: .planKind, in: c, debugDescription: "Unknown planKind: \(kind)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .createText(actionId, template):
            try c.encode("createText", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
            try c.encode(template, forKey: .template)
        case let .openApp(actionId, appId, label, multi):
            try c.encode("openApp", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
            try c.encode(appId, forKey: .appId)
            try c.encode(label, forKey: .label)
            try c.encode(multi, forKey: .multi)
        case let .openFolder(actionId, favoriteId, label):
            try c.encode("openFolder", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
            try c.encode(favoriteId, forKey: .favoriteId)
            try c.encode(label, forKey: .label)
        case let .openTerminal(actionId):
            try c.encode("openTerminal", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
        case let .copyPath(actionId):
            try c.encode("copyPath", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
        case let .copyFilename(actionId):
            try c.encode("copyFilename", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
        case let .addFavorite(actionId):
            try c.encode("addFavorite", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
        case let .openSettings(actionId):
            try c.encode("openSettings", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
        case let .chooseTarget(actionId):
            try c.encode("chooseTarget", forKey: .planKind)
            try c.encode(actionId, forKey: .actionId)
        }
    }
}

public struct CreatedFileDTO: Codable, Equatable, Sendable {
    public var filename: String
    public var bytesWritten: Int
    public var revealInFinder: Bool
}

public struct RustVersionDTO: Codable, Equatable, Sendable {
    public var crateVersion: String
    public var abiVersion: UInt32
    public var coreSchemaVersion: UInt32
}

public struct FrostClickErrorDTO: Codable, Equatable, Error, Sendable {
    public var code: String
    public var messageZh: String
    public var recoveryZh: String
    public var messageEn: String
    public var recoveryEn: String
    public var detail: String?

    public static func local(_ code: String, zh: String, recoveryZh: String, en: String, recoveryEn: String, detail: String? = nil) -> FrostClickErrorDTO {
        FrostClickErrorDTO(code: code, messageZh: zh, recoveryZh: recoveryZh, messageEn: en, recoveryEn: recoveryEn, detail: detail)
    }
}
