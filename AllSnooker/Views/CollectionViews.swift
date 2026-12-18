import SwiftUI

struct CollectionView: View {
    @Environment(AppModel.self) private var app
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        let t = app.t
        Screen(title: t[.collection], subtitle: t[.collectionNote]) {
            SectionTitle(text: t[.cues])
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(CueItem.allCases) { item in
                    cell(t.name(item), item.requirement, app.progress.cue == item, "cue.\(item.rawValue)") { app.progress.cue = item } picture: {
                        CueStick(item: item)
                            .frame(width: 12, height: 190)
                            .rotationEffect(.degrees(62))
                            .frame(maxWidth: .infinity)
                            .frame(height: 92)
                            .clipped()
                    }
                }
            }
            SectionTitle(text: t[.cloths])
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(ClothItem.allCases) { item in
                    cell(t.name(item), item.requirement, app.progress.cloth == item, "cloth.\(item.rawValue)") { app.progress.cloth = item } picture: {
                        Image(uiImage: MiniArt.table(.international, item)).resizable().interpolation(.high).scaledToFit().frame(height: 92)
                    }
                }
            }
            SectionTitle(text: t[.ballSets])
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(BallSetItem.allCases) { item in
                    cell(t.name(item), item.requirement, app.progress.ballSet == item, "set.\(item.rawValue)") { app.progress.ballSet = item } picture: {
                        VStack(spacing: -3) {
                            ForEach([[1], [9, 8], [3, 14, 2]], id: \.self) { row in
                                HStack(spacing: 1) {
                                    ForEach(row, id: \.self) { BallIcon(look: BallLook.of($0, mode: .eightBall, set: item, colourBlind: false), size: 30) }
                                }
                            }
                        }
                        .frame(height: 92)
                    }
                }
            }
        }
    }

    private func cell(_ name: String, _ requirement: Requirement, _ selected: Bool, _ id: String, choose: @escaping () -> Void, @ViewBuilder picture: () -> some View) -> some View {
        let open = requirement.isMet(app.progress)
        let (done, asked) = requirement.progress(app.progress)
        return Button {
            SoundEngine.shared.play(.chalk)
            Haptics.shared.play(.selection)
            withAnimation(Motion.button) { choose() }
        } label: {
            VStack(spacing: 8) {
                picture()
                    .saturation(open ? 1 : 0)
                    .opacity(open ? 1 : 0.4)
                    .overlay { if !open { Image(systemName: "lock.fill").font(.title3.bold()).foregroundStyle(Palette.text) } }
                Text(name).font(Typo.label).foregroundStyle(Palette.text).lineLimit(1).minimumScaleFactor(0.7)
                if selected {
                    Label(app.t[.inUse], systemImage: "checkmark").font(Typo.caption).foregroundStyle(Palette.accentText)
                } else if open {
                    Text(app.t[.use]).font(Typo.caption).foregroundStyle(Palette.secondaryText)
                } else {
                    VStack(spacing: 4) {
                        Text(app.t.requirement(requirement)).font(.caption2).foregroundStyle(Palette.secondaryText).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                        ProgressView(value: Double(min(done, asked)), total: Double(asked)).tint(Palette.orange)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 166)
            .card(padding: 12, radius: 20)
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Palette.orange, lineWidth: selected ? 2.5 : 0))
        }
        .buttonStyle(PressableStyle())
        .disabled(!open)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(id)
        .rise()
    }
}

struct RecordsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let t = app.t, p = app.progress
        Screen(title: t[.records], subtitle: p.totalPlayed == 0 ? t[.noRecords] : t[.recordsSub]) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                stat(.bestBreak, p.record(.snooker).bestRun, "sparkles", 0)
                stat(.totalPots, p.pots, "circle.circle.fill", 1)
                stat(.clearances, p.clearances, "wand.and.stars", 2)
                stat(.bestStreak, p.bestStreak, "flame.fill", 7)
                stat(.cupsWon, p.cups.values.reduce(0, +), "trophy.fill", 3)
                stat(.played, p.totalPlayed, "number", 4)
            }
            ForEach(GameMode.allCases) { mode in
                let r = p.record(mode)
                VStack(alignment: .leading, spacing: 10) {
                    Text(t.name(mode)).font(Typo.heading).foregroundStyle(Palette.text)
                    HStack {
                        cell(.won, r.won)
                        cell(.lost, r.lost)
                        cell(.bestSeries, r.bestRun)
                    }
                    ShareBar(share: r.played == 0 ? 0 : Double(r.won) / Double(r.played))
                }
                .card(padding: 14, radius: 20)
                .rise()
            }
        }
    }

    private func stat(_ key: L, _ value: Int, _ icon: String, _ colour: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            BallBadge(icon: icon, rgb: BallBadge.colour(colour), size: 38)
            CountUp(value: value).font(Typo.number(30)).foregroundStyle(Palette.text)
            Text(app.t[key]).font(.caption).foregroundStyle(Palette.secondaryText).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .card(padding: 14, radius: 20)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("record.\(key.rawValue)")
    }

    private func cell(_ key: L, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)").font(Typo.number(20)).foregroundStyle(Palette.text)
            Text(app.t[key]).font(.caption2).foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The part of the matches won, filling up when it shows.
private struct ShareBar: View {
    let share: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var full = false

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.faintText.opacity(0.25))
                Capsule().fill(LinearGradient(colors: [Palette.amber, Palette.orange], startPoint: .leading, endPoint: .trailing)).frame(width: g.size.width * (full ? share : 0))
            }
        }
        .frame(height: 7)
        .onAppear { withAnimation(reduceMotion ? nil : .spring(duration: 0.9).delay(0.25)) { full = true } }
        .accessibilityHidden(true)
    }
}
