import Foundation

/// Balls set up for a puzzle: a challenge or the Table of the Day.
struct Layout: Equatable {
    var table: TableKind
    var balls: [Game.Spot]
    var shots: Int

    var targets: [Int] { balls.map(\.id).filter { $0 != 0 } }

    func world(cloth: ClothSpeed = .normal) -> World {
        World(table: table, balls: balls.map { Ball(id: $0.id, pos: $0.pos) }, cloth: cloth)
    }

    /// Random but fair: balls apart from each other and from the cushions, each with a way to a pocket.
    static func random(table: TableKind, count: Int, shots: Int, seed: UInt64) -> Layout {
        var rng = SeededRandom(seed: seed)
        let spec = TableSpec.of(table)
        for _ in 0..<200 {
            var spots: [Game.Spot] = []
            var ids = Array(1...15)
            ids.shuffle(using: &rng)
            var tries = 0
            while spots.count < count + 1 && tries < 400 {
                tries += 1
                let p = Vec(rng.range(-spec.halfLength + 0.16, spec.halfLength - 0.16),
                            rng.range(-spec.halfWidth + 0.14, spec.halfWidth - 0.14))
                if spots.allSatisfy({ $0.pos.distance(to: p) > 0.2 }) {
                    spots.append(Game.Spot(id: spots.isEmpty ? 0 : ids[spots.count], pos: p))
                }
            }
            guard spots.count == count + 1 else { continue }
            let layout = Layout(table: table, balls: spots, shots: shots)
            let w = layout.world()
            let start = ShotFinder.bestChance(w, cue: spots[0].pos, targets: layout.targets, sigma: 0.006)
            let allOpen = layout.targets.allSatisfy { id in
                let t = w.ball(id)!.pos
                return w.geometry.pockets.contains { hole in
                    let d = (hole.mouth - t).unit
                    return (!hole.isMiddle || d.dot(hole.outward) > 0.6) && w.isClear(from: t, to: hole.mouth, ignoring: [0, id])
                }
            }
            if allOpen && start > 0.55 { return layout }
        }
        return Layout(table: table, balls: [Game.Spot(id: 0, pos: Vec(-0.3, 0)), Game.Spot(id: 1, pos: Vec(0.3, 0.1))], shots: shots)
    }

    /// Shots a perfect hand needs, looking one ball ahead, or nil if it gets stuck.
    func solve() -> [Stroke]? {
        var w = world()
        var left = targets
        var strokes: [Stroke] = []
        while !left.isEmpty {
            guard let cue = w.ball(0), cue.state == .table, strokes.count < shots else { return nil }
            var best: (Double, Stroke, World, Int)?
            let lines = ShotFinder.direct(w, cue: cue.pos, targets: left)
                .sorted { ShotFinder.chance($0, in: w, sigma: 0.004) > ShotFinder.chance($1, in: w, sigma: 0.004) }
            for line in lines.prefix(6) {
                let chance = ShotFinder.chance(line, in: w, sigma: 0.004)
                for speed in [1.1, 1.8, 2.7] {
                    for up in [0.0, 0.4, -0.4] {
                        guard let (stroke, after) = ShotFinder.tune(w, line: line, speed: speed, up: up, across: 0),
                              after.isOnTable(0) else { continue }
                        let rest = left.filter { after.isOnTable($0) }
                        let next = rest.isEmpty ? 1 : ShotFinder.bestChance(after, cue: after.ball(0)!.pos, targets: rest, sigma: 0.004)
                        let score = chance * 0.5 + next + Double(left.count - rest.count)
                        if best == nil || score > best!.0 { best = (score, stroke, after, line.target) }
                    }
                }
            }
            guard let choice = best else { return nil }
            strokes.append(choice.1)
            w = choice.2
            for i in w.balls.indices { w.balls[i].side = 0 }
            left = left.filter { w.isOnTable($0) }
        }
        return strokes
    }
}

/// Twenty-four tables, in two rounds of growing difficulty. Every one can be cleared: the tests do it.
enum Challenges {
    struct Setup {
        let table: TableKind
        let balls: Int
        let shots: Int
        let seed: UInt64
    }

    static let all: [Setup] = [
        Setup(table: .cafe, balls: 1, shots: 1, seed: 11),
        Setup(table: .cafe, balls: 2, shots: 3, seed: 12),
        Setup(table: .international, balls: 2, shots: 2, seed: 13),
        Setup(table: .cafe, balls: 3, shots: 4, seed: 14),
        Setup(table: .blackball, balls: 3, shots: 3, seed: 15),
        Setup(table: .international, balls: 3, shots: 3, seed: 16),
        Setup(table: .cafe, balls: 4, shots: 4, seed: 17),
        Setup(table: .blackball, balls: 4, shots: 4, seed: 18),
        Setup(table: .international, balls: 5, shots: 5, seed: 19),
        Setup(table: .snooker, balls: 4, shots: 4, seed: 20),
        Setup(table: .international, balls: 6, shots: 6, seed: 21),
        Setup(table: .international, balls: 7, shots: 7, seed: 22),
        Setup(table: .portuguese, balls: 3, shots: 3, seed: 23),
        Setup(table: .cafe, balls: 5, shots: 5, seed: 123),
        Setup(table: .blackball, balls: 5, shots: 5, seed: 223),
        Setup(table: .portuguese, balls: 5, shots: 5, seed: 323),
        Setup(table: .snooker, balls: 5, shots: 5, seed: 423),
        Setup(table: .portuguese, balls: 6, shots: 6, seed: 523),
        Setup(table: .blackball, balls: 6, shots: 6, seed: 623),
        Setup(table: .cafe, balls: 7, shots: 7, seed: 723),
        Setup(table: .snooker, balls: 6, shots: 6, seed: 823),
        Setup(table: .international, balls: 8, shots: 8, seed: 923),
        Setup(table: .portuguese, balls: 9, shots: 9, seed: 1023),
        Setup(table: .international, balls: 10, shots: 10, seed: 1123),
    ]

    /// Laid out once: the list shows them all.
    private static let layouts = all.map { Layout.random(table: $0.table, count: $0.balls, shots: $0.shots, seed: $0.seed) }

    static func layout(_ index: Int) -> Layout { layouts[index] }
}

/// One table per calendar day, the same on every device.
enum Daily {
    /// The day as a number, like 20261217, in the calendar of the device.
    static func key(_ date: Date = Date(), calendar: Calendar = Calendar(identifier: .gregorian)) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 2026) * 10_000 + (c.month ?? 1) * 100 + (c.day ?? 1)
    }

    static func date(_ key: Int, calendar: Calendar = Calendar(identifier: .gregorian)) -> Date? {
        calendar.date(from: DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100))
    }

    static func isNext(_ a: Int, after b: Int) -> Bool {
        let calendar = Calendar(identifier: .gregorian)
        guard let from = date(b), let next = calendar.date(byAdding: .day, value: 1, to: from) else { return false }
        return key(next) == a
    }

    /// Four to six balls that can be cleared with one shot each. `shots` is the limit of the attempt.
    static func layout(_ key: Int) -> Layout {
        let kinds: [TableKind] = [.cafe, .international, .blackball]
        var rng = SeededRandom(seed: UInt64(key) &* 2_654_435_761)
        let table = kinds[rng.int(kinds.count)]
        let count = 4 + rng.int(3)
        var last = Layout.random(table: table, count: count, shots: count, seed: rng.next())
        for _ in 0..<24 {
            if last.solve() != nil { break }
            last = Layout.random(table: table, count: count, shots: count, seed: rng.next())
        }
        last.shots = count + 4
        return last
    }
}

/// Progress through a layout: pot everything before the shots run out.
struct ClearRun: Codable, Equatable {
    enum Status: String, Codable { case playing, cleared, failed }

    var total: Int
    var limit: Int
    var used = 0
    var left: Int
    var status = Status.playing

    init(_ layout: Layout) {
        total = layout.targets.count
        limit = layout.shots
        left = total
    }

    /// Potting the cue ball costs one more shot.
    mutating func apply(_ o: ShotOutcome) {
        guard status == .playing else { return }
        used += 1
        if o.cuePotted || o.off.contains(0) { used += 1 }
        left -= Set(o.potted.map(\.ball) + o.off).subtracting([0]).count
        if left <= 0 {
            status = used <= limit ? .cleared : .failed
        } else if used >= limit {
            status = .failed
        }
    }

    /// Three stars for one shot per ball.
    var stars: Int {
        guard status == .cleared else { return 0 }
        if used <= total { return 3 }
        return used <= total + 2 ? 2 : 1
    }
}
