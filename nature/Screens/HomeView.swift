import SwiftUI

/// Each route is a line with stations that unlock in order.
struct HomeView: View {
    let onStudy: (Topic) -> Void
    @Environment(ProgressStore.self) private var store
    @State private var selectedStep: Step?
    @State private var lesson: Step?

    var body: some View {
        let progress = store.progress
        let current = progress.currentStep
        let completedSteps = Set(progress.completedSteps)
        VStack(spacing: 0) {
            statusBar
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                        ForEach(Routes.all) { route in
                            Section {
                                ForEach(Array(route.steps.enumerated()), id: \.element.id) { i, step in
                                    Station(
                                        route: route, index: i,
                                        status: completedSteps.contains(step.id) ? .completed : step.id == current?.id ? .current : .locked,
                                        lesson: progress.lesson.s == step.id ? progress.lesson : nil,
                                        isSelected: selectedStep == step
                                    ) {
                                        withAnimation(.snappy) { selectedStep = selectedStep == step ? nil : step }
                                    }
                                    .id(step.id)
                                }
                            } header: {
                                RouteSign(route: route, completedCount: route.steps.count { completedSteps.contains($0.id) }) {
                                    onStudy(route.topic)
                                }
                            }
                        }
                    }
                    .padding(.bottom, 40)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .onAppear { if let current { proxy.scrollTo(current.id, anchor: .center) } }
                .onChange(of: lesson) { _, newValue in
                    guard newValue == nil, let current = store.progress.currentStep else { return }
                    withAnimation { proxy.scrollTo(current.id, anchor: .center) }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let selectedStep { panel(selectedStep).transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .background(Color.appBackground.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: selectedStep)
        #if os(iOS)
        .fullScreenCover(item: $lesson) { LessonView(step: $0) }
        #else
        .sheet(item: $lesson) { LessonView(step: $0).frame(minWidth: 560, minHeight: 620) }
        #endif
    }

    private var statusBar: some View {
        // Refreshes itself so the streak expires even if the app stays open.
        TimelineView(.everyMinute) { timeline in
            let streak = store.progress.currentStreak(timeline.date)
            let trainedToday = store.progress.answeredToday(timeline.date) > 0
            HStack(spacing: 16) {
                Text("nature").font(.display(.title2))
                Spacer()
                HStack(spacing: 4) {
                    // Gray until the user trains today.
                    Image(systemName: "flame.fill").foregroundStyle(trainedToday ? Color.mexicanPink : .secondary)
                    Text("\(streak)")
                }
                .accessibilityElement()
                .accessibilityLabel("Racha: \(streak) \(streak == 1 ? "día" : "días")")
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill").foregroundStyle(Color.gold)
                    Text("\(store.progress.xp)")
                }
                .accessibilityElement()
                .accessibilityLabel("\(store.progress.xp) puntos de experiencia")
            }
            .font(.headline.weight(.heavy).monospacedDigit())
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .frame(maxWidth: 520)
    }

    private func panel(_ step: Step) -> some View {
        let progress = store.progress
        let isCompleted = progress.completedSteps.contains(step.id)
        let isUnlocked = progress.isAvailable(step)
        let hasStarted = progress.lesson.s == step.id
        let detail = if !isUnlocked {
            "Termina las estaciones anteriores para llegar aquí."
        } else if step.isReview {
            "Vuelve a lo que fallaste en toda la línea."
        } else if isCompleted {
            "Ya la terminaste. Repítela cuando quieras."
        } else {
            "\(step.questions.count) preguntas. Las que falles vuelven al final."
        }
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(step.name).font(.display(.title3))
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
                // On macOS this makes the content taller than the window and pushes the panel off screen.
                #if os(iOS)
                .fixedSize(horizontal: false, vertical: true)
                #endif
                Spacer(minLength: 8)
                Button { withAnimation(.snappy) { selectedStep = nil } } label: {
                    Image(systemName: "xmark").font(.subheadline.bold()).foregroundStyle(.secondary)
                        .frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cerrar")
                .offset(x: 10, y: -10)
            }
            if isUnlocked {
                Button(isCompleted ? "Repetir" : hasStarted ? "Continuar" : "Empezar") {
                    selectedStep = nil
                    lesson = step
                }
                .buttonStyle(PillButtonStyle(color: Routes.route(for: step.id)?.topic.color ?? .mexicanPink))
            }
        }
        .padding(22)
        .card(32)
        .shadow(color: .black.opacity(0.18), radius: 24, y: 8)
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: 520)
    }
}

/// Line sign, like the ones in Metro stations: its color, its number and a progress map.
private struct RouteSign: View {
    let route: Route
    let completedCount: Int
    let onStudy: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Text("\(route.id)")
                    .font(.display(.headline)).foregroundStyle(route.topic.color)
                    .frame(width: 40, height: 40)
                    .background(.white, in: .circle)
                    .accessibilityLabel("Línea \(route.id)")
                VStack(alignment: .leading, spacing: 1) {
                    Text(route.name).font(.display(.subheadline)).lineLimit(2)
                    Text("\(completedCount) de \(route.steps.count) estaciones").font(.footnote.weight(.medium).monospacedDigit())
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button(action: onStudy) {
                    Image(systemName: "rectangle.stack.fill").font(.subheadline.bold())
                        .frame(width: 40, height: 40)
                        .background(.black.opacity(0.18), in: .circle)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Estudiar \(route.name) en Reels")
            }
            progressMap
        }
        .foregroundStyle(.white)
        .padding(.leading, 16)
        .padding(.trailing, 14)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .background {
            route.topic.color.overlay(alignment: .trailing) {
                Waves(color: .black.opacity(0.1), lineCount: 6, thickness: 9)
                    .frame(width: 216, height: 216).offset(x: 64, y: -20)
            }
        }
        .clipShape(.rect(cornerRadius: 26))
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        // Stations fade out as they pass underneath instead of being cut off.
        .background(alignment: .top) {
            VStack(spacing: 0) {
                Color.appBackground
                LinearGradient(colors: [.appBackground, .appBackground.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 18)
            }
            .padding(.bottom, -14)
            .allowsHitTesting(false)
        }
    }

    /// One dot per station; the line fills up to the last completed one.
    private var progressMap: some View {
        HStack(spacing: 0) {
            ForEach(route.steps.indices, id: \.self) { i in
                if i > 0 {
                    Rectangle().fill(.white.opacity(i < completedCount ? 1 : 0.35)).frame(height: 3)
                }
                Circle()
                    .fill(.white.opacity(i < completedCount ? 1 : 0))
                    .strokeBorder(.white.opacity(i < completedCount ? 1 : i == completedCount ? 1 : 0.45), lineWidth: 2.5)
                    .frame(width: 10, height: 10)
            }
        }
        .animation(.snappy, value: completedCount)
        .accessibilityHidden(true)
    }
}

private struct Station: View {
    enum Status { case completed, current, locked }

    static let rowHeight: CGFloat = 138
    static let margin: CGFloat = 70

    let route: Route
    let index: Int
    let status: Status
    let lesson: Lesson?
    let isSelected: Bool
    let onTap: () -> Void

    private var step: Step { route.steps[index] }
    private var isLeading: Bool { isLeadingStation(index) }

    /// The line goes from side to side; each route starts on the opposite side from the previous one.
    private func isLeadingStation(_ i: Int) -> Bool { i.isMultiple(of: 2) != route.id.isMultiple(of: 2) }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 20) {
                if isLeading { icon; labels } else { labels; icon }
            }
            .padding(.horizontal, Self.margin - 42)
            .frame(height: Self.rowHeight)
            .background { track }
            .contentShape(.rect)
        }
        .buttonStyle(PressFadeStyle())
        .accessibilityLabel(step.name)
        .accessibilityValue(status == .completed ? "Terminada" : status == .current ? "Disponible" : "Cerrada")
    }

    private var icon: some View {
        Group {
            if step.isReview {
                SunMascot(
                    mood: status == .completed ? .happy : status == .current ? .normal : .asleep,
                    color: status == .locked ? .outline : .gold, isAnimated: status == .current
                )
                .padding(6)
                .background(status == .locked ? Color.surface : route.topic.color, in: .circle)
            } else {
                Tile(symbol: step.symbol, color: route.topic.color, side: 84, isActive: status != .locked)
            }
        }
        .frame(width: 84, height: 84)
        .background {
            // Separates the station from the stripes.
            RoundedRectangle(cornerRadius: step.isReview ? 48 : 31).fill(Color.appBackground).padding(-6)
        }
        .overlay(alignment: isLeading ? .topTrailing : .topLeading) {
            if status == .current, !step.isReview {
                SunMascot(isAnimated: true).frame(width: 40, height: 40).offset(x: isLeading ? 15 : -15, y: -17)
            }
        }
        .scaleEffect(isSelected ? 1.08 : 1)
    }

    private var labels: some View {
        VStack(alignment: isLeading ? .leading : .trailing, spacing: 3) {
            Text(step.name)
                .font(.headline.weight(.heavy))
                .foregroundStyle(status == .locked ? .secondary : .primary)
                .minimumScaleFactor(0.8)
            if status != .locked {
                Text(statusText).font(.footnote.weight(.semibold)).foregroundStyle(route.topic.color)
            }
        }
        .multilineTextAlignment(isLeading ? .leading : .trailing)
        .lineLimit(3)
        .frame(maxWidth: .infinity, alignment: isLeading ? .leading : .trailing)
    }

    private var statusText: String {
        if status == .completed { return "Lista" }
        if let lesson { return "Vas \(lesson.t - lesson.p.count - lesson.f.count) de \(lesson.t)" }
        return "Empieza aquí"
    }

    /// Concentric stripes. Each row draws its half of the two segments that touch it.
    private var track: some View {
        Canvas { context, size in
            let h = Self.rowHeight
            func x(_ i: Int) -> CGFloat { isLeadingStation(i) ? Self.margin : size.width - Self.margin }
            func drawSegment(_ i: Int, from y: CGFloat, isTraveled: Bool) {
                let a = CGPoint(x: x(i), y: y), b = CGPoint(x: x(i + 1), y: y + h)
                let midY = y + h / 2
                var p = Path()
                p.move(to: a)
                p.addArc(tangent1End: .init(x: a.x, y: midY), tangent2End: .init(x: b.x, y: midY), radius: 46)
                p.addArc(tangent1End: .init(x: b.x, y: midY), tangent2End: b, radius: 46)
                p.addLine(to: b)
                let color = isTraveled ? route.topic.color : Color.outline
                for (strokeWidth, ink) in [(38, color), (28, Color.appBackground), (20, color), (10, Color.appBackground)] {
                    context.stroke(p, with: .color(ink), lineWidth: CGFloat(strokeWidth))
                }
            }
            if index + 1 < route.steps.count { drawSegment(index, from: h / 2, isTraveled: status == .completed) }
            if index > 0 { drawSegment(index - 1, from: -h / 2, isTraveled: status != .locked) }
        }
        .accessibilityHidden(true)
    }

    private struct PressFadeStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.opacity(configuration.isPressed ? 0.75 : 1)
        }
    }
}
