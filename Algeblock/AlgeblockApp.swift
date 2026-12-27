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
    @AppStorage("mg_hasSeen20")         private var hasSeen20 = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .fullScreenCover(isPresented: Binding(
                    get: { !hasSeenOnboarding || !hasSeen20 },
                    set: { if !$0 { finishIntro() } }
                )) {
                    OnboardingView(isUpdate: hasSeenOnboarding, onDismiss: finishIntro)
                }
                .preferredColorScheme(.dark)
                .task { startOver(); screenTime.refreshAuthorizationStatus(); sync(); screenTime.follow(modes.study) }
                .onChange(of: modes.study) { screenTime.follow(modes.study) }
                .onChange(of: modes.modes) { sync() }
                .onChange(of: screenTime.isAuthorized) { sync() }
                .onChange(of: screenTime.blockedItems.map(\.id)) { sync() }
                .onChange(of: scenePhase) {
                    // Back from the background can mean a new day, or a rule
                    // change whose waiting period is over.
                    if scenePhase == .active { startOver(); diet.refresh(); rewards.refresh(); sync() }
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

    /// 2.0 starts everyone at zero, once.
    private func startOver() {
        // Before the first unlock after a restart, saved data can't be read. That
        // would look like it had never run.
        guard UIApplication.shared.isProtectedDataAvailable else { return }
        FreshStart.runOnce {
            progress.resetAll()
            streaks.resetAll()
            MathEngine.shared.resetMastery()
            diet.forgetHistory()
            modes.forgetHistory()
        }
        diet.startEasy()
    }

    /// Passes on changes whose day of waiting is over.
    private func sync() {
        // Apps added to Gym during a workout open right away. An app with its own
        // limit never does.
        if let m = modes.modes.first(where: { $0.id == screenTime.session?.modeID }), m.kind == .gym {
            screenTime.change(m, to: m.openIDs.filter { diet.appLimits[$0] == nil })
        }
        if ScreenTimeManager.isDemo, diet.appLimits.isEmpty {
            diet.setLimit("demo-a", minutes: 15, goal: 5); diet.setLimit("demo-b", minutes: 40, goal: 30)
        }
        modes.refresh()
        screenTime.refreshSites()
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
        if screenTime.isAuthorized, screenTime.hasApps, !ScreenTimeManager.isDemo { diet.keepLimits(for: Set(screenTime.blockedItems.map(\.id))) }
    }

    private func finishIntro() {
        hasSeen20 = true
        hasSeenOnboarding = true
        screenTime.requestNotificationPermission()
    }
}
