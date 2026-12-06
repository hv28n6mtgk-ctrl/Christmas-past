#if DEBUG
import SwiftUI
import UIKit

/// A pretend tree for trying the app without iCloud (simulator, previews).
/// Turn it on with the launch argument `-DemoTree 8` (Edit Scheme → Arguments; any count 1–20).
/// Nothing is saved: the demo lives in memory and disappears when the app quits.
enum DemoData {
    static var ornamentCount: Int { UserDefaults.standard.integer(forKey: "DemoTree") }
    static var isEnabled: Bool { ornamentCount > 0 }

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
        let tree = Tree.create(named: "Our Christmas Tree", ownerID: userID, ownerName: "You", in: persistence)
        tree.uuid = treeID
        let me = tree.member(withUserID: userID)
        for (i, family) in families.prefix(min(count, TreeRules.maxOrnaments)).enumerated() {
            let ornament = tree.addOrnament(named: family.0, color: family.1, in: persistence)
            if i == 2 { me?.ornament = ornament }
        }
        seedPhotos(in: tree, persistence: persistence)
        persistence.save()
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
