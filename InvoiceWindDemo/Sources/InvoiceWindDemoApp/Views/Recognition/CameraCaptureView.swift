import AVFoundation
import SwiftUI
import UIKit
import Vision

struct CameraCaptureView: UIViewControllerRepresentable {
    @Binding var captureResult: DocumentCaptureResult?
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> CameraViewController {
        let controller = CameraViewController()
        controller.delegate = context.coordinator
        controller.modalPresentationStyle = .fullScreen
        return controller
    }

    func updateUIViewController(_ uiViewController: CameraViewController, context: Context) {}

    final class Coordinator: NSObject, CameraViewControllerDelegate {
        private let parent: CameraCaptureView

        init(parent: CameraCaptureView) {
            self.parent = parent
        }

        func cameraViewController(_ controller: CameraViewController, didCapture result: DocumentCaptureResult) {
            parent.captureResult = result
            parent.dismiss()
        }

        func cameraViewControllerDidCancel(_ controller: CameraViewController) {
            parent.dismiss()
        }

        func cameraViewController(_ controller: CameraViewController, didFailWith error: Error) {
            parent.captureResult = nil
            parent.dismiss()
        }
    }
}

protocol CameraViewControllerDelegate: AnyObject {
    func cameraViewController(_ controller: CameraViewController, didCapture result: DocumentCaptureResult)
    func cameraViewControllerDidCancel(_ controller: CameraViewController)
    func cameraViewController(_ controller: CameraViewController, didFailWith error: Error)
}

final class CameraViewController: UIViewController {
    private let session = AVCaptureSession()
    private let previewLayer = AVCaptureVideoPreviewLayer()
    private let photoOutput = AVCapturePhotoOutput()
    private let overlayLayer = CAShapeLayer()
    private let frameLayer = CAShapeLayer()
    private let feedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
    private let ciContext = CIContext()

    @available(iOS 15.0, *)
    private lazy var documentDewarpService: DocumentDewarpService? = {
        DocumentDewarpService()
    }()

    private var captureDevice: AVCaptureDevice?
    private var currentOrientation: UIInterfaceOrientation = .landscapeRight

    private let captureButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let hintLabel = UILabel()

    private var overlayRect: CGRect = .zero

    weak var delegate: CameraViewControllerDelegate?

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .allButUpsideDown }
    override var shouldAutorotate: Bool { true }
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation { .landscapeRight }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configurePreview()
        configureOverlay()
        configureControls()
        requestPermissionAndSetupSession()
        NotificationCenter.default.addObserver(self, selector: #selector(handleOrientationChange), name: UIDevice.orientationDidChangeNotification, object: nil)

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTapToFocus(_:)))
        view.addGestureRecognizer(tapGesture)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer.frame = view.bounds
        updateVideoOrientation()
        updateOverlayFrame()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        forceDeviceOrientation(.landscapeRight)
        if !session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                self.session.startRunning()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning {
            session.stopRunning()
        }
        forceDeviceOrientation(.portrait)
        NotificationCenter.default.removeObserver(self, name: UIDevice.orientationDidChangeNotification, object: nil)
    }

    private func configurePreview() {
        previewLayer.session = session
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.connection?.automaticallyAdjustsVideoMirroring = false
        view.layer.addSublayer(previewLayer)
    }

    private func configureOverlay() {
        overlayLayer.fillRule = .evenOdd
        overlayLayer.fillColor = UIColor.black.withAlphaComponent(0.55).cgColor
        overlayLayer.strokeColor = UIColor.clear.cgColor
        previewLayer.addSublayer(overlayLayer)

        frameLayer.strokeColor = UIColor.white.withAlphaComponent(0.9).cgColor
        frameLayer.lineWidth = 2
        frameLayer.fillColor = UIColor.clear.cgColor
        previewLayer.addSublayer(frameLayer)

        hintLabel.text = "建议横向拍摄，让发票铺满取景框"
        hintLabel.textColor = .white
        hintLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        hintLabel.textAlignment = .center
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hintLabel)
        NSLayoutConstraint.activate([
            hintLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    private func configureControls() {
        captureButton.translatesAutoresizingMaskIntoConstraints = false
        captureButton.backgroundColor = .white
        captureButton.layer.cornerRadius = 36
        captureButton.tintColor = .black
        captureButton.setImage(UIImage(systemName: "circle.fill"), for: .normal)
        captureButton.contentEdgeInsets = UIEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
        captureButton.addTarget(self, action: #selector(captureTapped), for: .touchUpInside)
        view.addSubview(captureButton)

        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.setTitle("取消", for: .normal)
        cancelButton.setTitleColor(.white, for: .normal)
        cancelButton.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        view.addSubview(cancelButton)

        NSLayoutConstraint.activate([
            captureButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            captureButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            captureButton.widthAnchor.constraint(equalToConstant: 72),
            captureButton.heightAnchor.constraint(equalToConstant: 72),

            cancelButton.centerYAnchor.constraint(equalTo: captureButton.centerYAnchor),
            cancelButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32)
        ])
    }

    private func requestPermissionAndSetupSession() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.configureSession()
                    } else {
                        self.delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 1, userInfo: [NSLocalizedDescriptionKey: "请在系统设置中允许访问相机。"]))
                    }
                }
            }
        default:
            delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 1, userInfo: [NSLocalizedDescriptionKey: "请在系统设置中允许访问相机。"]))
        }
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .high

        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else {
            delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 2, userInfo: [NSLocalizedDescriptionKey: "无法初始化摄像头。"]))
            session.commitConfiguration()
            return
        }

        captureDevice = device
        session.addInput(input)

        guard session.canAddOutput(photoOutput) else {
            delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 3, userInfo: [NSLocalizedDescriptionKey: "无法初始化照片输出。"]))
            session.commitConfiguration()
            return
        }

        photoOutput.isHighResolutionCaptureEnabled = true
        session.addOutput(photoOutput)
        session.commitConfiguration()
    }

    private func updateOverlayFrame() {
        let bounds = view.bounds
        let minSide = min(bounds.width, bounds.height)
        let maxSide = max(bounds.width, bounds.height)
        let targetAspect: CGFloat = 297.0 / 210.0 // A4 aspect ratio (~1.414)

        var width: CGFloat
        var height: CGFloat

        if currentOrientation.isLandscape {
            height = minSide * 0.82
            width = height * targetAspect
            if width > maxSide * 0.9 {
                width = maxSide * 0.9
                height = width / targetAspect
            }
        } else {
            width = minSide * 0.9
            height = width / targetAspect
            if height > maxSide * 0.9 {
                height = maxSide * 0.9
                width = height * targetAspect
            }
        }

        overlayRect = CGRect(
            x: (bounds.width - width) / 2,
            y: (bounds.height - height) / 2,
            width: width,
            height: height
        )

        let path = UIBezierPath(rect: bounds)
        path.append(UIBezierPath(roundedRect: overlayRect, cornerRadius: 18))
        overlayLayer.path = path.cgPath
        frameLayer.path = UIBezierPath(roundedRect: overlayRect, cornerRadius: 18).cgPath
    }

    private func updateVideoOrientation() {
        guard let connection = previewLayer.connection, connection.isVideoOrientationSupported else { return }
        connection.videoOrientation = currentOrientation.videoOrientation
    }

    private func focus(at point: CGPoint) {
        guard let device = captureDevice else { return }
        do {
            try device.lockForConfiguration()
            if device.isFocusPointOfInterestSupported {
                device.focusPointOfInterest = point
                if device.isFocusModeSupported(.autoFocus) {
                    device.focusMode = .autoFocus
                } else if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
            }
            if device.isExposurePointOfInterestSupported {
                device.exposurePointOfInterest = point
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                } else if device.isExposureModeSupported(.autoExpose) {
                    device.exposureMode = .autoExpose
                }
            }
            if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                device.whiteBalanceMode = .continuousAutoWhiteBalance
            }
            device.unlockForConfiguration()
        } catch {
            // ignore focus errors
        }
    }

    // MARK: - Actions

    @objc private func captureTapped() {
        feedbackGenerator.impactOccurred()
        let settings = AVCapturePhotoSettings()
        settings.isHighResolutionPhotoEnabled = true
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    @objc private func cancelTapped() {
        delegate?.cameraViewControllerDidCancel(self)
    }

    @objc private func handleOrientationChange() {
        guard let newOrientation = UIInterfaceOrientation(deviceOrientation: UIDevice.current.orientation) else { return }
        currentOrientation = newOrientation
        updateVideoOrientation()
        updateOverlayFrame()
    }

    @objc private func handleTapToFocus(_ gesture: UITapGestureRecognizer) {
        let location = gesture.location(in: view)
        let devicePoint = previewLayer.captureDevicePointConverted(fromLayerPoint: location)
        focus(at: devicePoint)
    }

    private func forceDeviceOrientation(_ orientation: UIInterfaceOrientation) {
        guard UIDevice.current.orientation != orientation.deviceOrientation else { return }
        UIDevice.current.setValue(orientation.rawValue, forKey: "orientation")
        UIViewController.attemptRotationToDeviceOrientation()
        currentOrientation = orientation
    }
}

extension CameraViewController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error = error {
            delegate?.cameraViewController(self, didFailWith: error)
            return
        }

        guard let data = photo.fileDataRepresentation(), var image = UIImage(data: data) else {
            delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 4, userInfo: [NSLocalizedDescriptionKey: "拍摄失败，请重试。"]))
            return
        }

        image = image.fixedOrientation()

        guard let cgImage = image.cgImage else {
            delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 5, userInfo: [NSLocalizedDescriptionKey: "无法读取照片数据。"]))
            return
        }

        let normalizedRect = previewLayer.metadataOutputRectConverted(fromLayerRect: overlayRect)
        let cropRect = CGRect(
            x: normalizedRect.origin.x * CGFloat(cgImage.width),
            y: normalizedRect.origin.y * CGFloat(cgImage.height),
            width: normalizedRect.size.width * CGFloat(cgImage.width),
            height: normalizedRect.size.height * CGFloat(cgImage.height)
        ).integral

        let imageBounds = CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height)
        guard let croppedCG = cgImage.cropping(to: cropRect.intersection(imageBounds)) else {
            delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 6, userInfo: [NSLocalizedDescriptionKey: "无法裁剪照片。"]))
            return
        }

        var croppedImage = UIImage(cgImage: croppedCG, scale: image.scale, orientation: image.imageOrientation).fixedOrientation()
        if let corrected = perspectiveCorrectedImage(from: croppedImage) {
            croppedImage = corrected
        }

        let originalImageForSnapshot = croppedImage

        var processedState: InvoiceSnapshot.ProcessedState = .unknown

        if #available(iOS 15.0, *),
           let service = documentDewarpService,
           let dewarpResult = service.dewarp(image: croppedImage) {
            croppedImage = dewarpResult.0
            processedState = dewarpResult.1 ? .success : .failed
        } else {
            processedState = .failed
        }

        let processedRotated = croppedImage.rotated(to: currentOrientation)
        let originalRotated = originalImageForSnapshot.rotated(to: currentOrientation)

        guard let processedData = processedRotated.jpegData(compressionQuality: 0.95) else {
            delegate?.cameraViewController(self, didFailWith: NSError(domain: "Camera", code: 7, userInfo: [NSLocalizedDescriptionKey: "无法导出照片。"]))
            return
        }

        let originalData = originalRotated.jpegData(compressionQuality: 0.95)
        let result = DocumentCaptureResult(
            processedImageData: processedData,
            originalImageData: originalData,
            processedState: processedState
        )
        delegate?.cameraViewController(self, didCapture: result)
    }
}

private extension UIImage {
    func fixedOrientation() -> UIImage {
        guard imageOrientation != .up else { return self }
        UIGraphicsBeginImageContextWithOptions(size, false, scale)
        draw(in: CGRect(origin: .zero, size: size))
        let normalizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return normalizedImage ?? self
    }

    func rotated(by radians: CGFloat) -> UIImage {
        let angle = radians.truncatingRemainder(dividingBy: .pi * 2)
        let swapAxes = abs(angle).truncatingRemainder(dividingBy: .pi) == .pi / 2
        let newSize = swapAxes ? CGSize(width: size.height, height: size.width) : size
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { context in
            context.cgContext.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            context.cgContext.rotate(by: radians)
            draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
        }
    }

    func rotated(to orientation: UIInterfaceOrientation) -> UIImage {
        switch orientation {
        case .landscapeLeft:
            return rotated(by: .pi / 2)
        case .landscapeRight:
            return rotated(by: -.pi / 2)
        case .portraitUpsideDown:
            return rotated(by: .pi)
        default:
            return size.width >= size.height ? self : rotated(by: .pi / 2)
        }
    }
}

private extension CameraViewController {
    func perspectiveCorrectedImage(from image: UIImage) -> UIImage? {
        guard let ciImage = CIImage(image: image) else { return nil }

        let request = VNDetectRectanglesRequest()
        request.minimumConfidence = 0.6
        request.maximumObservations = 1
        request.minimumAspectRatio = 0.4
        request.maximumAspectRatio = 1.3
        request.minimumSize = 0.4

        let handler = VNImageRequestHandler(ciImage: ciImage, options: [:])
        do {
            try handler.perform([request])
            guard let observation = request.results?.first else { return image }
            return applyPerspective(to: ciImage, observation: observation) ?? image
        } catch {
            return image
        }
    }

    func applyPerspective(to image: CIImage, observation: VNRectangleObservation) -> UIImage? {
        let transform = CGAffineTransform(scaleX: image.extent.size.width, y: image.extent.size.height)
        let parameters: [String: Any] = [
            "inputTopLeft": CIVector(cgPoint: observation.topLeft.applying(transform)),
            "inputTopRight": CIVector(cgPoint: observation.topRight.applying(transform)),
            "inputBottomLeft": CIVector(cgPoint: observation.bottomLeft.applying(transform)),
            "inputBottomRight": CIVector(cgPoint: observation.bottomRight.applying(transform))
        ]

        let corrected = image
            .applyingFilter("CIPerspectiveCorrection", parameters: parameters)
            .applyingFilter("CIColorControls", parameters: [
                kCIInputSaturationKey: 1.05,
                kCIInputBrightnessKey: 0.02,
                kCIInputContrastKey: 1.08
            ])
            .applyingFilter("CISharpenLuminance", parameters: [kCIInputSharpnessKey: 0.2])

        guard let cgImage = ciContext.createCGImage(corrected, from: corrected.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}

private extension UIInterfaceOrientation {
    init?(deviceOrientation: UIDeviceOrientation) {
        switch deviceOrientation {
        case .landscapeLeft: self = .landscapeRight
        case .landscapeRight: self = .landscapeLeft
        case .portrait: self = .portrait
        case .portraitUpsideDown: self = .portraitUpsideDown
        default: return nil
        }
    }

    var deviceOrientation: UIDeviceOrientation {
        switch self {
        case .landscapeLeft: return .landscapeLeft
        case .landscapeRight: return .landscapeRight
        case .portrait: return .portrait
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .portrait
        }
    }

    var videoOrientation: AVCaptureVideoOrientation {
        switch self {
        case .landscapeLeft: return .landscapeLeft
        case .landscapeRight: return .landscapeRight
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .portrait
        }
    }
}
