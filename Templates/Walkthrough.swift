import AVFoundation
import CoreGraphics
import CoreText
import Foundation

private struct Walkthrough: Decodable {
    let seconds, enter, styleOpen, pickStyle, styleClose, dimensionOpen, pickDimension, dimensionClose, send,
        render, move, done, endStart: Double
    let brand: String, address: String?, hero: String, video: String?, sketch: String, button: Localized
    let headline, label, placeholder, request, styleLabel, formatLabel, go, result, doneLabel: Localized
    let styles: [Localized], choice: Int, formatChoices: [String], formatChoice: Int
}
func walkthrough(_ lang: Lang) -> Scene {
    let m: Walkthrough = read("walkthrough.json")
    let events: [(String, Double)] = [
        ("start", 0), ("input", m.enter), ("style.open", m.styleOpen), ("style.pick", m.pickStyle),
        ("style.close", m.styleClose), ("format.open", m.dimensionOpen), ("format.pick", m.pickDimension),
        ("format.close", m.dimensionClose), ("submit", m.send), ("waiting", m.render),
        ("result.move", m.move), ("result.ready", m.done), ("cta", m.endStart),
    ]
    guard zip(events, events.dropFirst()).allSatisfy({ $0.1 + 0.06 < $1.1 }), m.seconds > m.endStart,
        (1...4).contains(m.styles.count), (1...4).contains(m.formatChoices.count),
        m.styles.indices.contains(m.choice), m.formatChoices.indices.contains(m.formatChoice)
    else { stop("Check walkthrough event times, menu sizes and selected indices.") }
    let logo = picture(m.brand)
    let hero = picture(m.hero)
    let sketch = picture(m.sketch)
    let clip = m.video.map { AVURLAsset(url: input($0)) }
    var reader: SequentialFrameReader?
    var videoSeconds = 0.0
    if let clip = clip {
        guard let track = clip.tracks(withMediaType: .video).first,
            track.preferredTransform.isIdentity, abs(track.timeRange.start.seconds) < 0.001,
            track.timeRange.duration.seconds > 0
        else { stop("Supply an upright clip starting at 0.") }
        videoSeconds = track.timeRange.duration.seconds
    }
    let end = EndCard(logo, m.address, m.button, lang)
    let head = makeFont(lang.bold, size: 67)
    let ui = makeFont(lang.bold, size: 33)
    let body = makeFont(lang.face, size: 35)
    func l(_ map: Localized, _ name: String, _ f: CTFont, _ max: Double) -> String {
        fitted(localized(map, lang, name), f, max, name)
    }
    let headline = l(m.headline, "headline", head, 952)
    let studio = l(m.label, "label", ui, 839)
    let placeholder = l(m.placeholder, "placeholder", body, 878)
    let lines = wrap(localized(m.request, lang, "request"), body, lang, 878, 5, "request")
    let styleTitle = l(m.styleLabel, "styleLabel", ui, 291)
    let format = l(m.formatLabel, "formatLabel", ui, 184)
    let choose = l(m.go, "go", ui, 203)
    let result = l(m.result, "result", ui, 643)
    let done = l(m.doneLabel, "doneLabel", ui, 212)
    let styles = m.styles.map { l($0, "styles", ui, 291) }
    let formats = m.formatChoices.map { fitted($0, ui, 184, "format") }
    guard !formats.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
        stop("Empty format label")
    }
    let total = lines.map { $0.count }.reduce(0, +)
    let accent = rgb(0xb34f28)
    let muted = rgb(0x727671)
    let styleY = 1458.0 - Double(styles.count - 1 - m.choice) * 82
    let formatY = 1458.0 - Double(formats.count - 1 - m.formatChoice) * 82
    let stops: [(Double, Double, Double)] = [
        (0, 891, 1403), (m.enter, 296, 1297), (m.styleOpen, 276, 1582),
        (m.pickStyle, 327, styleY), (m.styleClose, 327, styleY), (m.dimensionOpen, 568, 1585),
        (m.pickDimension, 595, formatY), (m.dimensionClose, 595, formatY), (m.send, 869, 1586),
        (m.render, 869, 1586),
    ]
    let points = [
        0.0, m.enter + (m.styleOpen - m.enter) / 2, m.pickStyle + 0.05, m.pickDimension + 0.05, m.send + 0.06,
        m.render + 0.1, (m.move + m.done) / 2, m.done + 0.1, m.endStart + (m.seconds - m.endStart) * 0.6,
    ]
    return Scene(m.seconds, points, events: events) { c, t, preview in
        if t >= m.endStart {
            end.draw(c, (t - m.endStart) / (m.seconds - m.endStart))
            return
        }
        paper(c, 0xfffefb, 0xe8e6e2)
        brand(c, logo, box(399, 115, 282, 68), charcoal)
        title(c, headline, 540, 287, head, charcoal, true)
        let root = box(42, 387, 996, 560)
        shade(c, root, 27, white)
        if let clip = clip {
            let localTime = min(videoSeconds - 0.0001, videoSeconds * t / m.endStart)
            if preview {
                photo(c, extractFrame(asset: clip, at: max(0, localTime)), root, 27)
            } else {
                if reader == nil { reader = SequentialFrameReader(asset: clip) }
                photo(c, reader!.frame(at: localTime), root, 27)
            }
        } else {
            photo(c, hero, root, 27, 1.01 + 0.06 * smoothstep(0, m.done, t), 0.50)
        }
        let q = smoothstep(m.move, m.done, t)
        if q < 1 {
            c.saveGState()
            c.translateBy(x: 0, y: 230 * q)
            c.setAlpha(1 - smoothstep(0, 0.55, q))
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            shade(c, box(42, 1013, 996, 677), 36, white, 27)
            let thumbnail = box(93, 1066, 144, 99)
            photo(c, sketch, thumbnail, 12)
            outline(c, thumbnail, rgb(0xc3c6c3), 12, 2)
            title(c, studio, 263, 1115, ui, charcoal)
            line(c, [(94, 1193), (984, 1193)], rgb(0xe1e2df), 2)
            var remaining = Int(ceil(Double(total) * clamp((t - m.enter) / (m.styleOpen - m.enter), 0, 1)))
            if t < m.enter {
                title(c, placeholder, 98, 1253, body, muted)
            } else {
                for (i, s) in lines.enumerated() {
                    let piece = String(s.prefix(max(0, remaining)))
                    let y = 1251.0 + Double(i) * 49
                    title(c, piece, 98, y, body, charcoal)
                    if t < m.styleOpen && remaining >= 0 && remaining < s.count {
                        let x = 100 + width(piece, body)
                        line(c, [(x, y - 20), (x, y + 18)], accent, 3)
                    }
                    remaining -= s.count
                }
            }
            func field(_ x: Double, _ w: Double, _ txt: String, _ opened: Bool) {
                let rect = box(x, 1531, w, 104)
                fill(c, rect, rgb(0xf4f4f2), 29)
                if opened { outline(c, rect, accent, 29, 3) }
                title(c, txt, x + 22, 1583, ui, charcoal)
                let z = x + w - 40
                line(c, [(z - 10, 1578), (z, 1588), (z + 10, 1578)], charcoal, 4)
            }
            let a = t >= m.styleOpen && t < m.styleClose
            let b = t >= m.dimensionOpen && t < m.dimensionClose
            field(89, 365, t >= m.pickStyle ? styles[m.choice] : styleTitle, a)
            field(472, 259, t >= m.pickDimension ? formats[m.formatChoice] : format, b)
            let pulse = sin(Double.pi * clamp((t - m.send) / 0.19, 0, 1))
            fill(
                c, box(749, 1531, 244, 104).insetBy(dx: 7 * pulse, dy: 5 * pulse),
                t >= m.render ? charcoal : accent, 32)
            if t < m.render {
                title(c, choose, 871, 1583, ui, white, true)
            } else {
                for k in 0...2 {
                    let ix = Double(k)
                    disk(c, 833 + ix * 38, 1584 - 8 * sin(10 * t - ix * 1.2), 8, white)
                }
            }
            func menu(_ x: Double, _ w: Double, _ items: [String], _ selected: Int, _ time: Double) {
                let y = 1417.0 - 82.0 * Double(items.count - 1)
                let rect = box(x, y - 10, w, Double(items.count) * 82 + 20)
                shade(c, rect, 23, white, 24)
                outline(c, rect, rgb(0xdadbd6), 23)
                for (i, s) in items.enumerated() {
                    let rowY = y + 41 + 82 * Double(i)
                    let active = i == selected && t >= time - 0.14
                    if active { fill(c, box(x + 8, rowY - 38, w - 16, 76), rgb(0xf9e9de), 17) }
                    title(c, s, x + 22, rowY, ui, active ? accent : charcoal)
                    if active && t >= time { checkmark(c, x + w - 32, rowY, 13, accent) }
                }
            }
            if a { menu(89, 365, styles, m.choice, m.pickStyle) }
            if b { menu(472, 259, formats, m.formatChoice, m.pickDimension) }
            let xy = position(t, stops)
            var click = 0.0
            for start in [m.enter, m.styleOpen, m.pickStyle, m.dimensionOpen, m.pickDimension, m.send]
            where t >= start && t < start + 0.18 {
                click = (t - start) / 0.18
            }
            if t < m.render { cursor(c, xy.0, xy.1, click) }
            c.endTransparencyLayer()
            c.restoreGState()
        }
        if q > 0 {
            let y = 1014.0 + 380 * (1 - q)
            opacity(c, smoothstep(0.28, 1, q)) {
                c.beginTransparencyLayer(auxiliaryInfo: nil)
                shade(c, box(42, y, 996, 676), 36, white)
                title(c, result, 89, y + 78, ui, charcoal)
                if t >= m.done {
                    let labelW = width(done, ui) + 91
                    fill(c, box(989 - labelW, y + 44, labelW, 68), rgb(0xe6f3e9), 34)
                    checkmark(c, 1021 - labelW, y + 78, 13, rgb(0x236539))
                    title(c, done, 1046 - labelW, y + 78, ui, rgb(0x236539))
                }
                photo(c, hero, box(81, y + 130, 918, 516), 21, 1.0, 0.5)
                c.endTransparencyLayer()
            }
        }
    }
}
