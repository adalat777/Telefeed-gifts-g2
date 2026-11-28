// Turn a full-screen recording of the film (Safari on the Mac) into the final video with the voice:
//   swift mux2.swift <screen.mov> <plan.json> <out.mp4> <x> <y> <w> <h>
// x y w h — the film's rectangle on the recording (pixels). The start is found by itself: the first frame where the
// logo lights up in the middle of the film (the intro fades in from black).
import AVFoundation
import CoreImage
let a = CommandLine.arguments
let src = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let plan = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: a[2]))) as! [String: Any]
let crop = CGRect(x: Double(a[4])!, y: Double(a[5])!, width: Double(a[6])!, height: Double(a[7])!)
let sem = DispatchSemaphore(value: 0)
Task {
  let vt = try! await src.loadTracks(withMediaType: .video).first!
  let total = try! await src.load(.duration)
  // 1) where does the film start? scan every 1/20 s the centre of the film for the logo
  let gen = AVAssetImageGenerator(asset: src); gen.requestedTimeToleranceBefore = .zero; gen.requestedTimeToleranceAfter = .zero
  var start = 0.0
  var t = 0.5
  while t < CMTimeGetSeconds(total) - 5 {
    if let cg = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
      let cx = Int(crop.midX), cy = Int(crop.minY + crop.height * 0.36)   // the logo sits above the middle
      if let part = cg.cropping(to: CGRect(x: cx - 60, y: cy - 60, width: 120, height: 120)),
         let d = part.dataProvider?.data, let p = CFDataGetBytePtr(d) {
        // the intro's TELEGIFT/logo is blue-violet: blue clearly above red — a white window (Claude, Finder) is not it
        var r = 0, b = 0, cnt = 0; let n = CFDataGetLength(d)
        var i = 0; while i + 3 < n { b += Int(p[i]); r += Int(p[i + 2]); cnt += 1; i += 16 }
        if cnt > 0 && b / cnt > 40 && b / cnt - r / cnt > 25 { start = max(0, t - 0.35); break }
      }
    }
    t += 0.05
  }
  if a.count > 8, let s = Double(a[8]) { start = s }       // the start given by hand wins
  print("фильм начинается на", String(format: "%.2f", start), "с записи")
  let ms = (plan["ms"] as! NSNumber).doubleValue / 1000
  let comp = AVMutableComposition()
  let cv = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
  try! cv.insertTimeRange(CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600), duration: CMTime(seconds: ms, preferredTimescale: 600)), of: vt, at: .zero)
  let ca = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
  for l in plan["lines"] as! [[String: Any]] {
    let asset = AVURLAsset(url: URL(fileURLWithPath: l["file"] as! String))
    guard let at = try? await asset.loadTracks(withMediaType: .audio).first else { continue }
    let ad = try! await asset.load(.duration)
    try? ca.insertTimeRange(CMTimeRange(start: .zero, duration: ad), of: at, at: CMTime(value: CMTimeValue((l["start_ms"] as! NSNumber).intValue), timescale: 1000))
  }
  // 2) crop to the film and scale to 1920×1080
  let vc = AVMutableVideoComposition(); vc.renderSize = CGSize(width: 1920, height: 1080); vc.frameDuration = CMTime(value: 1, timescale: 30)
  let ins = AVMutableVideoCompositionInstruction(); ins.timeRange = CMTimeRange(start: .zero, duration: comp.duration)
  let li = AVMutableVideoCompositionLayerInstruction(assetTrack: cv)
  let k = 1920 / crop.width
  li.setTransform(CGAffineTransform(translationX: -crop.minX, y: -crop.minY).concatenating(CGAffineTransform(scaleX: k, y: k)), at: .zero)
  ins.layerInstructions = [li]; vc.instructions = [ins]
  let out = URL(fileURLWithPath: a[3]); try? FileManager.default.removeItem(at: out)
  let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality)!
  ex.outputURL = out; ex.outputFileType = .mp4; ex.videoComposition = vc
  await ex.export()
  print(ex.status == .completed ? "готово: \(a[3])" : "ошибка: \(String(describing: ex.error))")
  sem.signal()
}
sem.wait()
