import SwiftUI

/// Inside an ornament (or the star). Placeholder until the gallery from the mockup is built.
struct OrnamentScreen: View {
    @ObservedObject var ornament: Ornament

    var body: some View {
        VStack(spacing: 12) {
            Text(ornament.isStar ? "The Star" : (ornament.name ?? ""))
                .font(.system(size: 28, weight: .semibold, design: .serif))
            Text("Photos and videos go here. Coming next.")
                .foregroundStyle(Theme.ink.opacity(0.6))
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}
