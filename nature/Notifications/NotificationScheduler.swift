import Foundation
import OSLog
import UserNotifications

/// UserDefaults keys. The stored values stay in Spanish: changing them would lose the user's settings.
nonisolated enum NotificationSettings {
    static let notificationsEnabled = "avisosActivos"
    static let intervalMinutes = "avisosMinutos"
    static let startHour = "avisosDesde"
    static let endHour = "avisosHasta"
    static let hasAskedForPermission = "avisosPreguntado"
    /// Mac only: seconds a notification stays on screen; 0 leaves it until it is closed.
    static let displaySeconds = "avisosDuracion"
    static let displaySecondsOptions = [15, 30, 60, 0]
    static let intervalOptions = [5, 15, 30, 60, 120]

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [notificationsEnabled: false, intervalMinutes: 30, startHour: 9, endHour: 21, displaySeconds: 30])
    }
}

final class NotificationScheduler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationScheduler()
    private static let log = Logger(subsystem: "com.oscarleyva.nature", category: "notifications")
    // These identifiers live in notifications already scheduled on devices: never change them.
    private static let categoryID = "PREGUNTA"
    private static let idPrefix = "pregunta-"
    private static let knowActionID = "LA_SE"
    private static let reviewActionID = "REPASAR"
    /// The system keeps at most 64 pending local notifications.
    nonisolated private static let maxPending = 60

    private var refillTask: Task<Void, Never>?
    private var notificationCenter: UNUserNotificationCenter { .current() }

    func setUp() {
        NotificationSettings.registerDefaults()
        notificationCenter.delegate = self
        notificationCenter.setNotificationCategories([
            UNNotificationCategory(
                identifier: Self.categoryID,
                actions: [
                    UNNotificationAction(identifier: Self.knowActionID, title: "Ya la sé"),
                    UNNotificationAction(identifier: Self.reviewActionID, title: "Repasar"),
                ],
                intentIdentifiers: []
            ),
        ])
    }

    func requestPermission() async -> Bool {
        (try? await notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func isDenied() async -> Bool {
        await notificationCenter.notificationSettings().authorizationStatus == .denied
    }

    /// The first time the app is entered, asks for permission and turns notifications on.
    func enableOnFirstLaunch() async {
        let d = UserDefaults.standard
        guard !d.bool(forKey: NotificationSettings.hasAskedForPermission) else { return }
        d.set(true, forKey: NotificationSettings.hasAskedForPermission)
        if await requestPermission() { d.set(true, forKey: NotificationSettings.notificationsEnabled) }
    }

    /// Tops up the notification queue without touching the ones already waiting.
    /// `fromScratch` rebuilds it when the settings change.
    func reschedule(fromScratch: Bool = false) async {
        // One at a time: two simultaneous calls would delete each other's notifications.
        let previous = refillTask
        let task = Task {
            await previous?.value
            await fillQueue(fromScratch: fromScratch)
            monitorExpiration()
        }
        refillTask = task
        await task.value
    }

    private func fillQueue(fromScratch: Bool) async {
        let d = UserDefaults.standard
        let notificationsEnabled = d.bool(forKey: NotificationSettings.notificationsEnabled)
        var pending = await notificationCenter.pendingNotificationRequests().filter { $0.identifier.hasPrefix(Self.idPrefix) }
        if fromScratch || !notificationsEnabled {
            notificationCenter.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier))
            pending = []
        }
        guard notificationsEnabled, pending.count < Self.maxPending / 2 else { return }

        let lastDate = pending.compactMap { $0.content.userInfo["fecha"] as? Double }.max()
        let start = max(Date.now, lastDate.map { Date(timeIntervalSince1970: $0) } ?? .now)
        let fireDates = Self.fireDates(
            from: start, everyMinutes: d.integer(forKey: NotificationSettings.intervalMinutes),
            fromHour: d.integer(forKey: NotificationSettings.startHour), toHour: d.integer(forKey: NotificationSettings.endHour)
        ).prefix(Self.maxPending - pending.count)
        let queued = Set(pending.map(\.identifier))
        let questions = ProgressStore.shared.questionsToStudy(nil).filter { !queued.contains("\(Self.idPrefix)\($0.n)") }
        for (fireDate, question) in zip(fireDates, questions) {
            guard await schedule(question, id: "\(Self.idPrefix)\(question.n)", fireDate: fireDate) else { return }
        }
        Self.log.notice("Queued notifications: \(pending.count + min(fireDates.count, questions.count))")
    }

    func sendTest() async -> Bool {
        guard let question = QuestionBank.all.randomElement() else { return false }
        let wasAdded = await schedule(question, id: "prueba", fireDate: .now + 5)
        monitorExpiration()
        return wasAdded
    }

    #if os(macOS)
    private var expirationTask: Task<Void, Never>?
    private var activityToken: NSObjectProtocol?

    /// macOS can't set how long a notification lasts: with the Persistent style,
    /// the app removes it when its time is up. Only works while Nature is open.
    func monitorExpiration() {
        expirationTask?.cancel()
        let seconds = Double(UserDefaults.standard.integer(forKey: NotificationSettings.displaySeconds))
        guard seconds > 0 else {
            if let activityToken { ProcessInfo.processInfo.endActivity(activityToken) }
            activityToken = nil
            return
        }
        // Without this, App Nap delays the clock when the window is closed or hidden.
        if activityToken == nil {
            activityToken = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Remove expired notifications on time"
            )
        }
        expirationTask = Task {
            while !Task.isCancelled {
                let next = await removeExpired(seconds)
                guard let next else { return } // nothing on screen or queued
                try? await Task.sleep(for: .seconds(max(0.5, next.timeIntervalSinceNow)))
            }
        }
    }

    /// Returns when to check again.
    private func removeExpired(_ seconds: Double) async -> Date? {
        let delivered = await notificationCenter.deliveredNotifications()
        let cutoff = Date.now.addingTimeInterval(-seconds)
        let expired = delivered.filter { $0.date <= cutoff }.map(\.request.identifier)
        if !expired.isEmpty {
            notificationCenter.removeDeliveredNotifications(withIdentifiers: expired)
            Self.log.notice("Removed notifications after \(Int(seconds)) s: \(expired.count)")
        }
        let onScreen = delivered.map(\.date).filter { $0 > cutoff }
        let queued = await notificationCenter.pendingNotificationRequests()
            .compactMap { $0.content.userInfo["fecha"] as? Double }
            .map { max(Date.now, Date(timeIntervalSince1970: $0)) }
        return (onScreen + queued).min()?.addingTimeInterval(seconds)
    }

    /// With the Temporary style, macOS removes the notification before its time is up.
    func isPersistentStyle() async -> Bool {
        await notificationCenter.notificationSettings().alertStyle == .alert
    }
    #else
    func monitorExpiration() {}
    #endif

    private func schedule(_ question: Question, id: String, fireDate: Date) async -> Bool {
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, fireDate.timeIntervalSinceNow), repeats: false
        )
        do {
            try await notificationCenter.add(.init(identifier: id, content: Self.makeContent(question, fireDate: fireDate), trigger: trigger))
            return true
        } catch {
            Self.log.error("Could not schedule \(id, privacy: .public): \(String(describing: error), privacy: .public)")
            return false
        }
    }

    nonisolated static func fireDates(
        from start: Date, everyMinutes: Int, fromHour: Int, toHour: Int, calendar: Calendar = .current
    ) -> [Date] {
        guard everyMinutes > 0, fromHour < toHour else { return [] }
        var result: [Date] = []
        var fireDate = start
        while result.count < maxPending {
            fireDate += Double(everyMinutes) * 60
            let hour = calendar.component(.hour, from: fireDate)
            if (fromHour..<toHour).contains(hour) { result.append(fireDate) }
        }
        return result
    }

    private static func makeContent(_ question: Question, fireDate: Date) -> UNNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = question.prompt
        c.body = question.answer
        c.sound = .default
        c.categoryIdentifier = categoryID
        c.threadIdentifier = question.topic.rawValue
        // .timeSensitive (breaking through Focus) needs an entitlement from a paid developer account.
        c.interruptionLevel = .active
        c.userInfo = ["n": question.n, "fecha": fireDate.timeIntervalSince1970]
        return c
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let actionID = response.actionIdentifier
        let n = response.notification.request.content.userInfo["n"] as? Int
        await handle(actionID: actionID, n: n)
    }

    private func handle(actionID: String, n: Int?) async {
        guard let n, let question = QuestionBank.question(n) else { return }
        switch actionID {
        case Self.knowActionID: ProgressStore.shared.recordAnswer(question, isCorrect: true)
        case Self.reviewActionID: ProgressStore.shared.recordAnswer(question, isCorrect: false)
        default: return
        }
        await ProgressStore.shared.sync()
    }
}
