#!/usr/bin/env python3
"""돈카츠집 6차 밑그림(img2img)을 참고 사진에서 만든다 (docs/design/home-backdrop.md 구현 메모 "돈카츠집 6차 결과").

입력: docs/design/backdrop-art/reference/tonkatsu-akira-cc0.jpg (CC0, 사용자가 고름)
      docs/design/backdrop-art/source/candidates/backdrop-tonkatsu_320.png (5차 후보, 노렌만 잘라 씀. 없으면 노렌 없이)
출력: build/backdrop/init/tonkatsu-r6a.png  변형 A "접시만" 1280×640
      build/backdrop/init/tonkatsu-r6b.png  변형 B "한 상"   1280×640

변형 A: 사진의 접시(돈카츠 + 양배추)만 잘라 파란 무늬를 흰 접시로 뭉개고, 오른쪽 끝(x 850~1250, 아래 끝 y 400 =
        0.625H, 폭 400 = 약 1/3)에 놓는다. 세로는 0.85배로 눌러 위에서 내려다본 접시를 정면 눈높이 쪽으로 조금 돌린다.
        바탕은 320과 같은 모래 베이지, 땅 띠는 카운터(윗면 y 340~400, 앞면 400~), 왼쪽에 320의 노렌.
        좌우는 뒤집지 않는다(조각 줄이 접시 가운데에 있어 어느 쪽이든 같고, 사진 그대로가 조각 기울기·양배추 자리가 자연스럽다).
변형 B: 사진을 2:1(y 80~1040)로 자르고, 글자 있는 메뉴판·종이, 병·주전자, 빈 간장 접시(검은 면), 초록 젓가락 받침,
        오른쪽 위 타일·냅킨을 식탁 색으로 지운다. 국그릇의 검은 옻칠은 중간 적갈색으로 밝히고(진한 면 금지),
        파란 무늬(접시·찻잔·절임 접시)는 흰색으로 뭉갠다.

실행: .venv/bin/python tools/make_tonkatsu_init.py
"""
from __future__ import annotations

import colorsys
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PHOTO = ROOT / "docs" / "design" / "backdrop-art" / "reference" / "tonkatsu-akira-cc0.jpg"
NOREN_SRC = ROOT / "docs" / "design" / "backdrop-art" / "source" / "candidates" / "backdrop-tonkatsu_320.png"
OUT = ROOT / "build" / "backdrop" / "init"

SIZE = (1280, 640)
SAND = (253, 243, 218)          # 320의 바탕 (모델이 그리는 pale sand beige)
WOOD_FRONT = (193, 138, 95)      # 320의 카운터 앞면
WOOD_TOP = (214, 166, 120)       # 카운터 윗면 (앞면보다 조금 밝게)
LINE = (74, 34, 25)              # 외곽선 #4A2219 언저리
PLATE_WHITE = (244, 241, 234)
TABLE = (176, 122, 80)           # 사진 식탁 색(가운데 아래 중앙값 언저리)
LACQUER = (158, 84, 62)          # 국그릇 옻칠을 밝힌 색 (휘도 약 0.13)


def is_blue(p) -> bool:
    r, g, b = p[:3]
    return b > r + 12 and b >= g


def is_food(p) -> bool:
    """돈카츠 겉·단면, 겨자, 레몬처럼 따뜻한 색이 짙은 픽셀."""
    h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in p[:3]))
    return (h <= 0.17 or h >= 0.9) and s >= 0.18


def whiten_blue(img: Image.Image, mask: Image.Image | None = None) -> Image.Image:
    """파란 무늬(파랑이 빨강보다 큰 픽셀)를 흰색으로. 무늬 언저리의 회색 얼룩도 음식이 아니면 흰색으로 덮는다."""
    img = img.convert("RGB")
    px = img.load()
    m = mask.load() if mask is not None else None
    hit = Image.new("L", img.size, 0)
    hp = hit.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if m is not None and not m[x, y]:
                continue
            if is_blue(px[x, y]):
                px[x, y] = PLATE_WHITE
                hp[x, y] = 255
    # 무늬가 있던 자리 언저리(11px)는 음식 색이 아니면 흰색 한 면으로
    near = hit.filter(ImageFilter.MaxFilter(11)).load()
    for y in range(h):
        for x in range(w):
            if near[x, y] and (m is None or m[x, y]) and not is_food(px[x, y]):
                px[x, y] = PLATE_WHITE
    return img.filter(ImageFilter.MedianFilter(3))


def plate_mask(photo: Image.Image, box) -> Image.Image:
    """box 안에서 가장자리부터 식탁(나무색)을 채워 나가고, 닿지 않은 곳 = 접시(+ 음식)."""
    crop = photo.crop(box)
    w, h = crop.size
    wood = Image.new("L", (w, h), 0)
    wp, cp = wood.load(), crop.load()
    for y in range(h):
        for x in range(w):
            r, g, b = (c / 255 for c in cp[x, y])
            hh, s, v = colorsys.rgb_to_hsv(r, g, b)
            if (0.03 <= hh <= 0.13 and s >= 0.25 and v >= 0.12) or v < 0.12:
                wp[x, y] = 255
    # 가장자리에서 이어진 나무색만 바깥으로 (128로 칠함)
    for x in range(w):
        for y in (0, h - 1):
            if wp[x, y] == 255:
                ImageDraw.floodfill(wood, (x, y), 128)
    for y in range(h):
        for x in (0, w - 1):
            if wp[x, y] == 255:
                ImageDraw.floodfill(wood, (x, y), 128)
    mask = wood.point(lambda v: 0 if v == 128 else 255)
    # 작은 구멍·가시 정리
    mask = mask.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    mask = mask.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))
    # 접시 가운데와 이어진 덩어리만 (모서리의 그림자·다른 그릇 조각을 버린다)
    ImageDraw.floodfill(mask, (w // 2, h // 2), 200)
    mask = mask.point(lambda v: 255 if v == 200 else 0)
    # 열기(15px): 접시 가장자리에 붙은 가는 그림자 줄을 떼어 낸다
    return mask.filter(ImageFilter.MinFilter(15)).filter(ImageFilter.MaxFilter(15))


def variant_a(photo: Image.Image) -> Image.Image:
    box = (20, 260, 1060, 1030)
    mask = plate_mask(photo, box)
    plate = whiten_blue(photo.crop(box), mask)
    bbox = mask.getbbox()
    plate, mask = plate.crop(bbox), mask.crop(bbox)
    pw = 400
    ph = round(plate.height * pw / plate.width * 0.85)
    plate = plate.resize((pw, ph), Image.Resampling.LANCZOS)
    mask = mask.resize((pw, ph), Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(1))

    img = Image.new("RGB", SIZE, SAND)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 340, SIZE[0], 400], fill=WOOD_TOP)
    d.rectangle([0, 400, SIZE[0], SIZE[1]], fill=WOOD_FRONT)
    d.line([(0, 340), (SIZE[0], 340)], fill=LINE, width=5)
    d.line([(0, 400), (SIZE[0], 400)], fill=LINE, width=5)
    if NOREN_SRC.exists():
        # 320의 보 + 노렌 + 왼쪽 기둥. 아래 끝을 카운터 윗면(340)에 맞춘다.
        noren = Image.open(NOREN_SRC).convert("RGB").crop((0, 185, 445, 400))
        img.paste(noren, (0, 340 - noren.height))
    x0, bottom = 850, 400
    # 접시 그림자 대신 얇은 외곽선 하나: 마스크 가장자리를 진하게
    edge = ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(7)), mask)
    img.paste(Image.new("RGB", (pw, ph), LINE), (x0, bottom - ph), edge)
    img.paste(plate, (x0, bottom - ph), mask)
    return img


def variant_b(photo: Image.Image) -> Image.Image:
    img = photo.copy()
    # 지울 것: 식탁 색으로 덮는다 (사진 좌표)
    painted = Image.new("L", img.size, 0)
    pd = ImageDraw.Draw(painted)
    # 사진 위쪽 띠(y < 300)는 주전자, 병, 빈 검은 간장 접시, 메뉴판(글자), 메뉴 종이(글자), 타일뿐이라 통째로 식탁으로.
    pd.rectangle((0, 0, 1920, 300), fill=255)
    pd.rectangle((1400, 880, 1760, 1080), fill=255)   # 초록 젓가락 받침 (얼굴처럼 보임)
    # 국그릇·절임 접시·찻잔과 접시 윗부분은 남긴다
    pd.ellipse((848, 78, 1285, 335), fill=0)
    pd.ellipse((1205, 232, 1512, 422), fill=0)
    pd.ellipse((1530, 165, 1866, 300), fill=0)
    pd.rectangle((1528, 230, 1866, 455), fill=0)
    plate_top = Image.new("L", img.size, 0)
    ImageDraw.Draw(plate_top).ellipse((30, 280, 1035, 1015), fill=255)
    painted = ImageChops.subtract(painted, plate_top)
    wood = Image.new("RGB", img.size, TABLE)
    img = Image.composite(wood, img, painted.filter(ImageFilter.GaussianBlur(20)))
    # 국그릇 검은 옻칠 → 중간 적갈색
    px = img.load()
    bowl = Image.new("L", img.size, 0)
    ImageDraw.Draw(bowl).ellipse((848, 78, 1285, 335), fill=255)
    bp = bowl.load()
    for y in range(78, 336):
        for x in range(848, 1286):
            if bp[x, y]:
                r, g, b = px[x, y]
                if 0.2126 * r + 0.7152 * g + 0.0722 * b < 45:
                    px[x, y] = LACQUER
    img = whiten_blue(img)
    img = img.crop((0, 80, 1920, 1040)).resize(SIZE, Image.Resampling.LANCZOS)
    return img


def main() -> int:
    photo = Image.open(PHOTO).convert("RGB")
    OUT.mkdir(parents=True, exist_ok=True)
    a, b = variant_a(photo), variant_b(photo)
    a.save(OUT / "tonkatsu-r6a.png")
    b.save(OUT / "tonkatsu-r6b.png")
    for p in ("tonkatsu-r6a.png", "tonkatsu-r6b.png"):
        print((OUT / p).relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
