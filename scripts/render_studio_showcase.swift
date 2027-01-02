import Foundation
import CoreGraphics
import CoreText
import CoreImage
import ImageIO
import UniformTypeIdentifiers

// MARK: - Helpers

func clamp(_ x: CGFloat, _ lo: CGFloat = 0, _ hi: CGFloat = 1) -> CGFloat {
    return min(hi, max(lo, x))
}

func easeInOutCubic(_ t: CGFloat) -> CGFloat {
    let x = clamp(t)
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}

func easeOutCubic(_ t: CGFloat) -> CGFloat {
    let x = clamp(t)
    return 1 - pow(1 - x, 3)
}

func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    return a + (b - a) * clamp(t)
}

let cs = CGColorSpaceCreateDeviceRGB()

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    return CGColor(colorSpace: cs, components: [r / 255.0, g / 255.0, b / 255.0, a])!
}

func loadImage(_ path: String, monochrome: Bool = false) -> CGImage {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Failed to load image: \(path)")
    }
    if !monochrome { return img }
    let ci = CIImage(cgImage: img)
    let ctx = CIContext(options: nil)
    guard let mono = CIFilter(name: "CIPhotoEffectNoir", parameters: [kCIInputImageKey: ci])?.outputImage,
          let out = ctx.createCGImage(mono, from: mono.extent) else {
        return img
    }
    return out
}

func makeFont(_ name: String, size: CGFloat) -> CTFont {
    return CTFontCreateWithName(name as CFString, size, nil)
}

func drawText(_ ctx: CGContext, _ text: String, x: CGFloat, baselineY: CGFloat, font: CTFont, color: CGColor, align: String = "left", tracking: CGFloat = 0) {
    var attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
        NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String): color
    ]
    if tracking != 0 {
        attrs[NSAttributedString.Key(rawValue: kCTKernAttributeName as String)] = tracking
    }
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let bounds = CTLineGetBoundsWithOptions(line, [])
    var drawX = x
    if align == "center" { drawX = x - bounds.width / 2 }
    else if align == "right" { drawX = x - bounds.width }
    ctx.saveGState()
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: drawX, y: baselineY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func textWidth(_ text: String, font: CTFont, tracking: CGFloat = 0) -> CGFloat {
    var attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font
    ]
    if tracking != 0 {
        attrs[NSAttributedString.Key(rawValue: kCTKernAttributeName as String)] = tracking
    }
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    return CTLineGetBoundsWithOptions(line, []).width
}

func drawImageAspectFill(_ ctx: CGContext, _ img: CGImage, in rect: CGRect, scale: CGFloat = 1.0, offsetX: CGFloat = 0, offsetY: CGFloat = 0, alpha: CGFloat = 1.0) {
    let iw = CGFloat(img.width)
    let ih = CGFloat(img.height)
    let baseScale = max(rect.width / iw, rect.height / ih) * scale
    let dw = iw * baseScale
    let dh = ih * baseScale
    let dx = rect.midX - dw / 2 + offsetX
    let dy = rect.midY - dh / 2 + offsetY
    ctx.saveGState()
    ctx.clip(to: rect)
    ctx.setAlpha(alpha)
    ctx.draw(img, in: CGRect(x: dx, y: dy, width: dw, height: dh))
    ctx.restoreGState()
}

func drawLinearGradient(_ ctx: CGContext, in rect: CGRect, colors: [CGColor], locations: [CGFloat], start: CGPoint, end: CGPoint) {
    guard let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locations) else { return }
    ctx.saveGState()
    ctx.clip(to: rect)
    ctx.drawLinearGradient(grad, start: start, end: end, options: [])
    ctx.restoreGState()
}

func fillRoundedRect(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, fill: CGColor, stroke: CGColor? = nil, lineWidth: CGFloat = 1.0) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(fill)
    ctx.fillPath()
    if let s = stroke {
        ctx.addPath(path)
        ctx.setStrokeColor(s)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }
    ctx.restoreGState()
}

// MARK: - Load Assets

let assetDir = "/Users/f/.gemini/antigravity/scratch/github-refresh/multilingual-vertical-video/assets/studio"

let s1Imgs = [
    loadImage("\(assetDir)/s1_1_hero.jpg"),
    loadImage("\(assetDir)/s1_2_detail.jpg"),
    loadImage("\(assetDir)/s1_3_room.jpg"),
]
let s2Imgs = [
    loadImage("\(assetDir)/s2_1_studio.jpg"),
    loadImage("\(assetDir)/s2_2_film.jpg"),
    loadImage("\(assetDir)/s2_3_mono.jpg", monochrome: true),
]
let s3Sketch  = loadImage("\(assetDir)/s3_0_sketch.jpg")
let s3Natural = loadImage("\(assetDir)/s3_1_natural.jpg")
let s3Cinema  = loadImage("\(assetDir)/s3_2_cinema.jpg")
let s4Imgs = [
    loadImage("\(assetDir)/s4_1_sand.jpg"),
    loadImage("\(assetDir)/s4_2_sage.jpg"),
    loadImage("\(assetDir)/s4_3_obsidian.jpg"),
]

// MARK: - Minimalist Card Renderers (pure image + 1 interaction + minimal typography)

// Card 1: Carousel (EN) — Full-bleed photography + thin 3-bar progress + single crisp title
func drawCard1(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    let segDur: CGFloat = 3.0
    let idx = Int(floor(t / segDur)) % 3
    let nextIdx = (idx + 1) % 3
    let localT = t.truncatingRemainder(dividingBy: segDur)
    let transStart: CGFloat = 2.45
    let transP: CGFloat = localT > transStart ? easeInOutCubic((localT - transStart) / (segDur - transStart)) : 0.0

    let full = CGRect(x: 0, y: 0, width: w, height: h)
    let zoom1 = 1.0 + 0.04 * (localT / segDur)
    drawImageAspectFill(ctx, s1Imgs[idx], in: full, scale: zoom1, offsetX: -transP * 22, alpha: 1.0)
    if transP > 0.001 {
        drawImageAspectFill(ctx, s1Imgs[nextIdx], in: full, scale: 1.04 - 0.04 * transP, offsetX: (1 - transP) * 22, alpha: transP)
    }

    // Whisper-soft top & bottom scrims only
    drawLinearGradient(ctx, in: CGRect(x: 0, y: h - 72, width: w, height: 72),
                       colors: [rgba(16, 15, 14, 0.30), rgba(16, 15, 14, 0.0)],
                       locations: [0, 1],
                       start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h - 72))
    drawLinearGradient(ctx, in: CGRect(x: 0, y: 0, width: w, height: 118),
                       colors: [rgba(16, 15, 14, 0.56), rgba(16, 15, 14, 0.0)],
                       locations: [0, 1],
                       start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 118))

    // Top 3-segment thin progress bar
    let barY = h - 18
    let barPad: CGFloat = 16
    let barGap: CGFloat = 5
    let barW = (w - barPad * 2 - barGap * 2) / 3
    for i in 0..<3 {
        let bx = barPad + CGFloat(i) * (barW + barGap)
        fillRoundedRect(ctx, CGRect(x: bx, y: barY, width: barW, height: 2.0), radius: 1.0, fill: rgba(255, 255, 255, 0.30))
        let fillFrac: CGFloat = i < idx ? 1.0 : (i == idx ? clamp(localT / segDur) : 0.0)
        if fillFrac > 0 {
            fillRoundedRect(ctx, CGRect(x: bx, y: barY, width: barW * fillFrac, height: 2.0), radius: 1.0, fill: rgba(255, 255, 255, 0.94))
        }
    }

    // Single quiet bottom-left title — zero cards, zero subtitles, zero buttons
    let titles = ["MONO 01", "Milled dial.", "Quiet room."]
    let titleFont = makeFont("HelveticaNeue-Medium", size: 17)
    drawText(ctx, titles[idx], x: 18, baselineY: 26 + transP * 5, font: titleFont, color: rgba(255, 255, 255, 0.96 * (1.0 - transP)))
    if transP > 0.01 {
        drawText(ctx, titles[nextIdx], x: 18, baselineY: 26 - (1.0 - transP) * 5, font: titleFont, color: rgba(255, 255, 255, 0.96 * transP))
    }
}

// Card 2: Walkthrough (繁體中文) — Pure dark frame + large 74% photo + 3 two-character preset pills
func drawCard2(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    ctx.setFillColor(rgba(19, 20, 22, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

    let p1 = easeInOutCubic((t - 2.6) / 0.55)
    let p2 = easeInOutCubic((t - 5.6) / 0.55)
    let activeIdx = t < 2.6 ? 0 : (t < 5.6 ? 1 : 2)

    // Large, generous hero photo (takes ~76% of the card height)
    let photoRect = CGRect(x: 14, y: 92, width: w - 28, height: h - 108)
    let photoPath = CGPath(roundedRect: photoRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
    ctx.saveGState()
    ctx.addPath(photoPath)
    ctx.clip()
    drawImageAspectFill(ctx, s2Imgs[0], in: photoRect, scale: 1.02, alpha: 1.0)
    if p1 > 0.001 {
        drawImageAspectFill(ctx, s2Imgs[1], in: photoRect, scale: 1.02, alpha: p1)
    }
    if p2 > 0.001 {
        drawImageAspectFill(ctx, s2Imgs[2], in: photoRect, scale: 1.02, alpha: p2)
    }
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(photoPath)
    ctx.setStrokeColor(rgba(255, 255, 255, 0.08))
    ctx.setLineWidth(0.8)
    ctx.strokePath()
    ctx.restoreGState()

    // Bottom: ONLY 3 crisp two-character pills — zero headers, zero sliders, zero badges
    let pillNames = ["柔光", "底片", "黑白"]
    let pillGap: CGFloat = 8
    let pillW = (w - 28 - pillGap * 2) / 3
    let pillH: CGFloat = 34
    let pillY: CGFloat = 32
    var pillCenters: [CGPoint] = []

    for i in 0..<3 {
        let px = 14 + CGFloat(i) * (pillW + pillGap)
        let pr = CGRect(x: px, y: pillY, width: pillW, height: pillH)
        pillCenters.append(CGPoint(x: pr.midX, y: pr.midY))
        let isActive = (i == activeIdx)
        fillRoundedRect(ctx, pr, radius: 17,
                        fill: isActive ? rgba(246, 244, 239, 1.0) : rgba(34, 35, 39, 1.0),
                        stroke: isActive ? nil : rgba(255, 255, 255, 0.08), lineWidth: 0.7)
        drawText(ctx, pillNames[i], x: pr.midX, baselineY: pr.minY + 12.5,
                 font: makeFont("PingFangTC-Medium", size: 11.5),
                 color: isActive ? rgba(19, 20, 22, 1.0) : rgba(188, 186, 180, 0.9),
                 align: "center")
    }

    // Subtle touch indicator only during glide & tap
    var cursor = pillCenters[0]
    var cursorAlpha: CGFloat = 0.0
    if t >= 1.8 && t < 2.6 {
        let m = easeInOutCubic((t - 1.8) / 0.8)
        cursor = CGPoint(x: lerp(pillCenters[0].x + 14, pillCenters[1].x + 12, m),
                         y: lerp(pillCenters[0].y - 10, pillCenters[1].y - 10, m) - sin(m * .pi) * 6)
        cursorAlpha = clamp((t - 1.8) / 0.2)
    } else if t >= 2.6 && t < 3.2 {
        cursor = CGPoint(x: pillCenters[1].x + 12, y: pillCenters[1].y - 10)
        cursorAlpha = 1.0 - clamp((t - 2.85) / 0.35)
    } else if t >= 4.8 && t < 5.6 {
        let m = easeInOutCubic((t - 4.8) / 0.8)
        cursor = CGPoint(x: lerp(pillCenters[1].x + 12, pillCenters[2].x + 12, m),
                         y: lerp(pillCenters[1].y - 10, pillCenters[2].y - 10, m) - sin(m * .pi) * 6)
        cursorAlpha = clamp((t - 4.8) / 0.2)
    } else if t >= 5.6 && t < 6.2 {
        cursor = CGPoint(x: pillCenters[2].x + 12, y: pillCenters[2].y - 10)
        cursorAlpha = 1.0 - clamp((t - 5.85) / 0.35)
    }

    for clickT in [CGFloat(2.6), CGFloat(5.6)] {
        if t >= clickT && t < clickT + 0.45 {
            let rp = easeOutCubic((t - clickT) / 0.45)
            let r = 7 + rp * 13
            ctx.saveGState()
            ctx.addEllipse(in: CGRect(x: cursor.x - r, y: cursor.y - r, width: r * 2, height: r * 2))
            ctx.setStrokeColor(rgba(255, 255, 255, 0.78 * (1 - rp)))
            ctx.setLineWidth(1.3)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    if cursorAlpha > 0.01 {
        let dotR: CGFloat = 5.5
        fillRoundedRect(ctx, CGRect(x: cursor.x - dotR, y: cursor.y - dotR, width: dotR * 2, height: dotR * 2),
                        radius: dotR, fill: rgba(255, 255, 255, 0.92 * cursorAlpha), stroke: rgba(19, 20, 22, 0.4 * cursorAlpha), lineWidth: 1.0)
    }
}

// Card 3: Compare (日本語) — Pure ivory + top 2-tab toggle + huge Before/After wipe stage
func drawCard3(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    ctx.setFillColor(rgba(250, 249, 246, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

    // Top clean segmented toggle only
    let tabP = easeInOutCubic((t - 4.35) / 0.45)
    let segRect = CGRect(x: 24, y: h - 54, width: w - 48, height: 32)
    fillRoundedRect(ctx, segRect, radius: 16, fill: rgba(236, 234, 228, 1.0))
    let thumbW = (segRect.width - 6) / 2
    let thumbX = segRect.minX + 3 + thumbW * tabP
    fillRoundedRect(ctx, CGRect(x: thumbX, y: segRect.minY + 3, width: thumbW, height: segRect.height - 6),
                    radius: 13, fill: rgba(255, 255, 255, 1.0), stroke: rgba(20, 21, 24, 0.06), lineWidth: 0.7)
    drawText(ctx, "ナチュラル", x: segRect.minX + 3 + thumbW / 2, baselineY: segRect.minY + 11.5,
             font: makeFont("HiraginoSans-W6", size: 10.5),
             color: tabP < 0.5 ? rgba(20, 21, 24, 1.0) : rgba(128, 126, 120, 1.0), align: "center")
    drawText(ctx, "シネマ", x: segRect.minX + 3 + thumbW * 1.5, baselineY: segRect.minY + 11.5,
             font: makeFont("HiraginoSans-W6", size: 10.5),
             color: tabP >= 0.5 ? rgba(20, 21, 24, 1.0) : rgba(128, 126, 120, 1.0), align: "center")

    // Huge Before/After wipe stage (takes ~80% of the card — zero corner tags, zero bottom copy)
    let stageRect = CGRect(x: 14, y: 16, width: w - 28, height: h - 86)
    let stagePath = CGPath(roundedRect: stageRect, cornerWidth: 14, cornerHeight: 14, transform: nil)

    let wipeFrac: CGFloat
    if t < 2.2 {
        wipeFrac = lerp(0.84, 0.16, easeInOutCubic(t / 2.2))
    } else if t < 4.5 {
        wipeFrac = lerp(0.16, 0.76, easeInOutCubic((t - 2.2) / 2.3))
    } else if t < 7.2 {
        wipeFrac = lerp(0.76, 0.14, easeInOutCubic((t - 4.5) / 2.7))
    } else {
        wipeFrac = lerp(0.14, 0.52, easeInOutCubic((t - 7.2) / 1.8))
    }
    let splitX = stageRect.minX + stageRect.width * wipeFrac

    ctx.saveGState()
    ctx.addPath(stagePath)
    ctx.clip()

    drawImageAspectFill(ctx, s3Natural, in: stageRect, scale: 1.02, alpha: 1.0)
    if tabP > 0.001 {
        drawImageAspectFill(ctx, s3Cinema, in: stageRect, scale: 1.02, alpha: tabP)
    }

    ctx.saveGState()
    ctx.clip(to: CGRect(x: stageRect.minX, y: stageRect.minY, width: splitX - stageRect.minX, height: stageRect.height))
    drawImageAspectFill(ctx, s3Sketch, in: stageRect, scale: 1.02, alpha: 1.0)
    ctx.restoreGState()

    // Minimal crisp divider line + handle
    ctx.setFillColor(rgba(255, 255, 255, 0.96))
    ctx.fill(CGRect(x: splitX - 0.9, y: stageRect.minY, width: 1.8, height: stageRect.height))
    let handleR: CGFloat = 11
    fillRoundedRect(ctx, CGRect(x: splitX - handleR, y: stageRect.midY - handleR, width: handleR * 2, height: handleR * 2),
                    radius: handleR, fill: rgba(255, 255, 255, 0.96), stroke: rgba(20, 21, 24, 0.12), lineWidth: 0.7)
    drawText(ctx, "‹ ›", x: splitX, baselineY: stageRect.midY - 3.5, font: makeFont("HelveticaNeue-Bold", size: 10), color: rgba(20, 21, 24, 0.82), align: "center")

    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(stagePath)
    ctx.setStrokeColor(rgba(20, 21, 24, 0.07))
    ctx.setLineWidth(0.8)
    ctx.strokePath()
    ctx.restoreGState()
}

// Card 4: Custom (한국어) — Pure quiet minimalism: 1 color name + floating headphones + 3 swatches
func drawCard4(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    // Match exact studio backdrop tone so there is zero visible frame seam
    ctx.setFillColor(rgba(246, 245, 241, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

    let segDur: CGFloat = 3.0
    let idx = Int(floor(t / segDur)) % 3
    let nextIdx = (idx + 1) % 3
    let localT = t.truncatingRemainder(dividingBy: segDur)
    let transStart: CGFloat = 2.45
    let transP: CGFloat = localT > transStart ? easeInOutCubic((localT - transStart) / (segDur - transStart)) : 0.0

    // Large centered floating headphones with generous breathing room
    let heroSize: CGFloat = 252
    let heroRect = CGRect(x: (w - heroSize) / 2, y: 152, width: heroSize, height: heroSize)
    let heroPath = CGPath(roundedRect: heroRect, cornerWidth: 18, cornerHeight: 18, transform: nil)
    let scale = 1.0 + 0.022 * sin(clamp(localT / segDur) * .pi)
    ctx.saveGState()
    ctx.addPath(heroPath)
    ctx.clip()
    drawImageAspectFill(ctx, s4Imgs[idx], in: heroRect, scale: scale, alpha: 1.0)
    if transP > 0.001 {
        drawImageAspectFill(ctx, s4Imgs[nextIdx], in: heroRect, scale: scale, alpha: transP)
    }
    ctx.restoreGState()

    // Single quiet Korean color name — zero subtitles, zero brand headers
    let names = ["샌드", "세이지", "옵시디언"]
    let nameFont = makeFont("AppleSDGothicNeo-SemiBold", size: 15)
    drawText(ctx, names[idx], x: w / 2, baselineY: 96, font: nameFont, color: rgba(20, 21, 24, 1.0 - transP), align: "center")
    if transP > 0.01 {
        drawText(ctx, names[nextIdx], x: w / 2, baselineY: 96, font: nameFont, color: rgba(20, 21, 24, transP), align: "center")
    }

    let swatchColors = [
        rgba(214, 203, 187, 1.0),
        rgba(128, 141, 127, 1.0),
        rgba(38, 39, 43, 1.0)
    ]
    let swR: CGFloat = 10.5
    let swGap: CGFloat = 38
    let startX = w / 2 - swGap
    let swY: CGFloat = 52

    for i in 0..<3 {
        let cx = startX + CGFloat(i) * swGap
        fillRoundedRect(ctx, CGRect(x: cx - swR, y: swY - swR, width: swR * 2, height: swR * 2),
                        radius: swR, fill: swatchColors[i], stroke: rgba(20, 21, 24, 0.14), lineWidth: 0.7)
    }

    let ringX = lerp(startX + CGFloat(idx) * swGap, startX + CGFloat(nextIdx) * swGap, transP)
    let ringR: CGFloat = 15.0
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: ringX - ringR, y: swY - ringR, width: ringR * 2, height: ringR * 2))
    ctx.setStrokeColor(rgba(20, 21, 24, 0.85))
    ctx.setLineWidth(1.5)
    ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - Composite Full 4x4 Gallery Frame

let cardW: CGFloat = 270
let cardH: CGFloat = 480
let marginX: CGFloat = 24
let gapX: CGFloat = 24
let topBarH: CGFloat = 56
let bottomPad: CGFloat = 24
let logicalW: CGFloat = marginX * 2 + cardW * 4 + gapX * 3 // 1200
let logicalH: CGFloat = topBarH + cardH + bottomPad         // 560

let headers: [(String, String)] = [
    ("Carousel", "EN"),
    ("Walkthrough", "繁體中文"),
    ("Compare", "日本語"),
    ("Custom", "한국어")
]

func renderCompositeFrame(t: CGFloat, scale: CGFloat) -> CGImage {
    let pw = Int(logicalW * scale)
    let ph = Int(logicalH * scale)
    guard let ctx = CGContext(
        data: nil, width: pw, height: ph, bitsPerComponent: 8,
        bytesPerRow: pw * 4, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("Context failed") }

    ctx.interpolationQuality = .high
    ctx.scaleBy(x: scale, y: scale)

    ctx.setFillColor(rgba(250, 249, 246, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: logicalW, height: logicalH))

    let titleFont = makeFont("HelveticaNeue-Medium", size: 13)
    let pillFont = makeFont("PingFangSC-Regular", size: 11)

    for idx in 0..<4 {
        let x = marginX + CGFloat(idx) * (cardW + gapX)
        let cardRect = CGRect(x: x, y: bottomPad, width: cardW, height: cardH)
        let labelY = bottomPad + cardH + 20

        drawText(ctx, headers[idx].0, x: x + 2, baselineY: labelY, font: titleFont, color: rgba(20, 21, 24, 0.92))
        let pText = headers[idx].1
        drawText(ctx, pText, x: x + cardW - 2, baselineY: labelY, font: pillFont, color: rgba(120, 118, 112, 1.0), align: "right")

        let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 16, cornerHeight: 16, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -5), blur: 16, color: rgba(20, 21, 24, 0.10))
        ctx.addPath(cardPath)
        ctx.setFillColor(rgba(250, 249, 246, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(cardPath)
        ctx.clip()
        ctx.translateBy(x: cardRect.minX, y: cardRect.minY)
        switch idx {
        case 0: drawCard1(ctx, t: t, w: cardW, h: cardH)
        case 1: drawCard2(ctx, t: t, w: cardW, h: cardH)
        case 2: drawCard3(ctx, t: t, w: cardW, h: cardH)
        default: drawCard4(ctx, t: t, w: cardW, h: cardH)
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(cardPath)
        ctx.setStrokeColor(rgba(20, 21, 24, 0.08))
        ctx.setLineWidth(1.0)
        ctx.strokePath()
        ctx.restoreGState()
    }

    return ctx.makeImage()!
}

func saveImage(_ img: CGImage, to path: String, type: UTType, quality: CGFloat = 0.92) {
    guard let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, type.identifier as CFString, 1, nil) else {
        fatalError("Could not create destination \(path)")
    }
    let opts: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
    CGImageDestinationAddImage(dest, img, opts as CFDictionary)
    CGImageDestinationFinalize(dest)
}

// MARK: - Main Export

let repoDemos = "/Users/f/.gemini/antigravity/scratch/github-refresh/multilingual-vertical-video/demos"
let profileShowcase = "/Users/f/.gemini/antigravity/scratch/github-refresh/Alexaaaocc/showcase"
let scratchOut = "/Users/f/.gemini/antigravity/brain/1b37f6e8-82a6-4983-8195-c123269abd66/scratch/v916_min"
try? FileManager.default.createDirectory(atPath: scratchOut, withIntermediateDirectories: true)

let layoutsHi = renderCompositeFrame(t: 4.8, scale: 2.0)
saveImage(layoutsHi, to: "\(repoDemos)/layouts.jpg", type: .jpeg, quality: 0.92)
saveImage(layoutsHi, to: "\(scratchOut)/preview_min.png", type: .png)

let outGif = "\(repoDemos)/templates_showcase.gif"
let fps: Double = 10.0
let totalSeconds: Double = 9.0
let totalFrames = Int(fps * totalSeconds)

guard let gifDest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outGif) as CFURL, UTType.gif.identifier as CFString, totalFrames, nil) else {
    fatalError("Could not create GIF destination")
}
CGImageDestinationSetProperties(gifDest, [
    kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
] as CFDictionary)

let frameProps: [CFString: Any] = [
    kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFDelayTime: 1.0 / fps,
        kCGImagePropertyGIFUnclampedDelayTime: 1.0 / fps
    ]
]

for f in 0..<totalFrames {
    let t = CGFloat(Double(f) / fps)
    let img = renderCompositeFrame(t: t, scale: 0.85)
    CGImageDestinationAddImage(gifDest, img, frameProps as CFDictionary)
}
guard CGImageDestinationFinalize(gifDest) else { fatalError("GIF finalize failed") }
try? FileManager.default.removeItem(atPath: "\(profileShowcase)/vertical_templates.gif")
try? FileManager.default.copyItem(atPath: outGif, toPath: "\(profileShowcase)/vertical_templates.gif")
print("SUCCESS:", outGif)
