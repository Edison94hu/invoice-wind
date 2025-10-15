import SwiftUI

struct InvoiceTableView: View {
    enum Column: CaseIterable {
        case date
        case number
        case purchaser
        case seller
        case amount
        case tax
        case amountExcl
        case status

        var title: String {
            switch self {
            case .date: return "开票日期"
            case .number: return "发票号码"
            case .purchaser: return "购买方"
            case .seller: return "销售方"
            case .amount: return "价税合计"
            case .tax: return "税额"
            case .amountExcl: return "不含税金额"
            case .status: return "状态"
            }
        }

        var width: CGFloat {
            switch self {
            case .date: return 120
            case .number: return 150
            case .purchaser, .seller: return 200
            case .amount, .tax, .amountExcl: return 120
            case .status: return 120
            }
        }

        var alignment: Alignment {
            switch self {
            case .amount, .tax, .amountExcl:
                return .trailing
            default:
                return .leading
            }
        }
    }

    enum SortKey {
        case date
        case number
        case purchaser
        case seller
        case amount
        case tax
        case amountExcl
        case status
    }

    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore
    @EnvironmentObject private var appState: AppState
    @State private var sortKey: SortKey = .date
    @State private var sortAscending: Bool = false
    @State private var selectedRecord: InvoiceRecord?
    @State private var editingDraft: InvoiceDraft?
    @State private var recordPendingDeletion: InvoiceRecord?
    @State private var showBatchExport = false
    @AppStorage("invoiceTableHintSeen") private var hintSeen: Bool = false
    @State private var showHintOverlay: Bool = false

    private let columns = Column.allCases
    private var totalWidth: CGFloat {
        columns.reduce(0) { $0 + $1.width }
    }

    private var sortedRecords: [InvoiceRecord] {
        historyStore.records.sorted { lhs, rhs in
            let comparison: ComparisonResult
            switch sortKey {
            case .date:
                comparison = lhs.filterDate.compare(rhs.filterDate)
            case .number:
                comparison = lhs.fields.invoiceNumber.localizedCompare(rhs.fields.invoiceNumber)
            case .purchaser:
                comparison = lhs.fields.purchaserName.localizedCompare(rhs.fields.purchaserName)
            case .seller:
                comparison = lhs.fields.sellerName.localizedCompare(rhs.fields.sellerName)
            case .amount:
                let lhsValue = Double(lhs.fields.totalAmount) ?? 0
                let rhsValue = Double(rhs.fields.totalAmount) ?? 0
                comparison = compare(lhsValue, rhsValue)
            case .tax:
                let lhsValue = Double(lhs.fields.taxAmount) ?? 0
                let rhsValue = Double(rhs.fields.taxAmount) ?? 0
                comparison = compare(lhsValue, rhsValue)
            case .amountExcl:
                let lhsValue = Double(lhs.fields.amountExclTax) ?? 0
                let rhsValue = Double(rhs.fields.amountExclTax) ?? 0
                comparison = compare(lhsValue, rhsValue)
            case .status:
                comparison = status(for: lhs).rawValue.localizedCompare(status(for: rhs).rawValue)
            }
            return sortAscending ? (comparison != .orderedDescending) : (comparison == .orderedDescending)
        }
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView(.vertical, showsIndicators: false) {
                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(spacing: 0) {
                        headerRow
                        Divider()
                        ForEach(Array(sortedRecords.enumerated()), id: \.element.id) { index, record in
                            row(for: record, index: index)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    selectedRecord = record
                                }
                            Divider()
                        }
                    }
                    .frame(minWidth: totalWidth + InvoiceSpacing.sm * 2 * CGFloat(columns.count), alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                            .fill(InvoiceColors.surface.opacity(0.9))
                    )
                }
                .padding(.horizontal, InvoiceSpacing.md)
                .padding(.vertical, InvoiceSpacing.lg)
            }
            .background(InvoiceColors.background.ignoresSafeArea())

            if showHintOverlay {
                hintBubble
            }
        }
        .navigationTitle("发票总览")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedRecord) { record in
            NavigationStack {
                HistoryDetailView(record: record)
            }
            .environmentObject(historyStore)
        }
        .sheet(item: $editingDraft) { draft in
            NavigationStack {
                RecognitionResultView(draft: draft)
            }
            .environmentObject(appState)
            .environmentObject(historyStore)
            .environmentObject(snapshotStore)
            .onAppear {
                appState.setCurrentDraft(draft)
            }
        }
        .sheet(isPresented: $showBatchExport) {
            NavigationStack {
                InvoiceBatchExportView()
            }
            .environmentObject(historyStore)
            .environmentObject(snapshotStore)
            .environmentObject(appState)
        }
        .confirmationDialog("确定删除这条发票记录吗？", isPresented: Binding(
            get: { recordPendingDeletion != nil },
            set: { if !$0 { recordPendingDeletion = nil } }
        ), actions: {
            Button("删除", role: .destructive) {
                if let record = recordPendingDeletion {
                    deleteRecord(record)
                }
                recordPendingDeletion = nil
            }
            Button("取消", role: .cancel) {
                recordPendingDeletion = nil
            }
        })
        .onAppear {
            if !hintSeen {
                showHintOverlay = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    withAnimation(.easeOut(duration: 0.3)) {
                        showHintOverlay = false
                        hintSeen = true
                    }
                }
            }
        }
        .overlay {
            if sortedRecords.isEmpty {
                emptyState
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showBatchExport = true
                } label: {
                    Label("批量导出", systemImage: "square.and.arrow.down.on.square")
                        .labelStyle(.iconOnly)
                }
                .disabled(sortedRecords.isEmpty)
            }
        }
    }

    private var headerRow: some View {
        HStack(spacing: 0) {
            ForEach(columns, id: \.self) { column in
                Button {
                    toggleSort(for: column)
                } label: {
                    HStack(spacing: InvoiceSpacing.xs) {
                        Text(column.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(InvoiceColors.primary)
                        if sortKey == sortKey(for: column) {
                            Image(systemName: sortAscending ? "arrow.up" : "arrow.down")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(InvoiceColors.secondaryText)
                        }
                    }
                    .frame(width: column.width, alignment: column.alignment)
                    .padding(.vertical, InvoiceSpacing.sm)
                    .padding(.horizontal, InvoiceSpacing.sm)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func row(for record: InvoiceRecord, index: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(columns, id: \.self) { column in
                cellContent(for: column, record: record)
                    .frame(width: column.width, alignment: column.alignment)
                    .padding(.horizontal, InvoiceSpacing.sm)
                    .padding(.vertical, InvoiceSpacing.sm)
            }
        }
        .background(
            index.isMultiple(of: 2)
                ? InvoiceColors.surface.opacity(0.55)
                : InvoiceColors.background.opacity(0.2)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            selectedRecord = record
        }
        .contextMenu {
            Button("查看详情") {
                selectedRecord = record
            }

            Button("编辑") {
                startEditing(record)
            }

            Button(role: .destructive) {
                recordPendingDeletion = record
            } label: {
                Text("删除")
            }
        }
    }

    @ViewBuilder
    private func cellContent(for column: Column, record: InvoiceRecord) -> some View {
        switch column {
        case .date:
            Text(record.fields.invoiceDate.isEmpty ? "—" : record.fields.invoiceDate)
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.primary)
        case .number:
            Text(record.fields.invoiceNumber.isEmpty ? "—" : record.fields.invoiceNumber)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
        case .purchaser:
            Text(record.fields.purchaserName.isEmpty ? "—" : record.fields.purchaserName)
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.primary)
        case .seller:
            Text(record.fields.sellerName.isEmpty ? "—" : record.fields.sellerName)
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.primary)
        case .amount:
            Text(displayAmount(record.fields.totalAmount))
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
        case .tax:
            Text(displayAmount(record.fields.taxAmount))
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.primary)
        case .amountExcl:
            Text(displayAmount(record.fields.amountExclTax))
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.primary)
        case .status:
            statusBadge(for: record)
        }
    }

    private func statusBadge(for record: InvoiceRecord) -> some View {
        let status = status(for: record)
        return HStack(spacing: InvoiceSpacing.xs) {
            Circle()
                .fill(status.color)
                .frame(width: 8, height: 8)
            Text(status.label)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(InvoiceColors.primary)
        }
    }

    private var hintBubble: some View {
        Text("左右滑动查看更多字段")
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.white)
            .padding(.vertical, 6)
            .padding(.horizontal, 12)
            .background(Color.black.opacity(0.7), in: Capsule())
            .padding(InvoiceSpacing.md)
            .transition(.opacity)
    }

    private var emptyState: some View {
        VStack(spacing: InvoiceSpacing.sm) {
            Image(systemName: "tablecells.badge.ellipsis")
                .font(.system(size: 44))
                .foregroundColor(InvoiceColors.secondaryText)
            Text("暂无发票数据")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("识别完成后，这里将展示完整字段。")
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.secondaryText)
        }
        .padding(.horizontal, InvoiceSpacing.xl)
        .padding(.vertical, InvoiceSpacing.xl)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
    }

    // MARK: - Helpers

    private func toggleSort(for column: Column) {
        let key = sortKey(for: column)
        if sortKey == key {
            sortAscending.toggle()
        } else {
            sortKey = key
            sortAscending = key == .date ? false : true
        }
    }

    private func sortKey(for column: Column) -> SortKey {
        switch column {
        case .date: return .date
        case .number: return .number
        case .purchaser: return .purchaser
        case .seller: return .seller
        case .amount: return .amount
        case .tax: return .tax
        case .amountExcl: return .amountExcl
        case .status: return .status
        }
    }

    private func displayAmount(_ value: String) -> String {
        guard let number = Double(value) else { return "—" }
        return String(format: "¥%.2f", number)
    }

    private func compare(_ lhs: Double, _ rhs: Double) -> ComparisonResult {
        if lhs == rhs { return .orderedSame }
        return lhs < rhs ? .orderedAscending : .orderedDescending
    }

    private func startEditing(_ record: InvoiceRecord) {
        let snapshot = snapshotStore.snapshot(for: record.id)
        let processedData = historyStore.imageData(for: record)
        let originalData = snapshot.flatMap { snapshotStore.imageData(for: $0, kind: .original) }

        var draft = InvoiceDraft(
            id: record.id,
            fields: record.fields,
            createdAt: record.createdAt,
            source: snapshot?.source ?? .upload,
            imageData: processedData,
            originalImageData: originalData,
            processedState: snapshot?.processedState
        )

        draft.fields.notes = record.fields.notes
        appState.setCurrentDraft(draft)
        editingDraft = draft
    }

    private func deleteRecord(_ record: InvoiceRecord) {
        historyStore.deleteRecord(withId: record.id)
        snapshotStore.deleteSnapshot(forRecordId: record.id)
    }

    private enum RecordStatus: String {
        case complete
        case needsReview

        var label: String {
            switch self {
            case .complete: return "完整"
            case .needsReview: return "需核对"
            }
        }

        var color: Color {
            switch self {
            case .complete: return .green
            case .needsReview: return .orange
            }
        }
    }

    private func status(for record: InvoiceRecord) -> RecordStatus {
        if record.fields.invoiceNumber.isEmpty || record.fields.invoiceDate.isEmpty {
            return .needsReview
        }
        return .complete
    }
}

struct InvoiceTableView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            InvoiceTableView()
                .environmentObject(HistoryStore())
                .environmentObject(InvoiceSnapshotStore())
                .environmentObject(AppState())
        }
    }
}
