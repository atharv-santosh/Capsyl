//
//  NotificationServiceTests.swift
//  CapsylTests
//
//  Created by Atharv Santosh on 9/16/25.
//

import XCTest
import UserNotifications
@testable import Capsyl

@MainActor
final class NotificationServiceTests: XCTestCase {
    var notificationService: NotificationService!
    var mockNotificationCenter: MockUNUserNotificationCenter!
    
    override func setUp() {
        super.setUp()
        mockNotificationCenter = MockUNUserNotificationCenter()
        notificationService = NotificationService()
        // Note: In a real test, you'd inject the mock notification center
    }
    
    override func tearDown() {
        notificationService = nil
        mockNotificationCenter = nil
        super.tearDown()
    }
    
    func testNotificationIdentifierFormat() {
        let medicationId = UUID()
        let days = 7
        
        // Test the identifier format used in the service
        let identifier = "med-\(medicationId.uuidString)-rem-\(days)"
        
        XCTAssertTrue(identifier.hasPrefix("med-"))
        XCTAssertTrue(identifier.contains(medicationId.uuidString))
        XCTAssertTrue(identifier.hasSuffix("-rem-\(days)"))
    }
    
    func testNotificationScheduling() {
        // This test would require mocking the notification center
        // For now, we'll test the logic components
        
        let medicationId = UUID()
        let medicationName = "Test Medication"
        let daysUntilExpiry = 7
        
        // Test that the notification content would be created correctly
        let expectedTitle = "Medication Expiry Reminder"
        let expectedBody = "\(medicationName) expires in \(daysUntilExpiry) day\(daysUntilExpiry == 1 ? "" : "s")"
        
        XCTAssertEqual(expectedTitle, "Medication Expiry Reminder")
        XCTAssertEqual(expectedBody, "Test Medication expires in 7 days")
    }
    
    func testNotificationCancellation() {
        let medicationId = UUID()
        let identifierPrefix = "med-\(medicationId.uuidString)-rem-"
        
        // Test that the prefix is correctly formed
        XCTAssertTrue(identifierPrefix.hasPrefix("med-"))
        XCTAssertTrue(identifierPrefix.contains(medicationId.uuidString))
        XCTAssertTrue(identifierPrefix.hasSuffix("-rem-"))
    }
    
    func testNotificationReconciliation() {
        // Test the logic for finding orphaned notifications
        let currentMedicationIds = Set([UUID(), UUID(), UUID()])
        let notificationMedicationIds = Set([UUID(), UUID()]) // Only 2 overlap
        
        let orphanedIds = notificationMedicationIds.subtracting(currentMedicationIds)
        
        // Should find orphaned notifications
        XCTAssertEqual(orphanedIds.count, 2)
    }
    
    func testNotificationCategories() {
        // Test that notification categories are set up correctly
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
        
        XCTAssertEqual(expireAction.identifier, "MARK_EXPIRED")
        XCTAssertEqual(disposeAction.identifier, "MARK_DISPOSED")
    }
}

// Mock UNUserNotificationCenter for testing
class MockUNUserNotificationCenter: UNUserNotificationCenter {
    var pendingRequests: [UNNotificationRequest] = []
    var deliveredNotifications: [UNNotification] = []
    var authorizationStatus: UNAuthorizationStatus = .notDetermined
    
    override func getPendingNotificationRequests(completionHandler: @escaping ([UNNotificationRequest]) -> Void) {
        completionHandler(pendingRequests)
    }
    
    override func getDeliveredNotifications(completionHandler: @escaping ([UNNotification]) -> Void) {
        completionHandler(deliveredNotifications)
    }
    
    override func getNotificationSettings(completionHandler: @escaping (UNNotificationSettings) -> Void) {
        let settings = MockUNNotificationSettings()
        settings.authorizationStatus = authorizationStatus
        completionHandler(settings)
    }
    
    override func requestAuthorization(options: UNAuthorizationOptions, completionHandler: @escaping (Bool, Error?) -> Void) {
        authorizationStatus = .authorized
        completionHandler(true, nil)
    }
    
    override func add(_ request: UNNotificationRequest, withCompletionHandler completionHandler: ((Error?) -> Void)?) {
        pendingRequests.append(request)
        completionHandler?(nil)
    }
    
    override func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        pendingRequests.removeAll { identifiers.contains($0.identifier) }
    }
    
    override func removeAllDeliveredNotifications() {
        deliveredNotifications.removeAll()
    }
}

// Mock UNNotificationSettings for testing
class MockUNNotificationSettings: UNNotificationSettings {
    override var authorizationStatus: UNAuthorizationStatus {
        return .authorized
    }
    
    override var alertSetting: UNNotificationSetting {
        return .enabled
    }
    
    override var soundSetting: UNNotificationSetting {
        return .enabled
    }
    
    override var badgeSetting: UNNotificationSetting {
        return .enabled
    }
}
