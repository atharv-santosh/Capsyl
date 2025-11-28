# Capsyl - Medication Expiry Manager Demo Script

## Overview
This 2-3 minute demo showcases the core functionality of Capsyl, a medication expiry management app that helps users track medication expiry dates through barcode scanning and OCR.

## Demo Flow (2-3 minutes)

### 1. App Launch & Onboarding (30 seconds)
- **Action**: Launch Capsyl app
- **Expected**: App opens to medication list view
- **Narration**: "Capsyl is a medication expiry manager that helps you track when your medications expire. All data is stored locally on your device for privacy."

### 2. Empty State & First Scan (45 seconds)
- **Action**: Show empty medication list
- **Expected**: Empty state with "No Medications Yet" message and scan button
- **Narration**: "When you first open the app, you'll see an empty list. Let's add our first medication by scanning its barcode."
- **Action**: Tap "Scan Medication" button
- **Expected**: Camera view opens with barcode detection overlay
- **Narration**: "The app uses your device's camera to scan medication barcodes. Simply align the barcode within the detection box."

### 3. Barcode Scanning & OCR Processing (60 seconds)
- **Action**: Scan a medication barcode (or simulate with test image)
- **Expected**: 
  - Barcode detected successfully
  - Camera captures still image
  - OCR processing begins
- **Narration**: "When a barcode is detected, the app captures a high-resolution image and uses OCR to extract expiry information from the medication label."
- **Action**: Show OCR results and expiry date candidates
- **Expected**: Review screen shows:
  - Captured medication image
  - Detected barcode number
  - OCR text results
  - Parsed expiry date candidates with confidence scores
- **Narration**: "The OCR technology identifies potential expiry dates with confidence scores. You can select the most accurate one or manually adjust if needed."

### 4. Medication Review & Save (30 seconds)
- **Action**: Review and edit medication details
- **Expected**: Form shows:
  - Medication name (editable)
  - Brand name
  - Expiry date (with date picker)
  - Quantity
  - Notes field
- **Narration**: "You can review and edit all medication details before saving. The app automatically schedules reminders based on the expiry date."
- **Action**: Tap "Save"
- **Expected**: Medication saved and returns to main list
- **Narration**: "Once saved, the medication appears in your list, sorted by expiry date."

### 5. Medication List & Notifications (30 seconds)
- **Action**: Show medication list with multiple items
- **Expected**: List shows:
  - Medications sorted by expiry date
  - Expiry dates with color coding (red for expired)
  - Status indicators (disposed/used)
- **Narration**: "Your medications are automatically sorted by expiry date. Expired medications are highlighted in red, and you can see the status of each medication."
- **Action**: Show notification settings
- **Expected**: Demonstrate notification scheduling
- **Narration**: "The app automatically schedules local notifications to remind you before medications expire, with customizable lead times."

### 6. Disposal Sites & Export (30 seconds)
- **Action**: Navigate to disposal sites map
- **Expected**: Map view with nearby disposal locations
- **Narration**: "When medications expire, you can find nearby disposal sites using the integrated map feature."
- **Action**: Show CSV export feature
- **Expected**: Export functionality demonstration
- **Narration**: "You can export your medication data as a CSV file for backup or analysis, maintaining full control of your data."

## Key Features Highlighted

1. **Privacy-First**: All data stored locally, optional iCloud sync
2. **Barcode Scanning**: EAN/UPC/code128 support with AVFoundation
3. **OCR Processing**: Vision framework for expiry date extraction
4. **Smart Notifications**: Configurable local reminders
5. **Disposal Sites**: MapKit integration for finding disposal locations
6. **Data Export**: CSV export with share functionality
7. **Accessibility**: VoiceOver support and Dynamic Type

## Technical Highlights

- **Core Data**: Local persistence with Medication, Person, DisposalSite, AuditLog entities
- **Vision Framework**: OCR processing with confidence scoring
- **AVFoundation**: Camera integration with barcode detection
- **MapKit**: Location services and disposal site search
- **UserNotifications**: Local notification scheduling
- **SwiftUI**: Modern iOS interface with accessibility support

## Demo Assets Needed

1. **Test Medications**: 3-4 medication packages with visible barcodes and expiry dates
2. **Sample Images**: Pre-captured medication label images for OCR demonstration
3. **Location Data**: Test location for disposal site search
4. **Notification Demo**: Simulator or device with notification permissions

## Troubleshooting

- **Camera Issues**: Use simulator with recorded images if camera unavailable
- **Location Services**: Use simulator location or test with mock data
- **Notifications**: Ensure notification permissions are granted
- **OCR Accuracy**: Use high-contrast, well-lit medication labels

## Success Metrics

- ✅ Barcode detection works within 500ms
- ✅ OCR processing completes within 1.5 seconds
- ✅ Expiry date parsing accuracy >80% on test images
- ✅ Notifications scheduled correctly
- ✅ Disposal site search returns 5+ results
- ✅ CSV export generates valid format
