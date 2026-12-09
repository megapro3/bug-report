import Foundation

/// Запись, которую тестируемое приложение оставляет в App Group в момент скриншота.
public struct BeaconEntry: Codable, Equatable {
    public var bundleId: String
    public var appName: String
    public var version: String?
    public var screen: String?
    public var tag: String
    public var timestamp: Date

    public init(bundleId: String, appName: String, version: String? = nil,
                screen: String? = nil, timestamp: Date = Date()) {
        self.bundleId = bundleId
        self.appName = appName
        self.version = version
        self.screen = screen
        self.tag = BugReportMarker.string(for: BugReportMarker.tag(for: bundleId))
        self.timestamp = timestamp
    }
}

public enum AppGroup {
    public static func containerURL(_ identifier: String?) -> URL? {
        guard let identifier, !identifier.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}

/// Общий журнал скриншотов (App Group). Пишут тестируемые приложения, читает Share Extension.
public enum BeaconStore {
    static let fileName = "bugreport-beacons.json"
    static let limit = 50

    static func fileURL(group: String) -> URL? {
        AppGroup.containerURL(group)?.appendingPathComponent(fileName)
    }

    public static func append(_ entry: BeaconEntry, group: String) {
        guard let url = fileURL(group: group) else { return }
        var all = load(group: group)
        all.append(entry)
        if all.count > limit { all.removeFirst(all.count - limit) }
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        if let data = try? enc.encode(all) { try? data.write(to: url, options: .atomic) }
    }

    public static func load(group: String) -> [BeaconEntry] {
        guard let url = fileURL(group: group), let data = try? Data(contentsOf: url) else { return [] }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode([BeaconEntry].self, from: data)) ?? []
    }

    /// Ближайшая по времени запись в пределах `window` секунд.
    public static func closest(to date: Date, window: TimeInterval = 600,
                               tag: String? = nil, in entries: [BeaconEntry]) -> BeaconEntry? {
        entries
            .filter { tag == nil || $0.tag == tag }
            .map { ($0, abs($0.timestamp.timeIntervalSince(date))) }
            .filter { $0.1 <= window }
            .min { $0.1 < $1.1 }?.0
    }
}
