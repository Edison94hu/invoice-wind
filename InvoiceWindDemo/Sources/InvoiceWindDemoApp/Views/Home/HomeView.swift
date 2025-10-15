import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

private enum DocumentScannerAvailability {
    static var isSupported: Bool {
#if canImport(VisionKit)
        if #available(iOS 13.0, *) {
            return DocumentScannerView.isAvailable
        }
#endif
        return false
    }
}

struct HomeView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showCamera = false
    @State private var showScanner = false
    @State private var showDocumentPicker = false
    @State private var capturedDocument: DocumentCaptureResult?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isLoadingAttachment = false

    private var isProcessing: Bool {
        if case .processing = appState.recognitionState {
            return true
        }
        return false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xxl) {
                VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                    Text("快速整理发票")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(InvoiceColors.primary)
                    Text("拍照或导入文件，几秒内完成识别与保存。")
                        .font(.system(size: 17))
                        .foregroundColor(InvoiceColors.secondaryText)
                }

                Group {
                    if isLoadingAttachment || isProcessing {
                        ProgressStatusView(isProcessing: isProcessing)
                    } else {
                        hintView
                    }
                }

                VStack(spacing: InvoiceSpacing.md) {
                    cameraButton
                    uploaderButton
                    documentButton
                }

                Spacer(minLength: InvoiceSpacing.xl)
            }
            .padding(.top, InvoiceSpacing.xxl * 2)
            .padding(.horizontal, InvoiceSpacing.lg)
            .padding(.bottom, InvoiceSpacing.xxl * 1.2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onAppear {
                UIDevice.current.setValue(UIInterfaceOrientation.portrait.rawValue, forKey: "orientation")
                UIViewController.attemptRotationToDeviceOrientation()
            }
        }
        .background(InvoiceColors.background.ignoresSafeArea())
#if canImport(VisionKit)
        .fullScreenCover(isPresented: $showScanner) {
            if DocumentScannerAvailability.isSupported {
                if #available(iOS 13.0, *) {
                    DocumentScannerView(captureResult: $capturedDocument)
                        .ignoresSafeArea()
                }
            }
        }
#endif
        .fullScreenCover(isPresented: $showCamera) {
            CameraCaptureView(captureResult: $capturedDocument)
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showDocumentPicker) {
            DocumentPicker(contentTypes: [.pdf, .image]) { result in
                showDocumentPicker = false
                switch result {
                case .success(let document):
                    handlePickedDocument(document)
                case .failure(DocumentPickerError.cancelled):
                    break
                case .failure(let error):
                    appState.lastError = error.localizedDescription
                    appState.resetRecognitionState()
                }
            }
        }
        .onChange(of: capturedDocument) { _, newValue in
            guard let result = newValue else { return }
            appState.startRecognition(
                from: result.processedImageData,
                originalImageData: result.originalImageData,
                processedState: result.processedState,
                source: .camera
            )
            capturedDocument = nil
        }
        .onChange(of: selectedPhoto) { _, newValue in
            Task {
                guard let newValue else { return }
                isLoadingAttachment = true
                defer { isLoadingAttachment = false }
                do {
                    if let data = try await newValue.loadTransferable(type: Data.self) {
                        appState.startRecognition(from: data, originalImageData: data, processedState: nil, source: .upload)
                    }
                } catch {
                    appState.lastError = error.localizedDescription
                    appState.resetRecognitionState()
                }
                selectedPhoto = nil
            }
        }
    }

    private var cameraButton: some View {
        Button {
            if DocumentScannerAvailability.isSupported {
                showScanner = true
            } else {
                showCamera = true
            }
        } label: {
            Label("拍照识别", systemImage: "camera.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryFilledButtonStyle())
        .disabled(isProcessing || isLoadingAttachment)
        .opacity(isProcessing || isLoadingAttachment ? 0.6 : 1)
    }

    private var uploaderButton: some View {
        PhotosPicker(
            selection: $selectedPhoto,
            matching: .any(of: [.images, .not(.videos)]),
            photoLibrary: .shared()
        ) {
            Label("上传图片", systemImage: "photo.on.rectangle.angled")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(SecondaryGhostButtonStyle())
        .disabled(isProcessing || isLoadingAttachment)
        .opacity(isProcessing || isLoadingAttachment ? 0.6 : 1)
    }

    private var documentButton: some View {
        Button {
            showDocumentPicker = true
        } label: {
            Label("导入 PDF 发票", systemImage: "doc.richtext")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(SecondaryGhostButtonStyle())
        .disabled(isProcessing || isLoadingAttachment)
        .opacity(isProcessing || isLoadingAttachment ? 0.6 : 1)
    }

    private var hintView: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
            Text("如何使用")
                .invoiceSectionHeader()
            Text("建议在自然光下拍摄整张发票，或直接导入原始 PDF。识别完成后可逐项校对并保存至历史。")
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.secondaryText)
        }
        .padding(InvoiceSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
    }

    private struct ProgressStatusView: View {
        let isProcessing: Bool

        var body: some View {
            HStack(spacing: InvoiceSpacing.md) {
                ProgressView()
                    .progressViewStyle(.circular)
                VStack(alignment: .leading, spacing: InvoiceSpacing.xxs) {
                    Text(isProcessing ? "正在识别发票..." : "正在准备识别...")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(InvoiceColors.primary)
                    Text("请保持应用前台，识别通常在数秒内完成。")
                        .font(.system(size: 13))
                        .foregroundColor(InvoiceColors.secondaryText)
                }
            }
            .padding(InvoiceSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        }
    }

    private func handlePickedDocument(_ document: DocumentPicker.Selection) {
        if document.type.conforms(to: .pdf) {
            isLoadingAttachment = true
            Task.detached {
                let imageData = PDFRenderer.renderFirstPage(of: document.data)
                await MainActor.run {
                    self.isLoadingAttachment = false
                    if let imageData {
                        self.appState.startRecognition(from: imageData, originalImageData: imageData, processedState: nil, source: .upload)
                    } else {
                        self.appState.lastError = "无法转换 PDF，请检查文件内容。"
                        self.appState.resetRecognitionState()
                    }
                }
            }
        } else if document.type.conforms(to: .image) {
            appState.startRecognition(from: document.data, originalImageData: document.data, processedState: nil, source: .upload)
        } else {
            appState.lastError = "不支持的文件类型。"
            appState.resetRecognitionState()
        }
    }
}
