import Foundation

/// A song someone picked for an ornament. The tree only keeps this reference, never the audio.
struct SongChoice: Hashable, Identifiable {
    /// The Apple Music / iTunes song ID (they're the same number).
    var catalogID: String
    var title: String
    var artist: String
    var artworkURL: URL?
    /// The 30-second preview. Search results carry it; saved songs look it up when they play.
    var previewURL: URL?

    var id: String { catalogID }

    /// "White Christmas · Bing Crosby"
    var line: String { artist.isEmpty ? title : "\(title) · \(artist)" }
}

extension Ornament {
    /// The family's song (the star's song, on the star). Setting nil removes it.
    var song: SongChoice? {
        get {
            guard let id = songCatalogID, !id.isEmpty else { return nil }
            return SongChoice(
                catalogID: id,
                title: songTitle ?? "",
                artist: songArtist ?? "",
                artworkURL: songArtworkURL.flatMap(URL.init(string:))
            )
        }
        set {
            songCatalogID = newValue?.catalogID
            songTitle = newValue?.title
            songArtist = newValue?.artist
            songArtworkURL = newValue?.artworkURL?.absoluteString
        }
    }
}

/// Finding songs in Apple's music catalog.
/// Uses Apple's public iTunes Search service: it needs no sign-in or permission, so anyone can pick a song.
/// The song IDs are the same ones Apple Music plays, so subscribers still hear the whole song.
enum SongCatalog {
    enum CatalogError: LocalizedError {
        case offline
        var errorDescription: String? { "Couldn\u{2019}t reach Apple Music. Check that you\u{2019}re online." }
    }

    /// Well-loved Christmas songs, shown before anyone types.
    static let favoriteIDs = [
        "1434776907", // White Christmas · Bing Crosby
        "1435551062", // The Christmas Song · Nat King Cole
        "1434927132", // Have Yourself a Merry Little Christmas · Judy Garland
        "171434594",  // It's the Most Wonderful Time of the Year · Andy Williams
        "1444032015", // Rockin' Around the Christmas Tree · Brenda Lee
        "1768182689", // Jingle Bell Rock · Bobby Helms
        "1444213351", // A Holly Jolly Christmas · Burl Ives
        "255615879",  // Feliz Navidad · José Feliciano
        "585972803",  // All I Want for Christmas Is You · Mariah Carey
        "724322860",  // Let It Snow! · Dean Martin
        "563625358",  // Blue Christmas · Elvis Presley
        "1443455840", // Silent Night · Bing Crosby
        "1830017365", // I'll Be Home for Christmas · Bing Crosby
        "336037282",  // Sleigh Ride · The Ronettes
        "669854831",  // It's Beginning to Look a Lot Like Christmas · Michael Bublé
        "1537178736", // O Holy Night · Céline Dion
    ]

    /// Songs matching what someone typed (a title, an artist, or both).
    static func search(_ term: String) async throws -> [SongChoice] {
        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "40"),
            URLQueryItem(name: "country", value: country),
        ]
        return try await fetch(components.url!)
    }

    /// The Christmas favorites, in the order above. Falls back to a plain search where some aren't sold.
    static func favorites() async throws -> [SongChoice] {
        let found = try await lookup(favoriteIDs)
        let byID = Dictionary(found.map { ($0.catalogID, $0) }, uniquingKeysWith: { first, _ in first })
        let ordered = favoriteIDs.compactMap { byID[$0] }
        return ordered.count >= 6 ? ordered : try await search("christmas")
    }

    /// The 30-second preview for a saved song. Remembered for as long as the app is open.
    static func previewURL(for song: SongChoice) async -> URL? {
        if let url = song.previewURL { return url }
        if let url = await previewCache.url(for: song.catalogID) { return url }
        guard let url = try? await lookup([song.catalogID]).first?.previewURL else { return nil }
        await previewCache.remember(url, for: song.catalogID)
        return url
    }

    // MARK: - Reading Apple's answer

    /// Turns a search or lookup answer into songs, skipping anything that isn't a playable song.
    static func decode(_ data: Data) throws -> [SongChoice] {
        let response = try JSONDecoder().decode(Response.self, from: data)
        var seen = Set<String>()
        return response.results.compactMap { result -> SongChoice? in
            guard result.kind == "song", let id = result.trackId, let title = result.trackName,
                  seen.insert(String(id)).inserted else { return nil }
            return SongChoice(
                catalogID: String(id),
                title: tidyTitle(title),
                artist: result.artistName ?? "",
                artworkURL: result.artworkUrl100.flatMap { URL(string: $0.replacingOccurrences(of: "100x100bb", with: "600x600bb")) },
                previewURL: result.previewUrl.flatMap(URL.init(string:))
            )
        }
    }

    /// Drops store labels like "(Single)", "(Single Version)" or "[2009 Remaster]" from a title.
    static func tidyTitle(_ title: String) -> String {
        let labels = ["single", "remaster", "version", "mono", "stereo", "edit", "mix"]
        var result = title
        while let close = result.last, close == ")" || close == "]" {
            let open: Character = close == ")" ? "(" : "["
            guard let start = result.lastIndex(of: open) else { break }
            let inside = result[result.index(after: start)..<result.index(before: result.endIndex)].lowercased()
            guard labels.contains(where: { inside.contains($0) }) else { break }
            let trimmed = String(result[..<start]).trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { break }
            result = trimmed
        }
        return result
    }

    private struct Response: Decodable {
        let results: [Result]
    }

    private struct Result: Decodable {
        let kind: String?
        let trackId: Int?
        let trackName: String?
        let artistName: String?
        let artworkUrl100: String?
        let previewUrl: String?
    }

    // MARK: - Network

    private static func lookup(_ ids: [String]) async throws -> [SongChoice] {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [
            URLQueryItem(name: "id", value: ids.joined(separator: ",")),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "country", value: country),
        ]
        return try await fetch(components.url!)
    }

    private static func fetch(_ url: URL) async throws -> [SongChoice] {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw CatalogError.offline }
            return try decode(data)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw CatalogError.offline
        }
    }

    /// The store for this phone's region, so results are songs people here can play.
    private static var country: String {
        Locale.current.region?.identifier ?? "US"
    }

    private static let previewCache = PreviewCache()

    private actor PreviewCache {
        private var urls: [String: URL] = [:]
        func url(for id: String) -> URL? { urls[id] }
        func remember(_ url: URL, for id: String) { urls[id] = url }
    }
}
