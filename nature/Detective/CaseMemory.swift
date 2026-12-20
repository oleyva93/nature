import Foundation
import SwiftData

/// What the player remembers of one fact, scheduled with FSRS-6 and its default parameters.
/// Stored as JSON in `FactMemory`: new fields must be optional.
nonisolated struct MemoryCard: Codable, Equatable, Sendable {
    enum Rating: Int, Sendable { case again = 1, hard, good, easy }

    /// Days until the chance of remembering drops to 90 %.
    private(set) var stability: Double
    /// From 1 (easy) to 10 (hard).
    private(set) var difficulty: Double
    private(set) var lastReview: Date
    private(set) var reviews: Int
    private(set) var lapses: Int

    /// First time the player is tested on the fact.
    init(_ rating: Rating, at date: Date) {
        stability = FSRS.initialStability(rating)
        difficulty = FSRS.initialDifficulty(rating)
        lastReview = date
        reviews = 1
        lapses = rating == .again ? 1 : 0
    }

    /// Chance of remembering it at that moment.
    func retrievability(at date: Date) -> Double {
        FSRS.retrievability(days: max(0, date.timeIntervalSince(lastReview)) / 86_400, stability: stability)
    }

    /// When it should be reviewed.
    var due: Date { lastReview.addingTimeInterval(FSRS.interval(stability) * 86_400) }
    func isDue(at date: Date) -> Bool { date >= due }

    func reviewed(_ rating: Rating, at date: Date) -> MemoryCard {
        var card = self
        let days = max(0, date.timeIntervalSince(lastReview)) / 86_400
        let r = retrievability(at: date)
        card.stability = if days < 1 {
            FSRS.sameDayStability(stability, rating)
        } else if rating == .again {
            FSRS.forgetStability(difficulty, stability, r)
        } else {
            FSRS.recallStability(difficulty, stability, r, rating)
        }
        card.difficulty = FSRS.nextDifficulty(difficulty, rating)
        card.lastReview = date
        card.reviews += 1
        if rating == .again { card.lapses += 1 }
        return card
    }
}

/// Formulas of FSRS-6 (open-spaced-repetition), with its default weights.
nonisolated enum FSRS {
    static let weights: [Double] = [
        0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, 0.001, 1.8722, 0.1666, 0.796,
        1.4835, 0.0614, 0.2629, 1.6483, 0.6014, 1.8729, 0.5425, 0.0912, 0.0658, 0.1542,
    ]
    static let desiredRetention = 0.9
    private static let w = weights
    private static let decay = -w[20]
    private static let factor = pow(0.9, 1 / decay) - 1
    private static let minimumStability = 0.001

    static func retrievability(days: Double, stability: Double) -> Double {
        pow(1 + factor * days / stability, decay)
    }

    /// Days after which the chance of remembering drops to the desired retention.
    static func interval(_ stability: Double) -> Double {
        stability / factor * (pow(desiredRetention, 1 / decay) - 1)
    }

    static func initialStability(_ rating: MemoryCard.Rating) -> Double { max(minimumStability, w[rating.rawValue - 1]) }

    static func initialDifficulty(_ rating: MemoryCard.Rating) -> Double { clamp(rawInitialDifficulty(rating.rawValue)) }

    static func nextDifficulty(_ difficulty: Double, _ rating: MemoryCard.Rating) -> Double {
        let g = Double(rating.rawValue)
        let changed = difficulty + -w[6] * (g - 3) * (10 - difficulty) / 9
        return clamp(w[7] * rawInitialDifficulty(4) + (1 - w[7]) * changed)
    }

    static func recallStability(_ d: Double, _ s: Double, _ r: Double, _ rating: MemoryCard.Rating) -> Double {
        let hardPenalty = rating == .hard ? w[15] : 1
        let easyBonus = rating == .easy ? w[16] : 1
        return max(minimumStability, s * (exp(w[8]) * (11 - d) * pow(s, -w[9]) * (exp(w[10] * (1 - r)) - 1) * hardPenalty * easyBonus + 1))
    }

    static func forgetStability(_ d: Double, _ s: Double, _ r: Double) -> Double {
        let forgotten = w[11] * pow(d, -w[12]) * (pow(s + 1, w[13]) - 1) * exp(w[14] * (1 - r))
        return max(minimumStability, min(s, forgotten))
    }

    /// A second review on the same day barely moves the memory.
    static func sameDayStability(_ s: Double, _ rating: MemoryCard.Rating) -> Double {
        let g = Double(rating.rawValue)
        var increase = exp(w[17] * (g - 3 + w[18])) * pow(s, -w[19])
        if rating.rawValue >= MemoryCard.Rating.good.rawValue { increase = max(1, increase) }
        return max(minimumStability, s * increase)
    }

    private static func rawInitialDifficulty(_ g: Int) -> Double { w[4] - exp(w[5] * Double(g - 1)) + 1 }
    private static func clamp(_ d: Double) -> Double { min(10, max(1, d)) }
}

/// How well the player remembers the facts of a case.
nonisolated struct MemorySummary: Equatable, Sendable {
    /// Facts tested at least once.
    var learned = 0
    /// Of those, the ones to review now.
    var due = 0
    /// Next time one is due, if none is due now.
    var nextDue: Date?

    init(facts: [String], memory: [String: MemoryCard], at date: Date = .now) {
        let cards = facts.compactMap { memory[$0] }
        learned = cards.count
        due = cards.count { $0.isDue(at: date) }
        nextDue = due == 0 ? cards.map(\.due).min() : nil
    }

    /// When to come back, for the player.
    func reviewText(at date: Date = .now) -> String {
        if due > 0 { return due == 1 ? "1 dato por repasar." : "\(due) datos por repasar." }
        guard let nextDue else { return "Juega para guardar datos en tu memoria." }
        let days = Int((nextDue.timeIntervalSince(date) / 86_400).rounded(.up))
        return switch days {
        case ...0: "Próximo repaso: en unas horas."
        case 1: "Próximo repaso: mañana."
        default: "Próximo repaso: en \(days) días."
        }
    }
}

/// Order in which facts should come up: first the ones about to be forgotten, then new ones, then the rest.
nonisolated enum MemoryOrder {
    static func rank(_ fact: String, _ memory: [String: MemoryCard], at date: Date) -> (Int, Double) {
        guard let card = memory[fact] else { return (1, 0) }
        let r = card.retrievability(at: date)
        return (card.isDue(at: date) ? 0 : 2, r)
    }

    static func sorted(_ facts: [String], _ memory: [String: MemoryCard], at date: Date) -> [String] {
        facts.sorted { rank($0, memory, at: date) < rank($1, memory, at: date) }
    }
}

/// Memory of one fact per user. It stays on the device.
@Model
final class FactMemory {
    @Attribute(.unique) var key: String
    var userID: String
    var fact: String
    var payload: Data

    init(userID: String, fact: String, payload: Data) {
        key = Self.key(userID: userID, fact: fact)
        self.userID = userID
        self.fact = fact
        self.payload = payload
    }

    static func key(userID: String, fact: String) -> String { "\(userID)|\(fact)" }
}

extension ProgressStore {
    /// Every fact the player has been tested on, by id.
    func memory() -> [String: MemoryCard] {
        guard let userID else { return [:] }
        let rows = (try? container.mainContext.fetch(FetchDescriptor(predicate: #Predicate<FactMemory> { $0.userID == userID }))) ?? []
        return Dictionary(rows.compactMap { row in
            (try? JSONDecoder().decode(MemoryCard.self, from: row.payload)).map { (row.fact, $0) }
        }, uniquingKeysWith: { first, _ in first })
    }

    func review(_ fact: String, _ rating: MemoryCard.Rating, at date: Date = .now) {
        guard let userID else { return }
        let key = FactMemory.key(userID: userID, fact: fact)
        let row = try? container.mainContext.fetch(FetchDescriptor(predicate: #Predicate<FactMemory> { $0.key == key })).first
        let old = row.flatMap { try? JSONDecoder().decode(MemoryCard.self, from: $0.payload) }
        let card = old?.reviewed(rating, at: date) ?? MemoryCard(rating, at: date)
        guard let payload = try? JSONEncoder().encode(card) else { return }
        if let row {
            row.payload = payload
        } else {
            container.mainContext.insert(FactMemory(userID: userID, fact: fact, payload: payload))
        }
        try? container.mainContext.save()
    }

    func deleteFactMemories() {
        guard let userID else { return }
        try? container.mainContext.delete(model: FactMemory.self, where: #Predicate { $0.userID == userID })
        try? container.mainContext.save()
    }

    /// A fresh game: each varying testimony tells the fact the player most needs to review.
    func newGame(for detectiveCase: DetectiveCase, after old: CaseProgress? = nil) -> CaseProgress {
        CaseProgress(detectiveCase, versions: detectiveCase.versions(for: memory()), solvedCount: old?.timesSolved(in: detectiveCase) ?? 0)
    }
}
