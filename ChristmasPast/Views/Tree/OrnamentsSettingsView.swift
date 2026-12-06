import CoreData
import SwiftUI

/// Settings → Ornaments (owner and co-owners): drag to change where they hang, tap one to rename,
/// recolor or delete it, and add a new one.
struct OrnamentsSettingsView: View {
    @ObservedObject var tree: Tree
    @FetchRequest private var ornaments: FetchedResults<Ornament>
    @State private var editing: EditorTarget?

    init(tree: Tree) {
        self.tree = tree
        _ornaments = FetchRequest(
            sortDescriptors: [SortDescriptor(\Ornament.position)],
            predicate: NSPredicate(format: "tree == %@ AND isStar == NO", tree),
            animation: .default
        )
    }

    var body: some View {
        List {
            Section {
                ForEach(ornaments, id: \.objectID) { ornament in
                    Button { editing = .existing(ornament) } label: {
                        OrnamentRow(ornament: ornament)
                    }
                    .accessibilityHint("Rename or delete")
                }
                .onMove { source, destination in
                    tree.moveOrnaments(fromOffsets: source, toOffset: destination)
                    PersistenceController.shared.save()
                }
                .deleteDisabled(true)

                if tree.canAddOrnament {
                    Button { editing = .new } label: {
                        Label("Add an Ornament", systemImage: "plus")
                    }
                    .moveDisabled(true)
                }
            } footer: {
                if ornaments.isEmpty {
                    Text("No ornaments yet. Add one for each family.")
                } else {
                    Text("Drag to change where they hang. The first one hangs at the top, under the star. Tap one to rename or delete it.")
                }
            }
        }
        // Always showing the drag handles: there's nothing else to edit here.
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Ornaments")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { target in
            switch target {
            case .new: OrnamentEditorSheet(tree: tree)
            case .existing(let ornament): OrnamentEditorSheet(tree: tree, ornament: ornament)
            }
        }
    }

    private enum EditorTarget: Identifiable {
        case new
        case existing(Ornament)

        var id: String {
            switch self {
            case .new: "new"
            case .existing(let ornament): ornament.objectID.uriRepresentation().absoluteString
            }
        }
    }
}

/// A small bauble with the cover photo, the name, and who's on it.
private struct OrnamentRow: View {
    @ObservedObject var ornament: Ornament

    var body: some View {
        HStack(spacing: 14) {
            HeaderBauble(color: ornament.ornamentColor, cover: ornament.coverItem?.thumbnail, size: 36, showsRing: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(ornament.name ?? "Ornament")
                    .foregroundStyle(Color.primary)  // not the button's blue
                    .lineLimit(1)
                Text("\(ornament.peopleNames) \u{00B7} \(ornament.mediaCountText)")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension Ornament {
    /// "Sarah, Mike", "Sarah, Mike and 2 more", "No one yet".
    var peopleNames: String {
        let names = people.map(\.name)
        switch names.count {
        case 0: return "No one yet"
        case 1, 2: return names.joined(separator: ", ")
        default: return "\(names[0]), \(names[1]) and \(names.count - 2) more"
        }
    }
}
