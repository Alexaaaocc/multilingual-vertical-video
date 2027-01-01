import CoreGraphics
import CoreText
import Foundation

private struct Comparison: Decodable {
    struct Look: Decodable { let id: String, name: Localized, image: String }
    let brand: String, address: String?, button: Localized, sketch: String, instruction: Localized
    let intro: Double, secondsPerLook: Double, slideSeconds: Double, outroSeconds: Double, looks: [Look]
}
func compareStyles(_ lang: Lang) -> Scene {
    let m: Comparison = read("compare.json")
    let n = m.looks.count
    let hold = m.secondsPerLook
    let slide = m.slideSeconds
    guard (2...8).contains(n), Set(m.looks.map { $0.id }).count == n, m.intro >= 0, hold > slide, slide > 0,
        m.outroSeconds >= 0
    else { stop("Check compare timing and supply 2–8 distinct look IDs.") }
    let logo = picture(m.brand)
    let sketch = picture(m.sketch)
    let end = EndCard(logo, m.address, m.button, lang)
    let label = makeFont(lang.bold, size: 32)
    let body = makeFont(lang.face, size: 37)
    let text = wrap(localized(m.instruction, lang, "instruction"), body, lang, 777, 3, "instruction")
    let names = m.looks.map { localized($0.name, lang, $0.id) }
    let images = m.looks.map { picture($0.image) }
    let sizes = names.map { width($0, label) }
    let gap = (950 - sizes.reduce(0, +)) / Double(n - 1)
    guard gap >= 22 else { stop("Shorten \(lang.rawValue) look names to fit the top navigation.") }
    var x = 65.0
    var xs = [Double]()
    for (i, w) in sizes.enumerated() {
        _ = fitted(names[i], label, w, "look name")
        xs.append(x + w / 2)
        x += w + gap
    }
    let last = m.intro + Double(n) * hold
    let duration = last + m.outroSeconds
    var events = [(String, Double)]()
    var points = [Double]()
    if m.intro > 0 {
        events.append(("start", 0))
        points.append(m.intro * 0.6)
    }
    for (i, look) in m.looks.enumerated() {
        let t = m.intro + Double(i) * hold
        events.append(("look." + look.id, t))
        points.append(t + slide)
    }
    if m.outroSeconds > 0 {
        events.append(("cta", last))
        points.append(last + 0.72 * m.outroSeconds)
    }
    points.append(m.intro + hold + slide * 0.5)
    let accent = rgb(0xa54b29)
    let gray = rgb(0x878986)
    return Scene(duration, points, events: events) { c, t, _ in
        if t >= last {
            end.draw(c, (t - last) / m.outroSeconds)
            return
        }
        let step = Step(t: t - m.intro, hold: hold, slide: slide, count: n)
        let i = step.index
        let j = step.previous
        let p = step.progress
        paper(c, 0xfeffff, 0xe8e8e6)
        brand(c, logo, box(405, 122, 270, 71), charcoal)
        line(c, [(54, 329), (1026, 329)], rgb(0xd4d6d4), 2)
        for k in 0..<n { title(c, names[k], xs[k], 275, label, k == i ? charcoal : gray, true) }
        let center = lerp(xs[j], xs[i], p)
        let w = lerp(sizes[j], sizes[i], p) + 16
        fill(c, box(center - w / 2, 325, w, 8), accent, 4)
        let a = box(197, 393, 291, 192)
        let b = box(592, 393, 291, 192)
        for rect in [a, b] { shade(c, rect, 18, white, 16) }
        photo(c, sketch, a, 18, 1, 0.5, true)
        if p < 1 { photo(c, images[j], b, 18) }
        opacity(c, p) { photo(c, images[i], b, 18) }
        outline(c, b.insetBy(dx: -6, dy: -6), accent, 24, 4)
        arrow(c, 540, 488, 20, charcoal)
        let inputBox = box(51, 647, 978, 208)
        shade(c, inputBox, 40, white, 19)
        for (k, s) in text.enumerated() {
            title(c, s, 93, 751 + 52 * (Double(k) - Double(text.count - 1) * 0.5), body, charcoal)
        }
        disk(c, 936, 751, 48, charcoal)
        arrow(c, 936, 751, 18, white)
        let result = box(49, 909, 982, 755)
        shade(c, result, 25, white)
        let reveal = m.intro == 0 ? 1 : smoothstep(m.intro, m.intro + slide, t)
        if reveal < 1 {
            photo(c, sketch, result, 25, 1, 0.5, true)
            opacity(c, 1 - reveal) {
                fill(c, box(431, 1545, 218, 75), charcoal, 38)
                for k in 0...2 {
                    let u = Double(k)
                    disk(c, 502 + 38 * u, 1584 - 7 * sin(8 * t - 1.2 * u), 8, white)
                }
            }
        }
        if p < 1 { photo(c, images[j], result, 25) }
        opacity(c, reveal * p) { photo(c, images[i], result, 25) }
        outline(c, result, rgb(0x192e28, 0.11), 25)
    }
}
