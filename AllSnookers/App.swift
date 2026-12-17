import SwiftUI

@main
struct AllSnookersApp: App {
    @State private var app = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .preferredColorScheme(app.settings.appearance.colorScheme)
                .environment(\.locale, app.settings.language.locale)
                .onChange(of: scenePhase) { _, phase in
                    // The interface tests run without sound: the audio service of a simulator that has just started can hang.
                    if app.isTesting { return }
                    if phase == .active { SoundEngine.shared.start() } else if phase == .background { SoundEngine.shared.stop() }
                }
        }
    }
}
