// Turn a full-screen recording of the film (Safari on the Mac) into the final video with the voice:
//   swift mux2.swift <screen.mov> <plan.json> <out.mp4> <x> <y> <w> <h>
// x y w h — the film's rectangle on the recording (pixels). The start is found by itself: the first frame after the
// magenta waiting screen of film.html (?auto=N).
import AVFoundation
import CoreImage
let a = CommandLine.arguments
let src = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let plan = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: a[2]))) as! [String: Any]
let crop = CGRect(x: Double(a[4])!, y: Double(a[5])!, width: Double(a[6])!, height: Double(a[7])!)
// 28.11 DRAFT=1 — a quick preview: 960×540, medium quality, no voice
let draft = ProcessInfo.processInfo.environment["DRAFT"] == "1"
let outW = draft ? 960.0 : 1920.0, outH = draft ? 540.0 : 1080.0
let sem = DispatchSemaphore(value: 0)
Task {
  let vt = try! await src.loadTracks(withMediaType: .video).first!
  let total = try! await src.load(.duration)
  // 1) where does the film start?
  let gen = AVAssetImageGenerator(asset: src); gen.requestedTimeToleranceBefore = .zero; gen.requestedTimeToleranceAfter = .zero
  // 28.11: while the film waits to start, the page is pure magenta — the film starts on the first frame after it
  var start = 0.0, seen = false
  var t = 0.3
  while t < min(CMTimeGetSeconds(total) - 5, 40) {
    if let cg = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil),
       let part = cg.cropping(to: CGRect(x: Int(crop.midX) - 20, y: Int(crop.midY) - 20, width: 40, height: 40)),
       let d = part.dataProvider?.data, let p = CFDataGetBytePtr(d) {
      let n = CFDataGetLength(d); var r = 0, g = 0, b = 0, cnt = 0, i = 0
      while i + 3 < n { b += Int(p[i]); g += Int(p[i + 1]); r += Int(p[i + 2]); cnt += 1; i += 16 }
      let magenta = cnt > 0 && r / cnt > 200 && b / cnt > 200 && g / cnt < 70
      if magenta { seen = true; start = 0 } else if seen && start == 0 { start = t }   // the LAST exit from magenta wins
    }
    t += 1.0 / 30
  }
  if a.count > 8, let s = Double(a[8]) { start = s }       // the start given by hand wins
  print("фильм начинается на", String(format: "%.2f", start), "с записи")
  let ms = (plan["ms"] as! NSNumber).doubleValue / 1000
  let comp = AVMutableComposition()
  let cv = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
  try! cv.insertTimeRange(CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600), duration: CMTime(seconds: ms, preferredTimescale: 600)), of: vt, at: .zero)
  // a draft has no voice — and no empty audio track (export refuses one)
  let ca = draft ? nil : comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
  for l in (draft ? [] : plan["lines"] as! [[String: Any]]) {
    let asset = AVURLAsset(url: URL(fileURLWithPath: l["file"] as! String))
    guard let at = try? await asset.loadTracks(withMediaType: .audio).first else { continue }
    let ad = try! await asset.load(.duration)
    try? ca!.insertTimeRange(CMTimeRange(start: .zero, duration: ad), of: at, at: CMTime(value: CMTimeValue((l["start_ms"] as! NSNumber).intValue), timescale: 1000))
  }
  // 2) crop to the film and scale to 1920×1080
  let vc = AVMutableVideoComposition(); vc.renderSize = CGSize(width: outW, height: outH); vc.frameDuration = CMTime(value: 1, timescale: 30)
  let ins = AVMutableVideoCompositionInstruction(); ins.timeRange = CMTimeRange(start: .zero, duration: comp.duration)
  let li = AVMutableVideoCompositionLayerInstruction(assetTrack: cv)
  let k = outW / crop.width
  li.setTransform(CGAffineTransform(translationX: -crop.minX, y: -crop.minY).concatenating(CGAffineTransform(scaleX: k, y: k)), at: .zero)
  ins.layerInstructions = [li]; vc.instructions = [ins]
  let out = URL(fileURLWithPath: a[3]); try? FileManager.default.removeItem(at: out)
  let ex = AVAssetExportSession(asset: comp, presetName: draft ? AVAssetExportPreset960x540 : AVAssetExportPresetHighestQuality)!
  ex.outputURL = out; ex.outputFileType = .mp4; ex.videoComposition = vc
  await ex.export()
  print(ex.status == .completed ? "готово: \(a[3])" : "ошибка: \(String(describing: ex.error))")
  sem.signal()
}
sem.wait()
