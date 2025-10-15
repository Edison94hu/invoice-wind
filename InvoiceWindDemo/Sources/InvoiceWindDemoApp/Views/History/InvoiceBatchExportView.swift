import SwiftUI

struct InvoiceBatchExportView: View {
    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore
    @EnvironmentObject private var appState: AppState

    @Environment(\.dismiss) private var dismiss

    @State private var selectedIds: Set<UUID> = []
    @State private var isExporting = false
    @State private var exportProgress: Double = 0
    @State private var exportMessage: String = ""
    @State private var exportURL: URL?
    @State private var showShareSheet = false
    @State private var exportError: String?
    @State private var activeExporter: InvoiceBatchPDFExporter?

    private var records: [InvoiceRecord] {
        historyStore.records
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if records.isEmpty {
                emptyState
            } else {
                listView
            }
        }
        .background(InvoiceColors.background.ignoresSafeArea())
        .navigationTitle("导出发票 PDF")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShareSheet, onDismiss: { exportURL = nil }) {
            if let url = exportURL {
                ShareSheet(activityItems: [url])
            }
        }
        .alert("导出失败", isPresented: Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )) {
            Button("好的", role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
    }

    private var toolbar: some View {
        VStack(spacing: InvoiceSpacing.sm) {
            HStack {
                Button("取消") { dismiss() }
                    .font(.system(size: 16))
                    .foregroundColor(InvoiceColors.secondaryText)

                Spacer()

                Button(action: exportSelected) {
                    if isExporting {
                        ProgressView()
                            .progressViewStyle(.circular)
                    } else {
                        Text("导出")
                            .font(.system(size: 16, weight: .semibold))
                    }
                }
                .disabled(selectedIds.isEmpty || isExporting)
                .buttonStyle(.plain)
                .padding(.horizontal, InvoiceSpacing.sm)
                .padding(.vertical, InvoiceSpacing.xs)
                .background(selectedIds.isEmpty || isExporting ? Color.gray.opacity(0.15) : Color.black)
                .foregroundColor(selectedIds.isEmpty || isExporting ? .gray : .white)
                .cornerRadius(8)
            }
            .padding(.horizontal, InvoiceSpacing.md)
            .padding(.top, InvoiceSpacing.sm)

            if !exportMessage.isEmpty {
                VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                    Text(exportMessage)
                        .font(.system(size: 13))
                        .foregroundColor(InvoiceColors.secondaryText)
                    if isExporting {
                        ProgressView(value: exportProgress)
                            .progressViewStyle(.linear)
                    }
                }
                .padding(.horizontal, InvoiceSpacing.md)
                .padding(.bottom, InvoiceSpacing.sm)
            }
        }
        .background(.ultraThinMaterial)
    }

    private var listView: some View {
        List(selection: Binding(
            get: { selectedIds },
            set: { selectedIds = $0 }
        )) {
            ForEach(records) { record in
                HStack(spacing: InvoiceSpacing.sm) {
                    Image(systemName: selectedIds.contains(record.id) ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(selectedIds.contains(record.id) ? .black : InvoiceColors.secondaryText)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.displayTitle)
                            .font(.system(size: 16, weight: .semibold))
                        Text(record.displaySubtitle)
                            .font(.system(size: 13))
                            .foregroundColor(InvoiceColors.secondaryText)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    toggleSelection(record.id)
                }
            }
        }
        .environment(\.editMode, .constant(.active))
        .listStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: InvoiceSpacing.md) {
            Image(systemName: "tray")
                .font(.system(size: 48))
                .foregroundColor(InvoiceColors.secondaryText)
            Text("当前没有发票记录")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("识别完成后即可从这里批量导出 PDF。")
                .font(.system(size: 14))
                .foregroundColor(InvoiceColors.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func toggleSelection(_ id: UUID) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
    }

    private func exportSelected() {
        guard !selectedIds.isEmpty else { return }
        isExporting = true
        exportMessage = "正在生成 PDF..."
        exportProgress = 0

        let selectedRecords = records.filter { selectedIds.contains($0.id) }
        let items: [InvoiceBatchPDFExporter.Item] = selectedRecords.map { record in
            let processedData = historyStore.imageData(for: record)
            let snapshot = snapshotStore.snapshot(for: record.id)
            let originalData = snapshot.flatMap { snapshotStore.imageData(for: $0, kind: .original) }
            return .init(record: record, processedImageData: processedData, originalImageData: originalData, snapshot: snapshot)
        }

        let exporter = InvoiceBatchPDFExporter(items: items) { event in
            DispatchQueue.main.async {
                switch event {
                case .started:
                    exportMessage = "正在生成 PDF..."
                case .rendering(let progress):
                    exportMessage = "正在渲染第 \(Int(progress * 100))% 页"
                    exportProgress = progress
                case .finished(let url):
                    exportMessage = "生成完成"
                    exportURL = url
                    isExporting = false
                }
            }
        }

        activeExporter = exporter
        exporter.export { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let url):
                    exportURL = url
                    showShareSheet = true
                case .failure(let error):
                    exportError = error.localizedDescription
                }
                isExporting = false
                activeExporter = nil
            }
        }
    }
}
