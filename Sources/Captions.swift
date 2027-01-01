import CoreText
import Foundation

// Caption files contain text keyed by events, never a second list of timestamps.
extension Scene {
    func frameIndex(_ seconds: Double) -> Int {
        Int(ceil(seconds * Double(FPS) - 1e-8))
    }
    func captions(_ lang: Lang) -> String? {
        guard let path = cli.captions else { return nil }
        let groups: [String: Localized] = read(path)
        let unknown = Set(groups.keys).subtracting(events.map { $0.0 })
        guard unknown.isEmpty else {
            stop("Unknown caption event(s) in \(path): \(unknown.sorted().joined(separator:", "))")
        }
        let selected = events.filter { groups[$0.0] != nil }
        guard !selected.isEmpty else { stop("No caption events in \(path)") }
        let font = makeFont(lang.face, size: 40)
        func timestamp(_ frame: Int) -> String {
            let ms = Int((1000 * Double(frame) / Double(FPS)).rounded())
            return String(
                format: "%02d:%02d:%02d,%03d", ms / 3_600_000, (ms / 60000) % 60, (ms / 1000) % 60, ms % 1000)
        }
        var result = [String]()
        for (index, event) in selected.enumerated() {
            let start = frameIndex(event.1)
            let end = index + 1 < selected.count ? frameIndex(selected[index + 1].1) : count
            guard start < end else { stop("Caption \(event.0) occupies no frames. Check timing.") }
            let entries = groups[event.0]!
            if entries.isEmpty { continue }  // An explicit empty map closes a cue.
            let text = localized(entries, lang, event.0)
            let lines = wrap(text, font, lang, 900, 2, "captions." + event.0)
            let cps = Double(text.filter { !$0.isWhitespace }.count) * Double(FPS) / Double(end - start)
            let limit = lang == .en ? 18.0 : 9.0
            guard cps <= limit else {
                stop("Caption \(event.0) in \(lang.rawValue) exceeds \(Int(limit)) characters per second.")
            }
            result.append(
                "\(result.count+1)\n\(timestamp(start)) --> \(timestamp(end))\n"
                    + lines.joined(separator: "\n"))
        }
        guard !result.isEmpty else { stop("Caption file contains only empty markers.") }
        return result.joined(separator: "\n\n") + "\n"
    }
}
