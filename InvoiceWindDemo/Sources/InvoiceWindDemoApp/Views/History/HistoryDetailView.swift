import SwiftUI
import UIKit

struct HistoryDetailView: View {
    let record: InvoiceRecord

    @EnvironmentObject private var historyStore: HistoryStore
    @State private var exportResult: InvoiceExporter.ExportResult?
    @State private var showShareSheet = false
    @State private var exportError: String?

    private let exporter = InvoiceExporter()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xl) {
                if let imageData = historyStore.imageData(for: record), let uiImage = UIImage(data: imageData) {
                    VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                        Text("发票原图")
                            .invoiceSectionHeader()
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: InvoiceRadius.medium))
                            .overlay(
                                RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                                    .stroke(InvoiceColors.border, lineWidth: 1)
                            )
                    }
                }

                infoGroup(title: "基本信息") {
                    fieldRow(title: "发票代码", value: record.fields.invoiceCode)
                    fieldRow(title: "发票号码", value: record.fields.invoiceNumber)
                    fieldRow(title: "开票日期", value: record.fields.invoiceDate)
                    fieldRow(title: "校验码", value: record.fields.checkCode)
                }

                infoGroup(title: "购买方") {
                    fieldRow(title: "抬头", value: record.fields.purchaserName)
                    fieldRow(title: "税号", value: record.fields.purchaserTaxNumber)
                }

                infoGroup(title: "销售方") {
                    fieldRow(title: "名称", value: record.fields.sellerName)
                    fieldRow(title: "税号", value: record.fields.sellerTaxNumber)
                }

                infoGroup(title: "金额明细") {
                    fieldRow(title: "价税合计", value: record.fields.totalAmount)
                    fieldRow(title: "税额", value: record.fields.taxAmount)
                    fieldRow(title: "不含税金额", value: record.fields.amountExclTax)
                }

                if !record.fields.notes.isEmpty {
                    VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                        Text("备注")
                            .invoiceSectionHeader()
                        Text(record.fields.notes)
                            .font(.system(size: 16))
                            .foregroundColor(InvoiceColors.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(InvoiceSpacing.sm)
                            .background(InvoiceColors.surface)
                            .cornerRadius(InvoiceRadius.medium)
                    }
                }

                exportSection
            }
            .padding(.horizontal, InvoiceSpacing.md)
            .padding(.vertical, InvoiceSpacing.xl)
        }
        .background(InvoiceColors.background.ignoresSafeArea())
        .navigationTitle(record.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShareSheet, onDismiss: cleanupExport) {
            if let exportResult {
                ShareSheet(activityItems: exportResult.items)
            } else {
                EmptyView()
            }
        }
        .alert("导出失败", isPresented: Binding(
            get: { exportError != nil },
            set: { _ in exportError = nil }
        ), actions: {
            Button("好的", role: .cancel) { }
        }, message: {
            Text(exportError ?? "")
        })
    }

    @ViewBuilder
    private func infoGroup(title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
            Text(title)
                .invoiceSectionHeader()
            VStack(spacing: InvoiceSpacing.md) {
                content()
            }
            .padding(.top, InvoiceSpacing.xs)
        }
    }

    private func fieldRow(title: String, value: String) -> some View {
        VStack(spacing: InvoiceSpacing.xs) {
            HStack {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(InvoiceColors.secondaryText)
                Spacer()
                Text(value.isEmpty ? "-" : value)
                    .font(.system(size: 17))
                    .foregroundColor(InvoiceColors.primary)
                    .multilineTextAlignment(.trailing)
            }
            Rectangle()
                .fill(InvoiceColors.separator)
                .frame(height: 1)
        }
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.md) {
            Text("导出")
                .invoiceSectionHeader()
            VStack(spacing: InvoiceSpacing.sm) {
                exportButton(title: "导出为 CSV", systemImage: "doc.text") {
                    export(.csv)
                }
                exportButton(title: "导出 图片 + JSON", systemImage: "square.and.arrow.up") {
                    export(.bundle)
                }
            }
        }
    }

    private func exportButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: systemImage)
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
            }
            .padding()
            .background(InvoiceColors.surface)
            .cornerRadius(InvoiceRadius.medium)
            .foregroundColor(InvoiceColors.primary)
        }
        .buttonStyle(.plain)
    }

    private func export(_ format: InvoiceExporter.Format) {
        do {
            let imageData = historyStore.imageData(for: record)
            let result = try exporter.export(record, imageData: imageData, format: format)
            exportResult = result
            showShareSheet = true
        } catch {
            exportError = error.localizedDescription
        }
    }

    private func cleanupExport() {
        exportResult?.cleanup()
        exportResult = nil
    }
}
