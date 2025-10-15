import SwiftUI

struct HistoryListView: View {
    @EnvironmentObject private var historyStore: HistoryStore
    @State private var selection: InvoiceRecord?
    @State private var searchText: String = ""
    @State private var isStartDateEnabled: Bool = false
    @State private var startDate: Date = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
    @State private var isEndDateEnabled: Bool = false
    @State private var endDate: Date = Date()
    @FocusState private var focusedField: FilterField?

    private enum FilterField {
        case search
    }

    private var filteredRecords: [InvoiceRecord] {
        historyStore.filteredRecords(
            query: searchText,
            startDate: isStartDateEnabled ? startDate : nil,
            endDate: isEndDateEnabled ? endDate : nil
        )
    }

    var body: some View {
        List {
            Section {
                filterPanel
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            Section {
                if filteredRecords.isEmpty {
                    emptyState
                } else {
                    ForEach(filteredRecords) { record in
                        Button {
                            selection = record
                        } label: {
                            VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                                Text(record.displayTitle)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(InvoiceColors.primary)
                                Text(record.displaySubtitle)
                                    .font(.system(size: 15))
                                    .foregroundColor(InvoiceColors.secondaryText)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, InvoiceSpacing.sm)
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete(perform: delete)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(InvoiceColors.background.ignoresSafeArea())
        .sheet(item: $selection) { record in
            NavigationStack {
                HistoryDetailView(record: record)
            }
            .environmentObject(historyStore)
        }
        .onChange(of: isStartDateEnabled) { _, newValue in
            if newValue, isEndDateEnabled, startDate > endDate {
                endDate = startDate
            }
        }
        .onChange(of: isEndDateEnabled) { _, newValue in
            if newValue, isStartDateEnabled, endDate < startDate {
                startDate = endDate
            }
        }
        .onChange(of: startDate) { _, newValue in
            if isEndDateEnabled, newValue > endDate {
                endDate = newValue
            }
        }
        .onChange(of: endDate) { _, newValue in
            if isStartDateEnabled, newValue < startDate {
                startDate = newValue
            }
        }
    }

    private var filterPanel: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.md) {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                Text("搜索内容")
                    .invoiceSectionHeader()
                TextField("搜索发票标题、编号或金额", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .focused($focusedField, equals: .search)
                    .minimalTextField(isFocused: focusedField == .search)
            }

            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Toggle(isOn: $isStartDateEnabled.animation()) {
                    Text("起始日期")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(InvoiceColors.secondaryText)
                }
                .toggleStyle(.switch)
                .tint(InvoiceColors.primary)

                if isStartDateEnabled {
                    DatePicker(
                        "",
                        selection: $startDate,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .padding(.leading, InvoiceSpacing.sm)
                }

                Toggle(isOn: $isEndDateEnabled.animation()) {
                    Text("结束日期")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(InvoiceColors.secondaryText)
                }
                .toggleStyle(.switch)
                .tint(InvoiceColors.primary)

                if isEndDateEnabled {
                    DatePicker(
                        "",
                        selection: $endDate,
                        in: (isStartDateEnabled ? startDate...Date.distantFuture : Date.distantPast...Date.distantFuture),
                        displayedComponents: .date
                    )
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .padding(.leading, InvoiceSpacing.sm)
                }
            }

            HStack {
                Spacer()
                Button("清除筛选") {
                    resetFilters()
                }
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.primary)
            }
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .padding(.horizontal, InvoiceSpacing.lg)
        .padding(.top, InvoiceSpacing.lg)
    }

    private var emptyState: some View {
        VStack(spacing: InvoiceSpacing.sm) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 44))
                .foregroundColor(InvoiceColors.secondaryText)
            Text("未找到匹配的发票")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("调整搜索条件或时间范围再试一次。")
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, InvoiceSpacing.xl)
    }

    private func delete(at offsets: IndexSet) {
        historyStore.delete(at: offsets)
    }

    private func resetFilters() {
        searchText = ""
        isStartDateEnabled = false
        isEndDateEnabled = false
        startDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        endDate = Date()
        focusedField = nil
    }
}
