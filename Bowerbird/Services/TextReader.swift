import AVFoundation
import ImageIO
import PDFKit
import UIKit
import UniformTypeIdentifiers
import Vision

/// Reads text and makes thumbnails, on this device, off the main thread.
enum TextReader {
    // MARK: Text

    static func text(fromImage data: Data) async -> String {
        await Task.detached(priority: .utility) {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = downscaled(source, maxPixel: 2400) else { return "" }
            return recognize(image)
        }.value
    }

    static func text(fromPDF data: Data) async -> String {
        await Task.detached(priority: .utility) {
            guard let document = PDFDocument(data: data) else { return "" }
            let embedded = (document.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if embedded.count > 40 { return String(embedded.prefix(20_000)) }
            // Scanned PDF: read the first pages with Vision.
            var lines: [String] = []
            for index in 0..<min(document.pageCount, 6) {
                guard let page = document.page(at: index) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                let scale = 2000 / max(bounds.width, bounds.height, 1)
                let image = page.thumbnail(of: CGSize(width: bounds.width * scale, height: bounds.height * scale), for: .mediaBox)
                if let cg = image.cgImage { lines.append(recognize(cg)) }
            }
            return lines.joined(separator: "\n")
        }.value
    }

    static func text(fromPlainFile data: Data) -> String {
        String(decoding: data.prefix(200_000), as: UTF8.self)
    }

    private static func recognize(_ image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do { try handler.perform([request]) } catch { return "" }
        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }

    // MARK: Thumbnails

    static func thumbnail(fromImage data: Data, maxPixel: Int = 600) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = downscaled(source, maxPixel: maxPixel) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.8)
    }

    static func thumbnail(fromPDF data: Data) -> Data? {
        guard let page = PDFDocument(data: data)?.page(at: 0) else { return nil }
        return page.thumbnail(of: CGSize(width: 600, height: 600), for: .mediaBox).jpegData(compressionQuality: 0.8)
    }

    static func thumbnail(fromVideo data: Data, ext: String) async -> Data? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
        defer { try? FileManager.default.removeItem(at: url) }
        guard (try? data.write(to: url)) != nil else { return nil }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 600, height: 600)
        guard let image = try? await generator.image(at: CMTime(seconds: 0.5, preferredTimescale: 600)).image else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.8)
    }

    private static func downscaled(_ source: CGImageSource, maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
