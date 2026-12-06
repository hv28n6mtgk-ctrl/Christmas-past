import CloudKit
import CoreData
import SwiftUI

/// Temporary home screen for the first build: checks iCloud, lets you create a tree, and shows
/// what synced. The real Welcome and Tree screens (from the mockup) replace this.
struct RootView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\Tree.createdAt)]) private var trees: FetchedResults<Tree>

    @State private var accountStatus: CKAccountStatus?
    @State private var isCreating = false

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            content
                .foregroundStyle(Theme.cream)
                .padding(24)
        }
        .task { accountStatus = await CloudIdentity.accountStatus() }
        .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
            Task { accountStatus = await CloudIdentity.accountStatus() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch accountStatus {
        case nil:
            ProgressView().tint(Theme.cream)
        case .available?:
            if let tree = trees.first {
                TreeSummary(tree: tree)
            } else {
                welcome
            }
        default:
            iCloudNeeded
        }
    }

    private var welcome: some View {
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
    }

    private var iCloudNeeded: some View {
        VStack(spacing: 12) {
            Image(systemName: "icloud.slash").font(.largeTitle)
            Text("Sign in to iCloud").font(.title2.weight(.semibold))
            Text("Christmas Past keeps your family's photos in iCloud. Open Settings, tap your name, and sign in. Then make sure iCloud is turned on for Christmas Past.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.mist)
        }
    }

    private func createTree() async {
        isCreating = true
        defer { isCreating = false }
        let userID = try? await CloudIdentity.currentUserID()
        Tree.create(named: "Our Christmas Tree", ownerID: userID, ownerName: nil)
        PersistenceController.shared.save()
    }
}

private struct TreeSummary: View {
    @ObservedObject var tree: Tree

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tree.name ?? "Our Christmas Tree")
                .font(.system(size: 28, weight: .semibold, design: .serif))
            Text("\(tree.familyOrnaments.count) ornaments · \(tree.allMembers.count) people")
                .foregroundStyle(Theme.mist)
            Text("Build check: the real tree screen comes next.")
                .font(.footnote)
                .foregroundStyle(Theme.mist)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    RootView()
        .environment(\.managedObjectContext, PersistenceController(inMemory: true).container.viewContext)
}
