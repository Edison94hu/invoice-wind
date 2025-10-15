import Foundation
import PDFKit
import UIKit

enum PDFRenderer {
    static func renderFirstPage(of data: Data, dpi: CGFloat = 200) -> Data? {
        guard let document = PDFDocument(data: data),
              let page = document.page(at: 0) else {
            return nil
        }

        let pageRect = page.bounds(for: .mediaBox)
        let scale = dpi / 72.0
        let targetSize = CGSize(width: pageRect.width * scale, height: pageRect.height * scale)

        let rendererFormat = UIGraphicsImageRendererFormat.default()
        rendererFormat.scale = 1
        rendererFormat.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: rendererFormat)
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: targetSize))

            context.cgContext.scaleBy(x: scale, y: scale)
            context.cgContext.translateBy(x: -pageRect.origin.x, y: pageRect.size.height + pageRect.origin.y)
            context.cgContext.scaleBy(x: 1, y: -1)

            page.draw(with: .mediaBox, to: context.cgContext)
        }

        return image.jpegData(compressionQuality: 0.85)
    }
}
