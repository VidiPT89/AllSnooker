import XCTest
#if canImport(SnookersCore)
@testable import SnookersCore
#else
@testable import AllSnookers
#endif

final class AcademyTests: XCTestCase {
    /// A sweep of strokes a person could play: at least one has to pass every attempt.
    func testEveryAttemptCanBePassed() {
        for lesson in Lesson.allCases {
            for k in 0..<Lesson.attempts {
                let drill = Drill.make(lesson, attempt: k)
                let w = drill.world()
                for b in drill.balls { XCTAssertTrue(w.isFree(b.pos, ignoring: [b.id]), "\(lesson) \(k) ball \(b.id)") }
                if [.follow, .draw, .side, .position].contains(lesson) { XCTAssertNotNil(drill.reference, "\(lesson) \(k)") }
                XCTAssertNotNil(Drill.solution(drill), "\(lesson) \(k)")
            }
        }
    }

    func testPlainStrokesDoNotPassTheSpinLessons() {
        for lesson in [Lesson.follow, .draw, .side] {
            for k in 0..<Lesson.attempts {
                let drill = Drill.make(lesson, attempt: k)
                var plain = drill.reference!
                plain.up = 0
                plain.across = 0
                var w = drill.world()
                w.strike(0, plain)
                w.settle()
                XCTAssertNotEqual(drill.judge(ShotOutcome(cue: 0, events: w.events, final: w), final: w), .success, "\(lesson) \(k)")
            }
        }
    }

    func testVerdicts() {
        let drill = Drill.make(.follow, attempt: 0)
        func judge(_ events: [TableEvent], cueAt p: Vec) -> DrillVerdict {
            var w = drill.world()
            w.balls[0].pos = p
            return drill.judge(outcome(events), final: w)
        }
        let zone = drill.zone!
        let contact = drill.balls[1].pos
        let way = (zone.centre - contact).unit
        XCTAssertEqual(judge([], cueAt: .zero), .noContact)
        XCTAssertEqual(judge([hit(0, 1)], cueAt: .zero), .missed)
        XCTAssertEqual(judge([hit(0, 1), drop(0)], cueAt: .zero), .cuePotted)
        XCTAssertEqual(judge([hit(0, 1), drop(1)], cueAt: zone.centre), .success)
        XCTAssertEqual(judge([hit(0, 1), drop(1)], cueAt: zone.centre + way * (zone.radius + 0.1)), .long)
        XCTAssertEqual(judge([hit(0, 1), drop(1)], cueAt: zone.centre - way * (zone.radius + 0.1)), .short)
        XCTAssertEqual(judge([hit(0, 1), drop(1)], cueAt: zone.centre + way.perp * (zone.radius + 0.1)), .aside)
        XCTAssertEqual(Drill.make(.bank, attempt: 0).judge(outcome([hit(0, 1), drop(1)]), final: drill.world()), .noCushion)
    }

    func testStars() {
        XCTAssertEqual([0, 1, 2, 3, 4, 5].map(Lesson.stars), [0, 1, 1, 2, 2, 3])
    }
}

final class LayoutTests: XCTestCase {
    func testEveryChallengeCanBeCleared() {
        XCTAssertEqual(Challenges.all.count, 24)
        for i in Challenges.all.indices {
            let layout = Challenges.layout(i)
            XCTAssertEqual(layout.targets.count, Challenges.all[i].balls)
            let strokes = layout.solve()
            XCTAssertNotNil(strokes, "challenge \(i + 1) seed \(Challenges.all[i].seed)")
            XCTAssertLessThanOrEqual(strokes?.count ?? 99, layout.shots)
        }
    }

    func testTheDailyTableOfAGivenDate() {
        let a = Daily.layout(20261217)
        XCTAssertEqual(a, Daily.layout(20261217))
        XCTAssertNotEqual(a, Daily.layout(20261218))
        for key in [20261217, 20261218, 20261231, 20270101, 20270228] {
            var l = Daily.layout(key)
            l.shots = l.targets.count
            XCTAssertNotNil(l.solve(), "\(key)")
        }
    }

    func testDayKeys() {
        XCTAssertTrue(Daily.isNext(20270101, after: 20261231))
        XCTAssertTrue(Daily.isNext(20280229, after: 20280228))
        XCTAssertFalse(Daily.isNext(20261219, after: 20261217))
    }

    func testClearRun() {
        let layout = Layout(table: .cafe, balls: [0, 1, 2].map { Game.Spot(id: $0, pos: Vec(Double($0) * 0.3, 0)) }, shots: 4)
        var run = ClearRun(layout)
        run.apply(outcome([hit(0, 1), drop(1)]))
        run.apply(outcome([hit(0, 2), drop(2)]))
        XCTAssertEqual(run.status, .cleared)
        XCTAssertEqual(run.stars, 3)
        run = ClearRun(layout)
        run.apply(outcome([hit(0, 1), drop(0)]))
        XCTAssertEqual(run.used, 2, "a scratch costs one more")
        run.apply(outcome([hit(0, 1)]))
        run.apply(outcome([hit(0, 1)]))
        XCTAssertEqual(run.status, .failed)
        XCTAssertEqual(run.stars, 0)
    }
}

final class StorageTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "tests.storage")
        defaults.removePersistentDomain(forName: "tests.storage")
    }

    func testRoundTrip() {
        let store = Store(defaults)
        var s = SettingsData()
        s.language = .pt
        s.house.black = .opposite
        s.colourBlind = true
        store.save(s)
        XCTAssertEqual(store.loadSettings(), s)
        var p = Progress()
        p.records["snooker"] = ModeRecord(played: 4, won: 2, bestRun: 31)
        p.challenges[3] = 2
        p.daily[20261217] = DailyResult(shots: 5, stars: 2, cleared: true)
        p.tournament = Tournament(mode: .carom, seed: 5)
        store.save(p)
        XCTAssertEqual(store.loadProgress(), p)
    }

    func testOldAndDamagedDataKeepsWhatItCan() throws {
        let old = #"{"records":{"eightBall":{"played":9,"won":6}},"pots":77,"cue":"gone","somethingNew":true,"streak":"x"}"#
        let p = try JSONDecoder().decode(Progress.self, from: Data(old.utf8))
        XCTAssertEqual(p.record(.eightBall), ModeRecord(played: 9, won: 6))
        XCTAssertEqual(p.pots, 77)
        XCTAssertEqual(p.cue, .house)
        XCTAssertEqual(p.streak, 0)
        let s = try JSONDecoder().decode(SettingsData.self, from: Data(#"{"language":"pt","appearance":"blue","house":{"black":"any"}}"#.utf8))
        XCTAssertEqual(s.language, .pt)
        XCTAssertEqual(s.appearance, .system)
        XCTAssertEqual(s.house, HouseRules(penalty: .twoShots, black: .any))
    }

    func testASavedMatchResumesWhereItWas() {
        var g = Game(config(.snooker), firstPlayer: 0)
        g.scripted([hit(0, 1), drop(1)])
        g.scripted([hit(0, 18)], nominated: 20)
        let store = Store(defaults)
        store.save(match: g)
        XCTAssertEqual(store.loadMatch(), g)
        store.save(match: nil)
        XCTAssertNil(store.loadMatch())
    }

    func testStreak() {
        let layout = Layout(table: .cafe, balls: [Game.Spot(id: 0, pos: .zero), Game.Spot(id: 1, pos: Vec(0.3, 0))], shots: 3)
        var good = ClearRun(layout)
        good.apply(outcome([hit(0, 1), drop(1)]))
        var p = Progress()
        p.finishDaily(20261230, run: good)
        p.finishDaily(20261231, run: good)
        p.finishDaily(20261231, run: good)
        p.finishDaily(20270101, run: good)
        XCTAssertEqual(p.streak, 3)
        XCTAssertEqual(p.liveStreak(today: 20270102), 3)
        XCTAssertEqual(p.liveStreak(today: 20270103), 0)
        p.finishDaily(20270105, run: good)
        XCTAssertEqual(p.streak, 1)
        XCTAssertEqual(p.bestStreak, 3)
    }

    func testCollectionOpensByPlaying() {
        var p = Progress()
        XCTAssertFalse(CueItem.ash.requirement.isMet(p))
        var g = Game(config(.nineBall), firstPlayer: 0)
        g.scripted([hit(0, 1), drop(9)])
        XCTAssertEqual(g.matchWinner, 0)
        p.finish(g)
        XCTAssertEqual(p.record(.nineBall), ModeRecord(played: 1, won: 1, bestRun: 1))
        XCTAssertTrue(CueItem.ash.requirement.isMet(p))
    }

    func testTournament() {
        var t = Tournament(mode: .eightBall, seed: 3)
        XCTAssertEqual(Set(t.order), Set(RivalID.allCases))
        for k in 0..<4 {
            XCTAssertEqual(t.round, k)
            XCTAssertEqual(t.status, .playing)
            t.finish(won: true)
        }
        XCTAssertEqual(t.status, .won)
        t = Tournament(mode: .eightBall, seed: 3)
        t.finish(won: false)
        XCTAssertEqual(t.status, .lost)
    }
}

final class CatalogueTests: XCTestCase {
    func testEveryKeyExistsInBothLanguages() {
        for key in L.allCases {
            guard let pair = Catalogue.texts[key] else { XCTFail("missing \(key)"); continue }
            XCTAssertFalse(pair.0.isEmpty, "\(key) pt")
            XCTAssertFalse(pair.1.isEmpty, "\(key) en")
            let marks = { (s: String) in s.components(separatedBy: "%").count }
            XCTAssertEqual(marks(pair.0), marks(pair.1), "\(key) placeholders")
        }
    }

    func testPortugueseIsFromPortugal() {
        let words = ["você", "tela", "configurações", "caçapa", "esporte", "celular", "salvar", "deletar"]
        for (key, pair) in Catalogue.texts {
            for w in words { XCTAssertFalse(pair.0.lowercased().components(separatedBy: CharacterSet.letters.inverted).contains(w), "\(key): \(w)") }
        }
    }

    func testFirstLanguage() {
        XCTAssertEqual(AppLanguage.preferred(["pt-PT"]), .pt)
        XCTAssertEqual(AppLanguage.preferred(["fr-FR", "pt-PT"]), .en)
        XCTAssertEqual(AppLanguage.preferred([]), .en)
    }
}
