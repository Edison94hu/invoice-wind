import Foundation
import UIKit

/// 通过 n8n Webhook 调用真实 OCR 工作流的识别服务。
final class N8nInvoiceRecognitionService: InvoiceRecognitionService {
    struct Configuration {
        let endpoint: URL
        let timeout: TimeInterval
        let apiKey: String?
        let defaultFilename: String
        let metadataSource: String
        let urlSession: URLSession

        init(
            endpoint: URL = URL(string: "https://n8n.eds-data.com/webhook/invoice-ocr")!,
            timeout: TimeInterval = 60,
            apiKey: String? = nil,
            defaultFilename: String = "invoice.jpg",
            metadataSource: String = "ios-app",
            urlSession: URLSession = .shared
        ) {
            self.endpoint = endpoint
            self.timeout = timeout
            self.apiKey = apiKey
            self.defaultFilename = defaultFilename
            self.metadataSource = metadataSource
            self.urlSession = urlSession
        }
    }

    private let configuration: Configuration
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let iso8601Formatter: ISO8601DateFormatter

    init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        self.encoder = JSONEncoder()
        self.encoder.keyEncodingStrategy = .convertToSnakeCase

        self.decoder = JSONDecoder()
        self.decoder.keyDecodingStrategy = .convertFromSnakeCase

        self.iso8601Formatter = ISO8601DateFormatter()
        self.iso8601Formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    }

    func recognizeInvoice(from imageData: Data) async throws -> InvoiceFields {
        guard !imageData.isEmpty else {
            throw InvoiceRecognitionError.emptyImage
        }

        let payload = try buildPayload(from: imageData)
        var request = URLRequest(url: configuration.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = configuration.timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(payload)

        let (data, response) = try await configuration.urlSession.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ServiceError.invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let serverMessage = try? decoder.decode(ErrorEnvelope.self, from: data)
            throw ServiceError.server(statusCode: httpResponse.statusCode, message: serverMessage?.message)
        }

        let envelope = try decoder.decode(ResponseEnvelope.self, from: data)
        guard envelope.success, let payloadData = envelope.data else {
            throw ServiceError.recognitionFailed(message: envelope.message ?? "识别失败，请稍后再试。")
        }

        return payloadData.toInvoiceFields()
    }
}

// MARK: - Networking models

private extension N8nInvoiceRecognitionService {
    struct RequestPayload: Encodable {
        let apiKey: String?
        let imageBase64: String
        let mimeType: String
        let filename: String
        let metadata: Metadata
    }

    struct Metadata: Encodable {
        let source: String
        let timestamp: String
        let appVersion: String
        let device: String
        let osVersion: String
    }

    struct ResponseEnvelope: Decodable {
        let success: Bool
        let data: ResponseData?
        let message: String?
        let metadata: ResponseMetadata?
    }

    struct ResponseData: Decodable {
        let invoiceCode: String?
        let invoiceNumber: String?
        let invoiceDate: String?
        let purchaserName: String?
        let purchaserTaxNumber: String?
        let sellerName: String?
        let sellerTaxNumber: String?
        let totalAmount: String?
        let taxAmount: String?
        let amountExclTax: String?
        let checkCode: String?
        let notes: String?

        func toInvoiceFields() -> InvoiceFields {
            InvoiceFields(
                invoiceCode: invoiceCode ?? "",
                invoiceNumber: invoiceNumber ?? "",
                invoiceDate: invoiceDate ?? "",
                purchaserName: purchaserName ?? "",
                purchaserTaxNumber: purchaserTaxNumber ?? "",
                sellerName: sellerName ?? "",
                sellerTaxNumber: sellerTaxNumber ?? "",
                totalAmount: totalAmount ?? "",
                taxAmount: taxAmount ?? "",
                amountExclTax: amountExclTax ?? "",
                checkCode: checkCode ?? "",
                notes: notes ?? ""
            )
        }
    }

    struct ResponseMetadata: Decodable {
        let dataQuality: String?
        let missingFields: [String]?
    }

    struct ErrorEnvelope: Decodable {
        let success: Bool
        let message: String?
        let code: String?
    }
}

// MARK: - Helpers

private extension N8nInvoiceRecognitionService {
    func buildPayload(from imageData: Data) throws -> RequestPayload {
        let base64 = imageData.base64EncodedString()
        let mimeType = detectMimeType(for: imageData)
        let filename = suggestedFilename(for: mimeType)

        let metadata = Metadata(
            source: configuration.metadataSource,
            timestamp: iso8601Formatter.string(from: Date()),
            appVersion: Bundle.main.shortVersionString ?? "unknown",
            device: UIDevice.current.model,
            osVersion: UIDevice.current.systemVersion
        )

        return RequestPayload(
            apiKey: configuration.apiKey,
            imageBase64: base64,
            mimeType: mimeType,
            filename: filename,
            metadata: metadata
        )
    }

    func detectMimeType(for data: Data) -> String {
        if data.hasPrefix([0xFF, 0xD8, 0xFF]) {
            return "image/jpeg"
        }
        if data.hasPrefix([0x89, 0x50, 0x4E, 0x47]) {
            return "image/png"
        }
        if data.hasPrefix([0x25, 0x50, 0x44, 0x46]) {
            return "application/pdf"
        }
        return "application/octet-stream"
    }

    func suggestedFilename(for mimeType: String) -> String {
        if configuration.defaultFilename.isEmpty {
            switch mimeType {
            case "image/png":
                return "invoice.png"
            case "application/pdf":
                return "invoice.pdf"
            default:
                return "invoice.jpg"
            }
        }
        return configuration.defaultFilename
    }
}

// MARK: - Error handling

private extension N8nInvoiceRecognitionService {
    enum ServiceError: LocalizedError {
        case invalidResponse
        case server(statusCode: Int, message: String?)
        case recognitionFailed(message: String)

        var errorDescription: String? {
            switch self {
            case .invalidResponse:
                return "服务器返回了无效响应。"
            case .server(_, let message):
                return message ?? "服务暂时不可用，请稍后再试。"
            case .recognitionFailed(let message):
                return message
            }
        }
    }
}

// MARK: - Convenience helpers

private extension Data {
    func hasPrefix(_ bytes: [UInt8]) -> Bool {
        guard count >= bytes.count else { return false }
        return zip(self, bytes).allSatisfy { $0 == $1 }
    }
}

private extension Bundle {
    var shortVersionString: String? {
        infoDictionary?["CFBundleShortVersionString"] as? String
    }
}
