import AVFoundation
import Observation
import SwiftUI

/// "Family Song": search Apple Music, tap a song to hear it, then "Use This Song".
/// Before anyone types it shows Christmas favorites.
struct SongPickerSheet: View {
    let title: String
    let current: SongChoice?
    let onChoose: (SongChoice?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [SongChoice] = []
    @State private var favorites: [SongChoice] = []
    @State private var isLoading = false
    @State private var failure: String?
    @State private var selected: SongChoice?
    @State private var retry = 0
    @State private var preview = PreviewPlayer()

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var shown: [SongChoice] { trimmedQuery.isEmpty ? favorites : results }
    private var canUse: Bool { selected != nil && selected?.catalogID != current?.catalogID }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        if let current, trimmedQuery.isEmpty {
                            sectionLabel("Your song")
                            row(for: current)
                                .padding(.bottom, 10)
                        }
                        if !shown.isEmpty {
                            sectionLabel(trimmedQuery.isEmpty ? "Christmas favorites" : "Songs")
                        }
                        ForEach(shown) { song in
                            row(for: song)
                        }
                        statusView
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                }
                .scrollDismissesKeyboard(.immediately)

                bottomBar
            }
            .foregroundStyle(Theme.ink)
            .background(Theme.page.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search songs or artists")
            .autocorrectionDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if current != nil {
                    ToolbarItem(placement: .destructiveAction) {
                        Button("Remove", role: .destructive) {
                            onChoose(nil)
                            dismiss()
                        }
                        .tint(Color(hex: 0xB3261E))
                    }
                }
            }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
        .task(id: "\(trimmedQuery)#\(retry)") { await load() }
        .onAppear {
            selected = current
            SongPlayer.shared.hold("songPicker", true)
        }
        .onDisappear {
            preview.stop()
            SongPlayer.shared.hold("songPicker", false)
        }
    }

    // MARK: - Pieces

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(Theme.brown)
            .padding(.top, 6)
            .padding(.leading, 2)
    }

    private func row(for song: SongChoice) -> some View {
        let isSelected = selected?.catalogID == song.catalogID
        let isPlaying = preview.playingID == song.catalogID
        return ChoiceRow(
            title: song.title,
            subtitle: isPlaying ? "Playing a preview \u{00B7} \(song.artist)" : song.artist,
            isSelected: isSelected,
            action: { tapped(song) }
        ) {
            SongArtwork(url: song.artworkURL, size: 44)
                .overlay {
                    if isPlaying {
                        RoundedRectangle(cornerRadius: 44 * 0.24)
                            .fill(.black.opacity(0.35))
                        EqualizerBars(color: .white)
                    }
                }
        }
        .accessibilityHint(isPlaying ? "Tap again to stop the preview" : "Plays a preview")
    }

    @ViewBuilder
    private var statusView: some View {
        if isLoading && shown.isEmpty {
            HStack(spacing: 10) {
                ProgressView()
                Text(trimmedQuery.isEmpty ? "Finding Christmas songs\u{2026}" : "Searching\u{2026}")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
        } else if let failure {
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.muted)
                Text(failure)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                Button("Try Again") { retry += 1 }
                    .font(.system(size: 15, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
            .padding(.horizontal, 24)
        } else if !trimmedQuery.isEmpty && results.isEmpty && !isLoading {
            Text("No songs found for \u{201C}\(trimmedQuery)\u{201D}. Try the song\u{2019}s name or the singer.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
                .padding(.horizontal, 24)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            if trimmedQuery.isEmpty {
                Text("Tap a song to hear it. Apple Music members hear the whole song; everyone else hears 30 seconds.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                onChoose(selected)
                dismiss()
            } label: {
                Text(canUse ? "Use This Song" : "Pick a song")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(canUse ? Theme.headerText : Color(hex: 0x4A443C))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(canUse ? Theme.navyButton : Color(hex: 0xDDD5C7), in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(!canUse)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Theme.page)
        .overlay(alignment: .top) { Rectangle().fill(Theme.cardBorder).frame(height: 1) }
    }

    // MARK: - Actions

    private func tapped(_ song: SongChoice) {
        if selected?.catalogID == song.catalogID {
            preview.toggle(song)
        } else {
            selected = song
            preview.play(song)
        }
    }

    private func load() async {
        failure = nil
        let term = trimmedQuery
        if term.isEmpty {
            guard favorites.isEmpty else { return }
            isLoading = true
            defer { isLoading = false }
            do {
                favorites = try await SongCatalog.favorites()
            } catch is CancellationError {
            } catch {
                failure = error.localizedDescription
            }
            return
        }
        // Wait for a pause in typing before searching.
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let found = try await SongCatalog.search(term)
            guard !Task.isCancelled else { return }
            results = found
        } catch is CancellationError {
        } catch {
            results = []
            failure = error.localizedDescription
        }
    }
}

/// Plays one song's 30-second preview at a time while picking.
@MainActor @Observable
final class PreviewPlayer {
    private(set) var playingID: String?
    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    func toggle(_ song: SongChoice) {
        if playingID == song.catalogID { stop() } else { play(song) }
    }

    func play(_ song: SongChoice) {
        stop()
        playingID = song.catalogID
        Task { [weak self] in
            let url = await SongCatalog.previewURL(for: song)
            guard let self, self.playingID == song.catalogID else { return }
            guard let url else {
                self.playingID = nil
                return
            }
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback)
            try? session.setActive(true)
            let item = AVPlayerItem(url: url)
            let player = AVPlayer(playerItem: item)
            endObserver = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.stop() }
            }
            self.player = player
            player.play()
        }
    }

    func stop() {
        player?.pause()
        player = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        playingID = nil
    }
}
