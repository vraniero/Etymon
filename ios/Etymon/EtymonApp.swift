import SwiftData
import SwiftUI

@main
struct EtymonApp: App {
    @State private var showSplash = true

    init() {
        // before the saved-scenes store is opened: its file tells an update from a fresh install
        // (decided once: SwiftUI may make the App more than once)
        _ = WhatsNew.pendingAtLaunch
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                if showSplash {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .task {
                // Hold the icon while the camera / AR session and first layout settle
                // behind it, then fade into the app.
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.easeOut(duration: 0.35)) { showSplash = false }
            }
        }
        .modelContainer(.etymon())
    }
}

/// The home screen, and the mode picked on it. Launched with `-source` (UI tests), the
/// app goes straight into that mode and has no home.
struct RootView: View {
    @State private var mode: ContentView.Source? = ContentView.launchSource
    private let hasHome = ContentView.launchSource == nil
    @Environment(\.scenePhase) private var scenePhase
    @State private var showWhatsNew = false
    private var underTest: Bool { ProcessInfo.processInfo.arguments.contains("-memoryStore") }

    var body: some View {
        ZStack {
            if let mode {
                ContentView(start: mode, onHome: hasHome ? { go(nil) } : nil)
                    .transition(.opacity.combined(with: .scale(scale: 1.04)))
            } else {
                HomeView { go($0) }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .overlay(alignment: .top) {  // under the bar
            VStack(spacing: 8) {
                LanguageOfferBanner()
                PackStatusBanner()
            }
            .padding(.top, 52)
        }
        .overlay {
            if LanguagePacks.shared.preparing { PreparingDictionary() }
        }
        .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
        .task {
            // after the splash has faded
            guard WhatsNew.pendingAtLaunch else { return }
            WhatsNew.pendingAtLaunch = false
            try? await Task.sleep(for: .milliseconds(1400))
            showWhatsNew = true
        }
        .task {
            // the dictionary's packs: not under UI tests, which run on an in-memory store
            if LanguagePacks.isEnabled, !ProcessInfo.processInfo.arguments.contains("-memoryStore") {
                await LanguagePacks.shared.start()
            }
            #if DEBUG
            if let status = LaunchOptions.value(after: "-packStatus") { LanguagePacks.shared.simulate(status) }
            #endif
        }
        // the widget's roots of the day, once the dictionary is in (after the first
        // lookups have had the dictionary to themselves), and on coming back each day
        .task(id: dictionaryReady) {
            guard dictionaryReady, !underTest else { return }
            try? await Task.sleep(for: .seconds(15))
            await RootOfTheDayUpdater.update()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active, dictionaryReady, !underTest {
                Task { await RootOfTheDayUpdater.update() }
            }
        }
        // the widget: its words on the Type screen, when on the home screen (a scene in
        // progress is left as it is)
        .onOpenURL { url in
            guard mode == nil, DeepLink.accept(url) else { return }
            go(.type)
        }
    }

    private var dictionaryReady: Bool {
        LanguagePacks.isEnabled ? LanguagePacks.shared.ready : APIClient.isLocal
    }

    private func go(_ mode: ContentView.Source?) {
        withAnimation(.easeInOut(duration: 0.35)) { self.mode = mode }
    }
}

/// Full-screen Etymon icon. Matches the system launch screen (`UILaunchScreen` in
/// project.yml: `LaunchLogo` on `LaunchBackground`) so the hand-off is invisible.
struct SplashView: View {
    var body: some View {
        ZStack {
            Color("LaunchBackground")
            // LaunchLogo is 1024 px at @3x, the size the launch screen draws it at.
            Image("LaunchLogo")
                .resizable()
                .frame(width: 1024 / 3, height: 1024 / 3)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
