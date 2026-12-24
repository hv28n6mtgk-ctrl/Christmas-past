import AVFoundation
import Foundation
import Testing
@testable import ChristmasPast

/// Playing the open ornament's song, with a pretend Apple Music (the real one doesn't play in the simulator).
@MainActor
@Suite(.serialized)
struct SongPlayerTests {
    /// Like the real one: starting a song "interrupts" the app's own audio.
    private final class PretendAppleMusic: FullSongs {
        var allowed = true
        var starts = true
        var failsToPlay = false
        private(set) var isPlaying = false

        func areAllowed() async -> Bool { allowed }
        func load(_ catalogID: String, isWanted: () -> Bool) async throws -> Bool { isWanted() }
        func play() async throws {
            if failsToPlay { throw URLError(.unknown) }
            guard starts else { return }
            isPlaying = true
            SongPlayerTests.interrupt(.began)
        }
        func pause() { isPlaying = false }
        func stop() { isPlaying = false }
    }

    private static func interrupt(_ type: AVAudioSession.InterruptionType) {
        NotificationCenter.default.post(
            name: AVAudioSession.interruptionNotification, object: nil,
            userInfo: [AVAudioSessionInterruptionTypeKey: type.rawValue]
        )
    }

    private let song = SongChoice(
        catalogID: "1", title: "White Christmas", artist: "Bing Crosby",
        previewURL: URL(fileURLWithPath: "/dev/null")
    )

    private func makePlayer(_ music: PretendAppleMusic) -> SongPlayer {
        SongPlayer(fullSongs: music, startLimit: .milliseconds(300))
    }

    private func wait(_ milliseconds: Int = 200) async {
        try? await Task.sleep(for: .milliseconds(milliseconds))
    }

    /// Dec 24: Apple Music members only ever saw "Paused".
    @Test func fullSongKeepsPlayingWhenItInterruptsTheApp() async {
        let music = PretendAppleMusic()
        let player = makePlayer(music)
        player.open(song)
        await wait()
        #expect(player.status == .playing)
        #expect(player.isFullSong)
        #expect(music.isPlaying)
        player.close()
        #expect(!music.isPlaying)
    }

    @Test func fullSongWaitsForAVideoThenResumes() async {
        let music = PretendAppleMusic()
        let player = makePlayer(music)
        player.open(song)
        await wait()
        player.hold("video", true)
        #expect(player.status == .paused)
        #expect(!music.isPlaying)
        player.hold("video", false)
        await wait()
        #expect(player.status == .playing)
        #expect(music.isPlaying)
        player.close()
    }

    @Test(arguments: [true, false])
    func previewPlaysWhenAppleMusicDoesNotStart(throwsError: Bool) async {
        let music = PretendAppleMusic()
        music.starts = false
        music.failsToPlay = throwsError
        let player = makePlayer(music)
        player.open(song)
        await wait(900)
        #expect(player.status == .playing)
        #expect(!player.isFullSong)
        player.close()
    }

    /// The preview is the app's own audio, so a phone call does pause it.
    @Test func previewPausesForACall() async {
        let music = PretendAppleMusic()
        music.allowed = false
        let player = makePlayer(music)
        player.open(song)
        await wait()
        #expect(player.status == .playing)
        Self.interrupt(.began)
        #expect(player.status == .paused)
        Self.interrupt(.ended)
        #expect(player.status == .playing)
        player.close()
    }

    /// A hold that was never let go used to leave every later song "Paused" until the app was restarted.
    @Test func goingBackToTheTreeClearsAStuckHold() async {
        let music = PretendAppleMusic()
        let player = makePlayer(music)
        player.open(song)
        await wait()
        player.hold("video", true)
        player.close()
        player.open(song)
        await wait()
        #expect(player.status == .playing)
        player.close()
    }
}
