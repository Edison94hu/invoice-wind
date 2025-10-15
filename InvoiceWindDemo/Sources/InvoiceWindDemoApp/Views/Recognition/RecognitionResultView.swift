import SwiftUI
import UIKit

struct RecognitionResultView: View {
    let draft: InvoiceDraft

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var fields: InvoiceFields
    @State private var notes: String
    @State private var isSaving = false
    @State private var saveError: String?
    @FocusState private var focusedField: Field?
    @State private var previewMode: PreviewMode = .processed

    init(draft: InvoiceDraft) {
        self.draft = draft
        _fields = State(initialValue: draft.fields)
        _notes = State(initialValue: draft.fields.notes)
    }

    private enum Field: Hashable {
        case invoiceCode, invoiceNumber, invoiceDate
        case purchaserName, purchaserTaxNumber
        case sellerName, sellerTaxNumber
        case totalAmount, taxAmount, amountExclTax
        case notes

        var next: Field? {
            switch self {
            case .invoiceCode: return .invoiceNumber
            case .invoiceNumber: return .invoiceDate
            case .invoiceDate: return .purchaserName
            case .purchaserName: return .purchaserTaxNumber
            case .purchaserTaxNumber: return .sellerName
            case .sellerName: return .sellerTaxNumber
            case .sellerTaxNumber: return .totalAmount
            case .totalAmount: return .taxAmount
            case .taxAmount: return .amountExclTax
            case .amountExclTax: return .notes
            case .notes: return nil
            }
        }
    }

    private enum PreviewMode: String, CaseIterable, Identifiable {
        case processed
        case original

        var id: String { rawValue }

        var title: String {
            switch self {
            case .processed: return "展平后"
            case .original: return "原始图"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xl) {
                if hasAnyPreview {
                    VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                        Text("发票预览")
                            .invoiceSectionHeader()

                        if hasOriginal {
                            Picker("预览模式", selection: $previewMode) {
                                ForEach(PreviewMode.allCases.filter { modeAvailable($0) }) { mode in
                                    Text(mode.title).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        if let image = previewImageForCurrentMode() {
                            Image(uiImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: InvoiceRadius.medium))
                                .overlay(
                                    RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                                        .stroke(InvoiceColors.border, lineWidth: 1)
                                )
                        } else {
                            Text("当前模式下暂无图像")
                                .font(.system(size: 15))
                                .foregroundColor(InvoiceColors.secondaryText)
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
                        }

                        if let statusText = processedStatusText {
                            Text("展平状态：" + statusText)
                                .font(.system(size: 12))
                                .foregroundColor(InvoiceColors.secondaryText)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: InvoiceSpacing.lg) {
                    infoGroup(title: "基本信息") {
                        fieldRow(label: "发票代码", text: $fields.invoiceCode, field: .invoiceCode)
                        fieldRow(label: "发票号码", text: $fields.invoiceNumber, field: .invoiceNumber)
                        fieldRow(label: "开票日期", text: $fields.invoiceDate, field: .invoiceDate)
                    }

                    infoGroup(title: "购买方") {
                        fieldRow(label: "抬头", text: $fields.purchaserName, field: .purchaserName)
                        fieldRow(label: "税号", text: $fields.purchaserTaxNumber, field: .purchaserTaxNumber)
                    }

                    infoGroup(title: "销售方") {
                        fieldRow(label: "名称", text: $fields.sellerName, field: .sellerName)
                        fieldRow(label: "税号", text: $fields.sellerTaxNumber, field: .sellerTaxNumber)
                    }

                    infoGroup(title: "金额明细") {
                        fieldRow(label: "价税合计", text: $fields.totalAmount, field: .totalAmount, keyboardType: .decimalPad)
                        fieldRow(label: "税额", text: $fields.taxAmount, field: .taxAmount, keyboardType: .decimalPad)
                        fieldRow(label: "不含税金额", text: $fields.amountExclTax, field: .amountExclTax, keyboardType: .decimalPad, submitLabel: .done)
                    }

                    VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                        Text("备注")
                            .invoiceSectionHeader()
                        TextEditor(text: $notes)
                            .frame(minHeight: 120)
                            .padding(InvoiceSpacing.sm)
                            .background(InvoiceColors.surface)
                            .cornerRadius(InvoiceRadius.medium)
                            .overlay(
                                RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                                    .stroke(focusedField == .notes ? InvoiceColors.primary : InvoiceColors.border, lineWidth: focusedField == .notes ? 1.5 : 1)
                            )
                            .focused($focusedField, equals: .notes)
                    }
                }

                Button {
                    save()
                } label: {
                    if isSaving {
                        ProgressView()
                    } else {
                        Text("保存识别结果")
                    }
                }
                .buttonStyle(PrimaryFilledButtonStyle())
                .disabled(isSaving)
            }
            .padding(.horizontal, InvoiceSpacing.md)
            .padding(.vertical, InvoiceSpacing.xl)
        }
        .background(InvoiceColors.background.ignoresSafeArea())
        .onAppear {
            if !hasProcessed, hasOriginal {
                previewMode = .original
            }
        }
        .navigationTitle("识别结果")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .alert("保存失败", isPresented: Binding(
            get: { saveError != nil },
            set: { _ in saveError = nil }
        ), actions: {
            Button("好的", role: .cancel) { }
        }, message: {
            Text(saveError ?? "")
        })
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        let result = appState.saveCurrentDraft(updatedFields: fields, notes: notes)
        switch result {
        case .success:
            dismiss()
        case .failure(let error):
            saveError = error.localizedDescription
        }
        isSaving = false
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

    private var hasProcessed: Bool {
        (draft.processedState ?? .unknown) == .success && draft.imageData != nil
    }

    private var hasOriginal: Bool {
        draft.originalImageData != nil
    }

    private var hasAnyPreview: Bool {
        hasProcessed || hasOriginal
    }

    private func modeAvailable(_ mode: PreviewMode) -> Bool {
        switch mode {
        case .processed:
            return hasProcessed
        case .original:
            return hasOriginal
        }
    }

    private func previewImageForCurrentMode() -> UIImage? {
        switch previewMode {
        case .processed:
            if let data = draft.imageData, let image = UIImage(data: data) {
                return image
            }
            fallthrough
        case .original:
            if let data = draft.originalImageData, let image = UIImage(data: data) {
                return image
            }
            return nil
        }
    }

    private var processedStatusText: String? {
        switch draft.processedState ?? .unknown {
        case .success:
            return "已生成"
        case .failed:
            return "未生成"
        case .unknown:
            return nil
        }
    }

    private func fieldRow(
        label: String,
        text: Binding<String>,
        field: Field,
        keyboardType: UIKeyboardType = .default,
        submitLabel: SubmitLabel = .next
    ) -> some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(InvoiceColors.secondaryText)
            TextField(label, text: text)
                .keyboardType(keyboardType)
                .focused($focusedField, equals: field)
                .minimalTextField(isFocused: focusedField == field)
                .submitLabel(submitLabel)
                .onSubmit {
                    if let next = field.next {
                        focusedField = next
                    } else {
                        focusedField = nil
                    }
                }
        }
    }
}
