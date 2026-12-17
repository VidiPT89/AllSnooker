import SwiftUI
import Observation

enum Route: Hashable {
    case setup(GameMode, friend: Bool)
    case academy, challenges, daily, tournament, collection, records, practice
}

/// A table on screen. A new one gets a new identity, so the scene is always built again.
struct MatchSession: Identifiable {
    let id = UUID()
    let controller: MatchController
}

@MainActor
@Observable
final class AppModel {
    @ObservationIgnored private let store: Store
    let isTesting: Bool

    var settings: SettingsData {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            applyFeedback()
        }
    }

    var progress: Progress {
        didSet { if progress != oldValue { store.save(progress) } }
    }

    private(set) var savedMatch: Game?
    /// A match waiting for a yes, because it takes the place of the saved one.
    var waiting: MatchConfig?
    var path: [Route] = []
    var session: MatchSession?
    var introDone: Bool
    var showSettings = false
    var selectedMode = GameMode.eightBall
    /// What the last match opened in the collection.
    var unlocked: [String] = []

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        isTesting = arguments.contains("-uiTesting")
        if isTesting, let defaults = UserDefaults(suiteName: "ui.testing") {
            if !arguments.contains("-keepData") { defaults.removePersistentDomain(forName: "ui.testing") }
            store = Store(defaults)
        } else {
            store = Store()
        }
        var loaded = store.loadSettings()
        if isTesting && !arguments.contains("-keepData") {
            loaded = SettingsData()
            loaded.language = arguments.contains("-pt") ? .pt : .en
            loaded.ambience = false
        }
        settings = loaded
        progress = store.loadProgress()
        savedMatch = store.loadMatch()
        introDone = isTesting && !arguments.contains("-showIntro")
        applyFeedback()
        #if DEBUG
        openDemo(arguments)
        #endif
    }

    var t: Copy { Copy(language: settings.language) }

    private func applyFeedback() {
        SoundEngine.shared.configure(effects: settings.effects, effectsVolume: settings.effectsVolume,
                                     ambience: settings.ambience, ambienceVolume: settings.ambienceVolume)
        Haptics.shared.enabled = settings.haptics
    }

    var style: TableScene.Style {
        TableScene.Style(cue: progress.cue, cloth: progress.cloth, balls: progress.ballSet, colourBlind: settings.colourBlind,
                         reduceMotion: UIAccessibility.isReduceMotionEnabled, sensitivity: settings.sensitivity)
    }

    // MARK: Playing

    /// Starts a match, after asking when there is one in progress.
    func play(_ config: MatchConfig) {
        if savedMatch == nil { start(config) } else { waiting = config }
    }

    func start(_ config: MatchConfig) {
        var c = config
        c.house = settings.house
        c.cloth = settings.cloth
        if c.tournamentRound == nil { c.seed = .random(in: 1...UInt64(UInt32.max)) }
        open(.match(Game(c)))
    }

    func resumeSaved() {
        guard let savedMatch else { return }
        open(.match(savedMatch))
    }

    func open(_ kind: PlayKind) {
        let controller = MatchController(kind, settings: settings)
        unlocked = []
        controller.onShot = { [weak self] game in self?.save(game.isOver ? nil : game) }
        controller.onMatchOver = { [weak self] game in self?.finish(game) }
        controller.onRunOver = { [weak self] run in
            guard let self else { return }
            self.tracking {
                switch kind {
                case .challenge(let index): self.progress.finishChallenge(index, stars: run.stars)
                case .daily(let key): self.progress.finishDaily(key, run: run)
                default: break
                }
            }
        }
        controller.onLessonOver = { [weak self] successes in
            guard let self, case .lesson(let lesson) = kind else { return }
            self.tracking { self.progress.finishLesson(lesson, successes: successes) }
        }
        if case .match(let game) = kind { save(game) }
        session?.controller.close()
        withAnimation(UIAccessibility.isReduceMotionEnabled ? .easeInOut(duration: 0.2) : Motion.surface) {
            session = MatchSession(controller: controller)
        }
    }

    private func save(_ game: Game?) {
        savedMatch = game
        store.save(match: game)
    }

    /// Records, collection, stars, tournament and the saved match. Settings stay.
    func eraseProgress() {
        guard session == nil else { return }
        save(nil)
        unlocked = []
        progress = Progress()
    }

    private func finish(_ game: Game) {
        #if DEBUG
        if MatchController.autopilot != nil { NSLog("AUTOPILOT over %@ winner %d shots %d", game.config.mode.rawValue, game.matchWinner ?? -1, game.stats[0].shots + game.stats[1].shots) }
        #endif
        save(nil)
        tracking {
            progress.finish(game)
            if game.config.tournamentRound != nil, var t = progress.tournament {
                t.finish(won: game.matchWinner == 0)
                progress.tournament = t
                if t.status == .won { progress.cups[t.mode.rawValue, default: 0] += 1 }
            }
        }
    }

    /// Runs a change of progress and notes what it opened in the collection.
    private func tracking(_ change: () -> Void) {
        let old = progress
        change()
        func opened(_ r: Requirement) -> Bool { !r.isMet(old) && r.isMet(progress) }
        unlocked = CueItem.allCases.filter { opened($0.requirement) }.map { t.name($0) }
            + ClothItem.allCases.filter { opened($0.requirement) }.map { t.name($0) }
            + BallSetItem.allCases.filter { opened($0.requirement) }.map { t.name($0) }
    }

    func closeMatch() {
        session?.controller.close()
        withAnimation(UIAccessibility.isReduceMotionEnabled ? .easeInOut(duration: 0.2) : Motion.surface) { session = nil }
    }

    /// The same table again, from the start.
    func replaySession() {
        guard let kind = session?.controller.kind else { return }
        if case .match(let game) = kind {
            var c = game.config
            c.seed = c.tournamentRound == nil ? .random(in: 1...UInt64(UInt32.max)) : c.seed &+ 1
            open(.match(Game(c)))
        } else {
            open(kind)
        }
    }

    #if DEBUG
    /// Debug builds only: opens a screen or a table directly, for the pictures of the README.
    private func openDemo(_ arguments: [String]) {
        guard let i = arguments.firstIndex(of: "-demo"), i + 1 < arguments.count else { return }
        introDone = true
        func record() {
            progress.records = ["eightBall": ModeRecord(played: 14, won: 9, bestRun: 8), "snooker": ModeRecord(played: 7, won: 4, bestRun: 34),
                                "nineBall": ModeRecord(played: 6, won: 4, bestRun: 5), "carom": ModeRecord(played: 3, won: 2, bestRun: 6)]
            progress.pots = 186
            progress.lessons = ["aim": 5, "thin": 4, "follow": 5, "draw": 3, "side": 3]
            progress.streak = 3
            progress.bestStreak = 5
            progress.lastDaily = Daily.key()
            progress.challenges = [0: 3, 1: 3, 2: 2, 3: 1]
        }
        record()
        progress.rulesSeen = Set(GameMode.allCases.map(\.rawValue))
        if arguments.contains("-autopilot") {
            MatchController.autopilot = Rival(id: .mestre, level: .cafe)
            MatchController.haste = arguments.contains("-fast") ? 8 : 1
        }
        func number(_ name: String) -> Int? {
            guard let i = arguments.firstIndex(of: name), i + 1 < arguments.count else { return nil }
            return Int(arguments[i + 1])
        }
        func game(_ mode: GameMode, _ shots: Int, seed fixed: UInt64, rival: RivalID = .mestre) -> Game {
            var c = MatchConfig()
            let seed = number("-seed").map { UInt64($0) } ?? fixed, shots = number("-shots") ?? shots
            c.mode = mode
            c.seed = seed
            c.opponent = .rival(rival, .cafe)
            var g = Game(c, firstPlayer: 0)
            let hand = Rival(id: .mestre, level: .champion)
            for k in 0..<60 where g.matchWinner == nil && (k < shots || g.turn == 1 || g.inHand != .no || g.decision != nil) {
                if g.decision != nil { g.decide(hand.decide(g)); continue }
                let plan = hand.plan(g, seed: seed &+ UInt64(k))
                if let p = plan.placement { g.place(p) }
                _ = g.simulate(plan.shot)
            }
            return g
        }
        switch arguments[i + 1] {
        case "match": open(.match(game(.eightBall, 5, seed: 8, rival: .faisca)))
        case "nine": open(.match(game(.nineBall, 3, seed: 5)))
        case "ten": open(.match(game(.tenBall, 3, seed: 5)))
        case "competition": open(.match(Game({ var c = MatchConfig(); c.seed = 3; c.eightRules = .portuguese; return c }(), firstPlayer: 0)))
        case "setupEight": path = [.setup(.eightBall, friend: true)]
        case "blackball": open(.match(game(.blackball, 4, seed: 6, rival: .muralha)))
        case "snooker": open(.match(game(.snooker, 7, seed: 12)))
        case "carom": open(.match(game(.carom, 3, seed: 4, rival: .tabelas)))
        case "break": open(.match(Game({ var c = MatchConfig(); c.seed = 3; return c }(), firstPlayer: 0)))
        case "lesson": open(.lesson(.draw))
        case "practice": open(.practice(.nineBall))
        case "challenge": open(.challenge(6))
        case "dailyMatch": open(.daily(Daily.key()))
        case "collection": path = [.collection]
        case "records": path = [.records]
        case "academy": path = [.academy]
        case "challenges": path = [.challenges]
        case "daily": path = [.daily]
        case "tournament": path = [.tournament]
        case "setup": path = [.setup(.snooker, friend: false)]
        case "settings": showSettings = true
        default: break
        }
    }
    #endif
}

enum Links {
    static let site = URL(string: "https://ividi.dev/")!
    static let github = URL(string: "https://github.com/VidiPT89/")!
    static let privacy = URL(string: "https://github.com/VidiPT89/AllSnookers/blob/main/PRIVACY.md")!
}
