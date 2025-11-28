//
//  MapView.swift
//  Capsyl
//
//  Created by Atharv Santosh on 9/16/25.
//

import SwiftUI
import MapKit
import CoreLocation
import CoreData

struct DisposalMapView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var disposalService: DisposalSearchService
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
        span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
    )
    @State private var showingLocationPermissionAlert = false

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    init(context: NSManagedObjectContext) {
        _disposalService = StateObject(wrappedValue: DisposalSearchService(context: context))
    }

    var body: some View {
        NavigationView {
            VStack {
                if disposalService.authorizationStatus == .denied || disposalService.authorizationStatus == .restricted {
                    LocationPermissionView()
                } else if disposalService.authorizationStatus == .notDetermined {
                    LocationPermissionRequestView {
                        disposalService.requestLocationPermission()
                    }
                } else {
                    Map(coordinateRegion: $region, annotationItems: disposalService.disposalSites) { site in
                        MapAnnotation(coordinate: CLLocationCoordinate2D(latitude: site.lat, longitude: site.lon)) {
                            DisposalSiteAnnotation(site: site)
                        }
                    }
                    .onAppear {

                        if let userLocation = disposalService.getCurrentLocation() {
                            region.center = userLocation.coordinate
                        }

                        if disposalService.disposalSites.isEmpty {
                            disposalService.searchDisposalSites(near: region.center)
                        }
                    }
                }

                VStack(spacing: 12) {
                    if disposalService.isSearching {
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("Searching for disposal sites...")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    if let errorMessage = disposalService.errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(currentProfileAccentColor)
                            .multilineTextAlignment(.center)
                    }

                    HStack(spacing: 16) {
                        Button("Search Map Center") {
                            disposalService.searchDisposalSites(near: region.center)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(disposalService.isSearching)

                        Button("My Location") {
                            centerOnUserLocation()
                        }
                        .buttonStyle(.bordered)
                        .disabled(disposalService.authorizationStatus != .authorizedWhenInUse && disposalService.authorizationStatus != .authorizedAlways)
                    }
                }
                .padding()
            }
            .navigationTitle("Disposal Sites")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink("List View") {
                        DisposalSiteListView(disposalService: disposalService)
                    }
                }
            }
        }
    }

    private func centerOnUserLocation() {
        guard let location = disposalService.getCurrentLocation() else {
            return
        }

        withAnimation(.easeInOut(duration: 1.0)) {
            region.center = location.coordinate
        }
    }
}

struct DisposalSiteAnnotation: View {
    let site: DisposalSite
    @State private var showingDetails = false
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        VStack(spacing: 4) {
            Button(action: { showingDetails = true }) {
                Image(systemName: "mappin.circle.fill")
                    .font(.title)
                    .foregroundColor(currentProfileAccentColor)
                    .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
            }
            .buttonStyle(PlainButtonStyle())

            Text(site.name ?? "Disposal Site")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.regularMaterial)
                .cornerRadius(8)
                .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
                .lineLimit(1)
        }
        .sheet(isPresented: $showingDetails) {
            DisposalSiteDetailView(site: site)
        }
    }
}

struct DisposalSiteListView: View {
    @ObservedObject var disposalService: DisposalSearchService

    var body: some View {
        List {
            ForEach(disposalService.disposalSites, id: \.id) { site in
                DisposalSiteRowView(site: site, disposalService: disposalService)
            }
        }
        .navigationTitle("Disposal Sites")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            if disposalService.authorizationStatus == .authorizedWhenInUse || disposalService.authorizationStatus == .authorizedAlways {
                disposalService.searchNearbyDisposalSites()
            }
        }
    }
}

struct DisposalSiteRowView: View {
    let site: DisposalSite
    let disposalService: DisposalSearchService
    @State private var showingMapOptions = false
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        HStack(spacing: 12) {

            Image(systemName: "mappin.circle.fill")
                .font(.title2)
                .foregroundColor(currentProfileAccentColor)

            VStack(alignment: .leading, spacing: 4) {
                Text(site.name ?? "Disposal Site")
                    .font(.headline)
                    .lineLimit(1)

                Text(site.address ?? "No address available")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Button(action: { showingMapOptions = true }) {
                HStack(spacing: 4) {
                    Image(systemName: "map")
                    Text("Directions")
                }
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(currentProfileAccentColor.opacity(0.1))
                .foregroundColor(currentProfileAccentColor)
                .cornerRadius(8)
            }
        }
        .padding(.vertical, 8)
        .confirmationDialog("Choose Map App", isPresented: $showingMapOptions) {
            Button("Apple Maps") {
                disposalService.openInAppleMaps(site)
            }
            Button("Google Maps") {
                disposalService.openInGoogleMaps(site)
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Select your preferred map app for directions")
        }
    }
}

struct DisposalSiteDetailView: View {
    let site: DisposalSite
    @Environment(\.dismiss) private var dismiss
    @StateObject private var disposalService = DisposalSearchService(context: PersistenceController.shared.container.viewContext)
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)
    @State private var showingMapOptions = false

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {

                VStack(spacing: 12) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 50))
                        .foregroundColor(currentProfileAccentColor)

                    Text(site.name ?? "Disposal Site")
                        .font(.title2)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "location")
                            .foregroundColor(currentProfileAccentColor)
                        Text("Address")
                            .font(.headline)
                    }

                    Text(site.address ?? "No address available")
                        .font(.body)
                        .foregroundColor(.primary)
                        .padding(.leading, 24)
                }

                Spacer()

                VStack(spacing: 12) {
                    Button(action: { showingMapOptions = true }) {
                        HStack {
                            Image(systemName: "map")
                            Text("Get Directions")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(currentProfileAccentColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }

                    Text("Choose your preferred map app")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(24)
            .navigationTitle("Site Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Choose Map App", isPresented: $showingMapOptions) {
                Button("Apple Maps") {
                    disposalService.openInAppleMaps(site)
                }
                Button("Google Maps") {
                    disposalService.openInGoogleMaps(site)
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Select your preferred map app for directions")
            }
        }
    }
}

struct LocationPermissionView: View {
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "location.slash")
                .font(.system(size: 60))
                .foregroundColor(currentProfileAccentColor)

            Text("Location Access Denied")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Location access is required to find nearby disposal sites. Please enable location access in Settings.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            Button("Open Settings") {
                if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settingsUrl)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

struct LocationPermissionRequestView: View {
    let onRequestPermission: () -> Void
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "location")
                .font(.system(size: 60))
                .foregroundColor(currentProfileAccentColor)

            Text("Location Access Required")
                .font(.title2)
                .fontWeight(.semibold)

            Text("To find nearby disposal sites, we need access to your location. Your location is only used to search for nearby sites and is not stored.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            Button("Allow Location Access") {
                onRequestPermission()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

#Preview {
    DisposalMapView(context: PersistenceController.preview.container.viewContext)
}
