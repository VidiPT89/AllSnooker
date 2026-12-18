import Foundation

/// A point or a vector on the table, in metres.
struct Vec: Codable, Hashable {
    var x: Double
    var y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    init(angle: Double, length: Double = 1) {
        self.init(cos(angle) * length, sin(angle) * length)
    }

    static let zero = Vec(0, 0)

    @inline(__always) static func + (a: Vec, b: Vec) -> Vec { Vec(a.x + b.x, a.y + b.y) }
    @inline(__always) static func - (a: Vec, b: Vec) -> Vec { Vec(a.x - b.x, a.y - b.y) }
    @inline(__always) static func * (a: Vec, k: Double) -> Vec { Vec(a.x * k, a.y * k) }
    @inline(__always) static func / (a: Vec, k: Double) -> Vec { Vec(a.x / k, a.y / k) }
    @inline(__always) static prefix func - (a: Vec) -> Vec { Vec(-a.x, -a.y) }
    @inline(__always) static func += (a: inout Vec, b: Vec) { a.x += b.x; a.y += b.y }
    @inline(__always) static func -= (a: inout Vec, b: Vec) { a.x -= b.x; a.y -= b.y }

    @inline(__always) func dot(_ b: Vec) -> Double { x * b.x + y * b.y }
    @inline(__always) func cross(_ b: Vec) -> Double { x * b.y - y * b.x }
    /// Turned a quarter anticlockwise.
    @inline(__always) var perp: Vec { Vec(-y, x) }
    @inline(__always) var lengthSquared: Double { x * x + y * y }
    @inline(__always) var length: Double { (x * x + y * y).squareRoot() }
    var angle: Double { atan2(y, x) }
    var unit: Vec {
        let l = length
        return l > 1e-12 ? self / l : Vec(1, 0)
    }

    func distance(to b: Vec) -> Double { (self - b).length }

    /// Distance from this point to the segment between `a` and `b`.
    func distance(toSegment a: Vec, _ b: Vec) -> Double {
        let ab = b - a
        let l2 = ab.lengthSquared
        guard l2 > 1e-12 else { return distance(to: a) }
        let t = max(0, min(1, (self - a).dot(ab) / l2))
        return distance(to: a + ab * t)
    }
}

enum Angle {
    /// The same angle between -π and π.
    static func wrap(_ a: Double) -> Double {
        var r = a.truncatingRemainder(dividingBy: 2 * .pi)
        if r > .pi { r -= 2 * .pi }
        if r < -.pi { r += 2 * .pi }
        return r
    }

    static func degrees(_ d: Double) -> Double { d * .pi / 180 }
}
