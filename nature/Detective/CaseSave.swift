import Foundation
import SwiftData

/// A saved game per user and case. It stays on the device.
@Model
final class CaseSave {
    @Attribute(.unique) var key: String
    var userID: String
    var caseID: String
    var payload: Data

    init(userID: String, caseID: String, payload: Data) {
        key = Self.key(userID: userID, caseID: caseID)
        self.userID = userID
        self.caseID = caseID
        self.payload = payload
    }

    static func key(userID: String, caseID: String) -> String { "\(userID)|\(caseID)" }
}

extension ProgressStore {
    /// nil if the case hasn't started, or if its city no longer exists.
    func caseProgress(for detectiveCase: DetectiveCase) -> CaseProgress? {
        guard let save = caseSave(detectiveCase.id),
              let progress = try? JSONDecoder().decode(CaseProgress.self, from: save.payload),
              CaseLibrary.city(progress.city) != nil
        else { return nil }
        return progress
    }

    func save(_ progress: CaseProgress, for detectiveCase: DetectiveCase) {
        guard let userID, let payload = try? JSONEncoder().encode(progress) else { return }
        if let existing = caseSave(detectiveCase.id) {
            existing.payload = payload
        } else {
            container.mainContext.insert(CaseSave(userID: userID, caseID: detectiveCase.id, payload: payload))
        }
        try? container.mainContext.save()
    }

    func deleteCaseSaves() {
        guard let userID else { return }
        try? container.mainContext.delete(model: CaseSave.self, where: #Predicate { $0.userID == userID })
        try? container.mainContext.save()
    }

    private func caseSave(_ caseID: String) -> CaseSave? {
        guard let userID else { return nil }
        let key = CaseSave.key(userID: userID, caseID: caseID)
        return try? container.mainContext.fetch(FetchDescriptor(predicate: #Predicate<CaseSave> { $0.key == key })).first
    }
}
