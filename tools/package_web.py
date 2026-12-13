#!/usr/bin/env python3
"""Verify, trim and preview a Flutter web release build.

Usage:
  python3 tools/package_web.py                  # verify + trim build/web, print sizes
  python3 tools/package_web.py --serve 8766     # ... then preview it on 127.0.0.1:8766

Run after every `flutter build web --release`: the build restores everything
this script trims.

What it does:
  * verify   Fails if the build would load CanvasKit from gstatic.com again
             (that happens when web/flutter_bootstrap.js is deleted or loses
             its canvasKitBaseUrl) or when the local renderer files are
             missing.
  * trim     Deletes what a dart2js build never requests: the skwasm / wimp /
             webparagraph CanvasKit variants and the *.js.symbols debug
             symbol files (~31 MB). This only shrinks what gets deployed.
  * report   Prints the size of everything the first screen waits for.

The preview server answers .wasm with `application/wasm` and sends
`Cache-Control: no-cache`. `python -m http.server` takes the MIME type from
the system table (a wrong type makes WebAssembly.compileStreaming reject the
renderer, so the page stays blank) and sends no cache policy of its own.
"""

import argparse
import http.server
import mimetypes
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
BUILD = REPO / "build/web"

# The only two renderers a dart2js build can pick: "chromium" for Chrome,
# Edge and Chromium-based webviews, the full one for Safari and Firefox.
KEEP = (
    "canvaskit/canvaskit.js",
    "canvaskit/canvaskit.wasm",
    "canvaskit/chromium/canvaskit.js",
    "canvaskit/chromium/canvaskit.wasm",
)

FIRST_LOAD = (
    "index.html",
    "flutter_bootstrap.js",
    "main.dart.js",
    "canvaskit/chromium/canvaskit.wasm",
    "assets/assets/fonts/NotoSansSC-Regular.ttf",
    "assets/assets/fonts/NotoSansSC-Bold.ttf",
    "assets/assets/data/chars_index.json",
)


def _size(path: Path) -> int:
    if path.is_file():
        return path.stat().st_size
    return sum(p.stat().st_size for p in path.rglob("*") if p.is_file())


def _mb(size: int) -> str:
    return f"{size / 1024 / 1024:6.2f} MB"


def verify(out: Path) -> None:
    bootstrap = out / "flutter_bootstrap.js"
    if not bootstrap.exists():
        sys.exit(f"{bootstrap} is missing; run `flutter build web --release` first")

    script = bootstrap.read_text(encoding="utf-8")
    if "canvasKitBaseUrl" not in script:
        sys.exit(
            "CanvasKit would load from gstatic.com: canvasKitBaseUrl is not set in "
            f"{bootstrap}.\n"
            "web/flutter_bootstrap.js must pass config.canvasKitBaseUrl = 'canvaskit/' "
            "(behind the GFW the renderer download fails and the page stays blank)."
        )
    missing = [rel for rel in KEEP if not (out / rel).exists()]
    if missing:
        sys.exit(f"local CanvasKit files missing from {out}: {', '.join(missing)}")
    print("ok: CanvasKit loads from this site (canvaskit/), not gstatic.com")


def trim(out: Path) -> None:
    before = _size(out)

    victims = set(out.rglob("*.symbols"))
    canvaskit = out / "canvaskit"
    if canvaskit.is_dir():
        victims.update(canvaskit.glob("skwasm*"))
        victims.update(canvaskit.glob("wimp*"))
        victims.add(canvaskit / "webparagraph")
    for path in sorted(victims):
        if not path.exists():
            continue
        if path.is_dir():
            for file in sorted(path.rglob("*"), reverse=True):
                file.unlink()
            path.rmdir()
        else:
            path.unlink()

    freed = before - _size(out)
    print(f"trimmed {_mb(freed).strip()} of unused renderer variants and debug symbols")


def report(out: Path) -> None:
    print("first screen waits for:")
    total = 0
    for rel in FIRST_LOAD:
        size = _size(out / rel)
        total += size
        print(f"  {_mb(size)}  {rel}")
    print(f"  {_mb(total)}  total (uncompressed)")
    print(f"deploy size: {_mb(_size(out)).strip()} ({out})")


def serve(out: Path, port: int) -> None:
    mimetypes.add_type("application/wasm", ".wasm")
    mimetypes.add_type("text/javascript", ".js")
    mimetypes.add_type("application/manifest+json", ".webmanifest")
    mimetypes.add_type("font/ttf", ".ttf")
    mimetypes.add_type("font/woff2", ".woff2")

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, directory=str(out), **kwargs)

        def end_headers(self):
            # "no-cache" = keep, but revalidate before every use. Unchanged
            # files come back as 304 and rebuilt ones as 200, so a reload is
            # always current. Not "no-store": the font preload and the
            # engine's own font fetch are only deduplicated through the
            # cache, so no-store would download the 7.8 MB of fonts twice.
            self.send_header("Cache-Control", "no-cache")
            super().end_headers()

    with http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler) as server:
        print(f"serving {out} at http://127.0.0.1:{port}/ (Ctrl+C to stop)", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


def main() -> None:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument(
        "--serve", metavar="PORT", type=int, help="preview on 127.0.0.1:PORT afterwards"
    )
    parser.add_argument(
        "--build-dir", type=Path, default=BUILD, help="defaults to build/web"
    )
    args = parser.parse_args()

    out: Path = args.build_dir
    if not (out / "index.html").exists():
        sys.exit(f"{out} has no index.html; run `flutter build web --release` first")

    verify(out)
    trim(out)
    report(out)
    if args.serve:
        serve(out, args.serve)


if __name__ == "__main__":
    main()
