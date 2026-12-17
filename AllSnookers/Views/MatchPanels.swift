import SwiftUI

struct DecisionPanel: View {
    @Environment(AppModel.self) private var app
    let kind: DecisionKind
    let choose: (DecisionChoice) -> Void

    var body: some View {
        let t = app.t
        VStack(spacing: 12) {
            Text(t[.decisionTitle]).font(Typo.heading).foregroundStyle(Palette.text)
            Text(t[question])
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)
            Button(t[.choosePlay]) { choose(.play) }.buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("decision.play")
            HStack(spacing: 10) {
                if kind != .blackOnBreak {
                    Button(t[kind == .weakBreak ? .chooseBreakAgain : .choosePassBack]) { choose(.passBack) }.buttonStyle(SecondaryButtonStyle())
                }
                if kind == .miss { Button(t[.chooseReplace]) { choose(.replace) }.buttonStyle(SecondaryButtonStyle()) }
                if kind == .weakBreak || kind == .blackOnBreak {
                    Button(t[.chooseRack]) { choose(.replace) }.buttonStyle(SecondaryButtonStyle()).accessibilityIdentifier("decision.rack")
                }
            }
        }
        .frame(maxWidth: 420)
        .card(padding: 18, radius: 26)
        .padding(.horizontal, 14)
    }

    private var question: L {
        switch kind {
        case .push: return .decisionPush
        case .foul: return .decisionFoul
        case .miss: return .decisionMiss
        case .weakBreak: return .decisionWeakBreak
        case .blackOnBreak: return .decisionBlackOnBreak
        case .notCalled: return .decisionNotCalled
        }
    }
}

struct VerdictPanel: View {
    @Environment(AppModel.self) private var app
    let verdict: DrillVerdict
    let last: Bool
    let next: () -> Void

    var body: some View {
        let good = verdict == .success
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: good ? "checkmark.seal.fill" : "arrow.triangle.2.circlepath")
                    .font(.title2.bold())
                    .foregroundStyle(good ? Palette.ok : Palette.accentText)
                Text(app.t.verdict(verdict)).font(Typo.label).foregroundStyle(Palette.text).frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("verdict")
            Button(app.t[last ? .done : .next], action: next).buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("verdict.next")
        }
        .frame(maxWidth: 420)
        .card(padding: 16, radius: 24)
        .padding(.horizontal, 14)
    }
}

struct RulesCard: View {
    @Environment(AppModel.self) private var app
    let config: MatchConfig
    let close: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text(app.t.name(config.mode)).font(Typo.title(26)).foregroundStyle(Palette.text)
            ViewThatFits(in: .vertical) {
                RulesList(config: config)
                ScrollView { RulesList(config: config) }
            }
            Button(app.t[.gotIt], action: close).buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("rules.done")
        }
        .frame(maxWidth: 420)
        .card(padding: 22, radius: 28)
        .padding(18)
    }
}

struct RulesList: View {
    @Environment(AppModel.self) private var app
    let config: MatchConfig

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(app.t.rules(config).enumerated()), id: \.offset) { i, rule in
                HStack(alignment: .top, spacing: 12) {
                    BallIcon(look: BallLook.of(i + 1, mode: .eightBall, set: .classic, colourBlind: false), size: 26)
                    Text(rule)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

struct PausePanel: View {
    @Environment(AppModel.self) private var app
    let controller: MatchController
    let resume: () -> Void
    let concede: () -> Void
    let restart: () -> Void

    var body: some View {
        let t = app.t
        VStack(spacing: 12) {
            Text(t[.paused]).font(Typo.title(28)).foregroundStyle(Palette.text)
            if let config = controller.game?.config {
                ViewThatFits(in: .vertical) {
                    RulesList(config: config)
                    ScrollView { RulesList(config: config) }
                }
                .padding(.bottom, 4)
            }
            Button(action: resume) { Label(t[.resume], systemImage: "play.fill") }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("pause.resume")
            Button {
                // Back home, where the saved match waits. A tournament goes back to its bracket.
                if let game = controller.game, game.config.tournamentRound == nil { app.path = [] }
                app.closeMatch()
            } label: { Text(t[controller.game == nil ? .leave : .saveAndLeave]) }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("pause.leave")
            HStack(spacing: 10) {
                // A tournament round cannot be replayed until it goes well.
                if controller.game?.config.tournamentRound == nil {
                    Button(t[.restart], action: restart).buttonStyle(SecondaryButtonStyle())
                }
                if controller.game != nil { Button(t[.concede], action: concede).buttonStyle(SecondaryButtonStyle()).accessibilityIdentifier("pause.concede") }
            }
        }
        .frame(maxWidth: 400)
        .card(padding: 22, radius: 28)
        .padding(16)
    }
}

struct ResultPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let controller: MatchController
    @State private var shown = false

    var body: some View {
        VStack(spacing: 14) {
            if controller.lessonOver { lesson } else if let run = controller.run { clear(run) } else if let game = controller.game { match(game) }
            ForEach(app.unlocked, id: \.self) { name in
                Label(app.t(.newItem, name), systemImage: "gift.fill").font(Typo.label).foregroundStyle(Palette.accentText)
            }
            buttons
        }
        .frame(maxWidth: 400)
        .card(padding: 22, radius: 28)
        .padding(16)
        .onAppear { withAnimation(reduceMotion ? .easeOut : Motion.pop.delay(0.15)) { shown = true } }
    }

    @ViewBuilder
    private func match(_ g: Game) -> some View {
        let t = app.t
        let winner = g.matchWinner ?? g.frameWinner ?? 0
        let mine = controller.rival == nil || winner == 0
        let final = g.matchWinner != nil
        let cup = final && mine && g.config.tournamentRound == Tournament.rounds - 1
        Group {
            if mine && final {
                Trophy().frame(width: 104, height: 104)
            } else {
                Portrait(rival: winner == 1 ? controller.rival?.id : nil, size: 88, second: winner == 1)
            }
        }
        .scaleEffect(shown ? 1 : 0.4)
        .background { if mine { Rays().frame(width: 250, height: 250).opacity(shown ? 1 : 0) } }
        Text(controller.rival == nil ? t(final ? .winsMatch : .winsFrame, controller.name(winner))
             : cup ? t[.cupWon] : final ? t[mine ? .victory : .defeat] : mine ? t[.frameWon] : t(.winsFrame, controller.name(1)))
            .font(Typo.title(26))
            .foregroundStyle(Palette.text)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier("result.title")
        if g.config.framesToWin > 1 { Text("\(g.frames[0])  :  \(g.frames[1])").font(Typo.number(30)).foregroundStyle(Palette.accentText) }
        Grid(horizontalSpacing: 18, verticalSpacing: 8) {
            GridRow {
                Text(controller.name(0)).font(Typo.caption)
                Text("")
                Text(controller.name(1)).font(Typo.caption)
            }
            .foregroundStyle(Palette.secondaryText)
            if g.config.mode == .snooker || g.config.mode == .carom { row(.pointsWord, g.points) }
            if g.config.mode == .carom { row(.innings, g.innings) }
            row(.accuracy, g.stats.map { Int(($0.accuracy * 100).rounded()) }, "%")
            row(.bestRun, g.stats.map(\.bestRun))
            row(.fouls, g.stats.map(\.fouls))
        }
    }

    private func row(_ key: L, _ values: [Int], _ suffix: String = "") -> some View {
        GridRow {
            CountUp(value: values[0], suffix: suffix).font(Typo.number(18)).foregroundStyle(Palette.text)
            Text(app.t[key]).font(.footnote).foregroundStyle(Palette.secondaryText).frame(minWidth: 110)
            CountUp(value: values[1], suffix: suffix).font(Typo.number(18)).foregroundStyle(Palette.text)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func clear(_ run: ClearRun) -> some View {
        LandingStars(count: run.stars)
        Text(app.t[run.status == .cleared ? .cleared : .notCleared]).font(Typo.title(26)).foregroundStyle(Palette.text).accessibilityIdentifier("result.title")
        Text("\(app.t[.shotsWord]): \(run.used)").font(Typo.label).foregroundStyle(Palette.secondaryText)
        if case .daily(let key) = controller.kind, run.status == .cleared { DailyShare(key: key, shots: run.used, stars: run.stars) }
    }

    @ViewBuilder
    private var lesson: some View {
        LandingStars(count: Lesson.stars(controller.successes))
        Text(app.t[.lessonDone]).font(Typo.title(26)).foregroundStyle(Palette.text).accessibilityIdentifier("result.title")
        Text("\(controller.successes)/\(Lesson.attempts)").font(Typo.number(24)).foregroundStyle(Palette.accentText)
    }

    @ViewBuilder
    private var buttons: some View {
        let t = app.t
        if let g = controller.game, g.matchWinner == nil {
            Button(t[.nextFrame]) { withAnimation(Motion.surface) { controller.nextFrame() } }.buttonStyle(PrimaryButtonStyle())
        } else if controller.game?.config.tournamentRound != nil {
            Button(t[.bracket]) { app.closeMatch() }.buttonStyle(PrimaryButtonStyle())
        } else {
            if case .challenge(let i) = controller.kind, controller.run?.status == .cleared, i + 1 < Challenges.all.count {
                Button(t[.next]) { app.open(.challenge(i + 1)) }.buttonStyle(PrimaryButtonStyle())
            } else {
                Button(t[controller.game == nil ? .retry : controller.rival != nil && controller.game?.matchWinner == 1 ? .rematch : .again]) { app.replaySession() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("result.again")
            }
            Button(t[.home]) {
                if controller.game != nil { app.path = [] }
                app.closeMatch()
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("result.home")
        }
    }
}

/// The cup, drawn in code, with a shine that crosses it.
struct Trophy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                var c = context
                c.scaleBy(x: size.width / 100, y: size.height / 100)
                let gold = Gradient(colors: [Color(hex: 0xFFE9A0), Color(hex: 0xFCBB00), Color(hex: 0xB86A00)])
                let shade = GraphicsContext.Shading.linearGradient(gold, startPoint: CGPoint(x: 22, y: 8), endPoint: CGPoint(x: 78, y: 90))
                for x in [22.0, 78.0] { c.stroke(Path(ellipseIn: CGRect(x: x - 12, y: 18, width: 24, height: 26)), with: shade, lineWidth: 5) }
                let cup = Path { p in
                    p.move(to: CGPoint(x: 24, y: 10))
                    p.addLine(to: CGPoint(x: 76, y: 10))
                    p.addQuadCurve(to: CGPoint(x: 55, y: 62), control: CGPoint(x: 76, y: 54))
                    p.addLine(to: CGPoint(x: 55, y: 74))
                    p.addLine(to: CGPoint(x: 45, y: 74))
                    p.addLine(to: CGPoint(x: 45, y: 62))
                    p.addQuadCurve(to: CGPoint(x: 24, y: 10), control: CGPoint(x: 24, y: 54))
                    p.closeSubpath()
                }
                c.fill(cup, with: shade)
                c.fill(Path(roundedRect: CGRect(x: 34, y: 73, width: 32, height: 7), cornerRadius: 3), with: shade)
                c.fill(Path(roundedRect: CGRect(x: 28, y: 80, width: 44, height: 13), cornerRadius: 4), with: .color(Color(hex: 0x4A2410)))
                BallPainter.draw(BallLook.of(8, mode: .eightBall, set: .classic, colourBlind: false), in: CGRect(x: 39, y: 22, width: 22, height: 22), context: c)
                if !reduceMotion {
                    c.clip(to: cup)
                    let x = (t.truncatingRemainder(dividingBy: 2.6) / 2.6) * 190 - 45
                    c.fill(Path { p in
                        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x + 12, y: 0)); p.addLine(to: CGPoint(x: x - 8, y: 80)); p.addLine(to: CGPoint(x: x - 20, y: 80)); p.closeSubpath()
                    }, with: .color(.white.opacity(0.45)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
