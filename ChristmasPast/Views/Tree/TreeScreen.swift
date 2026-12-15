import CoreData
import SwiftUI

/// The home screen: the family's tree against the night sky.
/// The first time someone opens a tree it starts dark, with a "Turn on the lights" button.
struct TreeScreen: View {
    @ObservedObject var tree: Tree
    @Environment(AppSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var reveal = RevealState.lit
    @State private var showingAddOrnament = false
    @State private var showingSettings = false
    @State private var showingInvite = false
    @State private var sync = SyncMonitor.shared

    private var persistence: PersistenceController { .shared }

    private var permissions: TreePermissions {
        tree.permissions(forUserID: session.userID, isOwner: persistence.isOwner(of: tree))
    }

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                TreeScene(
                    tree: tree,
                    myOrnament: permissions.me?.ornament,
                    reveal: reveal,
                    reduceMotion: reduceMotion
                )
                footer
            }

            if tree.snowOn {
                SnowfallView(reduceMotion: reduceMotion).ignoresSafeArea()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            // Back on the tree: the ornament's song stops.
            SongPlayer.shared.close()
            setUpReveal()
        }
        // After the screen is up, not while it's appearing: that can be in the middle of saving the join.
        .task { tidyMyMembership() }
        .onChange(of: tree.uuid) { setUpReveal() }
        .sheet(isPresented: $showingAddOrnament) {
            OrnamentEditorSheet(tree: tree)
        }
        .sheet(isPresented: $showingSettings, onDismiss: setUpReveal) {
            TreeSettingsView(tree: tree, permissions: permissions)
        }
        .sheet(isPresented: $showingInvite) {
            InviteSheet(tree: tree)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(tree.name ?? "Our Christmas Tree")
                    .font(.system(size: 27, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.cream)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(ornamentCountText)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.mist)
            }
            Spacer(minLength: 12)
            // Always laid out (hidden while dark) so the title doesn't jump when they appear.
            HStack(spacing: 10) {
                if permissions.canManageTree {
                    Menu {
                        if tree.canAddOrnament {
                            Button("Add an Ornament", systemImage: "plus.circle") { showingAddOrnament = true }
                        }
                        Button("Invite Family", systemImage: "person.badge.plus") { showingInvite = true }
                    } label: {
                        CircleButton.circle(systemImage: "plus")
                    }
                    .accessibilityLabel("Add an ornament or invite family")
                }
                CircleButton(systemImage: "slider.horizontal.3", label: "Tree settings") { showingSettings = true }
            }
            .opacity(reveal.tagsShown ? 1 : 0)
            .disabled(!reveal.tagsShown)
        }
        .clearOfWindowControls(resize: true)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var ornamentCountText: String {
        let count = tree.familyOrnaments.count
        return count == 1 ? "1 ornament" : "\(count) ornaments"
    }

    // MARK: - Footer

    private var footer: some View {
        ZStack {
            if reveal.isDark {
                Button(action: turnOnLights) {
                    Label("Turn on the lights", systemImage: "power")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 28)
                        .frame(height: 52)
                        .background(Theme.starGold, in: Capsule())
                        .shadow(color: Theme.starGold.opacity(0.45), radius: 12)
                }
                .transition(.opacity)
            } else if let activity = sync.activity {
                SyncNote(activity: activity)
                    .opacity(reveal.hintShown ? 1 : 0)
                    .transition(.opacity)
            } else {
                Text(tree.familyOrnaments.isEmpty && permissions.canManageTree
                     ? "Tap + to add an ornament for each family"
                     : "Tap an ornament or the star to open it")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.mist)
                    .multilineTextAlignment(.center)
                    .opacity(reveal.hintShown ? 1 : 0)
            }
        }
        .frame(height: 64)
        .animation(.easeInOut(duration: 0.4), value: sync.activity)
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    // MARK: - Membership

    /// Small repairs to this person's own rows: the owner's ID if it was missing when the tree was made,
    /// and a second row if they joined on two phones at the same moment.
    private func tidyMyMembership() {
        guard let userID = session.userID else { return }
        if permissions.isOwner, let owner = tree.owner, owner.userID == nil {
            owner.userID = userID
        }
        tree.removeDuplicateMembers(for: userID)
        persistence.save()
    }

    // MARK: - Reveal

    private func setUpReveal() {
        guard let treeID = tree.uuid, !RevealStore.hasTurnedOnLights(treeID: treeID) else {
            reveal = .lit
            return
        }
        reveal = .dark
    }

    private func turnOnLights() {
        if let treeID = tree.uuid {
            RevealStore.markLightsOn(treeID: treeID)
        }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.4)) { reveal = .lit }
            return
        }
        // Timing from the approved mockup: bulbs pop on bottom to top, then the ornaments brighten,
        // the name tags appear, the star lights last, and the hint fades in.
        reveal.litAt = Date()
        withAnimation(.easeInOut(duration: 1).delay(0.3)) { reveal.garlandBright = true }
        withAnimation(.easeInOut(duration: 1).delay(1.3)) { reveal.ornamentsBright = true }
        withAnimation(.easeOut(duration: 0.8).delay(2.1)) { reveal.tagsShown = true }
        withAnimation(.easeInOut(duration: 0.8).delay(2.6)) { reveal.starLit = true }
        withAnimation(.easeIn(duration: 0.8).delay(3.2)) { reveal.hintShown = true }
    }
}

/// "Still downloading photos…" while iCloud fills in the tree, so missing pieces don't look lost.
private struct SyncNote: View {
    let activity: SyncMonitor.Activity

    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
                .tint(Theme.mist)
            Text(activity == .downloading ? "Still downloading photos from iCloud\u{2026}" : "Still uploading your photos to iCloud\u{2026}")
                .font(.system(size: 14))
                .foregroundStyle(Theme.mist)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Which parts of the tree are lit. Each part switches on at its own moment during the reveal.
struct RevealState: Equatable {
    var litAt: Date?
    var garlandBright: Bool
    var ornamentsBright: Bool
    var tagsShown: Bool
    var starLit: Bool
    var hintShown: Bool

    var isDark: Bool { litAt == nil }

    static let dark = RevealState(litAt: nil, garlandBright: false, ornamentsBright: false, tagsShown: false, starLit: false, hintShown: false)
    static let lit = RevealState(litAt: .distantPast, garlandBright: true, ornamentsBright: true, tagsShown: true, starLit: true, hintShown: true)
}

/// The drawing itself, scaled from the 390×640 design to fit the space it's given.
private struct TreeScene: View {
    @ObservedObject var tree: Tree
    let myOrnament: Ornament?
    let reveal: RevealState
    let reduceMotion: Bool

    @State private var nameRevision = 0

    private func tagName(for ornament: Ornament) -> String {
        HangingOrnament.tagName(for: ornament, isMine: ornament == myOrnament)
    }

    var body: some View {
        GeometryReader { geometry in
            let design = TreeGeometry.size
            let s = min(geometry.size.width / design.width, geometry.size.height / design.height)
            let _ = nameRevision  // measure the tags again when someone renames an ornament
            let ornaments = tree.familyOrnaments
            let layout = OrnamentLayout(count: ornaments.count)
            let tags = layout.tagSpans(for: ornaments.map { tagName(for: $0) })

            ZStack(alignment: .topLeading) {
                TreeArtView(style: tree.treeStyle)
                GarlandShape()
                    .stroke(Theme.garland, style: StrokeStyle(lineWidth: 3 * s, lineCap: .round, dash: [0.5 * s, 7 * s]))
                    .opacity(reveal.garlandBright ? 0.9 : 0.3)
                TreeLightsView(style: tree.lightsStyle, litAt: reveal.litAt, reduceMotion: reduceMotion)

                ForEach(Array(zip(ornaments, layout.slots).enumerated()), id: \.element.0.objectID) { index, item in
                    let (ornament, slot) = item
                    NavigationLink(value: ornament) {
                        HangingOrnament(
                            ornament: ornament,
                            isMine: ornament == myOrnament,
                            size: layout.baubleSize * s,
                            tagFontSize: layout.tagFontSize * s,
                            maxTagWidth: tags[index].width * s,
                            tagOffset: tags[index].offset * s,
                            reveal: reveal
                        )
                    }
                    .buttonStyle(PressableStyle())
                    .position(x: slot.center.x * s, y: slot.center.y * s)
                    .accessibilityLabel(ornament == myOrnament ? "Open your ornament" : "Open \(ornament.name ?? "this") ornament")
                }

                if let star = tree.star {
                    NavigationLink(value: star) {
                        TreeStarView(isLit: reveal.starLit, size: TreeGeometry.starSize * s)
                    }
                    .buttonStyle(PressableStyle())
                    .position(x: TreeGeometry.starCenter.x * s, y: TreeGeometry.starCenter.y * s)
                    .accessibilityLabel("Open the star")
                }
            }
            .frame(width: design.width * s, height: design.height * s)
            .disabled(reveal.isDark)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // Tag widths depend on every name in a row, so a rename (here or from another phone) re-measures them.
        // Only this screen's own context: iCloud's syncing posts the same notification from background threads.
        .onReceive(NotificationCenter.default.publisher(for: .NSManagedObjectContextObjectsDidChange, object: tree.managedObjectContext)) { note in
            let changed = [NSUpdatedObjectsKey, NSRefreshedObjectsKey].flatMap { note.userInfo?[$0] as? Set<NSManagedObject> ?? [] }
            if changed.contains(where: { $0 is Ornament }) { nameRevision += 1 }
        }
    }
}

private struct CircleButton: View {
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
            .foregroundStyle(Theme.cream)
            .frame(width: 44, height: 44)
            .background(.white.opacity(0.08), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.18), lineWidth: 1))
    }
}

/// One bauble on the tree. Watches its ornament so a new cover photo or name shows up right away.
private struct HangingOrnament: View {
    @ObservedObject var ornament: Ornament
    let isMine: Bool
    let size: CGFloat
    let tagFontSize: CGFloat
    let maxTagWidth: CGFloat
    let tagOffset: CGFloat
    let reveal: RevealState

    /// Your own ornament just says "You", so you can find it.
    static func tagName(for ornament: Ornament, isMine: Bool) -> String {
        isMine ? "You" : (ornament.name ?? "")
    }

    var body: some View {
        OrnamentBauble(
            name: Self.tagName(for: ornament, isMine: isMine),
            color: ornament.ornamentColor,
            coverThumbnail: ornament.coverItem?.thumbnail,
            size: size,
            tagFontSize: tagFontSize,
            maxTagWidth: maxTagWidth,
            tagOffset: tagOffset,
            isMine: isMine,
            isBright: reveal.ornamentsBright,
            showsTag: reveal.tagsShown
        )
    }
}

/// A gentle squeeze when an ornament or the star is tapped.
private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
