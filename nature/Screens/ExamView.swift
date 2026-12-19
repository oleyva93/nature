import SwiftUI

struct ExamView: View {
    @Environment(ProgressStore.self) private var store
    @State private var quizItems: [QuizItem] = []
    @State private var answers: [Int: String] = [:]
    @State private var index = 0
    @State private var isFinished = false
    @State private var isConfirmingExit = false

    private var correctCount: Int { quizItems.count { answers[$0.id] == $0.question.answer } }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if quizItems.isEmpty { cover } else if isFinished { result } else { question }
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Examen")
            .toolbar {
                if !quizItems.isEmpty, !isFinished {
                    Button("Salir") { isConfirmingExit = true }
                }
            }
            .confirmationDialog("¿Salir del examen? No se guardará.", isPresented: $isConfirmingExit) {
                Button("Salir", role: .destructive) {
                    quizItems = []
                }
            }
        }
    }

    private var cover: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(Exam.total) preguntas,\n\(Exam.passingScore) para aprobar").font(.display(.title2))
                Text("Salen al azar y ves las respuestas al final.").font(.subheadline)
                    .frame(maxWidth: 170, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Empezar", action: start)
                    .buttonStyle(PillButtonStyle(color: .white, textColor: .mexicanPink))
                    .padding(.top, 48)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .background {
                Color.mexicanPink.overlay(alignment: .trailing) {
                    SunMascot(halo: [.white.opacity(0.28), .white.opacity(0.2), .white.opacity(0.12)], isAnimated: true)
                        .frame(width: 250, height: 250).offset(x: 70, y: 4)
                }
            }
            .clipShape(.rect(cornerRadius: 32))
            if !store.progress.recentScores.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Tus últimos exámenes").font(.headline)
                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(Array(store.progress.recentScores.enumerated()), id: \.offset) { _, score in
                            VStack(spacing: 4) {
                                Text("\(score)").font(.caption2)
                                Capsule()
                                    .fill(score >= Exam.passingScore ? Color.positive : .outline)
                                    .frame(width: 12, height: 12 + CGFloat(score) * 6)
                            }
                            .accessibilityElement()
                            .accessibilityLabel("\(score) de \(Exam.total)")
                        }
                    }
                    Text("Aprobados en total: \(store.progress.passedCount)")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)
                ExamHistory()
            }
        }
        .padding(.top, 24)
    }

    private var question: some View {
        let quizItem = quizItems[index]
        return VStack(alignment: .leading, spacing: 20) {
            ProgressLine(value: Double(index) / Double(quizItems.count), color: .mexicanPink)
            Text("\(index + 1) de \(quizItems.count)")
                .font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
            QuizOptionsView(
                quizItem: quizItem, selectedAnswer: answers[quizItem.id], revealsAnswer: false
            ) { answers[quizItem.id] = $0 }
            Button(index + 1 == quizItems.count ? "Terminar" : "Siguiente", action: advance)
            .buttonStyle(PillButtonStyle())
            .keyboardShortcut(.defaultAction)
            .disabled(answers[quizItem.id] == nil)
        }
    }

    private var result: some View {
        let hasPassed = correctCount >= Exam.passingScore
        return VStack(spacing: 16) {
            SunMascot(
                mood: hasPassed ? .happy : .sad,
                halo: hasPassed ? [.mexicanPink, .gold, .mexicanPink] : [.outline], isAnimated: true
            )
            .frame(width: 200, height: 200)
            Text(hasPassed ? "¡Aprobaste!" : "Aún no").font(.display(.title))
            Text("\(correctCount) de \(quizItems.count) aciertos").font(.headline).foregroundStyle(.secondary)
            Button("Volver") { quizItems = [] }.buttonStyle(PillButtonStyle())
            ForEach(quizItems) { r in
                AnswerReview(examAnswer: .init(question: r.question, selectedAnswer: answers[r.id] ?? ""))
            }
        }
    }

    private func start() {
        quizItems = QuestionBank.all.shuffled().prefix(Exam.total).map { QuizItem($0) }
        answers = [:]
        index = 0
        isFinished = false
    }

    private func advance() {
        if index + 1 < quizItems.count {
            index += 1
            return
        }
        for r in quizItems { store.recordAnswer(r.question, isCorrect: answers[r.id] == r.question.answer) }
        store.finishExam(quizItems.map { Exam.answerCode($0.question, selectedAnswer: answers[$0.id] ?? "") })
        isFinished = true
    }
}
