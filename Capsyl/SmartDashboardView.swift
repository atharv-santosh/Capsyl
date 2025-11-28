//
//  SmartDashboardView.swift
//  Capsyl
//
//  Created by Atharv Santosh on 9/16/25.
//

import SwiftUI
import CoreData

struct SmartDashboardView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Medication.expiryDate, ascending: true)],
        animation: .default)
    private var medications: FetchedResults<Medication>

    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)
    @State private var selectedDate = Date()
    @State private var currentMonth = Date()
    @State private var showingMedicationPopup = false
    @State private var popupMedications: [Medication] = []
    @State private var popupPosition: CGPoint = .zero

    var currentProfileMedications: [Medication] {
        medications.filter { $0.person == profileManager.currentProfile }
    }

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {

                CalendarHeaderView(
                    selectedDate: $selectedDate,
                    currentMonth: $currentMonth,
                    accentColor: currentProfileAccentColor
                )

                MedicationCalendarView(
                    medications: currentProfileMedications,
                    selectedDate: $selectedDate,
                    currentMonth: $currentMonth,
                    accentColor: currentProfileAccentColor,
                    onDateSelected: { date, meds, position in
                        popupMedications = meds
                        popupPosition = position
                        showingMedicationPopup = true
                    }
                )

                Spacer()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .overlay(

                Group {
                    if showingMedicationPopup && !popupMedications.isEmpty {
                        ZStack {

                            Color.black.opacity(0.3)
                                .ignoresSafeArea()
                                .onTapGesture {
                                    showingMedicationPopup = false
                                }

                            MedicationPopupView(
                                medications: popupMedications,
                                position: popupPosition,
                                accentColor: currentProfileAccentColor
                            ) {
                                showingMedicationPopup = false
                            }
                        }
                    }
                }
            )
        }
    }
}

struct CalendarHeaderView: View {
    @Binding var selectedDate: Date
    @Binding var currentMonth: Date
    let accentColor: Color

    private let calendar = Calendar.current
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter
    }()

    var body: some View {
        HStack {
            Button(action: {
                withAnimation {
                    currentMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth
                }
            }) {
                Image(systemName: "chevron.left")
                    .font(.title2)
                    .foregroundColor(accentColor)
            }

            Spacer()

            Text(dateFormatter.string(from: currentMonth))
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.primary)

            Spacer()

            Button(action: {
                withAnimation {
                    currentMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth
                }
            }) {
                Image(systemName: "chevron.right")
                    .font(.title2)
                    .foregroundColor(accentColor)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(accentColor.opacity(0.1))
    }
}

struct MedicationCalendarView: View {
    let medications: [Medication]
    @Binding var selectedDate: Date
    @Binding var currentMonth: Date
    let accentColor: Color
    let onDateSelected: (Date, [Medication], CGPoint) -> Void

    private let calendar = Calendar.current
    private let weekdays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    var body: some View {
        VStack(spacing: 0) {

            HStack {
                ForEach(weekdays, id: \.self) { weekday in
                    Text(weekday)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.gray.opacity(0.1))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 1) {
                ForEach(calendarDays, id: \.self) { date in
                    CalendarDayView(
                        date: date,
                        medications: medicationsForDate(date),
                        isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                        isCurrentMonth: calendar.isDate(date, equalTo: currentMonth, toGranularity: .month),
                        isToday: calendar.isDateInToday(date),
                        accentColor: accentColor
                    ) { position in
                        selectedDate = date
                        onDateSelected(date, medicationsForDate(date), position)
                    }
                }
            }
            .background(Color.gray.opacity(0.1))
        }
    }

    private var calendarDays: [Date] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: currentMonth),
              let monthFirstWeek = calendar.dateInterval(of: .weekOfYear, for: monthInterval.start),
              let monthLastWeek = calendar.dateInterval(of: .weekOfYear, for: monthInterval.end - 1) else {
            return []
        }

        var days: [Date] = []
        var currentDate = monthFirstWeek.start

        while currentDate < monthLastWeek.end {
            days.append(currentDate)
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
        }

        return days
    }

    private func medicationsForDate(_ date: Date) -> [Medication] {
        return medications.filter { medication in
            guard let expiryDate = medication.expiryDate else { return false }
            return calendar.isDate(expiryDate, inSameDayAs: date)
        }
    }
}

struct CalendarDayView: View {
    let date: Date
    let medications: [Medication]
    let isSelected: Bool
    let isCurrentMonth: Bool
    let isToday: Bool
    let accentColor: Color
    let onTap: (CGPoint) -> Void

    private let calendar = Calendar.current

    var body: some View {
        Button(action: {

            let position = CGPoint(x: 0, y: 0)
            onTap(position)
        }) {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.caption)
                    .fontWeight(isToday ? .bold : .medium)
                    .foregroundColor(textColor)

                if !medications.isEmpty {
                    HStack(spacing: 1) {
                        ForEach(medications.prefix(3), id: \.id) { _ in
                            Circle()
                                .fill(accentColor)
                                .frame(width: 4, height: 4)
                        }

                        if medications.count > 3 {
                            Text("+")
                                .font(.caption2)
                                .foregroundColor(accentColor)
                        }
                    }
                }
            }
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(backgroundColor)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(borderColor, lineWidth: isSelected ? 2 : 0)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var textColor: Color {
        if isSelected {
            return .white
        } else if isToday {
            return accentColor
        } else if isCurrentMonth {
            return .primary
        } else {
            return .secondary
        }
    }

    private var backgroundColor: Color {
        if isSelected {
            return accentColor
        } else if isToday {
            return accentColor.opacity(0.1)
        } else {
            return Color.clear
        }
    }

    private var borderColor: Color {
        if isSelected {
            return accentColor
        } else {
            return Color.clear
        }
    }
}

struct MedicationPopupView: View {
    let medications: [Medication]
    let position: CGPoint
    let accentColor: Color
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Medicines Expiring")
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(accentColor)

            if medications.isEmpty {
                Text("No medicines expiring")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(medications.prefix(3), id: \.id) { medication in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(statusColor(for: medication))
                            .frame(width: 8, height: 8)

                        Text(medication.name ?? "Unknown")
                            .font(.caption)
                            .foregroundColor(.primary)
                            .lineLimit(1)

                        Spacer()
                    }
                }

                if medications.count > 3 {
                    Text("+ \(medications.count - 3) more")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.leading, 16)
                }
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
        .frame(maxWidth: 200)
    }

    private func statusColor(for medication: Medication) -> Color {
        guard let expiryDate = medication.expiryDate else { return .gray }

        let daysUntilExpiry = Calendar.current.dateComponents([.day], from: Date(), to: expiryDate).day ?? 0

        if daysUntilExpiry < 0 {
            return .red
        } else if daysUntilExpiry <= 7 {
            return .orange
        } else {
            return .green
        }
    }
}

#Preview {
    SmartDashboardView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
