import Foundation

public enum MockTTY {
    public static let namePrefix = "ttyMock"
    public static let maxIndex = 64

    public static func install(to slavePath: String, explicit: String? = nil) throws -> String {
        if let explicit, !explicit.isEmpty {
            try forceLink(from: slavePath, to: explicit)
            return explicit
        }
        for directory in candidateDirectories() {
            for index in 0..<maxIndex {
                let path = (directory as NSString).appendingPathComponent("\(namePrefix)\(index)")
                if let reusable = reuseOrCreate(link: path, destination: slavePath) {
                    return reusable
                }
            }
        }
        throw SerialError.message("could not allocate \(namePrefix)* link")
    }

    public static func remove(_ path: String?) {
        guard let path else { return }
        guard (try? FileManager.default.destinationOfSymbolicLink(atPath: path)) != nil else { return }
        try? FileManager.default.removeItem(atPath: path)
    }

    public static func isMockPath(_ path: String) -> Bool {
        URL(fileURLWithPath: path).lastPathComponent.hasPrefix(namePrefix)
    }

    public static func list() -> [(path: String, name: String)] {
        var ports: [(String, String)] = []
        let fm = FileManager.default
        for directory in candidateDirectories() {
            guard let names = try? fm.contentsOfDirectory(atPath: directory) else { continue }
            for name in names where name.hasPrefix(namePrefix) {
                let path = (directory as NSString).appendingPathComponent(name)
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: path, isDirectory: &isDir), !isDir.boolValue {
                    ports.append((path, name))
                }
            }
        }
        return ports.sorted { $0.1 < $1.1 }
    }

    private static func candidateDirectories() -> [String] {
        ["/dev", "/tmp"]
    }

    private static func reuseOrCreate(link: String, destination: String) -> String? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: link, isDirectory: &isDir) {
            if let existing = try? fm.destinationOfSymbolicLink(atPath: link) {
                if existing == destination {
                    return link
                }
                if !fm.fileExists(atPath: existing) {
                    try? fm.removeItem(atPath: link)
                } else {
                    return nil
                }
            } else {
                return nil
            }
        }
        do {
            try fm.createSymbolicLink(atPath: link, withDestinationPath: destination)
            return link
        } catch {
            return nil
        }
    }

    private static func forceLink(from destination: String, to link: String) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: link) {
            try fm.removeItem(atPath: link)
        }
        try fm.createSymbolicLink(atPath: link, withDestinationPath: destination)
    }
}
