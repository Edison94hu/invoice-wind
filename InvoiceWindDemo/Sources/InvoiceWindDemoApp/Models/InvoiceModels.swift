import Foundation

/// Core fields extracted from an invoice OCR response.
struct InvoiceFields: Codable, Hashable {
    var invoiceCode: String
    var invoiceNumber: String
    var invoiceDate: String
    var purchaserName: String
    var purchaserTaxNumber: String
    var sellerName: String
    var sellerTaxNumber: String
    var totalAmount: String
    var taxAmount: String
    var amountExclTax: String
    var checkCode: String
    var notes: String

    static let empty = InvoiceFields(
        invoiceCode: "",
        invoiceNumber: "",
        invoiceDate: "",
        purchaserName: "",
        purchaserTaxNumber: "",
        sellerName: "",
        sellerTaxNumber: "",
        totalAmount: "",
        taxAmount: "",
        amountExclTax: "",
        checkCode: "",
        notes: ""
    )
}

/// A temporary invoice draft prior to being persisted in the history store.
struct InvoiceDraft: Identifiable, Equatable {
    enum Source: String, Codable {
        case camera
        case upload
    }

    let id: UUID
    var fields: InvoiceFields
    let createdAt: Date
    let source: Source
    var imageData: Data?
    var originalImageData: Data?
    var processedState: InvoiceSnapshot.ProcessedState?

    init(
        id: UUID = UUID(),
        fields: InvoiceFields,
        createdAt: Date = .now,
        source: Source,
        imageData: Data?,
        originalImageData: Data? = nil,
        processedState: InvoiceSnapshot.ProcessedState? = nil
    ) {
        self.id = id
        self.fields = fields
        self.createdAt = createdAt
        self.source = source
        self.imageData = imageData
        self.originalImageData = originalImageData
        self.processedState = processedState
    }
}

/// Persisted invoice record that appears in history screens.
struct InvoiceRecord: Identifiable, Codable, Hashable {
    let id: UUID
    let userId: String
    var createdAt: Date
    var fields: InvoiceFields
    var imageFilename: String?

    init(id: UUID = UUID(), userId: String, createdAt: Date = .now, fields: InvoiceFields, imageFilename: String?) {
        self.id = id
        self.userId = userId
        self.createdAt = createdAt
        self.fields = fields
        self.imageFilename = imageFilename
    }
}

extension InvoiceRecord {
    /// User-friendly title used in list rows.
    var displayTitle: String {
        if !fields.purchaserName.isEmpty {
            return fields.purchaserName
        }
        if !fields.invoiceNumber.isEmpty {
            return "发票编号 \(fields.invoiceNumber)"
        }
        return "未命名发票"
    }

    /// User-friendly subtitle describing invoice date and total.
    var displaySubtitle: String {
        let date = fields.invoiceDate.isEmpty ? "日期未知" : fields.invoiceDate
        let amount = fields.totalAmount.isEmpty ? "金额未知" : "¥\(fields.totalAmount)"
        return "\(date) · \(amount)"
    }

    var normalizedInvoiceDate: Date? {
        InvoiceRecordDateFormatter.shared.date(from: fields.invoiceDate)
    }

    var filterDate: Date {
        normalizedInvoiceDate ?? createdAt
    }

    func matches(query: String) -> Bool {
        let candidates = [
            displayTitle,
            fields.invoiceNumber,
            fields.invoiceCode,
            fields.purchaserName,
            fields.sellerName,
            fields.notes,
            fields.totalAmount,
            fields.taxAmount,
            fields.amountExclTax
        ]
        return candidates
            .map { $0.lowercased() }
            .contains(where: { $0.contains(query) })
    }
}

private enum InvoiceRecordDateFormatter {
    static let shared: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()
}
