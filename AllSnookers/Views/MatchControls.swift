import SwiftUI

/// Pull down and release. The further the pull, the harder the shot.
struct PowerBar: View {
    @Environment(AppModel.self) private var app
    let controller: MatchController
    var width: CGFloat = 40
    @GestureState private var dragging = false
    @State private var notch = 0

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            let travel = height * 0.80
            let power = controller.power
            ZStack(alignment: .top) {
                Capsule().fill(.black.opacity(0.45))
                Capsule()
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                // Filled from the top as the cue goes back
                Capsule()
                    .fill(LinearGradient(colors: [Palette.amber, Palette.orange, Palette.danger], startPoint: .top, endPoint: .bottom))
                    .mask(alignment: .top) { Rectangle().frame(height: max(0, power * travel + height * 0.05)) }
                    .opacity(0.85)
                    .padding(3)
                VStack(spacing: 0) {
                    ForEach(0..<9, id: \.self) { k in
                        Spacer()
                        Rectangle().fill(.white.opacity(k == 4 ? 0.5 : 0.25)).frame(width: width * (k == 4 ? 0.5 : 0.32), height: 1)
                    }
                    Spacer()
                }
                CueStick(item: app.progress.cue)
                    .frame(width: max(8, width * 0.26), height: height * 0.86)
                    .offset(y: height * 0.03 + power * travel)
                    .shadow(color: .black.opacity(0.5), radius: 3, x: 2)
            }
            .clipShape(Capsule())
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .updating($dragging) { _, state, _ in state = true }
                    .onChanged { value in
                        guard controller.canAct else { return }
                        let p = max(0, min(1, value.translation.height / travel))
                        controller.power = p
                        let n = Int(p * 10)
                        if n != notch {
                            notch = n
                            Haptics.shared.pull(p)
                            if n == 8 { SoundEngine.shared.play(.chalk) }
                        }
                    }
                    .onEnded { _ in
                        notch = 0
                        controller.release()
                    }
            )
            // The system can cancel the touch without ending it: put the cue back.
            .onChange(of: dragging) { _, now in
                if !now {
                    Task { @MainActor in if controller.phase == .aiming && controller.canAct { controller.power = 0 } }
                }
            }
        }
        .frame(width: width)
        .opacity(controller.canAct ? 1 : 0.45)
        .animation(.easeInOut(duration: 0.2), value: controller.canAct)
        .accessibilityElement()
        .accessibilityLabel(app.t[.power])
        .accessibilityValue("\(Int(controller.power * 100))%")
        .accessibilityHint(app.t[.pullHint])
        .accessibilityAdjustableAction { direction in
            guard controller.canAct else { return }
            controller.power = max(0, min(1, controller.power + (direction == .increment ? 0.1 : -0.1)))
        }
        .accessibilityAction { controller.release() }
        .accessibilityIdentifier("power")
    }
}

/// The cue, standing, with the tip up.
struct CueStick: View {
    let item: CueItem

    var body: some View {
        Canvas { c, size in
            let (shaft, butt, ring) = item.rgb
            let w = size.width, h = size.height
            let body = Path { p in
                p.move(to: CGPoint(x: w * 0.30, y: 0))
                p.addLine(to: CGPoint(x: w * 0.70, y: 0))
                p.addLine(to: CGPoint(x: w, y: h))
                p.addLine(to: CGPoint(x: 0, y: h))
                p.closeSubpath()
            }
            c.clip(to: body)
            func fill(_ rgb: RGB, _ from: Double, _ to: Double) {
                c.fill(Path(CGRect(x: 0, y: from * h, width: w, height: (to - from) * h)), with: .linearGradient(
                    Gradient(colors: [rgb.darker(0.4).color, rgb.lighter(0.3).color, rgb.color, rgb.darker(0.5).color]), startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))
            }
            fill(shaft, 0, 0.6)
            fill(butt, 0.56, 1)
            fill(ring, 0.55, 0.565)
            fill(ring, 0.84, 0.85)
            fill(RGB(0xF4EBD8), 0.012, 0.035)
            fill(RGB(0x3D7FB8), 0, 0.012)
        }
        .accessibilityHidden(true)
    }
}

/// A small white with the point of contact. A tap opens the big one.
struct SpinButton: View {
    @Environment(AppModel.self) private var app
    let controller: MatchController
    var size: CGFloat
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            SpinBall(up: controller.up, across: controller.across, size: size)
        }
        .buttonStyle(PressableStyle())
        .disabled(!controller.canAct)
        .opacity(controller.canAct ? 1 : 0.5)
        .accessibilityLabel(app.t[.spin])
        .accessibilityIdentifier("spin")
    }
}

struct SpinBall: View {
    let up: Double
    let across: Double
    var size: CGFloat

    var body: some View {
        let risky = (up * up + across * across).squareRoot() > Stroke.safeOffset
        ZStack {
            Circle().fill(RadialGradient(colors: [.white, Color(hex: 0xEFE9DA), Color(hex: 0xA79F8D)], center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: size * 0.75))
            Circle().strokeBorder(Color(hex: 0x8D8472).opacity(0.5), style: StrokeStyle(lineWidth: max(0.8, size / 160), dash: [size / 36])).frame(width: size * Stroke.safeOffset, height: size * Stroke.safeOffset)
            Path { p in
                p.move(to: CGPoint(x: size / 2, y: size * 0.22))
                p.addLine(to: CGPoint(x: size / 2, y: size * 0.78))
                p.move(to: CGPoint(x: size * 0.22, y: size / 2))
                p.addLine(to: CGPoint(x: size * 0.78, y: size / 2))
            }
            .stroke(Color(hex: 0x8D8472).opacity(0.35), lineWidth: max(0.6, size / 200))
            Circle()
                .fill(risky ? Palette.danger : Palette.orangeDeep)
                .overlay(Circle().strokeBorder(.white.opacity(0.8), lineWidth: max(1, size / 110)))
                .frame(width: size * 0.17, height: size * 0.17)
                .offset(x: across * size / 2, y: -up * size / 2)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.4), radius: size * 0.06, y: size * 0.04)
    }
}

struct SpinPanel: View {
    @Environment(AppModel.self) private var app
    let controller: MatchController
    let close: () -> Void
    private let size: CGFloat = 216

    var body: some View {
        let risky = (controller.up * controller.up + controller.across * controller.across).squareRoot() > Stroke.safeOffset
        VStack(spacing: 16) {
            Text(app.t[.spin]).font(Typo.heading).foregroundStyle(Palette.text)
            SpinBall(up: controller.up, across: controller.across, size: size)
                .contentShape(Circle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    var x = (value.location.x - size / 2) / (size / 2), y = -(value.location.y - size / 2) / (size / 2)
                    let l = (x * x + y * y).squareRoot()
                    if l > Stroke.maxOffset { x *= Stroke.maxOffset / l; y *= Stroke.maxOffset / l }
                    // A light pull to the centre and to the axes
                    if abs(x) < 0.05 { x = 0 }
                    if abs(y) < 0.05 { y = 0 }
                    controller.across = x
                    controller.up = y
                })
                .accessibilityElement()
                .accessibilityLabel(app.t[.spin])
                .accessibilityAdjustableAction { controller.up = max(-0.5, min(0.5, controller.up + ($0 == .increment ? 0.1 : -0.1))) }
            Text(risky ? app.t[.miscueRisk] : " ")
                .font(Typo.caption)
                .foregroundStyle(Palette.danger)
            HStack(spacing: 10) {
                Button(app.t[.spinCentre]) {
                    withAnimation(Motion.button) { controller.up = 0; controller.across = 0 }
                }
                .buttonStyle(SecondaryButtonStyle())
                Button(app.t[.confirm], action: close)
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("spin.done")
            }
        }
        .frame(width: 270)
        .card(padding: 20, radius: 28)
    }
}

/// A toothed wheel for the last tenths of a degree.
struct FineWheel: View {
    @Environment(AppModel.self) private var app
    let controller: MatchController
    var vertical = false
    @State private var last: CGFloat = 0
    @State private var offset: CGFloat = 0

    var body: some View {
        Canvas { c, size in
            let length = vertical ? size.height : size.width, thick = vertical ? size.width : size.height
            let gap: CGFloat = 9
            var x = offset.truncatingRemainder(dividingBy: gap)
            if x < 0 { x += gap }
            while x < length {
                // Closer together at the ends, like a wheel seen from the side
                let k = x / length * 2 - 1
                let shown = length / 2 * (1 + sin(k * .pi / 2))
                let light = cos(k * .pi / 2)
                let rect = vertical ? CGRect(x: thick * 0.24, y: shown, width: thick * 0.52, height: 1.6) : CGRect(x: shown, y: thick * 0.24, width: 1.6, height: thick * 0.52)
                c.fill(Path(rect), with: .color(.white.opacity(0.15 + 0.6 * light)))
                x += gap
            }
            let mark = vertical ? CGRect(x: thick * 0.12, y: length / 2 - 1.5, width: thick * 0.76, height: 3) : CGRect(x: length / 2 - 1.5, y: thick * 0.12, width: 3, height: thick * 0.76)
            c.fill(Path(roundedRect: mark, cornerRadius: 1.5), with: .color(Palette.orange))
        }
        .background(LinearGradient(colors: [.black.opacity(0.7), .black.opacity(0.35), .black.opacity(0.7)], startPoint: vertical ? .top : .leading, endPoint: vertical ? .bottom : .trailing))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 1))
        .frame(width: vertical ? 42 : nil, height: vertical ? nil : 42)
        .frame(maxWidth: vertical ? 42 : 420, maxHeight: vertical ? 240 : 42)
        .frame(maxWidth: vertical ? nil : .infinity)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in
                let now = vertical ? value.translation.height : value.translation.width
                let d = now - last
                last = now
                offset += d
                controller.turnAim(by: -Double(d) * 0.00035 * app.settings.sensitivity)
            }
            .onEnded { _ in last = 0 })
        .opacity(controller.canAct ? 1 : 0.45)
        .accessibilityElement()
        .accessibilityLabel(app.t[.fineAim])
        .accessibilityAdjustableAction { controller.turnAim(by: $0 == .increment ? -0.003 : 0.003) }
        .accessibilityIdentifier("fineWheel")
    }
}
