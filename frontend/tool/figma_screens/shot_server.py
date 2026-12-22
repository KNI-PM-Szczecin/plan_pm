"""Host-side screenshot server for integration_test/figma_screens_test.dart.

The test runs inside the iOS simulator, which shares the host's loopback, so it
can call http://127.0.0.1:8765/shot?name=<name> at the exact moment a screen is
ready. We answer with `xcrun simctl io <udid> screenshot`, i.e. real simulator
pixels: status bar and native platform views (CNButton, CNTabBar) included —
Flutter's own takeScreenshot drops both.

    python3 tool/figma_screens/shot_server.py <udid> <out_dir>
"""

import subprocess
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

PORT = 8765

udid = sys.argv[1]
out_dir = Path(sys.argv[2])
out_dir.mkdir(parents=True, exist_ok=True)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlparse(self.path)
        name = parse_qs(url.query).get("name", [""])[0]
        if url.path != "/shot" or not name or "/" in name or ".." in name:
            self.send_response(400)
            self.end_headers()
            return
        target = out_dir / f"{name}.png"
        result = subprocess.run(
            ["xcrun", "simctl", "io", udid, "screenshot", "--type=png", str(target)],
            capture_output=True,
            text=True,
        )
        ok = result.returncode == 0
        print(f"{'ok ' if ok else 'ERR'} {target}" + ("" if ok else f" {result.stderr}"), flush=True)
        self.send_response(200 if ok else 500)
        self.end_headers()

    def log_message(self, *_):
        pass


ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
