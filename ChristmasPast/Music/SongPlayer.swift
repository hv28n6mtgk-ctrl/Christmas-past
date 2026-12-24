import AVFoundation
import Observation
import UIKit
import os

/// Plays the open ornament's song, on a loop.
/// Apple Music subscribers hear the whole song (MusicKit); everyone else hears the 30-second preview.
/// The tree decides which song is open (see TreeGate); videos and the song picker pause it for a moment.
@MainActor @Observable
final class SongPlayer {
    static let shared = SongPlayer()
    private static let log = Logger(subsystem: "com.ChristmasPast.app", category: "songs")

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
        case fullSong
    }

    private static let mutedKey = "songsMuted"
    @ObservationIgnored private var engine: Engine?
    /// Things that pause the song for a while: a playing video, the song picker.
    @ObservationIgnored private var holds = Set<AnyHashable>()
    @ObservationIgnored private var inBackground = false
    /// Bumped whenever playback stops, so a slow start that finishes later knows it's no longer wanted.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var fullSongsAllowed: Bool?
    @ObservationIgnored private let fullSongs: any FullSongs
    /// How long Apple Music gets to start a song before the preview plays instead.
    @ObservationIgnored private let startLimit: Duration
    /// Watches that a full song really starts.
    @ObservationIgnored private var starting: Task<Void, Never>?

    init(fullSongs: (any FullSongs)? = nil, startLimit: Duration = .seconds(10)) {
        self.fullSongs = fullSongs ?? AppleMusic()
        self.startLimit = startLimit
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.enteredBackground() }
        }
        center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.enteringForeground() }
        }
        // In case the foreground message was missed: an app that's active isn't in the background.
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.inBackground == true { self?.enteringForeground() }
            }
        }
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            MainActor.assumeIsolated { self?.interrupted(began: began) }
        }
    }

    // MARK: - What the screens call

    /// Opens a song and plays it unless muted. The same song keeps playing; nil stops.
    func open(_ newSong: SongChoice?) {
        guard let newSong else { stop(); return }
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
        // Back on the tree, nothing can still be holding the song.
        holds.removeAll()
        stop()
    }

    private func stop() {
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
        case .fullSong:
            playFullSong(song)
        case nil:
            if status != .loading { start(song) }
        }
    }

    /// Starts (or resumes) Apple Music, and plays the preview instead if it doesn't get going.
    private func playFullSong(_ song: SongChoice) {
        // No activateAudio() here: Apple Music has its own audio session.
        status = fullSongs.isPlaying ? .playing : .loading
        starting?.cancel()
        let generation = generation
        starting = Task {
            do {
                try await fullSongs.play()
                let deadline = ContinuousClock.now + startLimit
                while !fullSongs.isPlaying, ContinuousClock.now < deadline {
                    try await Task.sleep(for: .milliseconds(100))
                }
            } catch {
                if !Task.isCancelled { Self.log.error("Apple Music couldn't start the song: \(error)") }
            }
            guard generation == self.generation else { return }
            guard shouldPlay else {
                // Paused or muted while it was starting.
                fullSongs.pause()
                return
            }
            guard !Task.isCancelled else { return }
            if fullSongs.isPlaying {
                status = .playing
                return
            }
            Self.log.error("Apple Music didn't start the song; playing the preview")
            stopEngine()
            status = .loading
            await startPreview(song, self.generation)
        }
    }

    private func pauseEngine() {
        switch engine {
        case .preview(let player, _):
            player.pause()
            status = .paused
        case .fullSong:
            fullSongs.pause()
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
        case .fullSong:
            fullSongs.stop()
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
            if await canPlayFullSongs(), await startFullSong(song, generation) { return }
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

    private func startFullSong(_ song: SongChoice, _ generation: Int) async -> Bool {
        do {
            guard try await fullSongs.load(song.catalogID, isWanted: { generation == self.generation }),
                  generation == self.generation else { return false }
            engine = .fullSong
            isFullSong = true
            status = .paused
            updatePlayback()
            return true
        } catch {
            Self.log.error("Apple Music couldn't load \(song.catalogID), using the preview: \(error)")
            return false
        }
    }

    /// Apple Music subscribers who said yes to the permission question hear whole songs.
    /// Asked the first time a song plays; the answer is remembered until the app comes back to the front.
    private func canPlayFullSongs() async -> Bool {
        if let fullSongsAllowed { return fullSongsAllowed }
        let allowed = await fullSongs.areAllowed()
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
        // Apple Music starting a song interrupts the app's own audio, so for a full song this usually means
        // the song just started. Pausing here silenced it for Apple Music members (fixed Dec 24).
        // Apple Music handles calls and alarms by itself.
        if case .fullSong = engine { return }
        // The preview is ours: a call or alarm paused it. Pick up again afterward.
        if began { pauseEngine() } else { updatePlayback() }
    }
}
