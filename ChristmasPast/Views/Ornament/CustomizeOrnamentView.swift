import SwiftUI

/// "Your ornament": color, name tag and cover photo, with a big preview on the night sky.
/// (The family song row arrives with the song picker.)
struct CustomizeOrnamentView: View {
    @ObservedObject var ornament: Ornament
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var color: OrnamentColor
    @State private var coverID: UUID?
    @State private var choosingCover = false
    @FocusState private var nameFocused: Bool

    init(ornament: Ornament) {
        self.ornament = ornament
        _name = State(initialValue: ornament.name ?? "")
        _color = State(initialValue: ornament.ornamentColor)
        _coverID = State(initialValue: ornament.coverMediaID)
    }

    private var media: [MediaItem] {
        ornament.allMedia.sorted { ($0.takenAt ?? .distantPast) > ($1.takenAt ?? .distantPast) }
    }

    /// What the cover will be once saved: the chosen one, or the newest photo.
    private var previewCover: MediaItem? {
        if let coverID, let chosen = media.first(where: { $0.uuid == coverID }) { return chosen }
        return media.first
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.cream)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .accessibilityLabel("Back")
                Spacer()
            }
            .overlay {
                Text("Your ornament")
                    .font(.system(size: 21, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.cream)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            VStack(spacing: 0) {
                HeaderBauble(color: color, cover: previewCover?.thumbnail, size: 150, showsRing: false)
                Text(name.trimmed.isEmpty ? "Name tag" : name.trimmed)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Theme.cream, in: RoundedRectangle(cornerRadius: 8))
                    .padding(.top, 10)
                    .padding(.horizontal, 40)
            }
            .padding(.top, 20)
            .animation(.easeInOut(duration: 0.2), value: color)

            Spacer(minLength: 24)

            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Ornament color").font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 12) {
                        ForEach(OrnamentColor.allCases) { option in
                            Button { color = option } label: {
                                Circle()
                                    .fill(option.gradient(diameter: 44))
                                    .frame(width: 44, height: 44)
                                    .overlay(Circle().stroke(Theme.ink, lineWidth: color == option ? 2.5 : 0).padding(-4))
                            }
                            .accessibilityLabel(option.label)
                            .accessibilityAddTraits(color == option ? .isSelected : [])
                        }
                    }
                    .padding(.leading, 4)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Name on the tag").font(.system(size: 14, weight: .semibold))
                    TextField("e.g. Sarah & Mike", text: $name)
                        .font(.system(size: 16))
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($nameFocused)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.fieldBorder))
                }

                Button { choosingCover = true } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Cover photo")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Text(media.isEmpty ? "Add photos to choose one" : "The picture inside the ornament")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))
                }
                .disabled(media.isEmpty)

                Button(action: save) {
                    Text("Save")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.headerText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.navyButton, in: RoundedRectangle(cornerRadius: 14))
                }
                .padding(.top, 4)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                    .fill(Theme.page)
                    .ignoresSafeArea(edges: .bottom)
            )
        }
        .background(Theme.night.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.colorScheme, .light)
        .sheet(isPresented: $choosingCover) {
            CoverPickerSheet(media: media, coverID: $coverID)
        }
    }

    private func save() {
        if !name.trimmed.isEmpty { ornament.name = name.trimmed }
        ornament.ornamentColor = color
        ornament.coverMediaID = coverID
        PersistenceController.shared.save()
        dismiss()
    }
}

/// Pick which photo sits inside the ornament, or let it use the newest one.
struct CoverPickerSheet: View {
    let media: [MediaItem]
    @Binding var coverID: UUID?
    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Button {
                        coverID = nil
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Newest photo").font(.system(size: 15, weight: .semibold))
                                Text("Changes as you add more").font(.system(size: 13)).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            if coverID == nil {
                                Image(systemName: "checkmark").font(.system(size: 16, weight: .bold))
                            }
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))
                    }

                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(media, id: \.objectID) { item in
                            MediaTile(item: item, isSelecting: false, isSelected: false)
                                .overlay {
                                    if coverID != nil && item.uuid == coverID {
                                        RoundedRectangle(cornerRadius: 6).stroke(Theme.ink, lineWidth: 3)
                                    }
                                }
                                .overlay(alignment: .topTrailing) {
                                    if coverID != nil && item.uuid == coverID {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 22, weight: .semibold))
                                            .symbolRenderingMode(.palette)
                                            .foregroundStyle(.white, Theme.ink)
                                            .padding(6)
                                    }
                                }
                                .onTapGesture {
                                    coverID = item.uuid
                                    dismiss()
                                }
                        }
                    }
                }
                .padding(16)
            }
            .background(Theme.page.ignoresSafeArea())
            .navigationTitle("Cover Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
    }
}
