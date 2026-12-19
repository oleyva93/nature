import SwiftUI

struct QuizItem: Identifiable {
    let question: Question
    let options: [String]
    var id: Int { question.n }

    init(_ question: Question) {
        self.question = question
        options = ([question.answer] + question.distractors).shuffled()
    }
}

struct QuizOptionsView: View {
    let quizItem: QuizItem
    let selectedAnswer: String?
    /// The exam doesn't reveal the correct answer until the end.
    let revealsAnswer: Bool
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(quizItem.question.prompt)
                .font(.display(.title3))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 18)
            ForEach(quizItem.options, id: \.self) { option in
                let mark = mark(option)
                Button { onSelect(option) } label: {
                    HStack(spacing: 12) {
                        Text(option).fontWeight(.semibold).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        if let icon = mark.icon {
                            Image(systemName: icon).fontWeight(.black).transition(.scale(scale: 0.3).combined(with: .opacity))
                        }
                    }
                    .foregroundStyle(mark.fill == nil ? Color.primary : .white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 17)
                    .frame(maxWidth: .infinity)
                    .background(mark.fill ?? .surface, in: .rect(cornerRadius: 26))
                    .contentShape(.rect(cornerRadius: 26))
                }
                .buttonStyle(.plain)
                .opacity(mark.isDimmed ? 0.45 : 1)
            }
        }
        .animation(.snappy, value: selectedAnswer)
    }

    private func mark(_ option: String) -> (fill: Color?, icon: String?, isDimmed: Bool) {
        guard let selectedAnswer else { return (nil, nil, false) }
        guard revealsAnswer else { return option == selectedAnswer ? (quizItem.question.topic.color, "checkmark", false) : (nil, nil, false) }
        if option == quizItem.question.answer { return (.positive, "checkmark", false) }
        return option == selectedAnswer ? (.negative, "xmark", false) : (nil, nil, true)
    }
}
