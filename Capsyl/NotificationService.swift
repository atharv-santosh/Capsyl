//
//  NotificationService.swift
//  Capsyl
//
//  Created by Atharv Santosh on 9/16/25.
//

import UserNotifications
import CoreData
import Combine

class NotificationService: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @Published var isAuthorized = false

    private let notificationCenter = UNUserNotificationCenter.current()

    override init() {
        super.init()
        notificationCenter.delegate = self
        checkAuthorizationStatus()
    }

    func checkAuthorizationStatus() {
        notificationCenter.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.authorizationStatus = settings.authorizationStatus
                self?.isAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
            await MainActor.run {
                isAuthorized = granted
            }
            return granted
        } catch {
            return false
        }
    }

    func scheduleMedicationReminders(for medication: Medication) {
        guard isAuthorized,
              let expiryDate = medication.expiryDate,
              let medicationId = medication.id else { return }

        let leadTimes = [30, 7, 1]

        for days in leadTimes {
            let reminderDate = Calendar.current.date(byAdding: .day, value: -days, to: expiryDate)!

            if reminderDate > Date() {
                scheduleNotification(
                    medicationId: medicationId,
                    medicationName: medication.name ?? "Unknown Medication",
                    daysUntilExpiry: days,
                    reminderDate: reminderDate
                )
            }
        }

        scheduleDailyReminderNotifications(for: medication)
    }

    func scheduleDailyReminderNotifications(for medication: Medication) {
        guard isAuthorized,
              let expiryDate = medication.expiryDate,
              let medicationId = medication.id else { return }

        guard expiryDate < Date() else { return }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let expiryDay = calendar.startOfDay(for: expiryDate)

        let daysSinceExpiry = calendar.dateComponents([.day], from: expiryDay, to: today).day ?? 0

        for dayOffset in 0..<30 {
            let reminderDate = calendar.date(byAdding: .day, value: dayOffset, to: today)!
            let reminderTime = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: reminderDate)!

            if reminderTime > Date() {
                scheduleDailyReminderNotification(
                    medicationId: medicationId,
                    medicationName: medication.name ?? "Unknown Medication",
                    daysSinceExpiry: daysSinceExpiry + dayOffset,
                    reminderDate: reminderTime
                )
            }
        }
    }

    private func scheduleNotification(
        medicationId: UUID,
        medicationName: String,
        daysUntilExpiry: Int,
        reminderDate: Date
    ) {
        let identifier = "med-\(medicationId.uuidString)-rem-\(daysUntilExpiry)"

        let content = UNMutableNotificationContent()
        content.title = "Medicine Expiry Reminder"
        content.body = "\(medicationName) expires in \(daysUntilExpiry) day\(daysUntilExpiry == 1 ? "" : "s")"
        content.sound = .default
        content.badge = 1

        content.userInfo = [
            "medicationId": medicationId.uuidString,
            "medicationName": medicationName,
            "daysUntilExpiry": daysUntilExpiry
        ]

        let dateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminderDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        notificationCenter.add(request) { error in

        }
    }

    private func scheduleDailyReminderNotification(
        medicationId: UUID,
        medicationName: String,
        daysSinceExpiry: Int,
        reminderDate: Date
    ) {
        let identifier = "med-\(medicationId.uuidString)-daily-\(daysSinceExpiry)"

        let content = UNMutableNotificationContent()
        content.title = "Medicine Reminder"
        content.body = "\(medicationName) has been expired for \(daysSinceExpiry) day\(daysSinceExpiry == 1 ? "" : "s"). Please dispose of it safely."
        content.sound = .default
        content.badge = 1

        content.userInfo = [
            "medicationId": medicationId.uuidString,
            "medicationName": medicationName,
            "daysSinceExpiry": daysSinceExpiry,
            "isDailyReminder": true
        ]

        let dateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminderDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        notificationCenter.add(request) { error in

        }
    }

    func cancelMedicationReminders(for medicationId: UUID) {
        let reminderPrefix = "med-\(medicationId.uuidString)-rem-"
        let dailyPrefix = "med-\(medicationId.uuidString)-daily-"

        notificationCenter.getPendingNotificationRequests { requests in
            let medicationRequests = requests.filter {
                $0.identifier.hasPrefix(reminderPrefix) || $0.identifier.hasPrefix(dailyPrefix)
            }

                    let identifiers = medicationRequests.map { $0.identifier }
                    self.notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
                }
    }

    func cancelAllMedicationReminders() {
        notificationCenter.getPendingNotificationRequests { requests in
            let medicationRequests = requests.filter { $0.identifier.hasPrefix("med-") }
            let identifiers = medicationRequests.map { $0.identifier }

            self.notificationCenter.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
    }

    func cleanupOldNotifications() {

        notificationCenter.getDeliveredNotifications { deliveredNotifications in
            let oldNotifications = deliveredNotifications.filter { notification in
                let date = notification.date
                return Date().timeIntervalSince(date) > 7 * 24 * 60 * 60
            }

            let identifiers = oldNotifications.map { $0.request.identifier }
            self.notificationCenter.removeDeliveredNotifications(withIdentifiers: identifiers)
        }
    }

    func reconcileNotifications(with medications: [Medication]) {

        notificationCenter.getPendingNotificationRequests { requests in
            let medicationRequests = requests.filter { $0.identifier.hasPrefix("med-") }

            let notificationMedicationIds: Set<UUID> = Set(medicationRequests.compactMap { request -> UUID? in
                let components = request.identifier.components(separatedBy: "-")
                guard components.count >= 3,
                      components[0] == "med",
                      let uuid = UUID(uuidString: components[1]) else { return nil }
                return uuid
            })

            let currentMedicationIds = Set(medications.compactMap { $0.id })

            let orphanedIds = notificationMedicationIds.subtracting(currentMedicationIds)

            for orphanedId in orphanedIds {
                self.cancelMedicationReminders(for: orphanedId)
            }

            for medication in medications {
                if let medicationId = medication.id,
                   !notificationMedicationIds.contains(medicationId),
                   !medication.isDisposed,
                   !medication.isUsed {
                    self.scheduleMedicationReminders(for: medication)
                }
            }
        }
    }

    func scheduleTestNotification() {
        guard isAuthorized else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "Test Notification"
        content.body = "This is a test notification to verify the notification service is working."
        content.sound = .default
        content.badge = 1

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: "test-notification", content: content, trigger: trigger)

        notificationCenter.add(request) { error in

        }
    }

    func printNotificationStatus() {

    }

    func forceRequestAuthorization() async -> Bool {
        let result = await requestAuthorization()
        return result
    }

    func testAllNotificationTypes() {

        let immediateContent = UNMutableNotificationContent()
        immediateContent.title = "Test: Immediate Notification"
        immediateContent.body = "This tests immediate notifications (3 seconds)"
        immediateContent.sound = .default
        immediateContent.badge = 1

        let immediateTrigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        let immediateRequest = UNNotificationRequest(identifier: "test-immediate", content: immediateContent, trigger: immediateTrigger)

        let expiryContent = UNMutableNotificationContent()
        expiryContent.title = "Test: Expiry Reminder"
        expiryContent.body = "This tests expiry reminder notifications (10 seconds)"
        expiryContent.sound = .default
        expiryContent.badge = 1

        let expiryTrigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        let expiryRequest = UNNotificationRequest(identifier: "test-expiry", content: expiryContent, trigger: expiryTrigger)

        let dailyContent = UNMutableNotificationContent()
        dailyContent.title = "Test: Daily Reminder"
        dailyContent.body = "This tests daily reminder notifications (15 seconds)"
        dailyContent.sound = .default
        dailyContent.badge = 1

        let dailyTrigger = UNTimeIntervalNotificationTrigger(timeInterval: 15, repeats: false)
        let dailyRequest = UNNotificationRequest(identifier: "test-daily", content: dailyContent, trigger: dailyTrigger)

        notificationCenter.add(immediateRequest) { error in

        }

        notificationCenter.add(expiryRequest) { error in

        }

        notificationCenter.add(dailyRequest) { error in

        }
    }

    func checkNotificationsForMedication(_ medicationId: UUID) {

    }

    func scheduleImmediateMedicationNotification(for medication: Medication) {
        guard isAuthorized else {
            return
        }

        guard let medicationId = medication.id,
              let medicationName = medication.name else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "Medicine Added!"
        content.body = "\(medicationName) has been added to your medication list."
        content.sound = .default
        content.badge = 1

        content.userInfo = [
            "medicationId": medicationId.uuidString,
            "medicationName": medicationName,
            "isImmediateTest": true
        ]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        let identifier = "med-\(medicationId.uuidString)-immediate-test"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        notificationCenter.add(request) { error in

        }
    }
}

extension NotificationService {
    func setupNotificationCategories() {
        let expireAction = UNNotificationAction(
            identifier: "MARK_EXPIRED",
            title: "Mark as Expired",
            options: []
        )

        let disposeAction = UNNotificationAction(
            identifier: "MARK_DISPOSED",
            title: "Mark as Disposed",
            options: []
        )

        let category = UNNotificationCategory(
            identifier: "MEDICATION_EXPIRY",
            actions: [expireAction, disposeAction],
            intentIdentifiers: [],
            options: []
        )

        notificationCenter.setNotificationCategories([category])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo

        NotificationCenter.default.post(
            name: NSNotification.Name("NotificationTapped"),
            object: nil,
            userInfo: userInfo
        )

        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {

        completionHandler([.banner, .sound, .badge])
    }
}
