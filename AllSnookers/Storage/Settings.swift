import Foundation

enum AppLanguage: String, Codable, CaseIterable {
    case pt, en

    /// Portuguese when the system is in Portuguese, English otherwise.
    static func preferred(_ identifiers: [String] = Locale.preferredLanguages) -> AppLanguage {
        (identifiers.first ?? "en").lowercased().hasPrefix("pt") ? .pt : .en
    }

    var locale: Locale { Locale(identifier: self == .pt ? "pt_PT" : "en_GB") }
}

enum Appearance: String, Codable, CaseIterable { case dark, light, system }
enum AimLine: String, Codable, CaseIterable { case long, short, off }
enum BarSide: String, Codable, CaseIterable { case left, right }

struct SettingsData: Codable, Equatable {
    var language: AppLanguage = .preferred()
    var appearance = Appearance.system
    var effects = true
    var effectsVolume = 0.8
    var ambience = true
    var ambienceVolume = 0.4
    var haptics = true
    var aimLine = AimLine.long
    /// How far the cue turns for the same drag.
    var sensitivity = 1.0
    var barSide = BarSide.right
    var cloth = ClothSpeed.normal
    var replays = true
    var colourBlind = false
    var house = HouseRules()
    /// Names for two players on the same device. Empty means "Player 1" and "Player 2".
    var playerOne = ""
    var playerTwo = ""

    static let nameLength = 14

    init() {}

    /// Every field has a fallback, so a file from another version never loses the rest.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { (try? c.decode(T.self, forKey: key)) ?? fallback }
        language = read(.language, .preferred())
        appearance = read(.appearance, .system)
        effects = read(.effects, true)
        effectsVolume = read(.effectsVolume, 0.8)
        ambience = read(.ambience, true)
        ambienceVolume = read(.ambienceVolume, 0.4)
        haptics = read(.haptics, true)
        aimLine = read(.aimLine, .long)
        sensitivity = read(.sensitivity, 1.0)
        barSide = read(.barSide, .right)
        cloth = read(.cloth, .normal)
        replays = read(.replays, true)
        colourBlind = read(.colourBlind, false)
        house = read(.house, HouseRules())
        playerOne = read(.playerOne, "")
        playerTwo = read(.playerTwo, "")
    }
}
