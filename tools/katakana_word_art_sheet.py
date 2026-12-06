#!/usr/bin/env python3
"""가타카나 단어 그림(스티커 겸용) 확인 시트를 만든다 (docs/review/katakana-word-art.png).

  .venv/bin/python tools/katakana_word_art_sheet.py
  .venv/bin/python tools/katakana_word_art_sheet.py --hiragana udon kitsune ofuro youkoso --out docs/review/x.png
  .venv/bin/python tools/katakana_word_art_sheet.py --only aisu tosuto ... --out docs/review/y.png   # 이 단어들만

시트 구성 (위에서 아래로)
1. 비교 줄: 히라가나 단어 그림 몇 장(앱 에셋과 같은 build/word-art/word-{art}.png, 600px)을 같은 칸 크기로.
   선 굵기·여백·색을 나란히 보려는 줄이다.
2. 가타카나 장면별 줄: 장면마다 단어 그림 2칸(build/word-art, 바둑판 위라 바탕 지우기 테가 보인다)과
   그 장면 띠에 붙는 스티커 2장을 실제 크기로(build/map-art/map_sticker_{art}@3x.png, 144px = 48pt @3x,
   앱처럼 -6°/+6° 기울여 띠 색 위에). 그림이 아직 없는 칸은 비워 "없음"이라 적는다.

입력: tools/word_art_katakana.json(장면·단계·이름 순서), KanaTrip/Resources/map.json(실제로 붙는 스티커).
필요: Pillow. 그림을 새로 만들지 않는다.
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
KATA = ROOT / "tools" / "word_art_katakana.json"
MAP = ROOT / "KanaTrip" / "Resources" / "map.json"
SCENES = ROOT / "KanaTrip" / "Resources" / "katakana_scenes.json"
WORD = ROOT / "build" / "word-art"
STICKER = ROOT / "build" / "map-art"
ASSETS = ROOT / "KanaTrip" / "Assets.xcassets"
OUT = ROOT / "docs" / "review" / "katakana-word-art.png"
FONT = "/System/Library/Fonts/AppleSDGothicNeo.ttc"  # 한글과 가나가 모두 있다

TILE = 240
LABEL = 44
GAP = 16
STICKER_PX = 144  # 48pt @3x
BAND_W = 2 * STICKER_PX + 24 + 48  # 두 장 + 간격(8pt @3x) + 양옆 여백
CHECK = 16
CHECK_COLORS = ((200, 212, 224), (150, 168, 186))
BG = (250, 248, 242)
INK = (74, 34, 25)
# 가타카나 띠 칸 바탕(home-map.md 12.2): 카페부터 LILAC / PEACH 번갈아.
BAND_COLORS = [(0xE6, 0xDF, 0xF2), (0xF9, 0xDF, 0xCB)]


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT, size)


def checker(w: int, h: int) -> Image.Image:
    img = Image.new("RGBA", (w, h), CHECK_COLORS[0] + (255,))
    d = ImageDraw.Draw(img)
    for y in range(0, h, CHECK):
        for x in range(0, w, CHECK):
            if (x // CHECK + y // CHECK) % 2:
                d.rectangle((x, y, x + CHECK - 1, y + CHECK - 1), fill=CHECK_COLORS[1])
    return img


def tile(art: str, kana: str, sheet: Image.Image, x: int, y: int) -> None:
    d = ImageDraw.Draw(sheet)
    path = WORD / f"word-{art}.png"
    if not path.exists():  # build/가 없으면 같은 결과를 담은 앱 에셋
        path = ASSETS / f"WordArt-{art}.imageset" / f"WordArt-{art}.png"
    box = checker(TILE, TILE)
    if path.exists():
        img = Image.open(path).convert("RGBA").resize((TILE, TILE), Image.LANCZOS)
        box.alpha_composite(img)
        sheet.paste(box, (x, y))
    else:
        sheet.paste(box, (x, y))
        d.text((x + TILE / 2, y + TILE / 2), "없음", fill=INK, font=font(28), anchor="mm")
    d.text((x + TILE / 2, y + TILE + 6), f"{kana}  {art}", fill=INK, font=font(22), anchor="ma")


def stickers(arts: list[str], color: tuple, sheet: Image.Image, x: int, y: int) -> None:
    band = Image.new("RGBA", (BAND_W, TILE), color + (255,))
    for i, (art, angle) in enumerate(zip(arts, (-6, 6) if len(arts) == 2 else (6,))):
        path = STICKER / f"map_sticker_{art}@3x.png"
        if not path.exists():
            path = ASSETS / f"map_sticker_{art}.imageset" / f"map_sticker_{art}@3x.png"
        if not path.exists():
            continue
        s = Image.open(path).convert("RGBA").rotate(-angle, resample=Image.BICUBIC, expand=True)
        cx = 24 + STICKER_PX // 2 + (i if len(arts) == 2 else 1) * (STICKER_PX + 24)
        band.alpha_composite(s, (cx - s.width // 2, TILE // 2 - s.height // 2))
    sheet.paste(band, (x, y))
    d = ImageDraw.Draw(sheet)
    d.text((x + BAND_W / 2, y + TILE + 6), "스티커 실제 크기 48pt @3x" if arts else "스티커 없음",
           fill=INK, font=font(20), anchor="ma")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--hiragana", nargs="*", default=["udon", "takoyaki", "yukata", "ofuro"],
                   help="비교 줄에 놓을 히라가나 단어 그림 이름")
    p.add_argument("--only", nargs="+", metavar="이름", help="이 단어 그림만 장면 줄에 놓는다(word- 없이)")
    p.add_argument("--title", default="가타카나 단어 그림(스티커 겸용) 확인 시트")
    p.add_argument("--out", type=Path, default=OUT)
    a = p.parse_args()

    words = json.loads(KATA.read_text())["words"]
    if a.only:
        words = [w for w in words if w["name"] in set(a.only)]
    scenes = json.loads(SCENES.read_text())["scenes"]
    names = {s["id"]: s["name"] for s in scenes}
    order = [s["id"] for s in sorted(scenes, key=lambda s: s["order"])]
    by_scene = {sid: [w for w in words if w["scene"] == sid] for sid in order}
    map_data = json.loads(MAP.read_text())
    map_stickers = {sec["id"]: [st["art"] for st in sec["stickers"]]
                    for reg in map_data["regions"] for sec in reg["sections"]}
    hira_kana = {}
    for path in (ROOT / "KanaTrip" / "Resources" / "hiragana_scenes.json",):
        for s in json.loads(path.read_text())["scenes"]:
            for st in s["steps"]:
                for w in st["words"]:
                    hira_kana.setdefault(w.get("art"), w["text"])

    head = 70
    row_h = TILE + LABEL + GAP
    most = max((len(ws) for ws in by_scene.values()), default=2)  # 장면당 그림 수(16장일 때 2, 우선순위 1 뒤로 4~5)
    width = GAP + most * (TILE + GAP) + BAND_W + GAP + 200
    width = max(width, GAP + len(a.hiragana) * (TILE + GAP))
    height = head + 28 + row_h + 40 + len(order) * row_h + GAP
    sheet = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(sheet)
    d.text((GAP, 18), a.title, fill=INK, font=font(30))

    d.text((GAP, head - 4), "비교: 히라가나 단어 그림", fill=INK, font=font(22))
    y = head + 28
    for i, art in enumerate(a.hiragana):
        tile(art, hira_kana.get(art, ""), sheet, GAP + i * (TILE + GAP), y)
    y += row_h + 40
    for n, sid in enumerate(order):
        x = GAP
        for w in by_scene[sid]:
            tile(w["name"], w["kana"], sheet, x, y)
            x += TILE + GAP
        stickers(map_stickers.get(sid, []), BAND_COLORS[n % 2], sheet, x, y)
        d.text((x + BAND_W + GAP, y + TILE / 2), f"{n + 1} {names[sid]}", fill=INK, font=font(26), anchor="lm")
        y += row_h
    a.out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(a.out, optimize=True)
    print(f"{a.out.relative_to(ROOT)} ({width}×{height})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
