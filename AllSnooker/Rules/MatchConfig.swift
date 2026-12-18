import Foundation

enum GameMode: String, Codable, CaseIterable, Identifiable {
    case eightBall, nineBall, tenBall, blackball, snooker, carom
    var id: String { rawValue }
}

enum EightRules: String, Codable, CaseIterable {
    /// By the house, by the Portuguese competition rules of 2024, by the international rules.
    case cafe, portuguese, international
}

/// The rules of the house: they change from café to café.
struct HouseRules: Codable, Equatable {
    enum Penalty: String, Codable, CaseIterable { case twoShots, ballInHand }
    enum BlackPocket: String, Codable, CaseIterable { case called, opposite, any }

    var penalty = Penalty.twoShots
    var black = BlackPocket.called

    init(penalty: Penalty = .twoShots, black: BlackPocket = .called) {
        self.penalty = penalty
        self.black = black
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        penalty = (try? c.decode(Penalty.self, forKey: .penalty)) ?? .twoShots
        black = (try? c.decode(BlackPocket.self, forKey: .black)) ?? .called
    }
}

enum CaromVariant: String, Codable, CaseIterable { case free, threeCushion }

enum RivalLevel: String, Codable, CaseIterable { case beginner, cafe, champion }

/// The four rivals of the app.
enum RivalID: String, Codable, CaseIterable, Identifiable {
    /// Goes for everything, always plays safe, lives off the cushions, does it all.
    case faisca, muralha, tabelas, mestre
    var id: String { rawValue }
}

struct MatchConfig: Codable, Equatable {
    enum Opponent: Codable, Equatable {
        case human
        case rival(RivalID, RivalLevel)
    }

    var mode: GameMode = .eightBall
    var eightRules: EightRules = .cafe
    var house = HouseRules()
    /// International 8-Ball: name the ball and the pocket.
    var callShots = true
    var pushOut = true
    var reds = 15
    /// Best of this many frames.
    var bestOf = 1
    var carom: CaromVariant = .free
    var caromTarget = 10
    var opponent: Opponent = .rival(.mestre, .cafe)
    var cloth: ClothSpeed = .normal
    var seed: UInt64 = 1
    var tournamentRound: Int?

    var table: TableKind {
        switch mode {
        case .eightBall:
            switch eightRules {
            case .cafe: return .cafe
            case .portuguese: return .portuguese
            case .international: return .international
            }
        case .nineBall, .tenBall: return .international
        case .blackball: return .blackball
        case .snooker: return .snooker
        case .carom: return .carom
        }
    }

    var framesToWin: Int { mode == .carom ? 1 : bestOf / 2 + 1 }
}
