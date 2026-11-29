import SwiftUI
import UIKit
import AVFoundation
import AlterEgoCore

struct CameraView: UIViewControllerRepresentable {
    let onImage: (UIImage?) -> Void
    func makeUIViewController(context: Context) -> CameraController {
        CameraController(onImage: onImage)
    }
    func updateUIViewController(_ uiViewController: CameraController, context: Context) {}
    static func jpeg(_ image: UIImage) -> Data? {
        image.jpegData(compressionQuality: 0.94)
    }
}

// Session configuration, start/stop and capture run on one serial queue, never the UI thread.
private final class CameraSession: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "io.southwindlabs.alterego.camera")
    private var completion: (@MainActor (Result<Data, Error>) -> Void)?

    func start(completion: @escaping @MainActor (Result<AVCaptureDevice, Error>) -> Void) {
        queue.async {
            let device: AVCaptureDevice
            do {
                self.session.beginConfiguration()
                defer { self.session.commitConfiguration() }
                self.session.sessionPreset = .photo
                guard let frontCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
                    throw AlterEgoError.invalid("Front camera is unavailable.")
                }
                device = frontCamera
                try device.lockForConfiguration()
                device.videoZoomFactor = max(device.minAvailableVideoZoomFactor, min(1, device.maxAvailableVideoZoomFactor))
                device.unlockForConfiguration()
                let input = try AVCaptureDeviceInput(device: device)
                guard self.session.canAddInput(input), self.session.canAddOutput(self.output) else {
                    throw AlterEgoError.invalid("Could not configure the camera.")
                }
                self.session.addInput(input); self.session.addOutput(self.output)
            } catch {
                Task { @MainActor in completion(.failure(error)) }; return
            }
            self.session.startRunning()
            Task { @MainActor in completion(.success(device)) }
        }
    }
    func stop() { queue.async { self.session.stopRunning() } }
    func capture(angle: CGFloat, completion: @escaping @MainActor (Result<Data, Error>) -> Void) {
        queue.async {
            self.completion = completion
            guard self.session.isRunning, let connection = self.output.connection(with: .video),
                  connection.isVideoRotationAngleSupported(angle), connection.isVideoMirroringSupported else {
                self.completion = nil
                Task { @MainActor in completion(.failure(AlterEgoError.invalid("Camera is not ready. Close it and try again."))) }; return
            }
            connection.videoRotationAngle = angle
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
            let settings = AVCapturePhotoSettings()
            settings.flashMode = .off
            self.output.capturePhoto(with: settings, delegate: self)
        }
    }
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = photo.fileDataRepresentation()
        queue.async {
            guard let completion = self.completion else { return }
            self.completion = nil
            let result = Result {
                if let error { throw error }
                guard let data else { throw AlterEgoError.invalid("Could not take the photo. Please try again.") }
                return try SelfieFraming.jpeg(from: data)
            }
            Task { @MainActor in
                completion(result)
            }
        }
    }
}

final class CameraController: UIViewController {
    private let camera = CameraSession()
    private var preview: AVCaptureVideoPreviewLayer?
    private let previewFrame = UIView()
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private let shutter = UIButton(type: .system)
    private let status = UILabel()
    private let onImage: (UIImage?) -> Void
    private var finished = false
    init(onImage: @escaping (UIImage?) -> Void) { self.onImage = onImage; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let preview = AVCaptureVideoPreviewLayer(session: camera.session)
        preview.videoGravity = .resizeAspectFill
        previewFrame.clipsToBounds = true
        previewFrame.layer.borderColor = UIColor.white.withAlphaComponent(0.5).cgColor
        previewFrame.layer.borderWidth = 1
        view.addSubview(previewFrame)
        previewFrame.layer.addSublayer(preview); self.preview = preview
        let close = UIButton(type: .system)
        close.setTitle("Cancel", for: .normal); close.addTarget(self, action: #selector(cancel), for: .touchUpInside)
        shutter.setTitle("Take selfie", for: .normal); shutter.isEnabled = false
        shutter.titleLabel?.font = .systemFont(ofSize: 22, weight: .semibold)
        shutter.backgroundColor = .white; shutter.setTitleColor(.black, for: .normal); shutter.layer.cornerRadius = 28
        shutter.addTarget(self, action: #selector(capture), for: .touchUpInside)
        status.text = "1×"
        status.textColor = .white; status.textAlignment = .center
        status.numberOfLines = 0; status.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        for control in [close, shutter, status] {
            control.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(control)
        }
        NSLayoutConstraint.activate([
            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            close.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            close.heightAnchor.constraint(equalToConstant: 44),
            shutter.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            shutter.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            shutter.widthAnchor.constraint(equalToConstant: 220), shutter.heightAnchor.constraint(equalToConstant: 64),
            status.bottomAnchor.constraint(equalTo: shutter.topAnchor, constant: -20),
            status.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            status.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
        camera.start { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let device):
                let rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: self.preview)
                self.rotation = rotation
                self.rotationObservation = rotation.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak self] _, _ in
                    Task { @MainActor in self?.updatePreviewRotation() }
                }
                self.view.setNeedsLayout()
                self.updatePreviewRotation()
                self.shutter.isEnabled = true
            case .failure(let error): self.status.text = error.localizedDescription
            }
        }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safe = view.safeAreaLayoutGuide.layoutFrame
        let available = CGRect(x: safe.minX + 24, y: safe.minY + 72, width: max(0, safe.width - 48), height: max(0, safe.height - 240))
        let width = min(available.width, available.height * SelfieFraming.aspectRatio)
        let height = width / SelfieFraming.aspectRatio
        previewFrame.frame = CGRect(x: available.midX - width / 2, y: available.midY - height / 2, width: width, height: height)
        preview?.frame = previewFrame.bounds
        updatePreviewRotation()
    }
    private func updatePreviewRotation() {
        if let rotation, let connection = preview?.connection {
            let angle = rotation.videoRotationAngleForHorizonLevelPreview
            if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false; connection.isVideoMirrored = true
            }
        }
    }
    override func viewDidDisappear(_ animated: Bool) { super.viewDidDisappear(animated); camera.stop() }
    private func finish(_ image: UIImage?) {
        guard !finished else { return }; finished = true; onImage(image)
    }
    @objc private func cancel() { finish(nil) }
    @objc private func capture() {
        guard let rotation else { return }
        shutter.isEnabled = false
        camera.capture(angle: rotation.videoRotationAngleForHorizonLevelCapture) { [weak self] result in
            guard let self, !self.finished else { return }
            switch result {
            case .success(let data):
                if let image = UIImage(data: data) { self.finish(image) }
                else { self.status.text = "Could not read the photo. Please try again."; self.shutter.isEnabled = true }
            case .failure(let error): self.status.text = error.localizedDescription; self.shutter.isEnabled = true
            }
        }
    }
}
