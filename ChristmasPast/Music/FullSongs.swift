import MusicKit

/// Plays whole songs for Apple Music members. The app uses `AppleMusic`; tests use a pretend one.
@MainActor
protocol FullSongs {
    /// Whether this person can hear whole songs. May ask for permission the first time.
    func areAllowed() async -> Bool
    /// Gets a song ready. False when Apple Music doesn't have it, or it's no longer wanted.
    func load(_ catalogID: String, isWanted: () -> Bool) async throws -> Bool
    func play() async throws
    func pause()
    func stop()
    var isPlaying: Bool { get }
}

/// Apple Music plays in its own process with its own audio session, not the app's.
/// So the app must not turn on its audio session for these songs, and must ignore the "interruption"
/// iOS reports to the app when Apple Music starts (see SongPlayer.interrupted).
struct AppleMusic: FullSongs {
    private var player: ApplicationMusicPlayer { .shared }

    func areAllowed() async -> Bool {
        #if DEBUG
        if DemoData.isEnabled { return false }
        #endif
        if PersistenceController.isRunningTests { return false }

        var authorization = MusicAuthorization.currentStatus
        if authorization == .notDetermined {
            authorization = await MusicAuthorization.request()
        }
        guard authorization == .authorized else { return false }
        return (try? await MusicSubscription.current.canPlayCatalogContent) ?? false
    }

    func load(_ catalogID: String, isWanted: () -> Bool) async throws -> Bool {
        let request = MusicCatalogResourceRequest<Song>(matching: \.id, equalTo: MusicItemID(catalogID))
        guard let item = try await request.response().items.first, isWanted() else { return false }
        player.queue = [item]
        player.state.repeatMode = .one
        try await player.prepareToPlay()
        return isWanted()
    }

    func play() async throws { try await player.play() }
    func pause() { player.pause() }
    func stop() { player.stop() }
    var isPlaying: Bool { player.state.playbackStatus == .playing }
}
