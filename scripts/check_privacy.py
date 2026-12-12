"""Offline release hygiene. Report counts only, never print matching content or addresses."""
from __future__ import annotations

import argparse
from collections import Counter
from pathlib import Path
import plistlib
import re
import subprocess

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "Sources/BakeryScene/Resources"
PRIVATE_FILE = re.compile(
    rb"(?i)(?:^|/)(?:history[^/]*\.json|backups|\.env(?:\..*)?|id_(?:rsa|ed25519)"
    rb"|[^/]*\.(?:tinyshift|p12|pem|key|p8|keychain[\w-]*|sqlite\w*|db|dmg|pkg|mobileprovision)"
    rb"|[^/]*\.app|\.DS_Store)(?:$|/)"
)
MARKERS = {
    "home path": re.compile(rb"/(?:Users|home)/[\w.-]+/"),
    "private key": re.compile(rb"-----BEGIN (?:[A-Z0-9]+ )?PRIVATE KEY-----"),
    "access token": re.compile(rb"(?:gh[opsur]_[a-zA-Z0-9]{30,}|github_pat_[\w]{35,}"
                               rb"|sk-(?:proj-)?[a-zA-Z0-9_-]{30,}|AKIA[A-Z0-9]{16})"),
    "literal secret": re.compile(
        rb"""(?i)\b(?:api[_-]?key|password|token|client[_-]?secret)["']?\s*[:=]\s*["'][^"'\n]{12,}["']"""
    ),
    "embedded address": re.compile(rb"\b[\w.+-]+@[\w.-]+\.[a-zA-Z]{2,}\b"),
    "history contents": re.compile(rb'"(?:records|segments)"\s*:\s*\[\s*\{\s*"\w+"\s*:'),
}
REVIEW = {
    "network": rb"\b(?:URLSession|NSURLConnection|NWConnection|NWListener|CFSocket|WKWebView|"
               rb"NSUbiquitousKeyValueStore|CKContainer|CloudKit|Firebase|Sentry|Analytics|"
               rb"URLRequest|SOCK_STREAM|SOCK_DGRAM|AF_INET6?|WebSocket)\b|https?://",
    "diagnostic output": rb"\b(?:print|debugPrint|NSLog|OSLog|os_log|Logger|dump)\s*\(",
    "inter-app transfer": rb"\b(?:NSPasteboard|ShareLink|Process|NSTask|NSSharingService)\b",
}


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", *args], cwd=ROOT)


def scan_content(data: bytes, counts: Counter[str]) -> None:
    for name, marker in MARKERS.items():
        # An @ byte inside compressed pixels / audio is not text. Review the
        # decoded metadata separately, still scan binaries for keys and paths.
        if name == "embedded address" and b"\0" in data:
            continue
        if marker.search(data):
            counts[name] += 1


def scan_history(counts: Counter[str]) -> None:
    entries = git("rev-list", "--all", "--objects").splitlines()
    objects = set()
    for line in entries:
        key, _, path = line.partition(b" ")
        if PRIVATE_FILE.search(path):
            counts["private filename in history"] += 1
        objects.add(key)
    examined = 0
    with subprocess.Popen(
        ["git", "cat-file", "--batch"], cwd=ROOT,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE
    ) as reader:
        for key in sorted(objects):
            reader.stdin.write(key + b"\n")
            reader.stdin.flush()
            _, category, size = reader.stdout.readline().split()
            data = reader.stdout.read(int(size))
            if reader.stdout.read(1) != b"\n":
                raise RuntimeError("Incomplete Git object")
            if category == b"blob":
                examined += 1
                scan_content(data, counts)
            elif category in (b"commit", b"tag"):
                scan_content(data.partition(b"\n\n")[2], counts)
        reader.stdin.close()
        if reader.wait() != 0:
            raise RuntimeError("Git history check failed")
    authors = git("log", "--all", "--format=%ae%x00%ce").splitlines()
    identifiable = sum(
        any(not mail.endswith((b"@users.noreply.github.com", b"@github.com"))
            for mail in row.lower().split(b"\0")) for row in authors
    )
    print(f"Git history: {examined} blobs, {len(authors)} commits.")
    print(f"Review before publishing: {identifiable} commits with non-anonymous email.")


def validate_inputs(counts: Counter[str]) -> None:
    names = (ROOT / "Packaging/Assets.txt").read_text().splitlines()
    expected = {p.relative_to(ASSETS).as_posix() for p in ASSETS.rglob("*")
                if p.is_file() and p.name not in (".DS_Store", "Visitors.png")}
    if len(names) != len(set(names)) or set(names) != expected:
        counts["unexpected or missing distribution asset"] += 1
    for name in names:
        path = ASSETS / name
        if (not re.fullmatch(r"Art/(?:\w+\.png|Frames\.json)|Sound/\w+\.(?:wav|m4a)", name)
                or not path.is_file() or path.is_symlink() or path.parent.is_symlink()
                or not path.resolve().is_relative_to(ASSETS)):
            counts["unsafe resource"] += 1
            continue
        if path.suffix == ".png":
            with Image.open(path) as image:
                if image.getexif() or image.text:
                    counts["artwork metadata to review"] += 1
    info = plistlib.loads((ROOT / "Packaging/Info.plist").read_bytes())
    if info["CFBundleIdentifier"] != "com.kyrieoakes.TinyShift":
        counts["unexpected app identity"] += 1
    if any(key.endswith("UsageDescription") for key in info):
        counts["new system permission to review"] += 1
    print(f"Distribution: {len(names)} listed resources.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--history", action="store_true", help="Check all local Git refs")
    opts = parser.parse_args()
    counts: Counter[str] = Counter()
    paths = git("ls-files", "-z").rstrip(b"\0").split(b"\0")
    for name in paths:
        if PRIVATE_FILE.search(name):
            counts["private filename"] += 1
        path = ROOT / name.decode()
        if path.is_symlink() or not path.is_file():
            counts["missing file or link"] += 1
            continue
        data = path.read_bytes()
        scan_content(data, counts)
        if name.startswith((b"Sources/TinyShift", b"Sources/BakeryScene/")) and name.endswith(b".swift"):
            for category, pattern in REVIEW.items():
                if re.search(pattern, data):
                    counts[category] += 1
    print(f"Working tree: {len(paths)} tracked paths.")
    validate_inputs(counts)
    if opts.history:
        scan_history(counts)
    if counts:
        for reason, count in sorted(counts.items()):
            print(f"Review {reason}: {count}")
        raise SystemExit(1)
    print("No matches for the checked data, secret or runtime transfer patterns.")


if __name__ == "__main__":
    main()
