import SwiftUI

/// Plays a case: the photo stays on top and everything else changes below.
struct CasePlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: CaseSession
    @State private var music = CaseMusic()

    init(detectiveCase: DetectiveCase, store: ProgressStore) {
        _session = State(initialValue: CaseSession(detectiveCase, store: store))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Above the picture, so nothing drawn below can cover its buttons.
            header.zIndex(1)
            GeometryReader { geo in
                let isWide = geo.size.width > 700 && geo.size.width > geo.size.height
                let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                layout {
                    ScenePicture()
                        .frame(width: isWide ? geo.size.width * 0.5 : nil, height: isWide ? nil : geo.size.height * 0.46)
                    VStack(spacing: 0) {
                        panel.frame(maxWidth: .infinity, maxHeight: .infinity)
                        if session.isPlaying { CaseToolbar() }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Color.caseText)
        .background(Color.caseBackground.ignoresSafeArea())
        .environment(session)
        .environment(\.colorScheme, .dark)
        .onAppear { music.play(track) }
        .onDisappear { music.stop() }
        .onChange(of: track) { music.play(track) }
        .sensoryFeedback(.success, trigger: session.progress.warrant) { $1 != nil }
        .sensoryFeedback(.success, trigger: session.finaleStep) { $1 == .capture && session.ending == .arrest }
        .sensoryFeedback(.impact, trigger: session.shadowCount)
    }

    private var track: CaseMusic.Track {
        switch session.finaleStep {
        case .capture: .chase
        case nil: session.panel == .travel ? .travel : .investigation
        default: .investigation
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            iconButton("xmark", "Salir. Tu partida queda guardada") { dismiss() }
            VStack(spacing: 1) {
                Text(session.city?.name ?? "").font(.system(.headline, design: .serif))
                Text(CaseClock.text(session.progress.hour))
                    .font(.subheadline.monospacedDigit()).foregroundStyle(Color.caseAccent)
                    .contentTransition(.numericText()).animation(.snappy, value: session.progress.hour)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            iconButton(music.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", music.isMuted ? "Activar la música" : "Silenciar la música") {
                music.isMuted.toggle()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.headline).frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private var panel: some View {
        if session.isOutOfTime {
            TimeoutView()
        } else {
            switch session.panel {
            case .story: StoryView()
            case .places: PlacesView()
            case .travel: TravelView()
            case .computer: ComputerView()
            case .notebook: NotebookView()
            case .riddle: RiddleView()
            case .closed: CaseClosedView { dismiss() }
            }
        }
    }
}

/// Top half: photo, map or suspects.
private struct ScenePicture: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            switch session.panel {
            case _ where session.art != nil:
                if let art = session.art { SceneArtView(art: art).transition(.opacity) }
            case .travel where session.isPlaying:
                if let city = session.city {
                    MexicoMap(current: city, destinations: session.destinations, trail: session.progress.trail.compactMap(CaseLibrary.city)) { destination in
                        withAnimation { session.travel(to: destination) }
                    }
                }
            case .computer where session.isPlaying:
                SuspectBoard()
            default:
                ScenePhoto(name: session.photo)
                    .overlay { Shadow(trigger: session.shadowCount, played: session.shadowsPlayed) { session.shadowsPlayed = $0 } }
                    .id(session.photo)
                    .transition(.opacity)
                if let caption = session.photo.flatMap(CaseLibrary.photo)?.caption {
                    Text(caption)
                        .font(.caption).foregroundStyle(Color.caseText)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color.caseInk.opacity(0.75))
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .contentShape(.rect)
    }
}

/// An accomplice crosses the photo: the player is on the right track.
private struct Shadow: View {
    let trigger: Int
    /// Last trigger already shown: changing photo doesn't repeat it.
    let played: Int
    let onPlay: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position = -0.3

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height * 0.8
            VStack(spacing: -height * 0.03) {
                ZStack(alignment: .bottom) {
                    Capsule().frame(width: height * 0.17, height: height * 0.14).offset(y: -height * 0.1)
                    Ellipse().frame(width: height * 0.36, height: height * 0.055).offset(y: -height * 0.11)
                    Ellipse().frame(width: height * 0.16, height: height * 0.2)
                }
                UnevenRoundedRectangle(topLeadingRadius: height * 0.16, topTrailingRadius: height * 0.16)
                    .frame(width: height * 0.38, height: height * 0.72)
            }
            .foregroundStyle(.black.opacity(0.72))
            .blur(radius: 5)
            .position(x: geo.size.width * position, y: geo.size.height * 0.62)
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: trigger) {
            guard trigger > played, !reduceMotion else { return }
            onPlay(trigger)
            position = -0.3
            try? await Task.sleep(for: .seconds(0.6))
            withAnimation(.easeInOut(duration: 2.2)) { position = 1.3 }
        }
    }
}

private struct CaseToolbar: View {
    @Environment(CaseSession.self) private var session

    var body: some View {
        HStack(spacing: 8) {
            button(.places, "Investigar", "magnifyingglass")
            button(.travel, "Viajar", "airplane")
            button(.computer, "Buscar", "desktopcomputer")
            button(.notebook, "Cuaderno", "book.closed.fill")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.caseBackground)
    }

    private func button(_ panel: CaseSession.Panel, _ title: String, _ symbol: String) -> some View {
        let isActive = session.panel == panel
        return Button {
            withAnimation(.snappy) { session.panel = isActive ? .story : panel }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title3.bold()).frame(height: 24)
                Text(title).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(isActive ? Color.caseInk : .caseText)
            .background(isActive ? Color.caseAccent : .casePanel, in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
