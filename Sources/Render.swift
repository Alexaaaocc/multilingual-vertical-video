import AVFoundation
import CoreGraphics
import Foundation

private let cs = CGColorSpaceCreateDeviceRGB()
private let bits = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

extension Scene {
    var frameSamples: [Int] {
        Array(
            Set(
                ([0, count - 1] + points.map { Int((clamp($0, 0, duration) * Double(FPS)).rounded()) }).filter
                { (0..<count).contains($0) })
        ).sorted()
    }
    func paint(_ c: CGContext, _ index: Int, _ preview: Bool) {
        c.saveGState()
        c.translateBy(x: 0, y: CGFloat(H))
        c.scaleBy(x: 1, y: -1)
        c.setFillColor(white)
        c.fill(screenRect)
        frame(c, Double(index) / Double(FPS), preview)
        if preview && cli.guides {
            fill(c, box(0, 0, 1080, 96), rgb(0xdc3029, 0.26))
            fill(c, box(0, 1720, 1080, 200), rgb(0xdc3029, 0.26))
            fill(c, box(940, 1180, 140, 540), rgb(0xdc3029, 0.26))
            outline(c, box(2, 96, 1076, 1624), rgb(0xb32a28), 0, 3)
        }
        c.restoreGState()
    }
    func preview(_ dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for n in frameSamples {
            autoreleasepool {
                guard
                    let context = CGContext(
                        data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs,
                        bitmapInfo: bits)
                else { stop("Preview canvas allocation failed") }
                paint(context, n, true)
                guard let img = context.makeImage() else { stop("Preview frame failed") }
                savePNG(img, to: dir.appendingPathComponent(String(format: "%05d.png", n)))
            }
        }
    }
    func encode(_ file: URL) throws {
        let writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
        let compression: [String: Any] = [
            AVVideoAverageBitRateKey: 7_500_000,
            AVVideoAllowFrameReorderingKey: false, AVVideoExpectedSourceFrameRateKey: FPS,
            AVVideoMaxKeyFrameIntervalKey: 2 * FPS,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        ]
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
            AVVideoCompressionPropertiesKey: compression,
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input, sourcePixelBufferAttributes: attrs)
        guard writer.canAdd(input) else { stop("H.264 writer does not support the requested format") }
        writer.add(input)
        guard writer.startWriting() else {
            stop("Cannot start H.264 writer. \(String(describing:writer.error))")
        }
        writer.startSession(atSourceTime: .zero)
        func at(_ i: Int) -> CMTime { CMTime(value: Int64(i), timescale: Int32(FPS)) }
        for n in 0..<count {
            let since = Date()
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing && Date().timeIntervalSince(since) < 90 else {
                    stop("H.264 writer stalled at frame \(n). \(String(describing:writer.error))")
                }
                Thread.sleep(forTimeInterval: 0.002)
            }
            autoreleasepool {
                var result: CVPixelBuffer?
                guard let pool = adaptor.pixelBufferPool,
                    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &result) == kCVReturnSuccess,
                    let buf = result, CVPixelBufferLockBaseAddress(buf, []) == kCVReturnSuccess,
                    let base = CVPixelBufferGetBaseAddress(buf),
                    let c = CGContext(
                        data: base, width: W, height: H, bitsPerComponent: 8,
                        bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: cs, bitmapInfo: bits)
                else { stop("Pixel buffer allocation failed") }
                paint(c, n, false)
                c.flush()
                CVPixelBufferUnlockBaseAddress(buf, [])
                guard adaptor.append(buf, withPresentationTime: at(n)) else {
                    stop("Cannot write frame \(n). \(String(describing:writer.error))")
                }
            }
            if n % 240 == 0 {
                print("  \(n) / \(count)")
                fflush(stdout)
            }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: at(count))
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        guard sem.wait(timeout: .now() + 120) == .success, writer.status == .completed else {
            stop("Writer failed. \(String(describing:writer.error))")
        }
    }
    func audioSource() -> AVAssetTrack? {
        if cli.muted { return nil }
        if let source = cli.audio {
            guard let a = AVURLAsset(url: source).tracks(withMediaType: .audio).first else {
                stop("No readable audio in \(source.lastPathComponent)")
            }
            return a
        }
        return sourceAudio?.tracks(withMediaType: .audio).first
    }
    func render(_ url: URL) throws -> [String: Any] {
        let fm = FileManager.default
        let scratch = url.deletingLastPathComponent().appendingPathComponent(
            ".render-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: scratch) }
        let video = scratch.appendingPathComponent("track.mp4")
        let mixed = scratch.appendingPathComponent("combined.mp4")
        let sound = audioSource()
        try encode(video)
        if let a = sound { try mux(video, a, mixed) }
        let file = sound == nil ? video : mixed
        let report = try verify(file, count, sound != nil)
        try fm.moveItem(at: file, to: url)
        return report
    }
}

private func mux(_ video: URL, _ audio: AVAssetTrack, _ dest: URL) throws {
    let composition = AVMutableComposition()
    let asset = AVURLAsset(url: video)
    guard let v = asset.tracks(withMediaType: .video).first,
        let cv = composition.addMutableTrack(
            withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
        let ca = composition.addMutableTrack(
            withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { stop("Cannot build AV composition") }
    try cv.insertTimeRange(v.timeRange, of: v, at: .zero)
    let n = min(audio.timeRange.duration, v.timeRange.duration)
    try ca.insertTimeRange(CMTimeRange(start: audio.timeRange.start, duration: n), of: audio, at: .zero)
    guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough),
        export.supportedFileTypes.contains(.mp4)
    else { stop("Supply a compatible AAC/M4A file, or use --mute.") }
    export.outputURL = dest
    export.outputFileType = .mp4
    export.shouldOptimizeForNetworkUse = true
    export.timeRange = CMTimeRange(start: .zero, duration: v.timeRange.duration)
    let sem = DispatchSemaphore(value: 0)
    export.exportAsynchronously { sem.signal() }
    guard sem.wait(timeout: .now() + 180) == .success, export.status == .completed else {
        stop("Audio passthrough failed. Use AAC/M4A or --mute. \(String(describing:export.error))")
    }
}

// Read back the finished video, including the optional remux, before releasing it to the user.
private func verify(_ file: URL, _ count: Int, _ withAudio: Bool) throws -> [String: Any] {
    let asset = AVURLAsset(url: file)
    let target = Double(count) / Double(FPS)
    guard let track = asset.tracks(withMediaType: .video).first,
        track.naturalSize == CGSize(width: W, height: H),
        abs(track.timeRange.duration.seconds - target) < 0.001,
        abs(Double(track.nominalFrameRate) - Double(FPS)) < 0.01,
        abs(asset.duration.seconds - target) < 0.002,
        (asset.tracks(withMediaType: .audio).first != nil) == withAudio
    else {
        stop(
            "Unexpected video size, frame rate, duration or audio. Expected \(count) frames at \(FPS) fps, got \(asset.duration.seconds) seconds."
        )
    }
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(
        track: track,
        outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        ])
    output.alwaysCopiesSampleData = false
    reader.add(output)
    guard reader.startReading() else { stop("Read-back failed") }
    var n = 0
    var worst = 0.0
    while let sample = output.copyNextSampleBuffer() {
        let pts = sample.presentationTimeStamp.seconds
        let err = abs(pts - Double(n) / Double(FPS))
        guard CMSampleBufferGetImageBuffer(sample) != nil, err < 0.0006 else {
            stop("Bad frame or timestamp at frame \(n) (\(pts)s).")
        }
        worst = max(worst, err)
        n += 1
    }
    guard reader.status == .completed, n == count else { stop("Decoded \(n) of \(count) frames.") }
    return [
        "decodedFrames": n, "maxPTSErrorMs": worst * 1000, "audio": withAudio,
        "duration": track.timeRange.duration.seconds,
    ]
}
