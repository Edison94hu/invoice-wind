import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum DocumentPickerError: LocalizedError {
    case cancelled
    case failedToAccess
    case invalidData

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return nil
        case .failedToAccess:
            return "无法访问所选文件，请重试。"
        case .invalidData:
            return "无法读取所选文件内容。"
        }
    }
}

struct DocumentPicker: UIViewControllerRepresentable {
    struct Selection {
        let data: Data
        let url: URL?
        let type: UTType
    }

    let contentTypes: [UTType]
    let completion: (Swift.Result<Selection, Error>) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let controller = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        controller.delegate = context.coordinator
        controller.allowsMultipleSelection = false
        return controller
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentPicker

        init(parent: DocumentPicker) {
            self.parent = parent
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.completion(.failure(DocumentPickerError.cancelled))
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else {
                parent.completion(.failure(DocumentPickerError.invalidData))
                return
            }

            let shouldStop = url.startAccessingSecurityScopedResource()
            defer {
                if shouldStop {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let data = try Data(contentsOf: url)
                let type: UTType
                if let resourceType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType {
                    type = resourceType
                } else if let inferred = UTType(filenameExtension: url.pathExtension) {
                    type = inferred
                } else {
                    type = .data
                }

                parent.completion(.success(Selection(data: data, url: url, type: type)))
            } catch {
                parent.completion(.failure(DocumentPickerError.invalidData))
            }
        }
    }
}
