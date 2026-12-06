import CoreData
import PhotosUI
import SwiftUI

/// Inside an ornament (or the star): colored header, the family's message, and the gallery by Christmas year.
struct OrnamentScreen: View {
    @ObservedObject var ornament: Ornament
    @FetchRequest private var media: FetchedResults<MediaItem>

    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.managedObjectContext) private var context

    @State private var importer = ImportProgress()
    @State private var showingPicker = false
    @State private var picks: [PhotosPickerItem] = []
    @State private var viewing: MediaItem?
    @State private var editingMessage = false
    @State private var customizing = false
    @State private var isSelecting = false
    @State private var selection: Set<NSManagedObjectID> = []
    @State private var confirmingDelete = false
    @State private var pickingSong = false
    @State private var playingYears = false
    @State private var windowControlsWidth: CGFloat = 0

    private let persistence = PersistenceController.shared

    init(ornament: Ornament) {
        self.ornament = ornament
        _media = FetchRequest(
            sortDescriptors: [
                SortDescriptor(\MediaItem.christmasYear, order: .reverse),
                SortDescriptor(\MediaItem.takenAt, order: .reverse),
            ],
            predicate: NSPredicate(format: "ornament == %@", ornament),
            animation: .default
        )
    }

    private var permissions: TreePermissions? {
        ornament.tree.map { $0.permissions(forUserID: session.userID, isOwner: persistence.isOwner(of: $0)) }
    }

    private var canEdit: Bool { permissions?.canEdit(ornament) ?? false }

    private var headerColor: Color {
        ornament.isStar ? Theme.night : ornament.ornamentColor.headerColor
    }

    private var hasMessage: Bool {
        !(ornament.familyMessage ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The star's photos for "Play Through the Years", oldest first.
    private var slideshowPhotos: [MediaItem] {
        ornament.isStar ? YearsSlideshow.order(Array(media)) : []
    }

    private var sections: [GallerySection] {
        var result: [GallerySection] = []
        for item in media {
            let year = Int(item.christmasYear)
            if result.last?.year == year {
                result[result.count - 1].items.append(item)
            } else {
                result.append(GallerySection(year: year, items: [item]))
            }
        }
        return result
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                OrnamentHeader(
                    ornament: ornament,
                    color: headerColor,
                    canEdit: canEdit,
                    hasMedia: !media.isEmpty,
                    bottomPadding: hasMessage || canEdit ? 48 : 28,
                    windowControlsWidth: windowControlsWidth,
                    onBack: { dismiss() },
                    onCustomize: { customizing = true },
                    onPickSong: { pickingSong = true },
                    onSelect: { withAnimation { isSelecting = true } }
                )

                if hasMessage || canEdit {
                    MessageCard(ornament: ornament, canEdit: canEdit) { editingMessage = true }
                        .padding(.horizontal, 16)
                        .padding(.top, -28)
                }

                if ornament.isStar && slideshowPhotos.count >= 2 {
                    PlayYearsButton(photos: slideshowPhotos) { playingYears = true }
                        .padding(.top, hasMessage || canEdit ? 20 : 4)
                }

                if media.isEmpty {
                    emptyGallery
                } else {
                    GalleryView(
                        sections: sections,
                        isSelecting: isSelecting,
                        selection: $selection,
                        onOpen: { viewing = $0 }
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .readWindowControlsWidth(into: $windowControlsWidth)
        .background(Theme.page.ignoresSafeArea())
        .overlay(alignment: .top) {
            // Keeps the status bar on the header color while the page scrolls under it.
            Color.clear.frame(height: 0).background(headerColor)
        }
        .overlay(alignment: .bottom) { bottomBar }
        .environment(\.colorScheme, .light)
        .toolbar(.hidden, for: .navigationBar)
        .photosPicker(
            isPresented: $showingPicker,
            selection: $picks,
            matching: .any(of: [.images, .videos]),
            preferredItemEncoding: .current
        )
        .onChange(of: picks) { _, newPicks in
            guard !newPicks.isEmpty else { return }
            importer.add(newPicks, to: ornament, userID: session.userID, userName: permissions?.me?.displayName)
            picks = []
        }
        .alert(
            importer.problems.count == 1 ? "1 couldn't be added" : "\(importer.problems.count) couldn't be added",
            isPresented: Binding(get: { !importer.problems.isEmpty }, set: { if !$0 { importer.problems = [] } })
        ) {
            Button("OK") { importer.problems = [] }
        } message: {
            Text(Array(NSOrderedSet(array: importer.problems)).compactMap { $0 as? String }.joined(separator: "\n\n"))
        }
        .confirmationDialog(
            selection.count == 1 ? "Delete 1 item?" : "Delete \(selection.count) items?",
            isPresented: $confirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive, action: deleteSelection)
        } message: {
            Text("They'll be removed from this ornament for everyone.")
        }
        .sheet(isPresented: $editingMessage) {
            MessageEditorSheet(ornament: ornament)
        }
        .navigationDestination(isPresented: $customizing) {
            CustomizeOrnamentView(ornament: ornament)
        }
        .fullScreenCover(item: $viewing) { start in
            MediaViewer(items: Array(media), start: start, ornament: ornament, canEdit: canEdit)
        }
        .fullScreenCover(isPresented: $playingYears) {
            YearsSlideshow(photos: slideshowPhotos)
        }
        .sheet(isPresented: $pickingSong) {
            SongPickerSheet(
                title: ornament.isStar ? "The Star\u{2019}s Song" : "Family Song",
                current: ornament.song
            ) { choice in
                ornament.song = choice
                persistence.save()
            }
        }
        // The open ornament's song plays (TreeScreen stops it when you're back on the tree).
        .onAppear { SongPlayer.shared.open(ornament.song) }
        .onChange(of: ornament.songCatalogID) { SongPlayer.shared.open(ornament.song) }
        // Someone deleted this ornament (here or on another phone): back to the tree.
        .onReceive(NotificationCenter.default.publisher(for: .NSManagedObjectContextObjectsDidChange, object: context)) { _ in
            if ornament.isDeleted || ornament.managedObjectContext == nil { dismiss() }
        }
        .onChange(of: media.count) { _, count in
            if count == 0 { isSelecting = false }
        }
    }

    // MARK: - Pieces

    private var emptyGallery: some View {
        VStack(spacing: 10) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.muted.opacity(0.7))
            Text("No photos yet")
                .font(.system(size: 21, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.ink)
            if canEdit {
                Text("Add your Christmas photos and videos.\nThey'll sort themselves by year.")
                    .font(.system(size: 15))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .padding(.horizontal, 32)
    }

    @ViewBuilder
    private var bottomBar: some View {
        if isSelecting {
            HStack {
                Button("Cancel") {
                    withAnimation {
                        isSelecting = false
                        selection = []
                    }
                }
                .foregroundStyle(Theme.ink)
                Spacer()
                Text(selection.isEmpty ? "Tap to select" : "\(selection.count) selected")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Button("Delete", role: .destructive) { confirmingDelete = true }
                    .foregroundStyle(selection.isEmpty ? Theme.muted : Color(hex: 0xB3261E))
                    .disabled(selection.isEmpty)
            }
            .font(.system(size: 16, weight: .semibold))
            .padding(.horizontal, 20)
            .frame(height: 56)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.cardBorder))
            .shadow(color: Color(hex: 0x3C2814).opacity(0.12), radius: 12, y: 6)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else if importer.isRunning {
            HStack(spacing: 10) {
                ProgressView().tint(Theme.headerText)
                Text("Adding \(importer.current) of \(importer.total)…")
                    .font(.system(size: 16, weight: .semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(Theme.headerText)
            .padding(.horizontal, 26)
            .frame(height: 52)
            .background(headerColor, in: Capsule())
            .shadow(color: .black.opacity(0.25), radius: 10, y: 8)
            .padding(.bottom, 8)
        } else if canEdit {
            Button { showingPicker = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus").font(.system(size: 17, weight: .bold))
                    Text("Add photos or videos").font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(Theme.headerText)
                .padding(.horizontal, 26)
                .frame(height: 52)
                .background(headerColor, in: Capsule())
                .shadow(color: headerColor.opacity(0.45), radius: 10, y: 8)
            }
            .padding(.bottom, 8)
        }
    }

    private func deleteSelection() {
        for id in selection {
            guard let item = try? context.existingObject(with: id) as? MediaItem else { continue }
            if item.uuid == ornament.coverMediaID { ornament.coverMediaID = nil }
            context.delete(item)
        }
        persistence.save()
        selection = []
        withAnimation { isSelecting = false }
    }
}

struct GallerySection {
    let year: Int
    var items: [MediaItem]

    var title: String { year > 0 ? "Christmas \(String(year))" : "Undated" }

    /// "6 photos & videos", "3 photos", "1 video"…
    var countText: String {
        let videos = items.filter { $0.mediaKind == .video }.count
        let photos = items.count - videos
        if photos > 0 && videos > 0 { return "\(items.count) photos & videos" }
        if videos > 0 { return videos == 1 ? "1 video" : "\(videos) videos" }
        return photos == 1 ? "1 photo" : "\(photos) photos"
    }
}

/// The star's big gold "Play Through the Years" button, with the years it covers.
private struct PlayYearsButton: View {
    let photos: [MediaItem]
    let action: () -> Void

    private var detail: String {
        let count = "\(photos.count) photos"
        if let range = YearsSlideshow.yearRange(photos) { return "Christmas \(range) \u{00B7} \(count)" }
        return count
    }

    var body: some View {
        VStack(spacing: 8) {
            Button(action: action) {
                Label("Play Through the Years", systemImage: "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 28)
                    .frame(height: 52)
                    .background(Theme.starGold, in: Capsule())
                    .shadow(color: Color(hex: 0xB07D12).opacity(0.35), radius: 10, y: 6)
            }
            Text(detail)
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }
}
