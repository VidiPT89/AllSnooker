import SwiftUI

struct AcademyView: View {
    @Environment(AppModel.self) private var app

    private static let icons: [Lesson: String] = [
        .aim: "scope", .thin: "circle.lefthalf.filled", .follow: "arrow.up.circle.fill", .draw: "arrow.uturn.down.circle.fill",
        .side: "arrow.left.and.right.circle.fill", .bank: "arrow.triangle.turn.up.right.diamond.fill", .position: "mappin.circle.fill", .safety: "shield.fill",
    ]

    var body: some View {
        Screen(title: app.t[.academy], subtitle: app.t[.academySub]) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12)], spacing: 12) {
                ForEach(Array(Lesson.allCases.enumerated()), id: \.element) { i, lesson in
                    Button { app.open(.lesson(lesson)) } label: {
                        HStack(spacing: 14) {
                            BallBadge(icon: AcademyView.icons[lesson] ?? "circle", rgb: BallBadge.colour(i), size: 54)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(app.t.name(lesson)).font(Typo.heading).foregroundStyle(Palette.text)
                                Text(app.t.text(lesson)).font(.caption).foregroundStyle(Palette.secondaryText).lineLimit(3).multilineTextAlignment(.leading)
                                StarsView(count: Lesson.stars(app.progress.lessons[lesson.rawValue] ?? 0), size: 13)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxHeight: .infinity)
                        .card(padding: 14, radius: 20)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("lesson.\(lesson.rawValue)")
                    .rise()
                }
            }
        }
    }
}

struct ChallengesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Screen(title: app.t[.challenges], subtitle: app.t[.challengesSub]) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                ForEach(Challenges.all.indices, id: \.self) { i in
                    let open = app.progress.isChallengeOpen(i)
                    let setup = Challenges.all[i]
                    Button { app.open(.challenge(i)) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            LayoutPreview(layout: Challenges.layout(i))
                                .saturation(open ? 1 : 0.1)
                                .overlay { if !open { Image(systemName: "lock.fill").font(.title2.bold()).foregroundStyle(.white) } }
                            Text(app.t(.challenge, i + 1)).font(Typo.label).foregroundStyle(Palette.text)
                            Text("\(app.t.balls(setup.balls)) · \(app.t.shots(setup.shots))").font(.caption).foregroundStyle(Palette.secondaryText).lineLimit(1).minimumScaleFactor(0.7)
                            StarsView(count: app.progress.challenges[i] ?? 0, size: 13)
                        }
                        .card(padding: 12, radius: 20)
                        .opacity(open ? 1 : 0.65)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(!open)
                    .accessibilityHint(open ? "" : app.t[.locked])
                    .accessibilityIdentifier("challenge.\(i + 1)")
                    .rise()
                }
            }
        }
    }
}

/// A still picture of a layout.
struct LayoutPreview: View {
    @Environment(AppModel.self) private var app
    let layout: Layout

    var body: some View {
        let spec = TableSpec.of(layout.table)
        let long = spec.length + 2 * TableGeometry.border, wide = spec.width + 2 * TableGeometry.border
        Image(uiImage: MiniArt.table(layout.table, app.progress.cloth))
            .resizable()
            .interpolation(.high)
            .aspectRatio(long / wide, contentMode: .fit)
            .overlay {
                Canvas { c, size in
                    let unit = size.width / long
                    let r = max(3.4, spec.ballRadius * unit * 1.3)
                    for b in layout.balls {
                        let p = CGPoint(x: size.width / 2 + b.pos.x * unit, y: size.height / 2 - b.pos.y * unit)
                        BallPainter.draw(BallLook.of(b.id, mode: .nineBall, set: app.progress.ballSet, colourBlind: false),
                                         in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r), context: c)
                    }
                }
            }
            .accessibilityHidden(true)
    }
}

struct DailyView: View {
    @Environment(AppModel.self) private var app
    @State private var layout: Layout?
    private let key = Daily.key()

    var body: some View {
        let t = app.t
        let result = app.progress.daily[key]
        Screen(title: t[.daily], subtitle: t[.dailySub]) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(t.date(key)).font(Typo.heading).foregroundStyle(Palette.text)
                    Spacer()
                    let streak = app.progress.liveStreak(today: key)
                    if streak > 0 { Label(t.streak(streak), systemImage: "flame.fill").font(Typo.caption).foregroundStyle(Palette.accentText) }
                }
                if let layout {
                    LayoutPreview(layout: layout).transition(.opacity)
                    Text("\(t.balls(layout.targets.count)) · \(t.shots(layout.shots))").font(Typo.label).foregroundStyle(Palette.text)
                } else {
                    ProgressView().tint(Palette.orange).frame(maxWidth: .infinity, minHeight: 170)
                }
                Text(result?.cleared == true ? t[.dailyDone] : t[.dailyNotYet]).font(.footnote).foregroundStyle(Palette.secondaryText)
                if let result, result.cleared {
                    HStack {
                        StarsView(count: result.stars, size: 20)
                        Spacer()
                        Text(t(.best, t.shots(result.shots))).font(Typo.label).foregroundStyle(Palette.accentText)
                    }
                    DailyShare(key: key, shots: result.shots, stars: result.stars)
                }
                Button { app.open(.daily(key)) } label: { Label(t[result == nil ? .play : .retry], systemImage: "play.fill") }
                    .buttonStyle(PrimaryButtonStyle(tall: true))
                    .disabled(layout == nil)
                    .accessibilityIdentifier("daily.play")
            }
            .card()
        }
        .task {
            let key = key
            let made = await Task.detached(priority: .userInitiated) { Daily.layout(key) }.value
            withAnimation { layout = made }
        }
    }
}

/// The card of the day, made on the device and shared only where the player chooses.
struct DailyShare: View {
    @Environment(AppModel.self) private var app
    let key: Int
    let shots: Int
    let stars: Int
    @State private var card: Image?

    var body: some View {
        let text = app.t(.shareText, app.t.date(key), app.t.shots(shots))
        Group {
            if let card {
                ShareLink(item: card, message: Text(text), preview: SharePreview(app.t[.daily], image: card)) { Label(app.t[.share], systemImage: "square.and.arrow.up") }
            } else {
                Button {} label: { Label(app.t[.share], systemImage: "square.and.arrow.up") }.disabled(true)
            }
        }
        .buttonStyle(SecondaryButtonStyle())
        .task {
            let key = key
            let layout = await Task.detached(priority: .userInitiated) { Daily.layout(key) }.value
            let view = ShareCard(title: app.t[.daily], date: app.t.date(key), line: "\(app.t[.shotsWord]): \(shots)", stars: stars, layout: layout).environment(app)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            if let image = renderer.uiImage { card = Image(uiImage: image) }
        }
    }
}

private struct ShareCard: View {
    let title: String
    let date: String
    let line: String
    let stars: Int
    let layout: Layout

    var body: some View {
        VStack(spacing: 14) {
            Wordmark(size: 34, onDark: true)
            Text("\(title) · \(date)").font(Typo.label).foregroundStyle(.white.opacity(0.75))
            LayoutPreview(layout: layout)
            StarsView(count: stars, size: 30)
            Text(line).font(Typo.title(22)).foregroundStyle(Palette.amber)
            Text(verbatim: "ividi.dev").font(Typo.caption).foregroundStyle(.white.opacity(0.5))
        }
        .padding(24)
        .frame(width: 360)
        .background(LinearGradient(colors: [Color(hex: 0x0E5A38), Palette.night], startPoint: .top, endPoint: .bottom))
    }
}

struct TournamentView: View {
    @Environment(AppModel.self) private var app
    @State private var mode = GameMode.eightBall

    var body: some View {
        let t = app.t
        Screen(title: t[.tournament], subtitle: t[.tournamentSub]) {
            if let cup = app.progress.tournament {
                bracket(cup)
            } else {
                Trophy()
                    .frame(width: 108, height: 108)
                    .background(Rays().frame(width: 220, height: 220))
                    .padding(.vertical, 6)
                SectionTitle(text: t[.chooseGame])
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                    ForEach(GameMode.allCases) { item in
                        Button {
                            SoundEngine.shared.play(.tick)
                            withAnimation(Motion.button) { mode = item }
                        } label: {
                            VStack(spacing: 10) {
                                MiniTable(mode: item, cloth: app.progress.cloth, balls: app.progress.ballSet, active: mode == item && app.session == nil)
                                HStack {
                                    Text(t.name(item)).font(Typo.label).foregroundStyle(Palette.text).lineLimit(1).minimumScaleFactor(0.8)
                                    Spacer(minLength: 2)
                                    if let n = app.progress.cups[item.rawValue], n > 0 { Label("\(n)", systemImage: "trophy.fill").font(Typo.caption).foregroundStyle(Palette.accentText) }
                                }
                            }
                            .card(padding: 8, radius: 18)
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.orange, lineWidth: mode == item ? 2.5 : 0))
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityAddTraits(mode == item ? .isSelected : [])
                    }
                }
                Button { withAnimation(Motion.surface) { app.progress.tournament = Tournament(mode: mode, seed: .random(in: 1...UInt64(UInt32.max))) } } label: { Text(t[.startTournament]) }
                    .buttonStyle(PrimaryButtonStyle(tall: true))
                    .accessibilityIdentifier("tournament.start")
            }
        }
    }

    @ViewBuilder
    private func bracket(_ cup: Tournament) -> some View {
        let t = app.t
        VStack(spacing: 0) {
            Trophy()
                .frame(width: 96, height: 96)
                .saturation(cup.status == .won ? 1 : 0.35)
                .background { if cup.status == .won { Rays().frame(width: 260, height: 260) } }
                .opacity(cup.status == .lost ? 0.45 : 1)
            Text(cup.status == .won ? t[.cupWon] : cup.status == .lost ? t[.cupLost] : t.name(cup.mode))
                .font(Typo.heading)
                .foregroundStyle(Palette.text)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            // The final on top, the first round at the bottom
            ForEach((0..<Tournament.rounds).reversed(), id: \.self) { round in
                let won = round < cup.round || cup.status == .won
                let now = round == cup.round && cup.status == .playing
                Rectangle().fill(won ? Palette.orange : Palette.surfaceStroke).frame(width: 3, height: 18)
                HStack(spacing: 12) {
                    Portrait(rival: cup.order[round], size: 46).saturation(won || now ? 1 : 0.3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.round(round)).font(Typo.caption).foregroundStyle(Palette.secondaryText)
                        Text(t.name(cup.order[round])).font(Typo.label).foregroundStyle(Palette.text)
                    }
                    Spacer()
                    if won { Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Palette.ok) }
                    if round == cup.round && cup.status == .lost { Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(Palette.danger) }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.chrome2.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(now ? Palette.orange : Palette.surfaceStroke, lineWidth: now ? 2 : 1))
                .accessibilityElement(children: .combine)
            }
        }
        .card()
        if cup.status == .playing {
            Button {
                if let saved = app.savedMatch, saved.config.tournamentRound == cup.round, saved.config.seed == cup.config(house: app.settings.house, cloth: app.settings.cloth).seed {
                    app.resumeSaved()
                } else {
                    app.play(cup.config(house: app.settings.house, cloth: app.settings.cloth))
                }
            } label: { Label(t[.playRound], systemImage: "play.fill") }
                .buttonStyle(PrimaryButtonStyle(tall: true))
                .accessibilityIdentifier("tournament.play")
            Button(t[.abandon]) { withAnimation(Motion.surface) { app.progress.tournament = nil } }.buttonStyle(SecondaryButtonStyle())
        } else {
            Button(t[.newTournament]) { withAnimation(Motion.surface) { app.progress.tournament = nil } }.buttonStyle(PrimaryButtonStyle(tall: true))
        }
    }
}
