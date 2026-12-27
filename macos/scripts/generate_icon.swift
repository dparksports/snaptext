#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

/// Generates a crisp Apple HIG macOS squircle app icon (1024x1024) and compiles AppIcon.icns.
let args = CommandLine.arguments
let outIcnsPath = args.count > 1 ? args[1] : "macos/Resources/AppIcon.icns"
let outPreviewPath = args.count > 2 ? args[2] : "assets/AppIcon-1024.png"

func renderIcon(size: Int) -> NSImage {
    let s = CGFloat(size)
    let image = NSImage(size: NSSize(width: s, height: s))
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // Apple HIG macOS icon grid: ~80.5% squircle centered with subtle drop shadow
    let inset = s * 0.0975
    let box = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = box.width * 0.2237
    let squircle = CGPath(roundedRect: box, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Outer drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.032, color: NSColor.black.withAlphaComponent(0.32).cgColor)
    ctx.addPath(squircle)
    ctx.setFillColor(NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.22, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle and draw rich indigo-to-cobalt gradient
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(calibratedRed: 0.16, green: 0.24, blue: 0.58, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.30, alpha: 1.0).cgColor
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: box.midX, y: box.maxY),
            end: CGPoint(x: box.midX, y: box.minY),
            options: []
        )
    }

    // Subtle radial glow behind center
    let glowColors = [
        NSColor(calibratedRed: 0.22, green: 0.72, blue: 0.98, alpha: 0.22).cgColor,
        NSColor(calibratedRed: 0.22, green: 0.72, blue: 0.98, alpha: 0.0).cgColor
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: box.midX, y: box.midY),
            startRadius: 0,
            endCenter: CGPoint(x: box.midX, y: box.midY),
            endRadius: box.width * 0.48,
            options: []
        )
    }

    // Inner subtle border highlight
    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.004))
    ctx.strokePath()
    ctx.restoreGState()

    // Viewfinder corner brackets
    let vfSize = box.width * 0.56
    let vfRect = CGRect(
        x: box.midX - vfSize / 2,
        y: box.midY - vfSize / 2,
        width: vfSize,
        height: vfSize
    )
    let arm = vfSize * 0.24
    let r = vfSize * 0.10
    let strokeW = max(1.5, s * 0.042)

    ctx.saveGState()
    ctx.setStrokeColor(NSColor.white.cgColor)
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Top-left bracket
    let tl = CGMutablePath()
    tl.move(to: CGPoint(x: vfRect.minX, y: vfRect.maxY - arm))
    tl.addLine(to: CGPoint(x: vfRect.minX, y: vfRect.maxY - r))
    tl.addQuadCurve(to: CGPoint(x: vfRect.minX + r, y: vfRect.maxY), control: CGPoint(x: vfRect.minX, y: vfRect.maxY))
    tl.addLine(to: CGPoint(x: vfRect.minX + arm, y: vfRect.maxY))
    ctx.addPath(tl)

    // Top-right bracket
    let tr = CGMutablePath()
    tr.move(to: CGPoint(x: vfRect.maxX - arm, y: vfRect.maxY))
    tr.addLine(to: CGPoint(x: vfRect.maxX - r, y: vfRect.maxY))
    tr.addQuadCurve(to: CGPoint(x: vfRect.maxX, y: vfRect.maxY - r), control: CGPoint(x: vfRect.maxX, y: vfRect.maxY))
    tr.addLine(to: CGPoint(x: vfRect.maxX, y: vfRect.maxY - arm))
    ctx.addPath(tr)

    // Bottom-left bracket
    let bl = CGMutablePath()
    bl.move(to: CGPoint(x: vfRect.minX, y: vfRect.minY + arm))
    bl.addLine(to: CGPoint(x: vfRect.minX, y: vfRect.minY + r))
    bl.addQuadCurve(to: CGPoint(x: vfRect.minX + r, y: vfRect.minY), control: CGPoint(x: vfRect.minX, y: vfRect.minY))
    bl.addLine(to: CGPoint(x: vfRect.minX + arm, y: vfRect.minY))
    ctx.addPath(bl)

    // Bottom-right bracket
    let br = CGMutablePath()
    br.move(to: CGPoint(x: vfRect.maxX - arm, y: vfRect.minY))
    br.addLine(to: CGPoint(x: vfRect.maxX - r, y: vfRect.minY))
    br.addQuadCurve(to: CGPoint(x: vfRect.maxX, y: vfRect.minY + r), control: CGPoint(x: vfRect.maxX, y: vfRect.minY))
    br.addLine(to: CGPoint(x: vfRect.maxX, y: vfRect.minY + arm))
    ctx.addPath(br)
    ctx.strokePath()
    ctx.restoreGState()

    // Stylized recognized text bars inside the viewfinder
    let lineH = max(1.5, s * 0.044)
    let lineGap = vfSize * 0.18
    let startX = vfRect.minX + vfSize * 0.22
    let widths: [CGFloat] = [vfSize * 0.56, vfSize * 0.44, vfSize * 0.34]
    let yPositions: [CGFloat] = [box.midY + lineGap, box.midY, box.midY - lineGap]

    for (idx, w) in widths.enumerated() {
        let barRect = CGRect(x: startX, y: yPositions[idx] - lineH / 2, width: w, height: lineH)
        let barPath = CGPath(roundedRect: barRect, cornerWidth: lineH / 2, cornerHeight: lineH / 2, transform: nil)
        ctx.addPath(barPath)
        let alpha: CGFloat = idx == 0 ? 0.95 : (idx == 1 ? 0.85 : 0.72)
        ctx.setFillColor(NSColor.white.withAlphaComponent(alpha).cgColor)
        ctx.fillPath()
    }

    // Glowing cyan I-beam / cursor accent at the end of the third line
    let cursorX = startX + widths[2] + vfSize * 0.08
    let cursorH = lineH * 1.9
    let cursorRect = CGRect(x: cursorX, y: yPositions[2] - cursorH / 2, width: max(1.5, s * 0.028), height: cursorH)
    let cursorPath = CGPath(roundedRect: cursorRect, cornerWidth: cursorRect.width / 2, cornerHeight: cursorRect.width / 2, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: s * 0.02, color: NSColor(calibratedRed: 0.35, green: 0.88, blue: 1.0, alpha: 0.9).cgColor)
    ctx.addPath(cursorPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.90, blue: 1.0, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    image.unlockFocus()
    return image
}

func savePNG(_ image: NSImage, to url: URL) throws {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 1)
    }
    try png.write(to: url)
}

let fm = FileManager.default
let tempIconset = fm.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try fm.createDirectory(at: tempIconset, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tempIconset) }

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    let img = renderIcon(size: px)
    try savePNG(img, to: tempIconset.appendingPathComponent(name))
    if name == "icon_512x512@2x.png" {
        let previewURL = URL(fileURLWithPath: outPreviewPath)
        try fm.createDirectory(at: previewURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try savePNG(img, to: previewURL)
    }
}

let icnsURL = URL(fileURLWithPath: outIcnsPath)
try fm.createDirectory(at: icnsURL.deletingLastPathComponent(), withIntermediateDirectories: true)

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", tempIconset.path, "-o", icnsURL.path]
try proc.run()
proc.waitUntilExit()
if proc.terminationStatus != 0 {
    exit(proc.terminationStatus)
}
print("Generated \(icnsURL.path) and \(outPreviewPath)")
