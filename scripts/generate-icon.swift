#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

func renderIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let pad = size * 0.08
    let rect = CGRect(x: pad, y: pad, width: size - pad * 2, height: size - pad * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle outer drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.02), blur: size * 0.04, color: NSColor.black.withAlphaComponent(0.45).cgColor)
    ctx.addPath(squircle)
    ctx.setFillColor(NSColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // Obsidian gradient background
    let bgColors = [
        NSColor(red: 0.14, green: 0.155, blue: 0.21, alpha: 1.0).cgColor,
        NSColor(red: 0.075, green: 0.08, blue: 0.11, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
    }

    // Subtle ambient top glow
    let glowColors = [
        NSColor(red: 0.96, green: 0.72, blue: 0.28, alpha: 0.16).cgColor,
        NSColor(red: 0.24, green: 0.75, blue: 0.96, alpha: 0.08).cgColor,
        NSColor.clear.cgColor
    ] as CFArray
    if let radGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawRadialGradient(
            radGrad,
            startCenter: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.28),
            startRadius: 0,
            endCenter: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.28),
            endRadius: rect.width * 0.62,
            options: []
        )
    }

    // MacBook screen top bezel & notch bar
    let notchW = rect.width * 0.34
    let notchH = rect.height * 0.11
    let notchRect = CGRect(x: rect.midX - notchW / 2, y: rect.maxY - notchH, width: notchW, height: notchH + 10)
    let notchPath = CGPath(roundedRect: notchRect, cornerWidth: notchH * 0.45, cornerHeight: notchH * 0.45, transform: nil)
    ctx.addPath(notchPath)
    ctx.setFillColor(NSColor(red: 0.02, green: 0.02, blue: 0.03, alpha: 1.0).cgColor)
    ctx.fillPath()

    // Camera lens dot inside notch
    let camSize = notchH * 0.34
    let camRect = CGRect(x: rect.midX - camSize / 2, y: rect.maxY - notchH * 0.66, width: camSize, height: camSize)
    ctx.setFillColor(NSColor(red: 0.12, green: 0.24, blue: 0.38, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: camRect)

    // Expanded Notch Widget Wing card
    let wingW = rect.width * 0.78
    let wingH = rect.height * 0.34
    let wingRect = CGRect(x: rect.midX - wingW / 2, y: rect.midY - wingH * 0.15, width: wingW, height: wingH)
    let wingPath = CGPath(roundedRect: wingRect, cornerWidth: wingH * 0.26, cornerHeight: wingH * 0.26, transform: nil)
    ctx.addPath(wingPath)
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.08).cgColor)
    ctx.fillPath()
    ctx.addPath(wingPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
    ctx.setLineWidth(max(1.0, size * 0.004))
    ctx.strokePath()

    // Inside Widget Wing: 3 iconic elements (Spotify green dot, Amber Focus dial, Sky Calendar pill)
    // 1. Left: Music green waveform bars
    let leftCenterX = wingRect.minX + wingW * 0.20
    let barW = wingW * 0.032
    let heights: [CGFloat] = [0.24, 0.44, 0.32, 0.50, 0.28]
    for (idx, hRatio) in heights.enumerated() {
        let bx = leftCenterX + CGFloat(idx - 2) * (barW * 1.65) - barW / 2
        let bh = wingH * hRatio
        let by = wingRect.midY - bh / 2
        let barRect = CGRect(x: bx, y: by, width: barW, height: bh)
        ctx.addPath(CGPath(roundedRect: barRect, cornerWidth: barW / 2, cornerHeight: barW / 2, transform: nil))
        ctx.setFillColor(NSColor(red: 0.12, green: 0.84, blue: 0.38, alpha: 0.95).cgColor)
        ctx.fillPath()
    }

    // 2. Center: Warm Amber Focus Ring
    let ringDiameter = wingH * 0.52
    let ringRect = CGRect(x: wingRect.midX - ringDiameter / 2, y: wingRect.midY - ringDiameter / 2, width: ringDiameter, height: ringDiameter)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.14).cgColor)
    ctx.setLineWidth(max(2.0, size * 0.016))
    ctx.strokeEllipse(in: ringRect)

    ctx.beginPath()
    ctx.addArc(
        center: CGPoint(x: wingRect.midX, y: wingRect.midY),
        radius: ringDiameter / 2,
        startAngle: .pi / 2,
        endAngle: -.pi * 0.85,
        clockwise: true
    )
    ctx.setStrokeColor(NSColor(red: 0.96, green: 0.72, blue: 0.28, alpha: 1.0).cgColor)
    ctx.setLineCap(.round)
    ctx.setLineWidth(max(2.0, size * 0.016))
    ctx.strokePath()

    // 3. Right: Sky-blue Calendar Event Card
    let calW = wingW * 0.22
    let calH = wingH * 0.48
    let calRect = CGRect(x: wingRect.maxX - wingW * 0.08 - calW, y: wingRect.midY - calH / 2, width: calW, height: calH)
    ctx.addPath(CGPath(roundedRect: calRect, cornerWidth: calH * 0.24, cornerHeight: calH * 0.24, transform: nil))
    ctx.setFillColor(NSColor(red: 0.24, green: 0.75, blue: 0.96, alpha: 0.22).cgColor)
    ctx.fillPath()

    let accentBar = CGRect(x: calRect.minX + calW * 0.14, y: calRect.minY + calH * 0.22, width: max(2.0, size * 0.008), height: calH * 0.56)
    ctx.addPath(CGPath(roundedRect: accentBar, cornerWidth: accentBar.width / 2, cornerHeight: accentBar.width / 2, transform: nil))
    ctx.setFillColor(NSColor(red: 0.24, green: 0.75, blue: 0.96, alpha: 1.0).cgColor)
    ctx.fillPath()

    // Floating bottom dock pill below the wing
    let dockW = rect.width * 0.46
    let dockH = rect.height * 0.105
    let dockRect = CGRect(x: rect.midX - dockW / 2, y: wingRect.minY - dockH * 1.55, width: dockW, height: dockH)
    ctx.addPath(CGPath(roundedRect: dockRect, cornerWidth: dockH / 2, cornerHeight: dockH / 2, transform: nil))
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.14).cgColor)
    ctx.fillPath()
    ctx.addPath(CGPath(roundedRect: dockRect, cornerWidth: dockH / 2, cornerHeight: dockH / 2, transform: nil))
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.22).cgColor)
    ctx.setLineWidth(max(1.0, size * 0.003))
    ctx.strokePath()

    // Active amber pill inside dock
    let pillW = dockW * 0.34
    let pillH = dockH * 0.56
    let pillRect = CGRect(x: dockRect.minX + dockH * 0.25, y: dockRect.midY - pillH / 2, width: pillW, height: pillH)
    ctx.addPath(CGPath(roundedRect: pillRect, cornerWidth: pillH / 2, cornerHeight: pillH / 2, transform: nil))
    ctx.setFillColor(NSColor(red: 0.96, green: 0.72, blue: 0.28, alpha: 0.95).cgColor)
    ctx.fillPath()

    // 3 subtle icon dots in dock
    let dotD = dockH * 0.32
    for i in 0..<3 {
        let dx = pillRect.maxX + dockW * 0.11 + CGFloat(i) * (dotD * 2.0)
        let dotRect = CGRect(x: dx, y: dockRect.midY - dotD / 2, width: dotD, height: dotD)
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.55).cgColor)
        ctx.fillEllipse(in: dotRect)
    }

    // Inner glass rim highlight
    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
    ctx.setLineWidth(max(1.5, size * 0.006))
    ctx.strokePath()

    ctx.restoreGState()
    image.unlockFocus()
    return image
}

func savePNG(_ image: NSImage, to url: URL, pixelSize: Int) {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return }
    rep.size = NSSize(width: pixelSize, height: pixelSize)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
    NSGraphicsContext.restoreGraphicsState()
    if let data = rep.representation(using: .png, properties: [:]) {
        try? data.write(to: url)
    }
}

let args = CommandLine.arguments
let rootDir = args.count > 1 ? URL(fileURLWithPath: args[1]) : URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconsetDir = rootDir.appendingPathComponent("Resources/AppIcon.iconset", isDirectory: true)
let docsDir = rootDir.appendingPathComponent("docs", isDirectory: true)
try? FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: docsDir, withIntermediateDirectories: true)

let master = renderIcon(size: 1024)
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
    savePNG(master, to: iconsetDir.appendingPathComponent(name), pixelSize: px)
}
savePNG(master, to: docsDir.appendingPathComponent("app-icon.png"), pixelSize: 512)
print("Generated iconset and docs/app-icon.png")
