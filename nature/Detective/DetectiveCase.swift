import Foundation

/// A case read from a bundled JSON file. Ids are stored in saved games: never rename or reuse them.
nonisolated struct DetectiveCase: Decodable, Identifiable, Sendable {
    let id: String
    let title: String
    let tagline: String
    let disclaimer: String
    let topic: Topic
    /// Suspect id of the thief.
    let culprit: String
    /// Hours since Monday at midnight.
    let deadline: Int
    /// Cities the thief went through, in order. Saved games store the position: add new ones at the end.
    /// The last one hides the thief.
    let stops: [Stop]
    let finale: Finale
    /// More questions of the bank for the review at the end, besides the stops' ones.
    let review: [Int]?

    /// Where the thief went after a stop.
    func nextCity(after stop: Int) -> String? {
        stops.indices.contains(stop + 1) ? stops[stop + 1].city : nil
    }

    /// In every version of every testimony.
    var clues: [Clue] {
        var seen = Set<String>()
        return stops.flatMap(\.testimonies).flatMap(\.options).flatMap(\.clues).filter { seen.insert($0.id).inserted }
    }
    func clue(_ id: String) -> Clue? { clues.first { $0.id == id } }
    /// Position of the stop where a clue is found.
    func stop(ofClue id: String) -> Int? {
        stops.firstIndex { $0.testimonies.flatMap(\.options).contains { $0.clues.contains { $0.id == id } } }
    }

    /// Questions of the bank this case reviews.
    var questions: [Int] {
        var seen = Set<Int>()
        return (stops.compactMap(\.question) + (review ?? [])).filter { seen.insert($0).inserted }
    }

    /// Everything the player can be tested on: true clues that point to the next city, and the questions.
    var facts: [String] {
        clues.filter { $0.kind == .destination && !$0.isLie }.map(\.id) + questions.map(Self.questionFact)
    }

    static func questionFact(_ number: Int) -> String { "question-\(number)" }

    /// Key of a varying testimony in `CaseProgress.versions`.
    static func versionKey(stop: Int, place: String) -> String { "\(stop).\(place)" }

    /// Version of each varying testimony for a new game: the fact about to be forgotten first,
    /// then a new one, then the best remembered. Ties are broken at random.
    func versions(for memory: [String: MemoryCard], at date: Date = .now) -> [String: Int] {
        var chosen: [String: Int] = [:]
        for (index, stop) in stops.enumerated() {
            for testimony in stop.testimonies where testimony.versions?.isEmpty == false {
                let ranked = testimony.options.indices.shuffled().min { a, b in
                    let rankA = testimony.options[a].fact.map { MemoryOrder.rank($0, memory, at: date) } ?? (3, 0)
                    let rankB = testimony.options[b].fact.map { MemoryOrder.rank($0, memory, at: date) } ?? (3, 0)
                    return rankA < rankB
                }
                chosen[Self.versionKey(stop: index, place: testimony.place)] = ranked ?? 0
            }
        }
        return chosen
    }

    nonisolated struct Stop: Decodable, Sendable {
        let city: String
        let arrival: [Line]
        let testimonies: [Testimony]
        /// Empty in the last stop.
        let destinations: [String]
        /// What the chief says when the player goes to the wrong city.
        let hint: String?
        /// Question of the bank that choosing the right city answers.
        let question: Int?
        /// Only in the last stop: place where the thief hides.
        let hideout: String?
    }

    nonisolated struct Line: Decodable, Sendable {
        enum Speaker: String, Decodable, Sendable { case flash, chief, narrator, culprit, villain }
        let speaker: Speaker
        /// `{culprit}` and `{warrant}` are replaced by names.
        let text: String
    }

    /// From finding the hideout to closing the file.
    nonisolated struct Finale: Decodable, Sendable {
        let villain: Character
        let found: [Line]
        let arrest: [Line]
        let noWarrant: [Line]
        let wrongWarrant: [Line]
        /// Asked before the thief confesses.
        let riddle: Riddle
        let confession: [Line]
        /// The villain shows up and escapes.
        let appearance: [Line]
        let epilogue: [String]
        let promotion: String
        let teaser: String
    }

    nonisolated struct Character: Decodable, Sendable {
        let name: String
        let look: Look
    }

    nonisolated struct Riddle: Decodable, Sendable {
        let prompt: String
        let answer: String
        let distractors: [String]
        let explanation: String
    }

    nonisolated struct Testimony: Decodable, Sendable {
        let place: String
        let lines: [String]
        let clues: [Clue]
        /// Other ways to tell the same lead, each with its own fact. Saved games store the position: add new ones at the end.
        let versions: [Version]?

        /// The testimony as written first, then its versions.
        var options: [Testimony] {
            [self] + (versions ?? []).map { Testimony(place: place, lines: $0.lines, clues: $0.clues, versions: nil) }
        }

        func option(_ index: Int) -> Testimony { options.indices.contains(index) ? options[index] : self }

        /// What this version teaches: its true clue about the next city.
        var fact: String? { clues.first { $0.kind == .destination && !$0.isLie }?.id }
    }

    nonisolated struct Version: Decodable, Sendable {
        let lines: [String]
        let clues: [Clue]
    }

    nonisolated struct Clue: Decodable, Identifiable, Sendable {
        enum Kind: String, Decodable, CaseIterable, Sendable { case destination, suspect, trick, fact }
        let id: String
        let kind: Kind
        let title: String
        let text: String
        let symbol: String
        /// Only in suspect clues.
        let trait: Trait?
        let value: String?
        /// Only in lies: the truth, shown once the player can tell.
        let correction: String?

        var isLie: Bool { correction != nil }
    }
}

/// What the computer can search suspects by.
nonisolated enum Trait: String, Decodable, CaseIterable, Identifiable, Sendable {
    case hair, hobby, vehicle, feature
    var id: String { rawValue }

    var name: String {
        switch self {
        case .hair: "Pelo"
        case .hobby: "Pasatiempo"
        case .vehicle: "Vehículo"
        case .feature: "Seña"
        }
    }
}

nonisolated struct Suspect: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let look: Look
    let hair: String
    let hobby: String
    let vehicle: String
    let feature: String
    let bio: String

    subscript(trait: Trait) -> String {
        switch trait {
        case .hair: hair
        case .hobby: hobby
        case .vehicle: vehicle
        case .feature: feature
        }
    }
}

/// Ingredients of a drawn portrait.
nonisolated struct Look: Decodable, Hashable, Sendable {
    enum Hair: String, Decodable, Sendable { case dark, gray, red }
    enum Style: String, Decodable, Sendable { case short, long, braids, bun, cap, hat }
    enum Extra: String, Decodable, Sendable { case mustache, glasses, sunglasses, moon }
    let hair: Hair
    let style: Style
    let extra: Extra?
}

nonisolated struct City: Decodable, Identifiable, Sendable {
    /// Side of the pin where its name goes on the map.
    enum LabelSide: String, Decodable, Sendable { case top, bottom, trailing }

    nonisolated struct Place: Decodable, Identifiable, Sendable {
        let id: String
        let name: String
        let witness: String
        let look: Look
        let photo: String?
        /// What the witness says when the thief was never there.
        let idle: String
    }

    let id: String
    let name: String
    let state: String
    let latitude: Double
    let longitude: Double
    let label: LabelSide
    let places: [Place]

    /// Hours of travel, from the distance in a straight line.
    func travelHours(to other: City) -> Int {
        let radians = Double.pi / 180
        let x = (other.longitude - longitude) * radians * cos((latitude + other.latitude) / 2 * radians)
        let y = (other.latitude - latitude) * radians
        return min(8, 2 + Int((6371 * (x * x + y * y).squareRoot() / 120).rounded()))
    }
}

nonisolated struct PhotoCredit: Decodable, Identifiable, Sendable {
    let id: String
    let caption: String
    let author: String
    let year: String
    let license: String
    let licenseURL: URL?
    let url: URL
}

/// Everything bundled with the detective game.
nonisolated enum CaseLibrary {
    static let all: [DetectiveCase] = ["colossal-head"].compactMap { load($0) }
    static let cities: [City] = load("cities") ?? []
    static let suspects: [Suspect] = load("suspects") ?? []
    static let photos: [PhotoCredit] = load("photos") ?? []

    static func city(_ id: String) -> City? { cities.first { $0.id == id } }
    static func suspect(_ id: String) -> Suspect? { suspects.first { $0.id == id } }
    static func photo(_ id: String) -> PhotoCredit? { photos.first { $0.id == id } }

    static func suspects(matching traits: [Trait: String]) -> [Suspect] {
        suspects.filter { suspect in traits.allSatisfy { suspect[$0.key] == $0.value } }
    }

    private static func load<T: Decodable>(_ name: String) -> T? {
        do {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch {
            assertionFailure("Could not read \(name).json: \(error)")
            return nil
        }
    }
}
