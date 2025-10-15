import Foundation

struct DocumentCaptureResult: Identifiable, Equatable {
    let id = UUID()
    let processedImageData: Data
    let originalImageData: Data?
    let processedState: InvoiceSnapshot.ProcessedState
}
