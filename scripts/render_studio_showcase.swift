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

// MARK: - Card Renderers (drawn in local 270x480 coordinate space, scaled by `S`)

// Card 1: Carousel (EN) — Full-bleed studio photography + glassmorphic spec card + progress bar
func drawCard1(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    let segDur: CGFloat = 3.0
    let idx = Int(floor(t / segDur)) % 3
    let nextIdx = (idx + 1) % 3
    let localT = t.truncatingRemainder(dividingBy: segDur)
    let transStart: CGFloat = 2.45
    let transP: CGFloat = localT > transStart ? easeInOutCubic((localT - transStart) / (segDur - transStart)) : 0.0

    let full = CGRect(x: 0, y: 0, width: w, height: h)
    // Current photo with subtle Ken Burns
    let zoom1 = 1.0 + 0.045 * (localT / segDur)
    drawImageAspectFill(ctx, s1Imgs[idx], in: full, scale: zoom1, offsetX: -transP * 24, alpha: 1.0)
    if transP > 0.001 {
        drawImageAspectFill(ctx, s1Imgs[nextIdx], in: full, scale: 1.04 - 0.04 * transP, offsetX: (1 - transP) * 24, alpha: transP)
    }

    // Subtle top & bottom gradient scrims
    drawLinearGradient(ctx, in: CGRect(x: 0, y: h - 96, width: w, height: 96),
                       colors: [rgba(18, 17, 15, 0.42), rgba(18, 17, 15, 0.0)],
                       locations: [0, 1],
                       start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h - 96))
    drawLinearGradient(ctx, in: CGRect(x: 0, y: 0, width: w, height: 220),
                       colors: [rgba(16, 15, 14, 0.72), rgba(16, 15, 14, 0.0)],
                       locations: [0, 1],
                       start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 220))

    // Top 3-segment story progress bar
    let barY = h - 18
    let barPad: CGFloat = 16
    let barGap: CGFloat = 5
    let barW = (w - barPad * 2 - barGap * 2) / 3
    for i in 0..<3 {
        let bx = barPad + CGFloat(i) * (barW + barGap)
        fillRoundedRect(ctx, CGRect(x: bx, y: barY, width: barW, height: 2.2), radius: 1.1, fill: rgba(255, 255, 255, 0.32))
        let fillFrac: CGFloat = i < idx ? 1.0 : (i == idx ? clamp(localT / segDur) : 0.0)
        if fillFrac > 0 {
            fillRoundedRect(ctx, CGRect(x: bx, y: barY, width: barW * fillFrac, height: 2.2), radius: 1.1, fill: rgba(255, 255, 255, 0.95))
        }
    }

    // Top brand & index
    drawText(ctx, "MONO 01", x: 16, baselineY: h - 38, font: makeFont("HelveticaNeue-Bold", size: 11), color: rgba(255, 255, 255, 0.95), tracking: 1.4)
    drawText(ctx, String(format: "0%d / 03", idx + 1), x: w - 16, baselineY: h - 38, font: makeFont("HelveticaNeue-Medium", size: 10), color: rgba(255, 255, 255, 0.78), align: "right", tracking: 0.6)

    // Bottom floating glass card
    let cardRect = CGRect(x: 14, y: 16, width: w - 28, height: 112)
    fillRoundedRect(ctx, cardRect, radius: 14, fill: rgba(20, 19, 18, 0.68), stroke: rgba(255, 255, 255, 0.16), lineWidth: 0.8)

    let slides: [(String, String, String)] = [
        ("ACOUSTIC ARCHITECTURE", "Sculpted aluminum.", "Woven wool grille & brass dial."),
        ("TACTILE PRECISION", "Milled to the micron.", "Diamond-knurled volume ring."),
        ("LIVING SPACE", "Designed to belong.", "Warm sound in matte silver.")
    ]
    let cur = slides[idx]
    let nxt = slides[nextIdx]

    func drawSlideCopy(_ item: (String, String, String), alpha: CGFloat, dy: CGFloat) {
        if alpha <= 0.01 { return }
        drawText(ctx, item.0, x: cardRect.minX + 14, baselineY: cardRect.maxY - 24 + dy, font: makeFont("HelveticaNeue-Medium", size: 8.5), color: rgba(235, 224, 205, 0.88 * alpha), tracking: 1.2)
        drawText(ctx, item.1, x: cardRect.minX + 14, baselineY: cardRect.maxY - 46 + dy, font: makeFont("HelveticaNeue-Bold", size: 16), color: rgba(255, 255, 255, 0.98 * alpha))
        drawText(ctx, item.2, x: cardRect.minX + 14, baselineY: cardRect.maxY - 64 + dy, font: makeFont("HelveticaNeue", size: 10.5), color: rgba(255, 255, 255, 0.76 * alpha))
    }

    drawSlideCopy(cur, alpha: 1.0 - transP, dy: transP * 6)
    drawSlideCopy(nxt, alpha: transP, dy: (1.0 - transP) * -6)

    // CTA pill inside bottom of glass card
    let ctaRect = CGRect(x: cardRect.minX + 14, y: cardRect.minY + 12, width: cardRect.width - 28, height: 26)
    fillRoundedRect(ctx, ctaRect, radius: 13, fill: rgba(250, 248, 243, 0.95))
    drawText(ctx, "Explore MONO 01  →", x: ctaRect.midX, baselineY: ctaRect.minY + 9, font: makeFont("HelveticaNeue-Bold", size: 10), color: rgba(20, 21, 24, 1.0), align: "center", tracking: 0.3)
}

// Card 2: Walkthrough (繁體中文) — Sleek dark-mode AI lighting editor with smooth cursor tap & live sliders
func drawCard2(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    // Rich obsidian background
    ctx.setFillColor(rgba(19, 20, 22, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

    // Top bar
    drawText(ctx, "LUMEN", x: 16, baselineY: h - 26, font: makeFont("HelveticaNeue-Bold", size: 10.5), color: rgba(245, 243, 238, 0.92), tracking: 1.6)
    drawText(ctx, "棚拍調光", x: w - 16, baselineY: h - 26, font: makeFont("PingFangTC-Medium", size: 10), color: rgba(168, 165, 160, 0.9), align: "right")

    // Preset schedule:
    // 0.0 - 2.6: preset 0 (柔光棚拍)
    // 2.6 - 5.6: preset 1 (底片暖調)
    // 5.6 - 9.0: preset 2 (極簡黑白)
    let p1 = easeInOutCubic((t - 2.6) / 0.55)
    let p2 = easeInOutCubic((t - 5.6) / 0.55)
    let activeIdx = t < 2.6 ? 0 : (t < 5.6 ? 1 : 2)

    // Upper hero preview card
    let photoRect = CGRect(x: 14, y: 204, width: w - 28, height: 234)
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
    // Subtle hairline border around photo
    ctx.saveGState()
    ctx.addPath(photoPath)
    ctx.setStrokeColor(rgba(255, 255, 255, 0.10))
    ctx.setLineWidth(0.8)
    ctx.strokePath()
    ctx.restoreGState()

    // Small status badge top-left inside photo
    let badgeLabels = ["RAW · 自然柔光", "PORTRA 400 · 暖調", "MONOCHROME · 高對比"]
    let badgeText = badgeLabels[activeIdx]
    let badgeFont = makeFont("PingFangTC-Medium", size: 8.5)
    let badgeW = textWidth(badgeText, font: badgeFont) + 16
    let badgeRect = CGRect(x: photoRect.minX + 10, y: photoRect.maxY - 28, width: badgeW, height: 18)
    fillRoundedRect(ctx, badgeRect, radius: 9, fill: rgba(15, 16, 18, 0.62), stroke: rgba(255, 255, 255, 0.14), lineWidth: 0.6)
    drawText(ctx, badgeText, x: badgeRect.midX, baselineY: badgeRect.minY + 5.5, font: badgeFont, color: rgba(248, 246, 240, 0.94), align: "center")

    // Bottom clean control sheet (NO overlapping dropdown!)
    let sheetRect = CGRect(x: 14, y: 16, width: w - 28, height: 174)
    fillRoundedRect(ctx, sheetRect, radius: 14, fill: rgba(29, 30, 34, 1.0), stroke: rgba(255, 255, 255, 0.08), lineWidth: 0.8)

    drawText(ctx, "一鍵光影預設", x: sheetRect.minX + 14, baselineY: sheetRect.maxY - 22, font: makeFont("PingFangTC-Semibold", size: 10.5), color: rgba(240, 238, 234, 0.92))

    // 3 horizontal style pills
    let pillNames = ["柔光棚拍", "底片暖調", "極簡黑白"]
    let pillGap: CGFloat = 6
    let pillW = (sheetRect.width - 28 - pillGap * 2) / 3
    let pillH: CGFloat = 28
    let pillY = sheetRect.maxY - 60
    var pillCenters: [CGPoint] = []
    for i in 0..<3 {
        let px = sheetRect.minX + 14 + CGFloat(i) * (pillW + pillGap)
        let pr = CGRect(x: px, y: pillY, width: pillW, height: pillH)
        pillCenters.append(CGPoint(x: pr.midX, y: pr.midY))
        let isActive = (i == activeIdx)
        fillRoundedRect(ctx, pr, radius: 8,
                        fill: isActive ? rgba(245, 240, 232, 1.0) : rgba(44, 46, 52, 1.0),
                        stroke: isActive ? nil : rgba(255, 255, 255, 0.07), lineWidth: 0.7)
        drawText(ctx, pillNames[i], x: pr.midX, baselineY: pr.minY + 10,
                 font: makeFont("PingFangTC-Semibold", size: 9.5),
                 color: isActive ? rgba(19, 20, 22, 1.0) : rgba(205, 203, 198, 0.88),
                 align: "center")
    }

    // Two live animated sliders (色溫 & 對比)
    let warmth = lerp(lerp(0.42, 0.82, p1), 0.18, p2)
    let contrast = lerp(lerp(0.48, 0.62, p1), 0.88, p2)
    let sliders: [(String, CGFloat, CGFloat)] = [
        ("色溫", warmth, sheetRect.maxY - 88),
        ("對比", contrast, sheetRect.maxY - 114)
    ]
    for (label, val, sy) in sliders {
        drawText(ctx, label, x: sheetRect.minX + 14, baselineY: sy - 3, font: makeFont("PingFangTC-Regular", size: 9.5), color: rgba(160, 158, 154, 0.9))
        let trackX = sheetRect.minX + 46
        let trackW = sheetRect.width - 60
        fillRoundedRect(ctx, CGRect(x: trackX, y: sy, width: trackW, height: 3), radius: 1.5, fill: rgba(58, 60, 68, 1.0))
        fillRoundedRect(ctx, CGRect(x: trackX, y: sy, width: trackW * val, height: 3), radius: 1.5, fill: rgba(226, 204, 170, 0.95))
        let knobX = trackX + trackW * val
        fillRoundedRect(ctx, CGRect(x: knobX - 5, y: sy - 3.5, width: 10, height: 10), radius: 5, fill: rgba(250, 248, 244, 1.0))
    }

    // Export CTA button
    let btnRect = CGRect(x: sheetRect.minX + 14, y: sheetRect.minY + 12, width: sheetRect.width - 28, height: 28)
    fillRoundedRect(ctx, btnRect, radius: 9, fill: rgba(212, 163, 115, 1.0))
    drawText(ctx, "匯出 60fps 成片", x: btnRect.midX, baselineY: btnRect.minY + 10, font: makeFont("PingFangTC-Semibold", size: 10.5), color: rgba(22, 20, 18, 1.0), align: "center")

    // Smooth touch/pointer indicator: appears cleanly during glide & tap, fades out when resting so text stays 100% unobstructed
    var cursor = pillCenters[0]
    var cursorAlpha: CGFloat = 0.0
    if t >= 1.8 && t < 2.6 {
        let m = easeInOutCubic((t - 1.8) / 0.8)
        cursor = CGPoint(x: lerp(pillCenters[0].x + 14, pillCenters[1].x + 12, m),
                         y: lerp(pillCenters[0].y - 10, pillCenters[1].y - 9, m) - sin(m * .pi) * 6)
        cursorAlpha = clamp((t - 1.8) / 0.2)
    } else if t >= 2.6 && t < 3.25 {
        cursor = CGPoint(x: pillCenters[1].x + 12, y: pillCenters[1].y - 9)
        cursorAlpha = 1.0 - clamp((t - 2.9) / 0.35)
    } else if t >= 4.8 && t < 5.6 {
        let m = easeInOutCubic((t - 4.8) / 0.8)
        cursor = CGPoint(x: lerp(pillCenters[1].x + 12, pillCenters[2].x + 12, m),
                         y: lerp(pillCenters[1].y - 9, pillCenters[2].y - 9, m) - sin(m * .pi) * 6)
        cursorAlpha = clamp((t - 4.8) / 0.2)
    } else if t >= 5.6 && t < 6.25 {
        cursor = CGPoint(x: pillCenters[2].x + 12, y: pillCenters[2].y - 9)
        cursorAlpha = 1.0 - clamp((t - 5.9) / 0.35)
    }

    // Tap ripple on click moments (2.6s and 5.6s)
    for clickT in [CGFloat(2.6), CGFloat(5.6)] {
        if t >= clickT && t < clickT + 0.45 {
            let rp = easeOutCubic((t - clickT) / 0.45)
            let r = 7 + rp * 13
            ctx.saveGState()
            ctx.addEllipse(in: CGRect(x: cursor.x - r, y: cursor.y - r, width: r * 2, height: r * 2))
            ctx.setStrokeColor(rgba(255, 255, 255, 0.80 * (1 - rp)))
            ctx.setLineWidth(1.4)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    if cursorAlpha > 0.01 {
        let dotR: CGFloat = 6.0
        fillRoundedRect(ctx, CGRect(x: cursor.x - dotR, y: cursor.y - dotR, width: dotR * 2, height: dotR * 2),
                        radius: dotR, fill: rgba(255, 255, 255, 0.90 * cursorAlpha), stroke: rgba(19, 20, 22, 0.45 * cursorAlpha), lineWidth: 1.1)
    }
}

// Card 3: Compare (日本語) — Architectural ivory + live Before/After wipe (Sketch -> Natural / Cinema)
func drawCard3(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    ctx.setFillColor(rgba(250, 249, 246, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

    // Top brand + editorial Japanese headline
    drawText(ctx, "ATELIER", x: 18, baselineY: h - 28, font: makeFont("HelveticaNeue-Bold", size: 10), color: rgba(120, 118, 112, 1.0), tracking: 1.8)
    drawText(ctx, "スケッチから、光まで。", x: 18, baselineY: h - 54, font: makeFont("HiraginoSans-W6", size: 16.5), color: rgba(20, 21, 24, 1.0))

    // Segmented pill switcher: ナチュラル (0..4.5s) -> シネマ (4.5..9.0s)
    let tabP = easeInOutCubic((t - 4.35) / 0.45)
    let segRect = CGRect(x: 18, y: h - 102, width: w - 36, height: 30)
    fillRoundedRect(ctx, segRect, radius: 15, fill: rgba(236, 234, 228, 1.0))
    let thumbW = (segRect.width - 6) / 2
    let thumbX = segRect.minX + 3 + thumbW * tabP
    fillRoundedRect(ctx, CGRect(x: thumbX, y: segRect.minY + 3, width: thumbW, height: segRect.height - 6),
                    radius: 12, fill: rgba(255, 255, 255, 1.0), stroke: rgba(20, 21, 24, 0.06), lineWidth: 0.7)
    drawText(ctx, "ナチュラル", x: segRect.minX + 3 + thumbW / 2, baselineY: segRect.minY + 11,
             font: makeFont("HiraginoSans-W6", size: 10),
             color: tabP < 0.5 ? rgba(20, 21, 24, 1.0) : rgba(120, 118, 112, 1.0), align: "center")
    drawText(ctx, "シネマ", x: segRect.minX + 3 + thumbW * 1.5, baselineY: segRect.minY + 11,
             font: makeFont("HiraginoSans-W6", size: 10),
             color: tabP >= 0.5 ? rgba(20, 21, 24, 1.0) : rgba(120, 118, 112, 1.0), align: "center")

    // Main Before/After Wipe Stage
    let stageRect = CGRect(x: 16, y: 108, width: w - 32, height: 254)
    let stagePath = CGPath(roundedRect: stageRect, cornerWidth: 14, cornerHeight: 14, transform: nil)

    // Smooth wipe position:
    // Phase 1 (0..4.5s): sweeps from 0.85 -> 0.16 -> 0.50
    // Phase 2 (4.5..9.0s): sweeps from 0.50 -> 0.84 -> 0.14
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

    // Right side (Rendered output: crossfade Natural -> Cinema around t=4.5s)
    drawImageAspectFill(ctx, s3Natural, in: stageRect, scale: 1.02, alpha: 1.0)
    if tabP > 0.001 {
        drawImageAspectFill(ctx, s3Cinema, in: stageRect, scale: 1.02, alpha: tabP)
    }

    // Left side (Sketch clipped to left of splitX)
    ctx.saveGState()
    ctx.clip(to: CGRect(x: stageRect.minX, y: stageRect.minY, width: splitX - stageRect.minX, height: stageRect.height))
    drawImageAspectFill(ctx, s3Sketch, in: stageRect, scale: 1.02, alpha: 1.0)
    ctx.restoreGState()

    // Vertical wipe divider line + crisp handle
    ctx.setFillColor(rgba(255, 255, 255, 0.96))
    ctx.fill(CGRect(x: splitX - 1.0, y: stageRect.minY, width: 2.0, height: stageRect.height))
    let handleR: CGFloat = 11
    fillRoundedRect(ctx, CGRect(x: splitX - handleR, y: stageRect.midY - handleR, width: handleR * 2, height: handleR * 2),
                    radius: handleR, fill: rgba(255, 255, 255, 0.96), stroke: rgba(20, 21, 24, 0.15), lineWidth: 0.8)
    drawText(ctx, "‹ ›", x: splitX, baselineY: stageRect.midY - 3.5, font: makeFont("HelveticaNeue-Bold", size: 10), color: rgba(20, 21, 24, 0.85), align: "center")

    // Subtle corner tags
    fillRoundedRect(ctx, CGRect(x: stageRect.minX + 10, y: stageRect.minY + 10, width: 46, height: 18), radius: 9, fill: rgba(20, 21, 24, 0.56))
    drawText(ctx, "線画", x: stageRect.minX + 33, baselineY: stageRect.minY + 15.5, font: makeFont("HiraginoSans-W6", size: 8.5), color: rgba(255, 255, 255, 0.95), align: "center")
    let rightTag = tabP < 0.5 ? "自然光" : "シネマ"
    fillRoundedRect(ctx, CGRect(x: stageRect.maxX - 58, y: stageRect.minY + 10, width: 48, height: 18), radius: 9, fill: rgba(20, 21, 24, 0.56))
    drawText(ctx, rightTag, x: stageRect.maxX - 34, baselineY: stageRect.minY + 15.5, font: makeFont("HiraginoSans-W6", size: 8.5), color: rgba(255, 255, 255, 0.95), align: "center")

    ctx.restoreGState()

    // Subtle stage border
    ctx.saveGState()
    ctx.addPath(stagePath)
    ctx.setStrokeColor(rgba(20, 21, 24, 0.08))
    ctx.setLineWidth(0.8)
    ctx.strokePath()
    ctx.restoreGState()

    // Bottom clean editorial copy
    drawText(ctx, "輪郭はそのまま、質感と光だけを変換。", x: 18, baselineY: 74, font: makeFont("HiraginoSans-W6", size: 10.5), color: rgba(34, 35, 38, 0.92))
    drawText(ctx, "同一タイムラインで多言語バージョンを書き出し", x: 18, baselineY: 54, font: makeFont("HiraginoSans-W3", size: 9), color: rgba(118, 116, 110, 1.0))

    // Minimal bottom hairline + tag
    ctx.setFillColor(rgba(20, 21, 24, 0.08))
    ctx.fill(CGRect(x: 18, y: 36, width: w - 36, height: 0.8))
    drawText(ctx, "BEFORE / AFTER TEMPLATE", x: 18, baselineY: 20, font: makeFont("HelveticaNeue-Medium", size: 8), color: rgba(135, 132, 126, 1.0), tracking: 1.0)
}

// Card 4: Custom (한국어) — Seamless editorial colorway switcher (Headphones)
func drawCard4(_ ctx: CGContext, t: CGFloat, w: CGFloat, h: CGFloat) {
    // Exact seamless match to #F7F5F0 studio backdrop!
    ctx.setFillColor(rgba(247, 245, 240, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

    let segDur: CGFloat = 3.0
    let idx = Int(floor(t / segDur)) % 3
    let nextIdx = (idx + 1) % 3
    let localT = t.truncatingRemainder(dividingBy: segDur)
    let transStart: CGFloat = 2.45
    let transP: CGFloat = localT > transStart ? easeInOutCubic((localT - transStart) / (segDur - transStart)) : 0.0

    // Top brand & index
    drawText(ctx, "SONA STUDIO", x: 18, baselineY: h - 28, font: makeFont("HelveticaNeue-Bold", size: 9.5), color: rgba(115, 112, 106, 1.0), tracking: 1.6)
    drawText(ctx, String(format: "0%d / 03", idx + 1), x: w - 18, baselineY: h - 28, font: makeFont("HelveticaNeue-Medium", size: 9.5), color: rgba(115, 112, 106, 1.0), align: "right", tracking: 0.6)

    // Bold editorial Korean headline
    drawText(ctx, "하나의 형태,", x: 18, baselineY: h - 62, font: makeFont("AppleSDGothicNeo-Bold", size: 22), color: rgba(20, 21, 24, 1.0))
    drawText(ctx, "세 가지 질감.", x: 18, baselineY: h - 90, font: makeFont("AppleSDGothicNeo-Bold", size: 22), color: rgba(20, 21, 24, 1.0))

    // Clean framed studio stage for headphones (soft rounded card removes any backdrop seam)
    let heroSize: CGFloat = 236
    let heroRect = CGRect(x: (w - heroSize) / 2, y: 126, width: heroSize, height: heroSize)
    let heroPath = CGPath(roundedRect: heroRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
    let scale = 1.0 + 0.025 * sin(clamp(localT / segDur) * .pi)
    ctx.saveGState()
    ctx.addPath(heroPath)
    ctx.clip()
    drawImageAspectFill(ctx, s4Imgs[idx], in: heroRect, scale: scale, alpha: 1.0)
    if transP > 0.001 {
        drawImageAspectFill(ctx, s4Imgs[nextIdx], in: heroRect, scale: scale, alpha: transP)
    }
    ctx.restoreGState()

    // Bottom colorway name + tactile swatches with animated selection ring
    let names: [(String, String)] = [
        ("매트 샌드", "샴페인 아노다이징 알루미늄"),
        ("세이지 그린", "뮤트 올리브 레더 & 알루미늄"),
        ("옵시디언", "매트 차콜 블랙 피니시")
    ]
    let curN = names[idx]
    let nxtN = names[nextIdx]

    drawText(ctx, curN.0, x: w / 2, baselineY: 98, font: makeFont("AppleSDGothicNeo-Bold", size: 13.5), color: rgba(20, 21, 24, 1.0 - transP), align: "center")
    drawText(ctx, curN.1, x: w / 2, baselineY: 80, font: makeFont("AppleSDGothicNeo-Medium", size: 9.5), color: rgba(120, 118, 112, 1.0 - transP), align: "center")
    if transP > 0.01 {
        drawText(ctx, nxtN.0, x: w / 2, baselineY: 98, font: makeFont("AppleSDGothicNeo-Bold", size: 13.5), color: rgba(20, 21, 24, transP), align: "center")
        drawText(ctx, nxtN.1, x: w / 2, baselineY: 80, font: makeFont("AppleSDGothicNeo-Medium", size: 9.5), color: rgba(120, 118, 112, transP), align: "center")
    }

    let swatchColors = [
        rgba(214, 203, 187, 1.0), // Sand
        rgba(128, 141, 127, 1.0), // Sage
        rgba(38, 39, 43, 1.0)     // Obsidian
    ]
    let swR: CGFloat = 11
    let swGap: CGFloat = 38
    let startX = w / 2 - swGap
    let swY: CGFloat = 46

    for i in 0..<3 {
        let cx = startX + CGFloat(i) * swGap
        fillRoundedRect(ctx, CGRect(x: cx - swR, y: swY - swR, width: swR * 2, height: swR * 2),
                        radius: swR, fill: swatchColors[i], stroke: rgba(20, 21, 24, 0.14), lineWidth: 0.8)
    }

    // Smooth sliding selection ring
    let curRingX = startX + CGFloat(idx) * swGap
    let nxtRingX = startX + CGFloat(nextIdx) * swGap
    let ringX = lerp(curRingX, nxtRingX, transP)
    let ringR: CGFloat = 15.5
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: ringX - ringR, y: swY - ringR, width: ringR * 2, height: ringR * 2))
    ctx.setStrokeColor(rgba(20, 21, 24, 0.88))
    ctx.setLineWidth(1.6)
    ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - Composite Full 4x4 Gallery Frame

let cardW: CGFloat = 270
let cardH: CGFloat = 480
let marginX: CGFloat = 24
let gapX: CGFloat = 24
let topBarH: CGFloat = 58
let bottomPad: CGFloat = 24
let logicalW: CGFloat = marginX * 2 + cardW * 4 + gapX * 3 // 1200
let logicalH: CGFloat = topBarH + cardH + bottomPad         // 562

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

    // Warm gallery backdrop matching portfolio.svg
    ctx.setFillColor(rgba(250, 249, 246, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: logicalW, height: logicalH))

    let titleFont = makeFont("HelveticaNeue-Bold", size: 13.5)
    let pillFont = makeFont("PingFangSC-Medium", size: 11)

    for idx in 0..<4 {
        let x = marginX + CGFloat(idx) * (cardW + gapX)
        let cardRect = CGRect(x: x, y: bottomPad, width: cardW, height: cardH)
        let labelY = bottomPad + cardH + 20

        // Header title + language pill
        drawText(ctx, headers[idx].0, x: x + 2, baselineY: labelY, font: titleFont, color: rgba(20, 21, 24, 1.0))
        let pText = headers[idx].1
        let pW = ceil(textWidth(pText, font: pillFont)) + 16
        let pRect = CGRect(x: x + cardW - pW, y: labelY - 5, width: pW, height: 21)
        fillRoundedRect(ctx, pRect, radius: 10.5, fill: rgba(20, 21, 24, 0.065))
        drawText(ctx, pText, x: pRect.midX, baselineY: labelY + 0.5, font: pillFont, color: rgba(58, 60, 66, 1.0), align: "center")

        let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 16, cornerHeight: 16, transform: nil)

        // Soft gallery shadow
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -5), blur: 16, color: rgba(20, 21, 24, 0.11))
        ctx.addPath(cardPath)
        ctx.setFillColor(rgba(250, 249, 246, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // Draw card content clipped to rounded rect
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

        // Crisp 1px hairline border
        ctx.saveGState()
        ctx.addPath(cardPath)
        ctx.setStrokeColor(rgba(20, 21, 24, 0.10))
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
let scratchOut = "/Users/f/.gemini/antigravity/brain/1b37f6e8-82a6-4983-8195-c123269abd66/scratch/v916_v2"
try? FileManager.default.createDirectory(atPath: scratchOut, withIntermediateDirectories: true)

// 1. Export 3 inspection frames (2x Retina PNG) at t=1.2s, t=4.8s, t=7.2s
for (label, ts) in [("t1", CGFloat(1.2)), ("t2", CGFloat(4.8)), ("t3", CGFloat(7.2))] {
    let hi = renderCompositeFrame(t: ts, scale: 2.0)
    saveImage(hi, to: "\(scratchOut)/preview_\(label).png", type: .png)
}
// Also export high-res 2x Retina demos/layouts.jpg at t=4.8s
let layoutsHi = renderCompositeFrame(t: 4.8, scale: 2.0)
saveImage(layoutsHi, to: "\(repoDemos)/layouts.jpg", type: .jpeg, quality: 0.92)

// 2. Export crisp 10fps 9.0-second animated GIF (90 frames, 1020px wide for crisp fast GitHub loading)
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
print("SUCCESS:", outGif)
