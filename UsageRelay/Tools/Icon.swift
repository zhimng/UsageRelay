// Regenerate AppIcon.icns from Tools/Icon.png. Run from UsageRelay: swift Tools/Icon.swift
import AppKit

let source = NSImage(
  contentsOfFile: "Tools/Icon.png")!
let set = FileManager.default.temporaryDirectory.appendingPathComponent(
  UUID().uuidString + ".iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let pixels = size * scale
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    context.imageInterpolation = .high
    NSGraphicsContext.current = context
    // macOS icon grid: an 824 point rounded square centered in 1024.
    let unit = CGFloat(pixels) / 1024
    let rect = NSRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit)
    NSBezierPath(roundedRect: rect, xRadius: 185 * unit, yRadius: 185 * unit).addClip()
    source.draw(in: rect)
    let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
    try rep.representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
  }
}
let tool = try Process.run(
  URL(fileURLWithPath: "/usr/bin/iconutil"),
  arguments: ["-c", "icns", set.path, "-o", "AppIcon.icns"])
tool.waitUntilExit()
try FileManager.default.removeItem(at: set)
exit(tool.terminationStatus)
