// Packs several VM captures into ONE image: N screens cost 1 image of the 64-image
// per-request budget instead of N. Labels are drawn into the image, so a montage
// still identifies which machine each panel came from.
//
// usage: mont <out.png> [-cols N] [-cell WxH] [label=]<path> ...
//   e.g. mont all.png mono=a.png cga=b.png ega=c.png vga=d.png
//
// The working pattern for batch 9: stage a command on up to four VMs WITHOUT Enter,
// capture each, `mont` the four prompt lines into one image, view that ONE image to
// read all four echoes back, then send Enter. Four commands cost one image.
//
// Cells default to 1400x1000 -- big enough that 80x25 text stays readable when four
// panels share one image. Do not shrink cells to save tokens: the budget is an image
// COUNT, and an unreadable panel costs a second look, which costs more.
//
// Draws through CGContext + CoreText (no AppKit drawing path needed).
// ⚠ View a montage at quality medium or high. `quality: "low"` thumbnails a canvas
// this size into unreadable grey blocks -- which was once mis-read as a drawing bug.
import Foundation
import CoreGraphics
import ImageIO
import CoreText
import AppKit

let args = CommandLine.arguments
var out = ""
var cols = 2
var cellW = 1400.0
var cellH = 1000.0
var items: [(String, String)] = []

var i = 1
while i < args.count {
    let a = args[i]
    if a == "-cols", i + 1 < args.count, let n = Int(args[i + 1]) { cols = max(1, n); i += 2; continue }
    if a == "-cell", i + 1 < args.count {
        let p = args[i + 1].split(separator: "x")
        if p.count == 2, let w = Double(p[0]), let h = Double(p[1]) { cellW = w; cellH = h }
        i += 2; continue
    }
    if let eq = a.firstIndex(of: "="), !a.hasPrefix("/"), !a.hasPrefix(".") {
        items.append((String(a[..<eq]), String(a[a.index(after: eq)...]))); i += 1; continue
    }
    if out.isEmpty { out = a; i += 1; continue }
    items.append(((a as NSString).lastPathComponent, a)); i += 1
}
guard !out.isEmpty, !items.isEmpty else {
    FileHandle.standardError.write("usage: mont <out.png> [-cols N] [-cell WxH] [label=]<path> ...\n".data(using: .utf8)!)
    exit(2)
}

func loadCG(_ path: String) -> CGImage? {
    guard let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
}

let pad: CGFloat = 12
let labelH: CGFloat = 30
let n = items.count
let rows = (n + cols - 1) / cols
let blockH = labelH + CGFloat(cellH)
let W = Int(CGFloat(cols) * CGFloat(cellW) + CGFloat(cols + 1) * pad)
let H = Int(CGFloat(rows) * blockH + CGFloat(rows + 1) * pad)

guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
      let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                          space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    FileHandle.standardError.write("mont: cannot allocate canvas \(W)x\(H)\n".data(using: .utf8)!)
    exit(3)
}

ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
ctx.interpolationQuality = .high

let font = CTFontCreateWithName("Menlo-Bold" as CFString, 19, nil)
func drawLabel(_ s: String, x: CGFloat, y: CGFloat) {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String):
            CGColor(red: 0.35, green: 1.0, blue: 0.45, alpha: 1.0),
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
    ctx.textPosition = CGPoint(x: x, y: y)
    CTLineDraw(line, ctx)
}

for (idx, item) in items.enumerated() {
    let c = idx % cols, r = idx / cols
    let x = pad + CGFloat(c) * (CGFloat(cellW) + pad)
    // Row 0 is at the TOP: canvas y grows upward, so the first row sits near H.
    let blockTop = pad + CGFloat(r) * (blockH + pad)
    let labelY = CGFloat(H) - blockTop - labelH + 6
    let imgY = CGFloat(H) - blockTop - labelH - CGFloat(cellH)

    drawLabel(item.0, x: x + 4, y: labelY)
    ctx.setFillColor(CGColor(gray: 0.10, alpha: 1))
    ctx.fill(CGRect(x: x, y: imgY, width: CGFloat(cellW), height: CGFloat(cellH)))

    guard let cg = loadCG(item.1) else { drawLabel("MISSING " + item.1, x: x + 4, y: imgY + CGFloat(cellH) / 2); continue }
    let s = min(CGFloat(cellW) / CGFloat(cg.width), CGFloat(cellH) / CGFloat(cg.height))
    let w = CGFloat(cg.width) * s, h = CGFloat(cg.height) * s
    ctx.draw(cg, in: CGRect(x: x + (CGFloat(cellW) - w) / 2, y: imgY + (CGFloat(cellH) - h) / 2, width: w, height: h))
}

guard let png = ctx.makeImage() else { FileHandle.standardError.write("mont: no image\n".data(using: .utf8)!); exit(4) }
let url = URL(fileURLWithPath: out)
guard let dst = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
    FileHandle.standardError.write("mont: cannot create PNG destination\n".data(using: .utf8)!); exit(5)
}
CGImageDestinationAddImage(dst, png, nil)
guard CGImageDestinationFinalize(dst) else { FileHandle.standardError.write("mont: PNG write failed\n".data(using: .utf8)!); exit(6) }
print("mont: \(n) panels -> \(out) (\(W)x\(H)) = 1 image")
