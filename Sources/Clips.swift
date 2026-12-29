import AppKit

enum Clips {
    static let directory = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Pang", isDirectory: true)

    static func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    static func newURL() throws -> URL {
        try ensureDirectory()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let name = "Pang-\(formatter.string(from: Date()))-\(UUID().uuidString.prefix(4)).mp4"
        return directory.appendingPathComponent(name)
    }

    static func pending(_ url: URL) -> URL {
        url.deletingLastPathComponent().appendingPathComponent("." + url.lastPathComponent)
    }

    static func latest() -> URL? {
        let files = try? FileManager.default.contentsOfDirectory(at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])
        func modified(_ url: URL) -> Date {
            (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
        }
        return files?.filter { $0.lastPathComponent.hasPrefix("Pang-") && $0.pathExtension == "mp4" }
            .max { modified($0) < modified($1) }
    }

    @MainActor static func copy(_ url: URL, pathOnly: Bool = false) -> Bool {
        guard FileManager.default.isReadableFile(atPath: url.path) else { return false }
        let board = NSPasteboard.general
        let item = NSPasteboardItem()
        // A single item allows file-aware apps and text-only editors to choose their format.
        if !pathOnly { item.setString(url.absoluteString, forType: .fileURL) }
        item.setString(url.path, forType: .string)
        board.clearContents()
        return board.writeObjects([item])
    }
}
