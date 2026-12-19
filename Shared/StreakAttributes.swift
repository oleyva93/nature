#if os(iOS)
import ActivityKit
import Foundation

nonisolated struct StreakAttributes: ActivityAttributes {
    /// Doesn't change while on screen: the activity ends when the user trains.
    struct ContentState: Codable, Hashable {}

    var streak: Int
    var startsAt: Date
    /// Midnight: without training before then, the streak goes back to zero.
    var deadline: Date
}
#endif
