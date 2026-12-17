import UIKit

/// Haptic feedback with the UIKit generators.
@MainActor
final class Haptics {
    static let shared = Haptics()

    enum Kind {
        case light, medium, heavy, selection, success, warning
        /// A collision, by strength 0...1.
        case impact(Double)
    }

    var enabled = true
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let selection = UISelectionFeedbackGenerator()
    private let notice = UINotificationFeedbackGenerator()
    private var last: CFTimeInterval = 0

    private init() {}

    /// Wakes the generators just before a shot, so that the first touch is not late.
    func prepare() {
        guard enabled else { return }
        soft.prepare()
        rigid.prepare()
        heavy.prepare()
    }

    func play(_ kind: Kind) {
        guard enabled else { return }
        let now = CACurrentMediaTime()
        guard now - last >= 0.035 else { return }
        last = now
        switch kind {
        case .light: light.impactOccurred(intensity: 0.7)
        case .medium: medium.impactOccurred()
        case .heavy: heavy.impactOccurred(intensity: 1)
        case .selection: selection.selectionChanged()
        case .success: notice.notificationOccurred(.success)
        case .warning: notice.notificationOccurred(.warning)
        case let .impact(s):
            if s > 0.6 { rigid.impactOccurred(intensity: CGFloat(min(1, s))) } else { soft.impactOccurred(intensity: CGFloat(0.3 + s)) }
        }
    }

    /// The tension of a pull, rising with power.
    func pull(_ power: Double) {
        guard enabled else { return }
        soft.impactOccurred(intensity: CGFloat(0.25 + 0.75 * power))
    }
}
