#if DEBUG
import Foundation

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
        persistence.save()
    }
}
#endif
