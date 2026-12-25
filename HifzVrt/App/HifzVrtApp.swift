import SwiftUI
import UserNotifications

@main
struct HifzVrtApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationService.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(store.theme.colorScheme)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: store.refresh()
            case .background: store.saveNow()
            default: break
            }
        }
    }
}

enum AppTab: Hashable { case danas, vrt, plan, vise }

struct RootView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var tab: AppTab = .danas
    @State private var splash = true

    var body: some View {
        let pal = Palette.make(store.profile.flower, dark: scheme == .dark)
        ZStack {
            TabView(selection: $tab) {
                TodayView()
                    .tabItem { Label(tr("Danas", "Today"), systemImage: "sun.max.fill") }
                    .tag(AppTab.danas)
                    .badge(store.leftCount)
                GardenView()
                    .tabItem { Label(tr("Vrt", "Garden"), systemImage: "camera.macro") }
                    .tag(AppTab.vrt)
                PlanView()
                    .tabItem { Label(tr("Podsjetnik", "Plan"), systemImage: "bell.fill") }
                    .tag(AppTab.plan)
                SettingsView()
                    .tabItem { Label(tr("Više", "More"), systemImage: "leaf.fill") }
                    .tag(AppTab.vise)
            }
            .tint(pal.roseDeep)
            // Rebuild every screen when the language changes so all texts switch at once.
            .id(store.language)

            PetalRain(trigger: store.celebrate)
                .allowsHitTesting(false)
                .ignoresSafeArea()

            if splash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .environment(\.palette, pal)
        .environment(\.locale, Lang.locale)
        .task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            withAnimation(.easeOut(duration: 0.6)) { splash = false }
        }
        .fullScreenCover(isPresented: Binding(get: { !store.profile.done && !splash }, set: { _ in })) {
            OnboardingView()
                .environmentObject(store)
                .environment(\.palette, pal)
        }
        .sheet(isPresented: $store.showIntro) {
            IntroView(onFinish: {
                store.finishIntro()
                tab = .danas
            })
            .environmentObject(store)
            .environment(\.palette, pal)
        }
    }
}
