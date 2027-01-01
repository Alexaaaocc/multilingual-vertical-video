import CoreGraphics
import CoreText
import Foundation

let charcoal = rgb(0x1e2322)
let white = rgb(0xffffff)
let cream = rgb(0xf9f6ef)
func rgb(_ value: Int, _ alpha: Double = 1) -> CGColor {
    CGColor(
        red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255,
        blue: Double(value & 255) / 255, alpha: alpha)
}
func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: x, y: y, width: w, height: h)
}
func roundPath(_ b: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: b, cornerWidth: radius, cornerHeight: radius, transform: nil)
}
func fill(_ c: CGContext, _ rect: CGRect, _ color: CGColor, _ radius: CGFloat = 0) {
    c.setFillColor(color)
    c.addPath(roundPath(rect, radius))
    c.fillPath()
}
func outline(_ c: CGContext, _ rect: CGRect, _ color: CGColor, _ radius: CGFloat = 0, _ size: CGFloat = 2) {
    c.setStrokeColor(color)
    c.setLineWidth(size)
    c.addPath(roundPath(rect, radius))
    c.strokePath()
}
func shade(_ c: CGContext, _ b: CGRect, _ radius: CGFloat, _ color: CGColor, _ blur: CGFloat = 27) {
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10), blur: blur, color: rgb(0x17212c, 0.15))
    fill(c, b, color, radius)
    c.restoreGState()
}
func disk(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: CGColor) {
    c.setFillColor(color)
    c.fillEllipse(in: box(x - r, y - r, 2 * r, 2 * r))
}
func line(_ c: CGContext, _ xy: [(CGFloat, CGFloat)], _ color: CGColor, _ weight: CGFloat = 3) {
    c.beginPath()
    for (i, p) in xy.enumerated() {
        let pt = CGPoint(x: p.0, y: p.1)
        if i == 0 { c.move(to: pt) } else { c.addLine(to: pt) }
    }
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.setStrokeColor(color)
    c.setLineWidth(weight)
    c.strokePath()
}
func arrow(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: CGColor) {
    line(c, [(x - s, y), (x + s, y)], color, 4)
    line(c, [(x, y - s), (x + s, y), (x, y + s)], color, 4)
}
func checkmark(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: CGColor) {
    line(c, [(x - s, y), (x - s * 0.26, y + s * 0.68), (x + s, y - s * 0.61)], color, max(3, s * 0.21))
}
func paper(_ c: CGContext, _ a: Int, _ b: Int) {
    let g = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(a), rgb(b)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 1920), options: [])
}
func opacity(_ c: CGContext, _ a: Double, _ draw: () -> Void) {
    if a <= 0 { return }
    c.saveGState()
    c.setAlpha(min(a, 1))
    draw()
    c.restoreGState()
}
func title(
    _ c: CGContext, _ text: String, _ x: CGFloat, _ y: CGFloat, _ font: CTFont, _ color: CGColor,
    _ center: Bool = false
) {
    if center {
        drawCenteredText(c, text: text, centerX: x, centerY: y, font: font, color: color)
    } else {
        drawLeftText(c, text: text, x: x, centerY: y, font: font, color: color)
    }
}
func brand(_ c: CGContext, _ image: CGImage, _ b: CGRect, _ color: CGColor) {
    let k = min(b.width / CGFloat(image.width), b.height / CGFloat(image.height))
    let w = CGFloat(image.width) * k
    let h = CGFloat(image.height) * k
    drawTintedLogo(c, maskImage: image, rect: box(b.midX - w / 2, b.midY - h / 2, w, h), color: color)
}
func photo(
    _ c: CGContext, _ image: CGImage, _ b: CGRect, _ radius: CGFloat = 0, _ zoom: CGFloat = 1,
    _ focus: CGFloat = 0.5, _ fit: Bool = false
) {
    let sx = b.width / CGFloat(image.width)
    let sy = b.height / CGFloat(image.height)
    let s = (fit ? min(sx, sy) : max(sx, sy)) * zoom
    let w = CGFloat(image.width) * s
    let h = CGFloat(image.height) * s
    let dst = box(b.minX + (b.width - w) * focus, b.midY - h / 2, w, h)
    c.saveGState()
    c.addPath(roundPath(b, radius))
    c.clip()
    drawImageTopDown(c, image: image, rect: dst)
    c.restoreGState()
}
func lerp(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }
struct Step {
    let index: Int, previous: Int
    let progress: Double
    init(t: Double, hold: Double, slide: Double, count: Int) {
        index = min(count - 1, max(0, Int(floor(t / hold + 1e-8))))
        previous = max(0, index - 1)
        progress = index == 0 ? 1 : smoothstep(0, slide, t - Double(index) * hold)
    }
}
func cursor(_ c: CGContext, _ x: Double, _ y: Double, _ click: Double = 0) {
    let pulse = sin(Double.pi * clamp(click, 0, 1))
    if pulse > 0 { disk(c, x, y, 42 * pulse, rgb(0xbc622a, 0.20)) }
    c.saveGState()
    c.translateBy(x: x, y: y)
    let s = 1 - 0.2 * pulse
    c.scaleBy(x: s, y: s)
    c.beginPath()
    c.move(to: .zero)
    for p in [(2.0, 44.0), (13, 33), (22, 52), (31, 48), (22, 29), (39, 28)] {
        c.addLine(to: CGPoint(x: p.0, y: p.1))
    }
    c.closePath()
    c.setLineWidth(3)
    c.setStrokeColor(white)
    c.setFillColor(charcoal)
    c.setLineJoin(.round)
    c.drawPath(using: .fillStroke)
    c.restoreGState()
}
func position(_ t: Double, _ stops: [(Double, Double, Double)]) -> (Double, Double) {
    guard let next = stops.firstIndex(where: { $0.0 > t }) else { return (stops.last!.1, stops.last!.2) }
    if next == 0 { return (stops[0].1, stops[0].2) }
    let a = stops[next - 1]
    let b = stops[next]
    let p = smoothstep(a.0, b.0, t)
    return (lerp(a.1, b.1, p), lerp(a.2, b.2, p))
}
struct EndCard {
    let logo: CGImage, address: String?, label: String, font: CTFont
    init(_ image: CGImage, _ address: String?, _ copy: Localized, _ lang: Lang) {
        logo = image
        self.address = address
        font = makeFont(lang.bold, size: 51)
        label = fitted(localized(copy, lang, "button"), font, 680, "button")
        if let url = address { _ = fitted(url, makeFont("HelveticaNeue-Medium", size: 49), 655, "address") }
    }
    func draw(_ c: CGContext, _ p: Double) {
        let simple = address == nil
        fill(c, screenRect, simple ? rgb(0x18201d) : rgb(0xfafaf9))
        brand(c, logo, box(304, 444, 472, 116), simple ? white : charcoal)
        let y = (simple ? 953.0 : 1274.0) + 20 * (1 - smoothstep(0, 0.18, p))
        let w = width(label, font) + 148
        fill(c, box(540 - w / 2, y - 67, w, 134), simple ? white : rgb(0xe6e7e5), 67)
        title(c, label, 540, y, font, charcoal, true)
        if let address = address {
            outline(c, box(96, 851, 888, 146), rgb(0xb8bdbb), 73, 4)
            outline(c, box(151, 884, 58, 58), charcoal, 29, 5)
            line(c, [(201, 934), (226, 957)], charcoal, 5)
            line(c, [(250, 890), (250, 958)], rgb(0x838a86), 3)
            let count = Int(floor(Double(address.count) * clamp((p - 0.045) / 0.31, 0, 1)))
            title(
                c, String(address.prefix(count)), 278, 924, makeFont("HelveticaNeue-Medium", size: 49),
                charcoal)
            let click = clamp((p - 0.55) / 0.12, 0, 1)
            disk(c, 912, 924, 56 - 6 * sin(click * Double.pi), rgb(0xd5dad7))
            arrow(c, 912, 924, 22, charcoal)
            let q = smoothstep(0.33, 0.57, p)
            opacity(c, smoothstep(0.31, 0.4, p) * (1 - smoothstep(0.76, 0.89, p))) {
                cursor(c, 1015 - 96 * q, 1060 - 128 * q, click)
            }
        }
    }
}
