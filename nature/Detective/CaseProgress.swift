import Foundation

/// State of a game in progress. Stored as JSON in `CaseSave`.
/// New fields must be optional: old saves don't have them.
nonisolated struct CaseProgress: Codable, Equatable, Sendable {
    static let visitHours = 2
    static let searchHours = 1
    static let sleepHours = 8

    /// Hours since Monday at midnight.
    private(set) var hour = 9
    private(set) var city: String
    /// Position in `stops` of the last city where the thief's trail was found.
    private(set) var stop = 0
    /// Places visited in the current city.
    private(set) var visited: [String] = []
    /// Cities travelled through, in order.
    private(set) var trail: [String]
    /// In the order they were found.
    private(set) var clues: [String] = []
    /// Suspect id of the arrest warrant.
    private(set) var warrant: String?
    /// Stops where the player already went to the wrong city.
    private(set) var missedStops: [Int] = []
    /// The player reached the thief's hideout and the case is over. Optional: older saves don't have it.
    private(set) var foundHideout: Bool?
    /// Version told by each varying testimony, by `DetectiveCase.versionKey`. nil in older saves: the first one.
    private(set) var versions: [String: Int]?
    /// Times the case was solved, carried over to new games. nil in older saves.
    private var solved: Int?

    /// Older saves don't count: a finished arrest is at least one.
    func timesSolved(in detectiveCase: DetectiveCase) -> Int {
        max(solved ?? 0, ending(in: detectiveCase) == .arrest ? 1 : 0)
    }

    enum Ending: Sendable { case arrest, noWarrant, wrongWarrant }

    init(_ detectiveCase: DetectiveCase, versions: [String: Int] = [:], solvedCount: Int = 0) {
        city = detectiveCase.stops.first?.city ?? ""
        trail = [city]
        self.versions = versions.isEmpty ? nil : versions
        solved = solvedCount == 0 ? nil : solvedCount
    }

    var isFinished: Bool { foundHideout == true }
    func isOutOfTime(in detectiveCase: DetectiveCase) -> Bool { !isFinished && hour >= detectiveCase.deadline }

    func ending(in detectiveCase: DetectiveCase) -> Ending? {
        guard isFinished else { return nil }
        guard let warrant else { return .noWarrant }
        return warrant == detectiveCase.culprit ? .arrest : .wrongWarrant
    }

    /// The last stop, where the thief hides.
    func isAtHideoutCity(in detectiveCase: DetectiveCase) -> Bool {
        isOnTrail(in: detectiveCase) && detectiveCase.stops[stop].hideout != nil
    }

    /// A lie about where the thief went shows up once the player moves on; a lie about the thief, at the end.
    func isExposed(_ clue: DetectiveCase.Clue, in detectiveCase: DetectiveCase) -> Bool {
        guard clue.isLie, let index = detectiveCase.stop(ofClue: clue.id) else { return false }
        return isFinished || (clue.kind != .suspect && (stop > index || missedStops.contains(index)))
    }
    func isOnTrail(in detectiveCase: DetectiveCase) -> Bool {
        detectiveCase.stops.indices.contains(stop) && detectiveCase.stops[stop].city == city
    }

    /// Cities the player can fly to: from a wrong one it's also possible to go back.
    func destinations(in detectiveCase: DetectiveCase) -> [String] {
        guard detectiveCase.stops.indices.contains(stop) else { return [] }
        let current = detectiveCase.stops[stop]
        return ((isOnTrail(in: detectiveCase) ? [] : [current.city]) + current.destinations).filter { $0 != city }
    }

    /// What a witness knows, or nil if the thief was never there.
    func testimony(at place: String, in detectiveCase: DetectiveCase) -> DetectiveCase.Testimony? {
        guard isOnTrail(in: detectiveCase) else { return nil }
        let version = versions?[DetectiveCase.versionKey(stop: stop, place: place)] ?? 0
        return detectiveCase.stops[stop].testimonies.first { $0.place == place }?.option(version)
    }

    /// Returns true if night fell. Going back to a place costs nothing; finding the hideout ends the case.
    mutating func visit(_ place: String, in detectiveCase: DetectiveCase) -> Bool {
        if isAtHideoutCity(in: detectiveCase), detectiveCase.stops[stop].hideout == place {
            foundHideout = true
            if ending(in: detectiveCase) == .arrest { solved = (solved ?? 0) + 1 }
            if !visited.contains(place) { visited.append(place) }
            return false
        }
        testimony(at: place, in: detectiveCase)?.clues.map(\.id).forEach { if !clues.contains($0) { clues.append($0) } }
        guard !visited.contains(place) else { return false }
        visited.append(place)
        return spend(Self.visitHours)
    }

    /// Returns true if night fell.
    mutating func travel(to destination: String, hours: Int, in detectiveCase: DetectiveCase) -> Bool {
        if destination == detectiveCase.nextCity(after: stop) {
            stop += 1
        } else if destination != detectiveCase.stops[stop].city, !missedStops.contains(stop) {
            missedStops.append(stop)
        }
        city = destination
        trail.append(destination)
        visited = []
        return spend(hours)
    }

    /// Issues the warrant if only one suspect is left. Returns true if night fell.
    mutating func search(_ matches: [Suspect]) -> Bool {
        if matches.count == 1 { warrant = matches[0].id }
        return spend(Self.searchHours)
    }

    private mutating func spend(_ hours: Int) -> Bool {
        hour += hours
        let isNight = hour % 24 >= 23 || hour % 24 < 6
        if isNight { hour += Self.sleepHours }
        return isNight
    }
}

/// Text for a moment of the week: "Lunes, 9 horas".
nonisolated enum CaseClock {
    private static let days = ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"]
    static func day(_ hour: Int) -> String { days[hour / 24 % 7] }
    static func text(_ hour: Int) -> String { "\(day(hour)), \(hour % 24) horas" }
}
