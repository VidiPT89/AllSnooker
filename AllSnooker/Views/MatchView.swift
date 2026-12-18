import SwiftUI
import SpriteKit

/// The table with its scoreboard, controls and panels.
struct MatchView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let controller: MatchController
    @State private var scene: TableScene
    @State private var showSpin = false
    @State private var showPause = false
    @State private var showRules = false
    @State private var ask: Ask?

    private enum Ask: Identifiable { case concede, restart; var id: Self { self } }

    init(controller: MatchController, style: TableScene.Style) {
        self.controller = controller
        _scene = State(initialValue: TableScene(controller: controller, style: style))
    }

    var body: some View {
        GeometryReader { geometry in
            let safe = geometry.safeAreaInsets
            let full = CGSize(width: geometry.size.width + safe.leading + safe.trailing, height: geometry.size.height + safe.top + safe.bottom)
            let portrait = full.height >= full.width
            let big = min(full.width, full.height) > 600
            let bar: CGFloat = big ? 64 : 48
            let left = app.settings.barSide == .left
            let top: CGFloat = portrait ? (big ? 104 : 92) : (big ? 84 : 50)
            let bottom: CGFloat = portrait ? (big ? 96 : 76) : (big ? 24 : 6)
            let side: CGFloat = portrait ? 6 : (big ? 84 : 66)
            let insets = UIEdgeInsets(top: safe.top + top, left: safe.leading + (left ? bar + 8 : side),
                                      bottom: safe.bottom + bottom, right: safe.trailing + (left ? side : bar + 8))
            ZStack {
                RoomBackground()
                SpriteView(scene: scene, preferredFramesPerSecond: 120, options: [.allowsTransparency, .ignoresSiblingOrder])
                    .ignoresSafeArea()
                    .onAppear { scene.insets = insets }
                    .onChange(of: insets) { _, new in scene.insets = new }
                    .accessibilityElement()
                    .accessibilityLabel(app.t[.tableWord])
                    .accessibilityValue(tableState)
                    .accessibilityActions {
                        if controller.canAct {
                            ForEach(controller.aimChoices, id: \.self) { id in
                                Button(app.t(.aimAtBall, app.t.ball(id, controller.mode))) { controller.aim(atBall: id) }
                            }
                        }
                    }
                    .accessibilityIdentifier("table")

                if portrait {
                    VStack(spacing: 0) {
                        ScoreHeader(controller: controller, pause: openPause)
                            .frame(height: top)
                        Spacer(minLength: 0)
                        HStack(spacing: 12) {
                            SpinButton(controller: controller, size: big ? 68 : 56) { withAnimation(Motion.surface) { showSpin = true } }
                            FineWheel(controller: controller)
                            extraButton
                        }
                        .padding(.horizontal, 14)
                        .frame(height: bottom)
                    }
                    .padding(.top, 2)
                    HStack {
                        if !left { Spacer() }
                        PowerBar(controller: controller, width: bar - 8)
                            .frame(height: min(360, geometry.size.height * 0.44))
                            .padding(.horizontal, 6)
                        if left { Spacer() }
                    }
                } else {
                    VStack(spacing: 0) {
                        ScoreHeader(controller: controller, pause: openPause).frame(height: top)
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 0) {
                        if left { power(bar, geometry.size.height - top) }
                        if !left { tools(big) }
                        Spacer()
                        if left { tools(big) }
                        if !left { power(bar, geometry.size.height - top) }
                    }
                    .padding(.top, top)
                }

                banner(top: top)
                overlays
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear {
            if case .match(let game) = controller.kind, !app.progress.rulesSeen.contains(game.config.mode.rawValue) {
                showRules = true
                controller.isPaused = true
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active && controller.phase != .finished { openPause() } }
        .alert(ask == .concede ? app.t[.concedeAsk] : app.t[.restartAsk], isPresented: Binding(get: { ask != nil }, set: { if !$0 { ask = nil } }), presenting: ask) { item in
            Button(item == .concede ? app.t[.concede] : app.t[.restart], role: .destructive) {
                showPause = false
                if item == .concede { controller.isPaused = false; controller.concede() } else { app.replaySession() }
            }
            Button(app.t[.cancel], role: .cancel) {}
        }
    }

    private func power(_ bar: CGFloat, _ height: CGFloat) -> some View {
        PowerBar(controller: controller, width: bar - 8).frame(height: min(380, height - 12)).padding(.horizontal, 4)
    }

    private func tools(_ big: Bool) -> some View {
        VStack(spacing: 12) {
            extraButton
            FineWheel(controller: controller, vertical: true)
            SpinButton(controller: controller, size: big ? 68 : 52) { withAnimation(Motion.surface) { showSpin = true } }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 6)
        .frame(maxHeight: 400)
    }

    private var tableState: String {
        var parts = [app.t(.tableState, controller.ballsOnTable)]
        if let g = controller.game {
            parts.append(app.t(.turnOf, controller.name(g.turn)))
            let on = g.legalTargets()
            if on.count <= 3 { parts.append(on.map { app.t.ball($0, g.config.mode) }.joined(separator: ", ")) }
        }
        return parts.joined(separator: ". ")
    }

    // MARK: Pieces

    private func openPause() {
        guard !showPause, controller.phase != .finished, !showRules else { return }
        controller.isPaused = true
        controller.power = 0
        withAnimation(Motion.surface) { showPause = true }
    }

    private func closePause() {
        withAnimation(Motion.surface) { showPause = false }
        controller.isPaused = false
    }

    @ViewBuilder
    private var extraButton: some View {
        if controller.game?.pushAvailable == true && controller.canAct {
            Button { controller.pushOn.toggle() } label: { Image(systemName: "arrow.uturn.right") }
                .buttonStyle(IconButtonStyle(size: 48))
                .overlay(Circle().strokeBorder(Palette.orange, lineWidth: controller.pushOn ? 3 : 0))
                .accessibilityLabel(app.t[.pushOutButton])
        } else if case .practice = controller.kind {
            Button { controller.undo() } label: { Image(systemName: "gobackward") }
                .buttonStyle(IconButtonStyle(size: 46))
                .disabled(!controller.canUndo)
                .opacity(controller.canUndo ? 1 : 0.4)
                .accessibilityLabel(app.t[.undo])
            Button { controller.resetPractice() } label: { Image(systemName: "triangle.fill") }
                .buttonStyle(IconButtonStyle(size: 46))
                .accessibilityLabel(app.t[.reset])
        } else if case .lesson = controller.kind {
            Button { controller.showMe() } label: { Image(systemName: "eye.fill") }
                .buttonStyle(IconButtonStyle(size: 48))
                .disabled(!controller.canAct)
                .accessibilityLabel(app.t[.showMe])
        }
    }

    @ViewBuilder
    private func banner(top: CGFloat) -> some View {
        VStack {
            if let banner = controller.banner {
                Text(banner.text)
                    .font(.system(.headline, design: .rounded).weight(.heavy))
                    .foregroundStyle(banner.isFoul ? .white : Palette.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(banner.isFoul ? AnyShapeStyle(Palette.danger) : AnyShapeStyle(LinearGradient(colors: [Palette.amber, Palette.orange], startPoint: .top, endPoint: .bottom))))
                    .shadow(color: .black.opacity(0.35), radius: 12, y: 5)
                    .padding(.horizontal, 30)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .id(banner.id)
                    .accessibilityIdentifier("banner")
            }
            if controller.phase == .replay {
                Button { controller.endReplay() } label: { Label("\(app.t[.replay]) · \(app.t[.skip])", systemImage: "forward.fill") }
                    .font(Typo.label)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(.black.opacity(0.6)))
            }
            Spacer()
        }
        .padding(.top, top + 14)
    }

    @ViewBuilder
    private var overlays: some View {
        if showSpin {
            Dim { withAnimation(Motion.surface) { showSpin = false } }
            SpinPanel(controller: controller) { withAnimation(Motion.surface) { showSpin = false } }
                .transition(.scale(scale: 0.8).combined(with: .opacity))
        }
        if controller.phase == .decision, let kind = controller.game?.decision, !showPause {
            VStack {
                Spacer()
                DecisionPanel(kind: kind) { controller.decide($0) }
            }
            .padding(.bottom, 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        if let verdict = controller.verdict, !controller.lessonOver {
            VStack {
                Spacer()
                VerdictPanel(verdict: verdict, last: controller.attempt + 1 == Lesson.attempts) { withAnimation(Motion.surface) { controller.nextAttempt() } }
            }
            .padding(.bottom, 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        if controller.resultReady && !showPause {
            Dim {}
            ResultPanel(controller: controller).transition(.scale(scale: 0.85).combined(with: .opacity))
        }
        if showPause {
            Dim { closePause() }
            PausePanel(controller: controller, resume: closePause, concede: { ask = .concede }, restart: { ask = .restart })
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
        if showRules, let config = controller.game?.config {
            Dim {}
            RulesCard(config: config) {
                app.progress.rulesSeen.insert(config.mode.rawValue)
                withAnimation(Motion.surface) { showRules = false }
                controller.isPaused = false
            }
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
    }
}

/// The room around the table.
private struct RoomBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.chrome2, Palette.chrome], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(hex: 0x14965A).opacity(scheme == .dark ? 0.42 : 0.26), .clear], center: .center, startRadius: 20, endRadius: 640)
            RadialGradient(colors: [Palette.amber.opacity(scheme == .dark ? 0.09 : 0.18), .clear], center: .top, startRadius: 0, endRadius: 360)
        }
        .ignoresSafeArea()
    }
}

struct Dim: View {
    let action: () -> Void

    var body: some View {
        Color.black.opacity(0.5)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .transition(.opacity)
            .accessibilityHidden(true)
    }
}
