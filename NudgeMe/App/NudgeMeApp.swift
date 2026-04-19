import SwiftUI
import SwiftData
import AppIntents
import UserNotifications

@main
struct NudgeMeApp: App {
    @StateObject private var notificationService = NotificationService.shared

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([DueItem.self, DeliveryItem.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .onAppear {
                    notificationService.requestPermission()
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
