#if DEBUG
import SwiftUI
import UIKit

/// A pretend tree for trying the app without iCloud (simulator, previews).
/// Turn it on with the launch argument `-DemoTree 8` (Edit Scheme → Arguments; any count 1–20).
/// Add `-DemoGuest 1` to arrive as someone who just opened an invite (Dad owns the tree; you pick your ornament).
/// Nothing is saved: the demo lives in memory and disappears when the app quits.
enum DemoData {
    static var ornamentCount: Int { UserDefaults.standard.integer(forKey: "DemoTree") }
    static var isEnabled: Bool { ornamentCount > 0 }
    /// You're a family member who hasn't joined yet, instead of the owner.
    static var isGuest: Bool { isEnabled && UserDefaults.standard.bool(forKey: "DemoGuest") }

    static let userID = "demo-you"
    /// Fixed, so "Turn on the lights" is remembered between demo launches. Replay it from Settings.
    static let treeID = UUID(uuidString: "C1A57000-0000-4000-8000-000000000001")!

    /// The mockup's families first, then more for bigger trees. Index 2 is "you".
    static let families: [(String, OrnamentColor)] = [
        ("Emma", .gold), ("Sarah & Mike", .red), ("Our family", .blue), ("The Lees", .silver),
        ("Jake", .purple), ("Ava & Ben", .red), ("Chris", .gold), ("Olivia", .blue),
        ("The Parkers", .green), ("Grandma Jo", .silver), ("Liam", .red), ("Noah & Mia", .purple),
        ("The Garcias", .gold), ("Lucy", .green), ("Henry", .blue), ("Zoe & Sam", .red),
        ("Uncle Ray", .silver), ("The Kims", .purple), ("Ella", .gold), ("Max & Ivy", .green),
    ]

    static func seed(into persistence: PersistenceController, ornaments count: Int) {
        let guest = isGuest
        let tree = Tree.create(named: "Our Christmas Tree", ownerID: guest ? "demo-dad" : userID, ownerName: "Dad", in: persistence)
        tree.uuid = treeID
        for family in families.prefix(min(count, TreeRules.maxOrnaments)) {
            tree.addOrnament(named: family.0, color: family.1, in: persistence)
        }
        seedMembers(in: tree, guest: guest, persistence: persistence)
        seedPhotos(in: tree, persistence: persistence)
        seedSongs(in: tree)
        persistence.save()
    }

    // MARK: - Songs

    /// Real Apple Music songs, so the 30-second previews play in the simulator.
    /// "Our family" (yours, as the owner) has none, to show "Pick a song".
    private static func seedSongs(in tree: Tree) {
        func song(_ id: String, _ title: String, _ artist: String, _ art: String) -> SongChoice {
            SongChoice(catalogID: id, title: title, artist: artist,
                       artworkURL: URL(string: "https://is1-ssl.mzstatic.com/image/thumb/\(art)/600x600bb.jpg"))
        }
        tree.star?.song = song("1434776907", "White Christmas", "Bing Crosby",
                               "Music122/v4/ea/6a/a6/ea6aa6ed-8a9a-e1c7-6224-713989b9cfd8/06UMGIM02034.rgb.jpg")
        let songs: [Int: SongChoice] = [
            0: song("585972803", "All I Want for Christmas Is You", "Mariah Carey",
                    "Music124/v4/c6/b7/27/c6b727f7-3a32-6b43-cee2-05bb71daf1cf/dj.itfmdeif.jpg"),
            1: song("1444032015", "Rockin' Around the Christmas Tree", "Brenda Lee",
                    "Music116/v4/d4/ea/6b/d4ea6b89-f9ac-f476-270d-66931315bc4c/06UMGIM02727.rgb.jpg"),
            3: song("255615879", "Feliz Navidad", "Jos\u{00E9} Feliciano",
                    "Music125/v4/cf/a7/f8/cfa7f807-e9a6-758d-97e0-f1cd843b5a20/mzi.vcbwvmqu.jpg"),
            4: song("1768182689", "Jingle Bell Rock", "Bobby Helms",
                    "Music221/v4/ef/1a/c2/ef1ac2d5-7f9e-fa8b-3f9c-5cac6a56a1ca/24UMGIM45455.rgb.jpg"),
        ]
        let ornaments = tree.familyOrnaments
        for (index, choice) in songs where index < ornaments.count {
            ornaments[index].song = choice
        }
    }

    // MARK: - Pretend family

    /// The people from the Members mockup. As the owner you're on "Our family"; as a guest you haven't joined.
    private static func seedMembers(in tree: Tree, guest: Bool, persistence: PersistenceController) {
        let ornaments = tree.familyOrnaments
        func ornament(_ index: Int) -> Ornament? { index < ornaments.count ? ornaments[index] : nil }
        var minute = 0
        func add(_ name: String, on place: Ornament?, role: MemberRole? = nil) {
            minute += 1
            let member = tree.join(userID: "demo-\(name.lowercased())", name: name, ornament: place, in: persistence)
            member.joinedAt = Date().addingTimeInterval(TimeInterval(minute * 60))
            if let role { member.memberRole = role }
        }

        if guest {
            tree.owner?.ornament = tree.star
        } else {
            tree.owner?.ornament = ornament(2)
        }
        add("Mom", on: tree.star)
        add("Sarah", on: ornament(1))
        add("Mike", on: ornament(1))
        add("Emma", on: ornament(0))
        add("Grace", on: ornament(3))
        add("Jake", on: ornament(4))
        add("Grandma Jo", on: nil)
        add("Uncle Pete", on: nil)
        if !guest, let sarah = tree.member(withUserID: "demo-sarah") {
            sarah.setCoOwner(true)
        }
    }

    // MARK: - Pretend photos

    /// Christmas years for each ornament's pretend photos (by family index; -1 is the star).
    private static let photoYears: [Int: [Int]] = [
        -1: [2026, 2025, 2024, 2023, 2022, 2021, 2019, 2016],
        0: [2026, 2025],
        1: [2026, 2026, 2026, 2026, 2026, 2026, 2025, 2025, 2025, 2024, 2024, 2024],
        2: [2026, 2026, 2025, 2023],
        5: [2025],
    ]

    private static func seedPhotos(in tree: Tree, persistence: PersistenceController) {
        let ornaments = tree.familyOrnaments
        if ornaments.count > 1 {
            ornaments[1].familyMessage = "Merry Christmas, Mom! Thank you for making every Christmas feel like home. We love you."
            ornaments[1].messageSignature = "Sarah, Mike & the kids"
        }
        tree.star?.familyMessage = "Every Christmas with all of you is our favorite gift. Here's to many more."
        tree.star?.messageSignature = "Love, Mom & Dad"
        var count = 0
        for (index, years) in photoYears.sorted(by: { $0.key < $1.key }) {
            let ornament = index == -1 ? tree.star : (index < ornaments.count ? ornaments[index] : nil)
            guard let ornament else { continue }
            for (n, year) in years.enumerated() {
                let day = 25 - n % 3
                let date = Calendar.current.date(from: DateComponents(year: year, month: 12, day: day, hour: 9 + n))!
                guard var media = try? MediaImporter.processPhoto(picture(number: count, year: year)) else { continue }
                media.takenAt = date
                MediaImporter.insert(media, into: ornament, addedByUserID: userID, addedByName: "You", persistence: persistence)
                count += 1
            }
        }
    }

    /// A simple drawn "photo": a warm background, a big holiday symbol and the year.
    private static func picture(number: Int, year: Int) -> Data {
        let backgrounds: [(UInt32, UInt32)] = [
            (0xC33B3B, 0x6E1F24), (0x2F7148, 0x163A25), (0x275E9C, 0x12304F), (0xD9A52B, 0x7A5410),
            (0x7A4FA8, 0x3A2257), (0x8C6A52, 0x3F2C1F), (0x3F8F8A, 0x1B4441),
        ]
        let symbols = ["tree.fill", "gift.fill", "snowflake", "star.fill", "house.fill", "figure.2.and.child.holdinghands",
                       "cup.and.saucer.fill", "sparkles", "bell.fill", "camera.fill"]
        let portrait = number % 4 == 3
        let size = portrait ? CGSize(width: 900, height: 1200) : CGSize(width: 1200, height: 900)
        let colors = backgrounds[number % backgrounds.count]

        let renderer = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
        let image = renderer.image { context in
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [UIColor(Color(hex: colors.0)).cgColor, UIColor(Color(hex: colors.1)).cgColor] as CFArray,
                locations: [0, 1]
            )!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])

            let config = UIImage.SymbolConfiguration(pointSize: size.height * 0.36, weight: .regular)
            if let symbol = UIImage(systemName: symbols[number % symbols.count], withConfiguration: config)?
                .withTintColor(UIColor.white.withAlphaComponent(0.85), renderingMode: .alwaysOriginal) {
                let origin = CGPoint(x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2 - size.height * 0.04)
                symbol.draw(at: origin)
            }

            let label = "\(year)" as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: size.height * 0.07, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.8),
            ]
            let textSize = label.size(withAttributes: attributes)
            label.draw(at: CGPoint(x: (size.width - textSize.width) / 2, y: size.height * 0.84), withAttributes: attributes)
        }
        return image.jpegData(compressionQuality: 0.85) ?? Data()
    }
}
#endif
