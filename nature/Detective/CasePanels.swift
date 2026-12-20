import SwiftUI

/// Scrolling content of the bottom half.
private struct PanelScroll<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.system(.title3, design: .serif).bold()).accessibilityAddTraits(.isHeader)
                content
            }
            .padding(16)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

private struct OptionRow: View {
    let title: String
    var subtitle: String?
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(Color.caseText.opacity(0.75)) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(detail).font(.subheadline.bold().monospacedDigit()).foregroundStyle(Color.caseAccent)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Color.casePanel, in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

private struct MainButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(title, action: action).buttonStyle(PillButtonStyle(color: .caseAccent, textColor: .caseInk))
    }
}

// MARK: - Story

/// Messages written one by one. It scrolls down by itself unless the player goes up to reread.
struct StoryView: View {
    @Environment(CaseSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// Characters written of the current message.
    @State private var written = 0
    @State private var isAtBottom = true

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(session.messages.prefix(session.revealed + 1).enumerated()), id: \.element.id) { i, message in
                        MessageView(message: message, written: i < session.revealed ? nil : written)
                            .transition(.opacity)
                    }
                    if !session.isWriting, let action = session.finaleAction {
                        MainButton(title: action.title) { withAnimation { session.advance(to: action.step) } }
                            .padding(.top, 4)
                            .transition(.opacity)
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(16)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.visibleRect.maxY >= geometry.contentSize.height - 60
            } action: { _, isAtBottom in
                self.isAtBottom = isAtBottom
            }
            .contentShape(.rect)
            .onTapGesture { session.revealed = session.messages.count }
            .onChange(of: session.revealed) { [isAtBottom] in
                guard isAtBottom else { return }
                // On the next cycle, when the new message already has its size.
                Task { withAnimation { proxy.scrollTo("end", anchor: .bottom) } }
            }
        }
        .task(id: session.messages.first?.id) { await write() }
    }

    private func write() async {
        if reduceMotion || voiceOver { session.revealed = session.messages.count }
        while session.isWriting, !Task.isCancelled {
            let current = session.revealed
            let length = session.messages[current].text.count
            written = 0
            while written < length, session.revealed == current {
                try? await Task.sleep(for: .milliseconds(24))
                if Task.isCancelled { return }
                written += 1
            }
            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled { return }
            if session.revealed == current { withAnimation(.easeOut(duration: 0.2)) { session.revealed += 1 } }
        }
    }
}

private struct MessageView: View {
    let message: CaseMessage
    /// nil when it's complete.
    let written: Int?

    var body: some View {
        Group {
            switch message.kind {
            case .flash:
                VStack(alignment: .leading, spacing: 6) {
                    Text("✱✱✱ FLASH ✱✱✱").font(.headline.monospaced()).foregroundStyle(Color.caseAccent).accessibilityLabel("Flash")
                    text.font(.body.weight(.semibold))
                }
            case .chief:
                speaker("La Jefa Reyes") {
                    Image(systemName: "phone.fill").font(.title3).foregroundStyle(Color.caseInk)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.caseAccent)
                }
            case .narrator:
                text.italic().foregroundStyle(Color.caseText.opacity(0.85))
            case .witness(let name, let look):
                speaker(name) { Portrait(look: look) }
            case .clue(let clue):
                ClueRow(clue: clue, isNew: true).opacity(written == 0 ? 0 : 1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func speaker(_ name: String, @ViewBuilder portrait: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 12) {
            portrait().frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.subheadline.bold()).foregroundStyle(Color.caseAccent)
                text
            }
        }
    }

    /// The unwritten part takes its space from the start, so lines don't jump.
    private var text: some View {
        var content = AttributedString(message.text)
        if let written {
            let start = content.index(content.startIndex, offsetByCharacters: min(written, message.text.count))
            content[start...].foregroundColor = .clear
        }
        return Text(content).font(.body).lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Places

struct PlacesView: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        PanelScroll(title: "¿Dónde investigas?") {
            ForEach(session.city?.places ?? []) { place in
                let wasVisited = session.progress.visited.contains(place.id)
                OptionRow(title: place.name, subtitle: place.witness, detail: wasVisited ? "Visitado" : "\(CaseProgress.visitHours) h") {
                    withAnimation { session.visit(place) }
                }
            }
        }
    }
}

// MARK: - Travel

struct TravelView: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        PanelScroll(title: "¿A dónde viajas?") {
            if session.destinations.isEmpty {
                Text("Tizne no se mueve de aquí: el ladrón está en esta ciudad. Investiga para encontrar su escondite.")
                    .foregroundStyle(Color.caseText.opacity(0.85))
            }
            ForEach(session.destinations) { city in
                OptionRow(title: city.name, subtitle: city.state, detail: "\(session.city?.travelHours(to: city) ?? 0) h") {
                    withAnimation { session.travel(to: city) }
                }
            }
        }
    }
}

// MARK: - Computer

/// Files of the gang: the ones discarded by the last search fade.
struct SuspectBoard: View {
    @Environment(CaseSession.self) private var session
    @State private var opened: Suspect?

    var body: some View {
        GeometryReader { geo in
            let size = CGSize(width: max(0, (geo.size.width - 48) / 3), height: max(0, (geo.size.height - 36) / 2))
            VStack(spacing: 12) {
                row(CaseLibrary.suspects.prefix(3), size)
                row(CaseLibrary.suspects.dropFirst(3), size)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
        }
        .background(Color(hex: 0x241B12))
        .sheet(item: $opened) { suspect in
            SuspectFile(suspect: suspect)
                .presentationDetents([.medium])
        }
    }

    private func row(_ suspects: ArraySlice<Suspect>, _ size: CGSize) -> some View {
        HStack(spacing: 12) {
            ForEach(suspects) { suspect in
                let isPossible = session.matches?.contains { $0.id == suspect.id } ?? true
                Button { opened = suspect } label: {
                    VStack(spacing: 3) {
                        Portrait(look: suspect.look).clipShape(.rect(cornerRadius: 6))
                        Text(suspect.name).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Color.caseText)
                    }
                    .frame(width: size.width, height: size.height)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .opacity(isPossible ? 1 : 0.22)
                .accessibilityLabel(suspect.name)
                .accessibilityValue(isPossible ? "" : "Descartado")
                .accessibilityHint("Abre su ficha")
            }
        }
    }
}

private struct SuspectFile: View {
    let suspect: Suspect
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Portrait(look: suspect.look).frame(width: 84, height: 84).clipShape(.rect(cornerRadius: 10))
                    Text(suspect.name).font(.system(.title2, design: .serif).bold())
                    Spacer(minLength: 0)
                }
                Text(suspect.bio)
                ForEach(Trait.allCases) { trait in
                    LabeledContent(trait.name) { Text(suspect[trait]).bold().foregroundStyle(Color.caseInk) }
                }
                Button("Cerrar") { dismiss() }.buttonStyle(PillButtonStyle(color: .caseInk, textColor: .casePaper))
            }
            .padding(22)
        }
        .foregroundStyle(Color.caseInk)
        .environment(\.colorScheme, .light)
        .background(Color.casePaper.ignoresSafeArea())
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 400)
        #endif
    }
}

struct ComputerView: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        PanelScroll(title: "Busca por lo que sabes") {
            LazyVGrid(columns: [GridItem(spacing: 10), GridItem()], spacing: 10) {
                ForEach(Trait.allCases) { traitMenu($0) }
            }
            result
            MainButton(title: "Buscar · \(CaseProgress.searchHours) h") { withAnimation { session.search() } }
                .disabled(session.filter.isEmpty || session.matches != nil)
        }
    }

    private func traitMenu(_ trait: Trait) -> some View {
        let values = Set(CaseLibrary.suspects.map { $0[trait] }).sorted()
        return Menu {
            Button("Sin datos") { session.setFilter(trait, nil) }
            ForEach(values, id: \.self) { value in
                Button(value) { session.setFilter(trait, value) }
            }
        } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(trait.name).font(.subheadline).foregroundStyle(Color.caseText.opacity(0.75))
                    Text(session.filter[trait] ?? "Sin datos").font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(session.filter[trait] == nil ? Color.caseText : .caseAccent)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Color.caseText.opacity(0.75))
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(Color.casePanel, in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(trait.name)
        .accessibilityValue(session.filter[trait] ?? "Sin datos")
    }

    @ViewBuilder
    private var result: some View {
        if let matches = session.matches {
            switch matches.count {
            case 0: Label("Nadie coincide. Revisa tus datos.", systemImage: "xmark.circle.fill").font(.headline)
            case 1: warrantLabel(matches[0])
            default: Label("Quedan \(matches.count) sospechosos. Necesitas otra pista.", systemImage: "person.3.fill").font(.headline)
            }
        } else if let warrant = session.warrant {
            warrantLabel(warrant)
        }
    }

    private func warrantLabel(_ suspect: Suspect) -> some View {
        Label("Orden de arresto contra \(suspect.name)", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(Color.caseAccent)
    }
}

// MARK: - Notebook

struct NotebookView: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        PanelScroll(title: "Cuaderno") {
            if let warrant = session.warrant {
                Label("Orden de arresto: \(warrant.name)", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(Color.caseAccent)
            }
            if session.clues.isEmpty {
                Text("Aún no hay pistas. Investiga un lugar para empezar.").foregroundStyle(Color.caseText.opacity(0.8))
            }
            ForEach(DetectiveCase.Clue.Kind.allCases, id: \.self) { kind in
                let group = session.clues.filter { $0.kind == kind }
                if !group.isEmpty {
                    Text(kind.name).font(.subheadline.bold()).foregroundStyle(Color.caseAccent).padding(.top, 6).accessibilityAddTraits(.isHeader)
                    ForEach(group) { ClueRow(clue: $0, isExposed: session.isExposed($0)) }
                }
            }
        }
    }
}

struct ClueRow: View {
    let clue: DetectiveCase.Clue
    var isNew = false
    /// A lie the player can already tell: it shows the truth.
    var isExposed = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: clue.symbol).font(.title3.bold()).foregroundStyle(Color.caseInk)
                .frame(width: 44, height: 44)
                .background(Color.caseAccent, in: .rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                if isNew { Text("Nueva pista").font(.caption.bold()).foregroundStyle(Color(hex: 0x7A3414)) }
                if isExposed { Text("Era mentira").font(.caption.bold()).foregroundStyle(Color(hex: 0x8E2418)) }
                Text(clue.title).font(.headline).strikethrough(isExposed)
                Text(isExposed ? clue.correction ?? clue.text : clue.text).font(.subheadline)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.caseInk)
        .padding(12)
        .background(Color.casePaper, in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

extension DetectiveCase.Clue.Kind {
    var name: String {
        switch self {
        case .destination: "A dónde va"
        case .suspect: "Cómo es"
        case .trick: "Cómo lo hizo"
        case .fact: "Datos de historia"
        }
    }
}

// MARK: - Endings

struct TimeoutView: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        PanelScroll(title: "Se acabó el tiempo") {
            Text("Son más de las 17 horas del sábado y el rastro se enfrió. Lo que ya aprendiste te hará más rápido la próxima vez.")
            MainButton(title: "Empezar de nuevo") { withAnimation { session.restart() } }.padding(.top, 8)
        }
    }
}

/// The thief explains nothing until the player guesses how it was done.
struct RiddleView: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        let riddle = session.detectiveCase.finale.riddle
        PanelScroll(title: "¿Cómo lo hizo?") {
            Text(riddle.prompt).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            ForEach(session.riddleOptions, id: \.self) { option in
                AnswerButton(option: option, answer: riddle.answer, selected: session.riddleAnswer) {
                    withAnimation(.snappy) { session.answerRiddle(option) }
                }
            }
            if let selected = session.riddleAnswer {
                Text(selected == riddle.answer ? "¡Exacto! \(riddle.explanation)" : "No. \(riddle.explanation)")
                    .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                MainButton(title: "Escuchar su confesión") { withAnimation { session.advance(to: .confession) } }
                    .padding(.top, 4)
            }
        }
    }
}

/// An option that turns green or red once the player answers.
private struct AnswerButton: View {
    let option: String
    let answer: String
    let selected: String?
    let action: () -> Void

    var body: some View {
        let isAnswer = option == answer, isSelected = option == selected
        Button(action: action) {
            HStack(spacing: 10) {
                Text(option).font(.headline).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if selected != nil, isAnswer || isSelected {
                    Image(systemName: isAnswer ? "checkmark" : "xmark").font(.headline.weight(.black))
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(selected != nil && (isAnswer || isSelected) ? Color.white : .caseText)
            .background(fill(isAnswer: isAnswer, isSelected: isSelected), in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(selected == nil)
        .opacity(selected != nil && !isAnswer && !isSelected ? 0.5 : 1)
        .accessibilityValue(selected == nil ? "" : isAnswer ? "Correcta" : isSelected ? "Incorrecta" : "")
    }

    private func fill(isAnswer: Bool, isSelected: Bool) -> Color {
        guard selected != nil else { return .casePanel }
        if isAnswer { return Color(hex: 0x4E7A3A) }
        return isSelected ? Color(hex: 0x8E2418) : .casePanel
    }
}

/// The file is closed: what happened, what the player learned and a quick review.
struct CaseClosedView: View {
    @Environment(CaseSession.self) private var session
    let close: () -> Void

    var body: some View {
        let finale = session.detectiveCase.finale
        let isArrest = session.ending == .arrest
        PanelScroll(title: isArrest ? "¡Caso resuelto!" : "\(session.culprit?.name ?? "El ladrón") escapó") {
            if isArrest, let culprit = session.culprit {
                Label("Arresto: \(culprit.name)", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(Color.caseAccent)
            } else {
                Label(session.warrant == nil ? "No llevabas orden de arresto." : "Tu orden era contra \(session.warrant?.name ?? "").",
                      systemImage: "exclamationmark.triangle.fill").font(.headline)
            }
            ForEach(finale.epilogue, id: \.self) { Text($0).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }
            if isArrest {
                Label(finale.promotion, systemImage: "star.circle.fill").font(.headline).foregroundStyle(Color.caseAccent)
            }
            stats.padding(.vertical, 4)
            memoryRow
            let lies = session.detectiveCase.clues.filter(\.isLie)
            if !lies.isEmpty {
                Text("Lo que era mentira").font(.headline).foregroundStyle(Color.caseAccent).padding(.top, 6)
                ForEach(lies) { ClueRow(clue: $0, isExposed: true) }
            }
            Text("Repaso rápido").font(.headline).foregroundStyle(Color.caseAccent).padding(.top, 6)
            ReviewQuiz(questions: session.reviewQuestions)
            Text(finale.teaser).font(.system(.headline, design: .serif)).padding(.top, 8)
            MainButton(title: "Cerrar el expediente", action: close).padding(.top, 4)
            Button("Jugar de nuevo") { withAnimation { session.restart() } }
                .buttonStyle(.plain).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    private var stats: some View {
        let hours = session.progress.hour - 9
        let lies = session.detectiveCase.clues.filter(\.isLie)
        let avoided = lies.filter { lie in
            guard let stop = session.detectiveCase.stop(ofClue: lie.id) else { return false }
            return lie.kind == .suspect ? session.ending == .arrest : !session.progress.missedStops.contains(stop)
        }
        return HStack(spacing: 8) {
            stat("Tiempo", hours >= 24 ? "\(hours / 24) d \(hours % 24) h" : "\(hours) h")
            stat("Viajes en falso", "\(session.progress.missedStops.count)")
            stat("Mentiras evitadas", "\(avoided.count) de \(lies.count)")
        }
    }

    /// Spaced review: playing again brings back the clues about to be forgotten.
    private var memoryRow: some View {
        let memory = session.memory
        return HStack(spacing: 14) {
            Image(systemName: "brain.head.profile.fill").font(.title2).foregroundStyle(Color.caseAccent)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(memory.learned) de \(session.detectiveCase.facts.count) datos en tu memoria").font(.headline)
                Text(memory.reviewText() + " Al jugar de nuevo saldrán primero las pistas que estás por olvidar.")
                    .font(.subheadline).foregroundStyle(Color.caseText.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.casePanel, in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.bold().monospacedDigit()).foregroundStyle(Color.caseAccent)
            Text(title).font(.caption).multilineTextAlignment(.center).foregroundStyle(Color.caseText.opacity(0.8))
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .padding(.vertical, 6)
        .background(Color.casePanel, in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

/// Questions of the route, one at a time. Each answer counts for the study progress.
private struct ReviewQuiz: View {
    @Environment(CaseSession.self) private var session
    let questions: [Question]
    @State private var index = 0
    @State private var options: [String] = []
    @State private var selected: String?
    @State private var correct = 0

    var body: some View {
        if questions.indices.contains(index) {
            let question = questions[index]
            VStack(alignment: .leading, spacing: 10) {
                Text("Pregunta \(index + 1) de \(questions.count)").font(.caption.bold()).foregroundStyle(Color.caseText.opacity(0.75))
                Text(question.prompt).font(.headline).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                ForEach(options, id: \.self) { option in
                    AnswerButton(option: option, answer: question.answer, selected: selected) {
                        withAnimation(.snappy) { selected = option }
                        if option == question.answer { correct += 1 }
                        session.recordReview(question, isCorrect: option == question.answer)
                    }
                }
                if selected != nil {
                    Button(index + 1 < questions.count ? "Siguiente" : "Terminar el repaso") {
                        withAnimation { index += 1; selected = nil; shuffle() }
                    }
                    .buttonStyle(PillButtonStyle(color: .casePaper, textColor: .caseInk))
                }
            }
            .onAppear { if options.isEmpty { shuffle() } }
        } else {
            Label("Acertaste \(correct) de \(questions.count). Lo que fallaste volverá pronto en tus repasos.", systemImage: "brain.head.profile")
                .font(.headline)
        }
    }

    private func shuffle() {
        guard questions.indices.contains(index) else { return }
        options = ([questions[index].answer] + questions[index].distractors).shuffled()
    }
}
