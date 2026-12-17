import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        ZStack {
            NavigationStack(path: $app.path) {
                HomeView()
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .setup(let mode, let friend): SetupView(mode: mode, friend: friend)
                        case .academy: AcademyView()
                        case .challenges: ChallengesView()
                        case .daily: DailyView()
                        case .tournament: TournamentView()
                        case .collection: CollectionView()
                        case .records: RecordsView()
                        case .practice: PracticeView()
                        }
                    }
            }
            .tint(Palette.accentText)
            .accessibilityHidden(app.session != nil || !app.introDone)

            if let session = app.session {
                MatchView(controller: session.controller, style: app.style)
                    .id(session.id)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                    .zIndex(1)
            }
            if !app.introDone {
                IntroView(hold: app.isTesting ? 6 : 0) { app.introDone = true }
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .sheet(isPresented: $app.showSettings) {
            SettingsView()
                .preferredColorScheme(app.settings.appearance.colorScheme)
        }
        .alert(app.t[.savedMatch], isPresented: Binding(get: { app.waiting != nil }, set: { if !$0 { app.waiting = nil } }), presenting: app.waiting) { config in
            Button(app.t[.startOver], role: .destructive) { app.start(config) }
            Button(app.t[.cancel], role: .cancel) {}
        } message: { _ in Text(app.t[.startOverNote]) }
        .animation(.easeInOut(duration: 0.45), value: app.introDone)
        .animation(.easeInOut(duration: 0.3), value: app.settings.appearance)
    }
}

/// The three credits, always with the same text and in the same order.
struct Credits: View {
    var linked = false
    var onDark = false

    var body: some View {
        VStack(spacing: 5) {
            Text(verbatim: "Developed by David Arsénio Martins")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(onDark ? Color.white : Palette.text)
                .accessibilityIdentifier("credit.author")
            line("https://ividi.dev/", Links.site, "credit.site")
            line("https://github.com/VidiPT89/", Links.github, "credit.github")
        }
        .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private func line(_ text: String, _ url: URL, _ id: String) -> some View {
        let label = Text(verbatim: text).font(.system(.footnote, design: .rounded).weight(.semibold))
        if linked {
            Link(destination: url) { label.frame(minHeight: 32).contentShape(Rectangle()) }
                .foregroundStyle(Palette.accentText)
                .accessibilityIdentifier(id)
        } else {
            label.foregroundStyle(onDark ? Palette.amber : Palette.accentText).accessibilityIdentifier(id)
        }
    }
}

/// Common frame of the inner screens.
struct Screen<Content: View>: View {
    let title: String
    var subtitle: String?
    var width: CGFloat = 720
    @ViewBuilder var content: Content
    @State private var shown = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let subtitle {
                    Text(subtitle)
                        .font(.system(.callout, design: .rounded))
                        .foregroundStyle(Palette.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                content
            }
            .frame(maxWidth: width)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.bottom, 30)
            .cascade(0, shown: shown)
        }
        .onAppear { shown = true }
        .scrollBounceBehavior(.basedOnSize)
        .background(ChromeBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}
