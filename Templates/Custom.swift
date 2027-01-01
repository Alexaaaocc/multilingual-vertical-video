import CoreGraphics
import CoreText
import Foundation

// Open scene entry point. The renderer supplies a top-left coordinate system and time in seconds.
private struct FabricDemo: Decodable {
    struct Item: Decodable { let image: String, color: String, name: Localized }
    let brand: String, secondsPerItem: Double, slideSeconds: Double, head1: Localized, head2: Localized,
        items: [Item]
}
func customScene(_ lang: Lang) -> Scene {
    let model: FabricDemo = read("custom.json")
    let hold = model.secondsPerItem
    let slide = model.slideSeconds
    guard !model.items.isEmpty, model.items.count <= 10, slide > 0, hold > slide else {
        stop("Check custom items and timing")
    }
    let logo = picture(model.brand)
    let font = makeFont(lang.bold, size: 54)
    let head = makeFont(lang.bold, size: lang == .ja ? 106 : 115)
    let h1 = fitted(localized(model.head1, lang, "head1"), head, 950, "head1")
    let h2 = fitted(localized(model.head2, lang, "head2"), head, 950, "head2")
    let materials = model.items.map { item -> (image: CGImage, color: CGColor, name: String) in
        guard item.color.first == "#", item.color.count == 7, let n = Int(item.color.dropFirst(), radix: 16)
        else { stop("Expected a colour like #245e49") }
        return (
            picture(item.image), rgb(n), fitted(localized(item.name, lang, item.image), font, 840, "material")
        )
    }
    let count = materials.count
    let pitch = min(143.0, 815.0 / Double(count))
    let xs = (0..<count).map { 470.0 + pitch * (Double($0) - Double(count - 1) * 0.5) }
    let events = (0..<count).map { ("color.\($0+1)", Double($0) * hold) }
    return Scene(
        hold * Double(count), [0, hold + slide / 2, hold + slide] + events.dropFirst(2).map { $0.1 + slide },
        events: events
    ) { c, t, _ in
        let step = Step(t: t, hold: hold, slide: slide, count: count)
        let item = materials[step.index]
        let p = step.progress
        fill(c, screenRect, cream)
        brand(c, logo, box(64, 113, 221, 58), charcoal)
        title(
            c, String(format: "%02d   /   %02d", step.index + 1, count), 913, 144,
            makeFont("HelveticaNeue-Medium", size: 38), charcoal, true)
        title(c, h1, 59, 297, head, charcoal)
        title(c, h2, 59, 428, head, charcoal)
        let frame = box(0, 555, 1080, 810)
        if p < 1 { photo(c, materials[step.previous].image, frame) }
        opacity(c, p) { photo(c, item.image, frame) }
        title(c, item.name, 66, 1468, font, charcoal)
        let x = lerp(xs[step.previous], xs[step.index], p)
        let r = min(pitch * 0.33, 46)
        for (i, m) in materials.enumerated() { disk(c, xs[i], 1600, r, m.color) }
        outline(c, box(x - r - 10, 1600 - r - 10, 2 * r + 20, 2 * r + 20), charcoal, r + 10, 5)
    }
}
