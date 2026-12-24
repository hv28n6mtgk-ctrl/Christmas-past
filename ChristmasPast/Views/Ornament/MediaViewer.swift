import AVKit
import CoreData
import SwiftUI
import UIKit

/// Full-screen photos and videos: swipe between them, pinch to zoom, videos play,
/// Save to Photos for everyone. People who can edit the ornament also get caption, year, cover and delete.
struct MediaViewer: View {
    @ObservedObject var ornament: Ornament
    let canEdit: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.managedObjectContext) private var context

    @State private var items: [MediaItem]
    @State private var currentID: NSManagedObjectID
    @State private var chromeVisible = true
    @State private var saving = false
    @State private var toast: String?
    @State private var errorMessage: String?
    @State private var editingCaption = false
    @State private var captionDraft = ""
    @State private var changingYear = false
    @State private var confirmingDelete = false

    init(items: [MediaItem], start: MediaItem, ornament: Ornament, canEdit: Bool) {
        self.ornament = ornament
        self.canEdit = canEdit
        _items = State(initialValue: items)
        _currentID = State(initialValue: start.objectID)
    }

    private var current: MediaItem? { items.first { $0.objectID == currentID } }

    var body: some View {
        GeometryReader { geometry in
            TabView(selection: $currentID) {
                ForEach(items, id: \.objectID) { item in
                    Group {
                        switch item.mediaKind {
                        case .photo:
                            PhotoPage(item: item) { withAnimation(.easeOut(duration: 0.2)) { chromeVisible.toggle() } }
                        case .video:
                            VideoPage(item: item, isCurrent: item.objectID == currentID, insets: geometry.safeAreaInsets)
                        }
                    }
                    .tag(item.objectID)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
        }
        .background(Color.black.ignoresSafeArea())
        .overlay(alignment: .top) {
            if chromeVisible { topBar.transition(.opacity) }
        }
        .overlay(alignment: .bottom) {
            if chromeVisible { bottomBar.transition(.opacity) }
        }
        .overlay {
            if let toast {
                Text(toast)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(Theme.cream, in: Capsule())
                    .shadow(radius: 10)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .statusBarHidden(!chromeVisible)
        .preferredColorScheme(.dark)
        .alert("Caption", isPresented: $editingCaption) {
            TextField("Add a caption", text: $captionDraft)
            Button("Save") { saveCaption() }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog(
            current?.mediaKind == .video ? "Delete this video?" : "Delete this photo?",
            isPresented: $confirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive, action: deleteCurrent)
        } message: {
            Text("It will be removed from this ornament for everyone.")
        }
        .sheet(isPresented: $changingYear) {
            if let current {
                YearPickerSheet(initialYear: Int(current.christmasYear)) { year in
                    current.christmasYear = Int16(year)
                    PersistenceController.shared.save()
                }
            }
        }
    }

    // MARK: - Bars

    private var topBar: some View {
        HStack(spacing: 12) {
            ViewerButton(systemImage: "xmark", label: "Close") { dismiss() }
                .clearOfWindowControls()
            Spacer()
            if let current {
                VStack(spacing: 2) {
                    Text(current.christmasYear > 0 ? "Christmas \(String(current.christmasYear))" : "Undated")
                        .font(.system(size: 17, weight: .semibold, design: .serif))
                    if let date = current.takenAt {
                        Text(date, format: .dateTime.month(.abbreviated).day().year())
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .foregroundStyle(.white)
            }
            Spacer()
            if saving {
                ProgressView().tint(.white).frame(width: 44, height: 44)
            } else {
                ViewerButton(systemImage: "square.and.arrow.down", label: "Save to Photos", action: saveToPhotos)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 24)
        .background(
            LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        )
    }

    private var bottomBar: some View {
        HStack(alignment: .bottom, spacing: 12) {
            if let current {
                CaptionBlock(item: current)
            }
            Spacer(minLength: 0)
            if canEdit, let current {
                Menu {
                    Button(current.caption?.trimmed.nilIfEmpty == nil ? "Add Caption" : "Edit Caption", systemImage: "text.bubble") {
                        captionDraft = current.caption ?? ""
                        editingCaption = true
                    }
                    Button("Change Christmas Year", systemImage: "calendar") { changingYear = true }
                    if !ornament.isStar {
                        Button(
                            ornament.coverMediaID == current.uuid ? "This Is the Cover Photo" : "Use as Cover Photo",
                            systemImage: "circle.inset.filled",
                            action: makeCover
                        )
                        .disabled(ornament.coverMediaID == current.uuid)
                    }
                    Button("Delete", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } label: {
                    ViewerButton.circle(systemImage: "ellipsis")
                }
                .accessibilityLabel("More")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 32)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        )
    }

    // MARK: - Actions

    private func flash(_ message: String) {
        withAnimation(.spring(duration: 0.3)) { toast = message }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeOut(duration: 0.3)) { toast = nil }
        }
    }

    private func saveToPhotos() {
        guard let current else { return }
        saving = true
        Task {
            do {
                try await MediaFiles.saveToPhotos(current.objectID)
                flash("Saved to Photos")
            } catch {
                errorMessage = error.localizedDescription
            }
            saving = false
        }
    }

    private func saveCaption() {
        current?.caption = captionDraft.trimmed.nilIfEmpty
        PersistenceController.shared.save()
    }

    private func makeCover() {
        ornament.coverMediaID = current?.uuid
        PersistenceController.shared.save()
        flash("Cover photo updated")
    }

    private func deleteCurrent() {
        guard let current, let index = items.firstIndex(of: current) else { return }
        if ornament.coverMediaID == current.uuid { ornament.coverMediaID = nil }
        items.remove(at: index)
        context.delete(current)
        PersistenceController.shared.save()
        if items.isEmpty {
            dismiss()
        } else {
            currentID = items[min(index, items.count - 1)].objectID
        }
    }
}

/// Caption and who added it, at the bottom of the viewer.
private struct CaptionBlock: View {
    @ObservedObject var item: MediaItem

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let caption = item.caption?.trimmed.nilIfEmpty {
                Text(caption)
                    .font(.system(size: 17))
                    .foregroundStyle(.white)
                    .lineLimit(4)
            }
            if let name = item.addedByName?.trimmed.nilIfEmpty {
                Text("Added by \(name)")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(minHeight: 44, alignment: .bottomLeading)
    }
}

private struct ViewerButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { Self.circle(systemImage: systemImage) }
            .accessibilityLabel(label)
    }

    static func circle(systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(.white.opacity(0.16), in: Circle())
    }
}

// MARK: - Pages

/// A photo: shows the grid thumbnail right away, then swaps in the full-size picture.
private struct PhotoPage: View {
    let item: MediaItem
    let onTap: () -> Void

    @State private var image: UIImage?
    @State private var notDownloaded = false

    var body: some View {
        ZoomableImageView(image: image ?? ThumbnailCache.image(for: item), onSingleTap: onTap)
            .overlay(alignment: .center) {
                if notDownloaded {
                    Label("Still downloading from iCloud", systemImage: "icloud.and.arrow.down")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.6), in: Capsule())
                }
            }
            .task(id: item.objectID) {
                image = await MediaFiles.displayImage(for: item.objectID)
                notDownloaded = image == nil
            }
    }
}

/// A video, kept clear of the viewer's buttons so its own play controls are reachable.
/// Plays when you swipe to it, pauses when you swipe away.
private struct VideoPage: View {
    let item: MediaItem
    let isCurrent: Bool
    let insets: EdgeInsets

    @State private var player: AVPlayer?
    @State private var notDownloaded = false

    var body: some View {
        ZStack {
            Color.black
            if let player {
                VideoPlayer(player: player)
            } else {
                if let thumbnail = ThumbnailCache.image(for: item) {
                    Image(uiImage: thumbnail).resizable().scaledToFit()
                }
                if notDownloaded {
                    Label("Still downloading from iCloud", systemImage: "icloud.and.arrow.down")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.6), in: Capsule())
                } else {
                    ProgressView().tint(.white)
                }
            }
        }
        .padding(.top, insets.top + 60)
        .padding(.bottom, insets.bottom + 84)
        // The page fills the screen edge to edge, so keep clear of a status bar down the side too
        // (the unfolded iPhone Duo). The insets come from the viewer, which updates them as it resizes.
        .padding(.leading, insets.leading)
        .padding(.trailing, insets.trailing)
        .background(Color.black)
        .task(id: item.objectID) {
            guard let url = await MediaFiles.videoURL(for: item.objectID) else {
                notDownloaded = true
                return
            }
            // Closed while it was loading: starting now would play unseen and keep the song paused.
            guard !Task.isCancelled else { return }
            let newPlayer = AVPlayer(url: url)
            player = newPlayer
            if isCurrent { play(newPlayer) }
        }
        .onChange(of: isCurrent) { _, isCurrent in
            if isCurrent, let player { play(player) } else { pause() }
        }
        .onDisappear { pause() }
    }

    private func play(_ player: AVPlayer) {
        // The ornament's song waits while a video plays.
        SongPlayer.shared.hold(item.objectID, true)
        // Play sound even when the ringer switch is on silent.
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player.play()
    }

    private func pause() {
        player?.pause()
        SongPlayer.shared.hold(item.objectID, false)
    }
}

// MARK: - Zooming

/// Pinch and double-tap zoom for one photo (UIScrollView does this best).
private struct ZoomableImageView: UIViewRepresentable {
    let image: UIImage?
    let onSingleTap: () -> Void

    func makeUIView(context: Context) -> ZoomingScrollView {
        let view = ZoomingScrollView()
        view.onSingleTap = onSingleTap
        view.setImage(image)
        return view
    }

    func updateUIView(_ view: ZoomingScrollView, context: Context) {
        view.onSingleTap = onSingleTap
        view.setImage(image)
    }
}

private final class ZoomingScrollView: UIScrollView, UIScrollViewDelegate {
    var onSingleTap: (() -> Void)?
    private let imageView = UIImageView()
    private var fittedForBounds: CGSize = .zero
    private var fittedAspect: CGFloat = 0

    init() {
        super.init(frame: .zero)
        delegate = self
        backgroundColor = .clear
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        decelerationRate = .fast
        minimumZoomScale = 1
        maximumZoomScale = 4
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
        let singleTap = UITapGestureRecognizer(target: self, action: #selector(singleTapped))
        singleTap.require(toFail: doubleTap)
        addGestureRecognizer(singleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setImage(_ image: UIImage?) {
        guard imageView.image !== image else { return }
        imageView.image = image
        // Swapping the thumbnail for the full photo keeps the same shape, so the zoom stays put.
        let aspect = image.map { $0.size.width / max($0.size.height, 1) } ?? 0
        if abs(aspect - fittedAspect) > 0.01 { fittedForBounds = .zero }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let image = imageView.image, bounds.width > 0, bounds.height > 0 else { return }
        if fittedForBounds != bounds.size {
            zoomScale = 1
            let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            imageView.frame = CGRect(origin: .zero, size: size)
            contentSize = size
            fittedForBounds = bounds.size
            fittedAspect = image.size.width / max(image.size.height, 1)
            center()
            contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
        }
    }

    private func center() {
        let size = imageView.frame.size
        let x = max(0, (bounds.width - size.width) / 2)
        let y = max(0, (bounds.height - size.height) / 2)
        contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { center() }

    @objc private func singleTapped() { onSingleTap?() }

    @objc private func doubleTapped(_ recognizer: UITapGestureRecognizer) {
        if zoomScale > 1.01 {
            setZoomScale(1, animated: true)
        } else {
            let point = recognizer.location(in: imageView)
            let scale: CGFloat = 2.5
            let width = bounds.width / scale
            let height = bounds.height / scale
            zoom(to: CGRect(x: point.x - width / 2, y: point.y - height / 2, width: width, height: height), animated: true)
        }
    }
}

// MARK: - Year

/// Moves a photo to a different Christmas when its date was wrong (a scanned print, say).
struct YearPickerSheet: View {
    let onSave: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int

    private let years: [Int] = {
        let thisChristmas = MediaItem.christmasYear(for: Date())
        return Array((1900...thisChristmas).reversed())
    }()

    init(initialYear: Int, onSave: @escaping (Int) -> Void) {
        self.onSave = onSave
        _year = State(initialValue: initialYear > 0 ? initialYear : MediaItem.christmasYear(for: Date()))
    }

    var body: some View {
        NavigationStack {
            Picker("Christmas", selection: $year) {
                ForEach(years, id: \.self) { year in
                    Text(verbatim: "Christmas \(year)").tag(year)
                }
            }
            .pickerStyle(.wheel)
            .padding(.horizontal)
            .navigationTitle("Which Christmas?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(year)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.height(320)])
    }
}
