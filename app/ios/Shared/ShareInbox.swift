import Foundation

struct ShareRecord: Codable {
    let id: String
    let url: String
    let title: String
    let note: String
    let createdAt: String
    let ownerScope: String
}

enum ShareInbox {
    enum InboxError: Error { case missingGroup, invalidRecord }
    static func directory() throws -> URL {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "SharedAppGroup") as? String,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { throw InboxError.missingGroup }
        let directory = container.appendingPathComponent("outbox", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func validURL(_ value: String) -> URL? {
        guard let url = URL(string: value),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil
        else { return nil }
        return url
    }

    static func save(url: URL, title: String, note: String) throws {
        guard validURL(url.absoluteString) != nil else { throw InboxError.invalidRecord }
        let record = ShareRecord(id: UUID().uuidString, url: url.absoluteString,
                                 title: title, note: note,
                                 createdAt: ISO8601DateFormatter().string(from: Date()), ownerScope: "guest")
        let data = try JSONEncoder().encode(record)
        let file = try directory().appendingPathComponent(record.id).appendingPathExtension("json")
        // Foundation writes a temporary file and atomically replaces the target.
        try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func pending() throws -> [[String: Any]] {
        let files = try FileManager.default.contentsOfDirectory(at: directory(),
            includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try files.map { file in
            let data = try Data(contentsOf: file)
            guard data.count <= 128 * 1024 else { throw InboxError.invalidRecord }
            let record = try JSONDecoder().decode(ShareRecord.self, from: data)
            guard UUID(uuidString: record.id) != nil,
                  file.deletingPathExtension().lastPathComponent == record.id,
                  record.ownerScope == "guest", validURL(record.url) != nil
            else { throw InboxError.invalidRecord }
            return ["id": record.id, "url": record.url, "title": record.title,
                    "note": record.note, "createdAt": record.createdAt]
        }
    }

    static func acknowledge(_ id: String) throws {
        guard UUID(uuidString: id) != nil else { throw InboxError.invalidRecord }
        let file = try directory().appendingPathComponent(id).appendingPathExtension("json")
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
    }
}
