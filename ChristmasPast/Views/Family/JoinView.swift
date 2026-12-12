import SwiftUI

/// After opening an invite: "Which one is you?" Pick your family's ornament (or the star), or "Just looking".
/// From the approved Join mockup.
struct JoinView: View {
    @ObservedObject var tree: Tree
    @Environment(AppSession.self) private var session

    @State private var choice: OrnamentChoice?
    @State private var askingName = false
    @State private var name = ""
    @State private var isJoining = false

    private var joinTitle: String {
        switch choice {
        case nil: "Pick one to join"
        case .justLooking: "Join to look around"
        case .ornament(let ornament): "Join as \(ornament.isStar ? "The Star" : ornament.name ?? "this ornament")"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                MiniTreeIcon(size: 52)
                Text("You've been invited to")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.mist)
                    .padding(.top, 14)
                Text(tree.name ?? "Our Christmas Tree")
                    .font(.system(size: 27, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.cream)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 24)

            VStack(alignment: .leading, spacing: 0) {
                Text("Which one is you?")
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Text("Tap your family's ornament. Husbands and wives pick the same one.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 4)

                ScrollView {
                    OrnamentChoiceRows(tree: tree, choice: $choice)
                        .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .padding(.top, 14)

                OrDivider()
                    .padding(.top, 12)
                    .padding(.bottom, 10)

                JustLookingRow(isSelected: choice == .justLooking) { choice = .justLooking }

                Button(action: tappedJoin) {
                    Group {
                        if isJoining {
                            ProgressView().tint(Theme.headerText)
                        } else {
                            Text(joinTitle).lineLimit(1)
                        }
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(choice == nil ? Color(hex: 0x4A443C) : Theme.headerText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(choice == nil ? Color(hex: 0xDDD5C7) : Theme.navyButton, in: RoundedRectangle(cornerRadius: 14))
                }
                .disabled(choice == nil || isJoining)
                .padding(.top, 14)
            }
            .frame(maxWidth: 600)  // on an iPad, a comfortable list in the middle of the panel
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                    .fill(Theme.page)
                    .ignoresSafeArea(edges: [.bottom, .horizontal])
            )
        }
        .background(Theme.night.ignoresSafeArea())
        .environment(\.colorScheme, .light)
        .alert("What should the family call you?", isPresented: $askingName) {
            TextField("Your first name", text: $name)
                .textInputAutocapitalization(.words)
            Button("Join") { Task { await join() } }
                .disabled(name.trimmed.isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("So everyone knows who\u{2019}s on each ornament.")
        }
    }

    private func tappedJoin() {
        if let suggested = session.suggestedName?.trimmed.nilIfEmpty {
            name = suggested
            Task { await join() }
        } else {
            askingName = true
        }
    }

    private func join() async {
        guard let choice, !name.trimmed.isEmpty else { return }
        isJoining = true
        defer { isJoining = false }
        if session.userID == nil {
            await session.refresh()
        }
        guard let userID = session.userID else {
            session.problem = Problem(
                title: "Couldn't reach iCloud",
                message: "Check that you're online and signed into iCloud, then try again."
            )
            return
        }
        let saved = withAnimation(.easeInOut(duration: 0.4)) {
            tree.join(userID: userID, name: name, ornament: choice.ornament)
            return PersistenceController.shared.save()
        }
        if !saved {
            session.problem = Problem(
                title: "Couldn't join the tree",
                message: "Something got in the way of saving. Please tap Join again."
            )
        }
    }
}

/// What someone picked: an ornament (or the star), or "just looking".
enum OrnamentChoice: Hashable {
    case ornament(Ornament)
    case justLooking

    var ornament: Ornament? {
        if case .ornament(let ornament) = self { return ornament }
        return nil
    }
}

/// The star, then each family's ornament, each saying who's on it.
struct OrnamentChoiceRows: View {
    @ObservedObject var tree: Tree
    @Binding var choice: OrnamentChoice?

    var body: some View {
        VStack(spacing: 8) {
            if let star = tree.star {
                OrnamentChoiceRow(ornament: star, isSelected: choice == .ornament(star)) { choice = .ornament(star) }
            }
            ForEach(tree.familyOrnaments, id: \.objectID) { ornament in
                OrnamentChoiceRow(ornament: ornament, isSelected: choice == .ornament(ornament)) { choice = .ornament(ornament) }
            }
            if tree.star == nil && tree.familyOrnaments.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Bringing in the ornaments…").font(.system(size: 15)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, minHeight: 64)
            }
        }
    }
}

private struct OrnamentChoiceRow: View {
    @ObservedObject var ornament: Ornament
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        ChoiceRow(
            title: ornament.isStar ? "The Star" : ornament.name ?? "Ornament",
            subtitle: ornament.peopleSummary,
            isSelected: isSelected,
            action: action
        ) {
            if ornament.isStar {
                StarShape()
                    .fill(Theme.starGold)
                    .overlay(StarShape().stroke(Color(hex: 0xC9952A), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round)))
                    .frame(width: 40, height: 40)
            } else {
                Circle()
                    .fill(ornament.ornamentColor.gradient(diameter: 40))
                    .frame(width: 40, height: 40)
            }
        }
    }
}

struct JustLookingRow: View {
    var title = "Just looking"
    var subtitle = "See everything, without an ornament"
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        ChoiceRow(title: title, subtitle: subtitle, isSelected: isSelected, action: action) {
            Image(systemName: "eye")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.muted)
                .frame(width: 40, height: 40)
                .background(Color(hex: 0xE8DECD), in: Circle())
        }
    }
}

/// One tappable choice: picture, name, who's on it, and a navy check when picked.
struct ChoiceRow<Leading: View>: View {
    let title: String
    let subtitle: String
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let leading: Leading

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                leading
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Theme.navyButton)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 64)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(isSelected ? Theme.navyButton : Theme.cardBorder, lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct OrDivider: View {
    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Color(hex: 0xDCCFBB)).frame(height: 1)
            Text("or").font(.system(size: 13)).foregroundStyle(Theme.muted)
            Rectangle().fill(Color(hex: 0xDCCFBB)).frame(height: 1)
        }
    }
}

/// The little tree picture from the mockups (a stand-in until the real app icon).
struct MiniTreeIcon: View {
    let size: CGFloat

    var body: some View {
        Canvas { context, canvasSize in
            let k = canvasSize.width / 100
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
            func triangle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ color: Color) {
                var path = Path()
                path.addLines([a, b, c])
                path.closeSubpath()
                context.fill(path, with: .color(color))
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 4 * k, lineJoin: .round))
            }

            context.fill(Path(CGRect(origin: .zero, size: canvasSize)), with: .color(Color(hex: 0x14243A)))
            context.fill(Path(ellipseIn: CGRect(x: 40 * k, y: 9 * k, width: 20 * k, height: 20 * k)),
                         with: .color(Theme.starGold.opacity(0.22)))
            context.fill(Path(roundedRect: CGRect(x: 46 * k, y: 83 * k, width: 8 * k, height: 9 * k), cornerRadius: k),
                         with: .color(Theme.trunk))
            triangle(point(50, 52), point(20, 84), point(80, 84), Theme.treeDark)
            triangle(point(50, 36), point(28, 64), point(72, 64), Theme.treeMid)
            triangle(point(50, 24), point(36, 46), point(64, 46), Theme.treeLight)
            for (x, y) in [(44.0, 40.0), (56, 42), (38, 58), (62, 57), (31, 78), (57, 80), (69, 77)] {
                context.fill(Path(ellipseIn: CGRect(x: (x - 1.7) * k, y: (y - 1.7) * k, width: 3.4 * k, height: 3.4 * k)),
                             with: .color(Theme.warmLight))
            }
            let star: [(CGFloat, CGFloat)] = [
                (50, 11), (51.96, 16.3), (57.61, 16.53), (53.17, 20.03), (54.7, 25.47),
                (50, 22.33), (45.3, 25.47), (46.83, 20.03), (42.39, 16.53), (48.04, 16.3),
            ]
            var starPath = Path()
            starPath.addLines(star.map { point($0.0, $0.1) })
            starPath.closeSubpath()
            context.fill(starPath, with: .color(Theme.starGold))
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 12 / 52))
        .shadow(color: .black.opacity(0.4), radius: 8, y: 6)
        .accessibilityHidden(true)
    }
}
