import CoreData
import SwiftUI

/// Tree settings: name and look, family (invite, ornaments, members), "Replay the lights", switching trees,
/// and leaving (or, for the owner, deleting) the tree.
struct TreeSettingsView: View {
    @ObservedObject var tree: Tree
    let permissions: TreePermissions
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: [SortDescriptor(\Tree.createdAt)]) private var trees: FetchedResults<Tree>

    @State private var name = ""
    @State private var inviting = false
    @State private var confirmingLeave = false
    @State private var confirmingDelete = false
    @State private var confirmingDeleteAgain = false

    private var canEdit: Bool { permissions.canManageTree }
    private var persistence: PersistenceController { .shared }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tree name") {
                    TextField("Our Christmas Tree", text: $name)
                        .textInputAutocapitalization(.words)
                        .disabled(!canEdit)
                }

                Section("Look") {
                    Picker("Lights", selection: binding(\.lightsStyle)) {
                        Text("Warm white").tag(LightsStyle.warm)
                        Text("Multicolor").tag(LightsStyle.multicolor)
                    }
                    Picker("Style", selection: binding(\.treeStyle)) {
                        Text("Classic green").tag(TreeStyle.classic)
                        Text("Snow-dusted").tag(TreeStyle.snowDusted)
                    }
                    Toggle("Falling snow", isOn: binding(\.snowOn))
                }
                .disabled(!canEdit)

                Section("Family") {
                    if canEdit {
                        Button { inviting = true } label: {
                            Label("Invite Family", systemImage: "person.badge.plus")
                        }
                    }
                    if canEdit {
                        NavigationLink {
                            OrnamentsSettingsView(tree: tree)
                        } label: {
                            LabeledContent {
                                Text(verbatim: "\(tree.familyOrnaments.count)")
                            } label: {
                                Label("Ornaments", systemImage: "circle.grid.2x2")
                            }
                        }
                    }
                    NavigationLink {
                        MembersView(tree: tree)
                    } label: {
                        LabeledContent {
                            Text(verbatim: "\(tree.allMembers.count)")
                        } label: {
                            Label("Family Members", systemImage: "person.2")
                        }
                    }
                }

                Section {
                    Toggle("Play songs", isOn: Binding(
                        get: { !SongPlayer.shared.isMuted },
                        set: { SongPlayer.shared.setMuted(!$0) }
                    ))
                } header: {
                    Text("Music")
                } footer: {
                    Text("Each ornament\u{2019}s song plays when you open it. You can also tap the speaker on any ornament. Just for this \(UIDevice.current.model).")
                }

                Section {
                    Button("Replay the lights") {
                        if let treeID = tree.uuid {
                            RevealStore.replay(treeID: treeID)
                        }
                        dismiss()
                    }
                } footer: {
                    Text("Shows the dark tree and the \u{201C}Turn on the lights\u{201D} button again, on this Apple ID.")
                }

                if trees.count > 1 {
                    Section("Your trees") {
                        ForEach(trees, id: \.objectID) { other in
                            Button {
                                session.currentTreeID = other.uuid
                                dismiss()
                            } label: {
                                HStack {
                                    Text(other.name ?? "Christmas Tree").foregroundStyle(.primary)
                                    Spacer()
                                    if other == tree {
                                        Image(systemName: "checkmark").fontWeight(.semibold)
                                    }
                                }
                            }
                        }
                    }
                }

                Section {
                    if permissions.isOwner {
                        Button("Delete Tree", role: .destructive) { confirmingDelete = true }
                    } else {
                        Button("Leave Tree", role: .destructive) { confirmingLeave = true }
                    }
                } footer: {
                    if permissions.isOwner {
                        Text("Deletes every ornament, photo and video, for the whole family.")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
            .onAppear { name = tree.name ?? "" }
            .onDisappear(perform: save)
            .sheet(isPresented: $inviting) {
                InviteSheet(tree: tree)
            }
            .confirmationDialog(
                "Leave \(tree.name ?? "the tree")?",
                isPresented: $confirmingLeave,
                titleVisibility: .visible
            ) {
                Button("Leave Tree", role: .destructive) { remove(deleting: false) }
            } message: {
                Text("It will be removed from this \(UIDevice.current.model). The photos stay on the tree for everyone else, and you can rejoin with the invite link.")
            }
            .confirmationDialog(
                "Delete \(tree.name ?? "the tree")?",
                isPresented: $confirmingDelete,
                titleVisibility: .visible
            ) {
                Button("Delete Tree", role: .destructive) { confirmingDeleteAgain = true }
            } message: {
                Text("This deletes every ornament, photo and video for everyone in the family.")
            }
            .alert("Are you sure?", isPresented: $confirmingDeleteAgain) {
                Button("Delete Everything", role: .destructive) { remove(deleting: true) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The tree and all its photos and videos will be gone from every phone. This can\u{2019}t be undone.")
            }
        }
        // Said outright so a cream sheet opened from in here (like "Change ornament") can't leave Settings light.
        .preferredColorScheme(.dark)
    }

    private func binding<Value>(_ keyPath: ReferenceWritableKeyPath<Tree, Value>) -> Binding<Value> {
        Binding(
            get: { tree[keyPath: keyPath] },
            set: { tree[keyPath: keyPath] = $0 }
        )
    }

    private func save() {
        guard !tree.isDeleted, tree.managedObjectContext != nil else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if canEdit, !trimmed.isEmpty, trimmed != tree.name {
            tree.name = trimmed
            persistence.save()
            Task { await persistence.updateShareTitle(for: tree) }
        } else {
            persistence.save()
        }
    }

    private func remove(deleting: Bool) {
        let tree = tree
        dismiss()
        session.remove(tree, deleting: deleting)
    }
}
