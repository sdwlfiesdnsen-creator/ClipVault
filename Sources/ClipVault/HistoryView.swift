import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension Notification.Name {
    /// Панель показана — сфокусировать поиск и сбросить выделение
    static let clipVaultShown = Notification.Name("clipVaultShown")
}

struct HistoryView: View {
    @ObservedObject var store: ClipStore
    let watcher: ClipboardWatcher
    var closePopover: () -> Void

    @State private var query = ""
    @State private var copiedID: UUID?
    @State private var selected = 0
    @FocusState private var searchFocused: Bool

    // MARK: Данные

    private var filtered: [ClipItem] {
        guard !query.isEmpty else { return store.items }
        let q = query.lowercased()
        return store.items.filter { item in
            switch item.kind {
            case .image: return "image picture screenshot".contains(q)
            default: return item.content.lowercased().contains(q)
            }
        }
    }

    /// Секции: Pinned, потом по времени. Порядок айтемов сквозной — по нему ходит выделение.
    private var sections: [(title: String, items: [ClipItem])] {
        let f = filtered
        var result: [(String, [ClipItem])] = []
        let pinned = f.filter(\.pinned)
        if !pinned.isEmpty { result.append(("Pinned", pinned)) }

        let rest = f.filter { !$0.pinned }
        let cal = Calendar.current
        let today = rest.filter { cal.isDateInToday($0.date) }
        let yesterday = rest.filter { cal.isDateInYesterday($0.date) }
        let earlier = rest.filter { !cal.isDateInToday($0.date) && !cal.isDateInYesterday($0.date) }
        if !today.isEmpty { result.append(("Today", today)) }
        if !yesterday.isEmpty { result.append(("Yesterday", yesterday)) }
        if !earlier.isEmpty { result.append(("Earlier", earlier)) }
        return result
    }

    private var flat: [ClipItem] { sections.flatMap(\.items) }

    // MARK: Body

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if flat.isEmpty {
                emptyState
            } else {
                list
            }
            Divider()
            footer
        }
        .frame(width: 360, height: 480)
        .onReceive(NotificationCenter.default.publisher(for: .clipVaultShown)) { _ in
            query = ""
            selected = 0
            searchFocused = true
        }
        .onChange(of: query) { selected = 0 }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search history", text: $query)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.return) { copySelected(); return .handled }
                .onKeyPress(characters: CharacterSet(charactersIn: "123456789")) { press in
                    // ⌘1…⌘9 — вставить N-й; без ⌘ цифра идёт в поиск
                    guard press.modifiers.contains(.command),
                          let n = Int(String(press.characters)),
                          n - 1 < flat.count else { return .ignored }
                    copy(flat[n - 1])
                    return .handled
                }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func move(_ delta: Int) {
        guard !flat.isEmpty else { return }
        selected = min(max(selected + delta, 0), flat.count - 1)
    }

    private func copySelected() {
        guard flat.indices.contains(selected) else { return }
        copy(flat[selected])
    }

    // MARK: List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2, pinnedViews: []) {
                    ForEach(sections, id: \.title) { section in
                        Text(section.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.top, 8)
                            .padding(.bottom, 2)
                        ForEach(section.items) { item in
                            row(for: item)
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .onChange(of: selected) {
                guard flat.indices.contains(selected) else { return }
                proxy.scrollTo(flat[selected].id)
            }
        }
    }

    @ViewBuilder
    private func row(for item: ClipItem) -> some View {
        let index = flat.firstIndex(of: item)
        ClipRow(item: item,
                image: item.kind == .image ? store.image(for: item) : nil,
                isSelected: index == selected,
                justCopied: copiedID == item.id)
            .id(item.id)
            .contentShape(Rectangle())
            .onTapGesture { copy(item) }
            .onDrag { dragProvider(for: item) }
            .contextMenu {
                Button("Copy") { copy(item) }
                Button(item.pinned ? "Unpin" : "Pin") { store.togglePin(item) }
                if item.kind == .link, let url = URL(string: item.content) {
                    Button("Open in Browser") { NSWorkspace.shared.open(url) }
                }
                if item.kind == .file {
                    Button("Reveal in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting(item.fileURLs)
                    }
                }
                Divider()
                Button("Delete", role: .destructive) { store.delete(item) }
            }
    }

    private func dragProvider(for item: ClipItem) -> NSItemProvider {
        switch item.kind {
        case .text:
            return NSItemProvider(object: item.content as NSString)
        case .link:
            if let url = URL(string: item.content) {
                return NSItemProvider(object: url as NSURL)
            }
            return NSItemProvider(object: item.content as NSString)
        case .image:
            if let url = store.imageURL(for: item),
               let provider = NSItemProvider(contentsOf: url) {
                return provider
            }
            return NSItemProvider()
        case .file:
            if let first = item.fileURLs.first,
               let provider = NSItemProvider(contentsOf: first) {
                return provider
            }
            return NSItemProvider()
        }
    }

    private func copy(_ item: ClipItem) {
        watcher.copyToPasteboard(item)
        copiedID = item.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            closePopover()
            copiedID = nil
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: query.isEmpty ? "clipboard" : "magnifyingglass")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(.tertiary)
            Text(query.isEmpty ? "No history yet" : "No results")
                .font(.title3)
                .foregroundStyle(.secondary)
            if query.isEmpty {
                Text("Copy something and it will show up here")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Text("\(store.items.count) items")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Clear") { store.clear() }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
                .disabled(store.items.isEmpty)
                .padding(.leading, 10)
            Spacer()
            GlowToggle()
            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Quit ClipVault")
            .padding(.leading, 8)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - Row

private struct ClipRow: View {
    let item: ClipItem
    let image: NSImage?
    let isSelected: Bool
    let justCopied: Bool

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            iconView
            VStack(alignment: .leading, spacing: 3) {
                previewView
                subtitle
            }
            Spacer(minLength: 0)
            if justCopied {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .transition(.scale.combined(with: .opacity))
            } else if hovering {
                Image(systemName: "doc.on.doc")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.18)
                      : hovering ? Color.primary.opacity(0.07)
                      : Color.clear)
        )
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: justCopied)
        .onHover { hovering = $0 }
    }

    // Иконка слева: превью картинки, favicon ссылки, иконка файла или SF Symbol
    @ViewBuilder
    private var iconView: some View {
        switch item.kind {
        case .image:
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.1))
                    )
            } else {
                badge(symbol: "photo", tint: .purple)
            }
        case .file:
            if let first = item.fileURLs.first {
                Image(nsImage: NSWorkspace.shared.icon(forFile: first.path))
                    .resizable()
                    .frame(width: 36, height: 36)
            } else {
                badge(symbol: "doc", tint: .orange)
            }
        case .link:
            faviconBadge
        case .text:
            if item.looksLikeCode {
                badge(symbol: "chevron.left.forwardslash.chevron.right", tint: .green)
            } else {
                badge(symbol: "text.alignleft", tint: .secondary)
            }
        }
    }

    private var faviconBadge: some View {
        AsyncImage(url: URL(string: "https://www.google.com/s2/favicons?domain=\(item.linkDomain)&sz=64")) { phase in
            if let img = phase.image {
                img.resizable()
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .frame(width: 32, height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.blue.opacity(0.10))
                    )
            } else {
                badge(symbol: "link", tint: .blue)
            }
        }
    }

    private func badge(symbol: String, tint: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tint.opacity(0.12))
            )
    }

    @ViewBuilder
    private var previewView: some View {
        switch item.kind {
        case .text:
            if item.looksLikeCode {
                Text(item.content.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(3)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                    )
            } else {
                Text(item.content.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.callout)
                    .lineLimit(2)
            }
        case .link:
            Text(item.content)
                .font(.callout)
                .foregroundStyle(.blue)
                .lineLimit(1)
                .truncationMode(.middle)
        case .image:
            Text("Image")
                .font(.callout)
        case .file:
            let urls = item.fileURLs
            Text(urls.count == 1
                 ? urls[0].lastPathComponent
                 : "\(urls[0].lastPathComponent) and \(urls.count - 1) more")
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var subtitle: some View {
        HStack(spacing: 4) {
            if item.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(.orange)
            }
            Text(kindLabel)
            Text("·")
            Text(item.date, format: .relative(presentation: .named))
        }
        .font(.caption2)
        .foregroundStyle(.tertiary)
    }

    private var kindLabel: String {
        switch item.kind {
        case .text: return item.looksLikeCode ? "Code" : "Text"
        case .link: return item.linkDomain
        case .image: return "Image"
        case .file: return item.fileURLs.count == 1 ? "File" : "Files"
        }
    }
}
