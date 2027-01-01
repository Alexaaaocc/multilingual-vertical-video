import AVFoundation
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Warm Editorial Paper Palette
let bgTop = CGColor(red: 0.969, green: 0.965, blue: 0.949, alpha: 1.0)  // #F7F6F2 warm alabaster
let bgBottom = CGColor(red: 0.937, green: 0.925, blue: 0.902, alpha: 1.0)  // #EFECE6 soft stone
let bgMidLower = CGColor(red: 0.949, green: 0.941, blue: 0.921, alpha: 1.0)
let bgMidLowerClear = CGColor(red: 0.949, green: 0.941, blue: 0.921, alpha: 0.0)
let bgBottomFade = CGColor(red: 0.941, green: 0.930, blue: 0.908, alpha: 1.0)
let bgBottomClear = CGColor(red: 0.941, green: 0.930, blue: 0.908, alpha: 0.0)

let accentBronze = CGColor(red: 0.604, green: 0.416, blue: 0.180, alpha: 1.0)  // #9A6A2E burnished bronze
let accentGold = CGColor(red: 0.776, green: 0.584, blue: 0.325, alpha: 1.0)  // #C69553 warm gold
let inkPrimary = CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 1.0)  // #181A1F deep ink
let inkBody = CGColor(red: 0.278, green: 0.298, blue: 0.341, alpha: 1.0)  // #474C57 slate body
let frameStroke = CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 0.10)
let dividerHair = CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 0.11)

enum PromptLineStyle {
    case header
    case timestamp
    case body
    case spacer
}

struct PromptLine {
    let text: String
    let style: PromptLineStyle
}

struct LocalizedSpec {
    let lang: Lang
    let refHeading: String
    let promptHeading: String
    let headingFont: CTFont
    let promptHeaderFont: CTFont
    let promptTimeFont: CTFont
    let promptBodyFont: CTFont
    let lineSpacing: CGFloat
    let spacerHeight: CGFloat
    let headerKern: CGFloat
    let lines: [PromptLine]
}

struct CopySet: Decodable {
    let reference: String
    let prompt: String
    let parts: [[String]]
}

func specFor(lang: Lang) -> LocalizedSpec {
    let path = projectDir.appendingPathComponent("copy/showcase.json")
    guard let data = try? Data(contentsOf: path),
        let content = try? JSONDecoder().decode([String: CopySet].self, from: data),
        let copy = content[lang.rawValue], copy.parts.count > 0
    else {
        stop("Missing localized copy for \(lang.rawValue)")
    }
    let medium: String
    let regular: String
    let leading: CGFloat
    switch lang {
    case .en:
        medium = "HelveticaNeue-Medium"
        regular = "HelveticaNeue"
        leading = 36
    case .zhTW:
        medium = "PingFangTC-Semibold"
        regular = "PingFangTC-Regular"
        leading = 39
    case .ja:
        medium = "HiraginoSans-W6"
        regular = "HiraginoSans-W3"
        leading = 39
    case .ko:
        medium = "AppleSDGothicNeo-SemiBold"
        regular = "AppleSDGothicNeo-Regular"
        leading = 38
    }
    let body = makeFont(regular, size: 22)
    let label = makeFont(medium, size: 22)
    let stamp = makeFont("HelveticaNeue-Medium", size: 21)
    let heading = makeFont(medium, size: 32)
    var maxWidth: Double = 0
    func check(_ text: String, _ font: CTFont, _ allowance: Double, _ limit: Double) {
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
            NSAttributedString.Key(rawValue: kCTKernAttributeName as String): allowance,
        ]
        let run = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        let width = CTLineGetTypographicBounds(run, nil, nil, nil)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, width <= limit else {
            stop("Layout error for \(lang.rawValue): \(text) [\(width) / \(limit)]")
        }
        maxWidth = max(maxWidth, width)
    }
    check(copy.reference, heading, 0, 468)
    check(copy.prompt, heading, 0, 484)
    var lines: [PromptLine] = []
    for (i, part) in copy.parts.enumerated() {
        guard part.count >= 2 else { stop("Empty section \(i) in \(lang.rawValue)") }
        if i > 0 { lines.append(PromptLine(text: "", style: .spacer)) }
        let isTime = part[0].first?.isNumber == true
        check(part[0], isTime ? stamp : label, 0.6, 484)
        lines.append(PromptLine(text: part[0], style: isTime ? .timestamp : .header))
        for entry in part.dropFirst() {
            check(entry, body, 0, 484)
            lines.append(PromptLine(text: entry, style: .body))
        }
    }
    print("Checked \(lang.rawValue): \(lines.count) rows including gaps, maximum \(Int(ceil(maxWidth))) px")
    return LocalizedSpec(
        lang: lang,
        refHeading: copy.reference, promptHeading: copy.prompt, headingFont: heading,
        promptHeaderFont: label, promptTimeFont: stamp, promptBodyFont: body,
        lineSpacing: leading, spacerHeight: 23, headerKern: 0.6, lines: lines)
}

// MARK: - Scene Renderer
struct SceneAssets {
    let logo: CGImage
    let ref1: CGImage
    let ref2: CGImage
    let duration: Double
    let changeStart: Double
    let changeEnd: Double
    let spec: LocalizedSpec
}

func renderFrame(
    into ctx: CGContext,
    t: Double,
    videoFrame: CGImage?,
    assets: SceneAssets
) {
    let width = CGFloat(W)
    let height = CGFloat(H)
    let progress = clamp(t / max(assets.duration - 1.0 / Double(FPS), 0.01), 0.0, 1.0)
    let cs = CGColorSpaceCreateDeviceRGB()
    let spec = assets.spec

    // The engine already uses top-left coordinates.
    ctx.saveGState()

    // Warm alabaster editorial gradient background
    let bgColors = [bgTop, bgBottom] as CFArray
    if let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: width / 2, y: 0),
            end: CGPoint(x: width / 2, y: height),
            options: []
        )
    }

    // Subtle warm radial studio highlight behind center
    ctx.saveGState()
    let studioGlow =
        [
            CGColor(red: 1.0, green: 0.995, blue: 0.985, alpha: 0.55),
            CGColor(red: 0.969, green: 0.965, blue: 0.949, alpha: 0.0),
        ] as CFArray
    if let sg = CGGradient(colorsSpace: cs, colors: studioGlow, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            sg,
            startCenter: CGPoint(x: width / 2, y: 580),
            startRadius: 60,
            endCenter: CGPoint(x: width / 2, y: 580),
            endRadius: 680,
            options: []
        )
    }
    ctx.restoreGState()

    // Vertical centering offset (+108px so top & bottom margins balance symmetrically)
    let shiftY: CGFloat = 108

    // 2. Top Brand Wordmark (deep editorial ink)
    let logoAspect = CGFloat(assets.logo.width) / CGFloat(assets.logo.height)
    let logoW: CGFloat = min(336, 97 * logoAspect)
    let logoH: CGFloat = logoW / logoAspect
    let logoRect = CGRect(
        x: (width - logoW) / 2.0,
        y: 120 + shiftY,
        width: logoW,
        height: logoH
    )
    drawTintedLogo(ctx, maskImage: assets.logo, rect: logoRect, color: inkPrimary)

    // 3. Main Video Frame with soft gallery drop shadow
    let videoRect = CGRect(x: 40, y: 248 + shiftY, width: 1000, height: 562)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14),
        blur: 36,
        color: CGColor(red: 0.14, green: 0.12, blue: 0.10, alpha: 0.18)
    )
    let vPath = CGPath(roundedRect: videoRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
    ctx.addPath(vPath)
    ctx.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    if let videoFrame = videoFrame {
        drawImageTopDown(ctx, image: videoFrame, rect: videoRect, cornerRadius: 16)
    } else {
        let phase = smoothstep(assets.changeStart, assets.changeEnd, t)
        let zoom = 1.0 + 0.08 * smoothstep(0, assets.duration, t)
        func shot(_ image: CGImage, _ amount: Double) {
            ctx.saveGState()
            ctx.setAlpha(amount)
            ctx.addPath(vPath)
            ctx.clip()
            let bw = videoRect.width * zoom
            let bh = videoRect.height * zoom
            let rect = box(videoRect.midX - bw / 2, videoRect.midY - bh / 2, bw, bh)
            photo(ctx, image, rect, 0, 1, 0.5)
            ctx.restoreGState()
        }
        if phase < 1 { shot(assets.ref1, 1) }
        if phase > 0 { shot(assets.ref2, phase) }
    }
    ctx.saveGState()
    ctx.addPath(vPath)
    ctx.setStrokeColor(frameStroke)
    ctx.setLineWidth(1.5)
    ctx.strokePath()
    ctx.restoreGState()

    // 4. Lower Two-Column Editorial Grid
    let leftX: CGFloat = 40
    let rightX: CGFloat = 556
    let headingY: CGFloat = 918 + shiftY

    drawLeftText(
        ctx, text: spec.refHeading, x: leftX, centerY: headingY, font: spec.headingFont, color: accentBronze)
    drawLeftText(
        ctx, text: spec.promptHeading, x: rightX, centerY: headingY, font: spec.headingFont,
        color: accentBronze)

    // Subtle editorial hairlines under headings
    ctx.setFillColor(dividerHair)
    ctx.fill(CGRect(x: leftX, y: headingY + 34, width: 468, height: 1))
    ctx.fill(CGRect(x: rightX, y: headingY + 34, width: 484, height: 1))

    // Left Column: Two clean reference thumbnails (flush with 468px column grid)
    let cardW: CGFloat = 468
    let cardH: CGFloat = 263
    let card1Y: CGFloat = 986 + shiftY
    let card2Y: CGFloat = 1289 + shiftY

    let phase2 = smoothstep(assets.changeStart, assets.changeEnd, t)
    let card1Active = 1.0 - phase2
    let card2Active = phase2

    func drawRefCard(
        image: CGImage,
        y: CGFloat,
        activeAmount: Double
    ) {
        let rect = CGRect(x: leftX, y: y, width: cardW, height: cardH)
        let p = CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil)

        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -8),
            blur: CGFloat(16.0 + 10.0 * activeAmount),
            color: CGColor(red: 0.16, green: 0.13, blue: 0.09, alpha: CGFloat(0.11 + 0.08 * activeAmount))
        )
        ctx.addPath(p)
        ctx.setFillColor(CGColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        photo(ctx, image, rect, 12)

        ctx.saveGState()
        ctx.addPath(p)
        let r = 0.094 + (0.65 - 0.094) * activeAmount
        let g = 0.102 + (0.45 - 0.102) * activeAmount
        let b = 0.122 + (0.20 - 0.122) * activeAmount
        let a = 0.12 + (0.85 - 0.12) * activeAmount
        ctx.setStrokeColor(CGColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(a)))
        ctx.setLineWidth(activeAmount > 0.5 ? 2.5 : 1.25)
        ctx.strokePath()
        ctx.restoreGState()
    }

    drawRefCard(image: assets.ref1, y: card1Y, activeAmount: card1Active)
    drawRefCard(image: assets.ref2, y: card2Y, activeAmount: card2Active)

    // Right Column: Left-Aligned Scrolling Prompt Viewport
    let promptBox = CGRect(x: rightX, y: 974 + shiftY, width: 484, height: 646)

    var totalContentH: CGFloat = 0
    var lineYs: [CGFloat] = []
    for line in spec.lines {
        lineYs.append(totalContentH)
        totalContentH += (line.style == .spacer ? spec.spacerHeight : spec.lineSpacing)
    }

    let startOffset: CGFloat = 34
    let endOffset: CGFloat = min(startOffset, -(totalContentH - promptBox.height + 64))
    let scrollY = startOffset + (endOffset - startOffset) * CGFloat(progress)

    ctx.saveGState()
    ctx.clip(to: promptBox)

    for (idx, line) in spec.lines.enumerated() {
        if line.style == .spacer { continue }
        let y = promptBox.minY + scrollY + lineYs[idx]
        if y < promptBox.minY - 40 || y > promptBox.maxY + 40 { continue }

        switch line.style {
        case .header:
            drawLeftText(
                ctx, text: line.text, x: rightX, centerY: y, font: spec.promptHeaderFont, color: inkPrimary,
                kern: spec.headerKern)
        case .timestamp:
            drawLeftText(
                ctx, text: line.text, x: rightX, centerY: y, font: spec.promptTimeFont, color: accentBronze,
                kern: 0.6)
        case .body:
            drawLeftText(
                ctx, text: line.text, x: rightX, centerY: y, font: spec.promptBodyFont, color: inkBody)
        case .spacer:
            continue
        }
    }

    // Soft top & bottom fade masks matching the warm stone background gradient
    let topMaskColors = [bgMidLower, bgMidLowerClear] as CFArray
    if let topGrad = CGGradient(colorsSpace: cs, colors: topMaskColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            topGrad,
            start: CGPoint(x: promptBox.midX, y: promptBox.minY),
            end: CGPoint(x: promptBox.midX, y: promptBox.minY + 38),
            options: []
        )
    }
    let botMaskColors = [bgBottomClear, bgBottomFade] as CFArray
    if let botGrad = CGGradient(colorsSpace: cs, colors: botMaskColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            botGrad,
            start: CGPoint(x: promptBox.midX, y: promptBox.maxY - 84),
            end: CGPoint(x: promptBox.midX, y: promptBox.maxY),
            options: []
        )
    }
    ctx.restoreGState()

    // 5. Sleek Warm Bronze Progress Bar at Bottom Edge
    let barH: CGFloat = 6
    let barY: CGFloat = height - barH
    ctx.setFillColor(CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 0.08))
    ctx.fill(CGRect(x: 0, y: barY, width: width, height: barH))

    let fillW = width * CGFloat(progress)
    if fillW > 0.5 {
        ctx.saveGState()
        ctx.clip(to: CGRect(x: 0, y: barY, width: fillW, height: barH))
        let barColors = [accentBronze, accentGold] as CFArray
        if let barGrad = CGGradient(colorsSpace: cs, colors: barColors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                barGrad,
                start: CGPoint(x: 0, y: barY),
                end: CGPoint(x: fillW, y: barY),
                options: []
            )
        }
        ctx.restoreGState()
    }

    ctx.restoreGState()
}

private struct ShowcaseModel: Decodable {
    let brand: String, video: String?, stills: [String]?, seconds: Double?
    let referenceSeconds: [Double]?, highlightStart: Double,
        highlightEnd: Double, keepAudio: Bool
}
func showcase(_ lang: Lang) -> Scene {
    let m: ShowcaseModel = read("showcase.json")
    guard let video = m.video else {
        guard let names = m.stills, names.count == 2, let length = m.seconds,
            m.highlightStart >= 0, m.highlightEnd > m.highlightStart, m.highlightEnd < length
        else { stop("Supply either a 16:9 video or two stills, duration and highlight interval.") }
        let a = m.highlightStart
        let b = m.highlightEnd
        let assets = SceneAssets(
            logo: picture(m.brand), ref1: picture(names[0]), ref2: picture(names[1]),
            duration: length, changeStart: a, changeEnd: b, spec: specFor(lang: lang))
        return Scene(
            length, [0, a, (a + b) / 2, b, length * 0.76, length - 1 / Double(FPS)],
            events: [("start", 0), ("highlight.begin", a), ("highlight.end", b)]
        ) { c, t, _ in
            renderFrame(into: c, t: t, videoFrame: nil, assets: assets)
        }
    }
    let asset = AVURLAsset(url: input(video))
    guard let track = asset.tracks(withMediaType: .video).first else {
        stop("No readable video track in \(video)")
    }
    let size = track.naturalSize
    let duration = track.timeRange.duration.seconds
    guard abs(size.width / size.height - 16.0 / 9.0) < 0.015, track.preferredTransform.isIdentity,
        abs(track.timeRange.start.seconds) < 0.001
    else { stop("Use a horizontal 16:9 video with upright pixels starting at 0.") }
    let a = m.highlightStart
    let b = m.highlightEnd
    let r = m.referenceSeconds ?? []
    guard r.count == 2, r.allSatisfy({ $0 >= 0 && $0 < duration }), a >= 0, b > a, b < duration else {
        stop("Check referenceSeconds and highlight times against \(duration) seconds.")
    }
    let assets = SceneAssets(
        logo: picture(m.brand), ref1: extractFrame(asset: asset, at: r[0]),
        ref2: extractFrame(asset: asset, at: r[1]), duration: duration, changeStart: a, changeEnd: b,
        spec: specFor(lang: lang))
    var reader: SequentialFrameReader?
    return Scene(
        duration, [0, a, (a + b) / 2, b, duration * 0.76, duration - 1 / Double(FPS)],
        audio: m.keepAudio ? asset : nil,
        events: [("start", 0), ("highlight.begin", a), ("highlight.end", b)]
    ) { c, t, preview in
        let image: CGImage
        if preview {
            image = extractFrame(asset: asset, at: t)
        } else {
            if reader == nil { reader = SequentialFrameReader(asset: asset) }
            image = reader!.frame(at: t)
        }
        renderFrame(into: c, t: t, videoFrame: image, assets: assets)
    }
}
