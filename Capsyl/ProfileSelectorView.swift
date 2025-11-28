//
//  ProfileSelectorView.swift
//  Capsyl
//
//  Created by Atharv Santosh on 9/16/25.
//

import SwiftUI
import CoreData

struct ProfileSelectorView: View {
    @ObservedObject var profileManager: ProfileManager
    @State private var showingAddProfile = false
    @State private var showingEditProfile: Person?
    @State private var showingDeleteAlert: Person?

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        NavigationView {
            List {
                ForEach(profileManager.profiles, id: \.id) { profile in
                    ProfileRowView(
                        profile: profile,
                        isCurrentProfile: profile == profileManager.currentProfile,
                        onSelect: {
                            profileManager.switchToProfile(profile)
                        },
                        onEdit: {
                            showingEditProfile = profile
                        },
                        onDelete: {
                            showingDeleteAlert = profile
                        }
                    )
                }
            }
            .navigationTitle("Profiles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingAddProfile = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddProfile) {
                AddProfileView(profileManager: profileManager)
            }
            .sheet(item: $showingEditProfile) { profile in
                EditProfileView(profile: profile, profileManager: profileManager)
            }
            .alert("Delete Profile", isPresented: Binding<Bool>(
                get: { showingDeleteAlert != nil },
                set: { if !$0 { showingDeleteAlert = nil } }
            )) {
                Button("Delete", role: .destructive) {
                    if let profile = showingDeleteAlert {
                        profileManager.deleteProfile(profile)
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Are you sure you want to delete this profile? All medications associated with this profile will also be deleted.")
            }
        }
    }
}

struct CurrentProfileHeader: View {
    let profile: Person
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        HStack(spacing: 16) {

            ZStack {
                Circle()
                    .fill(Color.fromString(profile.profileColor ?? "blue").opacity(0.2))
                    .frame(width: 60, height: 60)

                Image(systemName: profile.profileIcon ?? "person.circle")
                    .font(.title)
                    .foregroundColor(Color.fromString(profile.profileColor ?? "blue"))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(profile.name ?? "Unknown")
                    .font(.title2)
                    .fontWeight(.semibold)

                if let relation = profile.relation, !relation.isEmpty {
                    Text(relation)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                if let age = profile.age {
                    Text("Age: \(age)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Text("\(profile.medicationCount) medications")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(spacing: 4) {
                if profile.expiredMedicationCount > 0 {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(currentProfileAccentColor)
                    Text("\(profile.expiredMedicationCount) expired")
                        .font(.caption)
                        .foregroundColor(currentProfileAccentColor)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(currentProfileAccentColor)
                    Text("All good")
                        .font(.caption)
                        .foregroundColor(currentProfileAccentColor)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }
}

struct ProfileRowView: View {
    let profile: Person
    let isCurrentProfile: Bool
    let onSelect: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        HStack(spacing: 12) {

            ZStack {
                Circle()
                    .fill(Color.fromString(profile.profileColor ?? "blue").opacity(0.2))
                    .frame(width: 40, height: 40)

                Image(systemName: profile.profileIcon ?? "person.circle")
                    .font(.title3)
                    .foregroundColor(Color.fromString(profile.profileColor ?? "blue"))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name ?? "Unknown")
                    .font(.headline)
                    .foregroundColor(isCurrentProfile ? .primary : .secondary)

                if let relation = profile.relation, !relation.isEmpty {
                    Text(relation)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text("\(profile.medicationCount) medications")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isCurrentProfile {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(currentProfileAccentColor)
            }

            HStack(spacing: 8) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .foregroundColor(currentProfileAccentColor)
                }
                .buttonStyle(PlainButtonStyle())

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .foregroundColor(currentProfileAccentColor)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isCurrentProfile {
                onSelect()
            }
        }
    }
}

struct AddProfileView: View {
    @ObservedObject var profileManager: ProfileManager
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var relation = ""
    @State private var dateOfBirth = Date()
    @State private var hasDateOfBirth = false
    @State private var selectedColor = "blue"
    @State private var selectedIcon = "person.circle"
    @State private var selectedAccentColor = "red"

    var body: some View {
        NavigationView {
            Form {
                Section("Profile Information") {
                    TextField("Name", text: $name)

                    TextField("Relation (Optional)", text: $relation, prompt: Text("e.g., Spouse, Child, Parent"))

                    Toggle("Include Date of Birth", isOn: $hasDateOfBirth)

                    if hasDateOfBirth {
                        DatePicker("Date of Birth", selection: $dateOfBirth, displayedComponents: .date)
                    }
                }

                Section("Appearance") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ProfileManager.availableColors, id: \.self) { color in
                            ColorButton(
                                color: color,
                                isSelected: selectedColor == color,
                                onTap: { selectedColor = color }
                            )
                        }
                    }
                    .padding(.vertical, 8)
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ProfileManager.availableIcons, id: \.self) { icon in
                            IconButton(
                                icon: icon,
                                color: selectedColor,
                                isSelected: selectedIcon == icon,
                                onTap: { selectedIcon = icon }
                            )
                        }
                    }
                    .padding(.vertical, 8)
                }

                Section("App Accent Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ProfileManager.availableColors, id: \.self) { color in
                            ColorButton(
                                color: color,
                                isSelected: selectedAccentColor == color,
                                onTap: { selectedAccentColor = color }
                            )
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .navigationTitle("Add Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveProfile()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }

    private func saveProfile() {
        profileManager.createProfile(
            name: name,
            relation: relation.isEmpty ? nil : relation,
            dateOfBirth: hasDateOfBirth ? dateOfBirth : nil,
            profileColor: selectedColor,
            profileIcon: selectedIcon,
            accentColor: selectedAccentColor
        )
        dismiss()
    }
}

struct EditProfileView: View {
    let profile: Person
    @ObservedObject var profileManager: ProfileManager
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var relation: String
    @State private var dateOfBirth: Date
    @State private var hasDateOfBirth: Bool
    @State private var selectedColor: String
    @State private var selectedIcon: String
    @State private var selectedAccentColor: String

    init(profile: Person, profileManager: ProfileManager) {
        self.profile = profile
        self.profileManager = profileManager
        self._name = State(initialValue: profile.name ?? "")
        self._relation = State(initialValue: profile.relation ?? "")
        self._dateOfBirth = State(initialValue: profile.dateOfBirth ?? Date())
        self._hasDateOfBirth = State(initialValue: profile.dateOfBirth != nil)
        self._selectedColor = State(initialValue: profile.profileColor ?? "blue")
        self._selectedIcon = State(initialValue: profile.profileIcon ?? "person.circle")
        self._selectedAccentColor = State(initialValue: profile.accentColor ?? "red")
    }

    var body: some View {
        NavigationView {
            Form {
                Section("Profile Information") {
                    TextField("Name", text: $name)

                    TextField("Relation (Optional)", text: $relation, prompt: Text("e.g., Spouse, Child, Parent"))

                    Toggle("Include Date of Birth", isOn: $hasDateOfBirth)

                    if hasDateOfBirth {
                        DatePicker("Date of Birth", selection: $dateOfBirth, displayedComponents: .date)
                    }
                }

                Section("Appearance") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ProfileManager.availableColors, id: \.self) { color in
                            ColorButton(
                                color: color,
                                isSelected: selectedColor == color,
                                onTap: { selectedColor = color }
                            )
                        }
                    }
                    .padding(.vertical, 8)
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ProfileManager.availableIcons, id: \.self) { icon in
                            IconButton(
                                icon: icon,
                                color: selectedColor,
                                isSelected: selectedIcon == icon,
                                onTap: { selectedIcon = icon }
                            )
                        }
                    }
                    .padding(.vertical, 8)
                }

                Section("App Accent Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ProfileManager.availableColors, id: \.self) { color in
                            ColorButton(
                                color: color,
                                isSelected: selectedAccentColor == color,
                                onTap: { selectedAccentColor = color }
                            )
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveProfile()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }

    private func saveProfile() {
        profileManager.updateProfile(
            profile,
            name: name,
            relation: relation.isEmpty ? nil : relation,
            dateOfBirth: hasDateOfBirth ? dateOfBirth : nil,
            profileColor: selectedColor,
            profileIcon: selectedIcon,
            accentColor: selectedAccentColor
        )
        dismiss()
    }
}

struct ColorButton: View {
    let color: String
    let isSelected: Bool
    let onTap: () -> Void

    private var swiftUIColor: Color {
        return Color.fromString(color)
    }

    var body: some View {
        Button(action: onTap) {
            Circle()
                .fill(swiftUIColor)
                .frame(width: 40, height: 40)
                .overlay(
                    Circle()
                        .stroke(Color.primary, lineWidth: isSelected ? 3 : 1)
                )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct IconButton: View {
    let icon: String
    let color: String
    let isSelected: Bool
    let onTap: () -> Void

    private var swiftUIColor: Color {
        return Color.fromString(color)
    }

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(swiftUIColor.opacity(0.2))
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(swiftUIColor)
            }
            .overlay(
                Circle()
                    .stroke(Color.primary, lineWidth: isSelected ? 3 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .leading,
        @ViewBuilder placeholder: () -> Content) -> some View {

        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}

#Preview {
    ProfileSelectorView(profileManager: ProfileManager(context: PersistenceController.preview.container.viewContext))
}
