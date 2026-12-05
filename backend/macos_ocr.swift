import Foundation
import Vision
import ImageIO
import CoreGraphics
import PDFKit

func recognizeCGImage(_ cgImage: CGImage) throws -> [String] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
    try handler.perform([request])
    let observations = (request.results ?? []).sorted { a, b in
        let dy = abs(a.boundingBox.origin.y - b.boundingBox.origin.y)
        if dy > 0.018 {
            return a.boundingBox.origin.y > b.boundingBox.origin.y
        }
        return a.boundingBox.origin.x < b.boundingBox.origin.x
    }
    return observations.compactMap { $0.topCandidates(1).first?.string }
}

func renderPDFPageToCGImage(_ page: CGPDFPage) -> CGImage? {
    let rect = page.getBoxRect(.mediaBox)
    let scale: CGFloat = 2.0
    let width = max(Int(rect.width * scale), 600)
    let height = max(Int(rect.height * scale), 800)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return nil
    }
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    ctx.scaleBy(x: scale, y: scale)
    ctx.drawPDFPage(page)
    return ctx.makeImage()
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Missing input file path\n", stderr)
    exit(2)
}

let fileURL = URL(fileURLWithPath: args[1])
let ext = fileURL.pathExtension.lowercased()

if ext == "pdf" {
    if let doc = PDFDocument(url: fileURL) {
        let embedded = (doc.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if embedded.count >= 12 {
            print(embedded)
            exit(0)
        }
    }
    if let cgDoc = CGPDFDocument(fileURL as CFURL) {
        var allLines: [String] = []
        let pageCount = min(cgDoc.numberOfPages, 2)
        if pageCount >= 1 {
            for idx in 1...pageCount {
                if let page = cgDoc.page(at: idx),
                   let cg = renderPDFPageToCGImage(page),
                   let lines = try? recognizeCGImage(cg) {
                    allLines.append(contentsOf: lines)
                }
            }
        }
        print(allLines.joined(separator: "\n"))
        exit(0)
    }
}

guard let src = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
      let cgImage = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
    fputs("Unable to decode receipt image\n", stderr)
    exit(1)
}

do {
    let lines = try recognizeCGImage(cgImage)
    print(lines.joined(separator: "\n"))
} catch {
    fputs("OCR error: \(error.localizedDescription)\n", stderr)
    exit(1)
}
