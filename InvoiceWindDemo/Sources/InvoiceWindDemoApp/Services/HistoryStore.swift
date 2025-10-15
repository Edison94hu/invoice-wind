import Foundation
import SwiftUI

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var records: [InvoiceRecord] = []

    private let storageURL: URL
    private let imagesURL: URL
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        let baseURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.storageURL = baseURL.appendingPathComponent("invoice-history.json", conformingTo: .json)
        self.imagesURL = baseURL.appendingPathComponent("invoice-images", isDirectory: true)
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder.dateDecodingStrategy = .iso8601

        createImagesDirectoryIfNeeded()
        load()
    }

    func load() {
        guard fileManager.fileExists(atPath: storageURL.path) else {
            records = []
            return
        }
        do {
            let data = try Data(contentsOf: storageURL)
            let decoded = try decoder.decode([InvoiceRecord].self, from: data)
            records = decoded.sorted(by: { $0.createdAt > $1.createdAt })
        } catch {
            print("HistoryStore load error: \(error)")
            records = []
        }
    }

    @discardableResult
    func addRecord(from draft: InvoiceDraft, for user: UserSession) throws -> InvoiceRecord {
        var record = InvoiceRecord(userId: user.id, createdAt: Date(), fields: draft.fields, imageFilename: nil)
        if let imageData = draft.imageData, !imageData.isEmpty {
            record.imageFilename = try persistImageData(imageData, id: record.id)
        }
        records.insert(record, at: 0)
        try persist()
        return record
    }

    func delete(at offsets: IndexSet) {
        offsets.forEach { index in
            guard records.indices.contains(index) else { return }
            let record = records.remove(at: index)
            if let filename = record.imageFilename {
                let url = imagesURL.appendingPathComponent(filename)
                try? fileManager.removeItem(at: url)
            }
        }
        try? persist()
    }

    func deleteRecord(withId id: UUID) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        let record = records.remove(at: index)
        if let filename = record.imageFilename {
            let url = imagesURL.appendingPathComponent(filename)
            try? fileManager.removeItem(at: url)
        }
        try? persist()
    }

    func record(for id: InvoiceRecord.ID) -> InvoiceRecord? {
        records.first(where: { $0.id == id })
    }

    func imageData(for record: InvoiceRecord) -> Data? {
        guard let filename = record.imageFilename else { return nil }
        let url = imagesURL.appendingPathComponent(filename)
        return try? Data(contentsOf: url)
    }

    private func persist() throws {
        let data = try encoder.encode(records)
        try data.write(to: storageURL, options: [.atomic])
    }

    private func persistImageData(_ data: Data, id: UUID) throws -> String {
        let filename = "\(id.uuidString).jpg"
        let url = imagesURL.appendingPathComponent(filename)
        try data.write(to: url, options: [.atomic])
        return filename
    }

    private func createImagesDirectoryIfNeeded() {
        if !fileManager.fileExists(atPath: imagesURL.path) {
            try? fileManager.createDirectory(at: imagesURL, withIntermediateDirectories: true)
        }
    }

    func filteredRecords(query: String, startDate: Date?, endDate: Date?) -> [InvoiceRecord] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let calendar = Calendar.current
        let normalizedStart = startDate.map { calendar.startOfDay(for: $0) }
        let normalizedEnd = endDate.map {
            let start = calendar.startOfDay(for: $0)
            return calendar.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? start
        }

        return records.filter { record in
            let matchesQuery = trimmedQuery.isEmpty || record.matches(query: trimmedQuery)
            guard matchesQuery else { return false }

            if let normalizedStart {
                if record.filterDate < normalizedStart {
                    return false
                }
            }
            if let normalizedEnd {
                if record.filterDate > normalizedEnd {
                    return false
                }
            }

            return true
        }
    }
}
