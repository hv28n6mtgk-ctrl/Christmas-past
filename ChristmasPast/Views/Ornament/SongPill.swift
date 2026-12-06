import SwiftUI

/// The song under an ornament's name, from the mockup: album art, "Now playing", title · artist, little bars.
/// The family can tap it to change the song; with no song yet they see "Pick a song".
struct SongPill: View {
    @ObservedObject var ornament: Ornament
    let canEdit: Bool
    let onPick: () -> Void

    private var player: SongPlayer { .shared }

    var body: some View {
        if let song = ornament.song {
            if canEdit {
                Button(action: onPick) { pill(for: song) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Change the song")
            } else {
                pill(for: song)
            }
        } else if canEdit {
            Button(action: onPick) { emptyPill }
                .buttonStyle(.plain)
        }
    }

    private func pill(for song: SongChoice) -> some View {
        let isPlaying = isThisSong(song) && player.status == .playing
        return HStack(spacing: 10) {
            SongArtwork(url: song.artworkURL, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(status(for: song))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.headerText.opacity(0.8))
                // "Title · Artist" when it fits, else just the title.
                ViewThatFits(in: .horizontal) {
                    Text(song.line)
                    Text(song.title)
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.headerText)
                .lineLimit(1)
            }
            if isPlaying {
                EqualizerBars(color: Theme.headerText)
                    .padding(.leading, 4)
                    .transition(.opacity)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 6)
        .background(.black.opacity(0.22), in: Capsule())
        .frame(maxWidth: 320)
        .animation(.easeInOut(duration: 0.2), value: isPlaying)
        .accessibilityElement(children: .combine)
    }

    private var emptyPill: some View {
        HStack(spacing: 10) {
            Image(systemName: "music.note")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(hex: 0x6B4A12))
                .frame(width: 34, height: 34)
                .background(Color(hex: 0xF3D27A), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.headerText.opacity(0.8))
                Text("Pick a song")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.headerText)
            }
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.headerText)
                .padding(.leading, 2)
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 6)
        .background(.black.opacity(0.22), in: Capsule())
        .accessibilityElement(children: .combine)
    }

    private var label: String { ornament.isStar ? "The star\u{2019}s song" : "Family song" }

    private func isThisSong(_ song: SongChoice) -> Bool {
        player.song?.catalogID == song.catalogID
    }

    private func status(for song: SongChoice) -> String {
        guard isThisSong(song) else { return player.isMuted ? "Muted" : label }
        switch player.status {
        case .playing: return player.isFullSong ? "Now playing" : "Now playing (preview)"
        case .loading: return "Starting\u{2026}"
        case .paused: return player.isMuted ? "Muted" : "Paused"
        case .unavailable: return "Can\u{2019}t play right now"
        case .stopped: return player.isMuted ? "Muted" : label
        }
    }
}

/// Album art, or a gold square with a note while it loads (or if there isn't any).
struct SongArtwork: View {
    let url: URL?
    let size: CGFloat

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                ZStack {
                    Color(hex: 0xF3D27A)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x6B4A12))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24))
        .accessibilityHidden(true)
    }
}

/// Three little bars that bounce while a song plays (still, with Reduce Motion on).
struct EqualizerBars: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUp = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(color)
                    .frame(width: 3, height: 14)
                    .scaleEffect(x: 1, y: reduceMotion ? [0.5, 0.9, 0.65][index] : (isUp ? 1 : 0.3), anchor: .bottom)
                    .animation(
                        reduceMotion ? nil : .easeInOut(duration: 0.45).repeatForever(autoreverses: true).delay(Double(index) * 0.2),
                        value: isUp
                    )
            }
        }
        .frame(height: 14)
        .onAppear { isUp = true }
        .accessibilityHidden(true)
    }
}
