#if os(iOS)
import ActivityKit
import SwiftUI
import WidgetKit

struct StreakLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StreakAttributes.self) { context in
            HStack(spacing: 16) {
                SunMascot(
                    mood: context.isStale ? .asleep : .sad,
                    halo: [context.isStale ? .gray : .mexicanPink]
                )
                .frame(width: 72, height: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title(context)).font(.headline.weight(.heavy))
                    Text(detail(context)).font(.subheadline).foregroundStyle(.white.opacity(0.75))
                    if !context.isStale {
                        Countdown(streakAttributes: context.attributes)
                            .font(.display(.title2))
                            .foregroundStyle(Color.gold)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.white)
            .padding(18)
            .activityBackgroundTint(.night)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    SunMascot(mood: context.isStale ? .asleep : .sad).frame(width: 44, height: 44)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(title(context)).font(.headline.weight(.heavy))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(detail(context)).font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        if !context.isStale {
                            Countdown(streakAttributes: context.attributes)
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(Color.gold)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 84)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                }
            } compactLeading: {
                Label("\(context.attributes.streak)", systemImage: "flame.fill")
                    .foregroundStyle(context.isStale ? Color.gray : .gold)
            } compactTrailing: {
                if !context.isStale {
                    Countdown(streakAttributes: context.attributes)
                        .foregroundStyle(Color.gold)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 58)
                }
            } minimal: {
                Image(systemName: "flame.fill").foregroundStyle(context.isStale ? Color.gray : .gold)
            }
        }
    }

    private func title(_ context: ActivityViewContext<StreakAttributes>) -> String {
        if context.isStale { return "Tu racha terminó" }
        let streak = context.attributes.streak
        return "¡Tu racha de \(streak) \(streak == 1 ? "día" : "días") está en peligro!"
    }

    private func detail(_ context: ActivityViewContext<StreakAttributes>) -> String {
        context.isStale ? "Completa un paso y empieza otra hoy." : "Completa un paso para salvarla."
    }
}

private struct Countdown: View {
    let streakAttributes: StreakAttributes

    var body: some View {
        Text(timerInterval: streakAttributes.startsAt...streakAttributes.deadline, countsDown: true).monospacedDigit()
    }
}
#endif
