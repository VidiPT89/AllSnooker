import Foundation

/// What opens an item of the collection.
enum Requirement: Equatable {
    case free
    case wins(Int)
    case winsIn(GameMode, Int)
    case pots(Int)
    case snookerBreak(Int)
    case clearances(Int)
    case stars(Int)
    case challenges(Int)
    case streak(Int)
    case cups(Int)

    /// Progress, from what is done to what is asked.
    func progress(_ p: Progress) -> (Int, Int) {
        switch self {
        case .free: return (1, 1)
        case .wins(let n): return (p.totalWins, n)
        case .winsIn(let mode, let n): return (p.record(mode).won, n)
        case .pots(let n): return (p.pots, n)
        case .snookerBreak(let n): return (p.record(.snooker).bestRun, n)
        case .clearances(let n): return (p.clearances, n)
        case .stars(let n): return (p.academyStars, n)
        case .challenges(let n): return (p.challengesDone, n)
        case .streak(let n): return (p.bestStreak, n)
        case .cups(let n): return (p.cups.values.reduce(0, +), n)
        }
    }

    func isMet(_ p: Progress) -> Bool {
        let (done, asked) = progress(p)
        return done >= asked
    }
}

/// Cues, cloths and ball sets. They only change how things look.
enum CueItem: String, Codable, CaseIterable, Identifiable {
    case house, ash, ember, midnight, olive, ivory, carbon, champion
    var id: String { rawValue }
    var requirement: Requirement {
        switch self {
        case .house: return .free
        case .ash: return .wins(1)
        case .ember: return .pots(50)
        case .midnight: return .winsIn(.nineBall, 3)
        case .olive: return .winsIn(.carom, 2)
        case .ivory: return .snookerBreak(20)
        case .carbon: return .challenges(8)
        case .champion: return .cups(1)
        }
    }
}

enum ClothItem: String, Codable, CaseIterable, Identifiable {
    case green, tournament, bordeaux, anthracite, amber, night
    var id: String { rawValue }
    var requirement: Requirement {
        switch self {
        case .green, .tournament, .bordeaux, .anthracite: return .free
        case .amber: return .stars(12)
        case .night: return .streak(5)
        }
    }
}

enum BallSetItem: String, Codable, CaseIterable, Identifiable {
    case classic, vintage, marble, pastel, onyx
    var id: String { rawValue }
    var requirement: Requirement {
        switch self {
        case .classic: return .free
        case .vintage: return .wins(5)
        case .marble: return .pots(200)
        case .pastel: return .stars(18)
        case .onyx: return .clearances(1)
        }
    }
}
