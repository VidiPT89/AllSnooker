import Foundation

/// Reads and writes on `UserDefaults`. Nothing leaves the device.
struct Store {
    private let defaults: UserDefaults

    init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }

    private enum Key: String { case settings, progress, match }

    private func read<T: Decodable>(_ key: Key) -> T? {
        defaults.data(forKey: key.rawValue).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func write<T: Encodable>(_ value: T, _ key: Key) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key.rawValue) }
    }

    func loadSettings() -> SettingsData { read(.settings) ?? SettingsData() }
    func save(_ settings: SettingsData) { write(settings, .settings) }
    func loadProgress() -> Progress { read(.progress) ?? Progress() }
    func save(_ progress: Progress) { write(progress, .progress) }
    func loadMatch() -> Game? { read(.match) }

    func save(match: Game?) {
        if let match { write(match, .match) } else { defaults.removeObject(forKey: Key.match.rawValue) }
    }
}
