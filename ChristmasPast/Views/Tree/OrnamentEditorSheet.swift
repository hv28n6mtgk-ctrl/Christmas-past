import SwiftUI

/// Owner / co-owner: add an ornament for a family (a name and a color), or change or delete one.
/// The family picks their cover photo, song and message themselves, from inside their ornament.
struct OrnamentEditorSheet: View {
    @ObservedObject var tree: Tree
    /// Nil to add a new ornament.
    var ornament: Ornament?

    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var color: OrnamentColor
    @State private var confirmingDelete = false
    @FocusState private var nameFocused: Bool

    init(tree: Tree, ornament: Ornament? = nil) {
        self.tree = tree
        self.ornament = ornament
        _name = State(initialValue: ornament?.name ?? "")
        _color = State(initialValue: ornament?.ornamentColor ?? .red)
    }

    private var isNew: Bool { ornament == nil }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 28) {
                OrnamentBauble(
                    name: trimmedName.isEmpty ? "Name tag" : trimmedName,
                    color: color,
                    coverThumbnail: ornament?.coverItem?.thumbnail,
                    size: 84,
                    tagFontSize: 14,
                    maxTagWidth: 220,
                    isMine: false,
                    isBright: true,
                    showsTag: true
                )
                .padding(.top, 26)
                .padding(.bottom, 44)
                .frame(maxWidth: .infinity)
                .background(Theme.night, in: RoundedRectangle(cornerRadius: 16))  // as it'll look on the tree

                VStack(alignment: .leading, spacing: 8) {
                    Text("Name tag").font(.subheadline.weight(.semibold))
                    TextField("e.g. Sarah & Mike", text: $name)
                        .textInputAutocapitalization(.words)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                        .padding(12)
                        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.ink.opacity(0.15)))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Color").font(.subheadline.weight(.semibold))
                    HStack(spacing: 12) {
                        ForEach(OrnamentColor.allCases) { option in
                            Button {
                                color = option
                            } label: {
                                Circle()
                                    .fill(option.gradient(diameter: 40))
                                    .frame(width: 40, height: 40)
                                    .overlay(Circle().stroke(Theme.ink, lineWidth: color == option ? 3 : 0).padding(-4))
                            }
                            .accessibilityLabel(option.label)
                            .accessibilityAddTraits(color == option ? .isSelected : [])
                        }
                    }
                }

                if let ornament {
                    Text("\(ornament.peopleSummary) \u{00B7} \(ornament.mediaCountText)")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                if ornament != nil {
                    Button(role: .destructive) { confirmingDelete = true } label: {
                        Text("Delete Ornament")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color(hex: 0xB3261E))
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0xE8C9C5)))
                    }
                    // On the button, so the question pops up from it.
                    .confirmationDialog(
                        "Delete \(ornament?.name ?? "this ornament")?",
                        isPresented: $confirmingDelete,
                        titleVisibility: .visible
                    ) {
                        Button("Delete Ornament", role: .destructive, action: delete)
                    } message: {
                        Text(deleteMessage)
                    }
                }
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
            .background(Theme.page.ignoresSafeArea())
            .navigationTitle(isNew ? "New Ornament" : "Edit Ornament")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear { if isNew { nameFocused = true } }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
    }

    /// Says exactly what goes, and what happens to the people on it.
    private var deleteMessage: String {
        guard let ornament else { return "" }
        let count = ornament.allMedia.count
        let media = switch count {
        case 0: "It has no photos yet."
        case 1: "Its 1 photo or video will be deleted for everyone."
        default: "Its \(count) photos and videos will be deleted for everyone."
        }
        let names = ornament.people.map(\.name)
        guard !names.isEmpty else { return media + " This can\u{2019}t be undone." }
        let who = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " and " + names.last!
        return media + " \(who) will stay on the tree, just looking. This can\u{2019}t be undone."
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }
        if let ornament {
            if ornament.name != trimmedName { ornament.name = trimmedName }
            if ornament.ornamentColor != color { ornament.ornamentColor = color }
        } else {
            tree.addOrnament(named: trimmedName, color: color)
        }
        PersistenceController.shared.save()
        dismiss()
    }

    private func delete() {
        guard let ornament else { return }
        tree.deleteOrnament(ornament)
        PersistenceController.shared.save()
        dismiss()
    }
}

extension Ornament {
    /// "12 photos", "1 photo", "No photos yet" (videos count as photos here, to keep it short).
    var mediaCountText: String {
        switch allMedia.count {
        case 0: "No photos yet"
        case 1: "1 photo"
        default: "\(allMedia.count) photos"
        }
    }
}
