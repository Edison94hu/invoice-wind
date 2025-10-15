import CoreML
import UIKit
import CoreImage

/// Wraps the Core ML dewarping model and provides a simple UIImage -> UIImage API.
@available(iOS 15.0, *)
final class DocumentDewarpService {
    struct Configuration {
        /// Compiled Core ML model resource name (without extension).
        let modelResourceName: String
        /// Expected square input size for the model (in pixels).
        let inputSize: CGFloat
        /// Whether post-processing filters should be applied.
        let enablePostProcessing: Bool

        static let `default` = Configuration(
            modelResourceName: "InvoiceDewarper",
            inputSize: 288,
            enablePostProcessing: true
        )
    }

    private let configuration: Configuration
    private let mlModel: MLModel
    private let ciContext: CIContext

    init?(configuration: Configuration = .default) {
        guard let coreModel = DocumentDewarpService.loadModel(named: configuration.modelResourceName) else {
            return nil
        }
        self.configuration = configuration
        self.mlModel = coreModel
        self.ciContext = CIContext(options: [
            .workingColorSpace: NSNull(),
            .cacheIntermediates: false
        ])
    }

    func dewarp(image: UIImage) -> (UIImage, Bool)? {
        let targetDimension = Int(configuration.inputSize)
        let targetSize = CGSize(width: CGFloat(targetDimension), height: CGFloat(targetDimension))

        guard let resized = resize(image: image, to: targetSize),
              let pixelBuffer = makePixelBuffer(from: resized, size: targetDimension),
              let mapping = runInference(pixelBuffer: pixelBuffer) else {
            return nil
        }

        let result = applyBackwardMapping(mapping, originalImage: image)
        guard let dewarpedCGImage = result?.image else {
            return nil
        }

        var finalImage = UIImage(cgImage: dewarpedCGImage, scale: image.scale, orientation: .up)
        if configuration.enablePostProcessing {
            let ciImage = CIImage(cgImage: dewarpedCGImage)
            let processed = postProcess(image: ciImage)
            if let cg = ciContext.createCGImage(processed, from: processed.extent) {
                finalImage = UIImage(cgImage: cg, scale: image.scale, orientation: .up)
            }
        }

        let resizedOutput = resize(image: finalImage, to: image.size) ?? finalImage
        return (resizedOutput, result?.usedMapping ?? false)
    }
}

@available(iOS 15.0, *)
private extension DocumentDewarpService {
    static func loadModel(named resourceName: String) -> MLModel? {
        guard let modelURL = locateModel(named: resourceName) else {
            print("DocumentDewarpService: missing model resource \(resourceName).")
            return nil
        }

        do {
            return try MLModel(contentsOf: modelURL)
        } catch {
            print("DocumentDewarpService: unable to load model - \(error.localizedDescription)")
            return nil
        }
    }

    static func locateModel(named resourceName: String) -> URL? {
        if let url = Bundle.main.url(forResource: resourceName, withExtension: "mlmodelc") {
            return url
        }
        if let packageURL = Bundle.main.url(forResource: resourceName, withExtension: "mlpackage") {
            if let compiled = try? MLModel.compileModel(at: packageURL) {
                return compiled
            }
        }
        if let rawURL = Bundle.main.url(forResource: resourceName, withExtension: "mlmodel") {
            if let compiled = try? MLModel.compileModel(at: rawURL) {
                return compiled
            }
        }
        let fm = FileManager.default
        let documents = fm.urls(for: .documentDirectory, in: .userDomainMask)
        let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask)
        return (documents + caches)
            .map { $0.appendingPathComponent("\(resourceName).mlmodelc", isDirectory: true) }
            .first { fm.fileExists(atPath: $0.path) }
    }

    func runInference(pixelBuffer: CVPixelBuffer) -> MLMultiArray? {
        let inputValue = MLFeatureValue(pixelBuffer: pixelBuffer)
        guard let provider = try? MLDictionaryFeatureProvider(dictionary: ["input_image": inputValue]) else {
            return nil
        }
        do {
            let output = try mlModel.prediction(from: provider)
            return output.featureValue(for: "backward_mapping")?.multiArrayValue
        } catch {
            print("DocumentDewarpService: prediction failed - \(error.localizedDescription)")
            return nil
        }
    }

    func resize(image: UIImage, to size: CGSize) -> UIImage? {
        let scale = image.scale > 0 ? image.scale : UIScreen.main.scale
        UIGraphicsBeginImageContextWithOptions(size, true, scale)
        defer { UIGraphicsEndImageContext() }
        image.draw(in: CGRect(origin: .zero, size: size))
        return UIGraphicsGetImageFromCurrentImageContext()
    }

    func makePixelBuffer(from image: UIImage, size: Int) -> CVPixelBuffer? {
        guard let cgImage = image.cgImage else { return nil }

        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]

        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            size,
            size,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return nil
        }

        context.draw(cgImage, in: CGRect(origin: .zero, size: CGSize(width: size, height: size)))
        return buffer
    }

    func applyBackwardMapping(_ mapping: MLMultiArray, originalImage: UIImage) -> (image: CGImage, usedMapping: Bool)? {
        guard mapping.shape.count == 4,
              let cgImage = originalImage.cgImage else {
            return nil
        }

        let mapHeight = mapping.shape[2].intValue
        let mapWidth = mapping.shape[3].intValue
        let destWidth = cgImage.width
        let destHeight = cgImage.height
        let bytesPerPixel = 4
        let bytesPerRow = destWidth * bytesPerPixel

        var sourcePixels = Data(count: bytesPerRow * destHeight)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        let drawSucceeded: Bool = sourcePixels.withUnsafeMutableBytes { buffer in
            guard let baseAddress = buffer.baseAddress else { return false }
            guard let context = CGContext(
                data: baseAddress,
                width: destWidth,
                height: destHeight,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            ) else {
                return false
            }
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: destWidth, height: destHeight))
            return true
        }

        guard drawSucceeded else { return nil }

        let channelStride = mapping.strides[1].intValue
        let yStride = mapping.strides[2].intValue
        let xStride = mapping.strides[3].intValue
        let pointer = mapping.dataPointer.assumingMemoryBound(to: Float32.self)

        var minValue: Float = .greatestFiniteMagnitude
        var maxValue: Float = -.greatestFiniteMagnitude
        let totalElements = mapping.count
        for idx in 0..<totalElements {
            let value = pointer[idx]
            if value.isFinite {
                if value < minValue { minValue = value }
                if value > maxValue { maxValue = value }
            }
        }
        let usesSignedRange = minValue < -0.001 || maxValue > 1.001

        var outputPixels = Data(count: bytesPerRow * destHeight)

        var usedMapping = false

        sourcePixels.withUnsafeBytes { srcBuffer in
            guard let srcBase = srcBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            outputPixels.withUnsafeMutableBytes { dstBuffer in
                guard let dstBase = dstBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }

                let mapWidthF = Float(max(mapWidth - 1, 1))
                let mapHeightF = Float(max(mapHeight - 1, 1))
                let destWidthF = Float(max(destWidth - 1, 1))
                let destHeightF = Float(max(destHeight - 1, 1))

                for y in 0..<destHeight {
                    for x in 0..<destWidth {
                        let mapX = Float(x) * mapWidthF / destWidthF
                        let mapY = Float(y) * mapHeightF / destHeightF

                        let mx = sampleMappingValue(
                            pointer: pointer,
                            channelOffset: channelStride * 0,
                            x: mapX,
                            y: mapY,
                            xStride: xStride,
                            yStride: yStride,
                            width: mapWidth,
                            height: mapHeight
                        )
                        let my = sampleMappingValue(
                            pointer: pointer,
                            channelOffset: channelStride * 1,
                            x: mapX,
                            y: mapY,
                            xStride: xStride,
                            yStride: yStride,
                            width: mapWidth,
                            height: mapHeight
                        )

                        let normalizedX = usesSignedRange ? (mx + 1.0) * 0.5 : mx
                        let normalizedY = usesSignedRange ? (my + 1.0) * 0.5 : my

                        if !usedMapping {
                            let originalX = Float(x) / Float(max(destWidth - 1, 1))
                            let originalY = Float(y) / Float(max(destHeight - 1, 1))
                            if abs(normalizedX - originalX) > 0.005 || abs(normalizedY - originalY) > 0.005 {
                                usedMapping = true
                            }
                        }

                        let sourceX = clamp(normalizedX * Float(destWidth - 1), min: 0, max: Float(destWidth - 1))
                        let sourceY = clamp(normalizedY * Float(destHeight - 1), min: 0, max: Float(destHeight - 1))

                        let pixel = bilinearSample(
                            from: srcBase,
                            width: destWidth,
                            height: destHeight,
                            bytesPerRow: bytesPerRow,
                            x: sourceX,
                            y: sourceY
                        )

                        let destinationOffset = y * bytesPerRow + x * bytesPerPixel
                        dstBase[destinationOffset + 0] = pixel.b
                        dstBase[destinationOffset + 1] = pixel.g
                        dstBase[destinationOffset + 2] = pixel.r
                        dstBase[destinationOffset + 3] = pixel.a
                    }
                }
            }
        }

        guard let provider = CGDataProvider(data: outputPixels as CFData) else { return nil }
        guard let cgImage = CGImage(
            width: destWidth,
            height: destHeight,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        ) else {
            return nil
        }
        return (cgImage, usedMapping)
    }

    func bilinearSample(
        from base: UnsafePointer<UInt8>,
        width: Int,
        height: Int,
        bytesPerRow: Int,
        x: Float,
        y: Float
    ) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        let clampedX = clamp(x, min: 0, max: Float(width - 1))
        let clampedY = clamp(y, min: 0, max: Float(height - 1))

        let x0 = Int(floor(clampedX))
        let y0 = Int(floor(clampedY))
        let x1 = min(x0 + 1, width - 1)
        let y1 = min(y0 + 1, height - 1)

        let fx = clampedX - Float(x0)
        let fy = clampedY - Float(y0)

        func pixel(_ ix: Int, _ iy: Int) -> (Float, Float, Float, Float) {
            let offset = iy * bytesPerRow + ix * 4
            let b = Float(base[offset + 0])
            let g = Float(base[offset + 1])
            let r = Float(base[offset + 2])
            let a = Float(base[offset + 3])
            return (r, g, b, a)
        }

        let p00 = pixel(x0, y0)
        let p10 = pixel(x1, y0)
        let p01 = pixel(x0, y1)
        let p11 = pixel(x1, y1)

        func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float {
            a + (b - a) * t
        }

        let top = (
            lerp(p00.0, p10.0, fx),
            lerp(p00.1, p10.1, fx),
            lerp(p00.2, p10.2, fx),
            lerp(p00.3, p10.3, fx)
        )
        let bottom = (
            lerp(p01.0, p11.0, fx),
            lerp(p01.1, p11.1, fx),
            lerp(p01.2, p11.2, fx),
            lerp(p01.3, p11.3, fx)
        )

        let r = clamp(lerp(top.0, bottom.0, fy), min: 0, max: 255)
        let g = clamp(lerp(top.1, bottom.1, fy), min: 0, max: 255)
        let b = clamp(lerp(top.2, bottom.2, fy), min: 0, max: 255)
        let a = clamp(lerp(top.3, bottom.3, fy), min: 0, max: 255)

        return (UInt8(r), UInt8(g), UInt8(b), UInt8(a))
    }

    func clamp(_ value: Float, min: Float, max: Float) -> Float {
        if value < min { return min }
        if value > max { return max }
        return value
    }

    func sampleMappingValue(
        pointer: UnsafePointer<Float32>,
        channelOffset: Int,
        x: Float,
        y: Float,
        xStride: Int,
        yStride: Int,
        width: Int,
        height: Int
    ) -> Float {
        let clampedX = clamp(x, min: 0, max: Float(width - 1))
        let clampedY = clamp(y, min: 0, max: Float(height - 1))

        let x0 = Int(floor(clampedX))
        let y0 = Int(floor(clampedY))
        let x1 = min(x0 + 1, width - 1)
        let y1 = min(y0 + 1, height - 1)

        let fx = clampedX - Float(x0)
        let fy = clampedY - Float(y0)

        let index00 = channelOffset + yStride * y0 + xStride * x0
        let index10 = channelOffset + yStride * y0 + xStride * x1
        let index01 = channelOffset + yStride * y1 + xStride * x0
        let index11 = channelOffset + yStride * y1 + xStride * x1

        let v00 = pointer[index00]
        let v10 = pointer[index10]
        let v01 = pointer[index01]
        let v11 = pointer[index11]

        let top = v00 + (v10 - v00) * fx
        let bottom = v01 + (v11 - v01) * fx
        let value = top + (bottom - top) * fy
        return value.isFinite ? value : 0
    }

    func postProcess(image: CIImage) -> CIImage {
        var output = image

        if let colorControls = CIFilter(name: "CIColorControls") {
            colorControls.setValue(output, forKey: kCIInputImageKey)
            colorControls.setValue(0.95, forKey: kCIInputSaturationKey)
            colorControls.setValue(0.04, forKey: kCIInputBrightnessKey)
            colorControls.setValue(1.1, forKey: kCIInputContrastKey)
            if let filtered = colorControls.outputImage {
                output = filtered
            }
        }

        if let sharpen = CIFilter(name: "CIUnsharpMask") {
            sharpen.setValue(output, forKey: kCIInputImageKey)
            sharpen.setValue(2.25, forKey: kCIInputRadiusKey)
            sharpen.setValue(0.45, forKey: kCIInputIntensityKey)
            if let filtered = sharpen.outputImage {
                output = filtered
            }
        }

        if let noiseReduction = CIFilter(name: "CINoiseReduction") {
            noiseReduction.setValue(output, forKey: kCIInputImageKey)
            noiseReduction.setValue(0.015, forKey: "inputNoiseLevel")
            noiseReduction.setValue(0.35, forKey: "inputSharpness")
            if let filtered = noiseReduction.outputImage {
                output = filtered
            }
        }

        return output
    }
}

private extension MLMultiArray {
    var count: Int {
        return shape.reduce(1) { $0 * $1.intValue }
    }
}
