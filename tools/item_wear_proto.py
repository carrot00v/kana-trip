#!/usr/bin/env python3
"""꾸미기 아이템 "입은 것처럼" 후보 비교 시제 그림 (docs/design/item-wear.md 2·3·5번).

  .venv/bin/python tools/item_wear_proto.py            # 시트 전부
  .venv/bin/python tools/item_wear_proto.py A B        # 골라서 (A, A-small, B, B-small, combo, A4)

결과: docs/review/item-wear-{A,A-small,B,B-small,combo,A4}.png
시제 전용이다. 앱 에셋, items.json, 기존 도구의 출력은 바꾸지 않는다. 이미지 모델은 쓰지 않는다.
- 기리 본체는 make_onigiri_svg.py의 부위 함수(다리, 팔, body_layers, 볼, 두건, 얼굴)를 그대로 쓰고, 몸 경로만
  바꾼 변형(띠 조임 pinch, 베어 문 자리 bite)을 이 스크립트가 만든다. 변형은 몸 외곽선(scallop_path)을 촘촘한 점으로 편 뒤
  점을 옮긴다(문서는 32점을 옮기라고 했지만 점 간격이 약 23이라 높이 23인 띠 조임을 표현할 수 없다).
- 머리 아이템은 지금 앱 에셋 Item-{id}.png(요리사 모자는 hat() SVG)를 그대로 얹는다.
- 속재료는 "지금" 칸은 앱 에셋, 새 놓는 값(B1·B2·B3)은 place_item_art.py의 놓기 순서(level → erase → 길이 맞춤 → 돌리기)를
  source/{id}.png 원본에 다시 적용한다.
- A1 부풂, B2 밥 깃, B1 이빨 자국은 벡터(SVG)로 그린다. A2 그늘은 마스크로 계산한다.
"""
import math
import subprocess
import sys
import tempfile
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_onigiri_svg as giri  # noqa: E402
import place_item_art as pia  # noqa: E402

ROOT = pia.ROOT
OUT = ROOT / "docs" / "review"
ASSETS = pia.ASSETS
SIDE = pia.SIDE                 # 1080 (360 좌표 × 3)
S = pia.SCALE
LINE_RGB = pia.LINE_RGB
RICE = giri.RICE

PAGE = (250, 248, 244)
INK = (40, 30, 26)
GREY = (120, 112, 106)
NA_FILL = (236, 233, 228)
FONT = "/System/Library/Fonts/AppleSDGothicNeo.ttc"

# ---- 문서 수치 (item-wear.md) ----
A1 = {  # 부풂: 길이 L, 높이 h (2.A1 표)
    "tamago": (24, 6), "tonkatsu_slice": (24, 6), "chef_hat": (16, 4),
}
A1_LEFT_END_MAX_Y = 156
A2_OFFSET, A2_OPACITY, A2_FACE_MAX_Y = 7, 0.16, 152
PINCH_IN, PINCH_FADE, PINCH_UP, PINCH_UP_SPAN = 5, 10, 2, 14
PINCH_BAND = {"left": (122, 145), "right": (113, 135)}       # 띠 높이 (A5 표)
KNOT_FROM, KNOT_TO, KNOT_ROT = (204, 122), (198, 124), 8      # A3
CLIP_EXEMPT = [(186, 60), (236, 60), (236, 158), (186, 158)]

SIDE_LINE_TOP = (93, 138)                                     # 왼쪽 옆선 x = 93 − 0.765(y − 138)
SIDE_DOWN = (-0.607, 0.794)
SIDE_OUT = (-0.794, -0.607)
E2 = (61, 180)
LIP_T = (-22, 28)
LIP_BUMP = 7
BITE_O, BITE_R, BITE_TOOTH = (56.7, 167.9), 26, 32
BITE_FILLET = 5
# B1' (볼 피함): 자국 원을 바깥 법선으로 6 옮긴다. 문서 값(B1)은 이빨 자국 가운데 칸이 볼에서 외곽선 반 굵기를 빼면
# 약 −1.3으로 볼에 닿는다(문서 9.8은 가장 깊은 점에서만 잰 값). 6 옮기면 깊이가 약 14 → 8로 줄고 볼과 약 4.7 떨어진다.
BITE2_SHIFT = 6
CHEEK_L = (94, 190, 15, 10)

# 속재료 놓는 값. 지금 = items.json. B2 = 3번 B2 표.
B2_PLACE = {
    "ebiten": {"length": 110, "direction": 32, "depth": 10},
    "shake": {"length": 92, "direction": 30, "depth": 8},
    "umeboshi": {"length": 58, "center": (48, 176)},
}
# B1: 자국 안에 박힘 (B1 표). 안쪽 끝 약 8이 자국 테두리 밑에 숨는다.
B1_DEEP = (82.3, 172.4)
B1_PLACE = {
    "ebiten": {"direction": 30},
    "shake": {"direction": 30},
    "umeboshi": {"center": (60, 171)},
}
B1_HIDDEN = 8
# B3: 두건 아래 김 위 (x 110~190, y 260~310), 80 × 48까지. 위 끝 약 10을 두건 아래(x 150에서 아래 끝 y 261)에 끼운다.
B3_PLACE = {
    "ebiten": {"length": 80, "center": (150, 268), "rotate": 0},
    "shake": {"length": 80, "center": (150, 269), "rotate": 0},
    "umeboshi": {"length": 48, "center": (150, 272), "rotate": 0},
}

NAMES_TOP = {"chef_hat": "요리사 모자", "tamago": "달걀말이", "tonkatsu_slice": "돈카츠", "hachimaki": "하치마키"}
NAMES_FILL = {"umeboshi": "우메보시", "ebiten": "새우튀김", "shake": "연어"}


# ---------------------------------------------------------------- 그리기 도구

def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT, size)


@lru_cache(maxsize=None)
def render_alpha(svg_text: str) -> Image.Image:
    """SVG를 투명 바탕 SIDE×SIDE RGBA로 (svg_to_png.swift의 alpha 모드)."""
    exe = pia.converter()
    with tempfile.TemporaryDirectory() as tmp:
        src, out = Path(tmp) / "in.svg", Path(tmp) / "out.png"
        src.write_text(svg_text, encoding="utf-8")
        subprocess.run([str(exe), str(src), str(out), str(SIDE), "alpha"], check=True)
        return Image.open(out).convert("RGBA")


def layer(inner: str, defs: str = "") -> Image.Image:
    return render_alpha(giri.wrap(inner, defs=defs))


def fmt(v: float) -> str:
    return giri.fmt(v)


def poly_d(pts) -> str:
    return giri.polygon_d(pts)


def P(p) -> tuple[float, float]:
    """360 좌표 → 레이어 픽셀."""
    return ((p[0] + 30) * S, p[1] * S)


def color_layer(mask: Image.Image, rgb, opacity: float = 1.0) -> Image.Image:
    out = Image.new("RGBA", mask.size, rgb + (0,))
    out.putalpha(mask.point(lambda v: round(v * opacity)))
    return out


def asset(name: str) -> Image.Image:
    folder = ASSETS / f"{name}.imageset"
    return Image.open(next(folder.glob("*.png"))).convert("RGBA")


# ---------------------------------------------------------------- 몸 외곽선

class Outline:
    """닫힌 다각형을 호 길이로 다룬다. 좌표는 360 좌표."""

    def __init__(self, pts):
        if pts[0] == pts[-1]:
            pts = pts[:-1]
        self.pts = pts
        self.cum = [0.0]
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            self.cum.append(self.cum[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
        self.total = self.cum[-1]
        area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
                   for i in range(len(pts)))
        self.sign = 1 if area > 0 else -1

    def _seg(self, s):
        s %= self.total
        lo, hi = 0, len(self.pts)
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if self.cum[mid] <= s:
                lo = mid
            else:
                hi = mid
        return lo, s - self.cum[lo]

    def at(self, s):
        i, r = self._seg(s)
        a, b = self.pts[i], self.pts[(i + 1) % len(self.pts)]
        L = self.cum[i + 1] - self.cum[i]
        f = r / L if L else 0
        return a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f

    def normal(self, s, span=3.0):
        """바깥 법선 (앞뒤 span 거리의 점으로 접선을 잡아 밥알 혹의 꺾임을 고른다)."""
        a, b = self.at(s - span), self.at(s + span)
        tx, ty = b[0] - a[0], b[1] - a[1]
        L = math.hypot(tx, ty) or 1
        # y 아래 좌표에서 넓이가 양수(시계 방향)면 바깥은 접선을 반시계로 90° 돌린 쪽
        return (ty / L * self.sign, -tx / L * self.sign)

    def nearest(self, p):
        best, bs = 1e9, 0.0
        for i in range(len(self.pts)):
            a, b = self.pts[i], self.pts[(i + 1) % len(self.pts)]
            dx, dy = b[0] - a[0], b[1] - a[1]
            L2 = dx * dx + dy * dy
            t = 0 if not L2 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / L2))
            d = math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)
            if d < best:
                best, bs = d, self.cum[i] + t * math.sqrt(L2)
        return bs


@lru_cache(maxsize=1)
def body_outline() -> Outline:
    return Outline(giri.body_polygon(8))


def inside_poly(pts, p) -> bool:
    return giri.inside(pts, p[0], p[1])


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def pinch_points():
    """A5 조임: 띠 높이에서 안쪽으로 5, 위·아래 10 동안 0까지. 띠 위 0~14는 바깥으로 최대 2."""
    o = body_outline()
    out = []
    for i, p in enumerate(o.pts):
        x, y = p
        if y > 175:
            out.append(p)
            continue
        f = (x - 78) / (222 - 78)               # 왼쪽 끝 0, 오른쪽 끝 1 (띠는 −5° 기울어 오른쪽이 높다)
        f = max(0.0, min(1.0, f))
        top = PINCH_BAND["left"][0] + (PINCH_BAND["right"][0] - PINCH_BAND["left"][0]) * f
        bot = PINCH_BAND["left"][1] + (PINCH_BAND["right"][1] - PINCH_BAND["left"][1]) * f
        if top <= y <= bot:
            d_in = PINCH_IN
        elif y < top:
            d_in = PINCH_IN * (1 - smoothstep(0, PINCH_FADE, top - y))
        else:
            d_in = PINCH_IN * (1 - smoothstep(0, PINCH_FADE, y - bot))
        up = PINCH_UP * math.sin(math.pi * (top - y) / PINCH_UP_SPAN) if 0 < top - y < PINCH_UP_SPAN else 0
        n = o.normal(o.cum[i])
        d = up - d_in
        out.append((x + n[0] * d, y + n[1] * d))
    return out


def quad_points(a, c, b, n=10):
    return [((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * c[0] + t * t * b[0],
             (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * c[1] + t * t * b[1]) for t in (k / n for k in range(1, n + 1))]


def bite_points(o_center=BITE_O, r=BITE_R, tooth=BITE_TOOTH):
    """B1: 원 (O, r)과 겹친 몸을 지우고, 안쪽 호를 이빨 자국 세 칸(2차 곡선, 제어점 O + tooth·가운데 방향)으로 바꾼 점 목록.
    (점 목록, 자국 각도 넷)을 돌려준다."""
    o = body_outline()
    pts = o.pts
    n = len(pts)
    ox, oy = o_center
    ins = [math.hypot(p[0] - ox, p[1] - oy) < r for p in pts]
    start = next(i for i in range(n) if ins[i] and not ins[i - 1])      # 원 안으로 들어가는 첫 점
    end = start
    while ins[end % n]:
        end += 1

    def cross(p, q):
        # p 밖, q 안 (또는 반대)인 선분과 원의 교점
        lo, hi = 0.0, 1.0
        pin = math.hypot(p[0] - ox, p[1] - oy) < r
        for _ in range(40):
            m = (lo + hi) / 2
            x, y = p[0] + (q[0] - p[0]) * m, p[1] + (q[1] - p[1]) * m
            if (math.hypot(x - ox, y - oy) < r) == pin:
                lo = m
            else:
                hi = m
        return p[0] + (q[0] - p[0]) * lo, p[1] + (q[1] - p[1]) * lo

    a = cross(pts[start - 1], pts[start])
    b = cross(pts[(end - 1) % n], pts[end % n])
    aa = math.atan2(a[1] - oy, a[0] - ox)
    ab = math.atan2(b[1] - oy, b[0] - ox)
    # 몸 안을 지나는 쪽 호를 고른다
    da = (ab - aa) % (2 * math.pi)
    mid = aa + da / 2
    if not inside_poly(pts, (ox + r * math.cos(mid), oy + r * math.sin(mid))):
        da -= 2 * math.pi
    angles = [aa + da * k / 3 for k in range(4)]
    arc = []
    prev = a
    for k in range(3):
        m = (angles[k] + angles[k + 1]) / 2
        nxt = (ox + r * math.cos(angles[k + 1]), oy + r * math.sin(angles[k + 1]))
        arc += quad_points(prev, (ox + tooth * math.cos(m), oy + tooth * math.sin(m)), nxt, 12)
        prev = nxt
    keep = [pts[i % n] for i in range(end, start + n)]          # 원 밖 점들 (end → start−1)
    ring = keep + [a] + arc
    # 자국이 옆선과 만나는 두 모서리를 반지름 약 BITE_FILLET로 둥글린다. 뾰족하게 두면 굵기 6 외곽선 두 줄 사이로
    # 밥 면이 실금처럼 보인다(갈라진 금으로 읽힌다).
    for corner in (a, b):
        i = min(range(len(ring)), key=lambda j: math.hypot(ring[j][0] - corner[0], ring[j][1] - corner[1]))
        half = len(ring) // 2
        s = (i - half) % len(ring)
        ring = ring[s:] + ring[:s]                 # 모서리가 가운데(half)에 오게 돌린다
        i = half

        def far(j):
            return math.hypot(ring[j][0] - corner[0], ring[j][1] - corner[1]) >= BITE_FILLET
        j0 = i
        while not far(j0):
            j0 -= 1
        j1 = i
        while not far(j1):
            j1 += 1
        curve = quad_points(ring[j0], corner, ring[j1], 8)[:-1]
        ring = ring[:j0 + 1] + curve + ring[j1:]
    return ring, [math.degrees(v) for v in angles]


def bite_center(variant: str):
    if variant == "bite2":
        return BITE_O[0] + SIDE_OUT[0] * BITE2_SHIFT, BITE_O[1] + SIDE_OUT[1] * BITE2_SHIFT
    return BITE_O


def bite_edge(variant: str = "bite"):
    """자국 테두리 점 (자국 원 근처에 있는 바뀐 외곽선 점)."""
    ox, oy = bite_center(variant)
    return [p for p in bite_points(bite_center(variant))[0] if math.hypot(p[0] - ox, p[1] - oy) < BITE_R + 8]


# ---------------------------------------------------------------- 본체 레이어

def base_svg(body_pts, pose: str, rice: str = "plain_rice", with_scarf: bool = True, scarf_only: bool = False) -> str:
    fill = giri.RICES[rice]["fill"]
    d = poly_d(body_pts)
    if scarf_only:
        return giri.wrap(giri.scarf())
    inner = (giri.shadow() + giri.leg("l", fill) + giri.leg("r", fill) + giri.arms(pose, fill)
             + giri.body_layers(d, rice) + join_patches(body_pts)
             + giri.cheeks(giri.RICES[rice]["cheek"]) + (giri.scarf() if with_scarf else ""))
    return giri.wrap(inner, defs=giri.body_clip_def(d))


def join_patches(pts, min_turn=12) -> str:
    """꺾이는 점(이빨 자국 사이, 자국 모서리)에 외곽선 굵기의 원을 찍는다. AppKit SVG 렌더러가 촘촘한 다각형의 오목한
    꺾임에서 둥근 이음을 빠뜨려 외곽선에 실금이 생긴다(그림 내용은 바꾸지 않는 렌더링 보정)."""
    out = []
    n = len(pts)
    for i in range(n):
        a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
        v1, v2 = (b[0] - a[0], b[1] - a[1]), (c[0] - b[0], c[1] - b[1])
        n1, n2 = math.hypot(*v1), math.hypot(*v2)
        if not n1 or not n2:
            continue
        cos = max(-1.0, min(1.0, (v1[0] * v2[0] + v1[1] * v2[1]) / n1 / n2))
        if math.degrees(math.acos(cos)) >= min_turn:
            out.append(f'<circle cx="{fmt(b[0])}" cy="{fmt(b[1])}" r="{giri.SW / 2}" fill="{giri.LINE}"/>')
    return "".join(out)


def base_layer(body_pts, pose, with_scarf=True) -> Image.Image:
    return render_alpha(base_svg(tuple(body_pts), pose, with_scarf=with_scarf))


def scarf_layer() -> Image.Image:
    return render_alpha(base_svg((), "default", scarf_only=True))


def face_layer(kind: str) -> Image.Image:
    return layer(giri.face(kind))


def sparkles_layer() -> Image.Image:
    return layer(giri.MARKS)


def body_masks(body_pts):
    """(몸 마스크 외곽선 포함, 외곽선 안쪽 가장자리 안) 를 레이어 픽셀로."""
    m = Image.new("L", (SIDE, SIDE))
    ImageDraw.Draw(m).polygon([P(p) for p in body_pts], fill=255)
    return pia.dilate(m, giri.SW / 2), pia.erode(m, giri.SW / 2)


@lru_cache(maxsize=None)
def body_masks_cached(key: str):
    pts = {"plain": body_outline().pts, "pinch": pinch_points()}.get(key)
    if pts is None:
        pts = bite_points(bite_center(key))[0]
    return body_masks(pts)


# ---------------------------------------------------------------- 머리 아이템

@lru_cache(maxsize=None)
def top_layer(iid: str) -> Image.Image:
    if iid == "chef_hat":
        return layer(giri.hat())
    return asset(f"Item-{iid}")


def mask_bottom(mask: Image.Image, x0: float, x1: float):
    """360 좌표 x0~x1 열 사이에서 마스크의 가장 낮은 점 (360 좌표)."""
    c = mask.crop((round(P((x0, 0))[0]), 0, round(P((x1, 0))[0]), SIDE))
    box = c.getbbox()
    if not box:
        return None
    yb = box[3] - 1
    row = c.crop((0, yb, c.width, yb + 1)).getbbox()
    xm = (row[0] + row[2]) / 2
    return (xm + round(P((x0, 0))[0])) / S - 30, yb / S


def contact_ends(iid: str):
    """A1의 접점 끝 C (왼쪽, 오른쪽): 아이템에 덮인 몸 외곽선 픽셀 가운데 가장 낮은 점.
    띠를 머리 안쪽에서 자른 요리사 모자는 외곽선을 덮지 않으므로 아이템을 4 늘려 잰다."""
    item = pia.alpha_mask(top_layer(iid))
    ring = pia.body_ring()
    out = []
    for x0, x1 in ((40, 150), (150, 260)):
        c = mask_bottom(pia.mask_and(item, ring), x0, x1)
        if c is None:
            c = mask_bottom(pia.mask_and(pia.dilate(item, 4), ring), x0, x1)
        out.append(c)
    return out


def bulge_shapes(iid: str, scale: float = 1.0):
    """A1 부풂 두 개의 (닫힌 면 경로, 위 곡선 경로, 정보). 3차 곡선 P0..P3 (문서 A1 표)."""
    L0, h = A1[iid]
    o = body_outline()
    res = []
    for side, c in zip(("left", "right"), contact_ends(iid)):
        sc = o.nearest(c)
        down = 1 if o.at(sc + 4)[1] > o.at(sc - 4)[1] else -1
        L = L0
        if side == "left":
            while o.at(sc + down * L)[1] > A1_LEFT_END_MAX_Y and L > 4:
                L -= 0.5

        def T(t):
            return sc + down * t

        def off(t, k):
            p, n = o.at(T(t)), o.normal(T(t))
            return p[0] + n[0] * k, p[1] + n[1] * k
        p0, p1, p2, p3 = off(-2, 0), off(0.2 * L, 1.6 * h), off(0.75 * L, 0.6 * h), off(L, 0)
        back = [off(L - (L + 2) * k / 16, -9) for k in range(17)]

        def tr(p):  # 부풂 크기 (축 = C)
            return c[0] + (p[0] - c[0]) * scale, c[1] + (p[1] - c[1]) * scale
        p0, p1, p2, p3 = map(tr, (p0, p1, p2, p3))
        back = [tr(p) for p in back]
        curve = f"M{fmt(p0[0])} {fmt(p0[1])} C{fmt(p1[0])} {fmt(p1[1])} {fmt(p2[0])} {fmt(p2[1])} {fmt(p3[0])} {fmt(p3[1])}"
        face = curve + " L" + " L".join(f"{fmt(x)} {fmt(y)}" for x, y in back) + "Z"
        res.append((face, curve, {"side": side, "C": c, "L": L, "end": o.at(T(L))}))
    return res


def bulge_layer(iid: str, scale: float = 1.0) -> Image.Image:
    if iid not in A1 or scale <= 0:
        return Image.new("RGBA", (SIDE, SIDE))
    parts = []
    for face, curve, _ in bulge_shapes(iid, scale):
        parts.append(f'<path d="{face}" fill="{RICE}"/>'
                     f'<path d="{curve}" fill="none" stroke="{giri.LINE}" stroke-width="{giri.SW}" stroke-linecap="round" stroke-linejoin="round"/>')
    return layer("".join(parts))


def shade_layer(item: Image.Image, inner: Image.Image) -> tuple[Image.Image, float]:
    """A2: (아이템 마스크를 아래로 7 옮긴 것 − 아이템 마스크) ∩ 몸 외곽선 안쪽. 얼굴 띠(x 96~204)에서는 y 152까지.
    (그늘 레이어, 얼굴 띠 안 가장 낮은 y)."""
    a = pia.alpha_mask(item)
    m = pia.mask_and(pia.mask_sub(_shift_mask(a, A2_OFFSET), a), inner)
    face = Image.new("L", m.size, 255)
    ImageDraw.Draw(face).rectangle((P((96, 0))[0], P((0, A2_FACE_MAX_Y))[1], P((204, 0))[0], SIDE), fill=0)
    m = pia.mask_and(m, face)
    low = mask_bottom(m, 96, 204)
    m = m.filter(ImageFilter.GaussianBlur(0.8))
    return color_layer(m, LINE_RGB, A2_OPACITY), (low[1] if low else 0)


def _shift_mask(m: Image.Image, units: float) -> Image.Image:
    out = Image.new("L", m.size)
    out.paste(m, (0, round(units * S)))
    return out


def hachimaki_split():
    """A3: (앞 = 띠 전체를 머리 안쪽 가장자리로 자름, 뒤 = 매듭·꼬리를 (198, 124)로 옮겨 +8° 돌림)."""
    img = top_layer("hachimaki")
    exempt = pia.polygon_mask([CLIP_EXEMPT], img.size, P)
    front = img.copy()
    front.putalpha(pia.mask_and(img.getchannel("A"), pia.body_inner().filter(ImageFilter.GaussianBlur(1))))
    back = img.copy()
    back.putalpha(pia.mask_and(img.getchannel("A"), exempt))
    moved = Image.new("RGBA", img.size)
    moved.alpha_composite(back, (round((KNOT_TO[0] - KNOT_FROM[0]) * S), round((KNOT_TO[1] - KNOT_FROM[1]) * S)))
    moved = moved.rotate(-KNOT_ROT, resample=Image.BICUBIC, center=P(KNOT_TO))
    return front, moved


def hachimaki_pinched(inner: Image.Image) -> Image.Image:
    """조임 칸: 띠를 조인 몸의 안쪽 가장자리로 다시 자른다(매듭 구역은 지금처럼 남김)."""
    img = top_layer("hachimaki")
    exempt = pia.polygon_mask([CLIP_EXEMPT], img.size, P)
    keep = ImageChops.lighter(inner, exempt).filter(ImageFilter.GaussianBlur(1))
    out = img.copy()
    out.putalpha(ImageChops.multiply(img.getchannel("A"), keep))
    return out


# ---------------------------------------------------------------- 속재료

ITEMS = {i["id"]: i for i in __import__("json").loads((pia.ART / "items.json").read_text())["items"]}


@lru_cache(maxsize=None)
def filling_src(iid: str) -> Image.Image:
    item = ITEMS[iid]
    src = Image.open(pia.SOURCE / f"{iid}.png").convert("RGBA")
    return pia.apply_erase(pia.trim(pia.level(src, item)), item.get("erase"))


def place_filling(iid: str, length: float, direction: float = 0, depth: float = 0, E=None, center=None,
                  inner=None, rotate=None) -> Image.Image:
    """place_item_art.place_filling과 같은 순서. E(기준점)·center(가운데 맞춤)·inner(안쪽 끝 자리)를 바꿀 수 있다."""
    item = ITEMS[iid]
    img = filling_src(iid)
    s = pia.px(length) / img.width
    img = img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS)
    rot = item["direction"] if rotate is None and direction == 0 else (rotate if rotate is not None else direction)
    if center is not None:
        return pia.place_at(img, (img.width / 2, img.height / 2), center, rot)
    anchor = pia.anchor_px(img, item.get("anchor"), (1.0, 0.5))
    if inner is None:
        d = math.radians(direction)
        inner = (E[0] + depth * math.cos(d), E[1] + depth * math.sin(d))
    return pia.place_at(img, anchor, inner, direction)


def filling_now(iid):
    return asset(f"Item-{iid}")


def filling_outlined(img):
    return pia.redraw_outline(img)


def filling_b2(iid):
    p = B2_PLACE[iid]
    if "center" in p:
        return pia.redraw_outline(place_filling(iid, p["length"], center=p["center"], rotate=ITEMS[iid]["direction"]))
    return pia.redraw_outline(place_filling(iid, p["length"], p["direction"], p["depth"], E=E2))


def filling_b1(iid, big=False):
    """B1: 지금 크기(big이면 B2 크기)로 자국 안에 박는다. 안쪽 끝 B1_HIDDEN이 자국 테두리 밑에 숨는다."""
    p = B1_PLACE[iid]
    length = B2_PLACE[iid]["length"] if big else ITEMS[iid]["length"]
    sh = (SIDE_OUT[0] * BITE2_SHIFT, SIDE_OUT[1] * BITE2_SHIFT) if big else (0, 0)   # B1'은 자국과 함께 옮긴다
    deep = (B1_DEEP[0] + sh[0], B1_DEEP[1] + sh[1])
    if "center" in p:
        cx, cy = p["center"][0] + sh[0], p["center"][1] + sh[1]
        if big:  # 안쪽 끝을 같은 자리에 두고 가운데를 자국 축(가장 깊은 점 → O) 쪽으로 옮긴다
            k = (B2_PLACE[iid]["length"] - ITEMS[iid]["length"]) / 2
            ax, ay = BITE_O[0] - B1_DEEP[0], BITE_O[1] - B1_DEEP[1]
            L = math.hypot(ax, ay)
            cx, cy = cx + ax / L * k, cy + ay / L * k
        img = place_filling(iid, length, center=(cx, cy), rotate=ITEMS[iid]["direction"])
    else:
        d = math.radians(p["direction"])
        inner = (deep[0] + B1_HIDDEN * math.cos(d), deep[1] + B1_HIDDEN * math.sin(d))
        img = place_filling(iid, length, p["direction"], inner=inner)
    # B1은 문서대로 지금 그림을 자국에 맞춰 놓기만 한다. B1'은 B2와 같은 처리(크기, 외곽선 6)를 자국에 적용한 것
    return pia.redraw_outline(img) if big else img


def filling_b3(iid):
    p = B3_PLACE[iid]
    return pia.redraw_outline(place_filling(iid, p["length"], center=p["center"], rotate=p["rotate"]))


def lip_shape():
    """B2 밥 깃: 옆선 E2에서 t −22 ~ +28을 셋으로 나눈 물결(가운데가 바깥으로 7). 실제 몸 외곽선(밥알 혹)을 따라 얹고,
    안쪽은 외곽선 9 안쪽으로 닫는다. (면 경로, 물결 경로, 바깥 물결 점)."""
    o = body_outline()
    se = o.nearest(E2)
    down = 1 if o.at(se + 4)[1] > o.at(se - 4)[1] else -1
    t0, t1 = LIP_T
    n_per = 24
    outer = []
    for k in range(3 * n_per + 1):
        t = t0 + (t1 - t0) * k / (3 * n_per)
        s_local = (k % n_per) / n_per if k < 3 * n_per else 1.0
        if k % n_per == 0:
            s_local = 0.0
        bump = 4 * LIP_BUMP * s_local * (1 - s_local)   # 2차 곡선(제어점 14)의 높이 = 28 s(1−s)의 근사
        p, n = o.at(se + down * t), o.normal(se + down * t)
        outer.append((p[0] + n[0] * bump, p[1] + n[1] * bump))
    back = []
    for k in range(17):
        t = t1 - (t1 - t0) * k / 16
        p, n = o.at(se + down * t), o.normal(se + down * t)
        back.append((p[0] - n[0] * 9, p[1] - n[1] * 9))
    curve = "M" + " L".join(f"{fmt(x)} {fmt(y)}" for x, y in outer)
    face = curve + " L" + " L".join(f"{fmt(x)} {fmt(y)}" for x, y in back) + "Z"
    return face, curve, outer


@lru_cache(maxsize=1)
def lip_layer() -> Image.Image:
    face, curve, _ = lip_shape()
    return layer(f'<path d="{face}" fill="{RICE}"/>'
                 f'<path d="{curve}" fill="none" stroke="{giri.LINE}" stroke-width="{giri.SW}" stroke-linecap="round" stroke-linejoin="round"/>')


def ellipse_distance(pts, e=CHEEK_L):
    """점들과 볼 타원 가장자리 사이의 가장 짧은 거리 (근사: 타원 위 360점)."""
    cx, cy, rx, ry = e
    ring = [(cx + rx * math.cos(a), cy + ry * math.sin(a)) for a in (2 * math.pi * k / 360 for k in range(360))]
    return min(math.hypot(p[0] - q[0], p[1] - q[1]) for p in pts for q in ring)


def filling_numbers(img: Image.Image, body_mask: Image.Image, cover: Image.Image | None = None):
    """보이는 아래 끝 y, 보이는 면적(모자 대비)."""
    vis = pia.mask_sub(pia.alpha_mask(img), body_mask)
    if cover is not None:
        vis = pia.mask_sub(vis, pia.alpha_mask(cover))
    box = vis.getbbox()
    area = pia.count(vis) / pia.CHEF_HAT_AREA
    return (box[3] / S if box else 0), area


# ---------------------------------------------------------------- 한 장 그리기

def compose(top=None, top_mode="now", shade=False, bulge=False, pinch=False, face="default",
            filling=None, filling_mode="now", wear=None) -> tuple[Image.Image, dict]:
    """기리 한 장 (SIDE RGBA, 투명 바탕). wear = (top_dy, top_opacity, sy, sx, bulge_scale) A4 프레임."""
    info = {}
    pose = "happy" if face == "happy" else "default"
    body_key = "plain"
    if pinch:
        body_key = "pinch"
    if filling_mode == "b1":
        body_key = "bite"
    if filling_mode == "b1big":
        body_key = "bite2"
    pts = {"plain": lambda: body_outline().pts, "pinch": pinch_points,
           "bite": lambda: bite_points(bite_center("bite"))[0],
           "bite2": lambda: bite_points(bite_center("bite2"))[0]}[body_key]()
    bmask, inner = body_masks_cached(body_key)

    back_layers, front_fill, lip = [], None, None
    if filling:
        if filling_mode == "now":
            f = filling_now(filling)
        elif filling_mode == "outline":
            f = filling_outlined(filling_now(filling))
        elif filling_mode == "b2":
            f = filling_b2(filling)
            lip = lip_layer()
        elif filling_mode == "b1":
            f = filling_b1(filling)
        elif filling_mode == "b1big":
            f = filling_b1(filling, big=True)
        elif filling_mode == "b3":
            f = filling_b3(filling)
        if filling_mode == "b3":
            front_fill = f
        else:
            back_layers.append(f)
            bottom, area = filling_numbers(f, bmask, lip)
            info["fill_bottom"], info["fill_area"] = bottom, area
        if filling_mode == "b3":
            vis = pia.alpha_mask(f)
            info["fill_area"] = pia.count(pia.mask_sub(vis, pia.alpha_mask(scarf_layer()))) / pia.CHEF_HAT_AREA
            info["fill_bottom"] = vis.getbbox()[3] / S

    top_img, top_back = None, None
    if top:
        if top == "hachimaki" and top_mode == "a3":
            top_img, top_back = hachimaki_split()
        elif top == "hachimaki" and pinch:
            top_img = hachimaki_pinched(inner)
        else:
            top_img = top_layer(top)
    if top_back is not None:
        back_layers.append(top_back)

    dy, opacity, sy, sx, bscale = wear or (0, 1, 1, 1, 1)
    if top_img is not None and shade:
        sh, low = shade_layer(top_img, inner)
        info["shade_low"] = low
        top_img = top_img.copy()
        base_top = Image.new("RGBA", top_img.size)
        base_top.alpha_composite(sh)
        base_top.alpha_composite(top_img)
        top_img = base_top               # 그늘은 아이템 PNG에 구워 넣는다 (문서 A2)
    if top and bulge and top in A1:
        info["bulge"] = [b[2] for b in bulge_shapes(top)]

    shadow = layer(giri.shadow())
    body = Image.new("RGBA", (SIDE, SIDE))
    for b in back_layers:
        body.alpha_composite(b)
    base = base_layer(pts, pose, with_scarf=(front_fill is None))
    # 그림자는 squash를 받지 않으므로 따로 둔다: base에서 그림자를 빼기 위해 그림자 없는 본체를 그린다
    body.alpha_composite(base)
    if front_fill is not None:
        body.alpha_composite(front_fill)
        body.alpha_composite(scarf_layer())
    if lip is not None:
        body.alpha_composite(lip)
    if top and bulge and top in A1:
        body.alpha_composite(bulge_layer(top, bscale))
    if top_img is not None:
        t = top_img
        if dy or opacity < 1:
            t = Image.new("RGBA", top_img.size)
            t.alpha_composite(top_img, (0, round(dy * S)))
            t.putalpha(t.getchannel("A").point(lambda v: round(v * opacity)))
        body.alpha_composite(t)
    body.alpha_composite(face_layer(face))
    if face == "happy":
        body.alpha_composite(sparkles_layer())
    if (sy, sx) != (1, 1):
        cx, cy = P((150, 350))
        # 축 (150, 350)으로 가로 sx, 세로 sy
        body = body.transform(body.size, Image.AFFINE, (1 / sx, 0, cx - cx / sx, 0, 1 / sy, cy - cy / sy),
                              resample=Image.BICUBIC)
    out = Image.new("RGBA", (SIDE, SIDE))
    out.alpha_composite(shadow)
    out.alpha_composite(body)
    return out, info


# ---------------------------------------------------------------- 시트

class Sheet:
    def __init__(self, cols: int, rows: int, cell_w: int, cell_h: int, row_label_w: int, title: str,
                 label_h: int = 34, caption_h: int = 0, pad: int = 14, top_h: int = 56, note: str = ""):
        self.c, self.r = cols, rows
        self.cw, self.ch = cell_w, cell_h
        self.rl, self.lh, self.caph, self.pad, self.top = row_label_w, label_h, caption_h, pad, top_h
        self.W = row_label_w + cols * (cell_w + pad) + pad
        self.H = top_h + rows * (label_h + cell_h + caption_h + pad) + pad + (28 if note else 0)
        self.img = Image.new("RGB", (self.W, self.H), PAGE)
        self.d = ImageDraw.Draw(self.img)
        self.d.text((pad, 14), title, fill=INK, font=font(24))
        if note:
            self.d.text((pad, self.H - 30), note, fill=GREY, font=font(15))

    def origin(self, col, row):
        x = self.rl + self.pad + col * (self.cw + self.pad)
        y = self.top + row * (self.lh + self.ch + self.caph + self.pad)
        return x, y

    def row_label(self, row, text, sub=""):
        x, y = self.origin(0, row)
        self.d.text((self.pad, y + self.lh + 8), text, fill=INK, font=font(20))
        if sub:
            self.d.text((self.pad, y + self.lh + 36), sub, fill=GREY, font=font(14))

    def label(self, col, row, text, size=17):
        x, y = self.origin(col, row)
        f = font(size)
        while self.d.textlength(text, font=f) > self.cw and size > 11:
            size -= 1
            f = font(size)
        self.d.text((x, y + 6), text, fill=INK, font=f)

    def caption(self, col, row, text):
        if not self.caph:
            return
        x, y = self.origin(col, row)
        f = font(13)
        size = 13
        while self.d.textlength(text, font=f) > self.cw and size > 9:
            size -= 1
            f = font(size)
        self.d.text((x, y + self.lh + self.ch + 3), text, fill=GREY, font=f)

    def paste(self, col, row, img: Image.Image, dx=0, dy=0):
        x, y = self.origin(col, row)
        self.img.paste(img, (x + dx, y + self.lh + dy), img if img.mode == "RGBA" else None)

    def blank(self, col, row, text):
        x, y = self.origin(col, row)
        self.d.rounded_rectangle((x, y + self.lh, x + self.cw, y + self.lh + self.ch), radius=10, fill=NA_FILL)
        f = font(15)
        for i, line in enumerate(text.split("\n")):
            w = self.d.textlength(line, font=f)
            self.d.text((x + (self.cw - w) / 2, y + self.lh + self.ch / 2 - 12 + i * 22), line, fill=GREY, font=f)

    def save(self, name: str, dpi: int = 72):
        path = OUT / name
        self.img.save(path, optimize=True, dpi=(dpi, dpi))
        print("wrote", path)


def card(img: Image.Image, px_size: int) -> Image.Image:
    """투명 기리를 흰 칸 위에 px_size로."""
    g = img.resize((px_size, px_size), Image.LANCZOS)
    bg = Image.new("RGBA", (px_size, px_size), (255, 255, 255, 255))
    bg.alpha_composite(g)
    return bg


A_COLS = [("지금", {}),
          ("A1 밥이 밀려 나옴", {"bulge": True}),
          ("A2 접점 그늘", {"shade": True}),
          ("A1+A2", {"bulge": True, "shade": True}),
          ("A3 매듭 뒤로", {"top_mode": "a3"}),
          ("A5 띠 조임", {"pinch": True}),
          ("권장 (A5 조합)", {"rec": True})]
A_ROWS = ["chef_hat", "tamago", "tonkatsu_slice", "hachimaki"]


def a_cell(iid, opts):
    """(그림 또는 None, 해당 없음 문구)."""
    if opts.get("rec"):
        if iid == "hachimaki":
            opts = {"shade": True, "top_mode": "a3"}
        else:
            opts = {"bulge": True, "shade": True}
    if opts.get("bulge") and iid not in A1:
        return None, "해당 없음\n(머리띠는 A5 조임)"
    if opts.get("top_mode") == "a3" and iid != "hachimaki":
        return None, "해당 없음\n(머리띠만)"
    if opts.get("pinch") and iid != "hachimaki":
        return None, "해당 없음\n(머리띠만)"
    return compose(top=iid, **opts), ""


def a_caption(iid, info, opts):
    parts = []
    if "shade_low" in info:
        parts.append(f"그늘 얼굴 띠 최저 y {info['shade_low']:.0f}")
    if "bulge" in info:
        b = info["bulge"]
        parts.append(f"부풂 끝 y 왼 {b[0]['end'][1]:.0f}·오 {b[1]['end'][1]:.0f}")
    return ", ".join(parts)


def sheet_a(small: bool):
    if small:
        big, tiny = 240, 128           # 120pt, 64pt @2x
        cw = big + 12 + tiny
        sh = Sheet(len(A_COLS), len(A_ROWS), cw, big, 150,
                   "시트 A 작게: 머리 아이템 · 각 칸 왼쪽 120pt, 오른쪽 64pt (2배 해상도, 144dpi)", caption_h=0,
                   note="미리보기 앱에서 '실제 크기'로 보면 휴대폰 화면의 크기와 비슷하다. 흰 밥, 기본 표정.")
    else:
        big = 240
        sh = Sheet(len(A_COLS), len(A_ROWS), big, big, 150, "시트 A: 머리 아이템 착용 후보 (기리 240px, 흰 밥, 기본 표정)",
                   caption_h=20, note="권장 = 문서 A5: 음식·모자는 A1+A2(모자 부풂 h 4), 머리띠는 A2+A3. 조임은 시제로만 비교.")
    for r, iid in enumerate(A_ROWS):
        sh.row_label(r, NAMES_TOP[iid], iid)
        for c, (title, opts) in enumerate(A_COLS):
            sh.label(c, r, title)
            res, why = a_cell(iid, dict(opts))
            if res is None:
                sh.blank(c, r, why)
                continue
            img, info = res
            sh.paste(c, r, card(img, big))
            if small:
                sh.paste(c, r, card(img, tiny), dx=big + 12, dy=big - tiny)
            else:
                sh.caption(c, r, a_caption(iid, info, opts))
                if c == 1 or c == 3:
                    for b in info.get("bulge", []):
                        print(f"  A1 {iid} {b['side']}: C ({b['C'][0]:.1f}, {b['C'][1]:.1f}) L {b['L']:.1f} 끝 "
                              f"({b['end'][0]:.1f}, {b['end'][1]:.1f})")
        print(iid, flush=True)
    sh.save("item-wear-A-small.png" if small else "item-wear-A.png", dpi=144 if small else 72)


B_COLS = [("지금", "now"), ("외곽선만 굵게", "outline"), ("B1 베어 문 자리", "b1"),
          ("B1' 볼 피함 + B2 크기", "b1big"), ("B2 키움 + 밥 깃", "b2"), ("B3 김 위", "b3")]
B_ROWS = ["umeboshi", "ebiten", "shake"]


def b_caption(mode, info):
    parts = []
    if "fill_bottom" in info:
        parts.append(f"아래 끝 y {info['fill_bottom']:.0f}")
    if "fill_area" in info:
        parts.append(f"면적 {info['fill_area']:.0%}")
    if mode == "b2":
        parts.append(f"깃–볼 {ellipse_distance(lip_shape()[2]) - 3:.1f}")
    if mode in ("b1", "b1big"):
        arc = bite_edge("bite2" if mode == "b1big" else "bite")
        parts.append(f"자국–볼 {ellipse_distance(arc) - 3:.1f}")
    return ", ".join(parts)


def sheet_b(small: bool):
    if small:
        big, tiny = 240, 128
        cw = big + 12 + tiny
        sh = Sheet(len(B_COLS), len(B_ROWS), cw, big, 130,
                   "시트 B 작게: 속재료 · 각 칸 왼쪽 120pt, 오른쪽 64pt (2배 해상도, 144dpi)",
                   note="미리보기 앱에서 '실제 크기'로 보면 휴대폰 화면의 크기와 비슷하다. 흰 밥, 기본 표정, 머리 아이템 없음.")
    else:
        big = 300
        sh = Sheet(len(B_COLS), len(B_ROWS), big, big, 130, "시트 B: 속재료 착용 후보 (기리 300px, 흰 밥, 기본 표정, 머리 아이템 없음)",
                   caption_h=20, note="아래 끝 y = 보이는 부분 아래 끝(빨강 계열 206 이하), 면적 = 보이는 면적 ÷ 기본 모자, "
                                      "깃·자국–볼 = 외곽선 반 굵기를 뺀 거리(6 이상). B1 = 문서 값 그대로, "
                                      "B1' = 자국을 바깥으로 6 옮겨 볼을 피하고 재료를 B2 크기·외곽선 6으로.")
    for r, iid in enumerate(B_ROWS):
        sh.row_label(r, NAMES_FILL[iid], iid)
        for c, (title, mode) in enumerate(B_COLS):
            sh.label(c, r, title)
            img, info = compose(filling=iid, filling_mode=mode)
            sh.paste(c, r, card(img, big))
            if small:
                sh.paste(c, r, card(img, tiny), dx=big + 12, dy=big - tiny)
            else:
                sh.caption(c, r, b_caption(mode, info))
                print(f"  {iid} {mode}: {b_caption(mode, info)}")
        print(iid, flush=True)
    sh.save("item-wear-B-small.png" if small else "item-wear-B.png", dpi=144 if small else 72)


def sheet_combo():
    rows = [("권장", "A1+A2 + B2 밥 깃", "b2"), ("사용자 안", "A1+A2 + B1 베어 문 자리", "b1"),
            ("사용자 안 (변형)", "A1+A2 + B1' (볼 피함·B2 크기)", "b1big")]
    faces = [("기본", "default"), ("기쁨", "happy"), ("미안", "sorry")]
    big, mid, tiny = 280, 120, 64
    sh = Sheet(4, len(rows), big, big, 190, "착용 조합: 달걀말이 + 우메보시 (흰 밥)",
               note="오른쪽 칸은 같은 기본 표정을 120pt·64pt로 (1배 해상도, 72dpi).")
    for r, (name, sub, mode) in enumerate(rows):
        sh.row_label(r, name, sub)
        for c, (title, face) in enumerate(faces):
            sh.label(c, r, f"{title} 표정")
            img, _ = compose(top="tamago", shade=True, bulge=True, face=face, filling="umeboshi", filling_mode=mode)
            sh.paste(c, r, card(img, big))
            if face == "default":
                keep = img
        sh.label(3, r, "작게 120pt · 64pt")
        sh.paste(3, r, card(keep, mid), dy=big - mid)
        sh.paste(3, r, card(keep, tiny), dx=mid + 16, dy=big - tiny)
        print(name, flush=True)
    sh.save("item-wear-combo.png")


# ---- A4: wear 마커 (0.3초 = 18프레임, 60fps) ----

def bezier_ease(x, h1, h2):
    """3차 베지어 곡선 (0,0) h1 h2 (1,1)에서 진행 x의 값."""
    lo, hi = 0.0, 1.0
    for _ in range(50):
        t = (lo + hi) / 2
        bx = 3 * (1 - t) ** 2 * t * h1[0] + 3 * (1 - t) * t * t * h2[0] + t ** 3
        if bx < x:
            lo = t
        else:
            hi = t
    t = (lo + hi) / 2
    return 3 * (1 - t) ** 2 * t * h1[1] + 3 * (1 - t) * t * t * h2[1] + t ** 3


EASE = {"in": ((0.42, 0), (1, 1)), "out": ((0, 0), (0.58, 1)), "inout": ((0.42, 0), (0.58, 1)), "linear": ((0, 0), (1, 1))}


def track(keys, f):
    """keys = [(프레임, 값(튜플 가능), 다음 구간 곡선)]."""
    if f <= keys[0][0]:
        return keys[0][1]
    for (f0, v0, e), (f1, v1, _) in zip(keys, keys[1:]):
        if f0 <= f <= f1:
            k = bezier_ease((f - f0) / (f1 - f0), *EASE[e])
            if isinstance(v0, tuple):
                return tuple(a + (b - a) * k for a, b in zip(v0, v1))
            return v0 + (v1 - v0) * k
    return keys[-1][1]


def wear_at(f):
    dy = track([(0, -12, "in"), (7, 0, "linear")], f)
    op = track([(0, 0.0, "linear"), (4, 1.0, "linear")], f)
    sy, sx = track([(0, (100, 100), "linear"), (7, (100, 100), "out"), (11, (94, 105), "inout"),
                    (15, (101.5, 99.5), "in"), (18, (100, 100), "linear")], f)
    bs = track([(0, 0.0, "linear"), (7, 0.0, "out"), (11, 1.15, "inout"), (15, 1.0, "linear")], f)
    return dy, op, sy / 100, sx / 100, bs


def sheet_a4():
    frames = [0, 4, 7, 9, 11, 15, 18]
    rows = [("tamago", False), ("tamago", True), ("chef_hat", False), ("chef_hat", True)]
    size = 240
    sh = Sheet(len(frames), len(rows), size, size, 170, "A4 착용 순간 (wear 0.3초 = 18프레임, 60fps) · 120pt 2배 해상도",
               caption_h=20, note="프레임 값: top 세로 -12→0 (0~7, easeIn), 불투명도 0→100 (0~4), squash 세로/가로 "
                                  "100 → 94/105 (11) → 101.5/99.5 (15) → 100 (18), 부풂 0 → 115% (11) → 100% (15).")
    for r, (iid, rec) in enumerate(rows):
        sh.row_label(r, NAMES_TOP[iid], "A1+A2 켬" if rec else "지금 그림 (A1·A2 없음)")
        for c, f in enumerate(frames):
            sh.label(c, r, f"프레임 {f} ({f / 60:.3f}초)")
            w = wear_at(f)
            img, _ = compose(top=iid, shade=rec, bulge=rec, wear=w)
            sh.paste(c, r, card(img, size))
            cap = f"위치 {abs(w[0]) * (-1 if w[0] < -0.05 else 1):.1f}, 불투명 {w[1]:.0%}, {w[2] * 100:.1f}/{w[3] * 100:.1f}"
            if rec and iid in A1:
                cap += f", 부풂 {w[4]:.0%}"
            sh.caption(c, r, cap)
        print(iid, rec, flush=True)
    sh.save("item-wear-A4.png", dpi=144)


SHEETS = {"A": lambda: sheet_a(False), "A-small": lambda: sheet_a(True), "B": lambda: sheet_b(False),
          "B-small": lambda: sheet_b(True), "combo": sheet_combo, "A4": sheet_a4}


def main() -> int:
    names = sys.argv[1:] or list(SHEETS)
    OUT.mkdir(parents=True, exist_ok=True)
    pts, angles = bite_points()
    print("B1 자국 각도", [f"{a:.1f}" for a in angles],
          "자국–볼(외곽선 반 굵기 뺌) %.1f" % (ellipse_distance(bite_edge()) - 3),
          "가장 깊은 점 x %.1f" % max(x for x, _ in bite_edge()))
    for n in names:
        SHEETS[n]()
    return 0


if __name__ == "__main__":
    sys.exit(main())
