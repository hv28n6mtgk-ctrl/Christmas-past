import CoreData
import SwiftUI

/// How many photos fit across a grid: 3 on an iPhone, more as the screen gets wider
/// (an unfolded iPhone Duo, an iPad), so a photo never grows past about 180 points.
enum PhotoGrid {
    static let spacing: CGFloat = 4
    static let idealTile: CGFloat = 180

    static func columnCount(forWidth width: CGFloat) -> Int {
        max(3, Int((width + spacing) / (idealTile + spacing)))
    }

    static func columns(forWidth width: CGFloat) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: spacing), count: columnCount(forWidth: width))
    }
}

/// The gallery: one section per Christmas, newest first, in a grid (3 across on an iPhone).
struct GalleryView: View {
    let sections: [GallerySection]
    let isSelecting: Bool
    @Binding var selection: Set<NSManagedObjectID>
    let onOpen: (MediaItem) -> Void

    @State private var width: CGFloat = 0

    var body: some View {
        let columns = PhotoGrid.columns(forWidth: width)
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(sections, id: \.year) { section in
                HStack(alignment: .firstTextBaseline) {
                    Text(section.title)
                        .font(.system(size: 21, weight: .semibold, design: .serif))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(section.countText)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                .padding(.top, 24)

                LazyVGrid(columns: columns, spacing: PhotoGrid.spacing) {
                    ForEach(section.items, id: \.objectID) { item in
                        MediaTile(item: item, isSelecting: isSelecting, isSelected: selection.contains(item.objectID))
                            .onTapGesture { tap(item) }
                    }
                }
                .padding(.top, 12)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func tap(_ item: MediaItem) {
        if isSelecting {
            if selection.contains(item.objectID) {
                selection.remove(item.objectID)
            } else {
                selection.insert(item.objectID)
            }
        } else {
            onOpen(item)
        }
    }
}

/// One square in the grid. Videos get a play badge with their length.
struct MediaTile: View {
    @ObservedObject var item: MediaItem
    let isSelecting: Bool
    let isSelected: Bool

    var body: some View {
        Color(hex: 0xE3D5BF)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = ThumbnailCache.image(for: item) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 20))
                        .foregroundStyle(Color(hex: 0x8A7A66))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(alignment: .bottomLeading) {
                if item.mediaKind == .video {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill").font(.system(size: 8))
                        Text(Self.duration(item.durationSeconds))
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
                    .padding(6)
                }
            }
            .overlay {
                if isSelecting {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.white.opacity(isSelected ? 0.25 : 0))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.ink, lineWidth: isSelected ? 3 : 0))
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22, weight: .semibold))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(isSelected ? .white : .white, isSelected ? Theme.ink : .clear)
                                .shadow(color: .black.opacity(0.35), radius: 2)
                                .padding(6)
                        }
                }
            }
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(isSelecting ? (isSelected ? [.isButton, .isSelected] : .isButton) : .isButton)
    }

    private var accessibilityText: String {
        var text = item.mediaKind == .video ? "Video, \(Self.duration(item.durationSeconds))" : "Photo"
        if let caption = item.caption?.trimmed.nilIfEmpty { text += ", \(caption)" }
        return text
    }

    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
