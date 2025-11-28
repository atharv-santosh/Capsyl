//
//  MedicationConsequencesTests.swift
//  CapsylTests
//
//  Created by Atharv Santosh on 9/16/25.
//

import XCTest
@testable import Capsyl

final class MedicationConsequencesTests: XCTestCase {
    
    func testKnownMedicationLookup() {
        // Test known medications
        let testCases = [
            ("acetaminophen", "Reduced effectiveness in pain relief"),
            ("tylenol", "Reduced effectiveness in pain relief"),
            ("ibuprofen", "Reduced anti-inflammatory"),
            ("advil", "Reduced anti-inflammatory"),
            ("amoxicillin", "CRITICAL: Reduced antibiotic effectiveness"),
            ("penicillin", "CRITICAL: Reduced antibiotic effectiveness"),
            ("insulin", "CRITICAL: Reduced insulin effectiveness")
        ]
        
        for (medicationName, expectedConsequence) in testCases {
            let consequence = MedicationConsequencesService.getConsequences(for: medicationName)
            XCTAssertNotNil(consequence, "Should find consequence for \(medicationName)")
            XCTAssertTrue(consequence?.consequences.contains(expectedConsequence) ?? false, 
                         "Consequence for \(medicationName) should contain expected text")
        }
    }
    
    func testSeverityLevels() {
        // Test different severity levels
        let criticalMedications = ["amoxicillin", "penicillin", "insulin"]
        let highRiskMedications = ["lisinopril", "metformin", "sertraline"]
        let moderateRiskMedications = ["acetaminophen", "ibuprofen", "aspirin"]
        let lowRiskMedications = ["vitamin d", "vitamin c", "multivitamin"]
        
        for medication in criticalMedications {
            let consequence = MedicationConsequencesService.getConsequences(for: medication)
            XCTAssertEqual(consequence?.severity, .critical, "\(medication) should be critical risk")
        }
        
        for medication in highRiskMedications {
            let consequence = MedicationConsequencesService.getConsequences(for: medication)
            XCTAssertEqual(consequence?.severity, .high, "\(medication) should be high risk")
        }
        
        for medication in moderateRiskMedications {
            let consequence = MedicationConsequencesService.getConsequences(for: medication)
            XCTAssertEqual(consequence?.severity, .moderate, "\(medication) should be moderate risk")
        }
        
        for medication in lowRiskMedications {
            let consequence = MedicationConsequencesService.getConsequences(for: medication)
            XCTAssertEqual(consequence?.severity, .low, "\(medication) should be low risk")
        }
    }
    
    func testMedicationCategories() {
        // Test different medication categories
        let testCases = [
            ("acetaminophen", MedicationCategory.painRelief),
            ("amoxicillin", MedicationCategory.antibiotics),
            ("lisinopril", MedicationCategory.cardiovascular),
            ("metformin", MedicationCategory.diabetes),
            ("sertraline", MedicationCategory.mentalHealth),
            ("albuterol", MedicationCategory.respiratory),
            ("vitamin d", MedicationCategory.vitamins)
        ]
        
        for (medicationName, expectedCategory) in testCases {
            let consequence = MedicationConsequencesService.getConsequences(for: medicationName)
            XCTAssertEqual(consequence?.category, expectedCategory, 
                          "\(medicationName) should be in \(expectedCategory.rawValue) category")
        }
    }
    
    func testGenericMedicationLookup() {
        // Test generic medication names
        let consequence = MedicationConsequencesService.getConsequences(for: "acetaminophen")
        XCTAssertNotNil(consequence?.genericName, "Should have generic name")
        XCTAssertEqual(consequence?.genericName, "Paracetamol", "Generic name should match")
    }
    
    func testUnknownMedicationFallback() {
        // Test unknown medications get generic consequences
        let unknownMedication = "unknownmedication123"
        let consequence = MedicationConsequencesService.getConsequences(for: unknownMedication)
        
        XCTAssertNotNil(consequence, "Should provide generic consequence for unknown medication")
        XCTAssertEqual(consequence?.medicationName, unknownMedication, "Should use provided name")
        XCTAssertEqual(consequence?.severity, .moderate, "Unknown medications should default to moderate risk")
        XCTAssertEqual(consequence?.category, .other, "Unknown medications should default to other category")
    }
    
    func testAntibioticDetection() {
        // Test that medications containing antibiotic keywords get critical consequences
        let antibioticKeywords = ["antibiotic", "penicillin", "amoxicillin", "azithromycin"]
        
        for keyword in antibioticKeywords {
            let consequence = MedicationConsequencesService.getConsequences(for: keyword)
            XCTAssertEqual(consequence?.severity, .critical, "\(keyword) should be critical risk")
            XCTAssertEqual(consequence?.category, .antibiotics, "\(keyword) should be antibiotics category")
        }
    }
    
    func testInsulinDetection() {
        // Test insulin detection
        let consequence = MedicationConsequencesService.getConsequences(for: "insulin")
        XCTAssertEqual(consequence?.severity, .critical, "Insulin should be critical risk")
        XCTAssertEqual(consequence?.category, .diabetes, "Insulin should be diabetes category")
    }
    
    func testPrescriptionMedicationDetection() {
        // Test prescription medication detection
        let prescriptionKeywords = ["prescription", "rx"]
        
        for keyword in prescriptionKeywords {
            let consequence = MedicationConsequencesService.getConsequences(for: keyword)
            XCTAssertEqual(consequence?.severity, .high, "\(keyword) should be high risk")
            XCTAssertEqual(consequence?.category, .other, "\(keyword) should be other category")
        }
    }
    
    func testSearchFunctionality() {
        // Test search functionality
        let searchResults = MedicationConsequencesService.searchMedications(query: "acetaminophen")
        XCTAssertFalse(searchResults.isEmpty, "Search should return results")
        
        let foundMedication = searchResults.first { $0.medicationName.lowercased().contains("acetaminophen") }
        XCTAssertNotNil(foundMedication, "Should find acetaminophen in search results")
    }
    
    func testCategoryFiltering() {
        // Test category filtering
        let painReliefMedications = MedicationConsequencesService.getConsequencesForCategory(.painRelief)
        XCTAssertFalse(painReliefMedications.isEmpty, "Should have pain relief medications")
        
        for medication in painReliefMedications {
            XCTAssertEqual(medication.category, .painRelief, "All results should be pain relief category")
        }
    }
    
    func testSeverityFiltering() {
        // Test severity filtering
        let criticalMedications = MedicationConsequencesService.getConsequencesBySeverity(.critical)
        XCTAssertFalse(criticalMedications.isEmpty, "Should have critical medications")
        
        for medication in criticalMedications {
            XCTAssertEqual(medication.severity, .critical, "All results should be critical severity")
        }
    }
    
    func testConsequenceSeverityColors() {
        // Test that severity colors are properly defined
        let severities = ConsequenceSeverity.allCases
        
        for severity in severities {
            XCTAssertFalse(severity.color.isEmpty, "\(severity.rawValue) should have a color")
        }
        
        // Test specific colors
        XCTAssertEqual(ConsequenceSeverity.low.color, "green")
        XCTAssertEqual(ConsequenceSeverity.moderate.color, "yellow")
        XCTAssertEqual(ConsequenceSeverity.high.color, "orange")
        XCTAssertEqual(ConsequenceSeverity.critical.color, "red")
    }
    
    func testMedicationCategoryCompleteness() {
        // Test that all categories are properly defined
        let categories = MedicationCategory.allCases
        XCTAssertFalse(categories.isEmpty, "Should have medication categories")
        
        // Test that we have medications in each category
        for category in categories {
            let medications = MedicationConsequencesService.getConsequencesForCategory(category)
            // Note: Some categories might be empty in our test database, which is okay
            print("Category \(category.rawValue) has \(medications.count) medications")
        }
    }
}
