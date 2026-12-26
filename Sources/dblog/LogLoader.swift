import Foundation

enum JailbreakPaths {
    /// Rootless (Dopamine / palera1n rootless) keeps the bootstrap under
    /// /var/jb; rootful keeps it at /. Probe both, plus the plain /var/log
    /// locations some bootstraps symlink to.
    static var roots: [String] { ["/var/jb", ""] }

    static var aptHistory: [String] {
        roots.flatMap { r in
            ["\(r)/var/log/apt/history.log", "\(r)/var/log/apt/history.log.1"]
        } + ["/var/log/apt/history.log"]
    }
    static var dpkgLog: [String] {
        roots.map { "\($0)/var/log/dpkg.log" } + ["/var/log/dpkg.log"]
    }
    static var preferenceDirs: [String] {
        ["/var/mobile/Library/Preferences",
         "/var/jb/var/mobile/Library/Preferences",
         "/var/jb/Library/Preferences"]
    }
}

enum LogLoader {
    static func load() -> LoadResult {
        var result = LoadResult()
        var seen = Set<String>()

        func ingest(_ events: [TimelineEvent]) {
            for e in events where seen.insert(e.id).inserted {
                result.events.append(e)
            }
        }
        func readFirst(_ paths: [String], label: String,
                       parse: (String, String) -> [TimelineEvent]) {
            var found = false
            for path in paths {
                if let text = try? String(contentsOfFile: path, encoding: .utf8) {
                    found = true
                    result.sources.append(SourceStatus(
                        path: path, readable: true, note: label))
                    ingest(parse(text, path))
                }
            }
            if !found {
                result.sources.append(SourceStatus(
                    path: paths.first ?? label, readable: false,
                    note: "\(label): not found or no permission (needs jailbreak + no-sandbox entitlement)"))
                result.warnings.append("\(label)  could not be read; timeline may be incomplete.")
            }
        }

        readFirst(JailbreakPaths.aptHistory, label: "apt history") {
            AptHistoryParser.parse($0, sourcePath: $1)
        }
        // dpkg.log largely duplicates apt history; only use it as a fallback
        // so the timeline is not doubled.
        if result.events.isEmpty {
            readFirst(JailbreakPaths.dpkgLog, label: "dpkg log") {
                DpkgLogParser.parse($0, sourcePath: $1)
            }
        }

        let (snapshot, statuses) = PreferenceWatcher.scan(
            directories: JailbreakPaths.preferenceDirs)
        result.sources.append(contentsOf: statuses)
        ingest(PreferenceWatcher.diffAndSave(current: snapshot))

        result.events.sort { $0.date > $1.date }
        return result
    }
}
