import SwiftUI

@main
struct ChristmasPastApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var session = AppSession.shared

    private let persistence = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            if PersistenceController.isRunningTests {
                Color.clear  // tests don't need a UI, and RootView would call iCloud
            } else {
                RootView()
                    .environment(\.managedObjectContext, persistence.container.viewContext)
                    .environment(session)
            }
        }
    }
}
