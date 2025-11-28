
import SwiftUI
import CoreData

struct ContentView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @State private var showingScanView = false
    @StateObject private var profileManager: ProfileManager
    @State private var showingProfileSelector = false

    init() {
        _profileManager = StateObject(wrappedValue: ProfileManager(context: PersistenceController.shared.container.viewContext))
    }

    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \Medication.expiryDate, ascending: true),
            NSSortDescriptor(keyPath: \Medication.name, ascending: true)
        ],
        animation: .default)
    private var allMedications: FetchedResults<Medication>

    private var currentProfileMedications: [Medication] {
        guard let currentProfile = profileManager.currentProfile else { return [] }
        return allMedications.filter { $0.person == currentProfile }
    }

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        NavigationView {
            VStack {
                if currentProfileMedications.isEmpty {
                    VStack(spacing: 20) {
                        Image(systemName: "pills.circle")
                            .font(.system(size: 80))
                            .foregroundColor(.white)

                        Text("No Medications Yet")
                            .font(.title2)
                            .fontWeight(.semibold)

                        Text("Add your first medication to get started")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)

                        Button("Add Medication") {
                            showingScanView = true
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityLabel("Add medication")
                        .accessibilityHint("Opens camera to take photo of medication")
                    }
                    .padding()
                } else {
            List {
                        ForEach(currentProfileMedications, id: \.id) { medication in
                    NavigationLink {
                                MedicationDetailView(medication: medication, accentColor: currentProfileAccentColor)
                    } label: {
                                MedicationRowView(medication: medication, accentColor: currentProfileAccentColor)
                            }
                        }
                        .onDelete(perform: deleteMedications)
                    }
                }
            }
            .navigationTitle("Medicines")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack {
                        Button(action: { showingProfileSelector = true }) {
                            Label("Profiles", systemImage: "person.2")
                        }

                        NavigationLink(destination: SettingsView()) {
                            Label("Settings", systemImage: "gear")
                        }
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack {
                        NavigationLink(destination: SmartDashboardView()) {
                            Label("Calendar", systemImage: "calendar")
                        }

                        NavigationLink(destination: DisposalMapView(context: viewContext)) {
                            Label("Disposal", systemImage: "map")
                        }

                        Button(action: { showingScanView = true }) {
                            Label("Add", systemImage: "plus")
                        }
                        .foregroundColor(.white)
                    }
                }
            }
            .sheet(isPresented: $showingScanView) {
                ScanView()
            }
            .sheet(isPresented: $showingProfileSelector) {
                ProfileSelectorView(profileManager: profileManager)
            }
        }
    }

    private func deleteMedications(offsets: IndexSet) {
        withAnimation {
            offsets.map { currentProfileMedications[$0] }.forEach(viewContext.delete)

            do {
                try viewContext.save()
            } catch {
                let nsError = error as NSError
                fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
            }
        }
    }
}

struct MedicationRowView: View {
    let medication: Medication
    let accentColor: Color

    var body: some View {
        HStack(spacing: 12) {

            if let photoData = medication.photoData,
               let uiImage = UIImage(data: photoData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 60, height: 60)
                    .cornerRadius(8)
                    .clipped()
            } else {

                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 60, height: 60)
                    .overlay(
                        Image(systemName: "pills")
                            .foregroundColor(.gray)
                            .font(.title2)
                    )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(medication.name ?? "Unknown Medication")
                        .font(.headline)
                        .lineLimit(1)
                        .accessibilityLabel("Medication name: \(medication.name ?? "Unknown")")

                    Spacer()

                    if let expiryDate = medication.expiryDate {
                        Text(expiryDate, style: .date)
                            .font(.caption)
                            .foregroundColor(expiryDate < Date() ? accentColor : .secondary)
                    } else {
                        Text("No expiry date")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if let brand = medication.brand, !brand.isEmpty {
                    Text(brand)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                HStack {
                    Spacer()

                    if medication.isDisposed {
                        Text("Disposed")
                            .font(.caption)
                            .foregroundColor(accentColor)
                    } else if medication.isUsed {
                        Text("Used")
                            .font(.caption)
                            .foregroundColor(accentColor)
                    } else if let expiryDate = medication.expiryDate, expiryDate < Date() {
                        Text("EXPIRED")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(accentColor)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct MedicationDetailView: View {
    let medication: Medication
    let accentColor: Color

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let photoData = medication.photoData,
                   let uiImage = UIImage(data: photoData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 200)
                        .cornerRadius(8)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Name")
                        .font(.headline)
                    Text(medication.name ?? "Unknown")
                        .font(.body)
                }

                if let brand = medication.brand, !brand.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Brand")
                            .font(.headline)
                        Text(brand)
                            .font(.body)
                    }
                }

                if let expiryDate = medication.expiryDate {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Expiry Date")
                            .font(.headline)
                        Text(expiryDate, style: .date)
                            .font(.body)
                            .foregroundColor(expiryDate < Date() ? .red : .primary)
                    }
                }

                if let notes = medication.notes, !notes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notes")
                            .font(.headline)
                        Text(notes)
                            .font(.body)
                    }
                }

                if let consequences = medication.consequences, !consequences.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Expiry Consequences")
                            .font(.headline)
                        Text(consequences)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .padding()
                            .background(accentColor.opacity(0.1))
                            .cornerRadius(8)
                    }
                }

                Spacer()
            }
            .padding()
        }
        .navigationTitle("Medicine Details")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    ContentView().environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
