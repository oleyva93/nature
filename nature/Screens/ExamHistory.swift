import SwiftUI

struct ExamHistory: View {
    @Environment(ProgressStore.self) private var store
    @State private var pendingDeletion: DeletionTarget?

    private enum DeletionTarget {
        case exam(Exam)
        case legacy(Int)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Exámenes hechos").font(.headline)
            ForEach(store.progress.examHistory.reversed()) { exam in
                HStack(spacing: 0) {
                    NavigationLink { ExamDetailView(exam: exam) } label: {
                        row(correctCount: exam.correctCount, total: exam.r.count, opensDetail: true) {
                            Text(exam.date, format: .dateTime.day().month().year().hour().minute())
                        }
                    }
                    .buttonStyle(.plain)
                    deleteButton(.exam(exam))
                }
                .modifier(RowCard())
            }
            ForEach(Array(store.progress.legacyScores.enumerated().reversed()), id: \.offset) { index, score in
                HStack(spacing: 0) {
                    row(correctCount: score, total: Exam.total, opensDetail: false) {
                        Text("Examen anterior, sin detalle guardado")
                    }
                    deleteButton(.legacy(index))
                }
                .modifier(RowCard())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 12)
        .confirmationDialog(
            "¿Eliminar este examen?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible, presenting: pendingDeletion
        ) { target in
            Button("Eliminar", role: .destructive) {
                withAnimation {
                    switch target {
                    case let .exam(exam): store.delete(exam)
                    case let .legacy(index): store.deleteLegacyScore(index)
                    }
                }
            }
        } message: { _ in
            Text("No se puede deshacer. Tu avance por tema no cambia.")
        }
    }

    private func row(
        correctCount: Int, total: Int, opensDetail: Bool, @ViewBuilder date: () -> some View
    ) -> some View {
        let hasPassed = correctCount >= Exam.passingScore
        return HStack(spacing: 12) {
            Text("\(correctCount)")
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(hasPassed ? Color.positive : .negative, in: .rect(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text(hasPassed ? "Aprobado" : "No aprobado").font(.subheadline.bold())
                Text("\(correctCount) de \(total) aciertos").font(.footnote)
                date().font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if opensDetail {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func deleteButton(_ target: DeletionTarget) -> some View {
        Button { pendingDeletion = target } label: {
            Image(systemName: "trash").foregroundStyle(.red).frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Eliminar examen")
    }

    private struct RowCard: ViewModifier {
        func body(content: Content) -> some View {
            content
                .padding(.leading, 14)
                .padding(.trailing, 6)
                .padding(.vertical, 10)
                .card()
        }
    }
}

struct ExamDetailView: View {
    let exam: Exam
    @Environment(ProgressStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var activeFilter = ResultFilter.all
    @State private var isConfirmingDelete = false

    private enum ResultFilter: Hashable { case all, incorrect, correct }

    private var visibleAnswers: [Exam.Answer] {
        exam.answers.filter { activeFilter == .all || $0.isCorrect == (activeFilter == .correct) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(exam.hasPassed ? "Aprobado" : "No aprobado")
                    .font(.display(.title2))
                    .foregroundStyle(exam.hasPassed ? Color.positive : .negative)
                Text(exam.date, format: .dateTime.day().month(.wide).year().hour().minute())
                    .foregroundStyle(.secondary)
                Picker("Mostrar", selection: $activeFilter) {
                    Text("Todas (\(exam.r.count))").tag(ResultFilter.all)
                    Text("Mal (\(exam.r.count - exam.correctCount))").tag(ResultFilter.incorrect)
                    Text("Bien (\(exam.correctCount))").tag(ResultFilter.correct)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if visibleAnswers.isEmpty {
                    Text(activeFilter == .incorrect ? "No fallaste ninguna." : "No acertaste ninguna.")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 24)
                }
                ForEach(visibleAnswers) { AnswerReview(examAnswer: $0) }
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle("\(exam.correctCount) de \(exam.r.count)")
        .toolbar {
            Button("Eliminar examen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
        }
        .confirmationDialog("¿Eliminar este examen?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                dismiss()
                store.delete(exam)
            }
        } message: {
            Text("No se puede deshacer. Tu avance por tema no cambia.")
        }
    }
}

struct AnswerReview: View {
    let examAnswer: Exam.Answer

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(
                examAnswer.question.prompt,
                systemImage: examAnswer.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
            )
            .font(.subheadline.bold()).foregroundStyle(examAnswer.isCorrect ? Color.positive : .negative)
            if !examAnswer.isCorrect {
                Text("Tu respuesta: \(examAnswer.selectedAnswer)").foregroundStyle(.secondary)
            }
            Text("Correcta: \(examAnswer.question.answer)")
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .card()
        .accessibilityElement(children: .combine)
    }
}
