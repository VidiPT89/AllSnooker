import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        @Bindable var app = app
        let t = app.t
        GeometryReader { geometry in
            let wide = geometry.size.width > geometry.size.height && geometry.size.width > 640
            ScrollView {
                VStack(spacing: 18) {
                    header
                    if wide {
                        HStack(alignment: .top, spacing: 24) {
                            VStack(spacing: 14) {
                                carousel(width: min(560, geometry.size.width * 0.5), bleed: 0)
                                playButtons
                            }
                            .frame(maxWidth: .infinity)
                            VStack(spacing: 14) {
                                if app.savedMatch != nil { savedCard }
                                tiles(columns: 2)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        carousel(width: min(760, geometry.size.width), bleed: 18)
                        playButtons
                        if app.savedMatch != nil { savedCard }
                        tiles(columns: geometry.size.width > 600 ? 3 : 2)
                    }
                    Text(t[.tagline])
                        .font(.system(.footnote, design: .rounded).weight(.medium))
                        .foregroundStyle(Palette.secondaryText)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .frame(maxWidth: wide ? 1180 : 760)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(ChromeBackground())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { shown = app.introDone }
        .onChange(of: app.introDone) { _, done in if done { shown = true } }
    }

    private var header: some View {
        HStack {
            AppLogo(size: 48, shines: true).accessibilityHidden(true)
            Wordmark(size: 31)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("home.title")
            Spacer()
            Button { app.showSettings = true } label: { Image(systemName: "gearshape.fill") }
                .buttonStyle(IconButtonStyle(size: 46))
                .accessibilityLabel(app.t[.settings])
                .accessibilityIdentifier("home.settings")
        }
        .cascade(0, shown: shown)
    }

    private func carousel(width: CGFloat, bleed: CGFloat) -> some View {
        @Bindable var app = app
        let card = min(620, width - (bleed > 0 ? 88 : 44))
        let margin = (width - card) / 2
        return VStack(spacing: 8) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 4) {
                    ForEach(GameMode.allCases, id: \.self) { mode in
                        ModeCard(mode: mode, active: app.selectedMode == mode && app.session == nil && app.path.isEmpty && app.introDone)
                            .frame(width: card)
                            // The next tables turn away, as if the player walked around the room.
                            .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] view, phase in
                                let edge: UnitPoint = phase.value > 0 ? .leading : .trailing
                                return view.scaleEffect(reduceMotion ? 1 : 1 - abs(phase.value) * 0.08, anchor: edge)
                                    .rotation3DEffect(.degrees(reduceMotion ? 0 : phase.value * -18), axis: (x: 0, y: 1, z: 0), anchor: edge, perspective: 0.5)
                                    .opacity(1 - abs(phase.value) * 0.45)
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: Binding(get: { app.selectedMode }, set: { if let mode = $0 { app.selectedMode = mode } }), anchor: .center)
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .scrollIndicators(.hidden)
            .frame(height: card * 0.56 + 76)
            .padding(.horizontal, -bleed)
            .onChange(of: app.selectedMode) { _, _ in
                SoundEngine.shared.play(.tick)
                Haptics.shared.play(.selection)
            }
            HStack(spacing: 7) {
                ForEach(GameMode.allCases) { mode in
                    Capsule()
                        .fill(mode == app.selectedMode ? Palette.orange : Palette.faintText.opacity(0.5))
                        .frame(width: mode == app.selectedMode ? 22 : 7, height: 7)
                }
            }
            .animation(Motion.button, value: app.selectedMode)
            .accessibilityHidden(true)
        }
        .cascade(1, shown: shown)
    }

    private var playButtons: some View {
        VStack(spacing: 10) {
            Button {
                SoundEngine.shared.play(.chalk)
                app.path.append(.setup(app.selectedMode, friend: false))
            } label: { Label(app.t[.play], systemImage: "play.fill") }
                .buttonStyle(PrimaryButtonStyle(tall: true))
                .accessibilityIdentifier("home.play")
            HStack(spacing: 10) {
                Button { app.path.append(.setup(app.selectedMode, friend: true)) } label: { Label(app.t[.twoPlayers], systemImage: "person.2.fill") }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("home.friend")
                Button { app.path.append(.practice) } label: { Label(app.t[.practice], systemImage: "scope") }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("home.practice")
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .cascade(2, shown: shown)
    }

    private var savedCard: some View {
        Button { app.resumeSaved() } label: {
            HStack(spacing: 12) {
                Image(systemName: "bookmark.fill").font(.title3).foregroundStyle(Palette.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.t[.savedMatch]).font(Typo.label).foregroundStyle(Palette.text)
                    if let mode = app.savedMatch?.config.mode {
                        Text(app.t.name(mode)).font(.footnote).foregroundStyle(Palette.secondaryText)
                    }
                }
                Spacer()
                Text(app.t[.resume]).font(Typo.label).foregroundStyle(Palette.accentText)
            }
            .card(padding: 14, radius: 20)
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("home.resume")
        .transition(.scale(scale: 0.95).combined(with: .opacity))
    }

    private struct Tile: Identifiable {
        let route: Route
        let title: L
        let icon: String
        let detail: String?
        var id: String { title.rawValue }
    }

    private func tiles(columns: Int) -> some View {
        let p = app.progress
        let today = Daily.key()
        let streak = p.liveStreak(today: today)
        let list: [Tile] = [
            Tile(route: .daily, title: .daily, icon: "calendar", detail: streak > 0 ? app.t.streak(streak) : nil),
            Tile(route: .tournament, title: .tournament, icon: "trophy.fill", detail: p.tournament.flatMap { $0.status == .playing ? app.t.round($0.round) : nil }),
            Tile(route: .academy, title: .academy, icon: "graduationcap.fill", detail: "★ \(p.academyStars)/\(Lesson.allCases.count * 3)"),
            Tile(route: .challenges, title: .challenges, icon: "flag.checkered", detail: "\(p.challengesDone)/\(Challenges.all.count)"),
            Tile(route: .collection, title: .collection, icon: "paintpalette.fill", detail: nil),
            Tile(route: .records, title: .records, icon: "chart.bar.fill", detail: nil),
        ]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
            ForEach(Array(list.enumerated()), id: \.element.id) { i, tile in
                Button { app.path.append(tile.route) } label: {
                    HStack(spacing: 11) {
                        BallBadge(icon: tile.icon, rgb: BallBadge.colour(i))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(app.t[tile.title]).font(Typo.label).foregroundStyle(Palette.text).lineLimit(2).minimumScaleFactor(0.75)
                            if let detail = tile.detail { Text(detail).font(.caption2.weight(.semibold)).foregroundStyle(Palette.accentText).lineLimit(1).minimumScaleFactor(0.7) }
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 50, maxHeight: .infinity)
                    .card(padding: 12, radius: 20)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("home.\(tile.title.rawValue)")
                .cascade(3 + i, shown: shown)
            }
        }
    }
}

/// One game of the carousel, with its table alive on top.
private struct ModeCard: View {
    @Environment(AppModel.self) private var app
    let mode: GameMode
    let active: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            MiniTable(mode: mode, cloth: app.progress.cloth, balls: app.progress.ballSet, active: active)
                .shadow(color: .black.opacity(0.45), radius: 12, y: 9)
                .padding(.horizontal, 6)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.t.name(mode)).font(Typo.title(24)).foregroundStyle(Palette.text)
                Text(app.t.subtitle(mode))
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Palette.secondaryText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(app.t[.modesHint])
        .accessibilityIdentifier("mode.\(mode.rawValue)")
    }
}
