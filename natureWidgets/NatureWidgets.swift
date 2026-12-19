import SwiftUI
import WidgetKit

@main
struct NatureWidgets: WidgetBundle {
    var body: some Widget {
        QuestionWidget()
        #if os(iOS)
        StreakLiveActivity()
        #endif
    }
}

struct QuestionEntry: TimelineEntry {
    let date: Date
    let question: Question?
}

struct QuestionProvider: TimelineProvider {
    static let interval: TimeInterval = 180

    func placeholder(in context: Context) -> QuestionEntry { makeEntry(.now) }

    func getSnapshot(in context: Context, completion: @escaping (QuestionEntry) -> Void) {
        completion(makeEntry(.now))
    }

    /// Delivers 3 hours of questions at once to avoid using up the system's reload budget.
    func getTimeline(in context: Context, completion: @escaping (Timeline<QuestionEntry>) -> Void) {
        let start = (Date.now.timeIntervalSince1970 / Self.interval).rounded(.down) * Self.interval
        let timelineEntries = (0..<60).map { makeEntry(Date(timeIntervalSince1970: start + Double($0) * Self.interval)) }
        completion(Timeline(entries: timelineEntries, policy: .atEnd))
    }

    private func makeEntry(_ date: Date) -> QuestionEntry {
        QuestionEntry(
            date: date, question: QuestionBank.question(forSlot: Int(date.timeIntervalSince1970 / Self.interval))
        )
    }
}

struct QuestionWidget: Widget {
    private var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular]
        #else
        [.systemSmall, .systemMedium, .systemLarge]
        #endif
    }

    var body: some WidgetConfiguration {
        // `kind` identifies widgets already placed on the Home Screen: never change it.
        StaticConfiguration(kind: "PreguntaWidget", provider: QuestionProvider()) { entry in
            QuestionWidgetView(entry: entry)
        }
        .configurationDisplayName("Pregunta y respuesta")
        .description("Una pregunta nueva de historia de México cada 3 minutos.")
        .supportedFamilies(families)
    }
}

struct QuestionWidgetView: View {
    let entry: QuestionEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let p = entry.question {
            VStack(alignment: .leading, spacing: family == .systemLarge ? 14 : 6) {
                if family == .systemMedium || family == .systemLarge {
                    Label(p.topic.name, systemImage: p.topic.symbol)
                        .font(.caption.weight(.semibold))
                }
                Text(p.prompt)
                    .font(family == .systemLarge ? .display(.title2) : .subheadline.weight(.heavy))
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text(p.answer)
                    .font(family == .systemLarge ? .title3 : .caption.weight(.semibold))
                    .foregroundStyle(Color.gold)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(for: .widget) {
                Color.night.overlay(alignment: .bottomTrailing) {
                    Waves(color: p.topic.color.opacity(0.55), lineCount: 5, thickness: 7)
                        .frame(width: 150, height: 150).offset(x: 62, y: 62)
                }
            }
        } else {
            Text("Abre Nature para empezar").containerBackground(.background, for: .widget)
        }
    }
}
