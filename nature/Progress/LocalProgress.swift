import Foundation
import SwiftData

/// SwiftData names the stored entity after the class, so renaming `ProgresoLocal` would orphan saved progress.
/// Use this alias everywhere else.
typealias LocalProgress = ProgresoLocal

/// Local copy per user: allows studying offline and syncing later.
@Model
final class ProgresoLocal {
    @Attribute(.unique, originalName: "usuario") var userID: String
    @Attribute(originalName: "datos") var payload: Data
    @Attribute(originalName: "pendiente") var hasPendingChanges: Bool
    /// `updatedAt` of the last Clerk version this device saw.
    var base: Double

    init(userID: String, payload: Data, hasPendingChanges: Bool = false, base: Double = 0) {
        self.userID = userID
        self.payload = payload
        self.hasPendingChanges = hasPendingChanges
        self.base = base
    }
}
