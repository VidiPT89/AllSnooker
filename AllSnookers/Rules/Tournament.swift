import Foundation

/// Four knockout rounds, one against each rival, ending in the cup.
struct Tournament: Codable, Equatable {
    enum Status: String, Codable { case playing, won, lost }

    var mode: GameMode
    var round = 0
    var order: [RivalID]
    var seed: UInt64
    var status = Status.playing

    static let rounds = 4

    init(mode: GameMode, seed: UInt64) {
        self.mode = mode
        self.seed = seed
        var rng = SeededRandom(seed: seed)
        // The complete player always waits in the final.
        var rest: [RivalID] = [.faisca, .muralha, .tabelas]
        rest.shuffle(using: &rng)
        order = rest + [.mestre]
    }

    var rival: RivalID { order[min(round, order.count - 1)] }

    var level: RivalLevel {
        switch round {
        case 0: return .beginner
        case 1, 2: return .cafe
        default: return .champion
        }
    }

    func config(house: HouseRules, cloth: ClothSpeed) -> MatchConfig {
        var c = MatchConfig()
        c.mode = mode
        c.house = house
        c.cloth = cloth
        c.reds = round == Tournament.rounds - 1 ? 10 : 6
        c.caromTarget = round == Tournament.rounds - 1 ? 15 : 10
        c.bestOf = round == Tournament.rounds - 1 && mode != .snooker ? 3 : 1
        c.opponent = .rival(rival, level)
        c.seed = seed &+ UInt64(round) &* 104_729
        c.tournamentRound = round
        return c
    }

    mutating func finish(won: Bool) {
        guard status == .playing else { return }
        if !won {
            status = .lost
        } else if round == Tournament.rounds - 1 {
            status = .won
        } else {
            round += 1
        }
    }
}
