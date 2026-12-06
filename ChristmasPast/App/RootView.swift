import CloudKit
import CoreData
import SwiftUI

/// Decides what to show: a spinner while checking iCloud, the sign-in help, the welcome screen,
/// or the tree.
struct RootView: View {
    @Environment(AppSession.self) private var session
    @FetchRequest(sortDescriptors: [SortDescriptor(\Tree.createdAt)]) private var trees: FetchedResults<Tree>

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            content
        }
        .preferredColorScheme(.dark)
        .task { await session.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
            Task { await session.refresh() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch session.accountStatus {
        case nil:
            ProgressView().tint(Theme.cream)
        case .available?:
            // Version 1 has one tree per person.
            if let tree = trees.first {
                NavigationStack {
                    TreeScreen(tree: tree)
                        .navigationDestination(for: Ornament.self) { OrnamentScreen(ornament: $0) }
                }
            } else {
                WelcomeView()
            }
        default:
            ICloudNeededView()
        }
    }
}

/// First open: create a tree, or wait for an invite link. (Placeholder look; replaced by the designed welcome.)
private struct WelcomeView: View {
    @Environment(AppSession.self) private var session
    @State private var isCreating = false

    var body: some View {
        VStack(spacing: 16) {
            Text("Christmas Past")
                .font(.system(size: 34, weight: .semibold, design: .serif))
            Text("Your family's photo tree")
                .foregroundStyle(Theme.mist)
            Button {
                Task { await createTree() }
            } label: {
                Text("Create a Tree").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.starGold)
            .foregroundStyle(Theme.ink)
            .disabled(isCreating)
            .padding(.top, 24)
            Text("Joining a tree? Open the invite link you were sent.")
                .font(.footnote)
                .foregroundStyle(Theme.mist)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Theme.cream)
        .padding(24)
    }

    private func createTree() async {
        isCreating = true
        defer { isCreating = false }
        Tree.create(named: "Our Christmas Tree", ownerID: session.userID, ownerName: nil)
        PersistenceController.shared.save()
    }
}

private struct ICloudNeededView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "icloud.slash").font(.largeTitle)
            Text("Sign in to iCloud").font(.title2.weight(.semibold))
            Text("Christmas Past keeps your family's photos in iCloud. Open Settings, tap your name, and sign in. Then make sure iCloud is turned on for Christmas Past.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.mist)
        }
        .foregroundStyle(Theme.cream)
        .padding(24)
    }
}

#Preview("Tree") {
    let persistence = PersistenceController(inMemory: true)
    #if DEBUG
    DemoData.seed(into: persistence, ornaments: 8)
    #endif
    let session = AppSession()
    session.accountStatus = .available
    session.userID = "demo-you"
    return RootView()
        .environment(\.managedObjectContext, persistence.container.viewContext)
        .environment(session)
}
