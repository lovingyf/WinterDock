// swift packaging/FinderGuide.swift <output directory>
// Finder draws all three icons. Only draw the instructions here.
import AppKit

let width = 640, height = 476
let target = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
if CommandLine.arguments.count == 3 && CommandLine.arguments[2] == "--verify" {
    let bookmark = try Data(contentsOf: target.appendingPathComponent("guide.bookmark"))
    var stale = false
    let resolved = try URL(resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
                           relativeTo: nil, bookmarkDataIsStale: &stale)
    let image = target.appendingPathComponent("volume/.background/guide.tiff")
    guard resolved.resolvingSymlinksInPath().path == image.resolvingSymlinksInPath().path,
          let artwork = NSImage(contentsOf: resolved), artwork.size == NSSize(width: width, height: height),
          Set(artwork.representations.map(\.pixelsWide)) == [640, 1280] else {
        print("访达背景文件或尺寸不正确")
        exit(1)
    }
    print("macOS 已定位盘内的双分辨率安装背景")
    exit(0)
}
let sheet = NSImage(contentsOfFile: "Resources/Art/Visitors.png")!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let tree = NSImage(cgImage: sheet.cropping(to: CGRect(x: 941, y: 937, width: 301, height: 306))!,
                   size: NSSize(width: 82, height: 83))
func rgb(_ tint: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(tint >> 16) / 255, green: CGFloat((tint >> 8) & 255) / 255,
            blue: CGFloat(tint & 255) / 255, alpha: 1)
}
let pine = 0x0b5945, ink = 0x193b34
@discardableResult
func label(_ string: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat = 14,
           _ weight: NSFont.Weight = .regular, _ color: Int = ink) -> CGFloat {
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                               .foregroundColor: rgb(color)]
    let s = string as NSString
    let bounds = s.size(withAttributes: attrs)
    precondition(x + bounds.width < CGFloat(width) - 22)
    s.draw(at: NSPoint(x: x, y: y - bounds.height / 2), withAttributes: attrs)
    return x + bounds.width
}
func step(_ n: Int, _ y: CGFloat, _ content: [(String, Int)]) {
    rgb(pine).setFill()
    NSBezierPath(ovalIn: NSRect(x: 32, y: y - 10, width: 20, height: 20)).fill()
    label(String(n), 38.4, y, 12, .bold, 0xffffff)
    var x: CGFloat = 65
    for (part, emphasis) in content {
        x = label(part, x, y, 14, emphasis == 0 ? .regular : .semibold, emphasis == 0 ? ink : emphasis)
    }
}
func glint(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Int) {
    let shape = NSBezierPath()
    shape.move(to: NSPoint(x: x, y: y - radius))
    for (u,v) in [(0.21,-0.22),(0.83,0.0),(0.21,0.22),(0.0,1.0),(-0.21,0.22),(-0.83,0.0),(-0.21,-0.22)] {
        shape.line(to: NSPoint(x: x + radius*u, y: y + radius*v))
    }
    rgb(color).setFill()
    shape.close()
    shape.fill()
}
func draw() {
    rgb(0xffffff).setFill()
    NSRect(x: 0, y: 0, width: width, height: height).fill()
    NSGradient(starting: rgb(0xe8f5ef), ending: rgb(0xffffff))!
        .draw(in: NSRect(x: 0, y: 0, width: width, height: 206), angle: 90)
    label("安装冬日小镇", 32, 35, 22, .bold, 0x104d3f)
    let flake = NSImage(systemSymbolName: "snowflake", accessibilityDescription: nil)!
        .withSymbolConfiguration(.init(paletteColors: [rgb(pine)]))!
    flake.draw(in: NSRect(x: 416, y: 27, width: 16, height: 16), from: .zero, operation: .sourceOver,
               fraction: 1, respectFlipped: true, hints: nil)
    label("菜单栏出现雪花即安装成功", 439, 35, 13, .medium, 0x43675d)

    // Finder centres are (145,120) and (495,120). Leave space for localized names.
    let arrow = NSBezierPath()
    arrow.lineWidth = 5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.move(to: NSPoint(x: 253, y: 120))
    arrow.line(to: NSPoint(x: 392, y: 120))
    arrow.move(to: NSPoint(x: 377, y: 105))
    arrow.line(to: NSPoint(x: 392, y: 120))
    arrow.line(to: NSPoint(x: 377, y: 135))
    rgb(pine).setStroke()
    arrow.stroke()
    for (x, r) in [(225,2),(236,3)] {
        rgb(0x73ac96).setFill()
        NSBezierPath(ovalIn: NSRect(x: x-r, y: 120-r, width: 2*r, height: 2*r)).fill()
    }
    glint(286, 94, 6, 0xe9ad3f)
    glint(302, 87, 3.5, 0xe9ad3f)
    glint(349, 144, 4.5, 0x81bda9)
    // Keep the right column clear for the installed-app shortcut at (495,249).
    step(1, 233, [("将 ",0),("WinterDock",ink),(" 拖进右上方的",0),("「应用程序」",pine),("。",0)])
    rgb(0xdcebe5).setFill()
    NSRect(x: 65, y: 258, width: 302, height: 0.75).fill()
    step(2, 283, [("复制完成后，双击右侧的",0),("「打开小镇」",pine),("。",0)])

    rgb(0xf0f7f4).setFill()
    NSRect(x: 0, y: 340, width: width, height: height-340).fill()
    label("若提示「无法验证」", 31, 368, 15, .semibold, pine)
    label("确认来源可信后再继续", 178, 368, 12, .regular, 0x527268)
    step(3, 405, [("关闭提示，打开 ",0),("系统设置  ›  隐私与安全性", pine),("。",0)])
    step(4, 440, [("在",0),("「安全性」",ink),("中找到 WinterDock，点",0),("「仍要打开」",0x065bb6),
                  ("，再点",0),("「打开」",ink),("。",0)])
    tree.draw(in: NSRect(x: 536, y: 363, width: 78, height: 79), from: .zero, operation: .sourceOver,
              fraction: 1, respectFlipped: true, hints: nil)
    glint(531, 388, 5, 0xe7ac44)
    glint(612, 371, 4, 0xe7ac44)
}

for scale in [1, 2] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width*scale, pixelsHigh: height*scale,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: rep)!
    graphics.cgContext.translateBy(x: 0, y: CGFloat(height*scale))
    graphics.cgContext.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: graphics.cgContext, flipped: true)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    rep.size = NSSize(width: width, height: height)
    try rep.representation(using: .tiff, properties: [.compressionMethod: NSBitmapImageRep.TIFFCompression.lzw.rawValue])!
        .write(to: target.appendingPathComponent("guide-\(scale)x.tiff"))
}
