
import AVFoundation
import UIKit
import Combine

class CameraService: NSObject, ObservableObject {
    @Published var detectedBarcode: String?
    @Published var authorizationStatus: AVAuthorizationStatus = .notDetermined
    @Published var isSessionRunning = false

    private let captureSession = AVCaptureSession()
    private var videoDevice: AVCaptureDevice?
    private var videoInput: AVCaptureDeviceInput?
    private var metadataOutput = AVCaptureMetadataOutput()
    private var photoOutput = AVCapturePhotoOutput()
    var previewLayer: AVCaptureVideoPreviewLayer?
    private var photoCaptureDelegate: PhotoCaptureDelegate?
    private var currentCompletion: ((UIImage?) -> Void)?
    private var isCapturingPhoto = false
    private var isConfiguring = false
    private var configurationCompletion: (() -> Void)?
    private let sessionQueue = DispatchQueue(label: "camera.session.queue", qos: .userInitiated)
    private var cleanupTimer: Timer?

    override init() {
        super.init()
        checkCameraPermission()
    }

    func checkCameraPermission() {
        authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)

        if authorizationStatus == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.authorizationStatus = granted ? .authorized : .denied
                    if granted {

                        self?.startSession()
                    }
                }
            }
        } else if authorizationStatus == .authorized {

            startSession()
        }
    }

    func startSession() {
        guard authorizationStatus == .authorized else {
            return
        }

        guard !captureSession.isRunning && !isConfiguring else {
            print("📷 Session already running or configuring")
            return
        }

        sessionQueue.async { [weak self] in
            self?.setupCaptureSession()
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            if !self.isConfiguring {
                self.captureSession.stopRunning()
            }

            DispatchQueue.main.async {
                self.isSessionRunning = false
            }
        }
    }

    func cleanup() {
        print("📷 Starting cleanup...")

        DispatchQueue.main.async { [weak self] in
            self?.previewLayer?.removeFromSuperlayer()
            self?.previewLayer = nil
        }

        videoInput = nil
        videoDevice = nil
        photoCaptureDelegate = nil

        cleanupTimer?.invalidate()
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
            print("📷 Cleanup timeout - forcing session stop")
            self?.forceStopSession()
        }

        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            if !self.isConfiguring {
                print("📷 Stopping session immediately")
                self.captureSession.stopRunning()
                DispatchQueue.main.async {
                    self.isSessionRunning = false
                    self.cleanupTimer?.invalidate()
                    self.cleanupTimer = nil
                }
            } else {

                print("📷 Waiting for configuration to complete before stopping")
                self.configurationCompletion = { [weak self] in
                    self?.captureSession.stopRunning()
                    DispatchQueue.main.async {
                        self?.isSessionRunning = false
                        self?.cleanupTimer?.invalidate()
                        self?.cleanupTimer = nil
                    }
                }
            }
        }

        print("📷 Cleanup initiated")
    }

    private func forceStopSession() {
        print("📷 Force stopping session")
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.captureSession.stopRunning()
            DispatchQueue.main.async {
                self.isSessionRunning = false
                self.isConfiguring = false
                self.cleanupTimer?.invalidate()
                self.cleanupTimer = nil
            }
        }
    }

    private func setupCaptureSession() {
        print("📷 Setting up capture session...")

        guard !isConfiguring else {
            print("📷 Already configuring session")
            return
        }

        isConfiguring = true
        captureSession.beginConfiguration()

        if captureSession.canSetSessionPreset(.high) {
            captureSession.sessionPreset = .high
            print("📷 Set session preset to high")
        }

        guard let videoDevice = AVCaptureDevice.default(for: .video) else {
            print("📷 No video device available")
            captureSession.commitConfiguration()
            isConfiguring = false

            if let completion = configurationCompletion {
                configurationCompletion = nil
                completion()
            }
            return
        }

        print("📷 Video device found: \(videoDevice.localizedName)")
        self.videoDevice = videoDevice

        do {
            let videoInput = try AVCaptureDeviceInput(device: videoDevice)
            if captureSession.canAddInput(videoInput) {
                captureSession.addInput(videoInput)
                self.videoInput = videoInput
                print("📷 Video input added successfully")
            }
        } catch {
            print("📷 Error setting up video input: \(error)")
            captureSession.commitConfiguration()
            isConfiguring = false

            if let completion = configurationCompletion {
                configurationCompletion = nil
                completion()
            }
            return
        }

        if captureSession.canAddOutput(metadataOutput) {
            captureSession.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: sessionQueue)
            metadataOutput.metadataObjectTypes = [.ean8, .ean13, .upce, .code128]
            print("📷 Metadata output added successfully")
        }

        if captureSession.canAddOutput(photoOutput) {
            captureSession.addOutput(photoOutput)
            print("📷 Photo output added successfully")
            print("📷 Photo output supported formats: \(photoOutput.availablePhotoCodecTypes)")

            photoOutput.isHighResolutionCaptureEnabled = true

            if let photoConnection = photoOutput.connection(with: .video) {
                print("📷 Photo output connection established")
                if photoConnection.isVideoStabilizationSupported {
                    photoConnection.preferredVideoStabilizationMode = .auto
                }
            } else {
                print("📷 Photo output connection failed")
            }
        } else {
            print("📷 Cannot add photo output to session")
        }

        captureSession.commitConfiguration()
        isConfiguring = false
        print("📷 Capture session configured successfully")

        if let completion = configurationCompletion {
            configurationCompletion = nil
            completion()
        }

        DispatchQueue.main.async { [weak self] in
            self?.captureSession.startRunning()
            self?.isSessionRunning = self?.captureSession.isRunning ?? false
            print("📷 Capture session started: \(self?.captureSession.isRunning ?? false)")

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                print("📷 Session fully initialized after delay")
            }
        }
    }

    func setupPreviewLayer(in view: UIView) {
        previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        previewLayer?.videoGravity = .resizeAspectFill
        previewLayer?.frame = view.bounds

        if let previewLayer = previewLayer {
            view.layer.addSublayer(previewLayer)
        }

        DispatchQueue.main.async {
            self.previewLayer?.frame = view.bounds
        }
    }

    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        print("📸 capturePhoto called")

        guard !isCapturingPhoto else {
            print("📸 Already capturing photo")
            completion(nil)
            return
        }

        currentCompletion = completion
        isCapturingPhoto = true

        guard authorizationStatus == .authorized else {
            print("📸 Camera not authorized: \(authorizationStatus)")
            currentCompletion?(nil)
            currentCompletion = nil
            isCapturingPhoto = false
            return
        }

        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            if !self.captureSession.isRunning || self.isConfiguring {
                print("📸 Session not ready - starting...")
                self.startSession()

                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    self.performPhotoCapture()
                }
            } else {

                self.performPhotoCapture()
            }
        }
    }

    private func performPhotoCapture() {
        print("📸 performPhotoCapture called")

        guard captureSession.isRunning else {
            print("📸 Session not running")
            DispatchQueue.main.async {
                self.currentCompletion?(nil)
                self.currentCompletion = nil
                self.isCapturingPhoto = false
            }
            return
        }

        guard !isConfiguring else {
            print("📸 Session still configuring")
            DispatchQueue.main.async {
                self.currentCompletion?(nil)
                self.currentCompletion = nil
                self.isCapturingPhoto = false
            }
            return
        }

        guard let connection = photoOutput.connection(with: .video) else {
            print("📸 No photo output connection")
            DispatchQueue.main.async {
                self.currentCompletion?(nil)
                self.currentCompletion = nil
                self.isCapturingPhoto = false
            }
            return
        }

        print("📸 Photo output connection found")

        let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])

        settings.isHighResolutionPhotoEnabled = true

        photoCaptureDelegate = PhotoCaptureDelegate { [weak self] image in
            print("📸 Photo capture completed with image: \(image != nil)")
            DispatchQueue.main.async {
                self?.currentCompletion?(image)
                self?.currentCompletion = nil
                self?.photoCaptureDelegate = nil
                self?.isCapturingPhoto = false
            }
        }

        print("📸 Starting photo capture...")
        photoOutput.capturePhoto(with: settings, delegate: photoCaptureDelegate!)
    }
}

extension CameraService: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let metadataObject = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let barcodeString = metadataObject.stringValue else { return }

        if !isConfiguring {
            sessionQueue.async { [weak self] in
                self?.captureSession.stopRunning()
            }
        }

        DispatchQueue.main.async { [weak self] in
            self?.detectedBarcode = barcodeString
        }
    }
}

class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (UIImage?) -> Void
    private var hasCompleted = false

    init(completion: @escaping (UIImage?) -> Void) {
        print("📸 PhotoCaptureDelegate init called")
        self.completion = completion
        super.init()
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        print("📸 Photo capture delegate called - didFinishProcessingPhoto")

        guard !hasCompleted else {
            print("📸 Delegate already completed")
            return
        }
        hasCompleted = true

        if let error = error {
            print("📸 Photo capture error: \(error)")
            DispatchQueue.main.async {
                self.completion(nil)
            }
            return
        }

        guard let imageData = photo.fileDataRepresentation() else {
            print("📸 Failed to get image data from photo")
            DispatchQueue.main.async {
                self.completion(nil)
            }
            return
        }

        guard let image = UIImage(data: imageData) else {
            print("📸 Failed to create UIImage from data")
            DispatchQueue.main.async {
                self.completion(nil)
            }
            return
        }

        print("📸 Photo captured successfully: \(image.size)")
        DispatchQueue.main.async {
            self.completion(image)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, willBeginCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        print("📸 Photo capture will begin")
    }

    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        print("📸 Photo capture will capture")
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        print("📸 Photo capture did capture")
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        print("📸 Photo capture did finish capture")
        if let error = error {
            print("📸 Photo capture finish error: \(error)")
        }
    }
}
