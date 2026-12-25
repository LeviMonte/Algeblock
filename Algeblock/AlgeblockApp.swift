import SwiftUI
import FamilyControls

@main
struct AlgeblockApp: App {
    @StateObject private var screenTime  = ScreenTimeManager()
    @StateObject private var streaks     = StreakManager()
    @StateObject private var progress    = UserProgress()
    @StateObject private var rewards     = RewardSettings()
    @StateObject private var diet        = ScreenDiet()
    @StateObject private var modes       = FocusModes()

    @AppStorage("mg_hasSeenOnboarding") private var hasSeenOnboarding = false
    @AppStorage("mg_hasSeen15")         private var hasSeen15 = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .fullScreenCover(isPresented: Binding(
                    get: { !hasSeenOnboarding || !hasSeen15 },
                    set: { if !$0 { finishIntro() } }
                )) {
                    OnboardingView(isUpdate: hasSeenOnboarding, onDismiss: finishIntro)
                }
                .preferredColorScheme(.dark)
                .task { screenTime.refreshAuthorizationStatus(); sync(); screenTime.follow(modes.study) }
                .onChange(of: modes.study) { screenTime.follow(modes.study) }
                .onChange(of: screenTime.isAuthorized) { sync() }
                .onChange(of: screenTime.blockedItems.map(\.id)) { sync() }
                .onChange(of: scenePhase) {
                    // Back from the background can mean a new day, or a rule
                    // change whose waiting period is over.
                    if scenePhase == .active { diet.refresh(); rewards.refresh(); sync() }
                    screenTime.publishShieldNotes(diet.shieldNotes, bedtime: diet.plan.bedtime)
                }
                // Outside .fullScreenCover, so the intro inherits these too.
                .environmentObject(screenTime)
                .environmentObject(streaks)
                .environmentObject(progress)
                .environmentObject(rewards)
                .environmentObject(diet)
                .environmentObject(modes)
        }
    }

    /// Passes on changes whose day of waiting is over.
    private func sync() {
        if ScreenTimeManager.isDemo, diet.appLimits.isEmpty {
            diet.setLimit("demo-a", minutes: 15, goal: 5); diet.setLimit("demo-b", minutes: 40, goal: 30)
        }
        modes.refresh()
        // Blocking something takes it off the always-open list, or the block would
        // quietly do nothing.
        if let list = modes.alwaysOpen, var open = try? JSONDecoder().decode(FamilyActivitySelection.self, from: list.data) {
            let blocked = screenTime.activitySelection, before = ScreenTimeManager.list(open).count
            open.applicationTokens.subtract(blocked.applicationTokens)
            open.webDomainTokens.subtract(blocked.webDomainTokens)
            let left = ScreenTimeManager.list(open).map(\.id)
            if left.count < before, let data = try? JSONEncoder().encode(open) { modes.requestAlwaysOpen(.init(data: data, ids: left)) }
        }
        screenTime.setAlwaysOpen(modes.alwaysOpen?.data)
        // No permission can also mean the list just hasn't loaded, so don't take
        // an empty one as "everything was unblocked".
        if screenTime.isAuthorized, screenTime.hasSelection, !ScreenTimeManager.isDemo { diet.keepLimits(for: Set(screenTime.blockedItems.map(\.id))) }
    }

    private func finishIntro() {
        hasSeen15 = true
        hasSeenOnboarding = true
        screenTime.requestNotificationPermission()
    }
}
