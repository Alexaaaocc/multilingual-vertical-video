import AVFoundation
import CoreGraphics
import CoreText
import Foundation

let W = 1080
let H = 1920
let sceneNames = ["gallery", "showcase", "walkthrough", "compare", "custom"]
let screenRect = CGRect(x: 0, y: 0, width: W, height: H)
enum Lang: String, CaseIterable {
    case en
    case zhTW = "zh-TW"
    case ja, ko
    static func parse(_ s: String) -> Lang {
        let key = ["en": "en", "zhtw": "zh-TW", "zh-tw": "zh-TW", "ja": "ja", "ko": "ko"][s.lowercased()]
        guard let k = key, let lang = Lang(rawValue: k) else {
            stop("Unsupported language \(s). Choose en, zh-TW, ja or ko.")
        }
        return lang
    }
    var face: String {
        switch self {
        case .en: return "HelveticaNeue"
        case .zhTW: return "PingFangTC-Regular"
        case .ja: return "HiraginoSans-W3"
        case .ko: return "AppleSDGothicNeo-Regular"
        }
    }
    var bold: String {
        switch self {
        case .en: return "HelveticaNeue-Bold"
        case .zhTW: return "PingFangTC-Semibold"
        case .ja: return "HiraginoSans-W6"
        case .ko: return "AppleSDGothicNeo-SemiBold"
        }
    }
    var wordBreak: Bool { self == .en || self == .ko }
}
typealias Localized = [String: String]
func stop(_ msg: String) -> Never {
    FileHandle.standardError.write(Data(("ERROR  " + msg + "\n").utf8))
    exit(2)
}
struct Options {
    var project = URL(fileURLWithPath: "examples/room", isDirectory: true)
    var output = URL(fileURLWithPath: "output", isDirectory: true)
    var kind = "gallery", mode = "preview", fps = 60
    var langs = Lang.allCases
    var audio: URL?
    var captions: String?
    var muted = false, guides = false
    init() {
        let args = CommandLine.arguments
        var i = 1
        func next(_ flag: String) -> String {
            i += 1
            guard i < args.count, !args[i].hasPrefix("--") else { stop("Missing value for \(flag)") }
            return args[i]
        }
        var modes = [String]()
        while i < args.count {
            let arg = args[i]
            switch arg {
            case "--template": kind = next(arg)
            case "--project": project = URL(fileURLWithPath: next(arg), isDirectory: true)
            case "--out": output = URL(fileURLWithPath: next(arg), isDirectory: true)
            case "--fps":
                guard let n = Int(next(arg)), [30, 60].contains(n) else { stop("Use 30 or 60 fps") }
                fps = n
            case "--lang", "--locale", "--locales":
                let l = next(arg)
                langs =
                    l == "all"
                    ? Lang.allCases
                    : l.split(separator: ",").map {
                        Lang.parse(String($0).trimmingCharacters(in: .whitespaces))
                    }
            case "--preview", "--render", "--check": modes.append(String(arg.dropFirst(2)))
            case "--audio": audio = URL(fileURLWithPath: next(arg))
            case "--captions": captions = next(arg)
            case "--mute": muted = true
            case "--guides", "--safe-zone": guides = true
            case "--help", "-h", "--list":
                print(
                    """
                    Multilingual vertical video  ·  1080x1920  ·  60 fps by default
                    gallery       sequential artwork, selected style and matching prompt
                    showcase      16:9 video, two stills and scrolling copy
                    walkthrough   timed cursor actions and call to action
                    compare       one source, multiple visual treatments
                    custom        editable Swift scene, fabric selector example

                    ./render.sh --template gallery --project examples/room --lang en,zh-TW,ja,ko --preview
                    ./render.sh --template compare --lang all --render --out output --fps 60
                    Options: --check | --preview | --render   --fps 30|60   --audio FILE | --mute   --guides (preview)
                    Optional: --captions captions/gallery.json (event-keyed subtitles, relative to project)
                    """)
                exit(0)
            default: stop("Unknown flag \(arg). Run --help.")
            }
            i += 1
        }
        guard modes.count < 2 else { stop("Choose one mode only") }
        mode = modes.first ?? "preview"
        guard sceneNames.contains(kind) else { stop("Unknown template. Run --list.") }
        guard !langs.isEmpty, Set(langs).count == langs.count else {
            stop("Language list must be non-empty with no duplicates")
        }
        if guides && mode != "preview" { stop("--guides is for previews only") }
        if muted && audio != nil { stop("Choose --mute or --audio") }
    }
}
let cli = Options()
let FPS = cli.fps
let projectDir = cli.project
func input(_ relative: String) -> URL {
    if relative.isEmpty { stop("Empty input path") }
    let target = URL(fileURLWithPath: relative, relativeTo: projectDir).standardizedFileURL
    guard FileManager.default.isReadableFile(atPath: target.path) else {
        stop("Missing input \(target.path)")
    }
    return target
}
func read<T: Decodable>(_ name: String) -> T {
    do { return try JSONDecoder().decode(T.self, from: Data(contentsOf: input(name))) } catch {
        stop("Check \(name) — \(error)")
    }
}
func localized(_ map: Localized, _ lang: Lang, _ field: String) -> String {
    guard let text = map[lang.rawValue]?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
        stop("Missing \(lang.rawValue) text in \(field)")
    }
    return text
}
private var imageCache: [String: CGImage] = [:]
func picture(_ name: String) -> CGImage {
    if let c = imageCache[name] { return c }
    let url = input(name)
    guard let img = loadCGImage(url: url), img.width > 0, img.height > 0 else {
        stop("Cannot decode \(name)")
    }
    imageCache[name] = img
    return img
}
func width(_ text: String, _ font: CTFont) -> CGFloat {
    let attr = NSAttributedString(
        string: text, attributes: [NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font])
    return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attr), nil, nil, nil))
}
func fitted(_ text: String, _ font: CTFont, _ limit: CGFloat, _ field: String) -> String {
    let n = width(text, font)
    if text.contains("\n") || n > limit + 0.1 {
        stop("\(field) needs \(Int(ceil(n))) px, available \(Int(limit)) px on one line. Shorten the copy.")
    }
    return text
}
func wrap(_ text: String, _ font: CTFont, _ lang: Lang, _ maxW: CGFloat, _ limit: Int, _ field: String)
    -> [String]
{
    let separators = "。、，．。！？：；、’”」』）》】」…ー,.?!:;%)]"
    let noEnd = "（【《「『“‘(["
    var lines = [String]()
    for paragraph in text.components(separatedBy: "\n") {
        let byWord = lang.wordBreak
        let tokens =
            byWord
            ? paragraph.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            : paragraph.map(String.init)
        var line = ""
        for unit in tokens {
            let composed = line + (line.isEmpty || !byWord ? "" : " ") + unit
            if width(composed, font) <= maxW {
                line = composed
                continue
            }
            guard !line.isEmpty else { stop("\(field): one token exceeds the allowed width.") }
            var current = unit
            if !byWord {
                while line.count > 1 && (separators.contains(current.first!) || noEnd.contains(line.last!)) {
                    current = String(line.removeLast()) + current
                }
            }
            lines.append(line)
            line = current
        }
        if !line.isEmpty { lines.append(line) }
    }
    guard !lines.isEmpty, lines.count <= limit else {
        stop("\(lang.rawValue) / \(field): \(lines.count) lines, limit \(limit). Shorten or recompose.")
    }
    for item in lines { _ = fitted(item, font, maxW, "\(lang.rawValue) / \(field)") }
    return lines
}
struct Scene {
    let duration: Double
    let points: [Double]
    let sourceAudio: AVAsset?
    let events: [(String, Double)]
    let frame: (CGContext, Double, Bool) -> Void
    init(
        _ duration: Double, _ points: [Double], audio: AVAsset? = nil,
        events: [(String, Double)] = [("start", 0)], frame: @escaping (CGContext, Double, Bool) -> Void
    ) {
        guard duration.isFinite, duration * Double(FPS) >= 1, duration < 1_000_000 else {
            stop("Invalid duration")
        }
        self.duration = duration
        self.points = points
        self.sourceAudio = audio
        self.frame = frame
        guard points.allSatisfy({ $0.isFinite }), events.first?.1 == 0,
            events.allSatisfy({ $0.1.isFinite && $0.1 >= 0 && $0.1 < duration }),
            zip(events, events.dropFirst()).allSatisfy({ $0.1 <= $1.1 })
        else { stop("Invalid scene events") }
        guard Set(events.map { $0.0 }).count == events.count else {
            stop("Expected unique timeline event names")
        }
        self.events = events
    }
    var count: Int { Int(round(duration * Double(FPS))) }
}
func buildScene(_ lang: Lang) -> Scene {
    switch cli.kind {
    case "gallery": return gallery(lang)
    case "showcase": return showcase(lang)
    case "walkthrough": return walkthrough(lang)
    case "compare": return compareStyles(lang)
    case "custom": return customScene(lang)
    default: stop("Unknown scene")
    }
}
