import AVFoundation
import Observation

/// Quiet background music. It follows the silent switch and doesn't stop other apps' audio.
@Observable
final class CaseMusic {
    enum Track: String { case investigation = "music-investigation", travel = "music-travel", chase = "music-chase" }

    private static let volume: Float = 0.4
    private static let mutedKey = "detectiveMusicMuted"

    var isMuted = UserDefaults.standard.bool(forKey: mutedKey) {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: Self.mutedKey)
            isMuted ? stop() : start()
        }
    }

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var track = Track.investigation

    func play(_ track: Track) {
        guard track != self.track || player == nil else { return }
        self.track = track
        start()
    }

    func stop() {
        fadeOut()
    }

    private func start() {
        fadeOut()
        guard !isMuted, let url = Bundle.main.url(forResource: track.rawValue, withExtension: "caf") else { return }
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        #endif
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.volume = 0
        player?.play()
        player?.setVolume(Self.volume, fadeDuration: 1.5)
    }

    private func fadeOut() {
        guard let old = player else { return }
        player = nil
        old.setVolume(0, fadeDuration: 0.6)
        Task {
            try? await Task.sleep(for: .seconds(0.7))
            old.stop()
        }
    }
}
