import SwiftUI
import UIKit

/// One ornament on the tree: gold cap, colored bauble with the cover photo inside, and a name tag.
/// Laid out around the bauble, so `.position(...)` puts the bauble's center on its hook.
struct OrnamentBauble: View {
    let name: String
    let color: OrnamentColor
    let coverThumbnail: Data?
    /// Bauble diameter in points (already scaled to the screen).
    let size: CGFloat
    let tagFontSize: CGFloat
    let maxTagWidth: CGFloat
    /// Nudges the name tag left or right of center, to make room for a long name.
    var tagOffset: CGFloat = 0
    /// Your own ornament glows so you can find it.
    let isMine: Bool
    /// False while the tree is dark (before "Turn on the lights").
    let isBright: Bool
    let showsTag: Bool

    /// Mockup sizes are for a 56pt bauble; everything else scales from that.
    private var k: CGFloat { size / 56 }

    var body: some View {
        ZStack {
            Circle().fill(color.gradient(diameter: size))
            photo
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.35), radius: 5 * k, y: 4 * k)
        .overlay {
            if isMine {
                Circle()
                    .stroke(Theme.paleGold, lineWidth: 3 * k)
                    .padding(-1.5 * k)
                    .shadow(color: Color(hex: 0xFFD678).opacity(0.7), radius: 11 * k)
            }
        }
        .saturation(isBright ? 1 : 0.5)
        .colorMultiply(isBright ? .white : Color(white: 0.42))
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 2 * k, topTrailingRadius: 2 * k)
                .fill(Color(hex: 0xC9A24A))
                .frame(width: 12 * k, height: 7 * k)
                .offset(y: -7 * k)
                .colorMultiply(isBright ? .white : Color(white: 0.42))
        }
        .overlay(alignment: .top) {
            tag
                .frame(width: maxTagWidth)
                .offset(x: tagOffset, y: size + 4 * k + (showsTag ? 0 : -4 * k))
                .opacity(showsTag ? 1 : 0)
        }
    }

    private var photo: some View {
        let diameter = size * 40 / 56
        return ZStack {
            if let coverThumbnail, let image = UIImage(data: coverThumbnail) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(hex: 0xEADFCB)
                Image(systemName: "person.2")
                    .font(.system(size: diameter * 0.42, weight: .medium))
                    .foregroundStyle(Color(hex: 0x8A7A66))
            }
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 2 * k))
    }

    private var tag: some View {
        Text(name)
            .font(.system(size: tagFontSize, weight: .semibold))
            .lineLimit(1)
            .truncationMode(.tail)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 7 * tagFontSize / 11)
            .padding(.vertical, 2 * tagFontSize / 11)
            .background(isMine ? Theme.paleGold : Theme.cream, in: RoundedRectangle(cornerRadius: 6 * tagFontSize / 11))
    }
}
