import Foundation

enum DateParse {
    static func apt(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd  HH:mm:ss"
        if let d = f.date(from: s) { return d }
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.date(from: s)
    }
}

enum AptHistoryParser {
    /// Parses apt's history.log blocks:
    ///   Start-Date: 2026-12-26  17:00:00
    ///   Commandline: apt-get install foo
    ///   Install: com.example.foo:iphoneos-arm64 (1.0)
    ///   Upgrade: com.example.bar:iphoneos-arm64 (1.0, 1.1)
    ///   Remove: com.example.baz:iphoneos-arm64 (2.0)
    ///   End-Date: ...
    static func parse(_ text: String, sourcePath: String) -> [TimelineEvent] {
        var events: [TimelineEvent] = []
        var date: Date?
        var command = ""
        var block: [String] = []

        func flush() {
            guard let date else { return }
            for line in block {
                for (prefix, kind) in [("Install:", EventKind.install),
                                       ("Upgrade:", .upgrade),
                                       ("Remove:", .remove),
                                       ("Purge:", .purge),
                                       ("Reinstall:", .reinstall)] {
                    guard line.hasPrefix(prefix) else { continue }
                    let rest = String(line.dropFirst(prefix.count))
                    for item in splitTopLevel(rest) {
                        let (pkg, versions) = parseItem(item)
                        guard !pkg.isEmpty else { continue }
                        var finalKind = kind
                        var detail = versions
                        if kind == .upgrade {
                            let parts = versions.split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespaces) }
                            if parts.count == 2 {
                                detail = "\(parts[0]) → \(parts[1])"
                                if parts[1].compare(parts[0], options: .numeric) == .orderedAscending {
                                    finalKind = .downgrade
                                }
                            }
                        }
                        if !command.isEmpty { detail += detail.isEmpty ? command : "\n\(command)" }
                        events.append(TimelineEvent(
                            date: date, kind: finalKind, title: pkg,
                            detail: detail, packageID: pkg,
                            sourcePath: sourcePath, raw: line))
                    }
                }
            }
        }

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("Start-Date:") {
                flush(); block = []; command = ""
                date = DateParse.apt(String(line.dropFirst("Start-Date:".count))
                    .trimmingCharacters(in: .whitespaces))
            } else if line.hasPrefix("Commandline:") {
                command = String(line.dropFirst("Commandline:".count))
                    .trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("End-Date:") {
                flush(); block = []; date = nil; command = ""
            } else if !line.isEmpty {
                block.append(line)
            }
        }
        flush()
        return events
    }

    static func splitTopLevel(_ s: String) -> [String] {
        var out: [String] = []; var depth = 0; var cur = ""
        for ch in s {
            if ch == "(" { depth += 1 }
            if ch == ")" { depth -= 1 }
            if ch == "," && depth == 0 {
                out.append(cur); cur = ""
            } else { cur.append(ch) }
        }
        if !cur.trimmingCharacters(in: .whitespaces).isEmpty { out.append(cur) }
        return out
    }

    static func parseItem(_ item: String) -> (String, String) {
        let t = item.trimmingCharacters(in: .whitespaces)
        guard let open = t.firstIndex(of: "("), t.hasSuffix(")") else {
            return (stripArch(t), "")
        }
        let name = String(t[..<open]).trimmingCharacters(in: .whitespaces)
        let versions = String(t[t.index(after: open)..<t.index(before: t.endIndex)])
        return (stripArch(name), versions)
    }

    static func stripArch(_ s: String) -> String {
        s.split(separator: ":").first.map(String.init) ?? s
    }
}

enum DpkgLogParser {
    /// dpkg.log lines: "2026-12-26 17:00:01 install pkg:arm64 <none> 1.0"
    /// Status/configure/trigproc lines are noise for a timeline and skipped.
    static func parse(_ text: String, sourcePath: String) -> [TimelineEvent] {
        var events: [TimelineEvent] = []
        let actions: [String: EventKind] = [
            "install": .install, "remove": .remove, "purge": .purge,
            "upgrade": .upgrade, "downgrade": .downgrade,
        ]
        for line in text.components(separatedBy: .newlines) {
            let parts = line.split(separator: " ").map(String.init)
            guard parts.count >= 6, let kind = actions[parts[2]],
                  let date = DateParse.apt("\(parts[0]) \(parts[1])") else { continue }
            let pkg = AptHistoryParser.stripArch(parts[3])
            let detail = parts[4] == "<none>" ? parts[5] : "\(parts[4]) → \(parts[5])"
            events.append(TimelineEvent(date: date, kind: kind, title: pkg,
                                        detail: detail, packageID: pkg,
                                        sourcePath: sourcePath, raw: line))
        }
        return events
    }
}
