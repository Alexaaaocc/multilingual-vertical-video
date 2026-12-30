import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AVFoundation
import AppKit

// ============================================================================
// VerticalEngine.swift — Native macOS 9:16 (1080x1920 @ 60fps) Multilingual
// Showcase Renderer with CJK/Latin Line-Wrap & Social Safe-Zone Guardrails
// ============================================================================

let VW = 1080, VH = 1920, VFPS = 60
let DURATION: Double = 6.00
let TOTAL_FRAMES = Int(round(DURATION * Double(VFPS)))
let vcs = CGColorSpaceCreateDeviceRGB()

func vrgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: vcs, components: [r/255, g/255, b/255, a])!
}
func vrrect(_ r: CGRect, _ rad: CGFloat) -> CGPath {
    let cr = min(rad, min(r.width, r.height) / 2)
    return CGPath(roundedRect: r, cornerWidth: cr, cornerHeight: cr, transform: nil)
}
func vfillRR(_ ctx: CGContext, _ r: CGRect, _ rad: CGFloat, _ col: CGColor) {
    ctx.saveGState(); ctx.addPath(vrrect(r, rad)); ctx.setFillColor(col); ctx.fillPath(); ctx.restoreGState()
}
func vstrokeRR(_ ctx: CGContext, _ r: CGRect, _ rad: CGFloat, _ col: CGColor, _ lw: CGFloat = 1.2) {
    ctx.saveGState(); ctx.addPath(vrrect(r, rad)); ctx.setStrokeColor(col); ctx.setLineWidth(lw); ctx.strokePath(); ctx.restoreGState()
}

let locales = ["en", "zhtw", "ja", "ko"]
let canvas = CGRect(x: 0, y: 0, width: VW, height: VH)

func artwork(_ name: String) -> CGImage {
    let url = URL(fileURLWithPath: "assets/\(name).jpg")
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    else { fatalError("Missing \(name).jpg. Run the renderer from the repository root.") }
    return image
}

let speaker = artwork("vert_en_speaker")
let before = artwork("desk_before"), after = artwork("desk_after")
let lens = artwork("vert_ja_camera"), perfume = artwork("vert_ko_fragrance")

func photo(_ c: CGContext, _ img: CGImage, _ box: CGRect, radius: CGFloat = 0) {
    let ratio = max(box.width / CGFloat(img.width), box.height / CGFloat(img.height))
    let w = CGFloat(img.width) * ratio, h = CGFloat(img.height) * ratio
    c.saveGState()
    c.addPath(vrrect(box, radius)); c.clip()
    c.translateBy(x: box.midX, y: box.midY); c.scaleBy(x: 1, y: -1)
    c.interpolationQuality = .high
    c.draw(img, in: CGRect(x: -w/2, y: -h/2, width: w, height: h))
    c.restoreGState()
}

func smooth(_ t: Double, _ a: Double, _ b: Double) -> CGFloat {
    let v = min(1, max(0, (t-a)/(b-a)))
    return v * v * (3 - 2*v)
}

func textW(_ s: String, _ font: CTFont) -> CGFloat {
    guard !s.isEmpty else { return 0 }
    return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: font])), nil, nil, nil))
}

func drawVText(_ ctx: CGContext, _ s: String, x: CGFloat, cy: CGFloat, font: CTFont, color: CGColor, align: NSTextAlignment = .left) {
    guard !s.isEmpty else { return }
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color]))
    let w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let capH = CTFontGetCapHeight(font)
    let dx = align == .center ? x - w/2 : (align == .right ? x - w : x)
    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = CGPoint(x: dx, y: cy + capH/2)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

// Locale-aware line wrapper (Word-wrap for Latin/Korean spaces, Character-cluster wrap for Chinese/Japanese with punctuation kinsoku guard)
func wrapLocaleText(_ text: String, font: CTFont, maxWidth: CGFloat, isCJK: Bool) -> [String] {
    let noStart: Set<Character> = ["，", "。", "、", "：", "；", "）", "」", ",", "."]
    if !isCJK || text.contains(" ") && text.filter({ $0 == " " }).count >= 4 {
        let words = text.split(separator: " ").map(String.init)
        var lines: [String] = [], cur = ""
        for w in words {
            let cand = cur.isEmpty ? w : "\(cur) \(w)"
            if textW(cand, font) <= maxWidth || cur.isEmpty { cur = cand }
            else { lines.append(cur); cur = w }
        }
        if !cur.isEmpty { lines.append(cur) }
        return lines
    } else {
        var lines: [String] = [], cur = ""
        for ch in text {
            let cand = cur + String(ch)
            if textW(cand, font) > maxWidth && !cur.isEmpty && !noStart.contains(ch) {
                lines.append(cur); cur = String(ch)
            } else {
                cur = cand
            }
        }
        if !cur.isEmpty { lines.append(cur) }
        return lines
    }
}

func type(_ c: CGContext, _ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat,
          _ color: CGColor, _ face: String, _ align: NSTextAlignment = .left) {
    let font = CTFontCreateWithName(face as CFString, size, nil)
    let lines = wrapLocaleText(s, font: font, maxWidth: 960, isCJK: face.hasPrefix("PingFang") || face.hasPrefix("Hiragino"))
    if lines.count > 1 {
        for (i, line) in lines.enumerated() {
            type(c, line, x, y + CGFloat(i) * size * 1.18, size, color, face, align)
        }
        return
    }
    let width = textW(s, font)
    let x0 = align == .center ? x - width / 2 : (align == .right ? x - width : x)
    let right: CGFloat = y + size / 2 >= 1180 ? 940 : 1040
    precondition(x0 >= 38 && x0 + width <= right && y - size / 2 >= 96 && y + size / 2 <= 1720,
                 "Text outside safe area: \(s) at \(x0) + \(width)")
    drawVText(c, s, x: x, cy: y, font: font, color: color, align: align)
}

func rule(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ color: CGColor) {
    c.setStrokeColor(color); c.setLineWidth(width)
    c.move(to: a); c.addLine(to: b); c.strokePath()
}

let mono = "Menlo-Bold"
let paper = vrgba(249, 246, 237), charcoal = vrgba(30, 30, 27)
func sound(_ c: CGContext, _ t: Double) {
    let amber = vrgba(255, 155, 78)
    vfillRR(c, canvas, 0, vrgba(17,16,15))
    type(c, "AUDIO     /     01", 64, 155, 35, amber, mono)
    type(c, "Sound", 52, 332, 224, paper, "HelveticaNeue-Bold")
    type(c, "in focus.", 52, 529, 224, paper, "HelveticaNeue-Bold")
    let inset = 55 - 32 * (1 - cos(t * .pi / 3)) / 2
    photo(c, speaker, CGRect(x: inset, y: 678, width: 1080 - 2*inset, height: 742), radius: 32)
    let count = 65
    for i in 0..<count {
        let x = Double(i) / Double(count-1)
        let wave = sin(t * 2 * .pi + 13 * x) * cos(t * .pi + 7 * x)
        let h = 12 + 130 * sin(.pi*x) * (0.12 + abs(wave))
        vfillRR(c, CGRect(x: 68 + 13 * Double(i), y: 1550 - h/2, width: 7, height: h), 3, amber)
    }
    type(c, "TUBE SPEAKER    /    STUDY 01", 66, 1682, 30, paper, mono)
}

func room(_ c: CGContext, _ t: Double) {
    let green = vrgba(31, 74, 55), red = vrgba(169, 62, 27)
    let p = smooth(t, 1.25, 3.20) - smooth(t, 4.7, 5.95)
    vfillRR(c, canvas, 0, paper)
    type(c, "居家研究室    /    02", 62, 158, 40, green, "PingFangTC-Semibold")
    type(c, "換一盞燈", 54, 337, 158, green, "PingFangTC-Semibold")
    type(c, "換個心情。", 55, 520, 158, green, "PingFangTC-Semibold")
    let box = CGRect(x: 52, y: 675, width: 976, height: 805)
    // Both photos share one fixed registration. Slide the boundary over the desk.
    let edge = 936 - 800 * p
    c.saveGState()
    c.addPath(vrrect(box, 14)); c.clip()
    let imageRect = CGRect(x: -315, y: 675, width: 1432, height: 805)
    photo(c, before, imageRect)
    c.saveGState(); c.clip(to: CGRect(x: edge, y: 675, width: 1080, height: 805))
    photo(c, after, imageRect); c.restoreGState()
    rule(c, CGPoint(x: edge, y: 675), CGPoint(x: edge, y: 1480), 6, paper)
    c.setFillColor(paper); c.fillEllipse(in: CGRect(x: edge-50, y: 1026, width: 100, height: 100))
    for sign in [-1.0, 1.0] {
        for d in [-1.0, 1.0] {
            rule(c, CGPoint(x: edge + sign*28, y: 1076), CGPoint(x: edge+sign*12, y: 1076+d*16), 6, green)
        }
    }
    c.restoreGState()
    type(c, "改造前", 62, 1592, 54, green, "PingFangTC-Semibold")
    type(c, "改造後", 919, 1592, 54, red, "PingFangTC-Semibold", .right)
    vfillRR(c, CGRect(x: 276, y: 1587, width: 421, height: 7), 3, vrgba(206,203,188))
    vfillRR(c, CGRect(x: 276, y: 1587, width: 421*p, height: 7), 3, red)
}

func optics(_ c: CGContext, _ t: Double) {
    let ice = vrgba(117,229,234)
    vfillRR(c, canvas, 0, vrgba(17,23,28))
    photo(c, lens, CGRect(x: 0, y: 390, width: 1080, height: 1080))
    type(c, "光学図鑑", 55, 207, 127, paper, "HiraginoSans-W6")
    type(c, "03", 1000, 209,  90, ice, mono, .right)
    type(c, "レンズの中をのぞく。", 65, 339, 46, ice, "HiraginoSans-W3")
    let p = smooth(t,0.65,2.75) - smooth(t,3.50,5.65)
    let cx = 242 + 537 * p, cy = 1010 - 145 * p
    let loupe = CGRect(x: cx - 152, y: cy - 152, width: 304, height: 304)
    c.saveGState(); c.addEllipse(in: loupe); c.clip()
    photo(c, lens, CGRect(x: -cx * 0.85, y: 390 - (cy - 390)*0.85, width: 1998, height: 1998))
    c.restoreGState()
    c.setLineWidth(5); c.setStrokeColor(ice); c.strokeEllipse(in: loupe)
    for k in 0..<60 {
        let a = Double(k) * .pi / 30 + t * .pi / 3
        let length = k % 5 == 0 ? 188.0 : 173.0
        rule(c, CGPoint(x: cx + cos(a)*161, y: cy + sin(a)*161),
             CGPoint(x: cx + cos(a)*length, y: cy + sin(a)*length), k % 5 == 0 ? 4 : 2, ice)
    }
    type(c, "前玉", 64, 1592, 52, paper, "HiraginoSans-W6")
    type(c, "後玉", 905, 1592, 52, paper, "HiraginoSans-W6", .right)
    for i in 0...40 {
        let x = 225.0 + 13.1 * Double(i)
        let h = i % 5 == 0 ? 26.0 : 12.0
        rule(c, CGPoint(x:x, y:1592-h), CGPoint(x:x, y:1592+h), 4, ice)
    }
    let x = 225 + 524*p
    rule(c, CGPoint(x:x, y:1536), CGPoint(x:x, y:1648), 10, paper)
}

func scent(_ c: CGContext, _ t: Double) {
    let ink = vrgba(71, 51, 77)
    photo(c, perfume, canvas)
    let p = 0.5 - 0.5 * cos(t * .pi/3)
    type(c, "Soft light", 540, 271, 190, ink, "Baskerville-Italic", .center)
    type(c, "빛으로 빚은 향", 540, 470, 64, ink, "AppleSDGothicNeo-Regular", .center)
    // Two counter-rotating glints travel on a parametric oval around the bottle.
    c.saveGState()
    c.translateBy(x: 540, y: 950); c.rotate(by: -0.34 + 0.14*p)
    c.setStrokeColor(vrgba(255,255,255,0.88)); c.setLineWidth(4)
    c.strokeEllipse(in: CGRect(x:-474, y:-312, width:948, height:624))
    for i in 0...1 {
        let a = t * .pi/3 * (i == 0 ? 1 : -1) + Double(i) * .pi
        let x = cos(a)*474, y = sin(a)*312
        let star = CGMutablePath()
        for j in 0..<8 {
            let r = j % 2 == 0 ? 37.0 : 10.0
            let pt = CGPoint(x:x + r*cos(Double(j) * .pi/4), y:y + r*sin(Double(j) * .pi/4))
            if j == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
        }
        star.closeSubpath(); c.addPath(star); c.setFillColor(vrgba(255,255,255)); c.fillPath()
    }
    c.restoreGState()
    let words = ["부드러운 빛", "은은한 잔향", "투명한 순간"]
    let phases = [smooth(t,0.0,0.42) - smooth(t,1.64,2.0),
                  smooth(t,2.0,2.42) - smooth(t,3.64,4.0),
                  smooth(t,4.0,4.42) - smooth(t,5.64,6.0)]
    for (word, a) in zip(words, phases) where a > 0 {
        c.saveGState(); c.setAlpha(a)
        type(c, word, 540, 1540 + (1-a)*45, 70, ink, "AppleSDGothicNeo-SemiBold", .center)
        c.restoreGState()
    }
    type(c, "EAU DE PARFUM    /    04", 540, 1680, 28, ink, mono, .center)
}

func drawVerticalFrame(_ c: CGContext, spec: String, t: Double, showSafeZone: Bool) {
    switch spec {
    case "en": sound(c,t)
    case "zhtw": room(c,t)
    case "ja": optics(c,t)
    case "ko": scent(c,t)
    default: preconditionFailure("Unknown locale")
    }
    if showSafeZone {
        c.setFillColor(vrgba(239,68,68,0.26))
        c.fill(CGRect(x:0,y:0,width:1080,height:96))
        c.fill(CGRect(x:0,y:1720,width:1080,height:200))
        c.fill(CGRect(x:940,y:1180,width:140,height:540))
    }
}

func renderLocale(_ spec: String, outDir: String, demoDir: String, showSafeZone: Bool) {
    let mp4Path = "\(outDir)/showcase_\(spec).mp4"
    let gifPath = "\(demoDir)/vertical_\(spec).gif"
    try? FileManager.default.removeItem(atPath: mp4Path)

    let writer = try! AVAssetWriter(outputURL: URL(fileURLWithPath: mp4Path), fileType: .mp4)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: VW, AVVideoHeightKey: VH,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 18_000_000,
            AVVideoMaxKeyFrameIntervalKey: 120,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
        ]
    ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: VW, kCVPixelBufferHeightKey as String: VH
    ])
    writer.add(input); guard writer.startWriting() else { fatalError("Unable to start writer") }; writer.startSession(atSourceTime: .zero)
    let pool = adaptor.pixelBufferPool!

    let gw = 324, gh = 576, gifStep = 5
    let gifDest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: gifPath) as CFURL, UTType.gif.identifier as CFString, (spec == "reel" ? locales.count : 1) * TOTAL_FRAMES / gifStep, nil)!
    CGImageDestinationSetProperties(gifDest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    let frameCount = spec == "reel" ? TOTAL_FRAMES * locales.count : TOTAL_FRAMES
    for f in 0..<frameCount {
        autoreleasepool {
            while !input.isReadyForMoreMediaData { precondition(writer.status == .writing); Thread.sleep(forTimeInterval: 0.002) }
            var pbOpt: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOpt)
            guard let pb = pbOpt else { fatalError("Pixel buffer unavailable") }
            CVPixelBufferLockBaseAddress(pb, [])
            let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb)!, width: VW, height: VH, bitsPerComponent: 8,
                                bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: vcs,
                                bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
            ctx.translateBy(x: 0, y: CGFloat(VH)); ctx.scaleBy(x: 1, y: -1)
            let localFrame = f % TOTAL_FRAMES
            let t = Double(localFrame) / Double(VFPS)
            let index = f / TOTAL_FRAMES
            drawVerticalFrame(ctx, spec: spec == "reel" ? locales[index] : spec, t: t, showSafeZone: showSafeZone)
            if spec == "reel" && t > DURATION - 0.55 {
                let progress = smooth(t, DURATION - 0.55, DURATION)
                ctx.saveGState()
                ctx.translateBy(x: 0, y: canvas.height * (1 - progress))
                drawVerticalFrame(ctx, spec: locales[(index + 1) % locales.count], t: 0, showSafeZone: showSafeZone)
                ctx.restoreGState()
            }

            if f % gifStep == 0, let fullImg = ctx.makeImage() {
                // GIF durations are whole centiseconds. Preserve the six-second loop.
                let ticks = ((f + gifStep) * 100 / VFPS) - (f * 100 / VFPS)
                let gifProps = [kCGImagePropertyGIFDictionary: [
                    kCGImagePropertyGIFDelayTime: Double(ticks) / 100
                ]] as CFDictionary
                let gctx = CGContext(data: nil, width: gw, height: gh, bitsPerComponent: 8, bytesPerRow: 0,
                                     space: vcs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                gctx.interpolationQuality = .high
                gctx.draw(fullImg, in: CGRect(x: 0, y: 0, width: gw, height: gh))
                if let gImg = gctx.makeImage() { CGImageDestinationAddImage(gifDest, gImg, gifProps) }
            }
            CVPixelBufferUnlockBaseAddress(pb, [])
            guard adaptor.append(pb, withPresentationTime: CMTime(value: Int64(f), timescale: Int32(VFPS))) else { fatalError("Frame encode failed") }
        }
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0); writer.finishWriting { sem.signal() }; sem.wait()
    guard writer.status == .completed, CGImageDestinationFinalize(gifDest) else { fatalError("Export failed") }
    print("[VerticalEngine OK] \(spec) -> \(mp4Path) + \(gifPath)")
}

let args = CommandLine.arguments
let showSafe = args.contains("--safe-zone")
let reel = args.contains("--reel")
var selected = reel ? ["reel"] : locales
if let index = args.firstIndex(of: "--locale") {
    guard !reel, index+1 < args.count, locales.contains(args[index+1]) else {
        fputs("Expected --locale en|zhtw|ja|ko\n", stderr)
        exit(2)
    }
    selected = [args[index+1]]
}
let destination = showSafe ? "output/qa" : "output"
let gifDir = showSafe || reel ? destination : "demos"
for dir in [destination, gifDir] {
    try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
}
for spec in selected {
    renderLocale(spec, outDir: destination, demoDir: gifDir, showSafeZone: showSafe)
}
