import SwiftUI
import UIKit

/// The gold and the cloth green of the logo, on near-black or on warm white.
enum Palette {
    static let ink = Color(hex: 0x0A0A0F)
    /// The dark green of the presentation, the same as the launch screen.
    static let night = Color(hex: 0x04140E)
    static let orange = Color(hex: 0xF99C00)
    static let amber = Color(hex: 0xFCBB00)
    static let orangeDeep = Color(hex: 0xDD7400)
    static let danger = Color(hex: 0xEF4444)
    static let ok = Color(hex: 0x22C55E)

    /// Screen background: green so dark that it is nearly black, or whitewash.
    static let chrome = Color(dynamic: UIColor(hex: 0x050B09), light: UIColor(hex: 0xF7F3EA))
    /// A second tone for gradients behind the chrome.
    static let chrome2 = Color(dynamic: UIColor(hex: 0x0B1F17), light: UIColor(hex: 0xE6E8D6))
    /// Raised surfaces.
    static let surface = Color(dynamic: UIColor(hex: 0x10201A), light: UIColor(hex: 0xFFFDF8))
    static let surfaceStroke = Color(dynamic: UIColor(red: 0.99, green: 0.80, blue: 0.35, alpha: 0.16), light: UIColor(red: 0.45, green: 0.32, blue: 0.12, alpha: 0.14))
    static let text = Color(dynamic: UIColor(hex: 0xE2E8F0), light: UIColor(hex: 0x0A0A0F))
    static let secondaryText = Color(dynamic: UIColor(hex: 0x94A3B8), light: UIColor(hex: 0x5B5246))
    static let faintText = Color(dynamic: UIColor(hex: 0x5B6474), light: UIColor(hex: 0x8F8576))
    /// Orange that reads on both backgrounds.
    static let accentText = Color(dynamic: UIColor(hex: 0xFCBB00), light: UIColor(hex: 0xB45F00))
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    init(dynamic dark: UIColor, light: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

extension Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

// MARK: - Type

enum Typo {
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
    static let heading = Font.system(.title3, design: .rounded).weight(.bold)
    static let label = Font.system(.subheadline, design: .rounded).weight(.semibold)
    static let caption = Font.system(.caption, design: .rounded).weight(.bold)
}

// MARK: - Motion

enum Motion {
    static let surface = Animation.spring(response: 0.42, dampingFraction: 0.78)
    static let button = Animation.spring(response: 0.24, dampingFraction: 0.72)
    static let pop = Animation.spring(response: 0.36, dampingFraction: 0.56)
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    var tall = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(tall ? .title3 : .headline, design: .rounded).weight(.heavy))
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, minHeight: tall ? 62 : 52)
            .padding(.horizontal, 18)
            .background(
                RoundedRectangle(cornerRadius: tall ? 22 : 18, style: .continuous)
                    .fill(LinearGradient(colors: [Palette.amber, Palette.orange, Palette.orangeDeep],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay { if tall && isEnabled { Shine().clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)) } }
                    .shadow(color: Palette.orange.opacity(configuration.isPressed ? 0.2 : 0.5),
                            radius: configuration.isPressed ? 4 : 16, y: configuration.isPressed ? 2 : 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: tall ? 22 : 18, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.05)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)
            )
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.96 : 1)
            .animation(Motion.button, value: configuration.isPressed)
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.shared.play(.light) }
            }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(Palette.text)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Palette.surface)
                    .shadow(color: .black.opacity(configuration.isPressed ? 0.04 : 0.12), radius: 8, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Palette.orange.opacity(0.7), lineWidth: 1.5)
            )
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.96 : 1)
            .animation(Motion.button, value: configuration.isPressed)
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.shared.play(.light) }
            }
    }
}

/// A round icon button.
struct IconButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var size: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
            .foregroundStyle(Palette.text)
            .frame(width: size, height: size)
            .background(Circle().fill(Palette.surface))
            .overlay(Circle().strokeBorder(Palette.surfaceStroke, lineWidth: 1))
            .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.9 : 1)
            .animation(Motion.button, value: configuration.isPressed)
            .contentShape(Circle())
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.shared.play(.light) }
            }
    }
}

/// Cards and tiles that press in with a spring.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.965 : 1)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(Motion.button, value: configuration.isPressed)
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.shared.play(.light) }
            }
    }
}

// MARK: - Surfaces

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Palette.surface)
                    .shadow(color: .black.opacity(0.14), radius: 16, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Palette.surfaceStroke, lineWidth: 1)
                    .allowsHitTesting(false)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16, radius: CGFloat = 24) -> some View {
        modifier(CardBackground(padding: padding, radius: radius))
    }

    /// Enters from below with a spring, after `delay`, unless Reduce Motion is on.
    func cascade(_ index: Int, shown: Bool) -> some View {
        modifier(CascadeIn(index: index, shown: shown))
    }
}

struct CascadeIn: ViewModifier {
    var index: Int
    var shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 26)
            .scaleEffect(shown || reduceMotion ? 1 : 0.97)
            .animation(reduceMotion ? .easeOut(duration: 0.25)
                       : Motion.surface.delay(Double(index) * 0.06), value: shown)
    }
}

/// The wordmark, in the gold and silver of the logo.
struct Wordmark: View {
    var size: CGFloat = 52
    /// On a picture or a dark card, whatever the appearance.
    var onDark = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let silver = onDark || scheme == .dark
        (Text("All").foregroundStyle(LinearGradient(colors: [Palette.amber, Palette.orange, Palette.orangeDeep], startPoint: .top, endPoint: .bottom))
            + Text("Snookers").foregroundStyle(LinearGradient(colors: silver ? [.white, Color(hex: 0xDDE3EA), Color(hex: 0x9AA6B4)] : [Color(hex: 0x1F4A37), Color(hex: 0x0B2A1D)],
                                                               startPoint: .top, endPoint: .bottom)))
            .font(.system(size: size, weight: .black).italic())
            .tracking(-size * 0.035)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityLabel("AllSnookers")
    }
}

/// A segmented chooser with an orange thumb that slides between choices.
struct OrangeSegmented<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var identifier: String?
    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.0) { option in
                let selected = option.0 == selection
                Button {
                    guard option.0 != selection else { return }
                    SoundEngine.shared.play(.tick)
                    Haptics.shared.play(.selection)
                    if reduceMotion { selection = option.0 } else {
                        withAnimation(Motion.button) { selection = option.0 }
                    }
                } label: {
                    Text(option.1)
                        .font(.system(.subheadline, design: .rounded).weight(selected ? .heavy : .semibold))
                        .lineLimit(option.1.count > 12 && options.count > 2 ? 2 : 1)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.65)
                        .padding(.horizontal, 8)
                        .foregroundStyle(selected ? Palette.ink : Palette.text)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(LinearGradient(colors: [Palette.amber, Palette.orange], startPoint: .top, endPoint: .bottom))
                                    .shadow(color: Palette.orange.opacity(0.4), radius: 6, y: 2)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(identifier.map { "\($0).\(option.0)" } ?? "")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Palette.chrome2.opacity(0.7)))
        .overlay(Capsule().strokeBorder(Palette.surfaceStroke, lineWidth: 1))
    }
}

/// A small section title in capitals.
struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(Typo.caption)
            .tracking(1.2)
            .foregroundStyle(Palette.secondaryText)
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Up to three stars.
struct StarsView: View {
    let count: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < count ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(i < count ? Palette.amber : Palette.faintText)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count)/3")
    }
}

/// The app icon, drawn with the same rounded corners as on the home screen.
struct AppLogo: View {
    var size: CGFloat = 96
    var shines = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)
        Image("Logo")
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .overlay { if shines { Shine(every: 3.4, strength: 0.55) } }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Palette.amber.opacity(0.35), lineWidth: max(0.5, size / 160)).allowsHitTesting(false))
            .shadow(color: .black.opacity(0.35), radius: size * 0.1, y: size * 0.04)
            .accessibilityLabel("AllSnookers")
    }
}
