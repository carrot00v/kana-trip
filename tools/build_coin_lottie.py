#!/usr/bin/env python3
"""C2 2장(받은 것)의 동전 Lottie를 만든다 (docs/design/scene-done-split.md 6.1, 6.2).

  python3 tools/build_coin_lottie.py

- 출력: KanaTrip/Resources/coin_pop.lottie.json. 192×192(화면 64pt의 3배), 60fps, 30프레임(0.5초), 한 번 재생.
- 표준 라이브러리만 쓴다. 벡터 셰이프만(이미지 레이어 없음). 표현식·효과·마스크·매트·트림은 쓰지 않는다
  (lottie-ios와 lottie-android 공통 기능만, word-art.md 6.1과 같은 원칙).
- 레이어 이름 `accent`(동전 면), `outline`(테두리), `accentFg`(안쪽 고리, ¥), `accentText`(뿅 선).
  앱이 `accent.**.Color` 등에 지금 스킨·모드의 색을 넣는다. 파일 안의 색은 기본 스킨 라이트 값(앱이 덮어쓴다).
- 회전은 가로 크기(scaleX = |cos θ|)로 표현한다. θ는 표의 프레임마다 π/2씩 나아가고(뒤로 갈수록 느려짐),
  사이 프레임은 1프레임 간격으로 샘플링한다. 앞·뒷면은 ¥ 묶음의 불투명도 유지 키프레임으로 바꾼다(뒷면은 ¥만 없다).
- 전체 크기·y·불투명도는 부모 없는 각 색 레이어에 같은 값으로 넣는다. Lottie 부모 연결은 불투명도를 물려주지 않고,
  레이어마다 scaleX를 따로 곱하면 되므로 부모 널 레이어를 두어 위치·전체 크기만 물려준다.
- `"kt": {"loop": false, "still": 30}`, 마커 `still` = 30(마지막 프레임, 앞면·크기 100).
"""

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "KanaTrip" / "Resources" / "coin_pop.lottie.json"

# MARK: 6.1 모양 (캔버스 단위. 화면 pt × 3)

SCALE = 3                 # 캔버스 / 화면
CANVAS = 192              # 화면 64pt
CENTER = CANVAS / 2
COIN_DIAMETER = 144       # 화면 48
RIM_WIDTH = 6             # 화면 2, 레이어 outline
RING_DIAMETER = 116
RING_WIDTH = 4
RING_OPACITY = 40         # accentFg 40%
YEN_HEIGHT = 60
YEN_WIDTH_STROKE = 9      # 화면 3, 끝 둥근 선
BURST_ANGLES = (45, 135, 225, 315)
BURST_WIDTH = 6           # 화면 2

# 파일 안의 기본 색(기본 스킨 라이트). 앱이 값 공급자로 덮어쓴다.
DEFAULT_COLORS = {
    "accent": "#4A3426",
    "accentFg": "#FFF8EC",
    "accentText": "#4A3426",
    "outline": "#4A3426",
}

# MARK: 6.2 프레임 (60fps)

FPS = 60
FRAMES = 30
STILL = 30
# θ = (π/2) × n 이 되는 프레임. 0 → 4π(두 바퀴), 뒤로 갈수록 느려진다.
THETA_FRAMES = [0, 2, 4, 6, 8, 11, 14, 17, 20]
# 보이는 면이 바뀌는 프레임(scaleX 0을 지남): 앞 → 뒤, 뒤 → 앞, …
FACE_SWITCH_FRAMES = [2, 6, 11, 17]
# 전체 크기(%): (프레임, 값, 다음 키프레임까지의 이징)
OVERALL_SCALE = [(0, 60, "easeOut"), (8, 100, "hold"), (20, 100, "easeOut"), (24, 118, "easeInOut"),
                 (27, 94, "easeOut"), (30, 100, None)]
# y(화면 pt, 기준 위치에서. 아래가 +)
OFFSET_Y = [(0, 12, "easeOut"), (14, -8, "hold"), (20, -8, "easeIn"), (24, 0, None)]
# 불투명도: 0~3 선형으로 0 → 100
FADE_IN = [(0, 0, "linear"), (3, 100, None)]
# 뿅 선: 나타남 20(안쪽 반지름 26, 길이 6) → 24(34, 3), 24~27 불투명도 100 → 0 (화면 pt)
BURST_START, BURST_GROW_END, BURST_END = 20, 24, 27
BURST_FROM = (26, 6)
BURST_TO = (34, 3)

EASES = {
    "linear": ({"x": [0], "y": [0]}, {"x": [1], "y": [1]}),
    "easeOut": ({"x": [0], "y": [0]}, {"x": [0.58], "y": [1]}),
    "easeIn": ({"x": [0.42], "y": [0]}, {"x": [1], "y": [1]}),
    "easeInOut": ({"x": [0.42], "y": [0]}, {"x": [0.58], "y": [1]}),
}


def rgba(hex_color):
    h = hex_color.lstrip("#")
    return [round(int(h[k:k + 2], 16) / 255, 4) for k in (0, 2, 4)] + [1]


def static(value):
    return {"a": 0, "k": value}


def keyframes(points, wrap=lambda v: [v]):
    """[(프레임, 값, 이징)] → Lottie 키프레임. 이징 "hold"는 다음 키프레임까지 값을 유지한다."""
    out = []
    for t, v, ease in points:
        kf = {"t": t, "s": wrap(v)}
        if ease == "hold":
            kf["h"] = 1
        elif ease is not None:
            kf["o"], kf["i"] = EASES[ease]
        out.append(kf)
    return out


def animated(points, wrap=lambda v: [v]):
    return {"a": 1, "k": keyframes(points, wrap)}


def theta_at(frame):
    """표의 프레임 사이는 θ를 선형으로 잇는다(구간마다 π/2)."""
    if frame >= THETA_FRAMES[-1]:
        return (len(THETA_FRAMES) - 1) * math.pi / 2
    for n in range(len(THETA_FRAMES) - 1):
        a, b = THETA_FRAMES[n], THETA_FRAMES[n + 1]
        if a <= frame <= b:
            return (n + (frame - a) / (b - a)) * math.pi / 2
    return 0.0


def flip_scale():
    """레이어 크기 [scaleX, 100, 100]. 프레임 0~20은 1프레임마다, 그 뒤는 100."""
    points = []
    for f in range(0, THETA_FRAMES[-1] + 1):
        sx = round(abs(math.cos(theta_at(f))) * 100, 2)
        points.append((f, sx, "linear" if f < THETA_FRAMES[-1] else None))
    return animated(points, wrap=lambda v: [v, 100, 100])


def layer_transform(flips):
    ks = {
        "o": animated(FADE_IN),
        "r": static(0),
        "p": static([0, 0, 0]),
        "a": static([0, 0, 0]),
        "s": flip_scale() if flips else static([100, 100, 100]),
    }
    return ks


def shape_tr(opacity=None):
    return {"ty": "tr", "p": static([0, 0]), "a": static([0, 0]), "s": static([100, 100]), "r": static(0),
            "o": opacity or static(100), "sk": static(0), "sa": static(0)}


def ellipse(diameter):
    return {"ty": "el", "nm": "circle", "p": static([0, 0]), "s": static([diameter, diameter])}


def fill(color):
    return {"ty": "fl", "nm": "fill", "c": static(rgba(color)), "o": static(100), "r": 1}


def stroke(color, width, opacity=100):
    return {"ty": "st", "nm": "stroke", "c": static(rgba(color)), "o": static(opacity), "w": static(width),
            "lc": 2, "lj": 2}


def path(points):
    """열린 직선 경로."""
    zeros = [[0, 0] for _ in points]
    return {"ty": "sh", "nm": "path", "ks": static({"i": zeros, "o": zeros, "v": points, "c": False})}


def yen_paths():
    """¥: V자 두 획 + 세로 한 줄 + 가로 두 줄. 높이 YEN_HEIGHT, 가운데 기준."""
    top, bottom = -YEN_HEIGHT / 2, YEN_HEIGHT / 2
    join = top + YEN_HEIGHT * 0.45     # V가 만나는 곳
    arm = YEN_HEIGHT * 0.36            # V 팔의 가로 폭
    bar = YEN_HEIGHT * 0.28            # 가로 줄 반폭
    bar1 = join + YEN_HEIGHT * 0.13
    bar2 = join + YEN_HEIGHT * 0.32
    r = lambda v: round(v, 2)  # noqa: E731
    return [
        path([[r(-arm), r(top)], [0, r(join)], [r(arm), r(top)]]),
        path([[0, r(join)], [0, r(bottom)]]),
        path([[r(-bar), r(bar1)], [r(bar), r(bar1)]]),
        path([[r(-bar), r(bar2)], [r(bar), r(bar2)]]),
    ]


def face_opacity():
    """¥ 묶음 불투명도: 앞면 100, 뒷면 0. 0을 지나는 프레임에서 바꾼다(유지 키프레임)."""
    points, front = [(0, 100, "hold")], True
    for f in FACE_SWITCH_FRAMES:
        front = not front
        points.append((f, 100 if front else 0, "hold"))
    points[-1] = (points[-1][0], points[-1][1], None)
    return animated(points)


def shape_layer(ind, name, shapes, ks, parent=None, ip=0, op=FRAMES + 1):
    layer = {"ddd": 0, "ind": ind, "ty": 4, "nm": name, "sr": 1, "ks": ks, "ao": 0, "shapes": shapes,
             "ip": ip, "op": op, "st": 0, "bm": 0}
    if parent is not None:
        layer["parent"] = parent
    return layer


def null_layer(ind, name):
    """위치(y 오름·착지)와 전체 크기를 자식 레이어에 물려준다."""
    ks = {
        "o": static(0),
        "r": static(0),
        "p": animated(OFFSET_Y, wrap=lambda y: [CENTER, CENTER + y * SCALE, 0]),
        "a": static([0, 0, 0]),
        "s": animated(OVERALL_SCALE, wrap=lambda s: [s, s, 100]),
    }
    return {"ddd": 0, "ind": ind, "ty": 3, "nm": name, "sr": 1, "ks": ks, "ao": 0,
            "ip": 0, "op": FRAMES + 1, "st": 0, "bm": 0}


def burst_path(angle, inner, length):
    rad = math.radians(angle)
    dx, dy = math.cos(rad), -math.sin(rad)
    a = inner * SCALE
    b = (inner + length) * SCALE
    return [[round(dx * a, 2), round(dy * a, 2)], [round(dx * b, 2), round(dy * b, 2)]]


def burst_layer(ind):
    """뿅 선 4개. 동전과 같은 y를 따르되 크기는 물려받지 않는다(부모 없음)."""
    items = []
    for angle in BURST_ANGLES:
        start = burst_path(angle, *BURST_FROM)
        end = burst_path(angle, *BURST_TO)
        zeros = [[0, 0], [0, 0]]
        ks = {"a": 1, "k": [
            {"t": BURST_START, "s": [{"i": zeros, "o": zeros, "v": start, "c": False}],
             "o": EASES["easeOut"][0], "i": EASES["easeOut"][1]},
            {"t": BURST_GROW_END, "s": [{"i": zeros, "o": zeros, "v": end, "c": False}]},
        ]}
        items.append({"ty": "sh", "nm": f"line {angle}", "ks": ks})
    items += [stroke(DEFAULT_COLORS["accentText"], BURST_WIDTH), shape_tr()]
    y_at_start = OFFSET_Y[2][1]
    ks = {
        "o": animated([(BURST_START, 100, "hold"), (BURST_GROW_END, 100, "linear"), (BURST_END, 0, None)]),
        "r": static(0),
        "p": animated([(BURST_START, y_at_start, "easeIn"), (BURST_GROW_END, 0, None)],
                      wrap=lambda y: [CENTER, CENTER + y * SCALE, 0]),
        "a": static([0, 0, 0]),
        "s": static([100, 100, 100]),
    }
    return shape_layer(ind, "accentText", [{"ty": "gr", "nm": "burst", "it": items}], ks,
                       ip=BURST_START, op=BURST_END + 1)


def build():
    parent = 5
    accent_fg = [
        {"ty": "gr", "nm": "ring", "it": [ellipse(RING_DIAMETER),
                                          stroke(DEFAULT_COLORS["accentFg"], RING_WIDTH, RING_OPACITY), shape_tr()]},
        {"ty": "gr", "nm": "yen", "it": yen_paths() + [stroke(DEFAULT_COLORS["accentFg"], YEN_WIDTH_STROKE),
                                                       shape_tr(face_opacity())]},
    ]
    layers = [
        burst_layer(1),
        shape_layer(2, "accentFg", accent_fg, layer_transform(flips=True), parent=parent),
        shape_layer(3, "outline", [{"ty": "gr", "nm": "rim", "it": [
            ellipse(COIN_DIAMETER), stroke(DEFAULT_COLORS["outline"], RIM_WIDTH), shape_tr()]}],
            layer_transform(flips=True), parent=parent),
        shape_layer(4, "accent", [{"ty": "gr", "nm": "face", "it": [
            ellipse(COIN_DIAMETER), fill(DEFAULT_COLORS["accent"]), shape_tr()]}],
            layer_transform(flips=True), parent=parent),
        null_layer(parent, "coin"),
    ]
    return {
        "v": "5.7.0", "fr": FPS, "ip": 0, "op": FRAMES, "w": CANVAS, "h": CANVAS,
        "nm": "coin_pop", "ddd": 0, "assets": [], "layers": layers,
        "markers": [{"tm": STILL, "cm": "still", "dr": 0}],
        "kt": {"loop": False, "still": STILL},
    }


def main():
    doc = build()
    OUT.write_text(json.dumps(doc, separators=(",", ":")))
    print(f"{OUT.relative_to(ROOT)}  {FRAMES}프레임 @{FPS}fps  ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
