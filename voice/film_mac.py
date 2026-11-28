#!/usr/bin/env python3
"""Record the jury film on the Mac (smooth lens) for one voice and put the voice in — one command:
   ~/TeleFeed/.venv/bin/python ~/TeleFeed/g2/voice/film_mac.py Jacob-UGC-v3 [~/Desktop/TeleGift-film.mp4]
Needs: the simulator running (./dev.sh — its Vite serves film.html on :5173), the voice lines (lines.json, 13 lines).
28.11: the mouse is moved out of the picture first; the film waits on a magenta screen, mux2 starts right after it;
the crop leaves out the screen's right edge (a stray macOS overlay there); the recording has a few seconds to spare."""
import json, os, signal, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
args = [a for a in sys.argv[1:] if a not in ("--draft", "--ru") and not a.startswith("--music=")]
RU = "--ru" in sys.argv
# 28.11 owner chose the background music: 15-techno-sunrise (ElevenLabs Music); --music=<file> for another one
MUSIC = next((x.split("=", 1)[1] for x in sys.argv if x.startswith("--music=")), os.path.expanduser("~/Desktop/telegift-voice/music/15-techno-sunrise.mp3"))                      # 28.11 owner: a second film in Russian (captions, TeleFeed in Russian)
DRAFT = "--draft" in sys.argv                # 28.11 owner: quick previews first — 960×540, no voice; full HD + voice at the end
name = args[0]
out = os.path.expanduser(args[1] if len(args) > 1 else "~/Desktop/TeleGift-film.mp4")
d = os.path.expanduser(f"~/Desktop/telegift-voice/{name}")
lines = json.load(open(os.path.join(d, "lines.json")))
secs = [x["sec"] for x in lines]
# the same timeline as film.html (PAD, MIN, EXTRA) — each line starts 0.2 s into its scene
PAD = 700
MIN = [3200, 0, 4800, 0, 0, 0, 0, 6500, 0, 19000, 9600, 8800, 5600]
EXTRA = [0, 1200, 600, 0, 600, 600, 0, 0, 600, 0, 600, 600, 0]
assert len(secs) == len(MIN), f"нужно {len(MIN)} фраз, в lines.json — {len(secs)}"
start, acc = [], 0
for i, s in enumerate(secs):
    start.append(acc); acc += max(MIN[i], s * 1000 + PAD + EXTRA[i])
ms = acc + 300
plan = {"ms": ms, "lines": [{"file": x["file"], "start_ms": start[i] + 200} for i, x in enumerate(lines)]}
# 28.11: a second line in the TeleFeed scene — when the gift's full info shows up (film.html: at(9, 10900))
extra = os.path.join(d, "line10b.mp3")
if os.path.exists(extra):
    plan["lines"].append({"file": extra, "start_ms": start[9] + 11000})
plan_path = os.path.join(d, "plan3.json")
json.dump(plan, open(plan_path, "w"))
WAIT = 45                                    # the lens loads its deals before the film starts
# 28.11: TeleFeed through the film proxy (English text, the gift window shows up complete, scrolls) — tfproxy.py on :8082
import urllib.request
PX = 8083 if RU else 8082
try:
    urllib.request.urlopen(f"http://127.0.0.1:{PX}/__film.js", timeout=3)
except Exception:
    subprocess.Popen([sys.executable, os.path.join(HERE, "tfproxy.py")] + (["--ru"] if RU else []), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.5)
url = f"http://localhost:5173/film.html?tf=http://localhost:{PX}" + ("&lang=ru" if RU else "") + f"&auto={WAIT}&plan=" + ",".join(str(s) for s in secs)
mov = time.strftime(f"/tmp/tf_film_{name}_%H%M%S.mov")
# the mouse to the left edge, outside the film's rectangle (a corner would pop up the Dock)
subprocess.run(["swift", "-e", "import CoreGraphics; CGWarpMouseCursorPosition(CGPoint(x: 4, y: 480))"],
               capture_output=True)
subprocess.run(["osascript", "-e", 'tell application "Safari" to activate',
                "-e", f'tell application "Safari" to make new document with properties {{URL:"{url}"}}',
                "-e", 'delay 1', "-e", 'tell application "Safari" to set bounds of front window to {0, 25, 1440, 820}'])
# the page first prepares the lens (not recorded), then shows the magenta marker for 5 s: as soon as it is on screen we
# find the film's rectangle there and start recording (owner 28.11: the marker no longer than 5 s)
length = int(5 + ms / 1000 + 14)
CROP = None
FIND = "/tmp/tf_findrect"                 # compiled once: a quick check every 0.6 s
subprocess.run(["swiftc", "-O", os.path.join(HERE, "findrect.swift"), "-o", FIND], capture_output=True)
for _ in range(120):
    time.sleep(0.6)
    subprocess.run(["screencapture", "-x", "/tmp/tf_film_rect.png"])
    r = subprocess.run([FIND if os.path.exists(FIND) else "swift", *([] if os.path.exists(FIND) else [os.path.join(HERE, "findrect.swift")]),
                        "/tmp/tf_film_rect.png"], capture_output=True, text=True).stdout.split()
    if len(r) == 4:
        CROP = r
        break
if not CROP:
    print("не дождался фиолетового экрана — запись не начинаю", flush=True)
    sys.exit(3)
print("кадр фильма на экране:", " ".join(CROP), flush=True)
# our own recorder (voice/rec.swift, ScreenCaptureKit): what was recorded is kept even when the recording is stopped
REC = "/tmp/tf_rec"
if not os.path.exists(REC) or os.path.getmtime(REC) < os.path.getmtime(os.path.join(HERE, "rec.swift")):
    subprocess.run(["swiftc", "-O", os.path.join(HERE, "rec.swift"), "-o", REC], capture_output=True)
rec = subprocess.Popen([REC, mov, str(length), "/tmp/tf_film_stop"]) if os.path.exists(REC) else \
    subprocess.Popen(["screencapture", "-v", "-V" + str(length), mov])
STOP = "/tmp/tf_film_stop"                # owner 28.11: «стоп» → Claude creates this file and the recording stops at once
if os.path.exists(STOP):
    os.remove(STOP)


def front():
    """The app in front (System Events); '' when it cannot be told — then we do NOT stop."""
    r = subprocess.run(["osascript", "-e", 'tell application "System Events" to get name of first process whose frontmost is true'],
                       capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


print("пишу", mov, "—", length, "с, не трогайте Мак", flush=True)
time.sleep(2)
stopped = ""
# owner 28.11 RULE: never pull Safari back by force. If the owner leaves the film's browser, he means STOP — end the
# recording at once and do not make the video; the same when he says «стоп» (the stop file)
while rec.poll() is None:
    time.sleep(0.5)
    if os.path.exists(STOP):
        stopped = "владелец сказал «стоп»"
    elif (fa := front()) and fa != "Safari":
        stopped = f"вы перешли в «{fa}» — значит, стоп"
    if stopped:
        rec.send_signal(signal.SIGINT)   # owner 28.11: keep what was recorded up to the stop (for analysis)
        try:
            rec.wait(timeout=15)
        except Exception:
            rec.terminate()
        break
subprocess.run(["osascript", "-e", 'tell application "Safari" to close front document'])
if stopped:
    keep = os.path.expanduser(time.strftime("~/Desktop/TeleGift-остановлено-%H%M.mov"))
    if os.path.exists(mov):
        os.replace(mov, keep)
    print("ЗАПИСЬ ОСТАНОВЛЕНА:", stopped, "— ролик не собираю; записанное до остановки:", keep if os.path.exists(keep) else "не сохранилось", flush=True)
    sys.exit(2)
subprocess.run(["swift", os.path.join(HERE, "mux2.swift"), mov, plan_path, out, *CROP], check=True,
               env=dict(os.environ, DRAFT="1" if DRAFT else "0", MUSIC=MUSIC))
print(json.dumps({"mov": mov, "plan": plan_path, "out": out}))
