"""Export a Windows build for beta testers and zip it with the tester guide.

    python tools/build_beta.py                      (finds Godot via --godot, $GODOT or PATH)
    python tools/build_beta.py --godot D:/Godot/Godot4.7.exe

Needs Godot 4.7 export templates (Editor > Manage Export Templates).

Each build goes to build/releases/VaultHunter-beta-<date>-<time>-<commit>.zip. The zip is written under a
temporary name and renamed when it is complete, so a download never gets a half-written file. The newest
KEEP releases are kept, and serve_beta.py always offers the newest. build/VaultHunter-beta.zip is also
refreshed as a copy, for sharing by hand.
"""
import argparse
import datetime
import os
import shutil
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT = os.path.join(ROOT, "VaultHunter")
BUILD = os.path.join(ROOT, "build")
RELEASES = os.path.join(BUILD, "releases")
STAGING = os.path.join(BUILD, ".staging")
GUIDE = os.path.join(PROJECT, "BETA_TESTING.md")
PREFIX = "VaultHunter-beta-"
KEEP = 3
FALLBACK_GODOT = os.path.expanduser("~/Desktop/Godot4.7.exe")


def find_godot(given=None):
    for c in (given, os.environ.get("GODOT"), shutil.which("godot"), shutil.which("godot4"), FALLBACK_GODOT):
        if c and os.path.isfile(c):
            return c
    return None


def commit():
    """Short git hash, with '+' if the working tree has uncommitted changes."""
    try:
        h = subprocess.run(["git", "-C", ROOT, "rev-parse", "--short", "HEAD"], capture_output=True, text=True, timeout=20).stdout.strip()
        dirty = subprocess.run(["git", "-C", ROOT, "status", "--porcelain", "--", "VaultHunter"], capture_output=True, text=True, timeout=60).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return "nogit"
    return (h or "nogit") + ("+" if dirty else "")


def releases():
    """Finished release zips, newest first."""
    if not os.path.isdir(RELEASES):
        return []
    zs = [f for f in os.listdir(RELEASES) if f.startswith(PREFIX) and f.endswith(".zip")]
    return [os.path.join(RELEASES, f) for f in sorted(zs, reverse=True)]


def prune(keep=KEEP):
    for old in releases()[keep:]:
        try:
            os.remove(old)
        except OSError:
            pass  # still being downloaded; it goes next time


def build(godot=None, log=print):
    """Exports, zips and publishes one release. Returns its path. Raises RuntimeError on failure."""
    g = find_godot(godot)
    if not g:
        raise RuntimeError("Godot not found. Pass --godot, set GODOT=path/to/Godot4.7.exe, or put godot on PATH.")
    shutil.rmtree(STAGING, ignore_errors=True)
    game = os.path.join(STAGING, "VaultHunter")
    os.makedirs(game)
    os.makedirs(RELEASES, exist_ok=True)
    exe = os.path.join(game, "VaultHunter.exe")
    log("Exporting with %s ..." % g)
    with open(os.path.join(BUILD, "export.log"), "w", encoding="utf-8", errors="replace") as lf:
        subprocess.run([g, "--headless", "--path", PROJECT, "--export-release", "Windows Desktop", exe],
                       stdout=lf, stderr=subprocess.STDOUT, timeout=1800)
    if not os.path.isfile(exe):
        raise RuntimeError("Export failed, see build/export.log")
    shutil.copy2(GUIDE, game)
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    name = "%s%s-%s.zip" % (PREFIX, stamp, commit().replace("+", "-dev"))
    final = os.path.join(RELEASES, name)
    tmp = final + ".part"
    with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for dirpath, _, files in os.walk(game):
            for f in files:
                p = os.path.join(dirpath, f)
                z.write(p, os.path.relpath(p, STAGING))
    os.replace(tmp, final)
    try:
        shutil.copy2(final, os.path.join(BUILD, "VaultHunter-beta.zip"))
    except OSError:
        pass  # in use; the release in build/releases is what gets served anyway
    shutil.rmtree(STAGING, ignore_errors=True)
    prune()
    log("Built %s (%.1f MB)" % (name, os.path.getsize(final) / 1e6))
    return final


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", help="path to the Godot 4.7 editor exe")
    a = ap.parse_args()
    try:
        build(a.godot)
    except RuntimeError as e:
        sys.exit(str(e))


if __name__ == "__main__":
    main()
