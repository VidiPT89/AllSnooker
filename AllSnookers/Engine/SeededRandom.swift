import Foundation

/// SplitMix64: the same seed gives the same numbers on every device.
struct SeededRandom: RandomNumberGenerator, Codable, Equatable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// From 0 up to, but not including, 1.
    mutating func unit() -> Double { Double(next() >> 11) / 9_007_199_254_740_992.0 }

    mutating func range(_ low: Double, _ high: Double) -> Double { low + (high - low) * unit() }

    mutating func int(_ count: Int) -> Int { count > 0 ? Int(next() % UInt64(count)) : 0 }

    /// Normal distribution with mean 0 and deviation 1.
    mutating func gaussian() -> Double {
        let u = max(unit(), 1e-12)
        let v = unit()
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}
