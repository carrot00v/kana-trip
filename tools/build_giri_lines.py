#!/usr/bin/env python3
"""기리 대사 문서의 표를 앱 데이터로 옮긴다 (giri-lines.md 9.1·12.7·13, katakana-tips.md 7).

문서가 원본이다. 대사를 고치면 문서를 고치고 이 스크립트를 다시 돌린다.

docs/content/giri-lines.md
  - 3번 단어 설명 (키 = 단어 text, "기리 설명" 열)    → hiragana_scenes.json 단어의 `giri`
  - 4.1 장면 소개 (키 = 장면 id)                       → hiragana_scenes.json 장면의 `giriIntro`
  - 5.1 쓰기 포인트 (키 = 가나 한 글자)                 → hiragana_tips.json 값
  - 6.2 헷갈리는 쌍 짚기 (키 = 두 글자)                 → confusable_pairs.json `giri.{두 글자}`
  - 12.1 대사용 짧은 이름 (id, `giriName` 열)          → katakana_scenes.json 장면·단계의 `giriName`
  - 12.2 장면 소개                                     → katakana_scenes.json 장면의 `giriIntro`
  - 12.4.* 단어 설명                                   → katakana_scenes.json 단어의 `giri`
  - 12.5 헷갈리는 쌍 짚기 (가타카나 24쌍)               → confusable_pairs.json `giri.{두 글자}`
  - 13 읽기 규칙 카드 (카드 id, `giri`·`giriWord` 열)   → rule_cards.json 카드의 `giri`, `giriWord`
docs/content/katakana-tips.md
  - 2 쓰기 포인트 (키 = 가나 한 글자)                   → katakana_tips.json 값
  - 5 다른 글자 피드백 (키 = "シ→ツ")                   → confusable_pairs.json `writeHint.{シツ}`
단어 읽기 전 안내(4.2)와 오답 틀 문구(6.1)는 designer 고정 대사라 Strings.swift에 있다.
`note`는 화면에 쓰지 않지만 표기 정보 기록으로 데이터에 남긴다(9.3).
실행: python3 tools/build_giri_lines.py   (표준 라이브러리만 쓴다)
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOC = ROOT / "docs/content/giri-lines.md"
KATA_DOC = ROOT / "docs/content/katakana-tips.md"
RES = ROOT / "KanaTrip/Resources"
SCENES = RES / "hiragana_scenes.json"
KATA_SCENES = RES / "katakana_scenes.json"
TIPS = RES / "hiragana_tips.json"
KATA_TIPS = RES / "katakana_tips.json"
PAIRS = RES / "confusable_pairs.json"
CARDS = RES / "rule_cards.json"

KANA = "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん"
KATA = "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン"


def cells(line: str) -> list[str]:
    return [c.strip() for c in line.strip().strip("|").split("|")]


def tables(text: str):
    """(절 제목, 헤더, 행 목록) 표를 차례로 돌려준다."""
    lines = text.splitlines()
    heading = ""
    i = 0
    while i < len(lines):
        if lines[i].startswith("#"):
            heading = lines[i].lstrip("#").strip()
        if lines[i].startswith("|") and i + 1 < len(lines) and re.match(r"^\|[-| :]+\|$", lines[i + 1].strip()):
            header = cells(lines[i])
            rows = []
            i += 2
            while i < len(lines) and lines[i].startswith("|"):
                rows.append(cells(lines[i]))
                i += 1
            yield heading, header, rows
        else:
            i += 1


def column(header: list[str], name: str) -> int | None:
    return header.index(name) if name in header else None


def column_like(header: list[str], prefix: str) -> int | None:
    """제목이 `prefix`로 시작하는 열 ("대사용 이름 (`giriName`)" 등)."""
    return next((i for i, h in enumerate(header) if h.startswith(prefix)), None)


def collect(target: dict, heading: str, rows, k: int, say: int, key=lambda s: s) -> None:
    for row in rows:
        if len(row) <= max(k, say):
            continue
        name, value = key(row[k].strip("`")), row[say].strip()
        if name and value:
            if name in target:
                raise SystemExit(f"{heading}: 키 {name}가 두 번 나온다")
            target[name] = value


def parse(text: str) -> dict[str, dict[str, str]]:
    """giri-lines.md의 표. 히라가나(3, 4.1, 5.1, 6.2)와 가타카나(12.1, 12.2, 12.4, 12.5), 규칙 카드(13)."""
    out = {name: {} for name in ("words", "intros", "tips", "pairs",
                                 "kata_names", "kata_intros", "kata_words", "kata_pairs", "card_giri", "card_word")}
    for heading, header, rows in tables(text):
        k = column(header, "키")
        # 장면 소개 표(4.1, 12.2)는 2026-12-02부터 키 열 이름이 "장면 id"다.
        if k is None and heading.startswith(("4.1", "12.2")):
            k = column(header, "장면 id")
        if heading.startswith("13.") and (k := column(header, "카드 id")) is not None:
            if (say := column_like(header, "카드 대사")) is not None:
                collect(out["card_giri"], heading, rows, k, say)
            if (say := column_like(header, "규칙 첫 단어 안내")) is not None:
                collect(out["card_word"], heading, rows, k, say)
            continue
        if heading.startswith("12.1") and (k := column(header, "id")) is not None:
            if (say := column_like(header, "대사용 이름")) is not None:
                collect(out["kata_names"], heading, rows, k, say)
            continue
        if k is None:
            continue
        if heading.startswith("3.") and (say := column(header, "기리 설명")) is not None:
            target = "words"
        elif heading.startswith("4.1") and (say := column(header, "대사")) is not None:
            target = "intros"
        elif heading.startswith("5.1") and (say := column(header, "대사")) is not None:
            target = "tips"
        elif heading.startswith("6.2") and (say := column(header, "대사")) is not None:
            target = "pairs"
        elif heading.startswith("12.2") and (say := column(header, "대사")) is not None:
            target = "kata_intros"
        elif heading.startswith("12.4.") and (say := column(header, "기리 설명")) is not None:
            target = "kata_words"
        elif heading.startswith("12.5") and (say := column(header, "대사")) is not None:
            target = "kata_pairs"
        else:
            continue
        collect(out[target], heading, rows, k, say)
    return out


def parse_katakana_tips(text: str) -> tuple[dict[str, str], dict[str, str]]:
    """katakana-tips.md 2번(쓰기 포인트)과 5번(다른 글자 피드백, 키 "シ→ツ" → "シツ")."""
    tips, hints = {}, {}
    for heading, header, rows in tables(text):
        say = column(header, "대사")
        if say is None:
            continue
        if heading.startswith("2.") and (k := column(header, "키")) is not None:
            collect(tips, heading, rows, k, say)
        elif heading.startswith("5.") and (k := column_like(header, "키")) is not None:
            collect(hints, heading, rows, k, say, key=lambda s: s.replace("→", "").replace(" ", ""))
    return tips, hints


def write(path: Path, data, indent: int = 2) -> None:
    path.write_text(json.dumps(data, ensure_ascii=False, indent=indent) + "\n", encoding="utf-8")


def place_after_name(entry: dict, fields: dict[str, str | None]) -> dict:
    """`fields`를 `name` 바로 뒤에 둔다. 값이 None이면 뺀다."""
    rebuilt = {}
    for key, value in entry.items():
        if key in fields:
            continue
        rebuilt[key] = value
        if key == "name":
            rebuilt.update({k: v for k, v in fields.items() if v is not None})
    return rebuilt


def build_scenes(path: Path, words: dict, intros: dict, names: dict, missing: list[str], label: str) -> None:
    data = json.loads(path.read_text(encoding="utf-8"))
    for i, scene in enumerate(data["scenes"]):
        fields = {"giriName": names.get(scene["id"]), "giriIntro": intros.get(scene["id"])}
        data["scenes"][i] = scene = place_after_name(scene, fields)
        if scene["id"] not in intros:
            missing.append(f"{label} giriIntro {scene['id']}")
        for j, step in enumerate(scene["steps"]):
            scene["steps"][j] = step = place_after_name(step, {"giriName": names.get(step["id"])})
            for word in step["words"]:
                if word["text"] in words:
                    word["giri"] = words[word["text"]]
                else:
                    word.pop("giri", None)
                    missing.append(f"{label} 단어 {word['text']}")
    ids = {s["id"] for s in data["scenes"]} | {st["id"] for s in data["scenes"] for st in s["steps"]}
    missing += [f"{label} giriName {k} (데이터에 없는 id)" for k in names if k not in ids]
    write(path, data)


def build_tips(path: Path, tips: dict, chars: str, missing: list[str], label: str) -> None:
    old = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    new = {c: tips[c] for c in old if c in tips}
    new.update({c: tips[c] for c in chars if c in tips and c not in new})
    write(path, new)
    missing += [f"{label} 쓰기 포인트 {c}" for c in chars if c not in tips]


def build_cards(giri: dict, giri_word: dict, missing: list[str]) -> None:
    """rule_cards.json은 손으로 맞춘 줄 모양(한 줄짜리 pair·examples)을 지키려고 json을 다시 쓰지 않고
    카드마다 `"giri"` 줄을 바꾸고 그 뒤 `"giriWord"` 줄을 고친다."""
    lines = CARDS.read_text(encoding="utf-8").splitlines()
    out: list[str] = []
    card_id = None
    for n, line in enumerate(lines):
        if m := re.match(r'^(\s*)"id": "([^"]+)"', line):
            card_id = m.group(2)
        if re.match(r'^\s*"giriWord":', line):
            continue
        m = re.match(r'^(\s*)"giri": ', line)
        if m and card_id is not None:
            indent = m.group(1)
            if card_id not in giri:
                missing.append(f"규칙 카드 {card_id}")
                out.append(line)
                continue
            # 뒤에 (giriWord 말고) 다른 필드가 오면 쉼표를 둔다.
            following = next((x for x in lines[n + 1:] if not re.match(r'^\s*"giriWord":', x)), "}")
            trailing = "" if following.strip().startswith("}") else ","
            word = giri_word.get(card_id)
            out.append(f'{indent}"giri": {json.dumps(giri[card_id], ensure_ascii=False)}' + ("," if word else trailing))
            if word:
                out.append(f'{indent}"giriWord": {json.dumps(word, ensure_ascii=False)}{trailing}')
            card_id = None
            continue
        out.append(line)
    CARDS.write_text("\n".join(out) + "\n", encoding="utf-8")
    json.loads(CARDS.read_text(encoding="utf-8"))  # 깨진 json이면 여기서 멈춘다


def main() -> int:
    doc = parse(DOC.read_text(encoding="utf-8"))
    kata_tips, write_hints = parse_katakana_tips(KATA_DOC.read_text(encoding="utf-8"))
    missing: list[str] = []

    build_scenes(SCENES, doc["words"], doc["intros"], {}, missing, "히라가나")
    build_scenes(KATA_SCENES, doc["kata_words"], doc["kata_intros"], doc["kata_names"], missing, "가타카나")
    build_tips(TIPS, doc["tips"], KANA, missing, "히라가나")
    build_tips(KATA_TIPS, kata_tips, KATA, missing, "가타카나")

    pair_file = json.loads(PAIRS.read_text(encoding="utf-8"))
    pair_file["giri"] = {}
    for script, lines in (("hiragana", doc["pairs"]), ("katakana", doc["kata_pairs"])):
        for a, b in pair_file.get(script, []):
            line = lines.get(a + b) or lines.get(b + a)
            if line:
                pair_file["giri"][a + b] = line
            else:
                missing.append(f"쌍 {a}{b}")
    pair_file["writeHint"] = write_hints
    write(PAIRS, pair_file)

    build_cards(doc["card_giri"], doc["card_word"], missing)

    print(f"히라가나: 단어 설명 {len(doc['words'])}, 장면 소개 {len(doc['intros'])}, "
          f"쓰기 포인트 {len(doc['tips'])}, 쌍 짚기 {len(doc['pairs'])}")
    print(f"가타카나: 대사용 이름 {len(doc['kata_names'])}, 장면 소개 {len(doc['kata_intros'])}, "
          f"단어 설명 {len(doc['kata_words'])}, 쓰기 포인트 {len(kata_tips)}, 쌍 짚기 {len(doc['kata_pairs'])}, "
          f"다른 글자 피드백 {len(write_hints)}")
    print(f"규칙 카드: 카드 대사 {len(doc['card_giri'])}, 첫 단어 안내 {len(doc['card_word'])}")
    if missing:
        print("문서에서 찾지 못함: " + ", ".join(missing))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
