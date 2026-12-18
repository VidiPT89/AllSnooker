import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var askErase = false

    var body: some View {
        @Bindable var app = app
        let t = app.t
        NavigationStack {
            Screen(title: t[.settings], width: 640) {
                section(.language) {
                    OrangeSegmented(options: [(AppLanguage.pt, "Português (PT-PT)"), (.en, "English")], selection: $app.settings.language, identifier: "language")
                }
                section(.appearance) {
                    OrangeSegmented(options: [(Appearance.dark, t[.dark]), (.light, t[.light]), (.system, t[.system])], selection: $app.settings.appearance, identifier: "appearance")
                }
                section(.sound) {
                    toggle(.effects, $app.settings.effects)
                    if app.settings.effects { slider(.effectsVolume, $app.settings.effectsVolume, 0...1) }
                    toggle(.ambience, $app.settings.ambience)
                    if app.settings.ambience { slider(.ambienceVolume, $app.settings.ambienceVolume, 0...1) }
                    toggle(.haptics, $app.settings.haptics)
                }
                section(.aiming) {
                    label(.aimLine)
                    OrangeSegmented(options: [(AimLine.long, t[.long]), (.short, t[.short]), (.off, t[.off])], selection: $app.settings.aimLine, identifier: "aimLine")
                    slider(.sensitivity, $app.settings.sensitivity, 0.3...1.7)
                    label(.barSide)
                    OrangeSegmented(options: [(BarSide.left, t[.leftSide]), (.right, t[.rightSide])], selection: $app.settings.barSide, identifier: "barSide")
                }
                section(.tableAndGame) {
                    label(.clothSpeed)
                    OrangeSegmented(options: [(ClothSpeed.slow, t[.slow]), (.normal, t[.normal]), (.fast, t[.fast])], selection: $app.settings.cloth, identifier: "cloth")
                    toggle(.replays, $app.settings.replays)
                    toggle(.colourBlind, $app.settings.colourBlind)
                    note(.colourBlindNote)
                }
                section(.houseRules) {
                    note(.houseNote)
                    label(.penalty)
                    OrangeSegmented(options: [(HouseRules.Penalty.twoShots, t[.penaltyTwo]), (.ballInHand, t[.penaltyHand])], selection: $app.settings.house.penalty, identifier: "penalty")
                    label(.blackPocket)
                    OrangeSegmented(options: [(HouseRules.BlackPocket.called, t[.blackCalled]), (.opposite, t[.blackOpposite]), (.any, t[.blackAny])], selection: $app.settings.house.black, identifier: "black")
                }
                section(.data) {
                    note(.eraseNote)
                    Button(t[.erase], role: .destructive) { askErase = true }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(app.session != nil)
                        .accessibilityIdentifier("settings.erase")
                }
                section(.about) {
                    VStack(spacing: 10) {
                        AppLogo(size: 110, shines: true)
                        Wordmark(size: 28)
                        Text("\(t[.version]) \(version)").font(.footnote).foregroundStyle(Palette.secondaryText)
                        Credits(linked: true)
                        Link(t[.privacy], destination: Links.privacy).font(Typo.label).foregroundStyle(Palette.accentText).frame(minHeight: 36)
                        Button(t[.intro]) {
                            dismiss()
                            app.introDone = false
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(app.session != nil)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .alert(t[.eraseAsk], isPresented: $askErase) {
                Button(t[.erase], role: .destructive) { app.eraseProgress() }
                Button(t[.cancel], role: .cancel) {}
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(t[.done]) { dismiss() }.fontWeight(.bold).tint(Palette.accentText).accessibilityIdentifier("settings.done")
                }
            }
        }
        .environment(\.locale, app.settings.language.locale)
    }

    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0" }

    private func section(_ title: L, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: app.t[title])
            content()
        }
        .card()
    }

    private func label(_ key: L) -> some View { Text(app.t[key]).font(Typo.label).foregroundStyle(Palette.text) }

    private func note(_ key: L) -> some View { Text(app.t[key]).font(.footnote).foregroundStyle(Palette.secondaryText) }

    private func toggle(_ key: L, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value.animation(Motion.surface)) { label(key) }.tint(Palette.orange).frame(minHeight: 36)
    }

    private func slider(_ key: L, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(app.t[key]).font(.footnote).foregroundStyle(Palette.secondaryText)
            Slider(value: value, in: range) { editing in if !editing { SoundEngine.shared.play(.balls(0.6)) } }
                .tint(Palette.orange)
                .accessibilityLabel(app.t[key])
        }
    }
}
