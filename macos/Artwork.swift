// Moilang's mark and colors come from moi-language/moidoks (mark.svg, site.css).
import AppKit

let arguments = CommandLine.arguments
let mark = NSImage(contentsOfFile: arguments[1])!
let version = arguments[2]
let files = FileManager.default

func color(_ rgb: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

// Render at an explicit pixel density, independent of the build host's display.
func render(_ name: String, width: Int, height: Int, scale: Int, draw: () -> Void) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width * scale,
        pixelsHigh: height * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name))
}

func drawIcon(_ size: CGFloat) {
    let transform = NSAffineTransform()
    transform.scale(by: size / 1024)
    transform.concat()
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                            xRadius: 188, yRadius: 188)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -16)
    shadow.shadowBlurRadius = 26
    shadow.shadowColor = color(0x000000, 0.4)
    shadow.set()
    color(0x191a1d).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0x38393f), ending: color(0x151619))!.draw(in: tile, angle: -90)
    color(0xffffff, 0.20).setStroke()
    tile.lineWidth = 6
    tile.stroke()
    mark.draw(in: NSRect(x: 206, y: 235, width: 612, height: 554))
}

func label(_ text: String, at x: CGFloat, centerY: CGFloat, font: NSFont,
           ink: NSColor, alignment: NSTextAlignment = .center) {
    let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]
    let size = text.size(withAttributes: style)
    let left = alignment == .left ? x : (alignment == .right ? x - size.width : x - size.width / 2)
    text.draw(at: NSPoint(x: left.rounded(), y: (centerY - size.height / 2).rounded()), withAttributes: style)
}

func background() {
    let rect = NSRect(x: 0, y: 0, width: 680, height: 420)
    NSGradient(starting: color(0x25262b), ending: color(0x18191c))!.draw(in: rect, angle: -80)
    // Thin, folded lines echo the diagonals in the M, clear of the Finder items.
    for index in 0..<16 {
        let x = CGFloat(index * 11)
        let fold = NSBezierPath()
        fold.move(to: NSPoint(x: 195 - x, y: -22))
        fold.line(to: NSPoint(x: 44 - x, y: 159))
        fold.line(to: NSPoint(x: -70 - x, y: 22))
        color(0xff6939, 0.12 + CGFloat(index) * 0.016).setStroke()
        fold.lineWidth = 1
        fold.stroke()
        let edge = NSBezierPath()
        edge.move(to: NSPoint(x: 685 + x, y: 304))
        edge.line(to: NSPoint(x: 570 + x, y: 166))
        edge.line(to: NSPoint(x: 738 + x, y: -36))
        color(0xffad54, 0.07 + CGFloat(index) * 0.013).setStroke()
        edge.stroke()
    }
    mark.draw(in: NSRect(x: 34, y: 361, width: 34, height: 31))
    label("Moilang", at: 78, centerY: 377, font: .systemFont(ofSize: 22, weight: .semibold),
          ink: color(0xfaf8f4), alignment: .left)
    label("SDK  " + version, at: 646, centerY: 377,
          font: .monospacedSystemFont(ofSize: 13, weight: .medium),
          ink: color(0xffad54), alignment: .right)
    color(0xffffff, 0.11).setFill()
    NSRect(x: 34, y: 336, width: 612, height: 1).fill()
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 298, y: 232))
    arrow.line(to: NSPoint(x: 382, y: 232))
    arrow.move(to: NSPoint(x: 366, y: 248))
    arrow.line(to: NSPoint(x: 382, y: 232))
    arrow.line(to: NSPoint(x: 366, y: 216))
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 4
    color(0xff8956).setStroke()
    arrow.stroke()
    // Finder renders black labels over custom backgrounds, even in dark mode.
    for center in [166, 514] {
        let frame = NSRect(x: center - 72, y: 143, width: 144, height: 28)
        color(0xffc489).setFill()
        NSBezierPath(roundedRect: frame, xRadius: 14, yRadius: 14).fill()
    }
    label("Drag Moilang to Applications", at: 340, centerY: 96,
          font: .systemFont(ofSize: 23, weight: .semibold), ink: color(0xfaf8f4))
    label("Open Moilang to start a Terminal session with moil and mpkg.", at: 340,
          centerY: 62, font: .systemFont(ofSize: 14), ink: color(0xc5c5c9))
}

try files.createDirectory(atPath: "Moi.iconset", withIntermediateDirectories: true)
for scale in [1, 2] {
    let suffix = scale == 1 ? "" : "@2x"
    for size in [16, 32, 128, 256, 512] {
        let file = "Moi.iconset/icon_\(size)x\(size)\(suffix).png"
        try render(file, width: size, height: size, scale: scale) { drawIcon(CGFloat(size)) }
    }
    try render("Background\(suffix).png", width: 680, height: 420, scale: scale, draw: background)
}
