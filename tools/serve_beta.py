"""Share the beta build with testers over ZeroTier, and keep it up to date.

Run:  python tools/serve_beta.py            (auto-detects your ZeroTier IP, rebuilds when the game changes)
      python tools/serve_beta.py --ip 10.147.20.223 --port 24580
      python tools/serve_beta.py --no-rebuild (just share the newest build that exists)

Testers on the same ZeroTier network open  http://<your ZeroTier IP>:24580  in a browser
and click the download link. The page always offers the newest build and shows its date.

Automatic updates: the server watches VaultHunter/ (scripts, scenes, data, art). When something changes
and then stays unchanged for --quiet seconds (so a build doesn't start while you are mid-edit), it runs
build_beta.py in the background. Testers keep getting the previous build until the new zip is complete.
Needs Godot (--godot, $GODOT or PATH; see build_beta.py).

The server listens only on the ZeroTier address, so nobody on your home Wi-Fi or the internet can reach
it. It serves only the guide and the release zips in build/. Stop it with Ctrl+C.
"""
import argparse
import datetime
import html
import http.server
import json
import os
import subprocess
import sys
import threading
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_beta as B  # noqa: E402

LEGACY_ZIP = os.path.join(B.BUILD, "VaultHunter-beta.zip")
SKIP_DIRS = {".godot", ".import", "__pycache__"}
SKIP_EXT = (".import", ".tmp", ".uid~")


class State:
    lock = threading.Lock()
    building = False
    last_error = ""


def latest():
    """Path of the newest finished build, or None."""
    rs = B.releases()
    if rs:
        return rs[0]
    return LEGACY_ZIP if os.path.isfile(LEGACY_ZIP) else None


def source_fingerprint():
    """(file count, newest mtime, total size) over the game project. *.import files are skipped, because
    Godot rewrites them itself while exporting."""
    n, newest, size = 0, 0.0, 0
    for dirpath, dirs, files in os.walk(B.PROJECT):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        for f in files:
            if f.endswith(SKIP_EXT):
                continue
            try:
                st = os.stat(os.path.join(dirpath, f))
            except OSError:
                continue
            n += 1
            size += st.st_size
            newest = max(newest, st.st_mtime)
    return n, newest, size


def run_build(godot):
    with State.lock:
        if State.building:
            return
        State.building = True
    try:
        B.build(godot, log=lambda m: print("[build] " + m, flush=True))
        State.last_error = ""
    except (RuntimeError, OSError, subprocess.SubprocessError) as e:
        State.last_error = str(e)
        print("[build] FAILED: %s (testers still get the previous build)" % e, flush=True)
    finally:
        State.building = False


def watch(godot, poll, quiet):
    """Rebuilds when the project changed since the newest build, once it has been quiet for `quiet` s."""
    built_fp = None
    cur = latest()
    if cur is not None and cur != LEGACY_ZIP:
        fp = source_fingerprint()
        if fp[1] <= os.path.getmtime(cur):
            built_fp = fp  # the newest build is already up to date
    seen, seen_at = None, 0.0
    while True:
        fp = source_fingerprint()
        if fp != seen:
            seen, seen_at = fp, time.time()
        if fp != built_fp and time.time() - seen_at >= quiet and not State.building:
            print("[watch] game files changed, building a new beta ...", flush=True)
            run_build(godot)
            if not State.last_error:
                built_fp = fp
            else:
                seen_at = time.time()  # retry after another quiet period, not in a tight loop
        time.sleep(poll)


def describe(path):
    st = os.stat(path)
    return {"file": os.path.basename(path), "built": datetime.datetime.fromtimestamp(st.st_mtime).strftime("%Y-%m-%d %H:%M"),
            "mb": round(st.st_size / 1e6, 1)}


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        name = self.path.split("?")[0].lstrip("/")
        if name == "":
            return self._index()
        if name == "latest.json":
            cur = latest()
            info = describe(cur) if cur else {}
            info.update({"building": State.building, "url": "/VaultHunter-beta.zip"})
            return self._bytes(json.dumps(info).encode("utf-8"), "application/json")
        if name == "BETA_TESTING.md":
            return self._file(B.GUIDE, "BETA_TESTING.md", "text/markdown; charset=utf-8")
        if name == "VaultHunter-beta.zip":
            cur = latest()
            if cur:
                return self._file(cur, os.path.basename(cur), "application/zip")
        elif name.startswith("releases/"):
            # older builds, only by their exact listed names
            for p in B.releases():
                if name == "releases/" + os.path.basename(p):
                    return self._file(p, os.path.basename(p), "application/zip")
        self.send_error(404, "Not found")

    def _file(self, path, download_name, ctype):
        try:
            f = open(path, "rb")
        except OSError:
            self.send_error(404, "Not found")
            return
        with f:
            self.send_response(200)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(os.fstat(f.fileno()).st_size))
            self.send_header("Content-Disposition", 'attachment; filename="%s"' % download_name)
            self.end_headers()
            while chunk := f.read(1 << 20):
                self.wfile.write(chunk)

    def _bytes(self, data, ctype):
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def _index(self):
        cur = latest()
        if cur:
            d = describe(cur)
            main = ('<p class="dl"><a href="/VaultHunter-beta.zip">Download the latest build</a><br>'
                    '<small>%s &middot; built %s &middot; %.1f MB</small></p>') % (html.escape(d["file"]), d["built"], d["mb"])
        else:
            main = "<p>No build yet. Check back in a few minutes.</p>"
        note = "<p class='note'>A newer build is being made right now. Reload this page in a few minutes.</p>" if State.building else ""
        older = ["<li><a href='/releases/%s'>%s</a> (built %s)</li>" % (html.escape(os.path.basename(p)), html.escape(os.path.basename(p)), describe(p)["built"])
                 for p in B.releases()[1:]]
        older_html = "<h3>Older builds</h3><ul>%s</ul>" % "".join(older) if older else ""
        body = ("<!DOCTYPE html><html><head><meta charset='utf-8'><title>Vault Hunter beta</title>"
                "<style>body{font-family:sans-serif;background:#16141a;color:#eee;max-width:640px;margin:40px auto}"
                "a{color:#ffd673}.dl a{font-size:1.3em}small,h3{color:#aaa}.note{color:#9fd3ff}</style></head><body>"
                "<h1>Vault Hunter beta</h1>%s%s"
                "<p>Unzip it anywhere and run <b>VaultHunter.exe</b>. Everyone in a session needs the same build, "
                "so grab the latest before you play. <a href='/BETA_TESTING.md'>Tester guide</a></p>%s"
                "</body></html>") % (main, note, older_html)
        self._bytes(body.encode("utf-8"), "text/html; charset=utf-8")

    def log_message(self, fmt, *args):
        print("[%s] %s" % (self.client_address[0], fmt % args), flush=True)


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


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ip", help="address to listen on (default: your ZeroTier IP)")
    ap.add_argument("--port", type=int, default=24580)
    ap.add_argument("--no-rebuild", action="store_true", help="don't watch the project or build; just share the newest build")
    ap.add_argument("--godot", help="path to the Godot 4.7 editor exe, for rebuilding")
    ap.add_argument("--poll", type=float, default=15, help="seconds between checks for changed game files (default 15)")
    ap.add_argument("--quiet", type=float, default=60, help="seconds the files must stay unchanged before a rebuild (default 60)")
    a = ap.parse_args()
    ip = a.ip
    if not ip:
        ips = zerotier_ips()
        if not ips:
            sys.exit("No ZeroTier address found. Join your ZeroTier network first, or pass --ip.")
        ip = ips[0]
    if a.no_rebuild:
        if latest() is None:
            sys.exit("No build to share yet. Run: python tools/build_beta.py")
    else:
        if not B.find_godot(a.godot):
            sys.exit("Godot not found, so the server can't rebuild. Pass --godot path/to/Godot4.7.exe, "
                     "set GODOT, or use --no-rebuild to share the newest existing build.")
        threading.Thread(target=watch, args=(a.godot, a.poll, a.quiet), daemon=True).start()
    srv = http.server.ThreadingHTTPServer((ip, a.port), Handler)
    srv.daemon_threads = True
    print("Sharing the beta build. Testers open:  http://%s:%d" % (ip, a.port), flush=True)
    if not a.no_rebuild:
        print("Watching VaultHunter/ for changes; a new build goes up automatically.", flush=True)
    print("Press Ctrl+C to stop.", flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
