import Foundation
#if os(iOS)
import ActivityKit
import OSLog
#endif

/// Live Activity shown only on the night the streak is about to be lost. Does nothing on Mac.
enum StreakActivityManager {
    #if os(iOS)
    private static let log = Logger(subsystem: "com.oscarleyva.nature", category: "streak")

    private static var liveActivities: [Activity<StreakAttributes>] {
        Activity<StreakAttributes>.activities.filter { [.pending, .active, .stale].contains($0.activityState) }
    }
    #endif

    /// Schedules the one for the next night at risk and removes any that no longer applies.
    /// The system shows it on time even if the app is closed.
    static func update(_ progress: StudyProgress, now: Date = .now) {
        #if os(iOS)
        let risk = progress.streakRisk(now)
        let desired = risk.map { StreakAttributes(streak: $0.streak, startsAt: $0.startsAt, deadline: $0.deadline) }
        let matching = liveActivities.first {
            $0.attributes.streak == desired?.streak && $0.attributes.deadline == desired?.deadline
        }
        endAll(except: matching?.id)
        guard let desired, matching == nil, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let activityContent = ActivityContent(state: StreakAttributes.ContentState(), staleDate: desired.deadline)
        do {
            if desired.startsAt > now {
                _ = try Activity.request(
                    attributes: desired, content: activityContent, style: .standard,
                    alertConfiguration: AlertConfiguration(
                        title: "¡Tu racha está en peligro!", body: "Completa un paso antes de medianoche.", sound: .default
                    ),
                    start: desired.startsAt
                )
            } else {
                _ = try Activity.request(attributes: desired, content: activityContent)
            }
        } catch {
            // For example, when answering from a notification: it is scheduled the next time the app opens.
            log.error("Could not schedule the streak activity: \(String(describing: error), privacy: .public)")
        }
        #endif
    }

    static func endAll(except id: String? = nil) {
        #if os(iOS)
        for activity in liveActivities where activity.id != id {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        #endif
    }
}
