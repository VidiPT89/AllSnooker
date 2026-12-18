import SwiftUI

struct SetupView: View {
    @Environment(AppModel.self) private var app
    @State private var config: MatchConfig
    @State private var friend: Bool
    @State private var rival = RivalID.mestre
    @State private var level = RivalLevel.cafe

    init(mode: GameMode, friend: Bool) {
        var c = MatchConfig()
        c.mode = mode
        _config = State(initialValue: c)
        _friend = State(initialValue: friend)
    }

    var body: some View {
        let t = app.t
        Screen(title: t.name(config.mode), subtitle: t.name(config.table)) {
            opponent
            if config.mode == .eightBall {
                section(.rulesWord) {
                    OrangeSegmented(options: [(EightRules.cafe, t[.cafeRules]), (.portuguese, t[.portugueseRules]), (.international, t[.internationalRules])], selection: $config.eightRules, identifier: "rules")
                    note(config.eightRules == .cafe ? .cafeRulesNote : config.eightRules == .portuguese ? .portugueseRulesNote : .internationalRulesNote)
                    if config.eightRules == .international { toggle(.callShots, .callShotsNote, $config.callShots) }
                }
            }
            if config.mode == .nineBall || config.mode == .tenBall {
                section(.rulesWord) { toggle(.pushOutRule, .pushOutNote, $config.pushOut) }
            }
            if config.mode == .snooker {
                section(.reds) {
                    OrangeSegmented(options: [15, 10, 6].map { ($0, "\($0)") }, selection: $config.reds, identifier: "reds")
                }
            }
            if config.mode == .carom {
                section(.variant) {
                    OrangeSegmented(options: [(CaromVariant.free, t[.caromFree]), (.threeCushion, t[.caromThree])], selection: $config.carom, identifier: "carom")
                    note(config.carom == .free ? .caromFreeNote : .caromThreeNote)
                }
                section(.target) {
                    OrangeSegmented(options: [10, 20, 30].map { ($0, "\($0)") }, selection: $config.caromTarget, identifier: "target")
                }
            } else {
                section(.format) {
                    OrangeSegmented(options: [1, 3, 5, 7].map { ($0, "\($0)") }, selection: $config.bestOf, identifier: "bestOf")
                    Text(config.bestOf == 1 ? t[.singleFrame] : t(.bestOf, config.bestOf)).font(.footnote).foregroundStyle(Palette.secondaryText)
                }
            }
            section(.clothWord) { ClothPicker() }
            Button {
                config.opponent = friend ? .human : .rival(rival, level)
                SoundEngine.shared.play(.chalk)
                app.play(config)
            } label: { Label(t[.breakOff], systemImage: "play.fill") }
                .buttonStyle(PrimaryButtonStyle(tall: true))
                .accessibilityIdentifier("setup.start")
                .padding(.top, 4)
        }
        .animation(Motion.surface, value: config)
        .animation(Motion.surface, value: friend)
    }

    private var opponent: some View {
        @Bindable var app = app
        let t = app.t
        return section(.opponent) {
            OrangeSegmented(options: [(false, t[.versusRival]), (true, t[.versusFriend])], selection: $friend, identifier: "opponent")
            if friend {
                name($app.settings.playerOne, .player1, "name.one")
                name($app.settings.playerTwo, .player2, "name.two")
            } else {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(RivalID.allCases) { id in
                        Button {
                            SoundEngine.shared.play(.tick)
                            withAnimation(Motion.button) { rival = id }
                        } label: {
                            VStack(spacing: 6) {
                                Portrait(rival: id, size: 58)
                                    .overlay(Circle().strokeBorder(Palette.orange, lineWidth: rival == id ? 3 : 0).padding(-4))
                                Text(t.name(id))
                                    .font(.system(.caption, design: .rounded).weight(rival == id ? .heavy : .semibold))
                                    .foregroundStyle(rival == id ? Palette.text : Palette.secondaryText)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, alignment: .top)
                            .padding(.top, 4)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityAddTraits(rival == id ? .isSelected : [])
                        .accessibilityIdentifier("rival.\(id.rawValue)")
                    }
                }
                Text(t.note(rival)).font(.footnote).foregroundStyle(Palette.secondaryText)
                OrangeSegmented(options: RivalLevel.allCases.map { ($0, t.name($0)) }, selection: $level, identifier: "level")
                Text(t.note(level)).font(.footnote).foregroundStyle(Palette.secondaryText)
            }
        }
    }

    private func name(_ value: Binding<String>, _ placeholder: L, _ id: String) -> some View {
        TextField(app.t[placeholder], text: Binding(get: { value.wrappedValue }, set: { value.wrappedValue = String($0.prefix(SettingsData.nameLength)) }))
            .font(Typo.label)
            .foregroundStyle(Palette.text)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .overlay(alignment: .trailing) {
                Image(systemName: "pencil").font(.footnote.bold()).foregroundStyle(Palette.accentText).padding(.trailing, 14).allowsHitTesting(false).accessibilityHidden(true)
            }
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.orange.opacity(0.45), lineWidth: 1))
            .accessibilityLabel(app.t[placeholder])
            .accessibilityIdentifier(id)
    }

    private func section(_ title: L, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: app.t[title])
            content()
        }
        .card()
    }

    private func note(_ key: L) -> some View {
        Text(app.t[key]).font(.footnote).foregroundStyle(Palette.secondaryText).fixedSize(horizontal: false, vertical: true)
    }

    private func toggle(_ title: L, _ detail: L, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 2) {
                Text(app.t[title]).font(Typo.label).foregroundStyle(Palette.text)
                Text(app.t[detail]).font(.caption).foregroundStyle(Palette.secondaryText)
            }
        }
        .tint(Palette.orange)
    }
}

/// The cloths that are open, as swatches.
struct ClothPicker: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 10) {
            ForEach(ClothItem.allCases) { item in
                let open = item.requirement.isMet(app.progress)
                let selected = app.progress.cloth == item
                Button {
                    SoundEngine.shared.play(.tick)
                    Haptics.shared.play(.selection)
                    withAnimation(Motion.button) { app.progress.cloth = item }
                } label: {
                    Circle()
                        .fill(RadialGradient(colors: [item.rgb.lighter(0.25).color, item.rgb.color, item.rgb.darker(0.35).color], center: .topLeading, startRadius: 2, endRadius: 46))
                        .overlay { if !open { Image(systemName: "lock.fill").font(.caption.bold()).foregroundStyle(.white.opacity(0.9)) } }
                        .overlay(Circle().strokeBorder(selected ? Palette.orange : .white.opacity(0.15), lineWidth: selected ? 3 : 1))
                        .frame(maxWidth: 46, maxHeight: 46)
                        .frame(maxWidth: .infinity, minHeight: 46)
                }
                .buttonStyle(PressableStyle())
                .disabled(!open)
                .opacity(open ? 1 : 0.5)
                .accessibilityLabel(app.t.name(item))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct PracticeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Screen(title: app.t[.practice], subtitle: app.t[.practiceHint]) {
            ForEach(GameMode.allCases) { mode in
                Button { app.open(.practice(mode)) } label: {
                    HStack(spacing: 14) {
                        MiniTable(mode: mode, cloth: app.progress.cloth, balls: app.progress.ballSet, active: false)
                            .frame(width: 130)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(app.t.name(mode)).font(Typo.heading).foregroundStyle(Palette.text)
                            Text(app.t.name(MatchConfig.table(mode))).font(.footnote).foregroundStyle(Palette.secondaryText).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Palette.faintText)
                    }
                    .card(padding: 12, radius: 20)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("practice.\(mode.rawValue)")
                .rise()
            }
        }
    }
}

extension MatchConfig {
    static func table(_ mode: GameMode) -> TableKind {
        var c = MatchConfig()
        c.mode = mode
        return c.table
    }
}
