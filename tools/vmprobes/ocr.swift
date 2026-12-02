// macOS Vision OCR for VM screenshots: reads a screen as TEXT so the image never
// enters the conversation (the engine caps a request at 64 images; text is free).
//
// usage: ocr <image.png> [--boxes]
//   --boxes  prints each row's left edge as a column hint (for spotting layout/indent)
//
// Feed it the UPSCALED capture (cap.sh's *_big.png), never the raw 1x grab: at
// ~4 px per glyph Vision returns garbage. Language correction is OFF on purpose --
// it "corrects" DOS punctuation (`C:\>dir a:` -> `C > dir a`) and the echo check
// depends on punctuation surviving.
//
// Limits, stated so nobody over-trusts it: it cannot see colour, intensity,
// inverse video or blink, and it cannot see the cursor. Attribute/adapter
// rendering still needs a real look at the pixels.
import Foundation
import Vision
import AppKit

let args = CommandLine.arguments
guard args.count >= 2 else {
    FileHandle.standardError.write("usage: ocr <image.png> [--boxes]\n".data(using: .utf8)!)
    exit(2)
}
let wantBoxes = args.contains("--boxes")

guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, nil),
      let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
    FileHandle.standardError.write("ocr: cannot decode \(args[1])\n".data(using: .utf8)!)
    exit(3)
}

final class Row { var y: CGFloat; var parts: [(x: CGFloat, s: String)]; init(_ y: CGFloat) { self.y = y; parts = [] } }

var rows: [Row] = []
let sem = DispatchSemaphore(value: 0)

let req = VNRecognizeTextRequest { r, err in
    defer { sem.signal() }
    if err != nil { return }
    guard let obs = r.results as? [VNRecognizedTextObservation] else { return }
    var items: [(y: CGFloat, h: CGFloat, x: CGFloat, s: String)] = []
    for o in obs {
        guard let t = o.topCandidates(1).first else { continue }
        let b = o.boundingBox            // normalized, origin BOTTOM-left
        items.append((b.midY, b.height, b.minX, t.string))
    }
    // Vision's own order is unreliable across a text screen; regroup by row.
    items.sort { $0.y != $1.y ? $0.y > $1.y : $0.x < $1.x }
    for it in items {
        // Same row if the mid-Y difference is under ~0.6 of a glyph height.
        if let last = rows.last, abs(last.y - it.y) < max(it.h, 0.004) * 0.6 {
            last.parts.append((it.x, it.s))
        } else {
            let r = Row(it.y); r.parts.append((it.x, it.s)); rows.append(r)
        }
    }
}
req.recognitionLevel = .accurate
req.usesLanguageCorrection = false
req.recognitionLanguages = ["en-US"]

let handler = VNImageRequestHandler(cgImage: img, options: [:])
do { try handler.perform([req]) } catch {
    FileHandle.standardError.write("ocr: \(error)\n".data(using: .utf8)!)
    exit(4)
}
sem.wait()

print("# ocr \(args[1])  \(img.width)x\(img.height)  rows=\(rows.count)")
for r in rows {
    let line = r.parts.sorted { $0.x < $1.x }.map { $0.s }.joined(separator: " ")
    if wantBoxes { print(String(format: "%5.3f | %@", r.y, line)) } else { print(line) }
}
