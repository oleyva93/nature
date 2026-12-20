import SwiftUI

/// Briefing of one case: its saved game, memory and buttons to play.
struct CaseFileView: View {
    let detectiveCase: DetectiveCase
    @Environment(ProgressStore.self) private var store
    @State private var isPlaying = false
    @State private var isConfirmingRestart = false
    @State private var isShowingCredits = false
    /// Not observed: refreshed when coming back from the game.
    @State private var progress: CaseProgress?
    @State private var memory = MemorySummary(facts: [], memory: [:])

    private var color: Color { detectiveCase.topic.color }
    private var photo: String? { detectiveCase.stops.first.flatMap { CaseLibrary.city($0.city) }?.places.first?.photo }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScenePhoto(name: photo)
                    .frame(height: 260)
                    .overlay(alignment: .bottomLeading) {
                        LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
                            .overlay(alignment: .bottomLeading) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label(detectiveCase.topic.name, systemImage: detectiveCase.topic.symbol)
                                        .font(.caption.weight(.heavy)).foregroundStyle(color)
                                    Text(detectiveCase.title).font(.display(.title)).foregroundStyle(.white)
                                }
                                .padding(20)
                            }
                    }
                    .clipShape(.rect(cornerRadius: 30))
                Text(detectiveCase.tagline).font(.title3).fixedSize(horizontal: false, vertical: true)
                status
                memoryCard
                Button(buttonTitle) { isPlaying = true }
                    .buttonStyle(PillButtonStyle(color: color))
                if progress != nil {
                    Button("Empezar de nuevo") { isConfirmingRestart = true }
                        .buttonStyle(.plain).font(.subheadline.bold()).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                Text(detectiveCase.disclaimer).font(.footnote).foregroundStyle(.secondary)
                Button("Créditos de las fotos") { isShowingCredits = true }
                    .buttonStyle(.plain).font(.subheadline.bold()).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle("Expediente")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear(perform: refresh)
        .sheet(isPresented: $isShowingCredits) { PhotoCreditsView() }
        #if os(iOS)
        .fullScreenCover(isPresented: $isPlaying, onDismiss: refresh) { CasePlayerView(detectiveCase: detectiveCase, store: store) }
        #else
        .sheet(isPresented: $isPlaying, onDismiss: refresh) {
            CasePlayerView(detectiveCase: detectiveCase, store: store).frame(minWidth: 860, minHeight: 620)
        }
        #endif
        .confirmationDialog("¿Empezar el caso desde cero?", isPresented: $isConfirmingRestart, titleVisibility: .visible) {
            Button("Empezar de nuevo", role: .destructive) {
                store.save(store.newGame(for: detectiveCase, after: progress), for: detectiveCase)
                refresh()
                // The game can't open while the dialog is still closing.
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    isPlaying = true
                }
            }
        } message: {
            Text("Perderás las pistas de esta partida. Tu XP, tu racha y tu memoria no cambian.")
        }
    }

    private var buttonTitle: String {
        guard let progress else { return "Tomar el caso" }
        return progress.isFinished ? "Ver el expediente" : "Continuar"
    }

    @ViewBuilder private var status: some View {
        if let progress, progress.isFinished {
            let isArrest = progress.ending(in: detectiveCase) == .arrest
            Label(isArrest ? "Caso resuelto" : "Caso cerrado: el ladrón escapó",
                  systemImage: isArrest ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .font(.headline)
        } else if let progress, let city = CaseLibrary.city(progress.city) {
            Label("Vas en \(city.name) · \(CaseClock.text(progress.hour))", systemImage: "bookmark.fill")
                .font(.headline)
        } else {
            Label("\(detectiveCase.stops.count) ciudades · tienes \(detectiveCase.deadline / 24) días", systemImage: "map.fill")
                .font(.headline)
        }
    }

    private var memoryCard: some View {
        HStack(spacing: 14) {
            Image(systemName: memory.due > 0 ? "bolt.fill" : "brain.head.profile.fill")
                .font(.title2).foregroundStyle(memory.due > 0 ? Color.gold : color)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(memory.learned) de \(detectiveCase.facts.count) datos en tu memoria").font(.headline)
                Text(memory.reviewText()).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .card(22)
        .accessibilityElement(children: .combine)
    }

    private func refresh() {
        progress = store.caseProgress(for: detectiveCase)
        memory = MemorySummary(facts: detectiveCase.facts, memory: store.memory())
    }
}

/// Required by the Creative Commons licenses: author, license and what was changed.
private struct PhotoCreditsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(CaseLibrary.photos) { photo in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(photo.caption).font(.headline)
                            Text("\(photo.author), \(photo.year)").foregroundStyle(.secondary)
                            HStack(spacing: 16) {
                                if let url = photo.licenseURL { Link(photo.license, destination: url) } else { Text(photo.license) }
                                Link("Ver original", destination: photo.url)
                            }
                            .font(.subheadline)
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 4)
                    }
                } footer: {
                    Text("Fotos de Wikimedia Commons. Las recortamos y les dimos un tono sepia. La versión modificada de la foto del mercado se comparte con la misma licencia, CC BY-SA 4.0.")
                }
            }
            .navigationTitle("Créditos de las fotos")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { dismiss() } }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 520)
        #endif
    }
}
