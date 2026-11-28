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
  // 28.11 owner: light background music so the pauses are not silent (MUSIC=<file>): quiet under the voice, a little louder
  // in the pauses, fades in at the start and out at the end; looped if shorter than the film
  var mix: AVMutableAudioMix? = nil
  let env = ProcessInfo.processInfo.environment
  if !draft, let mp = env["MUSIC"], FileManager.default.fileExists(atPath: mp) {
    let m = AVURLAsset(url: URL(fileURLWithPath: mp))
    if let mt = try? await m.loadTracks(withMediaType: .audio).first, let cm = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
      let md = CMTimeGetSeconds(try! await m.load(.duration)); var at0 = 0.0
      while at0 < ms { let len = min(md, ms - at0)
        try? cm.insertTimeRange(CMTimeRange(start: .zero, duration: CMTime(seconds: len, preferredTimescale: 600)), of: mt, at: CMTime(seconds: at0, preferredTimescale: 600)); at0 += len }
      let hi = Float(env["MUSIC_PAUSE"].flatMap(Double.init) ?? 0.30), lo = Float(env["MUSIC_UNDER"].flatMap(Double.init) ?? 0.10)
      var speech: [(Double, Double)] = []
      for l in plan["lines"] as! [[String: Any]] {
        let st = (l["start_ms"] as! NSNumber).doubleValue / 1000
        let d = CMTimeGetSeconds((try? await AVURLAsset(url: URL(fileURLWithPath: l["file"] as! String)).load(.duration)) ?? .zero)
        speech.append((st - 0.25, st + d + 0.15))
      }
      speech.sort { $0.0 < $1.0 }
      let p = AVMutableAudioMixInputParameters(track: cm)
      func ramp(_ from: Float, _ to: Float, _ t0: Double, _ dur: Double) {
        p.setVolumeRamp(fromStartVolume: from, toEndVolume: to, timeRange: CMTimeRange(start: CMTime(seconds: max(0, t0), preferredTimescale: 600), duration: CMTime(seconds: dur, preferredTimescale: 600))) }
      ramp(0, hi, 0, 1.2)                                     // fade in
      var cur = hi, tt = 1.2
      for (s0, s1) in speech {
        if s0 - 0.35 > tt { ramp(cur, lo, s0 - 0.35, 0.35); cur = lo; tt = s0 } else { ramp(cur, lo, tt, 0.2); cur = lo; tt += 0.2 }
        let up = max(tt, s1); if up + 0.5 < ms - 3 { ramp(lo, hi, up, 0.6); cur = hi; tt = up + 0.6 } else { tt = up }
      }
      ramp(cur, 0, ms - 3, 3)                                 // fade out
      mix = AVMutableAudioMix(); mix!.inputParameters = [p]
      print("музыка:", (mp as NSString).lastPathComponent, "громкость в паузах", hi, "под голосом", lo)
    }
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
  ex.outputURL = out; ex.outputFileType = .mp4; ex.videoComposition = vc; if let mix { ex.audioMix = mix }
  await ex.export()
  print(ex.status == .completed ? "готово: \(a[3])" : "ошибка: \(String(describing: ex.error))")
  sem.signal()
}
sem.wait()
