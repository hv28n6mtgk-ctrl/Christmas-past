import CoreData
import SwiftUI
import UIKit

/// "Play Through the Years": the star's photos from the oldest Christmas to the newest,
/// gently zooming and fading into each other, with the star's song playing.
struct YearsSlideshow: View {
    let photos: [MediaItem]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private enum Stage { case intro, photos, finished }

    @State private var stage = Stage.intro
    @State private var index = 0
    @State private var elapsed: Double = 0
    @State private var isPaused = false
    @State private var controlsShown = false
    @State private var lastTouch = Date()
    @State private var images: [NSManagedObjectID: UIImage] = [:]
    @State private var run = 0

    static let secondsPerPhoto = 5.0
    private static let introSeconds = 3.0
    private static let tick = 0.1

    private var player: SongPlayer { .shared }
    private var showsControls: Bool { controlsShown || isPaused || voiceOver }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch stage {
            case .intro:
                introCard.transition(.opacity)
            case .photos:
                photoStage.transition(.opacity)
            case .finished:
                endCard.transition(.opacity)
            }

            if stage != .finished {
                controls
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .environment(\.colorScheme, .dark)
        .task(id: run) { await play() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: - Stages

    private var introCard: some View {
        VStack(spacing: 0) {
            TreeStarView(isLit: true, size: 72)
            Text("Through the Years")
                .font(.system(size: 32, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.cream)
                .padding(.top, 18)
            if let range = Self.yearRange(photos) {
                Text("Christmas \(range)")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.mist)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.night.ignoresSafeArea())
        .accessibilityElement(children: .combine)
    }

    private var photoStage: some View {
        ZStack(alignment: .bottomLeading) {
            ForEach([index], id: \.self) { shown in
                SlideshowPhoto(image: image(at: shown), zooms: !reduceMotion)
                    .transition(.opacity)
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                lastTouch = Date()
                withAnimation(.easeInOut(duration: 0.25)) { controlsShown.toggle() }
            }

            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                .frame(height: 260)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            caption
                .padding(.horizontal, 22)
                .padding(.bottom, 26)
                .allowsHitTesting(false)
        }
    }

    private var caption: some View {
        let photo = photos[index]
        let year = Int(photo.christmasYear)
        return VStack(alignment: .leading, spacing: 4) {
            Text(year > 0 ? "Christmas \(String(year))" : "More memories")
                .font(.system(size: 30, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.headerText)
                .id(year)
                .transition(.opacity)
            if let text = photo.caption?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.headerText.opacity(0.88))
                    .lineLimit(3)
                    .id(photo.objectID)
                    .transition(.opacity)
            }
            if let song = player.song {
                HStack(spacing: 6) {
                    Image(systemName: "music.note").font(.system(size: 12, weight: .semibold))
                    Text(song.line).font(.system(size: 13)).lineLimit(1)
                    if player.status == .playing {
                        EqualizerBars(color: Theme.headerText.opacity(0.85)).scaleEffect(0.8)
                    }
                }
                .foregroundStyle(Theme.headerText.opacity(0.85))
                .padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .shadow(color: .black.opacity(0.5), radius: 6, y: 2)
        .animation(.easeInOut(duration: 0.8), value: index)
        .accessibilityElement(children: .combine)
    }

    private var endCard: some View {
        VStack(spacing: 0) {
            Spacer()
            TreeStarView(isLit: true, size: 84)
            Text("Merry Christmas")
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.cream)
                .padding(.top, 20)
            Text(endSummary)
                .font(.system(size: 15))
                .foregroundStyle(Theme.mist)
                .padding(.top, 6)
            Spacer()
            VStack(spacing: 12) {
                Button {
                    run += 1
                } label: {
                    Label("Watch Again", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.starGold, in: Capsule())
                }
                Button { dismiss() } label: {
                    Text("Done")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.cream)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .overlay(Capsule().stroke(.white.opacity(0.25)))
                }
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.night.ignoresSafeArea())
    }

    private var endSummary: String {
        let count = photos.count == 1 ? "1 photo" : "\(photos.count) photos"
        if let range = Self.yearRange(photos) { return "\(range) \u{00B7} \(count)" }
        return count
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(spacing: 0) {
            ProgressBar(fraction: progress)
                .padding(.horizontal, 16)
                .padding(.top, 8)

            HStack {
                RoundButton(systemImage: "xmark", label: "Close") { dismiss() }
                    .clearOfWindowControls()
                Spacer()
                if player.song != nil {
                    RoundButton(
                        systemImage: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        label: player.isMuted ? "Play the song" : "Mute the song"
                    ) {
                        touched()
                        player.setMuted(!player.isMuted)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .opacity(showsControls || stage == .intro ? 1 : 0)
            .allowsHitTesting(showsControls || stage == .intro)

            Spacer()

            HStack(spacing: 36) {
                RoundButton(systemImage: "backward.fill", label: "Previous photo", size: 52) { skip(by: -1) }
                    .disabled(stage != .photos || index == 0)
                RoundButton(systemImage: isPaused ? "play.fill" : "pause.fill", label: isPaused ? "Play" : "Pause", size: 64) {
                    touched()
                    isPaused.toggle()
                }
                RoundButton(systemImage: "forward.fill", label: "Next photo", size: 52) { skip(by: 1) }
                    .disabled(stage != .photos)
            }
            .opacity(showsControls && stage == .photos ? 1 : 0)
            .allowsHitTesting(showsControls && stage == .photos)

            Spacer()
        }
        .animation(.easeInOut(duration: 0.25), value: showsControls)
    }

    private var progress: Double {
        switch stage {
        case .intro: return 0
        case .finished: return 1
        case .photos:
            let within = min(elapsed / Self.secondsPerPhoto, 1)
            return (Double(index) + within) / Double(max(photos.count, 1))
        }
    }

    private func touched() {
        lastTouch = Date()
    }

    // MARK: - Running the show

    private func play() async {
        guard !photos.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.6)) {
            stage = .intro
            index = 0
            isPaused = false
        }
        images = [:]
        await loadImage(at: 0)
        await wait(Self.introSeconds)
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 1.0)) { stage = .photos }

        while !Task.isCancelled {
            Task { await loadImage(at: index + 1) }
            await wait(Self.secondsPerPhoto)
            guard !Task.isCancelled, stage == .photos else { return }
            if index + 1 < photos.count {
                await loadImage(at: index + 1)
                withAnimation(.easeInOut(duration: 1.2)) { index += 1 }
                forgetFarImages()
            } else {
                withAnimation(.easeInOut(duration: 1.0)) { stage = .finished }
                return
            }
        }
    }

    /// Counts down, standing still while paused, and tucks the controls away after a few seconds.
    private func wait(_ seconds: Double) async {
        elapsed = 0
        while elapsed < seconds {
            try? await Task.sleep(for: .seconds(Self.tick))
            if Task.isCancelled || stage == .finished { return }
            if !isPaused { elapsed += Self.tick }
            if controlsShown, !isPaused, Date().timeIntervalSince(lastTouch) > 3 {
                withAnimation(.easeInOut(duration: 0.4)) { controlsShown = false }
            }
        }
    }

    private func skip(by step: Int) {
        touched()
        guard stage == .photos else { return }
        let target = index + step
        if target >= photos.count {
            withAnimation(.easeInOut(duration: 0.8)) { stage = .finished }
            return
        }
        guard target >= 0 else { return }
        Task { await loadImage(at: target) }
        withAnimation(.easeInOut(duration: 0.6)) { index = target }
        elapsed = 0
    }

    // MARK: - Pictures

    private func image(at position: Int) -> UIImage? {
        guard photos.indices.contains(position) else { return nil }
        let photo = photos[position]
        return images[photo.objectID] ?? ThumbnailCache.image(for: photo)
    }

    private func loadImage(at position: Int) async {
        guard photos.indices.contains(position) else { return }
        let id = photos[position].objectID
        guard images[id] == nil else { return }
        if let image = await MediaFiles.displayImage(for: id) {
            images[id] = image
        }
    }

    /// Keeps only the photos around the current one in memory.
    private func forgetFarImages() {
        let keep = Set((index - 1...index + 2).compactMap { photos.indices.contains($0) ? photos[$0].objectID : nil })
        images = images.filter { keep.contains($0.key) }
    }

    // MARK: - Order

    /// Photos only (no videos), oldest Christmas first; photos without a year come last.
    static func order(_ items: [MediaItem]) -> [MediaItem] {
        items
            .filter { $0.mediaKind == .photo }
            .sorted { a, b in
                let yearA = a.christmasYear > 0 ? Int(a.christmasYear) : Int.max
                let yearB = b.christmasYear > 0 ? Int(b.christmasYear) : Int.max
                if yearA != yearB { return yearA < yearB }
                return (a.takenAt ?? .distantFuture) < (b.takenAt ?? .distantFuture)
            }
    }

    /// "1994 – 2026", or "2026" for a single year. Nil if no photo has a year.
    static func yearRange(_ items: [MediaItem]) -> String? {
        let years = items.map { Int($0.christmasYear) }.filter { $0 > 0 }
        guard let first = years.min(), let last = years.max() else { return nil }
        return first == last ? String(first) : "\(String(first)) \u{2013} \(String(last))"
    }
}

/// One photo: sharp in the middle, a soft blurred copy filling the edges, slowly zooming in.
private struct SlideshowPhoto: View {
    let image: UIImage?
    let zooms: Bool
    @State private var zoomedIn = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                        .blur(radius: 40)
                        .opacity(0.45)
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .scaleEffect(zoomedIn ? 1.07 : 1)
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear {
            guard zooms else { return }
            withAnimation(.linear(duration: YearsSlideshow.secondsPerPhoto + 2)) { zoomedIn = true }
        }
    }
}

private struct ProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.25))
                Capsule().fill(Theme.headerText)
                    .frame(width: geometry.size.width * min(max(fraction, 0), 1))
                    .animation(.linear(duration: 0.1), value: fraction)
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

private struct RoundButton: View {
    let systemImage: String
    let label: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(Theme.headerText)
                .frame(width: size, height: size)
                .background(.black.opacity(0.35), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.15)))
        }
        .accessibilityLabel(label)
    }
}
