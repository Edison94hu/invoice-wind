import Foundation
import SwiftUI
import UIKit

struct InvoiceSnapshot: Identifiable, Codable, Hashable {
    enum ImageKind {
        case original
        case processed
    }

    enum ProcessedState: String, Codable {
        case unknown
        case success
        case failed
    }

    enum CodingKeys: String, CodingKey {
        case id
        case createdAt
        case source
        case processedImageFilename
        case originalImageFilename
        case recordId
        case processedState
    }

    let id: UUID
    let createdAt: Date
    let source: InvoiceDraft.Source
    var processedImageFilename: String?
    var originalImageFilename: String?
    var recordId: UUID?
    var processedState: ProcessedState

    init(
        id: UUID,
        createdAt: Date,
        source: InvoiceDraft.Source,
        processedImageFilename: String?,
        originalImageFilename: String?,
        recordId: UUID?,
        processedState: ProcessedState = .unknown
    ) {
        self.id = id
        self.createdAt = createdAt
        self.source = source
        self.processedImageFilename = processedImageFilename
        self.originalImageFilename = originalImageFilename
        self.recordId = recordId
        self.processedState = processedState
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        source = try container.decode(InvoiceDraft.Source.self, forKey: .source)
        processedImageFilename = try container.decodeIfPresent(String.self, forKey: .processedImageFilename)
        originalImageFilename = try container.decodeIfPresent(String.self, forKey: .originalImageFilename)
        recordId = try container.decodeIfPresent(UUID.self, forKey: .recordId)
        processedState = try container.decodeIfPresent(ProcessedState.self, forKey: .processedState) ?? .unknown
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(source, forKey: .source)
        try container.encode(processedImageFilename, forKey: .processedImageFilename)
        try container.encode(originalImageFilename, forKey: .originalImageFilename)
        try container.encode(recordId, forKey: .recordId)
        try container.encode(processedState, forKey: .processedState)
    }

    var hasProcessedImage: Bool {
        processedImageFilename != nil
    }

    var hasOriginalImage: Bool {
        originalImageFilename != nil
    }
}

@MainActor
final class InvoiceSnapshotStore: ObservableObject {
    @Published private(set) var snapshots: [InvoiceSnapshot] = []

    private let storageURL: URL
    private let originalsURL: URL
    private let processedURL: URL
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let baseURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.storageURL = baseURL.appendingPathComponent("invoice-snapshots.json", conformingTo: .json)

        let galleryURL = baseURL.appendingPathComponent("invoice-gallery", isDirectory: true)
        self.originalsURL = galleryURL.appendingPathComponent("originals", isDirectory: true)
        self.processedURL = galleryURL.appendingPathComponent("processed", isDirectory: true)

        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder.dateDecodingStrategy = .iso8601

        createDirectoriesIfNeeded()
        load()
    }

    func addSnapshot(from draft: InvoiceDraft, record: InvoiceRecord) throws {
        var snapshot = InvoiceSnapshot(
            id: record.id,
            createdAt: record.createdAt,
            source: draft.source,
            processedImageFilename: nil,
            originalImageFilename: nil,
            recordId: record.id,
            processedState: draft.processedState ?? .unknown
        )

        if (draft.processedState ?? .unknown) == .success,
           let processedData = draft.imageData,
           !processedData.isEmpty {
            snapshot.processedImageFilename = try persistImageData(
                processedData,
                in: processedURL,
                fileName: "\(snapshot.id.uuidString)-processed.jpg"
            )
        }

        if let originalData = draft.originalImageData, !originalData.isEmpty {
            snapshot.originalImageFilename = try persistImageData(
                originalData,
                in: originalsURL,
                fileName: "\(snapshot.id.uuidString)-original.jpg"
            )
        }

        snapshots.insert(snapshot, at: 0)
        try persist()
    }

    func imageData(for snapshot: InvoiceSnapshot, kind: InvoiceSnapshot.ImageKind) -> Data? {
        switch kind {
        case .processed:
            guard let filename = snapshot.processedImageFilename else { return nil }
            let url = processedURL.appendingPathComponent(filename)
            return try? Data(contentsOf: url)
        case .original:
            guard let filename = snapshot.originalImageFilename else { return nil }
            let url = originalsURL.appendingPathComponent(filename)
            return try? Data(contentsOf: url)
        }
    }

    func image(for snapshot: InvoiceSnapshot, kind: InvoiceSnapshot.ImageKind) -> UIImage? {
        guard let data = imageData(for: snapshot, kind: kind) else { return nil }
        return UIImage(data: data)
    }

    func deleteSnapshot(_ snapshot: InvoiceSnapshot) {
        snapshots.removeAll { $0.id == snapshot.id }

        if let filename = snapshot.processedImageFilename {
            let url = processedURL.appendingPathComponent(filename)
            try? fileManager.removeItem(at: url)
        }
        if let filename = snapshot.originalImageFilename {
            let url = originalsURL.appendingPathComponent(filename)
            try? fileManager.removeItem(at: url)
        }

        try? persist()
    }

    func deleteSnapshot(forRecordId recordId: UUID) {
        guard let snapshot = snapshots.first(where: { $0.recordId == recordId }) else { return }
        deleteSnapshot(snapshot)
    }

    func snapshot(for recordId: UUID) -> InvoiceSnapshot? {
        snapshots.first { $0.recordId == recordId }
    }

    func deleteSnapshots(at offsets: IndexSet) {
        offsets.forEach { index in
            guard snapshots.indices.contains(index) else { return }
            let snapshot = snapshots[index]
            deleteSnapshot(snapshot)
        }
    }

    private func load() {
        guard fileManager.fileExists(atPath: storageURL.path) else {
            snapshots = []
            return
        }

        do {
            let data = try Data(contentsOf: storageURL)
            let decoded = try decoder.decode([InvoiceSnapshot].self, from: data)
            snapshots = decoded.sorted(by: { $0.createdAt > $1.createdAt })
        } catch {
            print("InvoiceSnapshotStore load error: \(error)")
            snapshots = []
        }
    }

    private func persist() throws {
        let data = try encoder.encode(snapshots)
        try data.write(to: storageURL, options: [.atomic])
    }

    private func persistImageData(_ data: Data, in directory: URL, fileName: String) throws -> String {
        let url = directory.appendingPathComponent(fileName)
        try data.write(to: url, options: [.atomic])
        return fileName
    }

    private func createDirectoriesIfNeeded() {
        if !fileManager.fileExists(atPath: originalsURL.path) {
            try? fileManager.createDirectory(at: originalsURL, withIntermediateDirectories: true)
        }
        if !fileManager.fileExists(atPath: processedURL.path) {
            try? fileManager.createDirectory(at: processedURL, withIntermediateDirectories: true)
        }
    }
}
