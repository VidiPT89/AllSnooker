import Foundation

enum TableKind: String, Codable, CaseIterable {
    case cafe, portuguese, international, blackball, snooker, carom
}

/// Measures of a table, in metres. The origin is the centre, x runs along the length,
/// and the break is played from the negative end.
struct TableSpec: Equatable {
    let kind: TableKind
    let length: Double
    let width: Double
    let ballRadius: Double
    let cornerMouth: Double
    let middleMouth: Double
    let holeRadius: Double
    /// Radius of the curve at the pocket jaws: tight on pool tables, wide on snooker tables.
    let jawRadius: Double

    var hasPockets: Bool { kind != .carom }
    var halfLength: Double { length / 2 }
    var halfWidth: Double { width / 2 }

    static func of(_ kind: TableKind) -> TableSpec { all[kind]! }

    private static let all: [TableKind: TableSpec] = [
        .cafe: TableSpec(kind: .cafe, length: 1.98, width: 0.99, ballRadius: 0.028575,
                         cornerMouth: 0.122, middleMouth: 0.132, holeRadius: 0.060, jawRadius: 0.008),
        .portuguese: TableSpec(kind: .portuguese, length: 2.22, width: 1.11, ballRadius: 0.028575,
                               cornerMouth: 0.118, middleMouth: 0.130, holeRadius: 0.060, jawRadius: 0.008),
        .international: TableSpec(kind: .international, length: 2.54, width: 1.27, ballRadius: 0.028575,
                                  cornerMouth: 0.118, middleMouth: 0.130, holeRadius: 0.060, jawRadius: 0.008),
        .blackball: TableSpec(kind: .blackball, length: 1.83, width: 0.915, ballRadius: 0.0254,
                              cornerMouth: 0.092, middleMouth: 0.098, holeRadius: 0.049, jawRadius: 0.028),
        .snooker: TableSpec(kind: .snooker, length: 3.569, width: 1.778, ballRadius: 0.02625,
                            cornerMouth: 0.098, middleMouth: 0.108, holeRadius: 0.053, jawRadius: 0.045),
        .carom: TableSpec(kind: .carom, length: 2.84, width: 1.42, ballRadius: 0.03075,
                          cornerMouth: 0, middleMouth: 0, holeRadius: 0, jawRadius: 0),
    ]

    // MARK: Marks

    /// The line the cue ball is played from after the break is set up.
    var baulkX: Double {
        switch kind {
        case .snooker: return -halfLength + 0.737
        case .blackball: return -halfLength + length / 5
        default: return -length / 4
        }
    }

    /// Radius of the D, on the snooker table only.
    var dRadius: Double { kind == .snooker ? 0.292 : 0 }
    var footSpot: Vec { Vec(length / 4, 0) }

    /// Spot of each snooker colour, by value from 2 to 7.
    func colourSpot(_ value: Int) -> Vec {
        switch value {
        case 2: return Vec(baulkX, -dRadius)
        case 3: return Vec(baulkX, dRadius)
        case 4: return Vec(baulkX, 0)
        case 5: return .zero
        case 6: return Vec(halfLength / 2, 0)
        default: return Vec(halfLength - 0.324, 0)
        }
    }
}

struct Pocket: Equatable {
    let index: Int
    let centre: Vec
    let radius: Double
    let isMiddle: Bool
    /// Middle of the opening, where a pot should be aimed.
    let mouth: Vec
    /// Points out of the table.
    let outward: Vec
}

/// The fixed parts of a table: cushions, jaws and pockets.
struct TableGeometry {
    struct Wall {
        let a: Vec
        let b: Vec
        let normal: Vec
        let direction: Vec
        let length: Double
        let isJaw: Bool

        init(_ a: Vec, _ b: Vec, normal: Vec, isJaw: Bool) {
            self.a = a
            self.b = b
            self.normal = normal
            self.isJaw = isJaw
            length = (b - a).length
            direction = (b - a) / max(length, 1e-12)
        }
    }

    struct Corner {
        let centre: Vec
        let radius: Double
    }

    let spec: TableSpec
    let walls: [Wall]
    let corners: [Corner]
    let pockets: [Pocket]
    /// Outline of each cushion, for drawing.
    let cushions: [[Vec]]

    static func of(_ kind: TableKind) -> TableGeometry { all[kind]! }

    private static let all: [TableKind: TableGeometry] =
        Dictionary(uniqueKeysWithValues: TableKind.allCases.map { ($0, TableGeometry(.of($0))) })

    init(_ spec: TableSpec) {
        self.spec = spec
        let hx = spec.halfLength, hy = spec.halfWidth
        let depth = TableGeometry.cushionDepth

        guard spec.hasPockets else {
            walls = [
                Wall(Vec(-hx, hy), Vec(hx, hy), normal: Vec(0, -1), isJaw: false),
                Wall(Vec(-hx, -hy), Vec(hx, -hy), normal: Vec(0, 1), isJaw: false),
                Wall(Vec(hx, -hy), Vec(hx, hy), normal: Vec(-1, 0), isJaw: false),
                Wall(Vec(-hx, -hy), Vec(-hx, hy), normal: Vec(1, 0), isJaw: false),
            ]
            corners = []
            pockets = []
            let ox = hx + depth, oy = hy + depth
            cushions = [
                [Vec(-hx, hy), Vec(hx, hy), Vec(ox, oy), Vec(-ox, oy)],
                [Vec(-hx, -hy), Vec(hx, -hy), Vec(ox, -oy), Vec(-ox, -oy)],
                [Vec(hx, -hy), Vec(hx, hy), Vec(ox, oy), Vec(ox, -oy)],
                [Vec(-hx, -hy), Vec(-hx, hy), Vec(-ox, oy), Vec(-ox, -oy)],
            ]
            return
        }

        let rho = spec.jawRadius
        let cornerSetback = 2.0.squareRoot() * (spec.cornerMouth / 2 + rho) - rho
        let middleSetback = spec.middleMouth / 2 + rho
        let converge = Angle.degrees(spec.kind == .snooker || spec.kind == .blackball ? 4 : 8)

        var pocketList: [Pocket] = []
        let inset = 0.007
        for (i, c) in [Vec(-1, -1), Vec(-1, 1), Vec(1, 1), Vec(1, -1)].enumerated() {
            let corner = Vec(c.x * hx, c.y * hy)
            let out = c.unit
            pocketList.append(Pocket(index: i, centre: corner + c * inset, radius: spec.holeRadius, isMiddle: false,
                                     mouth: corner - out * (spec.cornerMouth * 0.22), outward: out))
        }
        for (i, sy) in [1.0, -1.0].enumerated() {
            pocketList.append(Pocket(index: 4 + i, centre: Vec(0, sy * (hy + spec.holeRadius * 0.82)),
                                     radius: spec.holeRadius, isMiddle: true,
                                     mouth: Vec(0, sy * (hy + 0.004)), outward: Vec(0, sy)))
        }
        pockets = pocketList

        var wallList: [Wall] = []
        var cornerList: [Corner] = []
        var outlines: [[Vec]] = []

        /// One cushion from `start` to `end` along the nose line. Each end knows the way into its pocket.
        func rail(from start: Vec, to end: Vec, inward n: Vec, startFacing: Vec, endFacing: Vec) {
            wallList.append(Wall(start, end, normal: n, isJaw: false))
            let along = (end - start).unit
            var outline: [Vec] = []

            func jaw(at point: Vec, facing f: Vec, side: Vec) -> [Vec] {
                let centre = point - n * rho
                cornerList.append(Corner(centre: centre, radius: rho))
                // The facing is tangent to the curve; its normal looks at the middle of the opening.
                var nf = f.perp
                if nf.dot(side) < 0 { nf = -nf }
                let from = centre + nf * rho
                let reach = max(0.02, (depth - (point - from).dot(n)) / max(0.2, -f.dot(n)))
                let to = from + f * reach
                wallList.append(Wall(from, to, normal: nf, isJaw: true))
                var arc: [Vec] = []
                let a0 = n.angle, a1 = nf.angle
                let sweep = Angle.wrap(a1 - a0)
                for k in 0...6 { arc.append(centre + Vec(angle: a0 + sweep * Double(k) / 6, length: rho)) }
                arc.append(to)
                return arc
            }

            outline += jaw(at: start, facing: startFacing, side: -along).reversed()
            outline += jaw(at: end, facing: endFacing, side: along)
            outlines.append(outline)
        }

        func turned(_ v: Vec, _ a: Double) -> Vec {
            Vec(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))
        }

        /// The way into a pocket, leaning `converge` towards its middle line.
        func facing(_ out: Vec, jawPoint: Vec, pocket: Pocket) -> Vec {
            let side = out.cross(jawPoint - pocket.centre)
            return turned(out, side > 0 ? -converge : converge)
        }

        for sy in [1.0, -1.0] {
            for sx in [-1.0, 1.0] {
                let cornerPoint = Vec(sx * (hx - cornerSetback), sy * hy)
                let middlePoint = Vec(sx * middleSetback, sy * hy)
                let corner = pocketList.first { !$0.isMiddle && $0.centre.x * sx > 0 && $0.centre.y * sy > 0 }!
                let middle = pocketList.first { $0.isMiddle && $0.centre.y * sy > 0 }!
                rail(from: middlePoint, to: cornerPoint, inward: Vec(0, -sy),
                     startFacing: facing(middle.outward, jawPoint: middlePoint, pocket: middle),
                     endFacing: facing(corner.outward, jawPoint: cornerPoint, pocket: corner))
            }
        }
        for sx in [-1.0, 1.0] {
            let low = Vec(sx * hx, -(hy - cornerSetback))
            let high = Vec(sx * hx, hy - cornerSetback)
            let lowPocket = pocketList.first { !$0.isMiddle && $0.centre.x * sx > 0 && $0.centre.y < 0 }!
            let highPocket = pocketList.first { !$0.isMiddle && $0.centre.x * sx > 0 && $0.centre.y > 0 }!
            rail(from: low, to: high, inward: Vec(-sx, 0),
                 startFacing: facing(lowPocket.outward, jawPoint: low, pocket: lowPocket),
                 endFacing: facing(highPocket.outward, jawPoint: high, pocket: highPocket))
        }
        walls = wallList
        corners = cornerList
        cushions = outlines
    }

    static let cushionDepth = 0.048
    static let frameWidth = 0.095
    /// From the nose of the cushion to the outer edge of the wood.
    static let border = cushionDepth + frameWidth

    /// Corner pockets face the diagonal one; middle pockets face each other.
    static func opposite(_ pocket: Int) -> Int {
        switch pocket {
        case 0: return 2
        case 1: return 3
        case 2: return 0
        case 3: return 1
        case 4: return 5
        default: return 4
        }
    }
}
