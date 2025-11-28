
import MapKit
import CoreLocation
import CoreData
import Combine
import UIKit

class DisposalSearchService: NSObject, ObservableObject {
    @Published var isSearching = false
    @Published var disposalSites: [DisposalSite] = []
    @Published var errorMessage: String?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let locationManager = CLLocationManager()
    private let context: NSManagedObjectContext

    private let searchQueries = [
        "drug take back",
        "pharmacy",
        "household hazardous waste",
        "medication disposal"
    ]

    init(context: NSManagedObjectContext) {
        self.context = context
        super.init()
        setupLocationManager()
        loadCachedSites()
    }

    private func setupLocationManager() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = locationManager.authorizationStatus
    }

    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
    }

    func searchNearbyDisposalSites() {
        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else {
            errorMessage = "Location permission required to search for disposal sites"
            return
        }

        guard let location = locationManager.location else {
            errorMessage = "Unable to determine current location"
            return
        }

        isSearching = true
        errorMessage = nil

        Task {
            await performSearch(from: location)
        }
    }

    func searchDisposalSites(near mapCenter: CLLocationCoordinate2D) {
        let location = CLLocation(latitude: mapCenter.latitude, longitude: mapCenter.longitude)

        isSearching = true
        errorMessage = nil

        Task {
            await performSearch(from: location)
        }
    }

    private func performSearch(from location: CLLocation) async {
        var allResults: [MKMapItem] = []

        for query in searchQueries {
            let results = await searchForQuery(query, near: location)
            allResults.append(contentsOf: results)
        }

        let uniqueResults = removeDuplicateMapItems(allResults)
        let disposalSites = await convertToDisposalSites(uniqueResults)

        await MainActor.run {
            self.disposalSites = disposalSites
            self.isSearching = false
        }

        await cacheDisposalSites(disposalSites)
    }

    private func searchForQuery(_ query: String, near location: CLLocation) async -> [MKMapItem] {
        return await withCheckedContinuation { continuation in
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = MKCoordinateRegion(
                center: location.coordinate,
                latitudinalMeters: 10000,
                longitudinalMeters: 10000
            )

            let search = MKLocalSearch(request: request)
            search.start { response, error in
                if let error = error {
                    print("Search error for '\(query)': \(error)")
                    continuation.resume(returning: [])
                } else {
                    continuation.resume(returning: response?.mapItems ?? [])
                }
            }
        }
    }

    private func removeDuplicateMapItems(_ items: [MKMapItem]) -> [MKMapItem] {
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

    private func convertToDisposalSites(_ mapItems: [MKMapItem]) async -> [DisposalSite] {
        var sites: [DisposalSite] = []

        for mapItem in mapItems {
            let site = DisposalSite(context: context)
            site.id = UUID()
            site.name = mapItem.name ?? "Unknown Location"
            site.address = formatAddress(mapItem.placemark)
            site.lat = mapItem.placemark.coordinate.latitude
            site.lon = mapItem.placemark.coordinate.longitude
            site.source = "MapKit"
            site.lastFetched = Date()

            sites.append(site)
        }

        return sites
    }

    private func formatAddress(_ placemark: MKPlacemark) -> String {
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

    private func cacheDisposalSites(_ sites: [DisposalSite]) async {
        do {
            try context.save()
        } catch {
            print("Error caching disposal sites: \(error)")
        }
    }

    private func loadCachedSites() {
        let request: NSFetchRequest<DisposalSite> = DisposalSite.fetchRequest()
        let twentyFourHoursAgo = Date().addingTimeInterval(-86400) as NSDate
        request.predicate = NSPredicate(format: "lastFetched > %@", twentyFourHoursAgo)

        do {
            disposalSites = try context.fetch(request)
        } catch {
            print("Error loading cached disposal sites: \(error)")
        }
    }

    func openInMaps(_ site: DisposalSite) {
        let coordinate = CLLocationCoordinate2D(latitude: site.lat, longitude: site.lon)
        let placemark = MKPlacemark(coordinate: coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = site.name

        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    func getDirections(to site: DisposalSite) {
        let coordinate = CLLocationCoordinate2D(latitude: site.lat, longitude: site.lon)
        let placemark = MKPlacemark(coordinate: coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = site.name

        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    func openInAppleMaps(_ site: DisposalSite) {
        let coordinate = CLLocationCoordinate2D(latitude: site.lat, longitude: site.lon)
        let placemark = MKPlacemark(coordinate: coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = site.name

        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    func openInGoogleMaps(_ site: DisposalSite) {
        let coordinate = CLLocationCoordinate2D(latitude: site.lat, longitude: site.lon)
        let googleMapsURL = "comgooglemaps://?daddr=\(coordinate.latitude),\(coordinate.longitude)&directionsmode=driving"

        if let url = URL(string: googleMapsURL), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else {

            openInAppleMaps(site)
        }
    }

    func getCurrentLocation() -> CLLocation? {
        return locationManager.location
    }
}

extension DisposalSearchService: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        DispatchQueue.main.async {
            self.authorizationStatus = status
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {

    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.errorMessage = "Location error: \(error.localizedDescription)"
        }
    }
}
