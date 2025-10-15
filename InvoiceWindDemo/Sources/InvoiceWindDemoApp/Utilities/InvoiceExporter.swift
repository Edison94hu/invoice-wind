import Foundation

struct InvoiceExporter {
    enum Format {
        case csv
        case bundle
    }

    struct ExportResult {
        let items: [URL]
        private let cleanupHandler: () -> Void

        init(items: [URL], cleanupHandler: @escaping () -> Void) {
            self.items = items
            self.cleanupHandler = cleanupHandler
        }

        func cleanup() {
            cleanupHandler()
        }
    }

    private let fileManager = FileManager.default

    func export(_ record: InvoiceRecord, imageData: Data?, format: Format) throws -> ExportResult {
        switch format {
        case .csv:
            return try exportCSV(record)
        case .bundle:
            return try exportBundle(record, imageData: imageData)
        }
    }

    private func exportCSV(_ record: InvoiceRecord) throws -> ExportResult {
        let rows: [[String]] = [
            ["发票代码", record.fields.invoiceCode],
            ["发票号码", record.fields.invoiceNumber],
            ["开票日期", record.fields.invoiceDate],
            ["购买方抬头", record.fields.purchaserName],
            ["购买方税号", record.fields.purchaserTaxNumber],
            ["销售方名称", record.fields.sellerName],
            ["销售方税号", record.fields.sellerTaxNumber],
            ["价税合计", record.fields.totalAmount],
            ["税额", record.fields.taxAmount],
            ["不含税金额", record.fields.amountExclTax],
            ["校验码", record.fields.checkCode],
            ["备注", record.fields.notes]
        ]

        let csvLines = (["字段,内容"] + rows.map { $0.joined(separator: ",") }).joined(separator: "\n")
        let url = temporaryDirectory().appendingPathComponent("invoice-\(record.id).csv")
        try csvLines.write(to: url, atomically: true, encoding: .utf8)

        return ExportResult(items: [url]) {
            try? fileManager.removeItem(at: url)
        }
    }

    private func exportBundle(_ record: InvoiceRecord, imageData: Data?) throws -> ExportResult {
        let workingDirectory = temporaryDirectory().appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: workingDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workingDirectory) }

        let jsonURL = workingDirectory.appendingPathComponent("invoice.json")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        let payload = ExportPayload(record: record)
        let jsonData = try encoder.encode(payload)
        try jsonData.write(to: jsonURL)

        var attachmentURLs = [jsonURL]
        if let imageData {
            let imageURL = workingDirectory.appendingPathComponent("invoice.jpg")
            try imageData.write(to: imageURL, options: [.atomic])
            attachmentURLs.append(imageURL)
        }

        let exportDirectory = temporaryDirectory().appendingPathComponent("invoice-\(record.id)", isDirectory: true)
        if fileManager.fileExists(atPath: exportDirectory.path) {
            try fileManager.removeItem(at: exportDirectory)
        }
        try fileManager.createDirectory(at: exportDirectory, withIntermediateDirectories: true)

        var exportedURLs: [URL] = []
        for sourceURL in attachmentURLs {
            let destinationURL = exportDirectory.appendingPathComponent(sourceURL.lastPathComponent)
            try fileManager.copyItem(at: sourceURL, to: destinationURL)
            exportedURLs.append(destinationURL)
        }

        return ExportResult(items: exportedURLs) {
            try? fileManager.removeItem(at: exportDirectory)
        }
    }

    private func temporaryDirectory() -> URL {
        fileManager.temporaryDirectory
    }
}

private struct ExportPayload: Codable {
    let record: InvoiceRecord
}
