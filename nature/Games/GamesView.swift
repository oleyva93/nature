import SwiftUI

struct GamesView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    card("Contrarreloj", "Verdadero o falso: todas las que puedas en 60 segundos.",
                            "timer", Color(hex: 0xE0521C)) { TimeTrialView() }
                    card("Supervivencia", "Tienes 3 vidas. ¿Hasta dónde llega tu racha?",
                            "heart.fill", Color(hex: 0x8048E8)) { SurvivalView() }
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Juegos")
        }
    }

    private func card(
        _ title: String, _ detail: String, _ symbol: String, _ color: Color,
        @ViewBuilder destination: @escaping () -> some View
    ) -> some View {
        NavigationLink(destination: destination) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol).font(.system(size: 34, weight: .bold)).padding(.bottom, 44)
                Text(title).font(.display(.title3))
                Text(detail).font(.subheadline).multilineTextAlignment(.leading)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .background {
                color.overlay(alignment: .topTrailing) {
                    Waves(color: .black.opacity(0.13), lineCount: 6, thickness: 10)
                        .frame(width: 240, height: 240).offset(x: 70, y: -70)
                }
            }
            .clipShape(.rect(cornerRadius: 32))
            .contentShape(.rect(cornerRadius: 32))
        }
        .buttonStyle(.plain)
    }
}

struct TimeTrialView: View {
    private struct Statement {
        let question: Question
        let text: String
        var isTrue: Bool { text == question.answer }

        init?() {
            guard let p = QuestionBank.all.randomElement() else { return nil }
            question = p
            text = Bool.random() ? p.answer : (p.distractors.randomElement() ?? p.answer)
        }
    }

    @Environment(ProgressStore.self) private var store
    @State private var deadline: Date?
    @State private var secondsLeft = 60
    @State private var score = 0
    @State private var statement = Statement()
    @State private var lastWasCorrect: Bool?
    @State private var hasPlayed = false

    var body: some View {
        VStack(spacing: 24) {
            if deadline != nil, let statement {
                HStack {
                    Label("\(secondsLeft) s", systemImage: "timer")
                    Spacer()
                    Label("\(score)", systemImage: "bolt.fill")
                }
                .font(.title3.bold().monospacedDigit())
                Spacer()
                Text(statement.question.prompt)
                    .font(.display(.title3)).minimumScaleFactor(0.5)
                Text(statement.text).font(.title3)
                    .padding(22).frame(maxWidth: .infinity)
                    .card(26)
                if let lastWasCorrect {
                    HStack(spacing: 8) {
                        SunMascot(mood: lastWasCorrect ? .happy : .sad).frame(width: 32, height: 32)
                        Text(lastWasCorrect ? "¡Eso!" : "Fallaste la anterior").font(.subheadline.weight(.semibold))
                    }
                }
                Spacer()
                HStack(spacing: 12) {
                    answerButton("Falso", .negative, false)
                    answerButton("Verdadero", .positive, true)
                }
            } else {
                Spacer()
                SunMascot(mood: hasPlayed ? .happy : .normal, halo: [Color(hex: 0xE0521C), .gold], isAnimated: true)
                    .frame(width: 180, height: 180)
                Text(hasPlayed ? "\(score) aciertos" : "¿Verdadero o falso?").font(.display(.title))
                Text("Tienes 60 segundos.").foregroundStyle(.secondary)
                Button(hasPlayed ? "Jugar otra vez" : "Empezar", action: start)
                    .buttonStyle(PillButtonStyle(color: Color(hex: 0xE0521C)))
                Spacer()
            }
        }
        .multilineTextAlignment(.center)
        .padding()
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle("Contrarreloj")
        .task(id: deadline) {
            guard let deadline else { return }
            while !Task.isCancelled {
                secondsLeft = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
                if secondsLeft == 0 { self.deadline = nil; return }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    private func answerButton(_ title: String, _ color: Color, _ value: Bool) -> some View {
        Button(title) { recordAnswer(value) }.buttonStyle(PillButtonStyle(color: color))
    }

    private func start() {
        score = 0
        lastWasCorrect = nil
        secondsLeft = 60
        hasPlayed = true
        statement = Statement()
        deadline = .now + 60
    }

    private func recordAnswer(_ value: Bool) {
        guard let a = statement else { return }
        let isCorrect = value == a.isTrue
        if isCorrect { score += 1 }
        lastWasCorrect = isCorrect
        store.recordAnswer(a.question, isCorrect: isCorrect)
        statement = Statement()
    }
}

struct SurvivalView: View {
    @Environment(ProgressStore.self) private var store
    @State private var queue: [QuizItem] = []
    @State private var selectedAnswer: String?
    @State private var lives = 3
    @State private var score = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { Image(systemName: $0 < lives ? "heart.fill" : "heart") }
                    }
                    .foregroundStyle(Color.mexicanPink)
                    .accessibilityElement()
                    .accessibilityLabel("\(lives) vidas")
                    Spacer()
                    Label("\(score)", systemImage: "bolt.fill")
                }
                .font(.title3.bold())
                if lives == 0, selectedAnswer == nil {
                    SunMascot(mood: .asleep, halo: [Color(hex: 0x8048E8), .gold], isAnimated: true)
                        .frame(width: 180, height: 180).padding(.top, 40)
                    Text("Llegaste a \(score)").font(.display(.title))
                    Button("Jugar otra vez", action: start)
                        .buttonStyle(PillButtonStyle(color: Color(hex: 0x8048E8)))
                } else if let quizItem = queue.first {
                    QuizOptionsView(quizItem: quizItem, selectedAnswer: selectedAnswer, revealsAnswer: true) { option in
                        guard selectedAnswer == nil else { return }
                        selectedAnswer = option
                        let isCorrect = option == quizItem.question.answer
                        if isCorrect { score += 1 } else { lives -= 1 }
                        store.recordAnswer(quizItem.question, isCorrect: isCorrect)
                    }
                    if selectedAnswer != nil {
                        Button("Continuar") {
                            queue.removeFirst()
                            selectedAnswer = nil
                            if queue.isEmpty { queue = Self.makeQueue() }
                        }
                        .buttonStyle(PillButtonStyle(color: Color(hex: 0x8048E8)))
                        .keyboardShortcut(.defaultAction)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle("Supervivencia")
        .onAppear { if queue.isEmpty { start() } }
    }

    private static func makeQueue() -> [QuizItem] { QuestionBank.all.shuffled().map { QuizItem($0) } }

    private func start() {
        queue = Self.makeQueue()
        selectedAnswer = nil
        lives = 3
        score = 0
    }
}
