import Foundation

enum EventKind: String, Codable, CaseIterable, Identifiable {
    case install, remove, purge, upgrade, downgrade, reinstall, setting, source
    var id: String { rawValue }
    var label: String {
        switch self {
        case .install: return "安裝"
        case .remove: return "刪除"
        case .purge: return "清除"
        case .upgrade: return "升級"
        case .downgrade: return "降級"
        case .reinstall: return "重裝"
        case .setting: return "設定"
        case .source: return "來源"
        }
    }
    var symbol: String {
        switch self {
        case .install: return "arrow.down.circle.fill"
        case .remove, .purge: return "trash.circle.fill"
        case .upgrade: return "arrow.up.circle.fill"
        case .downgrade: return "arrow.down.right.circle.fill"
        case .reinstall: return "arrow.clockwise.circle.fill"
        case .setting: return "slider.horizontal.3"
        case .source: return "tray.full.fill"
        }
    }
}

struct TimelineEvent: Identifiable, Codable, Hashable {
    var id: String
    var date: Date
    var kind: EventKind
    var title: String
    var detail: String
    var packageID: String?
    var sourcePath: String
    var raw: String

    init(date: Date, kind: EventKind, title: String, detail: String,
         packageID: String? = nil, sourcePath: String, raw: String) {
        self.date = date; self.kind = kind; self.title = title
        self.detail = detail; self.packageID = packageID
        self.sourcePath = sourcePath; self.raw = raw
        self.id = "\(date.timeIntervalSince1970)|\(kind.rawValue)|\(title)|\(detail)|\(sourcePath)"
    }
}

struct SourceStatus: Identifiable, Hashable {
    var id: String { path }
    var path: String
    var readable: Bool
    var note: String
}

struct LoadResult {
    var events: [TimelineEvent] = []
    var sources: [SourceStatus] = []
    var warnings: [String] = []
}
