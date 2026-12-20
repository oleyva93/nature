import Foundation
import Observation

/// A message at the bottom half of the screen.
nonisolated struct CaseMessage: Identifiable, Sendable {
    enum Kind: Sendable {
        case flash, chief, narrator
        case witness(String, Look)
        case clue(DetectiveCase.Clue)
    }

    let id = UUID()
    let kind: Kind
    let text: String
}

/// Drawn scenes of the ending, shown instead of a photo.
enum SceneArt: Equatable {
    case canal, culprit, villain
}

/// Connects a game with its saved state, the messages on screen and the study progress.
@Observable
final class CaseSession {
    enum Panel { case story, places, travel, computer, notebook, riddle, closed }
    /// Moments of the ending, after finding the hideout.
    enum FinaleStep { case capture, riddle, confession, appearance, closed }

    let detectiveCase: DetectiveCase
    private(set) var progress: CaseProgress
    private(set) var messages: [CaseMessage] = []
    /// Messages already written in full.
    var revealed = 0
    /// Place being visited, for its photo.
    private(set) var place: City.Place?
    var panel = Panel.story {
        didSet { if panel != .story { revealed = messages.count } }
    }
    /// What the computer searches by.
    var filter: [Trait: String] = [:]
    /// Suspects found by the last search; nil before searching.
    private(set) var matches: [Suspect]?
    /// Changes when an accomplice crosses the scene: the player is on the right track.
    private(set) var shadowCount = 0
    var shadowsPlayed = 0
    /// nil until the hideout is found. Only `closed` survives closing the game.
    private(set) var finaleStep: FinaleStep?
    let riddleOptions: [String]
    private(set) var riddleAnswer: String?
    /// Chosen when the file closes, so answering doesn't reorder them.
    private(set) var reviewQuestions: [Question] = []
    /// How well the player remembers this case's facts.
    private(set) var memory = MemorySummary(facts: [], memory: [:])

    @ObservationIgnored private let store: ProgressStore

    init(_ detectiveCase: DetectiveCase, store: ProgressStore) {
        self.detectiveCase = detectiveCase
        self.store = store
        let riddle = detectiveCase.finale.riddle
        riddleOptions = ([riddle.answer] + riddle.distractors).shuffled()
        progress = store.caseProgress(for: detectiveCase) ?? store.newGame(for: detectiveCase)
        if progress.isFinished {
            finaleStep = .closed
            panel = .closed
            prepareReview()
        } else {
            showArrival()
        }
    }

    var city: City? { CaseLibrary.city(progress.city) }
    var clues: [DetectiveCase.Clue] { progress.clues.compactMap(detectiveCase.clue) }
    var destinations: [City] { progress.destinations(in: detectiveCase).compactMap(CaseLibrary.city) }
    var warrant: Suspect? { progress.warrant.flatMap(CaseLibrary.suspect) }
    var culprit: Suspect? { CaseLibrary.suspect(detectiveCase.culprit) }
    var ending: CaseProgress.Ending? { progress.ending(in: detectiveCase) }
    var isOutOfTime: Bool { progress.isOutOfTime(in: detectiveCase) }
    var isFinished: Bool { progress.isFinished }
    var isWriting: Bool { revealed < messages.count }
    /// Toolbar and investigation are over once the hideout is found or time runs out.
    var isPlaying: Bool { !isFinished && !isOutOfTime }

    /// Photo of the visited place, or of the first one when arriving. When the case is closed, the head back home.
    var photo: String? {
        if finaleStep == .closed { return detectiveCase.stops.first.flatMap { CaseLibrary.city($0.city)?.places.first?.photo } }
        return (place ?? city?.places.first)?.photo
    }

    var art: SceneArt? {
        switch finaleStep {
        case .capture: .canal
        case .riddle, .confession: .culprit
        case .appearance: .villain
        case .closed, nil: nil
        }
    }

    /// Button at the end of the messages that moves the ending forward.
    var finaleAction: (title: String, step: FinaleStep)? {
        switch finaleStep {
        case .capture: ending == .arrest ? ("¿Cómo lo hizo?", .riddle) : ("Continuar", .appearance)
        case .confession: ("Continuar", .appearance)
        case .appearance: ("Cerrar el expediente", .closed)
        case .riddle, .closed, nil: nil
        }
    }

    func isExposed(_ clue: DetectiveCase.Clue) -> Bool { progress.isExposed(clue, in: detectiveCase) }

    func visit(_ place: City.Place) {
        self.place = place
        let testimony = progress.testimony(at: place.id, in: detectiveCase)
        let isFirstVisit = !progress.visited.contains(place.id)
        let isLost = !progress.isOnTrail(in: detectiveCase)
        let found = testimony?.clues.filter { !progress.clues.contains($0.id) } ?? []
        let nightFell = progress.visit(place.id, in: detectiveCase)
        if progress.isFinished { return advance(to: .capture) }

        var new = (testimony?.lines ?? [place.idle]).map { CaseMessage(kind: .witness(place.witness, place.look), text: $0) }
        new += found.map { CaseMessage(kind: .clue($0), text: $0.text) }
        if isLost, isFirstVisit, progress.visited.count == 1, let hint = detectiveCase.stops[progress.stop].hint {
            new.append(.init(kind: .chief, text: "Aquí nadie ha visto nada: perdimos el rastro. \(hint)"))
        }
        show(new, nightFell: nightFell)
    }

    func travel(to destination: City) {
        guard let city, isPlaying else { return }
        let stop = progress.stop
        let isFirstAttempt = !progress.missedStops.contains(stop)
        let isReturning = destination.id == detectiveCase.stops[stop].city
        let nightFell = progress.travel(to: destination.id, hours: city.travelHours(to: destination), in: detectiveCase)
        if isFirstAttempt, !isReturning {
            let isCorrect = progress.stop > stop
            if let question = detectiveCase.stops[stop].question { recordAnswer(question, isCorrect: isCorrect) }
            // Following a clue to the right city is remembering its fact.
            for clue in clues where clue.kind == .destination && !clue.isLie && detectiveCase.stop(ofClue: clue.id) == stop {
                store.review(clue.id, isCorrect ? .good : .again)
            }
        }
        place = nil
        if progress.stop > stop { shadowCount += 1 }
        showArrival(nightFell: nightFell)
    }

    func search() {
        let found = CaseLibrary.suspects(matching: filter)
        matches = found
        _ = progress.search(found)
        save()
    }

    func setFilter(_ trait: Trait, _ value: String?) {
        filter[trait] = value
        matches = nil
    }

    func advance(to step: FinaleStep) {
        finaleStep = step
        let finale = detectiveCase.finale
        switch step {
        case .capture:
            let outcome = switch ending {
            case .arrest: finale.arrest
            case .wrongWarrant: finale.wrongWarrant
            case .noWarrant, nil: finale.noWarrant
            }
            show(finale.found + outcome)
        case .riddle: panel = .riddle
        case .confession: show(finale.confession)
        case .appearance: show(finale.appearance)
        case .closed:
            prepareReview()
            panel = .closed
        }
    }

    func answerRiddle(_ option: String) {
        guard riddleAnswer == nil else { return }
        riddleAnswer = option
    }

    /// Five questions for the last review: those of the cities the player missed,
    /// then the ones about to be forgotten, new ones and the best remembered.
    private func prepareReview() {
        let known = store.memory()
        let missed = progress.missedStops.compactMap { detectiveCase.stops[$0].question }
        let rest = detectiveCase.questions.filter { !missed.contains($0) }.shuffled()
        let ordered = missed + rest.sorted {
            MemoryOrder.rank(DetectiveCase.questionFact($0), known, at: .now) < MemoryOrder.rank(DetectiveCase.questionFact($1), known, at: .now)
        }
        reviewQuestions = Array(ordered.compactMap { QuestionBank.question($0) }.prefix(5))
        refreshMemory()
    }

    func recordReview(_ question: Question, isCorrect: Bool) {
        store.recordAnswer(question, isCorrect: isCorrect)
        store.review(DetectiveCase.questionFact(question.n), isCorrect ? .good : .again)
        refreshMemory()
    }

    private func refreshMemory() { memory = MemorySummary(facts: detectiveCase.facts, memory: store.memory()) }

    func restart() {
        progress = store.newGame(for: detectiveCase, after: progress)
        place = nil
        filter = [:]
        matches = nil
        finaleStep = nil
        riddleAnswer = nil
        showArrival()
        save()
    }

    private func showArrival(nightFell: Bool = false) {
        var new: [CaseMessage] = if progress.isOnTrail(in: detectiveCase) {
            detectiveCase.stops[progress.stop].arrival.map(message)
        } else {
            [.init(kind: .narrator, text: "Llegas a \(city?.name ?? ""). Todo parece demasiado tranquilo. Tizne olfatea el aire y bosteza.")]
        }
        if progress.isAtHideoutCity(in: detectiveCase) {
            let text = warrant.map { "Llevas orden de arresto contra \($0.name)." }
                ?? "¡Cuidado! Aún no tienes orden de arresto. Sin ella no podrás detener a nadie: consíguela en la computadora."
            new.append(.init(kind: .chief, text: text))
        }
        show(new, nightFell: nightFell)
    }

    private func message(_ line: DetectiveCase.Line) -> CaseMessage {
        let text = line.text
            .replacing("{culprit}", with: culprit?.name ?? "")
            .replacing("{warrant}", with: warrant?.name ?? "")
        let kind: CaseMessage.Kind = switch line.speaker {
        case .flash: .flash
        case .chief: .chief
        case .narrator: .narrator
        case .culprit: .witness(culprit?.name ?? "", culprit?.look ?? detectiveCase.finale.villain.look)
        case .villain: .witness(detectiveCase.finale.villain.name, detectiveCase.finale.villain.look)
        }
        return CaseMessage(kind: kind, text: text)
    }

    private func show(_ lines: [DetectiveCase.Line]) { show(lines.map(message), nightFell: false) }

    private func show(_ new: [CaseMessage], nightFell: Bool) {
        messages = new
        if nightFell {
            messages.append(.init(kind: .narrator, text: "Cae la noche y duermes unas horas. Ya es \(CaseClock.text(progress.hour).lowercased())."))
        }
        revealed = 0
        panel = .story
        save()
    }

    private func save() { store.save(progress, for: detectiveCase) }

    /// Counts as studying the question: it moves its level, the XP and the streak.
    private func recordAnswer(_ number: Int, isCorrect: Bool) {
        guard let question = QuestionBank.question(number) else { return }
        store.recordAnswer(question, isCorrect: isCorrect)
    }
}
