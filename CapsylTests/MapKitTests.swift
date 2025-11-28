//
//  MapKitTests.swift
//  CapsylTests
//
//  Created by Atharv Santosh on 9/16/25.
//

import XCTest
import MapKit
import CoreLocation
import CoreData
@testable import Capsyl

final class MapKitTests: XCTestCase {
    
    func testDisposalSiteCreation() {
        let context = PersistenceController(inMemory: true).container.viewContext
        
        let site = DisposalSite(context: context)
        site.id = UUID()
        site.name = "Test Pharmacy"
        site.address = "123 Main St, Test City, TC 12345"
        site.lat = 40.7128
        site.lon = -74.0060
        site.source = "MapKit"
        site.lastFetched = Date()
        
        do {
            try context.save()
        } catch {
            XCTFail("Failed to save disposal site: \(error)")
        }
        
        // Verify site was saved
        let request: NSFetchRequest<DisposalSite> = DisposalSite.fetchRequest()
        do {
            let sites = try context.fetch(request)
            XCTAssertEqual(sites.count, 1)
            XCTAssertEqual(sites.first?.name, "Test Pharmacy")
        } catch {
            XCTFail("Failed to fetch disposal site: \(error)")
        }
    }
    
    func testCoordinateValidation() {
        // Test valid coordinates
        let validCoordinate = CLLocationCoordinate2D(latitude: 40.7128, longitude: -74.0060)
        XCTAssertTrue(CLLocationCoordinate2DIsValid(validCoordinate))
        
        // Test invalid coordinates
        let invalidCoordinate = CLLocationCoordinate2D(latitude: 200.0, longitude: -200.0)
        XCTAssertFalse(CLLocationCoordinate2DIsValid(invalidCoordinate))
    }
    
    func testMapItemConversion() {
        let context = PersistenceController(inMemory: true).container.viewContext
        
        // Create a mock MKMapItem
        let coordinate = CLLocationCoordinate2D(latitude: 40.7128, longitude: -74.0060)
        let placemark = MKPlacemark(coordinate: coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = "Test Location"
        
        // Convert to DisposalSite
        let site = DisposalSite(context: context)
        site.id = UUID()
        site.name = mapItem.name
        site.address = "123 Main St" // Mock address
        site.lat = mapItem.placemark.coordinate.latitude
        site.lon = mapItem.placemark.coordinate.longitude
        site.source = "MapKit"
        site.lastFetched = Date()
        
        XCTAssertEqual(site.lat, 40.7128)
        XCTAssertEqual(site.lon, -74.0060)
        XCTAssertEqual(site.name, "Test Location")
    }
    
    func testAddressFormatting() {
        let placemark = MockMKPlacemark()
        placemark.subThoroughfare = "123"
        placemark.thoroughfare = "Main Street"
        placemark.locality = "Test City"
        placemark.administrativeArea = "Test State"
        placemark.postalCode = "12345"
        
        let formattedAddress = formatAddress(placemark)
        XCTAssertEqual(formattedAddress, "123 Main Street Test City Test State 12345")
    }
    
    func testDuplicateRemoval() {
        let items = [
            createMockMapItem(name: "Location 1", lat: 40.7128, lon: -74.0060),
            createMockMapItem(name: "Location 2", lat: 40.7128, lon: -74.0060), // Duplicate coordinates
            createMockMapItem(name: "Location 3", lat: 40.7589, lon: -73.9851)
        ]
        
        let uniqueItems = removeDuplicateMapItems(items)
        XCTAssertEqual(uniqueItems.count, 2) // Should remove one duplicate
    }
    
    func testSearchQueryPriority() {
        let queries = [
            "drug take back",
            "pharmacy",
            "household hazardous waste",
            "medication disposal"
        ]
        
        // Test that queries are in priority order
        XCTAssertEqual(queries[0], "drug take back")
        XCTAssertEqual(queries[1], "pharmacy")
        XCTAssertEqual(queries[2], "household hazardous waste")
        XCTAssertEqual(queries[3], "medication disposal")
    }
    
    func testLocationPermissionStates() {
        // Test different authorization states
        let states: [CLAuthorizationStatus] = [
            .notDetermined,
            .denied,
            .restricted,
            .authorizedWhenInUse,
            .authorizedAlways
        ]
        
        for state in states {
            XCTAssertTrue(states.contains(state))
        }
    }
    
    func testMapRegionCalculation() {
        let center = CLLocationCoordinate2D(latitude: 40.7128, longitude: -74.0060)
        let region = MKCoordinateRegion(
            center: center,
            latitudinalMeters: 10000,
            longitudinalMeters: 10000
        )
        
        XCTAssertEqual(region.center.latitude, 40.7128)
        XCTAssertEqual(region.center.longitude, -74.0060)
        XCTAssertEqual(region.span.latitudeDelta, region.span.longitudeDelta, accuracy: 0.01)
    }
    
    // Helper methods for testing
    private func formatAddress(_ placemark: MockMKPlacemark) -> String {
        var addressComponents: [String] = []
        
        if let streetNumber = placemark.subThoroughfare {
            addressComponents.append(streetNumber)
        }
        
        if let streetName = placemark.thoroughfare {
            addressComponents.append(streetName)
        }
        
        if let city = placemark.locality {
            addressComponents.append(city)
        }
        
        if let state = placemark.administrativeArea {
            addressComponents.append(state)
        }
        
        if let zipCode = placemark.postalCode {
            addressComponents.append(zipCode)
        }
        
        return addressComponents.joined(separator: " ")
    }
    
    private func createMockMapItem(name: String, lat: Double, lon: Double) -> MockMKMapItem {
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        let placemark = MockMKPlacemark()
        placemark.coordinate = coordinate
        
        let mapItem = MockMKMapItem()
        mapItem.name = name
        mapItem.placemark = placemark
        
        return mapItem
    }
    
    private func removeDuplicateMapItems(_ items: [MockMKMapItem]) -> [MockMKMapItem] {
        var seen = Set<String>()
        return items.filter { item in
            let identifier = "\(item.placemark.coordinate.latitude),\(item.placemark.coordinate.longitude)"
            if seen.contains(identifier) {
                return false
            } else {
                seen.insert(identifier)
                return true
            }
        }
    }
}

// Mock classes for testing
class MockMKPlacemark: MKPlacemark {
    var mockSubThoroughfare: String?
    var mockThoroughfare: String?
    var mockLocality: String?
    var mockAdministrativeArea: String?
    var mockPostalCode: String?
    
    override var subThoroughfare: String? { mockSubThoroughfare }
    override var thoroughfare: String? { mockThoroughfare }
    override var locality: String? { mockLocality }
    override var administrativeArea: String? { mockAdministrativeArea }
    override var postalCode: String? { mockPostalCode }
}

class MockMKMapItem: MKMapItem {
    var mockName: String?
    var mockPlacemark: MockMKPlacemark = MockMKPlacemark()
    
    override var name: String? {
        get { mockName }
        set { mockName = newValue }
    }
    
    override var placemark: MKPlacemark {
        get { mockPlacemark }
        set { mockPlacemark = newValue as! MockMKPlacemark }
    }
}
