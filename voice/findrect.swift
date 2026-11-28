// The film's rectangle on a screenshot: the bounding box of pure magenta (film.html's waiting screen), trimmed a little,
// 16:9. Prints "x y w h" in pixels.   swift findrect.swift <screenshot.png>
import AppKit
let img = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))!
let W = img.pixelsWide, H = img.pixelsHigh
var x0 = W, y0 = H, x1 = 0, y1 = 0
for y in stride(from: 0, to: H, by: 2) { for x in stride(from: 0, to: W, by: 2) {
  let c = img.colorAt(x: x, y: y)!
  if c.redComponent > 0.75 && c.blueComponent > 0.75 && c.greenComponent < 0.35 { x0 = min(x0, x); y0 = min(y0, y); x1 = max(x1, x); y1 = max(y1, y) }
} }
if x1 <= x0 { print("none"); exit(1) }
let pad = 8
var w = x1 - x0 - 2 * pad, h = Int(Double(w) * 9 / 16)
if h > y1 - y0 - 2 * pad { h = y1 - y0 - 2 * pad; w = Int(Double(h) * 16 / 9) }
let cx = (x0 + x1) / 2, cy = (y0 + y1) / 2
print(cx - w / 2, cy - h / 2, w, h)
