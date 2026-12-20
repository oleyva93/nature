import SwiftUI

/// A stage of Mexican history with its detective cases.
struct GameStage: Identifiable {
    enum Entry: Identifiable {
        case playable(DetectiveCase)
        case upcoming(title: String, tagline: String)

        var id: String {
            switch self {
            case .playable(let detectiveCase): detectiveCase.id
            case .upcoming(let title, _): title
            }
        }
    }

    let number: Int
    let topic: Topic
    let title: String
    let pitch: String
    let entries: [Entry]

    var id: Int { number }
    var isOpen: Bool { entries.contains { if case .playable = $0 { true } else { false } } }

    static let all: [GameStage] = [
        GameStage(
            number: 1, topic: .prehispanic, title: "Robos en el México antiguo",
            pitch: "Una banda se lleva tesoros de miles de años. Síguela entre pirámides, selvas y canales antes de que desaparezca.",
            entries: CaseLibrary.all.filter { $0.topic == .prehispanic }.map(Entry.playable) + [
                .upcoming(title: "El códice que mentía", tagline: "La tarjeta de la luna apareció otra vez, junto a un códice que nadie había visto."),
            ]
        ),
        GameStage(
            number: 2, topic: .colonial, title: "El oro de Moctezuma",
            pitch: "Catalina Luna busca el tesoro que se perdió cuando cayó Tenochtitlan.",
            entries: [.upcoming(title: "El tesoro de Moctezuma", tagline: "")]
        ),
        GameStage(
            number: 3, topic: .independence, title: "La conspiración",
            pitch: "Mensajes secretos, una corregidora y una campana. Alguien quiere cambiar la historia.",
            entries: [.upcoming(title: "La campana que calló", tagline: "")]
        ),
    ]
}

/// Detective ranks, by cases solved.
enum DetectiveRank {
    static let names = ["Novato", "Detective", "Inspector", "Comisario", "Leyenda"]
    static func name(_ solved: Int) -> String { names[min(solved, names.count - 1)] }
    static func next(_ solved: Int) -> String? { solved + 1 < names.count ? names[solved + 1] : nil }
}

struct GamesView: View {
    @Environment(ProgressStore.self) private var store
    /// Saved games aren't observed: refreshed each time the screen shows.
    @State private var saved: [String: CaseProgress] = [:]
    @State private var memory: [String: MemoryCard] = [:]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    AgencyHeader(solved: solvedCount, learned: summary.learned, due: summary.due)
                        .padding(.horizontal, 20)
                    ForEach(GameStage.all) { stage in
                        if stage.isOpen { openStage(stage) } else { LockedStage(stage: stage).padding(.horizontal, 20) }
                    }
                }
                .padding(.vertical, 12)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Juegos")
            .onAppear(perform: refresh)
        }
    }

    private var solvedCount: Int {
        CaseLibrary.all.count { detectiveCase in (saved[detectiveCase.id]?.timesSolved(in: detectiveCase) ?? 0) > 0 }
    }

    private var summary: MemorySummary {
        MemorySummary(facts: CaseLibrary.all.flatMap(\.facts), memory: memory)
    }

    private func openStage(_ stage: GameStage) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            StageHeader(stage: stage).padding(.horizontal, 20)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(stage.entries.enumerated()), id: \.element.id) { index, entry in
                        Group {
                            switch entry {
                            case .playable(let detectiveCase):
                                NavigationLink {
                                    CaseFileView(detectiveCase: detectiveCase)
                                } label: {
                                    CaseCard(
                                        detectiveCase: detectiveCase, number: index + 1, progress: saved[detectiveCase.id],
                                        memory: MemorySummary(facts: detectiveCase.facts, memory: memory)
                                    )
                                }
                                .buttonStyle(PressStyle())
                            case .upcoming(let title, let tagline):
                                UpcomingCard(title: title, tagline: tagline, number: index + 1, color: stage.topic.color)
                            }
                        }
                        .containerRelativeFrame(.horizontal) { width, _ in min(width - 56, 400) }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollIndicators(.hidden)
        }
    }

    private func refresh() {
        saved = Dictionary(uniqueKeysWithValues: CaseLibrary.all.compactMap { c in store.caseProgress(for: c).map { (c.id, $0) } })
        memory = store.memory()
    }
}

/// Rank and memory of the player at the agency.
private struct AgencyHeader: View {
    let solved: Int
    let learned: Int
    let due: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                ZStack {
                    Scallop().fill(Color.gold)
                    Image(systemName: "magnifyingglass").font(.system(size: 24, weight: .black)).foregroundStyle(Color.caseInk)
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 2) {
                    Text("AGENCIA TECOLOTE").font(.caption.weight(.heavy)).tracking(1.6).foregroundStyle(Color.gold)
                    Text(DetectiveRank.name(solved)).font(.display(.title))
                }
            }
            if let next = DetectiveRank.next(solved) {
                Text(solved == 0 ? "Resuelve tu primer caso para ascender a \(next)." : "Resuelve otro caso para ascender a \(next).")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                stat("\(solved)", solved == 1 ? "caso resuelto" : "casos resueltos", "checkmark.seal.fill", .white)
                stat("\(learned)", "datos en tu memoria", "brain.head.profile.fill", .white)
                stat("\(due)", "por repasar", "bolt.fill", due > 0 ? .gold : .white)
            }
            if due > 0 {
                Label("Tienes pistas por olvidarse. Vuelve a jugar un caso y saldrán primero.", systemImage: "bolt.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.caseInk)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gold, in: .rect(cornerRadius: 16))
            }
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 30).fill(Color.surface)
                .overlay(alignment: .topTrailing) {
                    Waves(color: Color.gold.opacity(0.07), lineCount: 5, thickness: 8)
                        .frame(width: 220, height: 220).offset(x: 80, y: -90)
                }
                .clipShape(.rect(cornerRadius: 30))
        }
    }

    private func stat(_ value: String, _ title: String, _ symbol: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).font(.footnote.bold()).foregroundStyle(color.opacity(0.8))
            Text(value).font(.display(.title2)).monospacedDigit().foregroundStyle(color)
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.appBackground.opacity(0.6), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

private struct StageHeader: View {
    let stage: GameStage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("ETAPA \(stage.number)").font(.caption.weight(.heavy)).tracking(1.6)
                Text("·")
                Label(stage.topic.name, systemImage: stage.topic.symbol).font(.caption.weight(.bold))
            }
            .foregroundStyle(stage.topic.color)
            Text(stage.title).font(.display(.title2))
            Text(stage.pitch).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Big poster of a case, like a game cover.
private struct CaseCard: View {
    let detectiveCase: DetectiveCase
    let number: Int
    let progress: CaseProgress?
    let memory: MemorySummary

    private var color: Color { detectiveCase.topic.color }
    private var photo: String? { detectiveCase.stops.first.flatMap { CaseLibrary.city($0.city) }?.places.first?.photo }

    var body: some View {
        ScenePhoto(name: photo)
            .overlay {
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.35), location: 0),
                    .init(color: .clear, location: 0.25),
                    .init(color: .black.opacity(0.55), location: 0.55),
                    .init(color: .black.opacity(0.92), location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .overlay { content }
            .frame(height: 440)
            .clipShape(.rect(cornerRadius: 30))
            .overlay { RoundedRectangle(cornerRadius: 30).strokeBorder(.white.opacity(0.1), lineWidth: 1) }
            .shadow(color: color.opacity(0.3), radius: 22, y: 12)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Abre el expediente del caso")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Chip(text: String(format: "CASO %02d", number), color: .white.opacity(0.18), textColor: .white)
                Spacer()
                status
            }
            Spacer()
            Text(detectiveCase.title).font(.display(.title2)).foregroundStyle(.white)
            Text(detectiveCase.tagline).font(.subheadline).foregroundStyle(.white.opacity(0.78)).lineLimit(3)
            TrailDots(count: detectiveCase.stops.count, reached: reached, color: color).padding(.vertical, 4)
            HStack(spacing: 14) {
                Label("\(detectiveCase.stops.count) ciudades", systemImage: "map.fill")
                Label("\(detectiveCase.deadline / 24) días", systemImage: "clock.fill")
                Spacer()
                Image(systemName: progress == nil ? "play.fill" : progress?.isFinished == true ? "arrow.clockwise" : "play.fill")
                    .font(.title3.weight(.black))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(color, in: .circle)
                    .shadow(color: color.opacity(0.6), radius: 12)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white.opacity(0.85))
        }
        .padding(20)
    }

    /// Cities of the trail already reached.
    private var reached: Int {
        guard let progress else { return 0 }
        return progress.isFinished ? detectiveCase.stops.count : progress.stop + 1
    }

    @ViewBuilder private var status: some View {
        if let progress, progress.isFinished {
            if memory.due > 0 {
                Chip(text: "\(memory.due) POR REPASAR", symbol: "bolt.fill", color: .gold, textColor: .caseInk)
            } else if progress.timesSolved(in: detectiveCase) > 0 {
                Chip(text: "RESUELTO", symbol: "checkmark.seal.fill", color: Color(hex: 0x4E7A3A), textColor: .white)
            } else {
                Chip(text: "ESCAPÓ", symbol: "figure.run", color: .white.opacity(0.18), textColor: .white)
            }
        } else if let progress, let city = CaseLibrary.city(progress.city) {
            Chip(text: city.name.uppercased(), symbol: "mappin", color: color, textColor: .white)
        } else {
            Chip(text: "NUEVO", color: color, textColor: .white)
        }
    }
}

/// A case that isn't written yet.
private struct UpcomingCard: View {
    let title: String
    let tagline: String
    let number: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Chip(text: String(format: "CASO %02d", number), color: .white.opacity(0.1), textColor: .secondary)
                Spacer()
                Chip(text: "PRÓXIMAMENTE", color: color.opacity(0.25), textColor: color)
            }
            Spacer()
            ZStack {
                Scallop().fill(color.opacity(0.14))
                Image(systemName: "moon.fill").font(.system(size: 40, weight: .bold)).foregroundStyle(color.opacity(0.8))
            }
            .frame(width: 96, height: 96)
            .frame(maxWidth: .infinity)
            Spacer()
            Text(title).font(.display(.title3)).foregroundStyle(.primary.opacity(0.85))
            if !tagline.isEmpty {
                Text(tagline).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
            }
        }
        .padding(20)
        .frame(height: 440)
        .background {
            RoundedRectangle(cornerRadius: 30).fill(Color.surface)
                .overlay(alignment: .bottomTrailing) {
                    Waves(color: color.opacity(0.08), lineCount: 6, thickness: 9).frame(width: 300, height: 300).offset(x: 110, y: 110)
                }
                .clipShape(.rect(cornerRadius: 30))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 30).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 6])).foregroundStyle(color.opacity(0.35))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A stage whose cases aren't out yet.
private struct LockedStage: View {
    let stage: GameStage

    var body: some View {
        HStack(spacing: 16) {
            Tile(symbol: "lock.fill", color: stage.topic.color, side: 56, isActive: false)
            VStack(alignment: .leading, spacing: 3) {
                Text("ETAPA \(stage.number) · \(stage.topic.name.uppercased())")
                    .font(.caption2.weight(.heavy)).tracking(1.2).foregroundStyle(stage.topic.color.opacity(0.85))
                Text(stage.title).font(.display(.headline))
                Text(stage.pitch).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color.surface.opacity(0.6), in: .rect(cornerRadius: 24))
        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(Color.outline.opacity(0.6), lineWidth: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityValue("Próximamente")
    }
}

/// Cities of a case, filled up to the one reached.
private struct TrailDots: View {
    let count: Int
    let reached: Int
    let color: Color

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .fill(i < reached ? color : .white.opacity(0.25))
                    .frame(width: 9, height: 9)
                if i < count - 1 {
                    Rectangle().fill(i + 1 < reached ? color : .white.opacity(0.2)).frame(height: 2)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(reached) de \(count) ciudades")
    }
}

private struct Chip: View {
    let text: String
    var symbol: String?
    let color: Color
    let textColor: Color

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol) }
            Text(text).tracking(0.8)
        }
        .font(.caption2.weight(.heavy))
        .foregroundStyle(textColor)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(color, in: .capsule)
    }
}

/// Cards sink a little when pressed.
private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
