import SwiftUI

/// `n` is the question's position in the progress stored in Clerk.
/// Never reorder or reuse it: new questions go at the end of questions.json.
nonisolated struct Question: Codable, Identifiable, Hashable, Sendable {
    let n: Int
    let id: String
    let topic: Topic
    let prompt: String
    let answer: String
    let distractors: [String]
    let sre: Bool
    let note: String?
}

nonisolated enum Topic: String, Codable, CaseIterable, Identifiable, Sendable {
    case prehispanic, colonial, independence, nineteenthCentury, revolution, modern
    case constitution, institutions, nationalSymbols, education
    case geography, unesco, magicTowns, archaeology
    case gastronomy, culture, sports, notableFigures

    var id: String { rawValue }

    var name: String {
        switch self {
        case .prehispanic: "México prehispánico"
        case .colonial: "Conquista y virreinato"
        case .independence: "Independencia"
        case .nineteenthCentury: "Siglo XIX"
        case .revolution: "Revolución"
        case .modern: "México moderno"
        case .constitution: "Constitución y gobierno"
        case .institutions: "Instituciones"
        case .nationalSymbols: "Símbolos patrios"
        case .education: "Educación"
        case .geography: "Geografía"
        case .unesco: "Patrimonio UNESCO"
        case .magicTowns: "Pueblos Mágicos"
        case .archaeology: "Zonas arqueológicas"
        case .gastronomy: "Gastronomía"
        case .culture: "Cultura y artes"
        case .sports: "Deportes"
        case .notableFigures: "Personajes"
        }
    }

    var symbol: String {
        switch self {
        case .prehispanic: "sun.max.fill"
        case .colonial: "sailboat.fill"
        case .independence: "bell.fill"
        case .nineteenthCentury: "scroll.fill"
        case .revolution: "flame.fill"
        case .modern: "building.2.fill"
        case .constitution: "building.columns.fill"
        case .institutions: "person.3.fill"
        case .nationalSymbols: "flag.fill"
        case .education: "graduationcap.fill"
        case .geography: "map.fill"
        case .unesco: "globe.americas.fill"
        case .magicTowns: "sparkles"
        case .archaeology: "triangle.fill"
        case .gastronomy: "fork.knife"
        case .culture: "theatermasks.fill"
        case .sports: "figure.boxing"
        case .notableFigures: "star.fill"
        }
    }

    var color: Color {
        switch self {
        case .prehispanic, .archaeology: Color(hex: 0xE0521C)
        case .colonial, .magicTowns: Color(hex: 0x8048E8)
        case .independence, .nationalSymbols: Color(hex: 0x008F5D)
        case .nineteenthCentury, .education: Color(hex: 0x2F66EE)
        case .revolution, .sports: Color(hex: 0xDB2F2F)
        case .modern, .unesco: Color(hex: 0x0A8A97)
        case .constitution, .institutions: Color(hex: 0x5A4FDB)
        case .geography: Color(hex: 0x468B1F)
        case .gastronomy: Color(hex: 0xBF6A00)
        case .culture, .notableFigures: Color(hex: 0xE4007C)
        }
    }
}

nonisolated extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    static let mexicanPink = Color(hex: 0xE4007C)
    static let gold = Color(hex: 0xFFB81C)
    static let positive = Color(hex: 0x008F5D)
    static let negative = Color(hex: 0xDB2F2F)
    static let night = Color(hex: 0x141118)
}

nonisolated enum QuestionBank {
    static let all: [Question] = {
        guard let url = Bundle.main.url(forResource: "questions", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let questions = try? JSONDecoder().decode([Question].self, from: data)
        else {
            assertionFailure("Could not read questions.json")
            return []
        }
        return questions
    }()

    private static let byNumber = Dictionary(uniqueKeysWithValues: all.map { ($0.n, $0) })

    static func question(_ n: Int) -> Question? { byNumber[n] }

    /// Question for a time slot: goes through the whole bank without repeating before starting over.
    static func question(forSlot slot: Int) -> Question? {
        guard !all.isEmpty else { return nil }
        var stride = 367 // prime: adjusted if it divides the total
        while gcd(stride, all.count) != 1 { stride += 1 }
        return all[(slot % all.count) * stride % all.count]
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
}
