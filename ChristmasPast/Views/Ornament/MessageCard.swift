import SwiftUI

/// "Our message": a note from the family, shown like a card tucked under the header.
struct MessageCard: View {
    @ObservedObject var ornament: Ornament
    let canEdit: Bool
    let onEdit: () -> Void

    private var message: String? { ornament.familyMessage?.trimmed.nilIfEmpty }
    private var signature: String? { ornament.messageSignature?.trimmed.nilIfEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Our message")
                .textCase(.uppercase)
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.72)
                .foregroundStyle(Theme.brown)
                .accessibilityAddTraits(.isHeader)

            if let message {
                Text(message)
                    .font(.system(size: 19, design: .serif).italic())
                    .lineSpacing(4)
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 10)
                    .padding(.bottom, signature == nil ? 0 : 10)
                    .fixedSize(horizontal: false, vertical: true)
                if let signature {
                    Text(signature)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.signature)
                }
            } else {
                Button(action: onEdit) {
                    Text("Write a message from your family.")
                        .font(.system(size: 17, design: .serif).italic())
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18))
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.cardBorder))
        .shadow(color: Color(hex: 0x3C2814).opacity(0.08), radius: 10, y: 8)
        .overlay(alignment: .topTrailing) {
            if canEdit {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.brown)
                        .frame(width: 44, height: 44)
                }
                .padding(6)
                .accessibilityLabel("Edit message")
            }
        }
    }
}

/// Write or edit the family message and how it's signed.
struct MessageEditorSheet: View {
    @ObservedObject var ornament: Ornament
    @Environment(\.dismiss) private var dismiss

    @State private var message: String
    @State private var signature: String
    @FocusState private var messageFocused: Bool

    init(ornament: Ornament) {
        self.ornament = ornament
        _message = State(initialValue: ornament.familyMessage ?? "")
        _signature = State(initialValue: ornament.messageSignature ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Message").font(.system(size: 14, weight: .semibold))
                        TextEditor(text: $message)
                            .font(.system(size: 19, design: .serif).italic())
                            .focused($messageFocused)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 170)
                            .padding(10)
                            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.fieldBorder))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Signed").font(.system(size: 14, weight: .semibold))
                        TextField("e.g. Sarah, Mike & the kids", text: $signature)
                            .textInputAutocapitalization(.words)
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.fieldBorder))
                    }
                }
                .padding(20)
            }
            .foregroundStyle(Theme.ink)
            .background(Theme.page.ignoresSafeArea())
            .navigationTitle("Our Message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).fontWeight(.semibold)
                }
            }
            .onAppear { messageFocused = message.isEmpty }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
    }

    private func save() {
        ornament.familyMessage = message.trimmed.nilIfEmpty
        ornament.messageSignature = signature.trimmed.nilIfEmpty
        PersistenceController.shared.save()
        dismiss()
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
