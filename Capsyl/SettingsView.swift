//
//  SettingsView.swift
//  Capsyl
//
//  Created by Atharv Santosh on 9/16/25.
//

import SwiftUI
import UserNotifications
import Foundation
import CoreData

struct SettingsView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject private var notificationService: NotificationService
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)
    @AppStorage("reminderDays") private var reminderDays = "30,7,1"
    @AppStorage("enableNotifications") private var enableNotifications = true
    @State private var showingNotificationSettings = false

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var reminderDaysArray: [Int] {
        reminderDays.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
    }

    var body: some View {
        NavigationView {
            List {

                Section("Notifications") {
                    Toggle("Enable Reminders", isOn: $enableNotifications)
                        .onChange(of: enableNotifications) { enabled in
                            if enabled {
                                Task {
                                    await notificationService.requestAuthorization()
                                }
                            }
                        }

                    if enableNotifications {
                        Button("Notification Settings") {
                            showingNotificationSettings = true
                        }

                        HStack {
                            Text("Reminder Lead Times")
                            Spacer()
                            Text(reminderDaysArray.map { "\($0)d" }.joined(separator: ", "))
                                .foregroundColor(.secondary)
                        }

                        NavigationLink("Edit Reminder Times") {
                            ReminderTimesView(reminderDays: $reminderDays)
                        }

                    }
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showingNotificationSettings) {
                NotificationSettingsView()
            }
        }
    }
}

struct ReminderTimesView: View {
    @Binding var reminderDays: String
    @State private var days: [Int] = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                HStack {
                    Text("\(day) days before expiry")
                    Spacer()
                    Stepper("", value: Binding(
                        get: { days[index] },
                        set: { days[index] = max(1, $0) }
                    ), in: 1...365)
                }
            }
            .onDelete(perform: deleteDays)

            Button("Add Reminder Time") {
                days.append(7)
            }
        }
        .navigationTitle("Reminder Times")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    reminderDays = days.map { String($0) }.joined(separator: ",")
                    dismiss()
                }
            }
        }
        .onAppear {
            days = reminderDays.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            if days.isEmpty {
                days = [30, 7, 1]
            }
        }
    }

    private func deleteDays(offsets: IndexSet) {

        if days.count > 1 {
            days.remove(atOffsets: offsets)
        }
    }
}

struct NotificationSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Image(systemName: "bell")
                    .font(.system(size: 60))
                    .foregroundColor(currentProfileAccentColor)

                Text("Notification Settings")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("To receive medication expiry reminders, please enable notifications in your device settings.")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)

                Button("Open Settings") {
                    if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(settingsUrl)
                    }
                }
                .buttonStyle(.borderedProminent)

                Spacer()
            }
            .padding()
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(NotificationService())
}
