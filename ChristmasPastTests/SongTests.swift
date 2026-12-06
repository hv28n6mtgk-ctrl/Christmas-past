import CoreData
import Foundation
import Testing
@testable import ChristmasPast

/// Songs: reading Apple's search results, saving a song on an ornament, and the slideshow's order.
@MainActor
struct SongTests {
    private func makeTree() -> (PersistenceController, Tree) {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Our Christmas Tree", ownerID: "dad", ownerName: "Dad", in: persistence)
        return (persistence, tree)
    }

    @Test func readsSearchResults() throws {
        let json = """
        {"resultCount": 4, "results": [
          {"wrapperType": "track", "kind": "song", "trackId": 1434776907, "trackName": "White Christmas",
           "artistName": "Bing Crosby",
           "artworkUrl100": "https://is1-ssl.mzstatic.com/image/thumb/Music122/v4/x/06UMGIM02034.rgb.jpg/100x100bb.jpg",
           "previewUrl": "https://audio-ssl.itunes.apple.com/preview.m4a"},
          {"wrapperType": "track", "kind": "music-video", "trackId": 2, "trackName": "A Video"},
          {"wrapperType": "track", "kind": "song", "trackId": 1444032015,
           "trackName": "Rockin' Around the Christmas Tree (Single)", "artistName": "Brenda Lee"},
          {"wrapperType": "track", "kind": "song", "trackId": 1434776907, "trackName": "White Christmas"}
        ]}
        """
        let songs = try SongCatalog.decode(Data(json.utf8))

        #expect(songs.map(\.catalogID) == ["1434776907", "1444032015"])
        #expect(songs[0].line == "White Christmas · Bing Crosby")
        #expect(songs[0].artworkURL?.absoluteString.hasSuffix("/600x600bb.jpg") == true)
        #expect(songs[0].previewURL != nil)
        #expect(songs[1].title == "Rockin' Around the Christmas Tree")
        #expect(songs[1].artworkURL == nil)
    }

    @Test func storeLabelsAreDroppedFromTitles() {
        #expect(SongCatalog.tidyTitle("A Holly Jolly Christmas (Single Version)") == "A Holly Jolly Christmas")
        #expect(SongCatalog.tidyTitle("Happy Xmas (War Is Over) [The Ultimate Mix]") == "Happy Xmas (War Is Over)")
        #expect(SongCatalog.tidyTitle("The Christmas Song (Merry Christmas to You)") == "The Christmas Song (Merry Christmas to You)")
        #expect(SongCatalog.tidyTitle("(Single)") == "(Single)")
    }

    @Test func ornamentKeepsItsSong() {
        let (persistence, tree) = makeTree()
        let ornament = tree.addOrnament(named: "Emma", color: .gold, in: persistence)!
        #expect(ornament.song == nil)

        ornament.song = SongChoice(
            catalogID: "585972803",
            title: "All I Want for Christmas Is You",
            artist: "Mariah Carey",
            artworkURL: URL(string: "https://example.com/art.jpg"),
            previewURL: URL(string: "https://example.com/preview.m4a")
        )
        #expect(ornament.song?.catalogID == "585972803")
        #expect(ornament.song?.line == "All I Want for Christmas Is You · Mariah Carey")
        #expect(ornament.song?.artworkURL?.absoluteString == "https://example.com/art.jpg")
        // The preview link isn't kept; it's looked up when the song plays.
        #expect(ornament.song?.previewURL == nil)

        ornament.song = nil
        #expect(ornament.songCatalogID == nil)
        #expect(ornament.songTitle == nil)
    }

    @Test func slideshowGoesOldestFirst() {
        let (persistence, tree) = makeTree()
        let star = tree.star!
        func add(_ kind: MediaKind, year: Int16, day: Int) -> MediaItem {
            let item = persistence.insert(MediaItem.self, alongside: star)
            item.uuid = UUID()
            item.mediaKind = kind
            item.christmasYear = year
            item.takenAt = Date(timeIntervalSince1970: TimeInterval(day * 86_400))
            item.ornament = star
            return item
        }
        let newest = add(.photo, year: 2026, day: 30)
        let undated = add(.photo, year: 0, day: 1)
        let oldest = add(.photo, year: 1994, day: 2)
        let laterSameYear = add(.photo, year: 1994, day: 9)
        _ = add(.video, year: 2000, day: 5)

        let order = YearsSlideshow.order([newest, undated, laterSameYear, oldest])
        #expect(order == [oldest, laterSameYear, newest, undated])
        #expect(YearsSlideshow.yearRange(order) == "1994 – 2026")
        #expect(YearsSlideshow.yearRange([newest]) == "2026")
        #expect(YearsSlideshow.yearRange([undated]) == nil)
    }
}
