#!/usr/bin/env python3
"""Self-check of the film's motion (owner 28.11: «check the animation yourself and fix it at once»), no recording:
   ~/TeleFeed/.venv/bin/python ~/TeleFeed/g2/voice/probe_mac.py [Jacob-UGC-v3]
Opens film.html?probe=1 in Safari: the lens prepares, then scenes 0–4 run (swipes, tap); the page measures the lens frames,
the colour card and its own hitches and sends the report to tfproxy → /tmp/tf_probe.json; printed here in short.
Leaving Safari or the file /tmp/tf_film_stop stops it at once (the owner's rule)."""
import json, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
name = sys.argv[1] if len(sys.argv) > 1 else "Jacob-UGC-v4"
UPTO = sys.argv[2] if len(sys.argv) > 2 else "5"   # probe up to the start of this scene (5 = scenes 0–4)
d = os.path.expanduser(f"~/Desktop/telegift-voice/{name}")
secs = [x["sec"] for x in json.load(open(os.path.join(d, "lines.json")))]
OUT, STOP = "/tmp/tf_probe.json", "/tmp/tf_film_stop"
for f in (OUT, STOP):
    if os.path.exists(f):
        os.remove(f)
# the proxy with the fresh code (it takes the report)
subprocess.run(["pkill", "-f", "voice/tfproxy.py"], capture_output=True)
time.sleep(0.5)
subprocess.Popen([sys.executable, os.path.join(HERE, "tfproxy.py")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1.5)
url = "http://localhost:5173/film.html?tf=http://localhost:8082&probe=" + UPTO + "&auto=45&plan=" + ",".join(str(s) for s in secs)
subprocess.run(["swift", "-e", "import CoreGraphics; CGWarpMouseCursorPosition(CGPoint(x: 4, y: 480))"], capture_output=True)
subprocess.run(["osascript", "-e", 'tell application "Safari" to activate',
                "-e", f'tell application "Safari" to make new document with properties {{URL:"{url}"}}',
                "-e", 'delay 1', "-e", 'tell application "Safari" to set bounds of front window to {0, 25, 1440, 820}'])


def front():
    r = subprocess.run(["osascript", "-e", 'tell application "System Events" to get name of first process whose frontmost is true'],
                       capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


stopped, t0 = "", time.time()
time.sleep(2)
while not os.path.exists(OUT) and time.time() - t0 < 200:
    time.sleep(0.5)
    if os.path.exists(STOP):
        stopped = "стоп"
    elif (fa := front()) and fa != "Safari":
        stopped = f"перешли в «{fa}»"
    if stopped:
        break
time.sleep(0.5)
subprocess.run(["osascript", "-e", 'tell application "Safari" to close front document'])
if stopped or not os.path.exists(OUT):
    print("ПРОВЕРКА ОСТАНОВЛЕНА:", stopped or "отчёт не пришёл за 2 мин")
    sys.exit(2)
r = json.load(open(OUT))
short = {k: v for k, v in r.items() if k not in ("raf", "card", "lens")}
print(json.dumps(short, ensure_ascii=False))
