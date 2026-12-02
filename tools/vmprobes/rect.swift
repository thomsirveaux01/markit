import CoreGraphics
import Foundation

// Print the window rectangle + onscreen state for a pid.
// Usage: ./rect <pid>   ->  "onscreen=<bool> x=<x> y=<y> w=<w> h=<h> name=<title>"
// docs/harness-86box.md: onscreen=true is the pre-check for EVERYTHING. If false the
// window is not on the active Space and no capture can show live content.

let args = CommandLine.arguments
guard args.count >= 2, let pid = Int32(args[1]) else {
    FileHandle.standardError.write("usage: rect <pid>\n".data(using: .utf8)!)
    exit(2)
}

let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else {
    print("no window list")
    exit(1)
}

var found = false
for w in list {
    guard let owner = w[kCGWindowOwnerPID as String] as? Int32, owner == pid else { continue }
    let layer = w[kCGWindowLayer as String] as? Int ?? -999
    let name = (w[kCGWindowName as String] as? String) ?? ""
    let onscreen = (w[kCGWindowIsOnscreen as String] as? Bool) ?? false
    var x = 0.0, y = 0.0, ww = 0.0, hh = 0.0
    if let b = w[kCGWindowBounds as String] as? [String: Any] {
        x = b["X"] as? Double ?? 0
        y = b["Y"] as? Double ?? 0
        ww = b["Width"] as? Double ?? 0
        hh = b["Height"] as? Double ?? 0
    }
    print("onscreen=\(onscreen) layer=\(layer) x=\(Int(x)) y=\(Int(y)) w=\(Int(ww)) h=\(Int(hh)) name=\(name)")
    found = true
}
if !found {
    // Also report whether the process has ANY window at all (off-Space windows
    // are absent from the on-screen list, so fall back to the full list).
    if let all = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] {
        let n = all.filter { ($0[kCGWindowOwnerPID as String] as? Int32) == pid }.count
        print("noscreen windows_total=\(n)")
    } else {
        print("noscreen")
    }
}
