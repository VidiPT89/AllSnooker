import Foundation

/// The balls of each game before the break. The tiny gaps come from the seed.
enum Racks {
    static func make(_ config: MatchConfig, frame: Int) -> [Game.Spot] {
        let spec = TableSpec.of(config.table)
        var rng = SeededRandom(seed: config.seed &+ UInt64(frame) &* 7919)
        let r = spec.ballRadius

        /// Rows behind `apex`, the first with one ball.
        func triangle(_ apex: Vec, rows: Int) -> [Vec] {
            var spots: [Vec] = []
            let pitch = 2 * r + 0.0006
            for row in 0..<rows {
                for k in 0...row {
                    spots.append(Vec(apex.x + Double(row) * pitch * 3.0.squareRoot() / 2,
                                     apex.y + (Double(k) - Double(row) / 2) * pitch))
                }
            }
            return spots.map { $0 + Vec(rng.range(-0.00025, 0.00025), rng.range(-0.00025, 0.00025)) }
        }

        var out: [Game.Spot] = []
        switch config.mode {
        case .eightBall:
            let spots = triangle(spec.footSpot, rows: 5)
            var low = Array(1...7), high = Array(9...15)
            low.shuffle(using: &rng)
            high.shuffle(using: &rng)
            // The 8 in the middle and one of each kind in the back corners.
            var slots = [Int?](repeating: nil, count: 15)
            slots[4] = 8
            slots[10] = low.removeLast()
            slots[14] = high.removeLast()
            var rest = low + high
            rest.shuffle(using: &rng)
            for i in 0..<15 where slots[i] == nil { slots[i] = rest.removeLast() }
            out = (0..<15).map { Game.Spot(id: slots[$0]!, pos: spots[$0]) }
            out.append(Game.Spot(id: 0, pos: Vec(spec.baulkX - 0.03, 0.06)))
        case .blackball:
            let pitch = (2 * r + 0.0006) * 3.0.squareRoot() / 2
            let spots = triangle(spec.footSpot - Vec(2 * pitch, 0), rows: 5)
            let pattern = [1, 9, 2, 3, 8, 10, 11, 4, 12, 5, 6, 13, 7, 14, 15]
            out = (0..<15).map { Game.Spot(id: pattern[$0], pos: spots[$0]) }
            out.append(Game.Spot(id: 0, pos: Vec(spec.baulkX - 0.03, 0.05)))
        case .nineBall:
            let all = triangle(spec.footSpot, rows: 5)
            let diamond = [0, 1, 2, 3, 4, 5, 7, 8, 12].map { all[$0] }
            var middle = Array(2...8)
            middle.shuffle(using: &rng)
            for (i, p) in diamond.enumerated() {
                let id = i == 0 ? 1 : i == 4 ? 9 : middle.removeLast()
                out.append(Game.Spot(id: id, pos: p))
            }
            out.append(Game.Spot(id: 0, pos: Vec(spec.baulkX - 0.03, 0.12)))
        case .tenBall:
            let spots = triangle(spec.footSpot, rows: 4)
            var rest = Array(2...9)
            rest.shuffle(using: &rng)
            for (i, p) in spots.enumerated() {
                let id = i == 0 ? 1 : i == 4 ? 10 : rest.removeLast()
                out.append(Game.Spot(id: id, pos: p))
            }
            out.append(Game.Spot(id: 0, pos: Vec(spec.baulkX - 0.03, 0.12)))
        case .snooker:
            let rows = config.reds >= 15 ? 5 : config.reds >= 10 ? 4 : 3
            let apex = spec.colourSpot(6) + Vec(2 * r + 0.003, 0)
            for (i, p) in triangle(apex, rows: rows).enumerated() { out.append(Game.Spot(id: i + 1, pos: p)) }
            for v in 2...7 { out.append(Game.Spot(id: Snooker.ball(value: v), pos: spec.colourSpot(v))) }
            out.append(Game.Spot(id: 0, pos: Vec(spec.baulkX - 0.02, -0.17)))
        case .carom:
            out = [
                Game.Spot(id: 0, pos: Vec(spec.baulkX, 0.18)),
                Game.Spot(id: 1, pos: Vec(spec.baulkX, 0)),
                Game.Spot(id: 2, pos: Vec(spec.length / 4, 0)),
            ]
        }
        out.sort { $0.id < $1.id }
        return out
    }
}
