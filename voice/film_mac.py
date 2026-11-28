#!/usr/bin/env python3
"""Record the jury film on the Mac (smooth lens) for one voice and put the voice in.
   ~/TeleFeed/.venv/bin/python ~/TeleFeed/g2/voice/film_mac.py Jacob-UGC-v2
Needs: the simulator running (./dev.sh — its Vite serves film.html on :5173), the voice lines (lines.json)."""
import json, os, subprocess, sys, time
name = sys.argv[1]
d = os.path.expanduser(f"~/Desktop/telegift-voice/{name}")
lines = json.load(open(os.path.join(d, "lines.json")))
secs = [x["sec"] for x in lines]
# the same timeline as film.html (PAD, MIN, EXTRA) — each line starts 0.2 s into its scene
PAD, MIN, EXTRA = 700, [3200, 0, 0, 0, 0, 0, 0, 6500, 0, 4800, 4200], [0, 1200, 600, 0, 600, 600, 0, 0, 600, 0, 0]
start, acc = [], 0
for i, s in enumerate(secs):
    start.append(acc); acc += max(MIN[i], s * 1000 + PAD + EXTRA[i])
ms = acc + 300
plan = {"ms": ms, "lines": [{"file": x["file"], "start_ms": start[i] + 200} for i, x in enumerate(lines)]}
json.dump(plan, open(os.path.join(d, "plan2.json"), "w"))
WAIT = 12                                    # the lens loads its deals before the film starts
url = f"http://localhost:5173/film.html?auto={WAIT}&plan=" + ",".join(str(s) for s in secs)
mov = time.strftime(f"/tmp/tf_film_{name}_%H%M%S.mov")
subprocess.run(["osascript", "-e", 'tell application "Safari" to activate',
                "-e", f'tell application "Safari" to make new document with properties {{URL:"{url}"}}',
                "-e", 'delay 1', "-e", 'tell application "Safari" to set bounds of front window to {0, 25, 1440, 900}'])
rec = subprocess.Popen(["screencapture", "-v", "-V" + str(int(WAIT + ms / 1000 + 6)), mov])
time.sleep(WAIT - 2)                      # just before the film starts — Safari to the front again
subprocess.run(["osascript", "-e", 'tell application "Safari" to activate'])
print("пишу", mov, "—", round(WAIT + ms / 1000 + 6), "с, не трогайте Мак")
rec.wait()
subprocess.run(["osascript", "-e", 'tell application "Safari" to close front document'])
# where the film is on the recording: Safari's page below its toolbar, the film letterboxed 16:9 in it
sh = "/tmp/tf_film_probe.png"
print(json.dumps({"mov": mov, "plan": os.path.join(d, "plan2.json")}))
