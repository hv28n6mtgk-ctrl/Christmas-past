import AVFoundation
import MusicKit
import Observation
import UIKit

/// Plays the open ornament's song, on a loop.
/// Apple Music subscribers hear the whole song (MusicKit); everyone else hears the 30-second preview.
/// The tree decides which song is open (see TreeGate); videos and the song picker pause it for a moment.
@MainActor @Observable
final class SongPlayer {
    static let shared = SongPlayer()

    enum Status: Equatable {
        case stopped, loading, playing, paused, unavailable
    }

    /// The song that's open, playing or not.
    private(set) var song: SongChoice?
    private(set) var status: Status = .stopped
    /// True for Apple Music subscribers; false while playing a preview.
    private(set) var isFullSong = false

    /// The speaker button. Remembered on this phone, and shown in Settings as "Play songs".
    private(set) var isMuted = UserDefaults.standard.bool(forKey: SongPlayer.mutedKey)

    private enum Engine {
        case preview(AVQueuePlayer, AVPlayerLooper)
        case appleMusic
    }

    private static let mutedKey = "songsMuted"
    @ObservationIgnored private var engine: Engine?
    /// Things that pause the song for a while: a playing video, the song picker.
    @ObservationIgnored private var holds = Set<AnyHashable>()
    @ObservationIgnored private var inBackground = false
    /// Bumped whenever playback stops, so a slow start that finishes later knows it's no longer wanted.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var fullSongsAllowed: Bool?

    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.enteredBackground() }
        }
        center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.enteringForeground() }
        }
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            MainActor.assumeIsolated { self?.interrupted(began: began) }
        }
    }

    // MARK: - What the screens call

    /// Opens a song and plays it unless muted. The same song keeps playing; nil stops.
    func open(_ newSong: SongChoice?) {
        guard let newSong else { close(); return }
        if newSong.catalogID == song?.catalogID, engine != nil || status == .loading {
            song = newSong
            updatePlayback()
            return
        }
        stopEngine()
        song = newSong
        updatePlayback()
    }

    /// Stops the song (back on the tree) and lets other apps' audio carry on.
    func close() {
        stopEngine()
        song = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
        UserDefaults.standard.set(muted, forKey: Self.mutedKey)
        updatePlayback()
    }

    /// Pauses the song while `key` holds it (a video playing, the song picker open).
    func hold(_ key: AnyHashable, _ isHolding: Bool) {
        if isHolding { holds.insert(key) } else { holds.remove(key) }
        updatePlayback()
    }

    // MARK: - Playing and pausing

    private var shouldPlay: Bool {
        song != nil && !isMuted && holds.isEmpty && !inBackground
    }

    /// Brings playback in line with the speaker button, holds and the app being open.
    private func updatePlayback() {
        guard let song else { return }
        guard shouldPlay else {
            pauseEngine()
            return
        }
        switch engine {
        case .preview(let player, _):
            activateAudio()
            player.play()
            status = .playing
        case .appleMusic:
            activateAudio()
            status = .playing
            Task { try? await ApplicationMusicPlayer.shared.play() }
        case nil:
            if status != .loading { start(song) }
        }
    }

    private func pauseEngine() {
        switch engine {
        case .preview(let player, _):
            player.pause()
            status = .paused
        case .appleMusic:
            ApplicationMusicPlayer.shared.pause()
            status = .paused
        case nil:
            // Still loading: the load will see it isn't wanted and wait, paused.
            if status != .loading { status = song == nil ? .stopped : .paused }
        }
    }

    private func stopEngine() {
        generation += 1
        switch engine {
        case .preview(let player, _):
            player.pause()
            player.removeAllItems()
        case .appleMusic:
            ApplicationMusicPlayer.shared.stop()
        case nil:
            break
        }
        engine = nil
        status = .stopped
        isFullSong = false
    }

    private func start(_ song: SongChoice) {
        generation += 1
        let generation = generation
        status = .loading
        Task {
            if await canPlayFullSongs(), await startAppleMusic(song, generation) { return }
            guard generation == self.generation else { return }
            await startPreview(song, generation)
        }
    }

    private func startPreview(_ song: SongChoice, _ generation: Int) async {
        guard let url = await SongCatalog.previewURL(for: song) else {
            if generation == self.generation { status = .unavailable }
            return
        }
        guard generation == self.generation else { return }
        let player = AVQueuePlayer()
        let looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        engine = .preview(player, looper)
        isFullSong = false
        status = .paused
        updatePlayback()
    }

    private func startAppleMusic(_ song: SongChoice, _ generation: Int) async -> Bool {
        do {
            let request = MusicCatalogResourceRequest<Song>(matching: \.id, equalTo: MusicItemID(song.catalogID))
            let response = try await request.response()
            guard generation == self.generation, let item = response.items.first else { return false }
            let player = ApplicationMusicPlayer.shared
            player.queue = [item]
            player.state.repeatMode = .one
            try await player.prepareToPlay()
            guard generation == self.generation else {
                player.stop()
                return true
            }
            engine = .appleMusic
            isFullSong = true
            status = .paused
            updatePlayback()
            return true
        } catch {
            print("Apple Music couldn't play \(song.catalogID), using the preview: \(error)")
            return false
        }
    }

    /// Apple Music subscribers who said yes to the permission question hear whole songs.
    /// Asked the first time a song plays; the answer is remembered until the app comes back to the front.
    private func canPlayFullSongs() async -> Bool {
        #if DEBUG
        if DemoData.isEnabled { return false }
        #endif
        if PersistenceController.isRunningTests { return false }
        if let fullSongsAllowed { return fullSongsAllowed }

        var authorization = MusicAuthorization.currentStatus
        if authorization == .notDetermined {
            authorization = await MusicAuthorization.request()
        }
        var allowed = false
        if authorization == .authorized {
            allowed = (try? await MusicSubscription.current.canPlayCatalogContent) ?? false
        }
        fullSongsAllowed = allowed
        return allowed
    }

    private func activateAudio() {
        // Plays even with the ringer switch on silent, like the Music app.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback)
        try? session.setActive(true)
    }

    // MARK: - The app and the phone

    private func enteredBackground() {
        inBackground = true
        updatePlayback()
    }

    private func enteringForeground() {
        inBackground = false
        // They may have subscribed, or changed the permission, while away.
        if fullSongsAllowed == false { fullSongsAllowed = nil }
        updatePlayback()
    }

    private func interrupted(began: Bool) {
        // A phone call or alarm: the system paused us. Pick up again afterward.
        if began { pauseEngine() } else { updatePlayback() }
    }
}
