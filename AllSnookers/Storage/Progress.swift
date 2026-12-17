import Foundation

struct ModeRecord: Codable, Equatable {
    var played = 0
    var won = 0
    var bestRun = 0
    var lost: Int { played - won }

    init(played: Int = 0, won: Int = 0, bestRun: Int = 0) {
        self.played = played
        self.won = won
        self.bestRun = bestRun
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        played = (try? c.decode(Int.self, forKey: .played)) ?? 0
        won = (try? c.decode(Int.self, forKey: .won)) ?? 0
        bestRun = (try? c.decode(Int.self, forKey: .bestRun)) ?? 0
    }
}

struct DailyResult: Codable, Equatable {
    var shots: Int
    var stars: Int
    var cleared: Bool
}

/// Everything the player has done, kept on the device.
struct Progress: Codable, Equatable {
    var records: [String: ModeRecord] = [:]
    var pots = 0
    var clearances = 0
    /// Best number of good attempts in each lesson.
    var lessons: [String: Int] = [:]
    /// Best stars in each challenge, by index.
    var challenges: [Int: Int] = [:]
    var daily: [Int: DailyResult] = [:]
    var streak = 0
    var bestStreak = 0
    var lastDaily = 0
    var cups: [String: Int] = [:]
    var tournament: Tournament?
    var cue = CueItem.house
    var cloth = ClothItem.green
    var ballSet = BallSetItem.classic
    /// Games whose rules card was already shown.
    var rulesSeen: Set<String> = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { (try? c.decode(T.self, forKey: key)) ?? fallback }
        records = read(.records, [:])
        pots = read(.pots, 0)
        clearances = read(.clearances, 0)
        lessons = read(.lessons, [:])
        challenges = read(.challenges, [:])
        daily = read(.daily, [:])
        streak = read(.streak, 0)
        bestStreak = read(.bestStreak, 0)
        lastDaily = read(.lastDaily, 0)
        cups = read(.cups, [:])
        tournament = try? c.decodeIfPresent(Tournament.self, forKey: .tournament)
        cue = read(.cue, .house)
        cloth = read(.cloth, .green)
        ballSet = read(.ballSet, .classic)
        rulesSeen = read(.rulesSeen, [])
    }

    func record(_ mode: GameMode) -> ModeRecord { records[mode.rawValue] ?? ModeRecord() }
    var totalWins: Int { records.values.reduce(0) { $0 + $1.won } }
    var totalPlayed: Int { records.values.reduce(0) { $0 + $1.played } }
    var academyStars: Int { lessons.values.reduce(0) { $0 + Lesson.stars($1) } }
    var challengesDone: Int { challenges.values.filter { $0 > 0 }.count }

    /// A finished match. Only matches against a rival count as won or lost.
    mutating func finish(_ game: Game, player: Int = 0) {
        guard let winner = game.matchWinner else { return }
        let stats = game.stats[player]
        pots += stats.pots
        var r = record(game.config.mode)
        r.bestRun = max(r.bestRun, stats.bestRun)
        if case .rival = game.config.opponent {
            r.played += 1
            if winner == player { r.won += 1 }
        }
        records[game.config.mode.rawValue] = r
        let full: Int
        switch game.config.mode {
        case .eightBall, .blackball: full = 8
        case .nineBall: full = 9
        case .tenBall: full = 10
        case .snooker: full = game.config.reds * 8 + 27
        case .carom: full = .max
        }
        if stats.bestRun >= full { clearances += 1 }
    }

    /// The first result of the day counts for the streak; a better one replaces it.
    mutating func finishDaily(_ key: Int, run: ClearRun) {
        let result = DailyResult(shots: run.used, stars: run.stars, cleared: run.status == .cleared)
        if let old = daily[key], old.stars >= result.stars, old.cleared || !result.cleared { return }
        daily[key] = result
        guard result.cleared, lastDaily != key else { return }
        streak = lastDaily != 0 && Daily.isNext(key, after: lastDaily) ? streak + 1 : 1
        lastDaily = key
        bestStreak = max(bestStreak, streak)
    }

    /// The streak is alive until a whole day goes by without a table.
    func liveStreak(today: Int) -> Int {
        guard lastDaily != 0 else { return 0 }
        return lastDaily == today || Daily.isNext(today, after: lastDaily) ? streak : 0
    }

    mutating func finishLesson(_ lesson: Lesson, successes: Int) {
        lessons[lesson.rawValue] = max(lessons[lesson.rawValue] ?? 0, successes)
    }

    mutating func finishChallenge(_ index: Int, stars: Int) {
        challenges[index] = max(challenges[index] ?? 0, stars)
    }

    func isChallengeOpen(_ index: Int) -> Bool { index < 3 || challengesDone >= index - 2 }
}
