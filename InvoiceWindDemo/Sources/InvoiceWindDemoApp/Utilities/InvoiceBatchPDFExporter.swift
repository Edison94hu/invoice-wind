import Foundation
import WebKit
import UIKit

enum InvoiceBatchPDFExporterError: Error {
    case renderingFailed
    case cancelled
}

enum InvoiceBatchPDFProgressEvent {
    case started
    case rendering(progress: Double)
    case finished(url: URL)
}

final class InvoiceBatchPDFExporter: NSObject {
    struct Item {
        let record: InvoiceRecord
        let processedImageData: Data?
        let originalImageData: Data?
        let snapshot: InvoiceSnapshot?
    }

    typealias ProgressHandler = (InvoiceBatchPDFProgressEvent) -> Void

    private let items: [Item]
    private let progressHandler: ProgressHandler?
    private var webView: WKWebView?
    private var completion: ((Result<URL, Error>) -> Void)?
    private var outputURL: URL?

    init(items: [Item], progressHandler: ProgressHandler? = nil) {
        self.items = items
        self.progressHandler = progressHandler
        super.init()
    }

    func export(completion: @escaping (Result<URL, Error>) -> Void) {
        guard !items.isEmpty else {
            completion(.failure(InvoiceBatchPDFExporterError.renderingFailed))
            return
        }

        self.completion = completion
        progressHandler?(.started)

        let configuration = WKWebViewConfiguration()
        configuration.suppressesIncrementalRendering = true
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile

        let webView = WKWebView(frame: CGRect(origin: .zero, size: CGSize(width: 768, height: 1024)), configuration: configuration)
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear

        self.webView = webView

        let html = makeHTML()
        webView.loadHTMLString(html, baseURL: nil)
    }

    private func makeHTML() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm"

        let totalAmount = items.compactMap { Double($0.record.fields.totalAmount) }.reduce(0, +)
        let totalCount = items.count
        let exportDate = dateFormatter.string(from: Date())

        var sectionsHTML = ""

        for item in items {
            let record = item.record
            let fields = record.fields
            let snapshot = item.snapshot

            let processedImageHTML: String? = item.processedImageData.flatMap { data in
                let base64 = data.base64EncodedString()
                return "<div class=\"image-pane\"><span class=\"chip chip--success\">展平图</span><img src=\"data:image/jpeg;base64,\(base64)\" alt=\"processed invoice\" /></div>"
            }
            let originalImageHTML: String? = item.originalImageData.flatMap { data in
                let base64 = data.base64EncodedString()
                return "<div class=\"image-pane\"><span class=\"chip chip--info\">原始图</span><img src=\"data:image/jpeg;base64,\(base64)\" alt=\"original invoice\" /></div>"
            }
            var imagePanels: [String] = []
            if let processed = processedImageHTML { imagePanels.append(processed) }
            if let original = originalImageHTML { imagePanels.append(original) }
            if imagePanels.isEmpty {
                imagePanels = ["<div class=\"image-pane\"><div class=\"image-placeholder\">图片不可用</div></div>"]
            }
            let imageSectionHTML = """
            <div class=\"invoice-card__images\">
                \(imagePanels.joined())
            </div>
            """

            let processedAvailable = snapshot?.processedState == .success || processedImageHTML != nil
            let badgeText: String
            switch snapshot?.processedState {
            case .success:
                badgeText = "已展平"
            case .failed:
                badgeText = "仅原图"
            case .unknown, .none:
                badgeText = processedAvailable ? "已展平" : "未知"
            }

            sectionsHTML += """
            <section class=\"invoice-card\">
                <header class=\"invoice-card__header\">
                    <div>
                        <span class=\"badge\">\(badgeText)</span>
                        <h2>发票编号 \(fields.invoiceNumber.isEmpty ? "—" : fields.invoiceNumber)</h2>
                        <p class=\"subtitle\">开票日期：\(fields.invoiceDate.isEmpty ? "—" : fields.invoiceDate)</p>
                    </div>
                    <div class=\"amount-tag\"><span>¥\(fields.totalAmount.isEmpty ? "0.00" : fields.totalAmount)</span></div>
                </header>
                <div class=\"invoice-card__body\">
                    <div class=\"invoice-card__info\">
                        <table>
                            <tbody>
                                <tr><th>购买方</th><td>\(fields.purchaserName.isEmpty ? "—" : fields.purchaserName)</td></tr>
                                <tr><th>购买方税号</th><td>\(fields.purchaserTaxNumber.isEmpty ? "—" : fields.purchaserTaxNumber)</td></tr>
                                <tr><th>销售方</th><td>\(fields.sellerName.isEmpty ? "—" : fields.sellerName)</td></tr>
                                <tr><th>销售方税号</th><td>\(fields.sellerTaxNumber.isEmpty ? "—" : fields.sellerTaxNumber)</td></tr>
                                <tr><th>校验码</th><td>\(fields.checkCode.isEmpty ? "—" : fields.checkCode)</td></tr>
                                <tr><th>不含税金额</th><td>¥\(fields.amountExclTax.isEmpty ? "0.00" : fields.amountExclTax)</td></tr>
                                <tr><th>税额</th><td>¥\(fields.taxAmount.isEmpty ? "0.00" : fields.taxAmount)</td></tr>
                                <tr><th>备注</th><td>\(fields.notes.isEmpty ? "—" : fields.notes)</td></tr>
                            </tbody>
                        </table>
                    </div>
                </div>
                \(imageSectionHTML)
            </section>
            """
        }

        let rowsHTML = items.enumerated().map { index, item -> String in
            let fields = item.record.fields
            let date = fields.invoiceDate.isEmpty ? "—" : fields.invoiceDate
            let number = fields.invoiceNumber.isEmpty ? "—" : fields.invoiceNumber
            let purchaser = fields.purchaserName.isEmpty ? "—" : fields.purchaserName
            let amount = fields.totalAmount.isEmpty ? "0.00" : fields.totalAmount
            return """
        <tr><td>\(index + 1)</td><td>\(date)</td><td>\(number)</td><td>\(purchaser)</td><td>¥\(amount)</td></tr>
        """
        }.joined(separator: "\n")

        let html = """
        <html>
        <head>
            <meta charset=\"utf-8\" />
            <style>
                body { font-family: -apple-system, BlinkMacSystemFont, \"PingFang SC\", sans-serif; background: #FAF7F3; color: #1F2933; margin: 0; padding: 40px; }
                main { max-width: 900px; margin: 0 auto; }
                h1 { font-size: 32px; font-weight: 700; margin-bottom: 8px; }
                h2 { font-size: 20px; font-weight: 700; margin: 0 0 4px 0; }
                .subtitle { margin: 0; color: #6B7280; font-size: 13px; }
                .header { margin-bottom: 32px; }
                .header p { margin: 6px 0 0 0; color: #4B5563; font-size: 14px; }
                .summary-table { width: 100%; border-collapse: collapse; margin-top: 24px; }
                .summary-table th, .summary-table td { text-align: left; padding: 12px; border-bottom: 1px solid rgba(31,41,51,0.08); font-size: 14px; }
                .summary-table th { color: #6B7280; font-weight: 600; letter-spacing: 0.02em; }
                .summary-card { background: #fff; border-radius: 16px; box-shadow: 0 20px 40px rgba(15, 23, 42, 0.08); padding: 32px; margin-bottom: 40px; }
                .summary-stat { display: flex; justify-content: space-between; align-items: baseline; }
                .summary-stat span { font-size: 14px; color: #6B7280; }
                .summary-stat strong { font-size: 24px; color: #111827; }
                .highlight { color: #047857; }
                .badge { display: inline-block; padding: 4px 10px; border-radius: 999px; background: rgba(16, 185, 129, 0.18); color: #047857; font-size: 12px; font-weight: 600; }
                .invoice-card { background: #fff; border-radius: 20px; padding: 32px; margin-bottom: 32px; box-shadow: 0 16px 32px rgba(15, 23, 42, 0.08); break-inside: avoid; }
                .invoice-card__header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 24px; gap: 16px; }
                .amount-tag { padding: 8px 16px; background: rgba(59, 130, 246, 0.12); border-radius: 999px; color: #1D4ED8; font-weight: 600; }
                .invoice-card__body { display: block; }
                .invoice-card__info table { width: 100%; border-collapse: collapse; }
                .invoice-card__info th { text-align: left; font-size: 13px; color: #64748B; padding: 8px 0; width: 120px; }
                .invoice-card__info td { font-size: 14px; color: #1F2933; padding: 8px 0; border-bottom: 1px solid rgba(15, 23, 42, 0.08); }
                .invoice-card__images { display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 20px; margin-top: 20px; break-inside: avoid; }
                .image-pane { position: relative; background: #fff; border-radius: 18px; padding: 16px; box-shadow: 0 10px 24px rgba(15, 23, 42, 0.08); border: 1px solid rgba(15, 23, 42, 0.06); }
                .image-pane img { width: 100%; border-radius: 10px; display: block; box-shadow: 0 8px 18px rgba(15, 23, 42, 0.08); }
                .chip { position: absolute; top: 16px; left: 18px; padding: 4px 12px; border-radius: 999px; font-size: 11px; font-weight: 600; color: #1F2933; background: rgba(255,255,255,0.92); backdrop-filter: blur(10px); border: 1px solid rgba(15, 23, 42, 0.1); }
                .chip--success { color: #047857; border-color: rgba(16, 185, 129, 0.4); }
                .chip--info { color: #1D4ED8; border-color: rgba(59, 130, 246, 0.4); }
                .image-placeholder { width: 100%; height: 260px; border-radius: 16px; background: rgba(148, 163, 184, 0.08); display: flex; align-items: center; justify-content: center; color: #94A3B8; border: 1px dashed rgba(148, 163, 184, 0.5); font-size: 13px; }
                footer { margin-top: 24px; font-size: 12px; color: #6B7280; text-align: center; }
                section { page-break-after: always; }
                .summary-card { page-break-after: always; }
                @media print {
                    body { background: #fff; padding: 24px; }
                    .invoice-card { box-shadow: none; border: 1px solid rgba(15, 23, 42, 0.08); }
                }
            </style>
        </head>
        <body>
            <main>
                <div class=\"header\">
                    <h1>发票汇总</h1>
                    <p>导出时间：\(exportDate)</p>
                </div>

                <div class=\"summary-card\">
                    <div class=\"summary-stat\">
                        <span>发票总数</span><strong>\(totalCount)</strong>
                    </div>
                    <div class=\"summary-stat\" style=\"margin-top:12px;\">
                        <span>价税合计</span><strong class=\"highlight\">¥\(String(format: "%.2f", totalAmount))</strong>
                    </div>

                    <table class=\"summary-table\">
                        <thead>
                            <tr>
                                <th>#</th>
                                <th>开票日期</th>
                                <th>发票号码</th>
                                <th>购买方</th>
                                <th>金额</th>
                            </tr>
                        </thead>
                        <tbody>
                            \(rowsHTML)
                        </tbody>
                    </table>
                </div>

                \(sectionsHTML)

                <footer>Powered by InvoiceWind · 本文档根据所选发票自动生成</footer>
            </main>
        </body>
        </html>
        """

        return html
    }

    private func renderPDF(from webView: WKWebView, completion: @escaping (Result<URL, Error>) -> Void) {
        let formatter = webView.viewPrintFormatter()
        let pageRenderer = UIPrintPageRenderer()
        pageRenderer.addPrintFormatter(formatter, startingAtPageAt: 0)

        let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        pageRenderer.setValue(NSValue(cgRect: pageRect), forKey: "paperRect")
        pageRenderer.setValue(NSValue(cgRect: pageRect.insetBy(dx: 36, dy: 36)), forKey: "printableRect")

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("InvoiceBatch-\(UUID().uuidString).pdf")

        do {
            try renderer.writePDF(to: url, withActions: { context in
                pageRenderer.prepare(forDrawingPages: NSRange(location: 0, length: pageRenderer.numberOfPages))
                for pageIndex in 0..<pageRenderer.numberOfPages {
                    context.beginPage()
                    pageRenderer.drawPage(at: pageIndex, in: context.pdfContextBounds)
                    let progress = Double(pageIndex + 1) / Double(max(pageRenderer.numberOfPages, 1))
                    progressHandler?(.rendering(progress: progress))
                }
            })
            completion(.success(url))
        } catch {
            completion(.failure(error))
        }
    }
}

extension InvoiceBatchPDFExporter: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        renderPDF(from: webView) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let url):
                self.progressHandler?(.finished(url: url))
                self.completion?(.success(url))
            case .failure(let error):
                self.completion?(.failure(error))
            }
            self.webView?.navigationDelegate = nil
            self.webView = nil
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        completion?(.failure(error))
        self.webView = nil
    }
}
