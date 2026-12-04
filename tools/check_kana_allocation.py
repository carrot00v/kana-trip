#!/usr/bin/env python3
"""장면 데이터 json으로 글자 배정과 "배운 글자·규칙만으로 읽힘" 집계를 다시 세어 배정 문서의 손으로 센 값과 비교한다.

  python3 tools/check_kana_allocation.py              # 히라가나와 가타카나 모두
  python3 tools/check_kana_allocation.py katakana     # 하나만 (hiragana | katakana)

입력 (앱이 읽는 것과 같다)
- KanaTrip/Resources/{script}_scenes.json: 단계별 새 글자, 단어의 칸(units)
- KanaTrip/Resources/rule_cards.json: 규칙 카드의 문자·규칙·단계 (quiz-rules.md 14.1)
- KanaTrip/Resources/derived_kana.json: 파생 글자의 바탕과 규칙 (quiz-rules.md 14.2)

세는 규칙 (quiz-rules.md 12.4, 앱의 ReadingRules·ContentLibrary.readableKana와 같다)
- 단계 s 시점에 읽히는 칸 = 단계 s까지 새 글자 누적 + 단계 s까지의 카드 규칙으로 읽히는 파생 글자
  (파생 글자는 규칙을 배웠고 바탕이 읽히면 읽힌다. 바탕이 파생 글자인 요음도 같은 조건을 거듭 따른다).
- 단어는 자기 단계 시점으로 센다. 한자 칸(kanji: true)은 세지 않는다.
- "발음 표기 필요" 글자 = 읽히지 않는 가나 칸 수.

확인하는 것
1. 기본 46자가 빠짐없이 한 번씩 배정됐는지 (누락·중복·46자 밖)
2. 단계별 새 글자가 그 단계 단어에 나오는지 (안 나오는 글자를 적는다. 가타카나 ヲ는 문서가 단어 없이 둔 글자)
3. 단어별 읽힘 / 발음 표기 필요 집계와 문서의 손으로 센 값 비교
   - 가타카나: docs/content/katakana-allocation.md 6.2(합계), 6.4(단어별), 6.2 아래 단계별 목록
   - 히라가나: docs/content/hiragana-allocation.md 11.6(단어별 갱신안), 11.7(합계, 단계별)
   다르면 실제 값을 보고한다. 문서는 고치지 않는다.

표준 라이브러리만 쓴다. 문서와 다른 값이 있으면 1, 모두 같으면 0으로 끝난다(데이터 오류도 1).
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "KanaTrip" / "Resources"

BASIC = {
    "hiragana": "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん",
    "katakana": "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン",
}
DOCS = {
    "hiragana": ROOT / "docs/content/hiragana-allocation.md",
    "katakana": ROOT / "docs/content/katakana-allocation.md",
}


def readable(basic: set, rules: set, derived: dict) -> set:
    result = set(basic)
    if not rules:
        return result
    changed = True
    while changed:
        changed = False
        for ch, e in derived.items():
            if ch in result or e["rule"] not in rules:
                continue
            base = e.get("base")
            if base is None or base in result:
                result.add(ch)
                changed = True
    return result


def count(script: str) -> dict:
    scenes = json.loads((RES / f"{script}_scenes.json").read_text(encoding="utf-8"))["scenes"]
    scenes.sort(key=lambda s: s["order"])
    cards = [c for c in json.loads((RES / "rule_cards.json").read_text(encoding="utf-8"))["cards"] if c["script"] == script]
    derived = json.loads((RES / "derived_kana.json").read_text(encoding="utf-8")).get(script, {})

    steps = []
    for scene in scenes:
        for i, step in enumerate(scene["steps"]):
            steps.append({"label": f"{scene['order']}{'ab'[i]}", "scene": scene["order"], **step})
    step_index = {s["id"]: i for i, s in enumerate(steps)}

    errors = []
    assigned = [ch for s in steps for ch in s["kana"]]
    basic = BASIC[script]
    missing = [ch for ch in basic if ch not in assigned]
    dup = sorted({ch for ch in assigned if assigned.count(ch) > 1})
    outside = sorted({ch for ch in assigned if ch not in basic})
    if missing or dup or outside:
        errors.append(f"46자 배정: 누락 {missing}, 중복 {dup}, 46자 밖 {outside}")
    for c in cards:
        if c["stepID"] not in step_index:
            errors.append(f"카드 {c['id']}의 단계 {c['stepID']}가 없음")

    known = set()
    per_word = {}
    per_step = []
    not_in_words = []
    ruby_words = []
    for i, s in enumerate(steps):
        known |= set(s["kana"])
        rules = {c["rule"] for c in cards if step_index.get(c["stepID"], 99) <= i}
        can = readable(known, rules, derived)
        units_in_step = {u["kana"] for w in s["words"] for u in w["units"]}
        for ch in s["kana"]:
            if ch not in units_in_step:
                not_in_words.append(f"{s['label']} {ch}")
        full = 0
        for w in s["words"]:
            kana_units = [u for u in w["units"] if not u.get("kanji")]
            left = [u["kana"] for u in kana_units if u["kana"] not in can]
            per_word[w["text"]] = len(left)
            if left:
                ruby_words.append((w["text"], left))
            else:
                full += 1
        per_step.append((s["label"], full, len(s["words"])))

    words = len(per_word)
    return {
        "errors": errors,
        "per_word": per_word,
        "per_step": per_step,
        "not_in_words": not_in_words,
        "words": words,
        "readable": sum(1 for v in per_word.values() if v == 0),
        "ruby_words": ruby_words,
        "ruby_chars": sum(per_word.values()),
        "scene_letters": [sum(len(s["kana"]) for s in steps if s["scene"] == n) for n in sorted({s["scene"] for s in steps})],
        "step_letters": [len(s["kana"]) for s in steps],
    }


# ---------- 문서의 손으로 센 값 ----------

def doc_values(script: str) -> dict:
    text = DOCS[script].read_text(encoding="utf-8")
    if script == "katakana":
        sec = text[text.index("### 6.4"):text.index("## 7.")]
        per_word = {}
        for line in sec.splitlines():
            m = re.match(r"^\| (\d[ab]) \| (.+) \|$", line)
            if not m:
                continue
            for item in m.group(2).split(","):
                word, n = item.strip().rsplit(" ", 1)
                per_word[word] = int(n)
        total = re.search(r"\| \*\*합계\*\* \| \*\*(\d+)\*\* \| \*\*(\d+)\*\* \| \*\*(\d+)\*\* \| \*\*(\d+)\*\*", text)
        steps_line = re.search(r"단계별 전부 읽힘 / 단어: (.+?)\. 모든", text).group(1)
        per_step = [(m.group(1), int(m.group(2)), int(m.group(3)))
                    for m in re.finditer(r"(\d[ab]) (\d+)/(\d+)", steps_line)]
        return {
            "per_word": per_word,
            "words": int(total.group(1)),
            "readable": int(total.group(2)),
            "ruby_word_count": int(total.group(3)),
            "ruby_chars": int(total.group(4)),
            "per_step": per_step,
            "not_in_words": ["8b ヲ"],
        }
    # 히라가나: 11.6 단어별 갱신안, 11.7 합계
    sec = text[text.index("### 11.6"):text.index("### 11.7")]
    per_word = {}
    added = []  # "(추가) まんじゅう"처럼 11.5에서 더한 단어(기존 칸은 —)
    for line in sec.splitlines():
        m = re.match(r"^\| (\d[ab]) \| (?:\(추가\) )?(\S+) \| (\d+|—) \| \**(\d+)\** \|", line)
        if m:
            per_word[m.group(2)] = int(m.group(4))
            if m.group(3) == "—":
                added.append(m.group(2))
    sec7 = text[text.index("### 11.7"):text.index("### 11.8")]
    ruby = int(re.search(r"발음 표기 글자 합 \(60개 기준\) \| \d+ \| \*\*(\d+)\*\*", sec7).group(1))
    full = re.search(r"전부 읽히는 단어 \| \d+ / \d+ \| \*\*(\d+) / (\d+)\*\*", sec7)
    steps_cell = re.search(r"단계별 전부 읽히는 단어 \| [^|]+ \| ([^|]+) \|", sec7).group(1)
    nums = [int(n) for n in re.findall(r"\d+", re.sub(r"\(\+1\)", "", steps_cell))]
    ruby_words = re.search(r"발음 표기가 남는 단어 \| \d+ \| (\d+):", sec7)
    labels = [f"{n}{x}" for n in range(1, 9) for x in "ab"]
    words, readable = int(full.group(2)), int(full.group(1))
    # 더한 단어가 데이터에 들어가면 11.7의 "(+ まんじゅう 시 43 / 61)"과 단계별 "(+1)"이 기댓값이다.
    # 더한 단어는 모두 전부 읽힌다(11.6의 갱신안 0)고 적혀 있어 발음 표기 합은 그대로다.
    if added and set(added) <= set(count(script)["per_word"]):
        plus = re.search(r"\(\+ \S+ 시 (\d+) / (\d+)\)", sec7)
        readable, words = int(plus.group(1)), int(plus.group(2))
        if "(+1)" in steps_cell:
            nums[-1] += 1
    return {
        "per_word": per_word,
        "words": words,
        "readable": readable,
        "ruby_word_count": int(ruby_words.group(1)),
        "ruby_chars": ruby,
        "per_step": [(l, n, None) for l, n in zip(labels, nums)],
        "not_in_words": ["1a こ", "5b も"],
    }


def report(script: str) -> int:
    got = count(script)
    doc = doc_values(script)
    print(f"== {script} ==")
    for e in got["errors"]:
        print("데이터 오류:", e)
    print(f"장면별 새 글자: {', '.join(map(str, got['scene_letters']))} (합계 {sum(got['scene_letters'])})")
    print(f"단계별 새 글자: {', '.join(map(str, got['step_letters']))}")
    print(f"새 글자 중 자기 단계 단어에 안 나오는 글자: {', '.join(got['not_in_words']) or '없음'}")
    print(f"단어 {got['words']}개, 배운 글자·규칙만으로 전부 읽힘 {got['readable']}개, "
          f"발음 표기 필요 {len(got['ruby_words'])}개 (글자 {got['ruby_chars']}자)")
    print("발음 표기가 남는 단어:", ", ".join(f"{w}({' '.join(c)})" for w, c in got["ruby_words"]))
    print("단계별 전부 읽힘 / 단어:", ", ".join(f"{l} {f}/{n}" for l, f, n in got["per_step"]))

    diffs = []

    def cmp(name, actual, expected):
        if actual != expected:
            diffs.append(f"{name}: 문서 {expected} → 실제 {actual}")

    cmp("단어 수", got["words"], doc["words"])
    cmp("전부 읽히는 단어", got["readable"], doc["readable"])
    cmp("발음 표기가 남는 단어 수", len(got["ruby_words"]), doc["ruby_word_count"])
    cmp("발음 표기 글자 합", got["ruby_chars"], doc["ruby_chars"])
    cmp("자기 단계 단어에 안 나오는 새 글자", got["not_in_words"], doc["not_in_words"])
    for (label, full, n), (dl, dfull, dn) in zip(got["per_step"], doc["per_step"]):
        cmp(f"{label} 전부 읽힘", full, dfull)
        if dn is not None:
            cmp(f"{label} 단어 수", n, dn)
    for word, n in doc["per_word"].items():
        if word not in got["per_word"]:
            diffs.append(f"{word}: 문서에 있으나 데이터에 없음")
        else:
            cmp(f"{word} 발음 표기 글자", got["per_word"][word], n)
    for word in got["per_word"]:
        if word not in doc["per_word"]:
            diffs.append(f"{word}: 데이터에 있으나 문서 단어별 표에 없음")

    if diffs:
        print(f"문서의 손으로 센 값과 다른 곳 {len(diffs)}건 (문서는 고치지 않음):")
        for d in diffs:
            print("  -", d)
    else:
        print("문서의 손으로 센 값과 모두 같음")
    print()
    return 1 if diffs or got["errors"] else 0


def main() -> int:
    scripts = sys.argv[1:] or ["hiragana", "katakana"]
    status = 0
    for s in scripts:
        if s not in BASIC:
            print(f"알 수 없는 문자: {s} (hiragana | katakana)", file=sys.stderr)
            return 2
        status |= report(s)
    return status


if __name__ == "__main__":
    sys.exit(main())
