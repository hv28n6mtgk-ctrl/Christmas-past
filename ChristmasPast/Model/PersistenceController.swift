import CloudKit
import CoreData

/// Owns the Core Data stack and its iCloud sync.
///
/// Two stores, both synced by `NSPersistentCloudKitContainer`:
/// - **Private store**: trees *you* created. Lives in your own iCloud (for the tree owner, that's Dad).
/// - **Shared store**: trees other people shared with you through an invite link.
///
/// A tree and everything in it (ornaments, photos, members) always lives in the same store.
/// When adding objects to a tree, use `insert(_:alongside:)` so they land in the right store.
final class PersistenceController {
    static let containerIdentifier = "iCloud.com.ChristmasPast.app"

    /// Unit tests run inside the app. They must stay off iCloud: test builds aren't signed with the
    /// iCloud entitlement, and CloudKit stops the app if it's touched without one.
    static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    static let shared: PersistenceController = {
        #if DEBUG
        if !isRunningTests && DemoData.isEnabled {
            let demo = PersistenceController(inMemory: true)
            DemoData.seed(into: demo, ornaments: DemoData.ornamentCount)
            return demo
        }
        #endif
        return PersistenceController(inMemory: isRunningTests)
    }()

    let container: NSPersistentCloudKitContainer
    private(set) var privateStore: NSPersistentStore?
    private(set) var sharedStore: NSPersistentStore?

    /// Loaded once and shared, so tests and previews that make extra in-memory stacks
    /// don't confuse Core Data with duplicate copies of the same entities.
    private static let model: NSManagedObjectModel = {
        guard let url = Bundle.main.url(forResource: "ChristmasPast", withExtension: "momd"),
              let model = NSManagedObjectModel(contentsOf: url) else {
            fatalError("ChristmasPast.momd is missing from the app bundle")
        }
        return model
    }()

    init(inMemory: Bool = false) {
        container = NSPersistentCloudKitContainer(name: "ChristmasPast", managedObjectModel: Self.model)

        let baseURL = NSPersistentContainer.defaultDirectoryURL()
        let privateDescription = NSPersistentStoreDescription(url: baseURL.appendingPathComponent("Private.sqlite"))
        let sharedDescription = NSPersistentStoreDescription(url: baseURL.appendingPathComponent("Shared.sqlite"))

        for (description, scope) in [(privateDescription, CKDatabase.Scope.private), (sharedDescription, .shared)] {
            description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            if inMemory {
                description.url = URL(fileURLWithPath: "/dev/null").appendingPathComponent(scope == .private ? "private" : "shared")
                description.type = NSInMemoryStoreType
                description.cloudKitContainerOptions = nil
            } else {
                let options = NSPersistentCloudKitContainerOptions(containerIdentifier: Self.containerIdentifier)
                options.databaseScope = scope
                description.cloudKitContainerOptions = options
            }
        }
        container.persistentStoreDescriptions = [privateDescription, sharedDescription]

        container.loadPersistentStores { [self] description, error in
            if let error {
                // A store that can't load means the app can't work at all. Crash loudly while we build.
                fatalError("Couldn't load \(description.url?.lastPathComponent ?? "store"): \(error)")
            }
            guard let url = description.url,
                  let store = container.persistentStoreCoordinator.persistentStore(for: url) else { return }
            if url == sharedDescription.url {
                sharedStore = store
            } else {
                privateStore = store
            }
        }

        let context = container.viewContext
        context.automaticallyMergesChangesFromParent = true
        context.mergePolicy = NSMergeByPropertyStoreTrumpMergePolicy
        context.transactionAuthor = "app"
        try? context.setQueryGenerationFrom(.current)

        #if DEBUG
        // Run once with this launch argument (Edit Scheme → Arguments) to push every
        // entity and field to the iCloud *development* schema before deploying to production.
        if !inMemory, ProcessInfo.processInfo.arguments.contains("-InitializeCloudKitSchema") {
            do {
                try container.initializeCloudKitSchema()
                print("CloudKit schema initialized.")
            } catch {
                print("CloudKit schema initialization failed: \(error)")
            }
        }
        #endif
    }

    // MARK: - Saving

    func save(_ context: NSManagedObjectContext? = nil) {
        let context = context ?? container.viewContext
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("Save failed: \(error)")
            context.rollback()
        }
    }

    // MARK: - Stores and sharing

    /// Creates a new object in the same store as `parent`, so a participant's new photo
    /// goes into the shared tree instead of their own private store.
    func insert<T: NSManagedObject>(_ type: T.Type, alongside parent: NSManagedObject) -> T {
        let context = parent.managedObjectContext ?? container.viewContext
        let object = T(context: context)
        if let store = parent.objectID.persistentStore {
            context.assign(object, to: store)
        }
        return object
    }

    /// True when this object belongs to a tree someone else shared with us.
    func isInSharedStore(_ object: NSManagedObject) -> Bool {
        object.objectID.persistentStore == sharedStore
    }

    /// The iCloud share for a tree, if it has been shared yet.
    func existingShare(for tree: Tree) -> CKShare? {
        (try? container.fetchShares(matching: [tree.objectID]))?[tree.objectID]
    }

    /// Shares the tree (or returns its existing share) so the owner can send the invite link.
    /// Anyone with the link can join and edit; the app itself enforces who can edit what.
    func share(_ tree: Tree) async throws -> CKShare {
        if let share = existingShare(for: tree) {
            return share
        }
        let (_, share, _) = try await container.share([tree], to: nil)
        share[CKShare.SystemFieldKey.title] = tree.name
        share.publicPermission = .readWrite
        guard let store = tree.objectID.persistentStore else { return share }
        return try await container.persistUpdatedShare(share, in: store)
    }
}
