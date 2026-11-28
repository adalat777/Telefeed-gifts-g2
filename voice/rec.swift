// Screen recorder for the film (ScreenCaptureKit): unlike `screencapture -v`, what was recorded is KEPT when it is stopped.
//   rec <out.mov> <seconds> [stop-file]      stops at the end, on Ctrl-C / SIGINT / SIGTERM, or when the stop file appears
import AppKit
import AVFoundation
import ScreenCaptureKit

let args = CommandLine.arguments
let out = URL(fileURLWithPath: args[1])
let seconds = Double(args[2]) ?? 60
let stopFile = args.count > 3 ? args[3] : "/tmp/tf_film_stop"
var stopRequested = false
signal(SIGINT, SIG_IGN); signal(SIGTERM, SIG_IGN)
let sigs = [SIGINT, SIGTERM].map { s -> DispatchSourceSignal in
  let d = DispatchSource.makeSignalSource(signal: s, queue: .main); d.setEventHandler { stopRequested = true }; d.resume(); return d }

final class Watch: NSObject, SCStreamDelegate, SCRecordingOutputDelegate {
  var finished = false
  func recordingOutputDidFinishRecording(_ o: SCRecordingOutput) { finished = true }
  func recordingOutput(_ o: SCRecordingOutput, didFailWithError error: Error) { print("ошибка записи:", error); finished = true }
  func stream(_ stream: SCStream, didStopWithError error: Error) { print("поток остановился:", error); stopRequested = true }
}
let watch = Watch()

Task {
  do {
    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    guard let display = content.displays.first else { print("нет экрана"); exit(2) }
    let scale = NSScreen.main?.backingScaleFactor ?? 2
    let cfg = SCStreamConfiguration()
    cfg.width = Int(display.frame.width * scale); cfg.height = Int(display.frame.height * scale)
    cfg.minimumFrameInterval = CMTime(value: 1, timescale: 60)
    cfg.showsCursor = false
    cfg.queueDepth = 8
    let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: cfg, delegate: watch)
    let rc = SCRecordingOutputConfiguration()
    rc.outputURL = out; rc.outputFileType = .mov; rc.videoCodecType = .h264
    let ro = SCRecordingOutput(configuration: rc, delegate: watch)
    try stream.addRecordingOutput(ro)
    try await stream.startCapture()
    print("запись", cfg.width, "×", cfg.height); fflush(stdout)
    let t0 = Date()
    while Date().timeIntervalSince(t0) < seconds && !stopRequested && !FileManager.default.fileExists(atPath: stopFile) {
      try await Task.sleep(nanoseconds: 100_000_000)
    }
    try? await stream.stopCapture()
    let t1 = Date()
    while !watch.finished && Date().timeIntervalSince(t1) < 15 { try await Task.sleep(nanoseconds: 100_000_000) }
    print("сохранено:", FileManager.default.fileExists(atPath: out.path) ? out.path : "нет файла"); fflush(stdout)
    exit(0)
  } catch { print("ошибка:", error); exit(1) }
}
_ = sigs
RunLoop.main.run()
