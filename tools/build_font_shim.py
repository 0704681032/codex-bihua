#!/usr/bin/env python3
"""Build assets/fonts/RobotoShim.ttf: a tiny Latin-only font that pubspec.yaml
registers under the family name "Roboto".

Why: Flutter's web engine downloads Roboto from fonts.gstatic.com on every
start — unless the app's own FontManifest already declares a family called
"Roboto". It also waits for that download before initializeEngine() resolves,
so behind the GFW the app can sit on the loading screen until the request
times out, even with CanvasKit served locally. Declaring the family locally is
the only switch; the family name is what the engine looks for.

Nothing in the app renders in this family (every text style inherits
NotoSansSC from the theme), so the glyphs inside are beside the point — they
are cut from the bundled Noto Sans SC Regular to keep it small and
licence-clean.

Usage:
  python3 tools/build_font_shim.py

Input: assets/fonts/NotoSansSC-Regular.ttf (run tools/build_font_subset.py
first if it is missing).
"""

from pathlib import Path

from fontTools import subset

REPO = Path(__file__).resolve().parent.parent
SOURCE = REPO / "assets/fonts/NotoSansSC-Regular.ttf"
OUT = REPO / "assets/fonts/RobotoShim.ttf"

# Printable ASCII, Latin-1 letters and the punctuation a Chinese UI can mix in.
CHARS = "".join(chr(code) for code in range(0x20, 0x7F)) + (
    "¡«»¿ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿ"
    "·—…‘’“”"
)


def main() -> None:
    if not SOURCE.exists():
        raise SystemExit(f"{SOURCE} not found; run tools/build_font_subset.py first")

    subset.main(
        [
            str(SOURCE),
            f"--output-file={OUT}",
            f"--text={CHARS}",
            "--no-hinting",
            "--drop-tables+=DSIG",
        ]
    )
    print(f"{OUT.relative_to(REPO).as_posix()}: {OUT.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
