#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputPath = CommandLine.arguments[1]
let fm = FileManager.default
let tempDir = fm.temporaryDirectory.appendingPathComponent("docker-monitor-icon-\(UUID().uuidString)")
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset")
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tempDir) }

func drawIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: s, height: s)

    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let scale = s / 1024.0
    ctx.scaleBy(x: scale, y: scale)

    let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let cornerRadius: CGFloat = 185
    let tilePath = CGPath(roundedRect: tileRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Soft outer drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14),
        blur: 28,
        color: NSColor.black.withAlphaComponent(0.45).cgColor
    )
    ctx.addPath(tilePath)
    ctx.setFillColor(NSColor(red: 0.031, green: 0.071, blue: 0.133, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()

    // Maritime midnight-navy gradient
    let cs = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(red: 0.031, green: 0.071, blue: 0.133, alpha: 1.0).cgColor,
        NSColor(red: 0.059, green: 0.153, blue: 0.271, alpha: 1.0).cgColor,
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
    }

    // Cyan radial back-glow
    let glowColors = [
        NSColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 0.28).cgColor,
        NSColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 0.0).cgColor,
    ] as CFArray
    if let rad = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            rad,
            startCenter: CGPoint(x: 512, y: 490),
            startRadius: 20,
            endCenter: CGPoint(x: 512, y: 490),
            endRadius: 370,
            options: []
        )
    }

    // Stacked container blocks (AppKit y-up coordinate space)
    let blocks: [(CGFloat, CGFloat)] = [
        (295, 515),
        (398, 515),
        (501, 515),
        (398, 618),
        (501, 618),
    ]
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -4),
        blur: 14,
        color: NSColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 0.45).cgColor
    )
    for (idx, (bx, by)) in blocks.enumerated() {
        let blockRect = CGRect(x: bx, y: by, width: 88, height: 82)
        let blockPath = CGPath(roundedRect: blockRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
        ctx.addPath(blockPath)
        let fill = idx >= 3
            ? NSColor(red: 0.878, green: 0.949, blue: 0.996, alpha: 1.0)
            : NSColor(red: 0.576, green: 0.839, blue: 0.988, alpha: 1.0)
        ctx.setFillColor(fill.cgColor)
        ctx.fillPath()
    }

    // Whale hull + tail fin
    let hullRect = CGRect(x: 225, y: 292, width: 490, height: 196)
    let hullPath = CGPath(roundedRect: hullRect, cornerWidth: 96, cornerHeight: 96, transform: nil)
    ctx.addPath(hullPath)
    ctx.setFillColor(NSColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 1.0).cgColor)
    ctx.fillPath()

    let tailRect = CGRect(x: 688, y: 398, width: 112, height: 142)
    let tailPath = CGPath(roundedRect: tailRect, cornerWidth: 46, cornerHeight: 46, transform: nil)
    ctx.addPath(tailPath)
    ctx.setFillColor(NSColor(red: 0.055, green: 0.647, blue: 0.914, alpha: 1.0).cgColor)
    ctx.fillPath()

    // Whale eye highlight
    ctx.addEllipse(in: CGRect(x: 288, y: 382, width: 26, height: 26))
    ctx.setFillColor(NSColor(red: 0.031, green: 0.071, blue: 0.133, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Glowing emerald active status dot (top-right)
    let dotColor = NSColor(red: 0.204, green: 0.827, blue: 0.600, alpha: 1.0)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 20, color: dotColor.withAlphaComponent(0.75).cgColor)
    ctx.addEllipse(in: CGRect(x: 736, y: 736, width: 72, height: 72))
    ctx.setFillColor(dotColor.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Inner glass rim highlight
    ctx.addPath(tilePath)
    ctx.setLineWidth(6)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.14).cgColor)
    ctx.strokePath()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, px) in entries {
    let data = drawIcon(size: px)
    try data.write(to: iconsetDir.appendingPathComponent(name))
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outputPath]
try proc.run()
proc.waitUntilExit()
if proc.terminationStatus != 0 {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(proc.terminationStatus)
}
