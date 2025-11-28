//
//  ReviewAddView.swift
//  Capsyl
//
//  Created by Atharv Santosh on 9/16/25.
//

import SwiftUI
import CoreData

struct ReviewAddView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let capturedImage: UIImage
    let detectedBarcode: String
    let onDismiss: () -> Void
    @StateObject private var profileManager: ProfileManager

    @State private var medicationName = ""
    @State private var expiryDate = Date()
    @State private var notes = ""
    @State private var isProcessingAnalysis = false
    @State private var showingDatePicker = false
    @StateObject private var notificationService = NotificationService()
    @StateObject private var azureOpenAIService = AzureOpenAIService()
    @State private var storageInfo = ""
    @State private var expiredRisks = ""

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

            init(capturedImage: UIImage, detectedBarcode: String, onDismiss: @escaping () -> Void) {
                self.capturedImage = capturedImage
                self.detectedBarcode = detectedBarcode
                self.onDismiss = onDismiss
                self._profileManager = StateObject(wrappedValue: ProfileManager(context: PersistenceController.shared.container.viewContext))
            }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Medicine Image")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Image(uiImage: capturedImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: 200)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                            )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Medicine Name")
                            .font(.headline)
                            .foregroundColor(.primary)

                        TextField("Enter medicine name", text: $medicationName)
                            .textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Expiry Date")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Button(action: {
                            showingDatePicker = true
                        }) {
                            HStack {
                                Image(systemName: "calendar")
                                Text(expiryDate, style: .date)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                            }
                            .padding()
                            .background(currentProfileAccentColor.opacity(0.1))
                            .cornerRadius(8)
                        }
                        .foregroundColor(.primary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Medicine Analysis")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Button(action: {
                            Task {
                                await analyzeMedication()
                            }
                        }) {
                            HStack {
                                if isProcessingAnalysis {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "sparkle.magnifyingglass")
                                }
                                Text(isProcessingAnalysis ? "Analyzing..." :
                                     medicationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?
                                     "Enter medication name first" : "Analyze Medication")
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(medicationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray.opacity(0.3) : currentProfileAccentColor.opacity(0.2))
                            .foregroundColor(medicationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .gray : currentProfileAccentColor)
                            .cornerRadius(8)
                        }
                        .disabled(isProcessingAnalysis || medicationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    if !storageInfo.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                                    Text("Storage Information")
                                        .font(.headline)
                                        .foregroundColor(currentProfileAccentColor)

                            Text(storageInfo)
                                .font(.body)
                                .foregroundColor(.primary)
                                .padding()
                                .background(currentProfileAccentColor.opacity(0.1))
                                .cornerRadius(8)
                        }
                    }

                    if !expiredRisks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                                    Text("Risks When Expired")
                                        .font(.headline)
                                        .foregroundColor(currentProfileAccentColor)

                            Text(expiredRisks)
                                .font(.body)
                                .foregroundColor(.primary)
                                .padding()
                                .background(currentProfileAccentColor.opacity(0.1))
                                .cornerRadius(8)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notes")
                            .font(.headline)
                            .foregroundColor(.primary)

                        TextField("Add any additional notes", text: $notes, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(3...6)
                    }

                    Spacer(minLength: 20)
                }
                .padding()
            }
            .navigationTitle("Add Medication")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onDismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveMedication()
                    }
                    .disabled(medicationName.isEmpty)
                }
            }
            .sheet(isPresented: $showingDatePicker) {
                DatePickerSheet(selectedDate: $expiryDate, parsedDate: $expiryDate)
            }
                    .onAppear {
                        print("📸 ReviewAddView appeared with image: \(capturedImage.size)")
                        print("📸 Image data size: \(capturedImage.jpegData(compressionQuality: 1.0)?.count ?? 0) bytes")
                    }
        }
    }

    private func analyzeMedication() async {
        guard !medicationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            await MainActor.run {
                self.storageInfo = ""
                self.expiredRisks = ""
                self.isProcessingAnalysis = false
            }
            return
        }

        await MainActor.run {
            isProcessingAnalysis = true
            storageInfo = ""
            expiredRisks = ""
        }

                if azureOpenAIService.errorMessage?.contains("not configured") == true {
                    await MainActor.run {
                        self.storageInfo = ""
                        self.expiredRisks = ""
                        self.isProcessingAnalysis = false
                    }
                    return
                }

        let extractedInfo = await azureOpenAIService.analyzeMedicationByName(medicationName: medicationName)

        await MainActor.run {
            if let extractedInfo = extractedInfo {

                if let storage = extractedInfo.storageInstructions, !storage.isEmpty {
                    self.storageInfo = storage
                } else {
                    self.storageInfo = ""
                }

                if let risks = extractedInfo.consequencesWhenExpired, !risks.isEmpty {
                    self.expiredRisks = risks
                } else {
                    self.expiredRisks = ""
                }

            } else {

                self.storageInfo = ""
                self.expiredRisks = ""
            }

            isProcessingAnalysis = false
        }
    }

    private func saveMedication() {

        let medication = Medication(context: viewContext)
        medication.id = UUID()
        medication.name = medicationName
        medication.expiryDate = expiryDate
        medication.notes = notes
        medication.consequences = expiredRisks.isEmpty ? nil : expiredRisks
        medication.photoData = ImageOptimizer.optimizeImageForStorage(capturedImage)
        medication.addedAt = Date()
        medication.quantity = 1
        medication.reminderDaysBefore = 7

        if let currentProfile = profileManager.currentProfile {
            medication.person = currentProfile
        }

        do {
            try viewContext.save()

            notificationService.scheduleMedicationReminders(for: medication)

            notificationService.scheduleImmediateMedicationNotification(for: medication)

            onDismiss()
        } catch {

        }
    }
}

struct DatePickerSheet: View {
    @Binding var selectedDate: Date
    @Binding var parsedDate: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack {
                DatePicker("Select Expiry Date", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.wheel)
                    .padding()

                Spacer()
            }
            .navigationTitle("Expiry Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        parsedDate = selectedDate
                        dismiss()
                    }
                }
            }
        }
    }
}

