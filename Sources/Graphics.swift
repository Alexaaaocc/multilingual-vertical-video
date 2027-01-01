import AVFoundation
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

func makeFont(_ name: String, size: CGFloat) -> CTFont {
    return CTFontCreateWithName(name as CFString, size, nil)
}

func clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double {
    return min(max(x, lo), hi)
}

func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
}

func loadCGImage(url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

func savePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else {
        stop("Cannot create PNG destination at \(url.path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { stop("Cannot save PNG") }
}

func drawLeftText(
    _ ctx: CGContext,
    text: String,
    x: CGFloat,
    centerY: CGFloat,
    font: CTFont,
    color: CGColor,
    kern: CGFloat = 0
) {
    var attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
        NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String): color,
    ]
    if kern != 0 {
        attrs[NSAttributedString.Key(rawValue: kCTKernAttributeName as String)] = kern
    }
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)
    let capH = CTFontGetCapHeight(font)
    let baselineY = centerY + capH / 2.0

    ctx.saveGState()
    ctx.translateBy(x: 0, y: baselineY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: x, y: 0)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawCenteredText(
    _ ctx: CGContext,
    text: String,
    centerX: CGFloat,
    centerY: CGFloat,
    font: CTFont,
    color: CGColor
) {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
        NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String): color,
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)
    let bounds = CTLineGetBoundsWithOptions(line, [])
    let capH = CTFontGetCapHeight(font)
    let drawX = centerX - bounds.width / 2.0 - bounds.origin.x
    let baselineY = centerY + capH / 2.0

    ctx.saveGState()
    ctx.translateBy(x: 0, y: baselineY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: drawX, y: 0)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawImageTopDown(_ ctx: CGContext, image: CGImage, rect: CGRect, cornerRadius: CGFloat = 0) {
    ctx.saveGState()
    if cornerRadius > 0 {
        let path = CGPath(
            roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        ctx.addPath(path)
        ctx.clip()
    }
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func drawTintedLogo(_ ctx: CGContext, maskImage: CGImage, rect: CGRect, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.clip(to: CGRect(x: 0, y: 0, width: rect.width, height: rect.height), mask: maskImage)
    ctx.setFillColor(color)
    ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func extractFrame(asset: AVAsset, at seconds: Double) -> CGImage {
    let gen = AVAssetImageGenerator(asset: asset)
    gen.appliesPreferredTrackTransform = true
    gen.requestedTimeToleranceBefore = .zero
    gen.requestedTimeToleranceAfter = .zero
    let time = CMTime(seconds: seconds, preferredTimescale: 600)
    do {
        return try gen.copyCGImage(at: time, actualTime: nil)
    } catch {
        stop("Failed to extract frame at \(seconds)s: \(error)")
    }
}

// MARK: - Sequential Video Frame Streamer
class SequentialFrameReader {
    private let reader: AVAssetReader
    private let output: AVAssetReaderTrackOutput
    private var currentImage: CGImage?
    private var nextImage: CGImage?
    private var nextTime: Double = -1.0
    private var finished = false

    init(asset: AVAsset) {
        guard let track = asset.tracks(withMediaType: .video).first else {
            stop("No video track found in source video")
        }
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            stop("Failed to create AVAssetReader: \(error)")
        }
        let settings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { stop("Cannot start reading video") }
        advance()
        currentImage = nextImage
        advance()
    }

    private func decode(_ sampleBuffer: CMSampleBuffer) -> (CGImage, Double)? {
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return nil }
        let pts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let w = CVPixelBufferGetWidth(pb)
        let h = CVPixelBufferGetHeight(pb)
        let bpr = CVPixelBufferGetBytesPerRow(pb)
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        let cs = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo =
            CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard
            let ctx = CGContext(
                data: base, width: w, height: h, bitsPerComponent: 8, bytesPerRow: bpr, space: cs,
                bitmapInfo: bitmapInfo),
            let img = ctx.makeImage()
        else { return nil }
        return (img, pts)
    }

    private func advance() {
        if finished { return }
        if let sb = output.copyNextSampleBuffer(), let (img, pts) = decode(sb) {
            nextImage = img
            nextTime = pts
        } else {
            if reader.status == .failed { stop("Source video failed to decode") }
            finished = true
            nextImage = nil
        }
    }

    func frame(at t: Double) -> CGImage {
        while !finished, let nImg = nextImage, nextTime <= t + 0.001 {
            currentImage = nImg
            advance()
        }
        guard let image = currentImage else { stop("Empty video frame") }
        return image
    }
}
