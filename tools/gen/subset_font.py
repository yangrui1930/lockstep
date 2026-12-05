#!/usr/bin/env python3
"""Cut Noto Sans SC down to the characters the Chinese interface uses.

The full font is about 8 MB; the game shows only a few hundred distinct
Chinese characters. Rerun this after editing data/i18n/zh.txt
(tests/unit/test_i18n.gd fails if a character is missing from the font).

Needs fonttools (pip install fonttools), unlike the other generators, and the
full font from https://github.com/notofonts/noto-cjk (Sans/SubsetOTF/SC):

    python3 tools/gen/subset_font.py path/to/NotoSansSC-Medium.otf
"""
import pathlib
import sys

from fontTools import subset

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/fonts/NotoSansSC-Medium-subset.otf"
# Punctuation that translations commonly need, kept even if unused today.
EXTRA = "，。、：；！？（）「」『』《》“”‘’…—·％"


def needed_chars() -> str:
    chars = set(EXTRA)
    for table in sorted((ROOT / "data/i18n").glob("*.txt")):
        for line in table.read_text(encoding="utf-8").splitlines():
            if line.startswith("#") or "\t" not in line:
                continue
            chars.update(c for c in line.split("\t", 1)[1] if ord(c) > 0x7F)
    return "".join(sorted(chars))


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    text = needed_chars()
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]  # keep the copyright and license names
    options.notdef_outline = True
    font = subset.load_font(sys.argv[1], options)
    subsetter = subset.Subsetter(options)
    subsetter.populate(text=text)
    subsetter.subset(font)
    subset.save_font(font, str(OUT), options)
    print(f"{OUT.relative_to(ROOT)}: {len(text)} characters, {OUT.stat().st_size} bytes")


if __name__ == "__main__":
    main()
