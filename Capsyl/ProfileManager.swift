
import Foundation
import CoreData
import Combine

class ProfileManager: ObservableObject {
    @Published var currentProfile: Person?
    @Published var profiles: [Person] = []
    @Published var isLoading = false

    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
        print("ProfileManager initializing with context: \(context)")

        do {
            loadProfiles()
            setCurrentProfile()
            print("ProfileManager initialized successfully")
        } catch {
            print("Error initializing ProfileManager: \(error)")
        }
    }

    func loadProfiles() {
        let request: NSFetchRequest<Person> = Person.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Person.createdAt, ascending: true)]

        do {
            profiles = try context.fetch(request)
        } catch {
            print("Error loading profiles: \(error)")
            profiles = []
        }
    }

    func setCurrentProfile() {

        if let activeProfile = profiles.first(where: { $0.isActive }) {
            currentProfile = activeProfile
        } else if let firstProfile = profiles.first {
            currentProfile = firstProfile
            firstProfile.isActive = true
            saveContext()
        } else {

            createDefaultProfile()
        }
    }

    func switchToProfile(_ profile: Person) {

        currentProfile?.isActive = false

        profile.isActive = true
        currentProfile = profile

        saveContext()
    }

    func createProfile(name: String, relation: String? = nil, dateOfBirth: Date? = nil, profileColor: String? = nil, profileIcon: String? = nil, accentColor: String? = nil) {
        let newProfile = Person(context: context)
        newProfile.id = UUID()
        newProfile.name = name
        newProfile.relation = relation
        newProfile.dateOfBirth = dateOfBirth
        newProfile.createdAt = Date()
        newProfile.isActive = false
        newProfile.profileColor = profileColor ?? "blue"
        newProfile.profileIcon = profileIcon ?? "person.circle"
        newProfile.accentColor = accentColor ?? "red"

        profiles.append(newProfile)
        saveContext()
    }

    func updateProfile(_ profile: Person, name: String? = nil, relation: String? = nil, dateOfBirth: Date? = nil, profileColor: String? = nil, profileIcon: String? = nil, accentColor: String? = nil) {
        if let name = name {
            profile.name = name
        }
        if let relation = relation {
            profile.relation = relation
        }
        if let dateOfBirth = dateOfBirth {
            profile.dateOfBirth = dateOfBirth
        }
        if let profileColor = profileColor {
            profile.profileColor = profileColor
        }
        if let profileIcon = profileIcon {
            profile.profileIcon = profileIcon
        }
        if let accentColor = accentColor {
            profile.accentColor = accentColor
        }

        saveContext()
    }

    func deleteProfile(_ profile: Person) {

        guard profiles.count > 1 else { return }

        if profile == currentProfile {
            if let otherProfile = profiles.first(where: { $0 != profile }) {
                switchToProfile(otherProfile)
            }
        }

        context.delete(profile)
        profiles.removeAll { $0 == profile }
        saveContext()
    }

    private func createDefaultProfile() {
        let defaultProfile = Person(context: context)
        defaultProfile.id = UUID()
        defaultProfile.name = "My Profile"
        defaultProfile.relation = "Self"
        defaultProfile.createdAt = Date()
        defaultProfile.isActive = true
        defaultProfile.profileColor = "blue"
        defaultProfile.profileIcon = "person.circle"
        defaultProfile.accentColor = "red"

        profiles.append(defaultProfile)
        currentProfile = defaultProfile
        saveContext()
    }

    static let availableColors = [
        "blue", "red", "green", "orange", "purple", "pink", "teal", "indigo"
    ]

    static let availableIcons = [
        "person.circle", "person.crop.circle", "person.2.circle", "person.3.circle",
        "heart.circle", "star.circle", "moon.circle", "sun.max.circle",
        "leaf.circle", "flame.circle", "bolt.circle", "drop.circle"
    ]

    private func saveContext() {
        do {
            try context.save()
        } catch {
            print("Error saving context: \(error)")
        }
    }
}

extension Person {
    var displayName: String {
        let profileName = name ?? "Unknown"
        if let relation = relation, !relation.isEmpty {
            return "\(profileName) (\(relation))"
        }
        return profileName
    }

    var age: Int? {
        guard let dateOfBirth = dateOfBirth else { return nil }
        return Calendar.current.dateComponents([.year], from: dateOfBirth, to: Date()).year
    }

    var medicationCount: Int {
        return medications?.count ?? 0
    }

    var expiredMedicationCount: Int {
        guard let medications = medications as? Set<Medication> else { return 0 }
        return medications.filter { medication in
            guard let expiryDate = medication.expiryDate else { return false }
            return expiryDate < Date() && !medication.isDisposed && !medication.isUsed
        }.count
    }
}
