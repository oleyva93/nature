import Foundation

/// Level of each question (0 new, 1 to review, 2 almost, 3 mastered) in 2 bits.
/// This way the 600+ questions take about 220 characters of Clerk's 8 KB of metadata.
nonisolated struct MasteryLevels: Codable, Equatable, Sendable {
    private(set) var bytes: [UInt8] = []

    init() {}

    init(from decoder: Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        bytes = [UInt8](Data(base64Encoded: text) ?? Data())
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(Data(bytes).base64EncodedString())
    }

    subscript(n: Int) -> Int {
        get {
            let i = n / 4
            guard n >= 0, i < bytes.count else { return 0 }
            return Int(bytes[i] >> UInt8((n % 4) * 2)) & 3
        }
        set {
            guard n >= 0 else { return }
            let i = n / 4
            if i >= bytes.count { bytes += Array(repeating: 0, count: i - bytes.count + 1) }
            let shift = UInt8((n % 4) * 2)
            bytes[i] = (bytes[i] & ~(3 << shift)) | (UInt8(max(0, min(3, newValue))) << shift)
        }
    }

    func merged(with other: MasteryLevels) -> MasteryLevels {
        var r = self
        for n in 0..<(max(bytes.count, other.bytes.count) * 4) { r[n] = max(self[n], other[n]) }
        return r
    }
}

/// A finished exam. Short keys and numbers so it fits in Clerk's metadata.
nonisolated struct Exam: Codable, Equatable, Hashable, Identifiable, Sendable {
    static let total = 10
    static let passingScore = 8

    /// Seconds since 1970; also identifies the exam.
    let f: Int
    /// Per question: `n * 4 + option`, where 0 is the correct one and 1...3 are the wrong ones in bank order.
    let r: [Int]

    var id: Int { f }
    var date: Date { Date(timeIntervalSince1970: Double(f)) }
    var correctCount: Int { r.count { $0 % 4 == 0 } }
    var hasPassed: Bool { correctCount >= Self.passingScore }

    static func answerCode(_ question: Question, selectedAnswer: String) -> Int {
        let wrongIndex = question.distractors.firstIndex(of: selectedAnswer).map { $0 + 1 }
        return question.n * 4 + (selectedAnswer == question.answer ? 0 : wrongIndex ?? 1)
    }

    struct Answer: Identifiable {
        let question: Question
        let selectedAnswer: String
        var id: Int { question.n }
        var isCorrect: Bool { selectedAnswer == question.answer }
    }

    var answers: [Answer] {
        r.compactMap { answerCode in
            guard let p = QuestionBank.question(answerCode / 4) else { return nil }
            let options = [p.answer] + p.distractors
            return Answer(question: p, selectedAnswer: options[answerCode % 4])
        }
    }
}

nonisolated struct StudyProgress: Codable, Equatable, Sendable {
    static let dailyGoal = 20

    /// Keys already stored in Clerk and on devices. Never change the raw values: progress would be lost.
    enum CodingKeys: String, CodingKey {
        case v
        case masteryLevels = "niveles"
        case xp
        case streak = "racha"
        case lastStudyDay = "dia"
        case todayCount = "hoy"
        case legacyScores = "examenes"
        case examHistory = "historial"
        case deletedExams = "borrados"
        case passedCount = "aprobados"
        case completedSteps = "hechos"
        case mistakes = "errores"
        case lesson = "leccion"
        case resetAt = "reinicio"
        case updatedAt = "actualizado"
    }

    var v = 1
    var masteryLevels = MasteryLevels()
    var xp = 0
    var streak = 0
    var lastStudyDay = 0
    var todayCount = 0
    /// Scores only: exams taken before answers were saved.
    var legacyScores: [Int] = []
    /// Last 20 exams with their answers, oldest to newest.
    var examHistory: [Exam] = []
    /// Recently deleted, so another device doesn't bring them back when syncing.
    var deletedExams: [Int] = []
    var passedCount = 0
    /// Completed route steps (`Step.id`).
    var completedSteps: [Int] = []
    /// Questions missed in the routes, pending for each route's general review.
    var mistakes: [Int] = []
    var lesson = Lesson()
    /// When everything was last erased; anything earlier isn't merged when syncing.
    var resetAt: Double = 0
    var updatedAt: Double = 0

    var recentScores: [Int] { (legacyScores + examHistory.map(\.correctCount)).suffix(20) }

    static func dayNumber(_ date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10_000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    /// The day before one formatted as 20261219.
    private static func dayBefore(_ lastStudyDay: Int) -> Int? {
        let c = DateComponents(year: lastStudyDay / 10_000, month: lastStudyDay / 100 % 100, day: lastStudyDay % 100)
        return Calendar.current.date(from: c)
            .flatMap { Calendar.current.date(byAdding: .day, value: -1, to: $0) }
            .map { dayNumber($0) }
    }

    func answeredToday(_ now: Date = .now) -> Int {
        lastStudyDay == Self.dayNumber(now) ? todayCount : 0
    }

    func currentStreak(_ now: Date = .now) -> Int {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now
        return lastStudyDay == Self.dayNumber(now) || lastStudyDay == Self.dayNumber(yesterday) ? streak : 0
    }

    /// Hour when the user is warned that the streak is about to be lost.
    static let riskHour = 20

    /// The next night the streak would be lost: today if training is pending, or tomorrow if already done.
    func streakRisk(
        _ now: Date = .now, calendar: Calendar = .current
    ) -> (streak: Int, startsAt: Date, deadline: Date)? {
        let streak = currentStreak(now)
        let startOfToday = calendar.startOfDay(for: now)
        let daysAhead = lastStudyDay == Self.dayNumber(now, calendar: calendar) ? 1 : 0
        guard streak > 0,
              let night = calendar.date(byAdding: .day, value: daysAhead, to: startOfToday),
              let startsAt = calendar.date(bySettingHour: Self.riskHour, minute: 0, second: 0, of: night),
              let deadline = calendar.date(byAdding: .day, value: 1, to: night)
        else { return nil }
        return (streak, startsAt, deadline)
    }

    mutating func recordAnswer(_ n: Int, isCorrect: Bool, now: Date = .now) {
        let d = Self.dayNumber(now)
        if lastStudyDay != d {
            streak = currentStreak(now) + 1
            lastStudyDay = d
            todayCount = 0
        }
        todayCount += 1
        xp += isCorrect ? 10 : 2
        masteryLevels[n] = isCorrect ? masteryLevels[n] + 1 : 1
        touch(now)
    }

    mutating func finishExam(_ answers: [Int], now: Date = .now) {
        let exam = Exam(f: Int(now.timeIntervalSince1970), r: answers)
        examHistory = Array((examHistory + [exam]).suffix(20))
        if exam.hasPassed { passedCount += 1; xp += 50 }
        touch(now)
    }

    mutating func delete(_ exam: Exam, now: Date = .now) {
        guard let i = examHistory.firstIndex(where: { $0.id == exam.id }) else { return }
        examHistory.remove(at: i)
        deletedExams = Array((deletedExams + [exam.id]).suffix(20))
        if exam.hasPassed { passedCount = max(0, passedCount - 1) }
        touch(now)
    }

    mutating func deleteLegacyScore(_ index: Int, now: Date = .now) {
        guard legacyScores.indices.contains(index) else { return }
        if legacyScores.remove(at: index) >= Exam.passingScore { passedCount = max(0, passedCount - 1) }
        touch(now)
    }

    mutating func reset(now: Date = .now) {
        var fresh = StudyProgress()
        fresh.updatedAt = updatedAt
        fresh.touch(now)
        fresh.resetAt = fresh.updatedAt
        self = fresh
    }

    private mutating func touch(_ now: Date) {
        updatedAt = max(now.timeIntervalSince1970.rounded(), updatedAt + 1)
    }

    /// Merges what was studied on two devices without losing progress from either.
    func merged(with other: StudyProgress) -> StudyProgress {
        if resetAt != other.resetAt {
            // One of them doesn't know about the reset: its progress was already erased.
            var surviving = resetAt > other.resetAt ? self : other
            surviving.updatedAt = max(updatedAt, other.updatedAt) + 1
            return surviving
        }
        var r = updatedAt >= other.updatedAt ? self : other
        r.masteryLevels = masteryLevels.merged(with: other.masteryLevels)
        r.xp = max(xp, other.xp)
        r.passedCount = max(passedCount, other.passedCount)
        r.deletedExams = Array(Set(deletedExams + other.deletedExams).sorted().suffix(20))
        let mergedExams = Dictionary((examHistory + other.examHistory).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        r.examHistory = Array(
            mergedExams.values.filter { !r.deletedExams.contains($0.id) }.sorted { $0.id < $1.id }.suffix(20)
        )
        if lastStudyDay == other.lastStudyDay {
            r.todayCount = max(todayCount, other.todayCount)
            r.streak = max(streak, other.streak)
        } else {
            // The last studied day wins; if the other device studied the day before, the streak continues.
            let (earlier, latest) = lastStudyDay < other.lastStudyDay ? (self, other) : (other, self)
            r.lastStudyDay = latest.lastStudyDay
            r.todayCount = latest.todayCount
            r.streak = latest.streak
            if let dayBefore = Self.dayBefore(latest.lastStudyDay), earlier.lastStudyDay == dayBefore {
                r.streak = max(latest.streak, earlier.streak + 1)
            }
        }
        r.mergeRoutes(self, other)
        r.updatedAt = max(updatedAt, other.updatedAt) + 1
        return r
    }
}

extension StudyProgress {
    /// New fields may be missing from saved data; without this, progress would be lost when updating.
    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        v = try c.decode(Int.self, forKey: .v)
        masteryLevels = try c.decode(MasteryLevels.self, forKey: .masteryLevels)
        xp = try c.decode(Int.self, forKey: .xp)
        streak = try c.decode(Int.self, forKey: .streak)
        lastStudyDay = try c.decode(Int.self, forKey: .lastStudyDay)
        todayCount = try c.decode(Int.self, forKey: .todayCount)
        legacyScores = try c.decode([Int].self, forKey: .legacyScores)
        examHistory = try c.decodeIfPresent([Exam].self, forKey: .examHistory) ?? []
        deletedExams = try c.decodeIfPresent([Int].self, forKey: .deletedExams) ?? []
        passedCount = try c.decode(Int.self, forKey: .passedCount)
        completedSteps = try c.decodeIfPresent([Int].self, forKey: .completedSteps) ?? []
        mistakes = try c.decodeIfPresent([Int].self, forKey: .mistakes) ?? []
        lesson = try c.decodeIfPresent(Lesson.self, forKey: .lesson) ?? Lesson()
        resetAt = try c.decodeIfPresent(Double.self, forKey: .resetAt) ?? 0
        updatedAt = try c.decode(Double.self, forKey: .updatedAt)
    }
}
