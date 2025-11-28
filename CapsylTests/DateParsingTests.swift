//
//  DateParsingTests.swift
//  CapsylTests
//
//  Created by Atharv Santosh on 9/16/25.
//

import XCTest
@testable import Capsyl

final class DateParsingTests: XCTestCase {
    
    func testExpiryDateParsing() {
        // Test cases with expected results
        let testCases: [(String, Date?, Double, Bool)] = [
            // EXP formats
            ("EXP 08/25", createDate(year: 2025, month: 8, day: 31), 0.9, false),
            ("EXP: 08/25", createDate(year: 2025, month: 8, day: 31), 0.9, false),
            ("EXP 12/2025", createDate(year: 2025, month: 12, day: 31), 0.9, false),
            ("EXP 1/2026", createDate(year: 2026, month: 1, day: 31), 0.9, false),
            
            // Best before formats
            ("Best before 12-24", createDate(year: 2024, month: 12, day: 31), 0.85, false),
            ("BEST BEFORE 06/2025", createDate(year: 2025, month: 6, day: 30), 0.85, false),
            
            // Use by formats
            ("Use by 03/25", createDate(year: 2025, month: 3, day: 31), 0.85, false),
            ("USE BY 09-2026", createDate(year: 2026, month: 9, day: 30), 0.85, false),
            
            // DD/MM/YYYY formats
            ("10/11/2026", createDate(year: 2026, month: 11, day: 10), 0.8, false),
            ("25-12-2025", createDate(year: 2025, month: 12, day: 25), 0.8, false),
            
            // MM/YYYY formats
            ("08/2025", createDate(year: 2025, month: 8, day: 31), 0.7, false),
            ("12/2024", createDate(year: 2024, month: 12, day: 31), 0.7, false),
            
            // MM-YY formats
            ("08-25", createDate(year: 2025, month: 8, day: 31), 0.6, false),
            ("12-24", createDate(year: 2024, month: 12, day: 31), 0.6, false),
            
            // Suspicious years (should be flagged)
            ("EXP 08/95", createDate(year: 2095, month: 8, day: 31), 0.45, true), // 2095 > currentYear + 20
            ("EXP 08/19", createDate(year: 2019, month: 8, day: 31), 0.45, true), // 2019 < 2000 (if current year > 2019)
        ]
        
        for (input, expectedDate, expectedConfidence, expectedSuspicious) in testCases {
            let results = DateParsing.parseExpiry(from: input)
            
            if let expectedDate = expectedDate {
                XCTAssertFalse(results.isEmpty, "Should find date in: \(input)")
                
                if let result = results.first {
                    XCTAssertEqual(
                        Calendar.current.compare(result.date, to: expectedDate, toGranularity: .day),
                        .orderedSame,
                        "Date mismatch for: \(input). Expected: \(expectedDate), Got: \(result.date)"
                    )
                    XCTAssertEqual(result.confidence, expectedConfidence, accuracy: 0.01, "Confidence mismatch for: \(input)")
                    XCTAssertEqual(result.isSuspicious, expectedSuspicious, "Suspicious flag mismatch for: \(input)")
                }
            } else {
                XCTAssertTrue(results.isEmpty, "Should not find date in: \(input)")
            }
        }
    }
    
    func testMultipleDateDetection() {
        let text = "EXP 08/25 and also Best before 12-24"
        let results = DateParsing.parseExpiry(from: text)
        
        XCTAssertEqual(results.count, 2, "Should detect multiple dates")
        
        // Check that both dates are found
        let dates = results.map { $0.date }
        let expectedDate1 = createDate(year: 2025, month: 8, day: 31)
        let expectedDate2 = createDate(year: 2024, month: 12, day: 31)
        
        XCTAssertTrue(dates.contains { Calendar.current.compare($0, to: expectedDate1, toGranularity: .day) == .orderedSame })
        XCTAssertTrue(dates.contains { Calendar.current.compare($0, to: expectedDate2, toGranularity: .day) == .orderedSame })
    }
    
    func testInvalidDates() {
        let invalidCases = [
            "EXP 13/25", // Invalid month
            "EXP 08/32", // Invalid day
            "EXP 00/25", // Invalid month
            "EXP 08/00", // Invalid year
            "Random text without dates",
            "EXP", // No date
            "08/", // Incomplete
        ]
        
        for invalidCase in invalidCases {
            let results = DateParsing.parseExpiry(from: invalidCase)
            XCTAssertTrue(results.isEmpty, "Should not find valid date in: \(invalidCase)")
        }
    }
    
    func testDateValidation() {
        let currentYear = Calendar.current.component(.year, from: Date())
        
        // Valid dates
        let validDate = createDate(year: currentYear + 1, month: 6, day: 15)
        let validation = DateParsing.validateDate(validDate)
        XCTAssertTrue(validation.isValid)
        XCTAssertNil(validation.message)
        
        // Expired date
        let expiredDate = createDate(year: currentYear - 1, month: 6, day: 15)
        let expiredValidation = DateParsing.validateDate(expiredDate)
        XCTAssertTrue(expiredValidation.isValid)
        XCTAssertEqual(expiredValidation.message, "Medication has expired")
        
        // Suspicious old year
        let oldDate = createDate(year: 1999, month: 6, day: 15)
        let oldValidation = DateParsing.validateDate(oldDate)
        XCTAssertFalse(oldValidation.isValid)
        XCTAssertEqual(oldValidation.message, "Year seems too old (before 2000)")
        
        // Suspicious future year
        let futureDate = createDate(year: currentYear + 25, month: 6, day: 15)
        let futureValidation = DateParsing.validateDate(futureDate)
        XCTAssertFalse(futureValidation.isValid)
        XCTAssertEqual(futureValidation.message, "Year seems too far in the future")
    }
    
    func testDaysUntilExpiry() {
        let today = Date()
        let calendar = Calendar.current
        
        // Test same day
        let sameDay = DateParsing.daysUntilExpiry(today)
        XCTAssertEqual(sameDay, 0)
        
        // Test future date
        let futureDate = calendar.date(byAdding: .day, value: 30, to: today)!
        let daysFuture = DateParsing.daysUntilExpiry(futureDate)
        XCTAssertEqual(daysFuture, 30)
        
        // Test past date
        let pastDate = calendar.date(byAdding: .day, value: -10, to: today)!
        let daysPast = DateParsing.daysUntilExpiry(pastDate)
        XCTAssertEqual(daysPast, -10)
    }
    
    func testDateFormatting() {
        let date = createDate(year: 2025, month: 8, day: 15)
        let formatted = DateParsing.formatDate(date)
        
        // Should contain year and month
        XCTAssertTrue(formatted.contains("2025"))
        XCTAssertTrue(formatted.contains("Aug") || formatted.contains("08"))
    }
    
    // Helper function to create test dates
    private func createDate(year: Int, month: Int, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 23
        components.minute = 59
        components.second = 59
        
        return Calendar.current.date(from: components) ?? Date()
    }
}
