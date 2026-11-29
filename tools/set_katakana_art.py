#!/usr/bin/env python3
"""가타카나 단어 데이터에 단어 그림 이름 `art`를 적는다 (스티커 겸용 그림, docs/design/home-map.md 12.6 C).

  python3 tools/set_katakana_art.py            # 확정 그림이 있는 단어만
  python3 tools/set_katakana_art.py --check    # 바뀔 것이 있으면 1로 끝난다(쓰지 않음)

- tools/word_art_katakana.json의 단어(kana)마다, 확정 그림 docs/design/word-art/source/word-{name}.png가 있으면
  KanaTrip/Resources/katakana_scenes.json의 같은 표기 단어에 "art": name을 단다. 그림이 없는 단어에는 달지 않는다
  (앱이 에셋으로 판단하지만, 지도 스티커 고르기(build_map.py)와 맞추려고 그림이 있는 단어만 단다).
- 파일 모양(들여쓰기 2)은 그대로 둔다. 표준 라이브러리만 쓴다.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIST = ROOT / "tools" / "word_art_katakana.json"
SCENES = ROOT / "KanaTrip" / "Resources" / "katakana_scenes.json"
SOURCE = ROOT / "docs" / "design" / "word-art" / "source"


def main() -> int:
    want = {w["kana"]: w["name"] for w in json.loads(LIST.read_text())["words"]
            if (SOURCE / f"word-{w['name']}.png").exists()}
    raw = SCENES.read_text()
    data = json.loads(raw)
    found = set()
    for scene in data["scenes"]:
        for step in scene["steps"]:
            for i, word in enumerate(step["words"]):
                if word["text"] in want:
                    found.add(word["text"])
                    if word.get("art") != want[word["text"]]:
                        # art는 단어의 마지막 키로 둔다(히라가나 데이터와 같은 자리).
                        step["words"][i] = {**{k: v for k, v in word.items() if k != "art"}, "art": want[word["text"]]}
    missing = set(want) - found
    if missing:
        print(f"장면 데이터에 없는 단어: {sorted(missing)}")
        return 2
    out = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    if "--check" in sys.argv:
        return 0 if out == raw else 1
    SCENES.write_text(out)
    print(f"art를 단 단어 {len(want)}개: {', '.join(f'{k}={v}' for k, v in want.items())}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
