//
//  CoreDataTests.swift
//  CapsylTests
//
//  Created by Atharv Santosh on 9/16/25.
//

import XCTest
import CoreData
@testable import Capsyl

final class CoreDataTests: XCTestCase {
    var persistenceController: PersistenceController!
    var context: NSManagedObjectContext!
    
    override func setUp() {
        super.setUp()
        persistenceController = PersistenceController(inMemory: true)
        context = persistenceController.container.viewContext
    }
    
    override func tearDown() {
        persistenceController = nil
        context = nil
        super.tearDown()
    }
    
    func testMedicationCreation() {
        // Create a medication
        let medication = Medication(context: context)
        medication.id = UUID()
        medication.name = "Test Medication"
        medication.brand = "Test Brand"
        medication.barcode = "1234567890123"
        medication.expiryDate = Date()
        medication.quantity = 50
        medication.addedAt = Date()
        medication.isDisposed = false
        medication.isUsed = false
        
        // Save context
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save medication: \(error)")
        }
        
        // Verify medication was saved
        let request: NSFetchRequest<Medication> = Medication.fetchRequest()
        do {
            let medications = try context.fetch(request)
            XCTAssertEqual(medications.count, 1)
            
            let savedMedication = medications.first!
            XCTAssertEqual(savedMedication.name, "Test Medication")
            XCTAssertEqual(savedMedication.brand, "Test Brand")
            XCTAssertEqual(savedMedication.barcode, "1234567890123")
            XCTAssertEqual(savedMedication.quantity, 50)
            XCTAssertFalse(savedMedication.isDisposed)
            XCTAssertFalse(savedMedication.isUsed)
        } catch {
            XCTFail("Failed to fetch medication: \(error)")
        }
    }
    
    func testMedicationUpdate() {
        // Create and save medication
        let medication = createTestMedication()
        
        // Update medication
        medication.name = "Updated Medication"
        medication.quantity = 100
        medication.isUsed = true
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to update medication: \(error)")
        }
        
        // Verify update
        let request: NSFetchRequest<Medication> = Medication.fetchRequest()
        do {
            let medications = try context.fetch(request)
            let updatedMedication = medications.first!
            XCTAssertEqual(updatedMedication.name, "Updated Medication")
            XCTAssertEqual(updatedMedication.quantity, 100)
            XCTAssertTrue(updatedMedication.isUsed)
        } catch {
            XCTFail("Failed to fetch updated medication: \(error)")
        }
    }
    
    func testMedicationDeletion() {
        // Create and save medication
        let medication = createTestMedication()
        
        // Delete medication
        context.delete(medication)
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to delete medication: \(error)")
        }
        
        // Verify deletion
        let request: NSFetchRequest<Medication> = Medication.fetchRequest()
        do {
            let medications = try context.fetch(request)
            XCTAssertEqual(medications.count, 0)
        } catch {
            XCTFail("Failed to fetch medications after deletion: \(error)")
        }
    }
    
    func testPersonCreation() {
        let person = Person(context: context)
        person.id = UUID()
        person.name = "John Doe"
        person.relation = "Self"
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save person: \(error)")
        }
        
        let request: NSFetchRequest<Person> = Person.fetchRequest()
        do {
            let persons = try context.fetch(request)
            XCTAssertEqual(persons.count, 1)
            XCTAssertEqual(persons.first?.name, "John Doe")
        } catch {
            XCTFail("Failed to fetch person: \(error)")
        }
    }
    
    func testMedicationPersonRelationship() {
        // Create person
        let person = Person(context: context)
        person.id = UUID()
        person.name = "John Doe"
        
        // Create medication
        let medication = Medication(context: context)
        medication.id = UUID()
        medication.name = "Test Medication"
        medication.person = person
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save medication with person: \(error)")
        }
        
        // Verify relationship
        XCTAssertEqual(medication.person?.name, "John Doe")
        XCTAssertTrue(person.medications?.contains(medication) ?? false)
    }
    
    func testDisposalSiteCreation() {
        let site = DisposalSite(context: context)
        site.id = UUID()
        site.name = "Test Pharmacy"
        site.address = "123 Main St"
        site.lat = 40.7128
        site.lon = -74.0060
        site.source = "MapKit"
        site.lastFetched = Date()
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save disposal site: \(error)")
        }
        
        let request: NSFetchRequest<DisposalSite> = DisposalSite.fetchRequest()
        do {
            let sites = try context.fetch(request)
            XCTAssertEqual(sites.count, 1)
            XCTAssertEqual(sites.first?.name, "Test Pharmacy")
        } catch {
            XCTFail("Failed to fetch disposal site: \(error)")
        }
    }
    
    func testAuditLogCreation() {
        let log = AuditLog(context: context)
        log.id = UUID()
        log.action = "MEDICATION_ADDED"
        log.details = "Added Test Medication"
        log.timestamp = Date()
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save audit log: \(error)")
        }
        
        let request: NSFetchRequest<AuditLog> = AuditLog.fetchRequest()
        do {
            let logs = try context.fetch(request)
            XCTAssertEqual(logs.count, 1)
            XCTAssertEqual(logs.first?.action, "MEDICATION_ADDED")
        } catch {
            XCTFail("Failed to fetch audit log: \(error)")
        }
    }
    
    func testMedicationSorting() {
        // Create multiple medications with different expiry dates
        let medication1 = createTestMedication(name: "Medication 1", expiryDate: Date().addingTimeInterval(86400)) // 1 day from now
        let medication2 = createTestMedication(name: "Medication 2", expiryDate: Date().addingTimeInterval(172800)) // 2 days from now
        let medication3 = createTestMedication(name: "Medication 3", expiryDate: Date().addingTimeInterval(259200)) // 3 days from now
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save medications: \(error)")
        }
        
        // Test sorting by expiry date
        let request: NSFetchRequest<Medication> = Medication.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Medication.expiryDate, ascending: true)]
        
        do {
            let medications = try context.fetch(request)
            XCTAssertEqual(medications.count, 3)
            XCTAssertEqual(medications[0].name, "Medication 1") // Expires first
            XCTAssertEqual(medications[1].name, "Medication 2")
            XCTAssertEqual(medications[2].name, "Medication 3") // Expires last
        } catch {
            XCTFail("Failed to fetch sorted medications: \(error)")
        }
    }
    
    func testMedicationFiltering() {
        // Create medications with different statuses
        let activeMedication = createTestMedication(name: "Active", isDisposed: false, isUsed: false)
        let disposedMedication = createTestMedication(name: "Disposed", isDisposed: true, isUsed: false)
        let usedMedication = createTestMedication(name: "Used", isDisposed: false, isUsed: true)
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save medications: \(error)")
        }
        
        // Test filtering active medications
        let request: NSFetchRequest<Medication> = Medication.fetchRequest()
        request.predicate = NSPredicate(format: "isDisposed == NO AND isUsed == NO")
        
        do {
            let activeMedications = try context.fetch(request)
            XCTAssertEqual(activeMedications.count, 1)
            XCTAssertEqual(activeMedications.first?.name, "Active")
        } catch {
            XCTFail("Failed to fetch active medications: \(error)")
        }
    }
    
    // Helper method to create test medication
    private func createTestMedication(
        name: String = "Test Medication",
        expiryDate: Date = Date(),
        isDisposed: Bool = false,
        isUsed: Bool = false
    ) -> Medication {
        let medication = Medication(context: context)
        medication.id = UUID()
        medication.name = name
        medication.brand = "Test Brand"
        medication.barcode = "1234567890123"
        medication.expiryDate = expiryDate
        medication.quantity = 50
        medication.addedAt = Date()
        medication.isDisposed = isDisposed
        medication.isUsed = isUsed
        return medication
    }
}
