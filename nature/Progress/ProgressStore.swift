import ClerkKit
import Foundation
import Observation
import SwiftData

@Observable
final class ProgressStore {
    static let shared = ProgressStore()
    // Stored values: never change them.
    static let guestUserID = "invitado"
    private static let metadataKey = "nature"
    private static let lastUserKey = "ultimoUsuario"

    enum SyncState { case local, syncing, synced, error }

    private(set) var progress = StudyProgress()
    private(set) var syncState = SyncState.local
    let container: ModelContainer
    var userID: String? { record?.userID }

    @ObservationIgnored private var record: LocalProgress?
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var isSyncing = false

    private init() {
        do {
            container = try ModelContainer(for: LocalProgress.self, CaseSave.self, FactMemory.self)
        } catch {
            fatalError("Could not open SwiftData: \(error)")
        }
        // A notification action can open the app before Clerk loads.
        if let userID = UserDefaults.standard.string(forKey: Self.lastUserKey) { activate(userID: userID) }
    }

    func activate(userID: String) {
        guard record?.userID != userID else { return }
        syncTask?.cancel()
        let context = container.mainContext
        let descriptor = FetchDescriptor<LocalProgress>(predicate: #Predicate { $0.userID == userID })
        if let existing = try? context.fetch(descriptor).first {
            record = existing
            if let saved = try? JSONDecoder().decode(StudyProgress.self, from: existing.payload) {
                progress = saved
            } else {
                // Damaged local copy: Clerk's version is recovered on the next sync.
                progress = StudyProgress()
                existing.base = 0
                existing.hasPendingChanges = false
            }
        } else {
            let created = LocalProgress(userID: userID, payload: Data())
            context.insert(created)
            record = created
            progress = StudyProgress()
            persist(hasPendingChanges: false)
        }
        syncState = .local
        UserDefaults.standard.set(userID, forKey: Self.lastUserKey)
    }

    func recordAnswer(_ question: Question, isCorrect: Bool) {
        progress.recordAnswer(question.n, isCorrect: isCorrect)
        progressDidChange()
    }

    func recordAnswer(_ n: Int, isCorrect: Bool, in step: Step, resulting: Lesson) {
        progress.recordAnswer(n, isCorrect: isCorrect, in: step, resulting: resulting)
        progressDidChange()
    }

    func finishExam(_ answers: [Int]) {
        progress.finishExam(answers)
        progressDidChange()
    }

    func delete(_ exam: Exam) {
        progress.delete(exam)
        progressDidChange()
    }

    func deleteLegacyScore(_ index: Int) {
        progress.deleteLegacyScore(index)
        progressDidChange()
    }

    /// Erases progress on this device and in Clerk. The account and settings are kept.
    func reset() async {
        progress.reset()
        deleteCaseSaves()
        deleteFactMemories()
        progressDidChange()
        await sync()
        await NotificationScheduler.shared.reschedule(fromScratch: true)
    }

    /// First what is left to learn, then what is mastered; random within each group.
    func questionsToStudy(_ topic: Topic?) -> [Question] {
        let base = QuestionBank.all.filter { topic == nil || $0.topic == topic }.shuffled()
        let priority = [1: 0, 0: 1, 2: 1, 3: 2]
        return (0...2).flatMap { group in base.filter { priority[progress.masteryLevels[$0.n]] == group } }
    }

    private func progressDidChange() {
        persist(hasPendingChanges: true)
        syncTask?.cancel()
        // Groups consecutive answers to avoid calling Clerk for each one.
        syncTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            await sync()
        }
    }

    private func persist(hasPendingChanges: Bool) {
        guard let record, let payload = try? JSONEncoder().encode(progress) else { return }
        record.payload = payload
        record.hasPendingChanges = hasPendingChanges
        StreakActivityManager.update(progress)
        try? container.mainContext.save()
    }

    func sync() async {
        guard ClerkConfig.isConfigured, !isSyncing, let record, let user = Clerk.shared.user,
              user.id == record.userID
        else { return }
        isSyncing = true
        defer { isSyncing = false }
        syncState = .syncing
        do {
            let remote = try Self.decodeProgress(try await user.reload().unsafeMetadata)
            guard self.record === record else { return }
            if let remote, remote.updatedAt != record.base {
                if record.hasPendingChanges {
                    progress = progress.merged(with: remote)
                } else {
                    progress = remote
                }
                record.base = remote.updatedAt
                persist(hasPendingChanges: record.hasPendingChanges)
            }
            // Repeats if the user answered something while sending.
            while record.hasPendingChanges {
                let sent = progress
                try await user.updateMetadata(unsafeMetadata: .object([Self.metadataKey: Self.json(sent)]))
                guard self.record === record else { return }
                record.base = sent.updatedAt
                persist(hasPendingChanges: progress != sent)
            }
            syncState = .synced
        } catch {
            if self.record === record { syncState = .error }
        }
    }

    private static func json(_ progress: StudyProgress) throws -> JSON {
        try JSONDecoder().decode(JSON.self, from: JSONEncoder().encode(progress))
    }

    /// nil if the account has no progress yet. If it has some that can't be read, throws to avoid overwriting it.
    private static func decodeProgress(_ metadata: JSON?) throws -> StudyProgress? {
        guard case let .object(fields)? = metadata, let value = fields[metadataKey] else { return nil }
        return try JSONDecoder().decode(StudyProgress.self, from: JSONEncoder().encode(value))
    }
}
