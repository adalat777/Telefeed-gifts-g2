#!/usr/bin/env python3
"""28.11 jury film: a tiny local proxy in front of TeleFeed (localhost:8081 = ssh tunnel to the server) on :8082.
Passes everything through and, ONLY for the film, puts tf_film.js into the page (English text, the gift window appears
at once and scrolls on command) and turns the splash slogan into English. The real app is untouched.
   python3 tfproxy.py [8082] [http://127.0.0.1:8081]"""
import http.client, os, sys, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
RU = "--ru" in sys.argv                        # the Russian film: TeleFeed as it is (Russian), only the helpers
ARGS = [a for a in sys.argv[1:] if a != "--ru"]
PORT = int(ARGS[0]) if ARGS else (8083 if RU else 8082)
UP = urllib.parse.urlparse(ARGS[1] if len(ARGS) > 1 else "http://127.0.0.1:8081")
EN = [("ВСЁ В ОДНОМ МЕСТЕ", "ALL IN ONE PLACE"), ('"ВСЁ В ОДНОМ", "МЕСТЕ"', '"ALL IN ONE", "PLACE"'),
      ('"ВСЁ", "В ОДНОМ МЕСТЕ"', '"ALL", "IN ONE PLACE"'), ('"ВСЁ В", "ОДНОМ", "МЕСТЕ"', '"ALL IN", "ONE", "PLACE"'),
      ('"ВСЁ", "В ОДНОМ", "МЕСТЕ"', '"ALL", "IN ONE", "PLACE"'), ('"ВСЁ В", "ОДНОМ МЕСТЕ"', '"ALL IN", "ONE PLACE"')]


class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def go(self):
        if self.path.startswith("/__film.js") or self.path.startswith("/__splash.html"):
            sp = self.path.startswith("/__splash.html")
            b = open(os.path.join(HERE, "tf_splash.html" if sp else "tf_film.js"), "rb").read()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8" if sp else "application/javascript; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(b)))
            self.end_headers()
            self.wfile.write(b)
            return
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n) if n else None
        if self.path.startswith("/__stats"):           # the film's self-check report (?probe=1)
            open("/tmp/tf_probe.json", "wb").write(body or b"{}")
            self.send_response(200); self.send_header("Access-Control-Allow-Origin", "*"); self.send_header("Content-Length", "0"); self.end_headers()
            return
        hdr = {k: v for k, v in self.headers.items() if k.lower() not in ("host", "accept-encoding", "connection")}
        c = http.client.HTTPConnection(UP.hostname, UP.port, timeout=60)
        c.request(self.command, self.path, body=body, headers=hdr)
        r = c.getresponse()
        ct = r.getheader("Content-Type") or ""
        self.send_response(r.status)
        if "event-stream" in ct:                       # the live stream — pass it through as it comes
            for k, v in r.getheaders():
                if k.lower() not in ("content-length", "connection", "transfer-encoding"):
                    self.send_header(k, v)
            self.send_header("Connection", "close")
            self.end_headers()
            try:
                while True:
                    ch = r.read1(65536)
                    if not ch:
                        break
                    self.wfile.write(ch); self.wfile.flush()
            except Exception:
                pass
            self.close_connection = True
            return
        data = r.read()
        if "text/html" in ct or "javascript" in ct:
            t = data.decode("utf-8", "replace")
            for a, b in ([] if RU else EN):
                t = t.replace(a, b)
            if "text/html" in ct and "<head>" in t:
                t = t.replace("<head>", '<head><script src="/__film.js' + ('?ru' if RU else '') + '"></script>', 1)
            data = t.encode()
        for k, v in r.getheaders():
            if k.lower() not in ("content-length", "connection", "transfer-encoding", "content-encoding"):
                self.send_header(k, v)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    do_GET = do_POST = do_HEAD = go


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
