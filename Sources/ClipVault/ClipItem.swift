import AppKit
import Combine
import Foundation

// MARK: - Model

enum ClipKind: String, Codable {
    case text
    case link
    case image
    case file
}

struct ClipItem: Identifiable, Codable, Equatable {
    let id: UUID
    let kind: ClipKind
    let date: Date
    /// text / link: содержимое; file: пути через \n; image: размер данных (для дедупа)
    let content: String
    /// имя png в папке images/ для kind == .image
    let imageFile: String?
    var pinned: Bool

    init(id: UUID, kind: ClipKind, date: Date, content: String,
         imageFile: String?, pinned: Bool = false) {
        self.id = id
        self.kind = kind
        self.date = date
        self.content = content
        self.imageFile = imageFile
        self.pinned = pinned
    }

    // Кастомный декодер: в старых history.json поля pinned нет
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = try c.decode(ClipKind.self, forKey: .kind)
        date = try c.decode(Date.self, forKey: .date)
        content = try c.decode(String.self, forKey: .content)
        imageFile = try c.decodeIfPresent(String.self, forKey: .imageFile)
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
    }

    var fileURLs: [URL] {
        content.split(separator: "\n").map { URL(fileURLWithPath: String($0)) }
    }

    var linkDomain: String {
        guard kind == .link, let url = URL(string: content) else { return "" }
        return url.host ?? content
    }

    /// Эвристика «это код»: многострочный текст с типовыми маркерами
    var looksLikeCode: Bool {
        guard kind == .text else { return false }
        let s = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let markers = ["#!/", "$ ", "curl ", "git ", "npm ", "brew ", "cd ", "bash ",
                       "python3 ", "import ", "func ", "def ", "class ", "const ",
                       "let ", "var ", "swift ", "sudo ", "docker ", "ssh "]
        if markers.contains(where: { s.hasPrefix($0) }) { return true }
        let multiline = s.contains("\n")
        let braces = s.contains("{") && s.contains("}")
        let punct = s.contains("();") || s.contains("=>") || s.contains("&&") || s.contains("||")
        return multiline && (braces || punct)
    }
}

// MARK: - Store

final class ClipStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []

    static let maxItems = 200

    private let dir: URL
    private let imagesDir: URL
    private var jsonURL: URL { dir.appendingPathComponent("history.json") }

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        dir = base.appendingPathComponent("ClipVault", isDirectory: true)
        imagesDir = dir.appendingPathComponent("images", isDirectory: true)
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
        load()
    }

    // MARK: Public

    func add(kind: ClipKind, content: String, image: NSImage? = nil) {
        // дубликат — поднять наверх, сохранив пин
        if let idx = items.firstIndex(where: { $0.kind == kind && $0.content == content && kind != .image }) {
            let existing = items.remove(at: idx)
            items.insert(ClipItem(id: existing.id, kind: kind, date: Date(),
                                  content: content, imageFile: existing.imageFile,
                                  pinned: existing.pinned), at: 0)
            save()
            return
        }

        if kind == .image, let image {
            // дубликат картинки ловим по размеру данных
            let name = UUID().uuidString + ".png"
            if let data = pngData(from: image) {
                if let dup = items.first(where: { $0.kind == .image && $0.content == "\(data.count)" }) {
                    items.removeAll { $0.id == dup.id }
                    items.insert(ClipItem(id: dup.id, kind: .image, date: Date(),
                                          content: dup.content, imageFile: dup.imageFile,
                                          pinned: dup.pinned), at: 0)
                    save()
                    return
                }
                try? data.write(to: imagesDir.appendingPathComponent(name))
                items.insert(ClipItem(id: UUID(), kind: .image, date: Date(),
                                      content: "\(data.count)", imageFile: name), at: 0)
                trim()
                save()
            }
            return
        }

        items.insert(ClipItem(id: UUID(), kind: kind, date: Date(),
                              content: content, imageFile: nil), at: 0)
        trim()
        save()
    }

    func togglePin(_ item: ClipItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].pinned.toggle()
        save()
    }

    func delete(_ item: ClipItem) {
        removeImageFile(of: item)
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        // пины переживают очистку
        for item in items where !item.pinned { removeImageFile(of: item) }
        items.removeAll { !$0.pinned }
        save()
    }

    func image(for item: ClipItem) -> NSImage? {
        guard let url = imageURL(for: item) else { return nil }
        return NSImage(contentsOf: url)
    }

    func imageURL(for item: ClipItem) -> URL? {
        guard let name = item.imageFile else { return nil }
        return imagesDir.appendingPathComponent(name)
    }

    // MARK: Private

    private func trim() {
        while items.count > Self.maxItems {
            // выкидываем старое, но пины не трогаем
            guard let idx = items.lastIndex(where: { !$0.pinned }) else { break }
            removeImageFile(of: items[idx])
            items.remove(at: idx)
        }
    }

    private func removeImageFile(of item: ClipItem) {
        if let name = item.imageFile {
            try? FileManager.default.removeItem(at: imagesDir.appendingPathComponent(name))
        }
    }

    private func pngData(from image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    private func load() {
        guard let data = try? Data(contentsOf: jsonURL),
              let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) else { return }
        items = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: jsonURL)
        }
    }
}
