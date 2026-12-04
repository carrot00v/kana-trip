#!/usr/bin/env python3
"""docs/content/kana-read-hints.md의 표(2번 히라가나, 3번 가타카나)를 앱 데이터
KanaTrip/Resources/kana_read_hints.json으로 옮기고 글자 수(22자 이내)를 센다.

  python3 tools/build_kana_read_hints.py

새 글자 화면(N1)의 외우는 힌트 한 줄 전용이다. 쓰기 포인트(hiragana_tips.json, katakana_tips.json)와 섞지 않는다.
표준 라이브러리만 쓴다. 46자씩 다 있고 22자 이내면 0, 아니면 1로 끝난다.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOC = ROOT / "docs" / "content" / "kana-read-hints.md"
OUT = ROOT / "KanaTrip" / "Resources" / "kana_read_hints.json"
LIMIT = 22
BASIC = {
    "hiragana": "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん",
    "katakana": "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン",
}


def main() -> int:
    section = None
    hints: dict[str, dict[str, str]] = {"hiragana": {}, "katakana": {}}
    for line in DOC.read_text(encoding="utf-8").splitlines():
        if line.startswith("## 2."):
            section = "hiragana"
        elif line.startswith("## 3."):
            section = "katakana"
        elif line.startswith("## "):
            section = None
        if section is None or not line.startswith("|"):
            continue
        cells = [c.strip() for c in line.strip("|").split("|")]
        if len(cells) < 3 or cells[0] in ("글자",) or set(cells[0]) <= set("-"):
            continue
        hints[section][cells[0]] = cells[2]
    problems = []
    for script, chars in BASIC.items():
        missing = [c for c in chars if c not in hints[script]]
        if missing:
            problems.append(f"{script} 빠짐: {' '.join(missing)}")
        for char, text in hints[script].items():
            if len(text) > LIMIT:
                problems.append(f"{char}: {len(text)}자 > {LIMIT}자 \"{text}\"")
    data = {
        "comment": "새 글자 화면(N1)의 외우는 힌트 한 줄 (docs/content/kana-read-hints.md 2·3번, 22자 이내). "
                   "tools/build_kana_read_hints.py가 문서에서 옮긴다. 쓰기 포인트(*_tips.json)와 섞지 않는다.",
        "hints": {**hints["hiragana"], **hints["katakana"]},
    }
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    longest = max(len(t) for t in data["hints"].values())
    print(f"힌트 {len(data['hints'])}개, 가장 긴 것 {longest}자 → {OUT.relative_to(ROOT)}")
    for p in problems:
        print("문제:", p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
