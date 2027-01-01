#!/usr/bin/env python3
"""Builds the bundled script fonts in framework/ui/fonts from Google's Noto files.

The UI uses Nunito / Fredoka (Latin, Cyrillic, Vietnamese). Retro Highway's
translations also need Tamil, Devanagari (Hindi, Marathi), Telugu, Kannada,
Malayalam, Bengali, Gujarati, Arabic and Japanese, the app also Chinese and Korean. Web builds can't use the
phone's fonts, so each script font is bundled, cut down to keep the download
small:

  * pinned to one weight (Bold 700, normal width) with the variable-font instancer
  * Indic and Arabic: the whole Unicode block of the script (so any text in that
    script draws, not only today's strings) plus the shaping glyphs it reaches
  * Japanese: every kana, CJK punctuation and full-width forms, plus only the
    kanji that i18n/ja.po and lang/ja.json use and 日本語 (re-run this script after
    editing them); Chinese and Korean: only the characters of lang/zh.json / ko.json

Sources (SIL OFL 1.1, see OFL-Noto.txt): github.com/google/fonts/tree/main/ofl
  notosans{tamil,devanagari,telugu,kannada,malayalam,bengali,gujarati,arabic}/
    NotoSans<Script>[wdth,wght].ttf   and   notosans{jp,sc,kr}/NotoSans..[wght].ttf
saved as <src>/NotoSans<Script>.ttf.

Run:  python3 tools/subset_fonts.py <folder with the downloaded .ttf files> [font names, default all]
Needs: pip install fonttools
"""
import os
import re
import sys

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "framework", "ui", "fonts")
COMMON = [0x20, 0xA0, 0x200C, 0x200D, 0x25CC, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0xB7]

# name: (Unicode ranges, extra text files whose characters must be kept)
FONTS = {
    "NotoSansTamil": ([(0x0B80, 0x0BFF)], []),
    "NotoSansDevanagari": ([(0x0900, 0x097F), (0xA8E0, 0xA8FF)], []),
    "NotoSansTelugu": ([(0x0C00, 0x0C7F)], []),
    "NotoSansKannada": ([(0x0C80, 0x0CFF)], []),
    "NotoSansMalayalam": ([(0x0D00, 0x0D7F)], []),
    "NotoSansBengali": ([(0x0980, 0x09FF)], []),
    "NotoSansGujarati": ([(0x0A80, 0x0AFF)], []),
    "NotoSansArabic": ([(0x0600, 0x06FF), (0x0750, 0x077F)], []),
    "NotoSansJP": ([(0x3000, 0x303F), (0x3040, 0x309F), (0x30A0, 0x30FF), (0xFF01, 0xFF1F)], ["i18n/ja.po", "lang/ja.json"]),
    "NotoSansSC": ([(0x3000, 0x3002), (0xFF01, 0xFF1F)], ["lang/zh.json"]),
    "NotoSansKR": ([], ["lang/ko.json"]),
}
# Kanji outside ja.po that the app shows: the language's own name in the picker (Lang.NAMES).
EXTRA_TEXT = {"NotoSansJP": "日本語", "NotoSansSC": "中文", "NotoSansKR": "한국어"}


def codepoints(ranges, files):
    cps = set(COMMON)
    for a, b in ranges:
        cps.update(range(a, b + 1))
    for f in files:
        with open(os.path.join(ROOT, f), encoding="utf-8") as fh:
            for line in fh:
                if line.startswith("msgstr") or f.endswith(".json"):
                    cps.update(ord(ch) for ch in line if ord(ch) >= 0x2E80)
    return cps


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "."
    only = sys.argv[2:]
    for name, (ranges, files) in FONTS.items():
        if only and name not in only:
            continue
        font = TTFont(os.path.join(src, name + ".ttf"))
        if "fvar" in font:
            axes = {a.axisTag: a for a in font["fvar"].axes}
            pin = {"wght": 700}
            if "wdth" in axes:
                pin["wdth"] = 100
            font = instancer.instantiateVariableFont(font, pin)
        opts = subset.Options()
        # Chinese, Japanese and Korean need no shaping: leaving out the alternate forms saves space
        opts.layout_features = ["ccmp"] if name[-2:] in ("JP", "SC", "KR") else ["*"]
        opts.name_IDs = ["*"]
        opts.name_languages = ["*"]
        opts.notdef_outline = True
        opts.hinting = False
        sub = subset.Subsetter(opts)
        sub.populate(unicodes=codepoints(ranges, files) | {ord(ch) for ch in EXTRA_TEXT.get(name, "")})
        sub.subset(font)
        out = os.path.join(OUT, name + ".ttf")
        font.save(out)
        print("%-20s %7d bytes" % (name, os.path.getsize(out)))


if __name__ == "__main__":
    main()
