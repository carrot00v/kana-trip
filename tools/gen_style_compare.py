#!/usr/bin/env python3
"""art-direction.md 4.2의 스타일 비교 세트를 만든다.

세 스타일(A 플랫 벡터, B 리소그래프 포스터, C 과슈 그림책) x
세 대상(앱 아이콘, 공항 정사각, 공항 배너)을 같은 시드로 뽑는다.
한 바퀴(9장)씩 돌므로 중간에 멈춰도 모든 조합을 한 장 이상 볼 수 있다.

  python3 tools/gen_style_compare.py --rounds 4
결과: docs/design/assets/compare/<스타일>-<대상>_<시드>.png
"""

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "design" / "assets" / "compare"

# 앱 콘셉트(PLAN.md 1·2번)를 그림의 느낌과 시점으로 옮긴 문장. 모든 스타일·대상에 같은 글자로 붙인다.
# "앱", "배우다", "글자", "일본어" 같은 말은 스마트폰 테두리나 글자를 불러오므로 쓰지 않는다.
CONCEPT = "The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go."

STYLES = {
    "a": (
        "Flat vector illustration with a clean, modern look. Simple geometric shapes, smooth clean edges, no outlines, flat color fills with at most one soft shade per shape, gently rounded corners. Limited color palette of deep indigo blue, soft sky blue, warm cream, muted vermilion, sand beige and light gray. Calm, friendly, uncluttered composition with generous empty space.",
        "Pure illustration with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Plain smooth surfaces, no photorealism, no 3D rendering, no grain texture, no bright pure green, no bright pure red.",
        "deep indigo blue", "warm cream", "soft sky blue",
    ),
    "b": (
        "Mid-century Japanese travel poster style illustration with a risograph print look. Bold simplified shapes printed in four flat inks: deep indigo, muted vermilion, mustard yellow and off-white paper. Fine grain texture, slight ink misregistration, strong clear silhouettes, calm balanced composition.",
        "Pure picture with no typography: no text, no title, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no stamps, no watermark, no signature, no border frame, no margin. Every sign, board, banner, curtain and lantern is completely blank. No photorealism, no 3D rendering, no bright pure green, no bright pure red.",
        "deep indigo", "off-white", "soft sky blue",
    ),
    "c": (
        "Soft gouache and watercolor picture book illustration. Hand-painted look with gentle visible brush texture and softly blended edges. Muted calm colors: dusty indigo, pale sky blue, warm cream, soft vermilion, sand beige and pale sage. Warm late afternoon light, cozy and quiet mood, simple shapes.",
        "Pure painting with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Background color fills the whole canvas, no white paper border, no photorealism, no 3D rendering, no bright pure green, no bright pure red.",
        "dusty indigo", "warm cream", "pale sky blue",
    ),
}


def bodies(style: str) -> dict:
    _, _, bg, stroke, sky = STYLES[style]
    icon_extra = "No border, no frame, no drawn rounded corners, no drop shadow." if style == "a" else "No drawn rounded corners, no drop shadow."
    icon = (f"App icon artwork. A solid {bg} background fills the entire square edge to edge. In the center, one thick {stroke} brush stroke curves downward and finishes with a small round loop at its end, like a single handwritten pen stroke. Behind the upper right of the stroke sits a {'small ' if style == 'a' else ''}{'soft' if style == 'c' else 'muted'} vermilion circle like a rising sun. The motif stays inside the central seventy percent of the square with even margins on all sides. Bold and simple, readable at a very small size. {icon_extra}")
    square = ("Single object spot illustration. A white passenger airplane seen from the side, climbing gently toward the upper right, with deep indigo windows and tail. One object only, large and centered, a simple silhouette that is still recognizable when shrunk to a tiny thumbnail. "
              f"A solid {sky} background fills the entire square, with two small simple cream clouds.")
    if style == "b":
        banner = "Wide panoramic scene. A passenger airplane descending over a calm bay toward a Japanese airport runway, a distant mountain silhouette and a large pale sun behind it, the airport terminal as a long low building in the foreground. No people. All important elements sit in the middle horizontal band of the image; the top and bottom edges show only sky and ground."
    else:
        light = " in warm afternoon light" if style == "c" else ""
        sky_word = "a pale sky" if style == "c" else "a soft sky blue sky"
        belt = "a baggage carousel" if style == "c" else "a gray baggage carousel"
        quiet = "A quiet Japanese airport arrival hall" if style == "c" else "A quiet, bright Japanese airport arrival hall"
        banner = (f"Wide panoramic scene. {quiet}{light}. Tall glass windows on the right show a white passenger airplane parked outside under {sky_word}. In the left foreground, a single cream suitcase rides on {belt}. Overhead signboards are plain blank {bg.removesuffix(' blue')} rectangles. No people. All important elements sit in the middle horizontal band of the image; the top and bottom edges show only ceiling, sky and floor.")
    return {"app-icon": (icon, 1024, 1024), "scene01-square": (square, 1024, 1024), "scene01-banner": (banner, 1536, 640)}


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--rounds", type=int, default=4)
    p.add_argument("--first-seed", type=int, default=101)
    a = p.parse_args()
    for r in range(a.rounds):
        seed = a.first_seed + r
        for style, (prefix, avoid, *_) in STYLES.items():
            for target, (body, w, h) in bodies(style).items():
                name = f"{style}-{target}"
                if (OUT / f"{name}_{seed}.png").exists():
                    continue
                cmd = [sys.executable, str(ROOT / "tools" / "gen_image.py"), f"{prefix} {CONCEPT} {body} {avoid}",
                       "--name", name, "--seed", str(seed), "--width", str(w), "--height", str(h), "--out", str(OUT)]
                print(f"[{r + 1}/{a.rounds}] {name} seed={seed}", flush=True)
                subprocess.run(cmd, check=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
