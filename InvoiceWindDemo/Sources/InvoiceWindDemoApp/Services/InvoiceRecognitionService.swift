import Foundation
import SwiftUI

protocol InvoiceRecognitionService {
    func recognizeInvoice(from imageData: Data) async throws -> InvoiceFields
}

enum InvoiceRecognitionError: LocalizedError {
    case emptyImage
    case failed

    var errorDescription: String? {
        switch self {
        case .emptyImage:
            return "无法读取图像，请重新拍摄或选择文件。"
        case .failed:
            return "识别失败，请稍后再试。"
        }
    }
}

/// Demo recognizer that synthesizes invoice data to mimic a backend OCR call.
final class DemoInvoiceRecognitionService: InvoiceRecognitionService {
    private let samplePurchasers = [
        "上海优尼科技有限公司",
        "北京环宇信息服务有限公司",
        "深圳启程智能设备股份有限公司",
        "杭州蜂巢数据科技有限公司"
    ]

    func recognizeInvoice(from imageData: Data) async throws -> InvoiceFields {
        guard !imageData.isEmpty else {
            throw InvoiceRecognitionError.emptyImage
        }

        try await Task.sleep(nanoseconds: 1_200_000_000)

        guard Bool.random() || Bool.random() else {
            throw InvoiceRecognitionError.failed
        }

        let purchaser = samplePurchasers.randomElement() ?? "未命名公司"
        let date = DateFormatter.invoiceDate.string(from: .now.addingTimeInterval(Double.random(in: -120...0) * 86_400))
        let total = Double.random(in: 120...1688).rounded(to: 2)
        let tax = (total * 0.13).rounded(to: 2)
        let amountExcl = (total - tax).rounded(to: 2)

        return InvoiceFields(
            invoiceCode: randomDigits(count: 10),
            invoiceNumber: randomDigits(count: 8),
            invoiceDate: date,
            purchaserName: purchaser,
            purchaserTaxNumber: randomDigits(count: 15),
            sellerName: "广州智行软件有限公司",
            sellerTaxNumber: randomDigits(count: 15),
            totalAmount: String(format: "%.2f", total),
            taxAmount: String(format: "%.2f", tax),
            amountExclTax: String(format: "%.2f", amountExcl),
            checkCode: randomDigits(count: 20),
            notes: "识别自演示环境，仅供测试。"
        )
    }

    private func randomDigits(count: Int) -> String {
        (0..<count).map { _ in String(Int.random(in: 0...9)) }.joined()
    }
}

private extension Double {
    func rounded(to places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }
}

private extension DateFormatter {
    static let invoiceDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter
    }()
}
