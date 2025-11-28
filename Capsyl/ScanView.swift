
import SwiftUI
import AVFoundation
import UIKit
import CoreData

struct ScanView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var cameraService = CameraService()
    @State private var showingReviewView = false
    @State private var capturedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var isCapturing = false
    @StateObject private var profileManager = ProfileManager(context: PersistenceController.shared.container.viewContext)

    var currentProfileAccentColor: Color {
        if let accentColorString = profileManager.currentProfile?.accentColor {
            return Color.fromString(accentColorString)
        }
        return Color.accentColor
    }

    var body: some View {
        NavigationView {
            ZStack {
                CameraPreviewView(cameraService: cameraService)
                    .ignoresSafeArea()

                VStack {

                    HStack {
                        Button(action: { dismiss() }) {
                            Image(systemName: "xmark")
                                .font(.title2)
                                .foregroundColor(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.black.opacity(0.6))
                                .clipShape(Circle())
                        }

                        Spacer()

                        Text("Add Medication")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(20)

                        Spacer()

                        Color.clear.frame(width: 44, height: 44)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)

                    Spacer()

                    VStack(spacing: 24) {
                        Text("Take photo of medication for convenience")
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)

                        if !cameraService.isSessionRunning {
                            VStack(spacing: 4) {
                                HStack {
                                    Image(systemName: "exclamationmark.triangle")
                                    Text("Camera not ready")
                                }
                                .font(.caption)
                                .foregroundColor(.yellow)

                                Text("Status: \(cameraService.authorizationStatus.rawValue)")
                                    .font(.caption2)
                                    .foregroundColor(.yellow)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(8)
                        }
                    }

                    Spacer()

                    VStack(spacing: 20) {
                        HStack(spacing: 30) {
                            Button(action: {
                                let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                                impactFeedback.impactOccurred()
                                showingImagePicker = true
                            }) {
                                VStack(spacing: 12) {
                                    ZStack {
                                        Circle().fill(Color.white.opacity(0.2)).frame(width: 60, height: 60)
                                        Image(systemName: "photo.on.rectangle").font(.title).foregroundColor(.white)
                                    }
                                    Text("Upload Photo").font(.caption).fontWeight(.semibold).foregroundColor(.white)
                                }
                                .frame(width: 100, height: 100)
                                .background(RoundedRectangle(cornerRadius: 20).fill(Color.black.opacity(0.6)).overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.3), lineWidth: 1)))
                            }

                            Spacer()

                            Button(action: {
                                let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
                                impactFeedback.impactOccurred()
                                capturePhoto()
                            }) {
                                VStack(spacing: 12) {
                                    ZStack {
                                        Circle().fill(Color.white.opacity(0.2)).frame(width: 60, height: 60)
                                        if isCapturing {
                                            ProgressView()
                                                .scaleEffect(0.8)
                                                .foregroundColor(.white)
                                        } else {
                                            Image(systemName: "plus").font(.title).foregroundColor(.white)
                                        }
                                    }
                                    Text(isCapturing ? "Capturing..." : "Take Photo").font(.caption).fontWeight(.semibold).foregroundColor(.white)
                                }
                                .frame(width: 100, height: 100)
                                .background(RoundedRectangle(cornerRadius: 20).fill(currentProfileAccentColor.opacity(0.8)).overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.3), lineWidth: 1)))
                            }
                            .disabled(isCapturing)
                        }
                        .padding(.horizontal, 50)

                        VStack(spacing: 8) {
                            Text("Choose your preferred method").font(.subheadline).fontWeight(.medium).foregroundColor(.white)
                            Text("Upload from gallery or capture with camera").font(.caption).foregroundColor(.white.opacity(0.7)).multilineTextAlignment(.center)
                        }
                    }
                    .padding(.bottom, 50)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                cameraService.startSession()
            }
            .onDisappear {

                DispatchQueue.global(qos: .background).async {
                    cameraService.cleanup()
                }
            }
            .sheet(isPresented: $showingImagePicker) {
                ImagePicker(selectedImage: $capturedImage, showingReviewView: $showingReviewView)
            }
            .sheet(isPresented: $showingReviewView) {
                if let image = capturedImage {
                    ReviewAddView(
                        capturedImage: image,
                        detectedBarcode: "manual_scan",
                        onDismiss: {
                            dismiss()
                        }
                    )
                } else {

                    VStack {
                        Text("Loading image...")
                        ProgressView()
                    }
                    .onAppear {
                        print("📸 Sheet presented but capturedImage is nil!")
                    }
                }
            }
        }
    }

    private func capturePhoto() {
        guard !isCapturing else { return }

        print("📸 Capture photo button pressed")
        print("📸 Camera authorization status: \(cameraService.authorizationStatus)")
        print("📸 Camera session running: \(cameraService.isSessionRunning)")

        isCapturing = true

        cameraService.capturePhoto { image in
            print("📸 Photo capture completion called with image: \(image != nil)")
            DispatchQueue.main.async {
                self.isCapturing = false
                if let image = image {
                    print("📸 Setting captured image and showing review view")
                    self.capturedImage = image
                    self.showingReviewView = true
                } else {
                    print("📸 Photo capture failed - image is nil")
                }
            }
        }
    }
}

struct ImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Binding var showingReviewView: Bool
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .photoLibrary
        picker.allowsEditing = false
        picker.modalPresentationStyle = .fullScreen
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker

        init(_ parent: ImagePicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                self.parent.selectedImage = image
                self.parent.dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    self.parent.showingReviewView = true
                }
            } else {
                self.parent.dismiss()
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            self.parent.dismiss()
        }
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let cameraService: CameraService

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        cameraService.setupPreviewLayer(in: view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            if let previewLayer = self.cameraService.previewLayer {
                previewLayer.frame = uiView.bounds
            }
        }
    }
}