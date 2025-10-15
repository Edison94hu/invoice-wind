#if canImport(VisionKit)
import SwiftUI
import VisionKit

@available(iOS 13.0, *)
struct DocumentScannerView: UIViewControllerRepresentable {
    @Binding var captureResult: DocumentCaptureResult?
    @Environment(\.dismiss) private var dismiss

    static var isAvailable: Bool {
        VNDocumentCameraViewController.isSupported
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let parent: DocumentScannerView

        init(parent: DocumentScannerView) {
            self.parent = parent
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.captureResult = nil
            parent.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.captureResult = nil
            parent.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            guard scan.pageCount > 0 else {
                parent.captureResult = nil
                parent.dismiss()
                return
            }

            let firstPage = scan.imageOfPage(at: 0)
            guard let processedData = firstPage.jpegData(compressionQuality: 0.95) else {
                parent.captureResult = nil
                parent.dismiss()
                return
            }

            let result = DocumentCaptureResult(
                processedImageData: processedData,
                originalImageData: nil,
                processedState: .success
            )
            parent.captureResult = result
            parent.dismiss()
        }
    }
}
#endif
