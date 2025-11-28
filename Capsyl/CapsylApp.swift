
import SwiftUI
import CoreData
import UserNotifications
import UIKit

@main
struct CapsylApp: App {
    let persistenceController = PersistenceController.shared
    @StateObject private var notificationService = NotificationService()
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)
    @State private var showingDisposalPopup = false
    @State private var notificationMedicationName = ""

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .environmentObject(notificationService)
                        .onAppear {
                            setupNotifications()
                            setupNotificationHandling()
                            setupMemoryPressureHandling()
                        }
                .sheet(isPresented: $showingDisposalPopup) {
                    DisposalNotificationPopup(
                        medicationName: notificationMedicationName,
                        isPresented: $showingDisposalPopup
                    )
                }
        }
    }

    private func setupNotifications() {
        Task {

            let authorized = await notificationService.requestAuthorization()

            notificationService.setupNotificationCategories()

            let medications = fetchAllMedications()
            notificationService.reconcileNotifications(with: medications)

            notificationService.cleanupOldNotifications()
        }
    }

    private func fetchAllMedications() -> [Medication] {
        let request: NSFetchRequest<Medication> = Medication.fetchRequest()
        do {
            return try persistenceController.container.viewContext.fetch(request)
        } catch {
            return []
        }
    }

    private func setupNotificationHandling() {

        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("NotificationTapped"),
            object: nil,
            queue: .main
        ) { notification in
            handleNotificationTap(userInfo: notification.userInfo as? [String: Any])
        }
    }

    private func handleNotificationTap(userInfo: [String: Any]?) {
        guard let userInfo = userInfo,
              let medicationName = userInfo["medicationName"] as? String else {
            return
        }

        DispatchQueue.main.async {
            self.notificationMedicationName = medicationName
            self.showingDisposalPopup = true
        }
    }

    private func setupMemoryPressureHandling() {

        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            handleMemoryPressure()
        }
    }

    private func handleMemoryPressure() {

        URLCache.shared.removeAllCachedResponses()

        DispatchQueue.global(qos: .background).async {

        }
    }
}

struct DisposalNotificationPopup: View {
    let medicationName: String
    @Binding var isPresented: Bool
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {

                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(currentProfileAccentColor)

                Text("Time to Dispose!")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)

                VStack(spacing: 8) {
                    Text("Your medicine")
                        .font(.body)
                        .foregroundColor(.secondary)

                    Text(medicationName)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)

                    Text("has expired and should be disposed of safely.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 12) {
                    NavigationLink(destination: DisposalMapView(context: viewContext)) {
                        HStack {
                            Image(systemName: "map")
                            Text("Find Disposal Sites")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(currentProfileAccentColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }

                    Button("Remind Me Later") {
                        isPresented = false
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.gray.opacity(0.2))
                    .foregroundColor(.primary)
                    .cornerRadius(12)
                }

                Spacer()
            }
            .padding(24)
            .navigationTitle("Medicine Expired")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        isPresented = false
                    }
                }
            }
        }
    }
}
