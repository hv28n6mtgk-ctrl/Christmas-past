import SwiftUI
import UIKit

/// The colored top of an ornament screen: back button, speaker, the bauble with its cover photo,
/// the name and the family's song. The star shows the star instead of a bauble.
struct OrnamentHeader: View {
    @ObservedObject var ornament: Ornament
    let color: Color
    let canEdit: Bool
    let hasMedia: Bool
    let bottomPadding: CGFloat
    /// How far the window's close and resize buttons reach in (a resized iPad window), so Back sits past them.
    var windowControlsWidth: CGFloat = 0
    let onBack: () -> Void
    let onCustomize: () -> Void
    let onPickSong: () -> Void
    let onSelect: () -> Void

    private var player: SongPlayer { .shared }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                HeaderButton(systemImage: "chevron.left", label: "Back to the tree", action: onBack)
                    .padding(.leading, max(0, windowControlsWidth - 16))  // the header is already 16 in
                Spacer()
                if ornament.song != nil {
                    HeaderButton(
                        systemImage: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        label: player.isMuted ? "Play the song" : "Mute the song"
                    ) {
                        player.setMuted(!player.isMuted)
                    }
                }
                if canEdit {
                    Menu {
                        if !ornament.isStar {
                            Button("Customize Ornament", systemImage: "paintpalette", action: onCustomize)
                        }
                        Button(ornament.song == nil ? "Pick a Song" : "Change Song", systemImage: "music.note", action: onPickSong)
                        if hasMedia {
                            Button("Select Photos to Delete", systemImage: "checkmark.circle", action: onSelect)
                        }
                    } label: {
                        HeaderButton.circle(systemImage: "ellipsis")
                    }
                    .accessibilityLabel("More")
                }
            }

            if ornament.isStar {
                TreeStarView(isLit: true, size: 84)
                    .padding(.top, -4)
            } else {
                Button(action: onCustomize) {
                    HeaderBauble(color: ornament.ornamentColor, cover: ornament.coverItem?.thumbnail)
                }
                .buttonStyle(.plain)
                .disabled(!canEdit)
                .accessibilityLabel("Cover photo")
                .accessibilityHint(canEdit ? "Customize your ornament" : "")
                .padding(.top, -6)
            }

            Text(ornament.isStar ? "The Star" : (ornament.name ?? ""))
                .font(.system(size: 28, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.headerText)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)

            SongPill(ornament: ornament, canEdit: canEdit, onPick: onPickSong)
                .padding(.top, 12)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, bottomPadding)
        .frame(maxWidth: .infinity)
        // Reaches up past the top so pulling the page down shows more header, not a gap, and out to
        // the sides past any side bar (the unfolded iPhone Duo has its status bar down one side).
        .background(color.padding(.top, -600).ignoresSafeArea(edges: .horizontal))
    }
}

/// The 80pt bauble in the header, from the mockup: gold cap, faint cream ring, photo inside.
struct HeaderBauble: View {
    let color: OrnamentColor
    let cover: Data?
    var size: CGFloat = 80
    /// The faint cream ring that lifts the bauble off the colored header.
    var showsRing = true

    private var k: CGFloat { size / 80 }

    var body: some View {
        VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: 3 * k, topTrailingRadius: 3 * k)
                .fill(Color(hex: 0xC9A24A))
                .frame(width: 16 * k, height: 9 * k)
            ZStack {
                Circle().fill(color.gradient(diameter: size))
                CoverPhoto(thumbnail: cover, diameter: size * 58 / 80, borderWidth: 2 * k)
            }
            .frame(width: size, height: size)
            .overlay(Circle().stroke(Theme.headerText.opacity(showsRing ? 0.35 : 0), lineWidth: 3 * k).padding(-1.5 * k))
            .shadow(color: .black.opacity(0.3), radius: 9 * k, y: 8 * k)
        }
    }
}

/// The round picture inside a bauble, or a "family" placeholder when there are no photos yet.
struct CoverPhoto: View {
    let thumbnail: Data?
    let diameter: CGFloat
    let borderWidth: CGFloat

    var body: some View {
        ZStack {
            if let thumbnail, let image = UIImage(data: thumbnail) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Theme.placeholder
                Image(systemName: "person.2")
                    .font(.system(size: diameter * 0.42, weight: .medium))
                    .foregroundStyle(Color(hex: 0x8A7A66))
            }
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: borderWidth))
    }
}

/// 44pt round button on the colored header.
struct HeaderButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { Self.circle(systemImage: systemImage) }
            .accessibilityLabel(label)
    }

    static func circle(systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Theme.headerText)
            .frame(width: 44, height: 44)
            .background(.white.opacity(0.16), in: Circle())
    }
}
