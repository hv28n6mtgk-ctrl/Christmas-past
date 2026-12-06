import SwiftUI

/// Owner / co-owner: add an ornament for a family (a name and a color).
/// The family picks their cover photo, song and message later, from inside their ornament.
struct AddOrnamentSheet: View {
    @ObservedObject var tree: Tree
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var color: OrnamentColor = .red
    @FocusState private var nameFocused: Bool

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 28) {
                OrnamentBauble(
                    name: trimmedName.isEmpty ? "Name tag" : trimmedName,
                    color: color,
                    coverThumbnail: nil,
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
                        .onSubmit(add)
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

                Spacer()
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
            .background(Color(hex: 0xF7F1E6).ignoresSafeArea())
            .navigationTitle("New Ornament")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: add)
                        .fontWeight(.semibold)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear { nameFocused = true }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
    }

    private func add() {
        guard !trimmedName.isEmpty else { return }
        tree.addOrnament(named: trimmedName, color: color)
        PersistenceController.shared.save()
        dismiss()
    }
}
