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
let DURATION: Double = 4.80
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

struct LocaleSpec {
    let code: String
    let badge: String
    let fontName: String?
    let isCJK: Bool
    let kfSectionTitle: String
    let kf1Label: String
    let kf2Label: String
    let headline: String
    let promptLabel: String
    let promptBody: String
}

let locales: [LocaleSpec] = [
    LocaleSpec(
        code: "en", badge: "EN · Global", fontName: nil, isCJK: false,
        kfSectionTitle: "REFERENCE KEYFRAMES",
        kf1Label: "01 · Cool Rim 5600K", kf2Label: "02 · Warm Caustic 3200K",
        headline: "Refractive Glass & Live Caustic Lighting",
        promptLabel: "PROMPT SPEC",
        promptBody: "Orbit a warm 3200K key light around a frosted dispersion prism, casting smooth golden caustic arcs across a matte slate studio floor at 60fps."
    ),
    LocaleSpec(
        code: "zhtw", badge: "繁中 · TW/HK", fontName: "PingFangTC-Semibold", isCJK: true,
        kfSectionTitle: "關鍵幀狀態對照",
        kf1Label: "01 · 冷色輪廓光 5600K", kf2Label: "02 · 暖金焦散光 3200K",
        headline: "光學折射玻璃與即時焦散光影",
        promptLabel: "提示詞規範",
        promptBody: "環繞磨砂色散稜鏡平滑旋轉 3200K 暖色主光，在霧面岩灰工作室地面投射細膩的金色焦散光弧與柔和鏡面反光。"
    ),
    LocaleSpec(
        code: "ja", badge: "日本語 · JP", fontName: "HiraginoSans-W6", isCJK: true,
        kfSectionTitle: "キーフレーム比較",
        kf1Label: "01 · クールリム 5600K", kf2Label: "02 · ウォーム集光 3200K",
        headline: "光学ガラス屈折とリアルタイム集光",
        promptLabel: "プロンプト設計",
        promptBody: "フロスト分散プリズムの周囲に3200Kの暖色キーライトを滑らかに周回させ、マットなスタジオ床面に黄金色の集光アークを描く。"
    ),
    LocaleSpec(
        code: "ko", badge: "한국어 · KR", fontName: "AppleSDGothicNeo-Bold", isCJK: true,
        kfSectionTitle: "키프레임 상태 비교",
        kf1Label: "01 · 쿨 림 라이트 5600K", kf2Label: "02 · 웜 코스틱 3200K",
        headline: "광학 유리 굴절과 실시간 코스틱 조명",
        promptLabel: "프롬프트 설계",
        promptBody: "프로스트 분산 프리즘 주위로 3200K 따뜻한 키 라이트를 부드럽게 회전시켜 매트한 스튜디오 바닥에 황금빛 반사광을 연출합니다."
    ),
]

func localeFont(_ spec: LocaleSpec, size: CGFloat, bold: Bool) -> CTFont {
    if let fn = spec.fontName {
        let f = CTFontCreateWithName(fn as CFString, size, nil)
        return f
    }
    return NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular) as CTFont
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

// Procedural 3D Refractive Glass Orb & Orbiting Caustic Light Viewport
func draw3DGlassViewport(_ ctx: CGContext, rect: CGRect, phase: Double, compact: Bool = false) {
    ctx.saveGState(); ctx.addPath(vrrect(rect, compact ? 18 : 32)); ctx.clip()

    // Deep studio stage gradient
    let bg = CGGradient(colorsSpace: vcs, colors: [vrgba(10, 14, 26, 1), vrgba(18, 25, 44, 1), vrgba(9, 13, 24, 1)] as CFArray, locations: [0, 0.58, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])

    let ang = phase * 2.0 * .pi
    let warmMix = 0.5 - 0.5 * cos(ang) // 0.0 = Cool 5600K, 1.0 = Warm 3200K Caustic
    let cx = rect.midX, cy = rect.midY - rect.height * 0.03
    let rad = min(rect.width, rect.height) * 0.27

    // Orbiting key light position
    let lx = cx + CGFloat(cos(ang)) * rad * 1.45
    let ly = cy + CGFloat(sin(ang) * 0.42) * rad - rad * 0.25

    // Floor caustic ellipse reflection (opposite side of prism from light!)
    let fx = cx - CGFloat(cos(ang)) * rad * 0.82
    let fy = cy + rad * 1.18
    ctx.saveGState()
    ctx.translateBy(x: fx, y: fy); ctx.scaleBy(x: 1.8, y: 0.42)
    let cR = CGFloat(56 + (251 - 56) * warmMix), cG = CGFloat(189 + (191 - 189) * warmMix), cB = CGFloat(248 + (36 - 248) * warmMix)
    let cg = CGGradient(colorsSpace: vcs, colors: [vrgba(cR, cG, cB, 0.62), vrgba(cR, cG, cB, 0.16), vrgba(cR, cG, cB, 0.0)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawRadialGradient(cg, startCenter: .zero, startRadius: 4, endCenter: .zero, endRadius: rad * 1.05, options: [])
    ctx.restoreGState()

    // Back orbiting light halo
    let lg = CGGradient(colorsSpace: vcs, colors: [vrgba(255, 245, 214, 0.85), vrgba(cR, cG, cB, 0.34), vrgba(cR, cG, cB, 0.0)] as CFArray, locations: [0, 0.35, 1])!
    ctx.drawRadialGradient(lg, startCenter: CGPoint(x: lx, y: ly), startRadius: 3, endCenter: CGPoint(x: lx, y: ly), endRadius: rad * 0.95, options: [])

    // Outer frosted refractive glass sphere
    let orbR = CGRect(x: cx - rad, y: cy - rad, width: rad * 2, height: rad * 2)
    let og = CGGradient(colorsSpace: vcs, colors: [
        vrgba(255, 255, 255, 0.26),
        vrgba(cR, cG, cB, 0.22),
        vrgba(99, 102, 241, 0.28),
        vrgba(15, 23, 42, 0.72)
    ] as CFArray, locations: [0, 0.35, 0.72, 1])!
    ctx.saveGState()
    ctx.addEllipse(in: orbR); ctx.clip()
    ctx.drawRadialGradient(og, startCenter: CGPoint(x: cx + (lx - cx) * 0.32, y: cy + (ly - cy) * 0.32),
                           startRadius: rad * 0.08, endCenter: CGPoint(x: cx, y: cy), endRadius: rad, options: [])
    // Internal dispersion prism facets
    let tri = CGMutablePath()
    let pRot = CGFloat(ang * 0.5)
    for k in 0..<3 {
        let a = pRot + CGFloat(k) * (.pi * 2.0 / 3.0) - .pi / 2.0
        let pt = CGPoint(x: cx + cos(a) * rad * 0.58, y: cy + sin(a) * rad * 0.58)
        if k == 0 { tri.move(to: pt) } else { tri.addLine(to: pt) }
    }
    tri.closeSubpath()
    ctx.addPath(tri); ctx.setFillColor(vrgba(255, 255, 255, 0.14)); ctx.fillPath()
    ctx.addPath(tri); ctx.setStrokeColor(vrgba(cR, cG, cB, 0.78)); ctx.setLineWidth(compact ? 1.5 : 2.6); ctx.strokePath()
    ctx.restoreGState()

    // Crisp Fresnel glass rim highlight
    ctx.setStrokeColor(vrgba(255, 255, 255, 0.55)); ctx.setLineWidth(compact ? 1.4 : 2.4)
    ctx.strokeEllipse(in: orbR)

    if !compact {
        let pill = CGRect(x: rect.minX + 26, y: rect.minY + 26, width: 196, height: 42)
        vfillRR(ctx, pill, 21, vrgba(15, 23, 42, 0.72))
        vstrokeRR(ctx, pill, 21, vrgba(255, 255, 255, 0.18), 1.0)
        ctx.setFillColor(vrgba(52, 211, 153, 1)); ctx.fillEllipse(in: CGRect(x: pill.minX + 18, y: pill.midY - 5, width: 10, height: 10))
        let sec = Int(floor(phase * DURATION))
        let fr  = Int(floor((phase * DURATION - Double(sec)) * 60.0))
        drawVText(ctx, String(format: "00:0%d:%02d · 60fps", sec, fr), x: pill.minX + 38, cy: pill.midY,
                  font: NSFont.monospacedSystemFont(ofSize: 15, weight: .semibold) as CTFont, color: vrgba(248, 250, 252, 1))
    }
    ctx.restoreGState()
}

func drawVerticalFrame(_ ctx: CGContext, spec: LocaleSpec, t: Double, showSafeZone: Bool) {
    let phase = (t / DURATION).truncatingRemainder(dividingBy: 1.0)
    let warmMix = 0.5 - 0.5 * cos(phase * 2.0 * .pi)

    // Editorial warm-white gallery paper backdrop
    ctx.setFillColor(vrgba(248, 249, 252, 1))
    ctx.fill(CGRect(x: 0, y: 0, width: VW, height: VH))

    // 1. Top Brand Wordmark + Locale Pill (above Reels/Shorts top safe zone y=96)
    let headerY: CGFloat = 128
    vfillRR(ctx, CGRect(x: 68, y: headerY - 20, width: 40, height: 40), 12, vrgba(15, 23, 42, 1))
    ctx.setStrokeColor(vrgba(251, 191, 36, 1)); ctx.setLineWidth(2.2)
    ctx.strokeEllipse(in: CGRect(x: 78, y: headerY - 10, width: 20, height: 20))
    drawVText(ctx, "LUMEN · STUDIO", x: 122, cy: headerY, font: NSFont.systemFont(ofSize: 22, weight: .bold) as CTFont, color: vrgba(15, 23, 42, 1))

    let bPill = CGRect(x: CGFloat(VW) - 68 - 168, y: headerY - 21, width: 168, height: 42)
    vfillRR(ctx, bPill, 21, vrgba(255, 255, 255, 1))
    vstrokeRR(ctx, bPill, 21, vrgba(203, 213, 225, 1), 1.4)
    drawVText(ctx, spec.badge, x: bPill.midX, cy: bPill.midY, font: localeFont(spec, size: 16, bold: true), color: vrgba(30, 41, 59, 1), align: .center)

    // 2. Hero 3D Animated Viewport
    let heroR = CGRect(x: 68, y: 192, width: 944, height: 706)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: vrgba(15, 23, 42, 0.16))
    vfillRR(ctx, heroR, 32, vrgba(15, 23, 42, 1))
    ctx.restoreGState()
    draw3DGlassViewport(ctx, rect: heroR, phase: phase, compact: false)

    // 3. Dual Reference Keyframes Strip
    drawVText(ctx, spec.kfSectionTitle, x: 72, cy: 948, font: localeFont(spec, size: 16, bold: true), color: vrgba(100, 116, 139, 1))
    let kfW: CGFloat = 456, kfH: CGFloat = 216
    let kf1R = CGRect(x: 68, y: 978, width: kfW, height: kfH)
    let kf2R = CGRect(x: 68 + kfW + 32, y: 978, width: kfW, height: kfH)

    for (idx, info) in [(0.04, kf1R, spec.kf1Label, 1.0 - warmMix), (0.50, kf2R, spec.kf2Label, warmMix)].enumerated() {
        let isDom = info.3 >= 0.5
        vfillRR(ctx, info.1, 24, vrgba(255, 255, 255, 1))
        vstrokeRR(ctx, info.1, 24, isDom ? vrgba(15, 23, 42, 0.9) : vrgba(226, 232, 240, 1), isDom ? 3.0 : 1.5)
        let th = CGRect(x: info.1.minX + 12, y: info.1.minY + 12, width: info.1.width - 24, height: 144)
        draw3DGlassViewport(ctx, rect: th, phase: info.0, compact: true)
        drawVText(ctx, info.2, x: info.1.minX + 18, cy: info.1.maxY - 28, font: localeFont(spec, size: 16.5, bold: idx >= 0 && isDom), color: vrgba(15, 23, 42, 1))
    }

    // 4. Localized Editorial Headline + Prompt Specification Card (kept well above y=1740 bottom safe zone!)
    let titleFont = localeFont(spec, size: spec.isCJK ? 38 : 36, bold: true)
    let titleLines = wrapLocaleText(spec.headline, font: titleFont, maxWidth: 920, isCJK: spec.isCJK)
    var curY: CGFloat = 1258
    for line in titleLines.prefix(2) {
        drawVText(ctx, line, x: 72, cy: curY, font: titleFont, color: vrgba(15, 23, 42, 1))
        curY += 50
    }

    let cardY = max(1366, curY + 14)
    let pCard = CGRect(x: 68, y: cardY, width: 944, height: 312)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: vrgba(15, 23, 42, 0.06))
    vfillRR(ctx, pCard, 28, vrgba(255, 255, 255, 1))
    ctx.restoreGState()
    vstrokeRR(ctx, pCard, 28, vrgba(226, 232, 240, 1), 1.5)

    drawVText(ctx, spec.promptLabel, x: pCard.minX + 32, cy: pCard.minY + 42, font: localeFont(spec, size: 15, bold: true), color: vrgba(99, 102, 241, 1))

    // Subtle animated progress bar inside prompt card header
    let barBg = CGRect(x: pCard.maxX - 180, y: pCard.minY + 38, width: 148, height: 8)
    vfillRR(ctx, barBg, 4, vrgba(241, 245, 249, 1))
    vfillRR(ctx, CGRect(x: barBg.minX, y: barBg.minY, width: max(12, barBg.width * CGFloat(phase)), height: 8), 4, vrgba(99, 102, 241, 1))

    let bodyFont = localeFont(spec, size: spec.isCJK ? 25.5 : 24.5, bold: false)
    let bodyLines = wrapLocaleText(spec.promptBody, font: bodyFont, maxWidth: pCard.width - 68, isCJK: spec.isCJK)
    for (li, bl) in bodyLines.prefix(4).enumerated() {
        drawVText(ctx, bl, x: pCard.minX + 32, cy: pCard.minY + 98 + CGFloat(li) * 46, font: bodyFont, color: vrgba(51, 65, 85, 1))
    }

    // Optional Social Platform UI Safe-Zone QA Overlay (--safe-zone)
    if showSafeZone {
        ctx.setFillColor(vrgba(239, 68, 68, 0.18))
        ctx.fill(CGRect(x: 0, y: 1720, width: VW, height: 200)) // Bottom caption/audio bar exclusion
        ctx.fill(CGRect(x: 940, y: 1180, width: 140, height: 540)) // Right engagement icons exclusion
        vstrokeRR(ctx, CGRect(x: 60, y: 96, width: 960, height: 1620), 16, vrgba(16, 185, 129, 0.9), 3.0)
    }
}

func renderLocale(_ spec: LocaleSpec, outDir: String, demoDir: String, showSafeZone: Bool) {
    let mp4Path = "\(outDir)/showcase_\(spec.code).mp4"
    let gifPath = "\(demoDir)/vertical_\(spec.code).gif"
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
    writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)
    let pool = adaptor.pixelBufferPool!

    let gw = 324, gh = 576, gifStep = 4
    let gifDest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: gifPath) as CFURL, UTType.gif.identifier as CFString, TOTAL_FRAMES / gifStep, nil)!
    CGImageDestinationSetProperties(gifDest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    let gifProps = [kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFDelayTime: Double(gifStep) / Double(VFPS),
        kCGImagePropertyGIFUnclampedDelayTime: Double(gifStep) / Double(VFPS)
    ]] as CFDictionary

    for f in 0..<TOTAL_FRAMES {
        autoreleasepool {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            var pbOpt: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOpt)
            guard let pb = pbOpt else { return }
            CVPixelBufferLockBaseAddress(pb, [])
            let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb)!, width: VW, height: VH, bitsPerComponent: 8,
                                bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: vcs,
                                bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
            ctx.translateBy(x: 0, y: CGFloat(VH)); ctx.scaleBy(x: 1, y: -1)
            drawVerticalFrame(ctx, spec: spec, t: Double(f) / Double(VFPS), showSafeZone: showSafeZone)

            if f % gifStep == 0, let fullImg = ctx.makeImage() {
                let gctx = CGContext(data: nil, width: gw, height: gh, bitsPerComponent: 8, bytesPerRow: 0,
                                     space: vcs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                gctx.interpolationQuality = .high
                gctx.draw(fullImg, in: CGRect(x: 0, y: 0, width: gw, height: gh))
                if let gImg = gctx.makeImage() { CGImageDestinationAddImage(gifDest, gImg, gifProps) }
            }
            CVPixelBufferUnlockBaseAddress(pb, [])
            adaptor.append(pb, withPresentationTime: CMTime(value: Int64(f), timescale: Int32(VFPS)))
        }
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0); writer.finishWriting { sem.signal() }; sem.wait()
    CGImageDestinationFinalize(gifDest)
    print("[VerticalEngine OK] \(spec.code) -> \(mp4Path) + \(gifPath)")
}

let args = CommandLine.arguments
let showSafe = args.contains("--safe-zone")
let filterLocale = args.firstIndex(of: "--locale").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
for spec in locales where (filterLocale == nil || filterLocale == spec.code) {
    renderLocale(spec, outDir: "output", demoDir: "demos", showSafeZone: showSafe)
}
