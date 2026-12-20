"""Share the beta build with testers over ZeroTier.

Run:  python tools/serve_beta.py            (auto-detects your ZeroTier IP)
      python tools/serve_beta.py --ip 10.147.20.223 --port 24580

Testers on the same ZeroTier network open  http://<your ZeroTier IP>:24580  in a browser
and click the download link. The server listens only on the ZeroTier address, so nobody
on your home Wi-Fi or the internet can reach it. It serves only the files in FILES below.
Stop it with Ctrl+C.
"""
import argparse
import html
import http.server
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = {
    "VaultHunter-beta.zip": os.path.join(ROOT, "build", "VaultHunter-beta.zip"),
    "BETA_TESTING.md": os.path.join(ROOT, "VaultHunter", "BETA_TESTING.md"),
}


def zerotier_ips():
    """IPv4 addresses on ZeroTier adapters (Windows names them 'ZeroTier One [...]')."""
    try:
        out = subprocess.run(
            ["powershell", "-NoProfile", "-Command",
             "Get-NetIPAddress -AddressFamily IPv4 | Where-Object InterfaceAlias -like 'ZeroTier*' | "
             "Select-Object -ExpandProperty IPAddress"],
            capture_output=True, text=True, timeout=20).stdout
    except (OSError, subprocess.SubprocessError):
        return []
    return [l.strip() for l in out.splitlines() if l.strip().count(".") == 3]


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        name = self.path.lstrip("/").split("?")[0]
        if name == "":
            return self._index()
        path = FILES.get(name)
        if path is None or not os.path.isfile(path):
            self.send_error(404, "Not found")
            return
        size = os.path.getsize(path)
        self.send_response(200)
        self.send_header("Content-Type", "application/zip" if name.endswith(".zip") else "text/markdown; charset=utf-8")
        self.send_header("Content-Length", str(size))
        self.send_header("Content-Disposition", 'attachment; filename="%s"' % name)
        self.end_headers()
        with open(path, "rb") as f:
            while chunk := f.read(1 << 20):
                self.wfile.write(chunk)

    def _index(self):
        rows = []
        for name, path in FILES.items():
            if os.path.isfile(path):
                mb = os.path.getsize(path) / 1e6
                rows.append('<li><a href="/%s">%s</a> (%.1f MB)</li>' % (name, html.escape(name), mb))
        body = ("<!DOCTYPE html><html><head><meta charset='utf-8'><title>Vault Hunter beta</title>"
                "<style>body{font-family:sans-serif;background:#16141a;color:#eee;max-width:640px;margin:40px auto}"
                "a{color:#ffd673}</style></head><body><h1>Vault Hunter beta</h1>"
                "<p>Download the zip, unzip it anywhere and run <b>VaultHunter.exe</b>. "
                "The guide explains hosting and joining.</p><ul>%s</ul></body></html>") % "".join(rows)
        data = body.encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):
        print("[%s] %s" % (self.client_address[0], fmt % args))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ip", help="address to listen on (default: your ZeroTier IP)")
    ap.add_argument("--port", type=int, default=24580)
    a = ap.parse_args()
    ip = a.ip
    if not ip:
        ips = zerotier_ips()
        if not ips:
            sys.exit("No ZeroTier address found. Join your ZeroTier network first, or pass --ip.")
        ip = ips[0]
    if not os.path.isfile(FILES["VaultHunter-beta.zip"]):
        sys.exit("build/VaultHunter-beta.zip is missing. Run: bash tools/build_beta.sh")
    srv = http.server.ThreadingHTTPServer((ip, a.port), Handler)
    print("Sharing the beta build. Testers open:  http://%s:%d" % (ip, a.port), flush=True)
    print("Press Ctrl+C to stop.", flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
