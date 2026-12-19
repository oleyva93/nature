import SwiftUI

/// Questions of a step. Missed ones repeat at the end until answered correctly.
struct LessonView: View {
    let step: Step
    @Environment(ProgressStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// Already includes the last answer: it matches what is saved.
    @State private var lesson = Lesson()
    @State private var quizItem: QuizItem?
    @State private var selectedAnswer: String?
    @State private var isShowingRetry = false
    @State private var xp = 0

    private var route: Route? { Routes.route(for: step.id) }
    private var color: Color { route?.topic.color ?? .mexicanPink }

    var body: some View {
        VStack(spacing: 0) {
            if let quizItem {
                HStack(spacing: 14) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.title3.bold()).foregroundStyle(.secondary)
                            .frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Salir. Tu avance queda guardado")
                    ProgressLine(value: lesson.fractionCompleted, color: color)
                }
                .padding(.horizontal)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if isShowingRetry {
                            Text("Otra vuelta a las que fallaste").font(.headline).foregroundStyle(color)
                        }
                        QuizOptionsView(quizItem: quizItem, selectedAnswer: selectedAnswer, revealsAnswer: true, onSelect: recordAnswer)
                            .id(quizItem.id)
                    }
                    .padding(20)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                if let selectedAnswer { feedback(quizItem.question, isCorrect: selectedAnswer == quizItem.question.answer) }
            } else {
                result
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground.ignoresSafeArea())
        .sensoryFeedback(trigger: selectedAnswer) { _, newValue in
            guard let newValue else { return nil }
            return newValue == quizItem?.question.answer ? .success : .error
        }
        .onAppear {
            guard lesson.s == 0 else { return }
            lesson = store.progress.lesson(for: step)
            showNext()
        }
    }

    private func feedback(_ question: Question, isCorrect: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                SunMascot(mood: isCorrect ? .happy : .sad).frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(isCorrect ? "¡Eso!" : "Casi").font(.display(.title3))
                    if !isCorrect {
                        Text(question.answer).font(.subheadline.weight(.semibold))
                        if let noteText = question.note { Text(noteText).font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                .frame(minHeight: 52)
            }
            Button("Continuar") { showNext() }
                .buttonStyle(PillButtonStyle(color: isCorrect ? .positive : .negative))
                .keyboardShortcut(.defaultAction)
        }
        .padding(22)
        .card(32)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
        .frame(maxWidth: 640)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var result: some View {
        VStack(spacing: 12) {
            Spacer()
            SunMascot(mood: .happy, halo: [color, .gold, color], isAnimated: true)
                .frame(maxWidth: 260, maxHeight: 260)
                .padding(.bottom, 20)
            Text(step.isReview ? "¡Línea completa!" : "¡Llegaste!").font(.display(.largeTitle))
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(step.isReview ? route?.name ?? "" : step.name).font(.headline).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 0) {
                stat("+\(xp)", "XP")
                stat("\(lesson.t - lesson.m)/\(lesson.t)", "a la primera")
                stat("\(store.progress.currentStreak())", store.progress.currentStreak() == 1 ? "día de racha" : "días de racha")
            }
            .padding(.top, 24)
            Spacer()
            Button("Continuar") { dismiss() }
                .buttonStyle(PillButtonStyle(color: color))
                .keyboardShortcut(.defaultAction)
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: 560)
    }

    private func stat(_ value: String, _ name: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.display(.title2)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(name).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func recordAnswer(_ option: String) {
        guard selectedAnswer == nil, let question = quizItem?.question else { return }
        let isCorrect = option == question.answer
        let xpBefore = store.progress.xp
        lesson.recordAnswer(isCorrect: isCorrect)
        store.recordAnswer(question.n, isCorrect: isCorrect, in: step, resulting: lesson)
        xp += store.progress.xp - xpBefore
        withAnimation(.snappy) { selectedAnswer = option }
    }

    private func showNext() {
        selectedAnswer = nil
        isShowingRetry = lesson.isRetrying
        quizItem = lesson.currentQuestion.flatMap { QuestionBank.question($0) }.map { QuizItem($0) }
    }
}
