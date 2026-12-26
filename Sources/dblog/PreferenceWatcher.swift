import Foundation

/// There is no system-wide "settings changed" log on iOS, so dblog keeps its
/// own snapshot of preference plists and diffs it on each launch/refresh.
/// Values are never stored or shown: only key names, value types and a short
/// hash, so tokens/passwords inside plists do not leak into exports.
struct PrefSnapshot: Codable {
    struct Entry: Codable {
        var modified: Date
        var keys: [String: String] // key -> "type:hash"
    }
    var takenAt: Date
    var files: [String: Entry]
}

enum PreferenceWatcher {
    static var snapshotURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("dblog-pref-snapshot.json")
    }

    static func scan(directories: [String]) -> (snapshot: PrefSnapshot, statuses: [SourceStatus]) {
        var files: [String: PrefSnapshot.Entry] = [:]
        var statuses: [SourceStatus] = []
        let fm = FileManager.default
        for dir in directories {
            let names = (try? fm.contentsOfDirectory(atPath: dir)) ?? []
            statuses.append(SourceStatus(path: dir, readable: !names.isEmpty,
                                         note: names.isEmpty ? "missing or no permission" : "\(names.count) items"))
            for name in names where name.hasSuffix(".plist") {
                let path = (dir as NSString).appendingPathComponent(name)
                guard let data = fm.contents(atPath: path),
                      let obj = try? PropertyListSerialization.propertyList(
                        from: data, options: [], format: nil),
                      let dict = obj as? [String: Any] else { continue }
                let attrs = try? fm.attributesOfItem(atPath: path)
                let mtime = (attrs?[.modificationDate] as? Date) ?? Date()
                var keys: [String: String] = [:]
                for (k, v) in dict { keys[k] = fingerprint(v) }
                files[path] = .init(modified: mtime, keys: keys)
            }
        }
        return (PrefSnapshot(takenAt: Date(), files: files), statuses)
    }

    /// Returns setting-change events since the previous snapshot and saves the
    /// new one. First run only establishes a baseline (no invented history),
    /// but reports each plist's last-modified time as a "source" hint.
    static func diffAndSave(current: PrefSnapshot) -> [TimelineEvent] {
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        defer {
            if let data = try? encoder.encode(current) {
                try? data.write(to: snapshotURL, options: .atomic)
            }
        }
        guard let data = try? Data(contentsOf: snapshotURL),
              let old = try? decoder.decode(PrefSnapshot.self, from: data) else {
            return current.files.map { path, entry in
                TimelineEvent(date: entry.modified, kind: .source,
                              title: (path as NSString).lastPathComponent,
                              detail: "Baseline scan (\(entry.keys.count)  keys); later changes will be recorded",
                              sourcePath: path, raw: path)
            }
        }
        var events: [TimelineEvent] = []
        for (path, entry) in current.files {
            let name = (path as NSString).lastPathComponent
            guard let before = old.files[path] else {
                events.append(TimelineEvent(date: entry.modified, kind: .setting,
                    title: name, detail: "New preference file (\(entry.keys.count)  keys)",
                    sourcePath: path, raw: path)); continue
            }
            var changes: [String] = []
            for k in entry.keys.keys.sorted() {
                if before.keys[k] == nil { changes.append("+ \(k)") }
                else if before.keys[k] != entry.keys[k] { changes.append("~ \(k)") }
            }
            for k in before.keys.keys.sorted() where entry.keys[k] == nil {
                changes.append("- \(k)")
            }
            if !changes.isEmpty {
                events.append(TimelineEvent(date: entry.modified, kind: .setting,
                    title: name, detail: changes.joined(separator: "\n"),
                    sourcePath: path, raw: changes.joined(separator: ", ")))
            }
        }
        for path in old.files.keys where current.files[path] == nil {
            events.append(TimelineEvent(date: current.takenAt, kind: .setting,
                title: (path as NSString).lastPathComponent,
                detail: "Preference file was deleted", sourcePath: path, raw: path))
        }
        return events
    }

    static func fingerprint(_ value: Any) -> String {
        let type = String(describing: type(of: value))
        let repr: String
        if let data = value as? Data { repr = "data:\(data.count)" }
        else if value is [Any] || value is [String: Any] {
            let d = (try? PropertyListSerialization.data(
                fromPropertyList: value, format: .binary, options: 0)) ?? Data()
            repr = "plist:\(d.count):\(fnv(d))"
        } else { repr = String(describing: value) }
        return "\(type):\(fnv(Data(repr.utf8)))"
    }

    static func fnv(_ data: Data) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for b in data { hash ^= UInt64(b); hash &*= 0x100000001b3 }
        return String(hash, radix: 16)
    }
}
