import SwiftUI

/// "Your ornament": color, name tag, cover photo and family song, with a big preview on the night sky.
struct CustomizeOrnamentView: View {
    @ObservedObject var ornament: Ornament
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var color: OrnamentColor
    @State private var coverID: UUID?
    @State private var song: SongChoice?
    @State private var choosingCover = false
    @State private var choosingSong = false
    @FocusState private var nameFocused: Bool

    init(ornament: Ornament) {
        self.ornament = ornament
        _name = State(initialValue: ornament.name ?? "")
        _color = State(initialValue: ornament.ornamentColor)
        _coverID = State(initialValue: ornament.coverMediaID)
        _song = State(initialValue: ornament.song)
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
        GeometryReader { proxy in
            // Short phones (iPhone SE, mini) get a smaller preview so everything fits without scrolling.
            content(compact: proxy.size.height < 740)
        }
        .background(Theme.night.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.colorScheme, .light)
        .sheet(isPresented: $choosingCover) {
            CoverPickerSheet(media: media, coverID: $coverID)
        }
        .sheet(isPresented: $choosingSong) {
            SongPickerSheet(title: "Family Song", current: song) { song = $0 }
        }
    }

    private func content(compact: Bool) -> some View {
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
                .clearOfWindowControls()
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
                HeaderBauble(color: color, cover: previewCover?.thumbnail, size: compact ? 96 : 150, showsRing: false)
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
            .padding(.top, compact ? 8 : 20)
            .animation(.easeInOut(duration: 0.2), value: color)

            Spacer(minLength: compact ? 12 : 24)

            VStack(alignment: .leading, spacing: compact ? 14 : 20) {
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
                    SettingRow(title: "Cover photo", detail: media.isEmpty ? "Add photos to choose one" : "The picture inside the ornament")
                }
                .disabled(media.isEmpty)

                Button { choosingSong = true } label: {
                    SettingRow(title: "Family song", detail: song?.line ?? "Pick the song that plays when it opens")
                }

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
    }

    private func save() {
        if !name.trimmed.isEmpty { ornament.name = name.trimmed }
        ornament.ornamentColor = color
        ornament.coverMediaID = coverID
        if song?.catalogID != ornament.songCatalogID { ornament.song = song }
        PersistenceController.shared.save()
        dismiss()
    }
}

/// A tappable row from the customize mockup: title, a line under it, and a chevron.
private struct SettingRow: View {
    let title: String
    let detail: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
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
}

/// Pick which photo sits inside the ornament, or let it use the newest one.
struct CoverPickerSheet: View {
    let media: [MediaItem]
    @Binding var coverID: UUID?
    @Environment(\.dismiss) private var dismiss

    @State private var gridWidth: CGFloat = 0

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

                    LazyVGrid(columns: PhotoGrid.columns(forWidth: gridWidth), spacing: PhotoGrid.spacing) {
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
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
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
