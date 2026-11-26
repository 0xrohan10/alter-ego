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
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let ratio = min(1, 1400 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let normalized = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return normalized.jpegData(compressionQuality: 0.88)
    }
}

// Session configuration, start/stop and capture run on one serial queue, never the UI thread.
private final class CameraSession: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "io.southwindlabs.alterego.camera")
    private var completion: (@MainActor (Result<Data, Error>) -> Void)?

    func start(completion: @escaping @MainActor (Result<Void, Error>) -> Void) {
        queue.async {
            do {
                self.session.beginConfiguration()
                defer { self.session.commitConfiguration() }
                self.session.sessionPreset = .photo
                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
                    throw AlterEgoError.invalid("Front camera is unavailable.")
                }
                let input = try AVCaptureDeviceInput(device: device)
                guard self.session.canAddInput(input), self.session.canAddOutput(self.output) else {
                    throw AlterEgoError.invalid("Could not configure the camera.")
                }
                self.session.addInput(input); self.session.addOutput(self.output)
            } catch {
                Task { @MainActor in completion(.failure(error)) }; return
            }
            self.session.startRunning()
            Task { @MainActor in completion(.success(())) }
        }
    }
    func stop() { queue.async { self.session.stopRunning() } }
    func capture(angle: CGFloat, completion: @escaping @MainActor (Result<Data, Error>) -> Void) {
        queue.async {
            self.completion = completion
            if let connection = self.output.connection(with: .video), connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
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
            Task { @MainActor in
                if let error { completion(.failure(error)) }
                else if let data { completion(.success(data)) }
                else { completion(.failure(AlterEgoError.invalid("Could not capture the photo. Please try again."))) }
            }
        }
    }
}

final class CameraController: UIViewController {
    private let camera = CameraSession()
    private var preview: AVCaptureVideoPreviewLayer?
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
        view.layer.addSublayer(preview); self.preview = preview
        let close = UIButton(type: .system)
        close.setTitle("Cancel", for: .normal); close.addTarget(self, action: #selector(cancel), for: .touchUpInside)
        shutter.setTitle("Take selfie", for: .normal); shutter.isEnabled = false
        shutter.titleLabel?.font = .systemFont(ofSize: 22, weight: .semibold)
        shutter.backgroundColor = .white; shutter.setTitleColor(.black, for: .normal); shutter.layer.cornerRadius = 28
        shutter.addTarget(self, action: #selector(capture), for: .touchUpInside)
        status.text = "Look at the camera"; status.textColor = .white; status.textAlignment = .center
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
            case .success: self.shutter.isEnabled = true
            case .failure(let error): self.status.text = error.localizedDescription
            }
        }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews(); preview?.frame = view.bounds
        if let connection = preview?.connection {
            if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false; connection.isVideoMirrored = true
            }
        }
    }
    private var angle: CGFloat {
        switch view.window?.windowScene?.interfaceOrientation {
        case .landscapeLeft: return 0
        case .landscapeRight: return 180
        case .portraitUpsideDown: return 270
        default: return 90
        }
    }
    override func viewDidDisappear(_ animated: Bool) { super.viewDidDisappear(animated); camera.stop() }
    private func finish(_ image: UIImage?) {
        guard !finished else { return }; finished = true; onImage(image)
    }
    @objc private func cancel() { finish(nil) }
    @objc private func capture() {
        shutter.isEnabled = false
        camera.capture(angle: angle) { [weak self] result in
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
