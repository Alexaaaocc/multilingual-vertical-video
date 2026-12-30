#!/usr/bin/env swift
import Foundation
import AVFoundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AppKit

// ============================================================================
// breakdown_video.swift — Zero-ffmpeg Reference Video Contact Sheet Extractor
// Decodes N evenly spaced frames with burned-in Frame # and millisecond timecode
// so an Agent or editor can break down pacing without guessing timestamps!
// Usage: swift scripts/breakdown_video.swift output/showcase_en.mp4 output/breakdown_sheet.png
// ============================================================================

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("Usage: swift scripts/breakdown_video.swift <input.mp4> <output_sheet.png>\n", stderr)
    exit(1)
}
let asset = AVURLAsset(url: URL(fileURLWithPath: args[1]))
guard let track = asset.tracks(withMediaType: .video).first else { exit(1) }
let size = track.naturalSize.applying(track.preferredTransform)
let vw = abs(size.width), vh = abs(size.height)
let fps = Double(track.nominalFrameRate)
let dur = CMTimeGetSeconds(asset.duration)

let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero

let cols = 4, rows = 2, count = cols * rows
let tw = 360, th = Int(round(Double(tw) * Double(vh / vw)))
let cs = CGColorSpaceCreateDeviceRGB()
let sheet = CGContext(data: nil, width: cols * tw, height: rows * th, bitsPerComponent: 8, bytesPerRow: 0,
                      space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let font = NSFont.monospacedSystemFont(ofSize: 15, weight: .bold) as CTFont

for i in 0..<count {
    let ts = min(dur - 0.03, dur * Double(i) / Double(count))
    guard let cg = try? gen.copyCGImage(at: CMTime(seconds: ts, preferredTimescale: 600), actualTime: nil) else { continue }
    let c = i % cols, r = (rows - 1) - (i / cols)
    let dst = CGRect(x: c * tw, y: r * th, width: tw, height: th)
    sheet.draw(cg, in: dst)
    let fno = Int(round(ts * fps))
    let label = String(format: "F%03d · %04dms", fno, Int(round(ts * 1000)))
    sheet.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.72))
    sheet.fill(CGRect(x: dst.minX + 10, y: dst.maxY - 34, width: 156, height: 24))
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: label, attributes: [.font: font, .foregroundColor: CGColor.white]))
    sheet.textPosition = CGPoint(x: dst.minX + 18, y: dst.maxY - 27)
    CTLineDraw(line, sheet)
}

if let img = sheet.makeImage(),
   let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, UTType.png.identifier as CFString, 1, nil) {
    CGImageDestinationAddImage(dest, img, nil); CGImageDestinationFinalize(dest)
}
print(String(format: "[breakdown_video] %@ (%.2fs @ %.1ffps) -> %@", args[1], dur, fps, args[2]))
