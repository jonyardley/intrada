import AVFoundation
import AppKit

let args = CommandLine.arguments
guard args.count == 6, let step = Double(args[3]), let columns = Int(args[5]), step > 0, columns > 0 else {
    FileHandle.standardError.write(Data("usage: ios-record-frames.swift <video> <frames-dir> <step-seconds> <sheet.png> <columns>\n".utf8))
    exit(2)
}
let video = URL(fileURLWithPath: args[1])
let framesDir = args[2]
let sheetPath = args[4]

let asset = AVURLAsset(url: video)
let duration = CMTimeGetSeconds(try await asset.load(.duration))
let generator = AVAssetImageGenerator(asset: asset)
generator.appliesPreferredTrackTransform = true
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
generator.maximumSize = CGSize(width: 390, height: 844)

var names: [String] = []
var t = 0.0
while t < duration {
    let name = String(format: "f%05.2f.png", t)
    if let image = try? await generator.image(at: CMTime(seconds: t, preferredTimescale: 600)).image,
       let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: "\(framesDir)/\(name)"))
        names.append(name)
    }
    t += step
}
guard !names.isEmpty else {
    FileHandle.standardError.write(Data("no frames read from \(args[1])\n".utf8))
    exit(1)
}

let cellW = 195, cellH = 422, label = 18
let rows = (names.count + columns - 1) / columns
let sheet = NSImage(size: NSSize(width: cellW * columns, height: (cellH + label) * rows))
sheet.lockFocus()
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: cellW * columns, height: (cellH + label) * rows).fill()
for (i, name) in names.enumerated() {
    let x = (i % columns) * cellW
    let y = (rows - 1 - i / columns) * (cellH + label)
    NSImage(contentsOfFile: "\(framesDir)/\(name)")?.draw(in: NSRect(x: x, y: y, width: cellW, height: cellH))
    (name as NSString).draw(at: NSPoint(x: x + 4, y: y + cellH + 2), withAttributes: [.font: NSFont.systemFont(ofSize: 12)])
}
sheet.unlockFocus()
try NSBitmapImageRep(data: sheet.tiffRepresentation!)!
    .representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: sheetPath))
print("\(names.count) frames, \(Int(duration * 10) / 10) s")
