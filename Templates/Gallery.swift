import CoreGraphics
import CoreText
import Foundation

struct Gallery: Decodable {
    struct Style: Decodable { let id: String, name: Localized }
    struct Item: Decodable { let id: String, image: String, style: String, prompt: Localized }
    let brand: String
    let secondsPerItem, slideSeconds, outroSeconds: Double
    let headline, styleTitle, promptTitle, button: Localized
    let styles: [Style], items: [Item]
}
private func styleIcon(_ c: CGContext, _ i: Int, _ x: Double, _ y: Double) {
    switch i % 3 {
    case 0:
        line(
            c,
            [
                (x - 17, y - 7), (x - 4, y - 20), (x + 16, y - 20), (x + 16, y + 19), (x - 17, y + 19),
                (x - 17, y - 7), (x - 4, y - 7), (x - 4, y - 20),
            ], white)
        for j in 0...1 {
            let z = y + 2 + Double(j) * 8
            line(c, [(x - 9, z), (x + 9, z)], white)
        }
    case 1:
        line(c, [(x - 21, y - 5), (x, y - 17), (x + 21, y - 5), (x, y + 7), (x - 21, y - 5)], white, 4)
        line(c, [(x - 21, y + 5), (x, y + 17), (x + 21, y + 5)], white, 4)
    default:
        line(
            c,
            [
                (x - 19, y - 11), (x, y - 22), (x + 19, y - 11), (x + 19, y + 10), (x, y + 21),
                (x - 19, y + 10), (x - 19, y - 11), (x, y + 1), (x + 19, y - 11),
            ], white)
        line(c, [(x, y + 1), (x, y + 21)], white)
    }
}
func gallery(_ lang: Lang) -> Scene {
    let model: Gallery = read("gallery.json")
    let hold = model.secondsPerItem
    let slide = model.slideSeconds
    guard (2...4).contains(model.styles.count), !model.items.isEmpty, slide > 0, hold > slide,
        model.outroSeconds >= 0
    else { stop("Gallery needs 2–4 styles, at least one item, and 0 < slideSeconds < secondsPerItem") }
    guard Set(model.styles.map { $0.id }).count == model.styles.count,
        Set(model.items.map { $0.id }).count == model.items.count
    else { stop("Duplicate gallery style or item ID") }
    let headFont = makeFont(lang.bold, size: lang == .ja ? 55 : 64)
    let labelFont = makeFont(lang.bold, size: 35)
    let styleFont = makeFont(lang.bold, size: lang == .en ? 38 : 34)
    let promptFont = makeFont(lang.face, size: lang == .en ? 27 : 26)
    let heading = fitted(localized(model.headline, lang, "headline"), headFont, 952, "headline")
    let a = fitted(localized(model.styleTitle, lang, "styleTitle"), labelFont, 380, "styleTitle")
    let b = fitted(localized(model.promptTitle, lang, "promptTitle"), labelFont, 380, "promptTitle")
    let styleNames = model.styles.map { fitted(localized($0.name, lang, $0.id), styleFont, 239, $0.id) }
    let panels = model.items.map { item -> (art: CGImage, row: Int, lines: [String]) in
        guard let i = model.styles.firstIndex(where: { $0.id == item.style }) else {
            stop("Unknown style for gallery item \(item.id)")
        }
        let words = localized(item.prompt, lang, "\(item.id).prompt")
        return (picture(item.image), i, wrap(words, promptFont, lang, 396, 8, "\(item.id).prompt"))
    }
    let logo = picture(model.brand)
    let end = EndCard(logo, nil, model.button, lang)
    let last = Double(panels.count) * hold
    let duration = last + model.outroSeconds
    let rows = model.styles.count
    let lineH = min(86.0, 275.0 / Double(rows))
    let rowCenters = (0..<rows).map { 1395.0 + lineH * (Double($0) + 0.5) }
    var points = [0.0]
    var events = [(String, Double)]()
    for (i, item) in model.items.enumerated() {
        let t = Double(i) * hold
        events.append(("item." + item.id, t))
        if i > 0 { points += [t + slide / 2, t + slide] }
    }
    if model.outroSeconds > 0 {
        events.append(("cta", last))
        points.append(last + model.outroSeconds / 2)
    }
    return Scene(duration, points, events: events) { c, t, _ in
        if t >= last {
            end.draw(c, (t - last) / model.outroSeconds)
            return
        }
        let step = Step(t: t, hold: hold, slide: slide, count: panels.count)
        let previous = panels[step.previous]
        let current = panels[step.index]
        let p = step.progress
        paper(c, 0xf6f5f2, 0x797873)
        brand(c, logo, box(739, 102, 281, 67), rgb(0x1c3751))
        title(c, heading, 540, 282, headFont, rgb(0x1c3751), true)
        let hero = box(0, 421, 1080, 806)
        func paint(_ img: CGImage) {
            fill(c, hero, white)
            photo(c, img, hero, 0, 1, 0.5, true)
        }
        if p < 1 { paint(previous.art) }
        if p > 0 {
            if p < 1 {
                c.saveGState()
                c.setAlpha(p)
                c.beginTransparencyLayer(auxiliaryInfo: nil)
                paint(current.art)
                c.endTransparencyLayer()
                c.restoreGState()
            } else {
                paint(current.art)
            }
        }
        fill(c, box(50, 1285, 450, 396), rgb(0x393833, 0.68), 31)
        fill(c, box(578, 1285, 451, 396), rgb(0x393833, 0.68), 31)
        title(c, a, 89, 1350, labelFont, white)
        title(c, b, 803, 1350, labelFont, white, true)
        // The checkmark and highlight share a position. A mid-transition position is intentional.
        let centerY = lerp(rowCenters[previous.row], rowCenters[current.row], p)
        let barH = lineH - 7
        fill(c, box(70, centerY - barH / 2, 410, barH), rgb(0xffffff, 0.25), 16)
        checkmark(c, 438, centerY, 18, white)
        for (i, style) in styleNames.enumerated() {
            styleIcon(c, i, 116, rowCenters[i])
            title(c, style, 165, rowCenters[i], styleFont, white)
        }
        func drawCopy(_ lines: [String], _ alpha: Double) {
            opacity(c, alpha) {
                for (i, s) in lines.enumerated() {
                    title(c, s, 605, 1416 + Double(i) * 33, promptFont, white)
                }
            }
        }
        // Slide the text and clip it to one viewport. The panel stays populated mid-glide.
        let panel = box(595, 1391, 418, 277)
        c.saveGState()
        c.clip(to: panel)
        if p < 1 {
            c.saveGState()
            c.translateBy(x: 0, y: -p * 277)
            drawCopy(previous.lines, 1 - p * 0.48)
            c.restoreGState()
        }
        c.translateBy(x: 0, y: (1 - p) * 277)
        drawCopy(current.lines, 0.52 + p * 0.48)
        c.restoreGState()
    }
}
