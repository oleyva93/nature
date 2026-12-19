import SwiftUI

struct ReelsView: View {
    @Environment(ProgressStore.self) private var store
    @Binding var topic: Topic?
    @State private var loadedTopic: Topic?
    @State private var quizItems: [QuizItem] = []
    @State private var currentID: Int?
    @State private var answers: [Int: String] = [:]
    @FocusState private var isFocused: Bool

    private var quizItem: QuizItem? { quizItems.first { $0.id == currentID } ?? quizItems.first }

    var body: some View {
        ZStack(alignment: .top) {
            (quizItem?.question.topic.color ?? .night)
                .overlay(alignment: .bottomTrailing) {
                    Waves(color: .black.opacity(0.1), lineCount: 8, thickness: 14)
                        .frame(width: 460, height: 460)
                        .offset(x: 170, y: 150)
                }
                .clipped()
                .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.4), value: quizItem?.question.topic)

            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(quizItems) { r in
                        Reel(quizItem: r, selectedAnswer: answers[r.id]) { recordAnswer(r, $0) }
                        .containerRelativeFrame([.horizontal, .vertical])
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $currentID)
            .scrollIndicators(.hidden)

            topicFilters
        }
        .environment(\.colorScheme, .dark)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(.downArrow) { moveSelection(1) }
        .onKeyPress(.upArrow) { moveSelection(-1) }
        .onKeyPress(characters: CharacterSet(charactersIn: "1234")) { key in
            guard let quizItem, let number = Int(key.characters),
                  quizItem.options.indices.contains(number - 1)
            else { return .ignored }
            recordAnswer(quizItem, quizItem.options[number - 1])
            return .handled
        }
        .onAppear {
            if quizItems.isEmpty || loadedTopic != topic { loadQuestions() }
            isFocused = true
        }
        .onChange(of: topic) { if loadedTopic != topic { loadQuestions() } }
        .sensoryFeedback(.selection, trigger: currentID)
    }

    private var topicFilters: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    chip("Todo", nil)
                    ForEach(Topic.allCases) { chip($0.name, $0) }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(Self.chipID(topic), anchor: .center) }
            .onChange(of: topic) {
                withAnimation { proxy.scrollTo(Self.chipID(topic), anchor: .center) }
            }
        }
    }

    private static func chipID(_ topic: Topic?) -> String { topic?.rawValue ?? "all" }

    private func chip(_ name: String, _ value: Topic?) -> some View {
        Button {
            topic = value
            loadQuestions()
        } label: {
            Text(name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(topic == value ? Color.night : .white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(topic == value ? Color.white : .black.opacity(0.16), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(topic == value ? .isSelected : [])
        .id(Self.chipID(value))
    }

    private func loadQuestions() {
        quizItems = store.questionsToStudy(topic).map { QuizItem($0) }
        loadedTopic = topic
        answers = [:]
        currentID = quizItems.first?.id
    }

    private func moveSelection(_ delta: Int) -> KeyPress.Result {
        guard let i = quizItems.firstIndex(where: { $0.id == quizItem?.id }),
              quizItems.indices.contains(i + delta)
        else { return .ignored }
        withAnimation { currentID = quizItems[i + delta].id }
        return .handled
    }

    private func recordAnswer(_ r: QuizItem, _ option: String) {
        guard answers[r.id] == nil else { return }
        let isCorrect = option == r.question.answer
        withAnimation(.snappy) { answers[r.id] = option }
        store.recordAnswer(r.question, isCorrect: isCorrect)
        // After a wrong answer, stays on the question so the correct one can be read.
        guard isCorrect else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(800))
            if quizItem?.id == r.id { _ = moveSelection(1) }
        }
    }
}

private struct Reel: View {
    let quizItem: QuizItem
    let selectedAnswer: String?
    let onSelect: (String) -> Void

    private var question: Question { quizItem.question }

    var body: some View {
        // Each reel fills one screen: long texts use a smaller font instead of being cut off.
        ViewThatFits(in: .vertical) {
            layout(title: .title2, option: .body, spacing: 12)
            layout(title: .headline, option: .subheadline, spacing: 10)
            layout(title: .subheadline, option: .footnote, spacing: 7)
            layout(title: .caption, option: .caption, spacing: 5)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: 620, maxHeight: .infinity)
        .padding(.horizontal, 20)
        .padding(.top, 56)
        .padding(.bottom, 12)
        .sensoryFeedback(trigger: selectedAnswer) { _, newValue in
            guard let newValue else { return nil }
            return newValue == question.answer ? .success : .error
        }
    }

    private func layout(title: Font.TextStyle, option: Font.TextStyle, spacing: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            Label(question.topic.name, systemImage: question.topic.symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
            Text(question.prompt)
                .font(.display(title))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, spacing)
            ForEach(quizItem.options, id: \.self) { optionButton($0, style: option, spacing: spacing) }
            feedback
        }
    }

    private func optionButton(_ option: String, style: Font.TextStyle, spacing: CGFloat) -> some View {
        let isCorrectOption = selectedAnswer != nil && option == question.answer
        let isWrongOption = option == selectedAnswer && !isCorrectOption
        return Button { onSelect(option) } label: {
            HStack(spacing: 10) {
                Text(option)
                    .font(.system(style, weight: .semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if isCorrectOption {
                    Image(systemName: "checkmark.circle.fill").accessibilityLabel("Correcta")
                } else if isWrongOption {
                    Image(systemName: "xmark.circle.fill").accessibilityLabel("Incorrecta")
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, spacing + 4)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(isCorrectOption ? question.topic.color : .white)
            .background(
                isCorrectOption ? .white : isWrongOption ? .black.opacity(0.45) : .black.opacity(0.16),
                in: .rect(cornerRadius: 26)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(selectedAnswer == nil || isCorrectOption || isWrongOption ? 1 : 0.5)
        .allowsHitTesting(selectedAnswer == nil)
    }

    @ViewBuilder private var feedback: some View {
        if let selectedAnswer {
            let isCorrect = selectedAnswer == question.answer
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 10) {
                    SunMascot(mood: isCorrect ? .happy : .sad).frame(width: 40, height: 40)
                    Text(isCorrect ? "¡Eso!" : "Casi. La correcta está en blanco.").font(.headline)
                }
                if !isCorrect {
                    if let noteText = question.note { Text(noteText).font(.caption) }
                    Label("Desliza para la siguiente", systemImage: "chevron.up").font(.caption)
                }
            }
            .padding(.top, 4)
        }
    }
}
