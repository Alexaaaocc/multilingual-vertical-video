import AVFoundation
import Foundation

let fm = FileManager.default
let mode = cli.mode
let baseDir = cli.output
let jobs = cli.langs.map { lang -> (Lang, Scene, String) in
    let scene = buildScene(lang)
    let name = "\(cli.kind)_\(lang.rawValue)_\(FPS)" + (cli.guides ? "_guides" : "")
    return (lang, scene, name)
}
func check(_ job: (Lang, Scene, String)) {
    let (lang, scene, name) = job
    guard scene.count == jobs[0].1.count,
        scene.events.elementsEqual(jobs[0].1.events, by: { $0.0 == $1.0 && $0.1 == $1.1 })
    else { stop("The selected languages must share the timeline.") }
    _ = scene.audioSource()
    let captions = scene.captions(lang)
    var paths = mode == "render" ? [name + ".mp4", name + ".json"] : mode == "preview" ? [name] : []
    if mode == "render" && captions != nil { paths.append(name + ".srt") }
    for path in paths where fm.fileExists(atPath: baseDir.appendingPathComponent(path).path) {
        stop("\(path) exists. Pick a fresh --out directory.")
    }
    print("CHECK  \(name)  \(scene.count) frames  \(scene.events.count) events")
}
for job in jobs { check(job) }
if mode == "check" { exit(0) }
do {
    try fm.createDirectory(at: baseDir, withIntermediateDirectories: true)
    for (lang, scene, name) in jobs {
        print("\(mode.uppercased())  \(name)")
        fflush(stdout)
        let dir = mode == "render" ? baseDir : baseDir.appendingPathComponent(name, isDirectory: true)
        let events: [[String: Any]] = scene.events.map { (id, time) in
            ["id": id, "seconds": time, "frame": scene.frameIndex(time)]
        }
        var report: [String: Any] = [
            "template": cli.kind, "language": lang.rawValue, "fps": FPS, "width": W, "height": H,
            "expectedFrames": scene.count, "events": events, "previewFrames": scene.frameSamples,
        ]
        if mode == "preview" {
            try scene.preview(dir)
        } else {
            report["verified"] = try scene.render(dir.appendingPathComponent(name + ".mp4"))
        }
        if let captions = scene.captions(lang) {
            try Data(captions.utf8).write(
                to: dir.appendingPathComponent(name + ".srt"), options: .withoutOverwriting)
            report["subtitles"] = name + ".srt"
        }
        let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: dir.appendingPathComponent(name + ".json"), options: .withoutOverwriting)
        print("OK  \(dir.path)/\(name)")
    }
} catch { stop("File or media error. \(error)") }
