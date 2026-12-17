import SwiftUI

/// The live scoreboard. The plate of whoever plays lights up and grows.
struct ScoreHeader: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height
    let controller: MatchController
    let compact: Bool
    let pause: () -> Void

    private var flat: Bool { height == .compact }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Button(action: pause) { Image(systemName: "pause.fill") }
                .buttonStyle(IconButtonStyle(size: flat ? 38 : 44))
                .accessibilityLabel(app.t[.pause])
                .accessibilityIdentifier("match.pause")
            if let game = controller.game {
                if flat {
                    HStack(spacing: 8) {
                        PlayerPlate(controller: controller, game: game, player: 0, flat: true)
                        StatusLine(controller: controller).frame(maxWidth: .infinity)
                        PlayerPlate(controller: controller, game: game, player: 1, flat: true)
                    }
                } else {
                    VStack(spacing: 5) {
                        HStack(spacing: 6) {
                            PlayerPlate(controller: controller, game: game, player: 0)
                            PlayerPlate(controller: controller, game: game, player: 1)
                        }
                        StatusLine(controller: controller)
                    }
                }
            } else {
                SoloPlate(controller: controller)
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: 820)
    }
}

private struct PlayerPlate: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let controller: MatchController
    let game: Game
    let player: Int
    var flat = false

    private var active: Bool { game.turn == player && controller.phase != .finished }
    private var scored: Bool { game.config.mode == .snooker || game.config.mode == .carom }

    var body: some View {
        HStack(spacing: 7) {
            Portrait(rival: player == 1 ? controller.rival?.id : nil, size: flat ? 28 : 34, second: player == 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(controller.name(player))
                    .font(.system(.caption, design: .rounded).weight(.heavy))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !scored { balls }
                if game.config.framesToWin > 1 { frames }
            }
            Spacer(minLength: 0)
            if scored {
                Text("\(game.points[player])")
                    .font(Typo.number(flat ? 20 : 26))
                    .foregroundStyle(active ? Palette.accentText : Palette.text)
                    .contentTransition(.numericText(value: Double(game.points[player])))
                    .animation(Motion.pop, value: game.points[player])
                    .accessibilityIdentifier("points.\(player)")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, flat ? 3 : 5)
        .frame(maxWidth: .infinity, minHeight: flat ? 36 : 48)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Palette.surface.opacity(0.94)))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(active ? Palette.orange : Palette.surfaceStroke, lineWidth: active ? 2 : 1))
        .shadow(color: active ? Palette.orange.opacity(0.45) : .clear, radius: 9)
        .scaleEffect(active || reduceMotion ? 1 : 0.965)
        .opacity(active ? 1 : 0.82)
        .animation(reduceMotion ? nil : Motion.surface, value: active)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    @ViewBuilder
    private var balls: some View {
        let mode = game.config.mode
        let size: CGFloat = flat ? 10 : 12
        HStack(spacing: 2) {
            if mode == .nineBall || mode == .tenBall {
                Text(app.t(.foulsCount, game.foulsInRow[player])).font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundStyle(Palette.secondaryText)
            } else if let group = game.groups[player] {
                ForEach(group == .low ? Array(1...7) : Array(9...15), id: \.self) { id in
                    BallIcon(look: look(id), size: size, dimmed: !game.has(id))
                        .scaleEffect(game.has(id) ? 1 : 0.8)
                        .animation(Motion.pop, value: game.has(id))
                }
                if game.isOnBlack(player) { BallIcon(look: look(8), size: size + 2) }
            } else {
                Text(app.t[.openTable]).font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundStyle(Palette.secondaryText)
            }
        }
        .frame(height: size + 2)
    }

    private func look(_ id: Int) -> BallLook {
        BallLook.of(id, mode: game.config.mode, set: app.progress.ballSet, colourBlind: app.settings.colourBlind)
    }

    private var frames: some View {
        HStack(spacing: 3) {
            ForEach(0..<game.config.framesToWin, id: \.self) { k in
                Circle().fill(k < game.frames[player] ? Palette.orange : Palette.faintText.opacity(0.4)).frame(width: 5, height: 5)
            }
        }
        .accessibilityLabel("\(app.t[.frames]) \(game.frames[player])")
    }
}

/// What has to be hit now, the break and what is left.
private struct StatusLine: View {
    @Environment(AppModel.self) private var app
    let controller: MatchController

    var body: some View {
        HStack(spacing: 7) {
            if let g = controller.game {
                if controller.phase == .thinking {
                    ProgressView().controlSize(.mini).tint(Palette.orange)
                    Text(app.t(.thinking, controller.name(g.turn)))
                } else if controller.pushOn {
                    Text(app.t[.pushOutOn])
                } else {
                    target(g)
                    if g.inHand != .no && controller.canAct { Text("· \(app.t[.placeCue])") }
                    if g.visits > 1 { Text("· \(app.t(.shotsLeft, g.visits))") }
                    if g.freeShot { Text("· \(app.t[.freeShot])") }
                }
                if g.config.mode == .snooker || g.config.mode == .carom {
                    if g.run > 0 { Text("· \(app.t(.breakRun, g.run))").foregroundStyle(Palette.accentText).contentTransition(.numericText(value: Double(g.run))) }
                }
                if g.config.mode == .snooker { Text("· \(app.t(.left, g.pointsLeft))") }
            }
        }
        .font(.system(.caption, design: .rounded).weight(.bold))
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .padding(.horizontal, 12)
        .frame(height: 24)
        .background(Capsule().fill(Palette.surface.opacity(0.85)))
        .opacity(controller.phase == .finished ? 0 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("status")
    }

    @ViewBuilder
    private func target(_ g: Game) -> some View {
        let t = app.t
        if controller.needsCall && controller.canAct && (controller.calledBall == nil || controller.calledPocket == nil) {
            Text(t[controller.calledBall == nil ? .callBall : .callPocket])
        } else {
            switch g.config.mode {
            case .eightBall, .blackball:
                if g.isOnBlack(g.turn) {
                    icon(8, g)
                    Text(t[.blackNext])
                } else if let group = g.groups[g.turn] {
                    icon(group == .low ? 1 : 9, g)
                    Text(t.name(group, g.config.mode))
                } else {
                    Text(t[.openTable])
                }
            case .nineBall, .tenBall:
                if let low = g.legalTargets().first {
                    icon(low, g)
                    Text(t(.lowestBall, low))
                }
            case .snooker:
                if g.freeBall {
                    Text(t[.freeBallOn])
                } else {
                    switch g.on {
                    case .red: icon(1, g); Text(t[.ballOnRed])
                    case .colour:
                        if let id = controller.calledBall { icon(id, g); Text(t.ball(id, .snooker)) } else { Text(t[.ballOnColour]) }
                    case .sequence(let v): icon(Snooker.ball(value: v), g); Text(t.colour(value: v))
                    }
                }
            case .carom:
                icon(g.turn, g)
                Text(t.name(.carom, g.config.carom))
            }
        }
    }

    private func icon(_ id: Int, _ g: Game) -> some View {
        BallIcon(look: BallLook.of(id, mode: g.config.mode, set: app.progress.ballSet, colourBlind: app.settings.colourBlind), size: 15)
    }
}

/// Puzzles, lessons and practice: one plate with the goal and what is left.
private struct SoloPlate: View {
    @Environment(AppModel.self) private var app
    let controller: MatchController

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(.subheadline, design: .rounded).weight(.heavy)).foregroundStyle(Palette.text)
                    .accessibilityIdentifier("solo.title")
                Text(detail).font(.system(.caption, design: .rounded)).foregroundStyle(Palette.secondaryText)
                    .lineLimit(3)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 0)
            if let run = controller.run {
                VStack(spacing: 0) {
                    Text("\(max(0, run.limit - run.used))").font(Typo.number(24)).foregroundStyle(Palette.accentText)
                        .contentTransition(.numericText(value: Double(run.used)))
                    Text(app.t[.shotsWord]).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(Palette.secondaryText)
                }
                .animation(Motion.pop, value: run.used)
            }
            if case .lesson = controller.kind {
                HStack(spacing: 4) {
                    ForEach(0..<Lesson.attempts, id: \.self) { k in
                        Circle().fill(k < controller.successes ? Palette.amber : Palette.faintText.opacity(0.4)).frame(width: 8, height: 8)
                    }
                }
                .accessibilityLabel("\(controller.successes)/\(Lesson.attempts)")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface.opacity(0.94)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.surfaceStroke))
    }

    private var title: String {
        switch controller.kind {
        case .practice: return app.t[.practice]
        case .lesson(let lesson): return "\(app.t.name(lesson)) · \(app.t(.attempt, controller.attempt + 1, Lesson.attempts))"
        case .challenge(let i): return app.t(.challenge, i + 1)
        case .daily: return app.t[.daily]
        case .match: return ""
        }
    }

    private var detail: String {
        switch controller.kind {
        case .practice: return app.t[.practiceHint]
        case .lesson(let lesson): return app.t.text(lesson)
        case .daily: return "\(app.t(.ballsLeft, controller.run?.left ?? 0)) · \(app.t[.dailyNotYet])"
        default: return app.t(.ballsLeft, controller.run?.left ?? 0)
        }
    }
}
