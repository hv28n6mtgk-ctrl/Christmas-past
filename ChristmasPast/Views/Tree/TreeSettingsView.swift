import SwiftUI

/// Tree settings: the parts that change how the tree looks, plus "Replay the lights".
/// Family members, ornament order and leaving the tree come in a later step.
struct TreeSettingsView: View {
    @ObservedObject var tree: Tree
    /// Owner and co-owners can change the tree. Everyone can replay their own reveal.
    let canEdit: Bool
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""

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
        }
    }

    private func binding<Value>(_ keyPath: ReferenceWritableKeyPath<Tree, Value>) -> Binding<Value> {
        Binding(
            get: { tree[keyPath: keyPath] },
            set: { tree[keyPath: keyPath] = $0 }
        )
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if canEdit, !trimmed.isEmpty, trimmed != tree.name {
            tree.name = trimmed
        }
        PersistenceController.shared.save()
    }
}
