import ClerkKit
import ClerkKitUI
import SwiftData
import SwiftUI

@main
struct natureApp: App {
    init() {
        if ClerkConfig.isConfigured { Clerk.configure(publishableKey: ClerkConfig.publishableKey) }
        NotificationScheduler.shared.setUp()
        #if os(iOS)
        let navigationBar = UINavigationBar.appearance()
        navigationBar.largeTitleTextAttributes = [.font: UIFont.systemFont(ofSize: 30, weight: .black, width: .expanded)]
        navigationBar.titleTextAttributes = [.font: UIFont.systemFont(ofSize: 16, weight: .heavy, width: .expanded)]
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if ClerkConfig.isConfigured {
                    AccountRoot()
                        .environment(Clerk.shared)
                        .environment(\.clerkTheme, ClerkTheme(
                            colors: .init(primary: .mexicanPink, primaryForeground: .white),
                            design: .init(borderRadius: 22)
                        ))
                } else {
                    GuestRoot()
                }
            }
            .environment(ProgressStore.shared)
            .tint(.mexicanPink)
            #if os(macOS)
            .frame(minWidth: 760, minHeight: 560)
            #endif
        }
        .modelContainer(ProgressStore.shared.container)
    }
}

private struct AccountRoot: View {
    @Environment(Clerk.self) private var clerk
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if let user = clerk.user {
                MainView()
                    .task(id: user.id) {
                        ProgressStore.shared.activate(userID: user.id)
                        StreakActivityManager.update(ProgressStore.shared.progress)
                        await ProgressStore.shared.sync()
                        await NotificationScheduler.shared.enableOnFirstLaunch()
                        await NotificationScheduler.shared.reschedule()
                    }
            } else {
                LoginView()
            }
        }
        .onChange(of: clerk.user?.id) { _, userID in
            if userID == nil { StreakActivityManager.endAll() }
        }
        .onChange(of: scenePhase) { _, newValue in
            guard newValue != .inactive, clerk.user != nil else { return }
            if newValue == .active { StreakActivityManager.update(ProgressStore.shared.progress) }
            Task {
                await ProgressStore.shared.sync()
                await NotificationScheduler.shared.reschedule()
            }
        }
    }
}

/// Only used while ClerkConfig has no Publishable Key.
private struct GuestRoot: View {
    @State private var hasEntered = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if hasEntered {
                MainView()
            } else {
                LoginView {
                    ProgressStore.shared.activate(userID: ProgressStore.guestUserID)
                    StreakActivityManager.update(ProgressStore.shared.progress)
                    hasEntered = true
                }
            }
        }
        .onChange(of: scenePhase) { _, newValue in
            if newValue == .active { Task { await NotificationScheduler.shared.reschedule() } }
        }
    }
}
