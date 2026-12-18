import Foundation

enum Settings {
    enum Key {
        static let command = "prtopCommand"
        static let interval = "refreshInterval"
        static let banners = "banners"
        static let bannerSound = "bannerSound"
        static let hotKey = "hotKey"
    }

    static let intervals: [(seconds: Int, label: String)] = [
        (15, "15 seconds"), (30, "30 seconds"), (60, "1 minute"), (120, "2 minutes"), (300, "5 minutes"),
    ]

    static var defaults: UserDefaults { .standard }

    /// The shell command that runs prtop; `--json` is added to it.
    static var command: String {
        let value = defaults.string(forKey: Key.command)?.trimmingCharacters(in: .whitespaces) ?? ""
        return value.isEmpty ? "prtop" : value
    }

    static var interval: TimeInterval {
        let value = defaults.integer(forKey: Key.interval)
        return TimeInterval(value >= 10 ? value : 30)
    }

    static var banners: Bool { defaults.object(forKey: Key.banners) as? Bool ?? true }

    static var bannerSound: Bool { defaults.bool(forKey: Key.bannerSound) }

    static var hotKey: Bool { defaults.object(forKey: Key.hotKey) as? Bool ?? true }
}
