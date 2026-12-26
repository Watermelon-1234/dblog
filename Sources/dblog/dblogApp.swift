import SwiftUI

@main
struct dblogApp: App {
    var body: some Scene { WindowGroup { TimelineView() } }
}

@MainActor
final class TimelineStore: ObservableObject {
    @Published var events: [TimelineEvent] = []
    @Published var sources: [SourceStatus] = []
    @Published var warnings: [String] = []
    @Published var loading = false

    func refresh() {
        loading = true
        Task.detached(priority: .userInitiated) {
            let result = LogLoader.load()
            await MainActor.run {
                self.events = result.events
                self.sources = result.sources
                self.warnings = result.warnings
                self.loading = false
            }
        }
    }

    func exportText(_ events: [TimelineEvent]) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return events.map {
            "[\(f.string(from: $0.date))] [\($0.kind.label)] \($0.title)\n\($0.detail)"
        }.joined(separator: "\n\n")
    }
}

struct TimelineView: View {
    @StateObject private var store = TimelineStore()
    @State private var query = ""
    @State private var kind: EventKind?
    @State private var showSources = false
    @State private var shareText: String?
    @State private var expanded: Set<UUID> = []

    var filtered: [TimelineEvent] {
        store.events.filter { e in
            (kind == nil || e.kind == kind) &&
            (query.isEmpty || e.title.localizedCaseInsensitiveContains(query)
             || e.detail.localizedCaseInsensitiveContains(query))
        }
    }
    var grouped: [(String, [TimelineEvent])] {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd EEE"
        f.locale = Locale(identifier: "zh_TW")
        return Dictionary(grouping: filtered) { f.string(from: $0.date) }
            .sorted { $0.key > $1.key }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                filterBar
                if store.loading && store.events.isEmpty {
                    Spacer(); ProgressView("Loading records…"); Spacer()
                } else if filtered.isEmpty {
                    Spacer()
                    Text("No matching records").foregroundColor(.secondary)
                    if let w = store.warnings.first {
                        Text(w).font(.footnote).foregroundColor(.orange)
                            .multilineTextAlignment(.center).padding()
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(grouped, id: \.0) { day, items in
                                Text(day)
                                    .font(.headline)
                                    .padding(.top, 18).padding(.bottom, 10)
                                ForEach(Array(items.enumerated()), id: \.element.id) { index, event in
                                    TimelineCard(event: event,
                                                 isFirst: index == 0,
                                                 isLast: index == items.count - 1,
                                                 expanded: expanded.contains(event.id)) {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            if expanded.contains(event.id) {
                                                expanded.remove(event.id)
                                            } else {
                                                expanded.insert(event.id)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                    .background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle("dblog")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showSources = true } label: {
                        Image(systemName: "folder.badge.questionmark")
                    }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { shareText = store.exportText(filtered) } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Button { store.refresh() } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .searchable(text: $query, prompt: "Search packages or setting keys")
            .sheet(isPresented: $showSources) { SourcesView(sources: store.sources) }
            .sheet(item: Binding(get: { shareText.map(ShareItem.init) },
                                 set: { shareText = $0?.text })) { item in
                ShareSheet(text: item.text)
            }
            .onAppear { if store.events.isEmpty { store.refresh() } }
        }
        .navigationViewStyle(.stack)
    }

    var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                chip("All", selected: kind == nil) { kind = nil }
                ForEach(EventKind.allCases) { k in
                    chip(k.label, selected: kind == k) { kind = k }
                }
            }.padding(.horizontal).padding(.vertical, 8)
        }
    }
    func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(selected ? Color.accentColor : Color.secondary.opacity(0.15))
                .foregroundColor(selected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}

struct TimelineCard: View {
    let event: TimelineEvent
    let isFirst: Bool
    let isLast: Bool
    let expanded: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            rail
            card
        }
    }

    // Vertical line with a node for this event, continuous across cards.
    var rail: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(isFirst ? Color.clear : Color.secondary.opacity(0.35))
                .frame(width: 2, height: 14)
            ZStack {
                Circle().fill(color).frame(width: 26, height: 26)
                Image(systemName: event.kind.symbol)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
            }
            Rectangle()
                .fill(isLast ? Color.clear : Color.secondary.opacity(0.35))
                .frame(width: 2)
                .frame(maxHeight: .infinity)
        }
        .frame(width: 26)
    }

    var card: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(event.title).font(.subheadline).bold()
                Spacer(minLength: 0)
                Text(event.kind.label)
                    .font(.caption2).bold()
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(color.opacity(0.15))
                    .foregroundColor(color)
                    .clipShape(Capsule())
            }
            Text(event.detail)
                .font(.caption).foregroundColor(.secondary)
                .lineLimit(expanded ? nil : 2)
            if expanded {
                Divider()
                Text(event.raw)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(.secondary)
                Text(event.sourcePath)
                    .font(.caption2).foregroundColor(.secondary)
            }
            HStack {
                Text(event.date, style: .time)
                    .font(.caption2).foregroundColor(.secondary)
                Spacer()
                HStack(spacing: 2) {
                    Text(expanded ? "Collapse" : "Expand")
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                }
                .font(.caption2).foregroundColor(.accentColor)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(color.opacity(0.25), lineWidth: 1)
        )
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
    }

    var color: Color {
        switch event.kind {
        case .install: return .green
        case .remove, .purge: return .red
        case .upgrade: return .blue
        case .downgrade: return .orange
        case .setting: return .purple
        default: return .gray
        }
    }
}

struct EventDetail: View {
    let event: TimelineEvent
    func row(_ label: String, _ value: String) -> some View {
        HStack { Text(label); Spacer(); Text(value).foregroundColor(.secondary) }
    }
    var body: some View {
        List {
            Section("Event") {
                row("Type", event.kind.label)
                row("Time", event.date.formatted())
                if let pkg = event.packageID { row("Package", pkg) }
            }
            Section("Details") { Text(event.detail).font(.callout) }
            Section("Raw record") {
                Text(event.raw).font(.system(.caption, design: .monospaced))
                Text(event.sourcePath).font(.caption2).foregroundColor(.secondary)
            }
        }.navigationTitle(event.title)
    }
}

struct SourcesView: View {
    let sources: [SourceStatus]
    var body: some View {
        NavigationView {
            List(sources) { s in
                HStack {
                    Image(systemName: s.readable ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundColor(s.readable ? .green : .red)
                    VStack(alignment: .leading) {
                        Text(s.path).font(.system(.caption, design: .monospaced))
                        Text(s.note).font(.caption2).foregroundColor(.secondary)
                    }
                }
            }.navigationTitle("Data Sources")
        }
    }
}

struct ShareItem: Identifiable { let text: String; var id: String { text } }

struct ShareSheet: UIViewControllerRepresentable {
    let text: String
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text], applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
