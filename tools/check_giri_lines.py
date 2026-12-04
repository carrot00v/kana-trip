#!/usr/bin/env python3
"""앱 데이터에 옮긴 기리 대사를 검사한다 (giri-lines.md 9.4·12.7·13, katakana-tips.md 7.3, 맨 위 "글자 수 상한" 표).

1. 빠짐없이
   - 히라가나: 단어 설명 61개(60 + まんじゅう), 장면 소개 8개, 쓰기 포인트 46개(hiragana_tips.json), 쌍 짚기 19개
   - 가타카나: 단어 설명 73개, 장면 소개 8개, 쓰기 포인트 46개(katakana_tips.json), 쌍 짚기 24개,
     다른 글자 피드백 8개(confusable_pairs.json `writeHint`), 대사용 이름(`giriName`)
   - 규칙 카드: 카드 대사(`giri`)·첫 단어 안내(`giriWord`) 카드마다
2. 남는 키가 없는지(쓰기 포인트, 쌍 짚기)
3. 글자 수: 공백과 문장부호를 포함해 센다. 문장은 마침표·물음표 뒤 공백으로 나눈다.
   - 한 문장 22자, 말풍선 하나 2문장
   - 단어 설명 40자, 장면 소개 26자, 쓰기 포인트 44자(첫 문장은 한 문장 상한 22자 = 375×667pt QC의 2줄),
     쌍 짚기 28자, 다른 글자 피드백 28자, 규칙 카드 대사 31자(giri-lines.md 13번 "약 36자 안을 목표로 31자 이하"),
     규칙 첫 단어 안내 28자
4. 쓰지 않는 기호(!, ~, 이모지)
5. 문서와 데이터가 같은지: tools/build_giri_lines.py를 다시 돌릴 필요가 없는지
상한을 넘는 대사는 고치지 않고 목록으로 보고한다(종료 코드 1).
고정 대사(Strings.swift)는 KanaTripTests/GiriSpeechTests가 가장 긴 데이터로 채워 센다.
실행: python3 tools/check_giri_lines.py
"""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_giri_lines import (  # noqa: E402
    CARDS, DOC, KANA, KATA, KATA_DOC, KATA_SCENES, KATA_TIPS, PAIRS, SCENES, TIPS, parse, parse_katakana_tips,
)

SENTENCE = 22
SENTENCES = 2
# 쓰기 포인트: 96pt 기리 옆 4줄 = 11자 × 4 (giri-companion.md 2.3, 2026-11-15에 48자에서 낮춤).
# 쓰기 포인트의 첫 문장은 375×667pt QC의 2줄(22자) 안에 든다. 한 문장 22자(SENTENCE) 검사가 이것을 함께 본다.
LIMITS = {"단어 설명": 40, "장면 소개": 20, "쓰기 포인트": 44, "쌍 짚기": 28,
          "다른 글자 피드백": 28, "규칙 카드": 31, "규칙 첫 단어": 28}

problems: list[str] = []
over: list[str] = []
counted: dict[str, list[int]] = {}


def sentences(text: str) -> list[str]:
    return [s for s in re.split(r"(?<=[.?])\s+", text.strip()) if s]


def check_text(kind: str, key: str, text: str) -> None:
    where = f"{kind} {key}"
    counted.setdefault(kind, []).append(len(text))
    if len(text) > LIMITS[kind]:
        over.append(f"{where}: {len(text)}자 > {LIMITS[kind]}자  \"{text}\"")
    parts = sentences(text)
    if len(parts) > SENTENCES:
        over.append(f"{where}: {len(parts)}문장 > {SENTENCES}문장  \"{text}\"")
    for s in parts:
        if len(s) > SENTENCE:
            over.append(f"{where}: 문장 {len(s)}자 > {SENTENCE}자  \"{s}\"")
    if re.search(r"[!~！～]|[\U0001F300-\U0001FAFF☀-➿]", text):
        problems.append(f"{where}: 쓰지 않는 기호  \"{text}\"")


def same_keys(name: str, have, want) -> None:
    have, want = set(have), set(want)
    if want - have:
        problems.append(f"{name}: 빠짐 {sorted(want - have)}")
    if have - want:
        problems.append(f"{name}: 남음 {sorted(have - want)}")


def check_scenes(label: str, path: Path, doc_words: dict, doc_intros: dict, word_count: int) -> None:
    scenes = json.loads(path.read_text(encoding="utf-8"))["scenes"]
    words = {w["text"]: w for s in scenes for st in s["steps"] for w in st["words"]}
    if len(words) != word_count:
        problems.append(f"{label} 단어 수 {len(words)} ({word_count}이어야 함)")
    if len(scenes) != 8:
        problems.append(f"{label} 장면 수 {len(scenes)} (8이어야 함)")
    for text, w in words.items():
        if not w.get("giri"):
            problems.append(f"{label} 단어 설명 {text}: 없음")
        elif w["giri"] != doc_words.get(text):
            problems.append(f"{label} 단어 설명 {text}: 문서와 다름 (build_giri_lines.py를 다시 돌린다)")
        else:
            check_text("단어 설명", text, w["giri"])
    same_keys(f"{label} 단어 설명(문서)", doc_words, words)
    for s in scenes:
        if not s.get("giriIntro"):
            problems.append(f"{label} 장면 소개 {s['id']}: 없음")
        elif s["giriIntro"] != doc_intros.get(s["id"]):
            problems.append(f"{label} 장면 소개 {s['id']}: 문서와 다름")
        else:
            check_text("장면 소개", s["id"], s["giriIntro"])
    same_keys(f"{label} 장면 소개(문서)", doc_intros, [s["id"] for s in scenes])


def check_tips(label: str, path: Path, doc_tips: dict, chars: str) -> None:
    tips = json.loads(path.read_text(encoding="utf-8"))
    same_keys(f"{label} 쓰기 포인트", tips, chars)
    for c, t in tips.items():
        if doc_tips.get(c) != t:
            problems.append(f"{label} 쓰기 포인트 {c}: 문서와 다름")
        check_text("쓰기 포인트", c, t)


def main() -> int:
    doc = parse(DOC.read_text(encoding="utf-8"))
    kata_tips, write_hints = parse_katakana_tips(KATA_DOC.read_text(encoding="utf-8"))

    check_scenes("히라가나", SCENES, doc["words"], doc["intros"], 61)  # 60 + まんじゅう(hiragana-allocation.md 11.5)
    check_scenes("가타카나", KATA_SCENES, doc["kata_words"], doc["kata_intros"], 73)
    check_tips("히라가나", TIPS, doc["tips"], KANA)
    check_tips("가타카나", KATA_TIPS, kata_tips, KATA)

    kata = json.loads(KATA_SCENES.read_text(encoding="utf-8"))["scenes"]
    names = {s["id"]: s["giriName"] for s in kata if s.get("giriName")}
    names |= {st["id"]: st["giriName"] for s in kata for st in s["steps"] if st.get("giriName")}
    if names != doc["kata_names"]:
        problems.append(f"giriName: 문서와 다름 {names} / {doc['kata_names']}")

    pair_file = json.loads(PAIRS.read_text(encoding="utf-8"))
    lines = pair_file.get("giri", {})
    for script, count, doc_pairs in (("hiragana", 19, doc["pairs"]), ("katakana", 24, doc["kata_pairs"])):
        keys = ["".join(p) for p in pair_file.get(script, [])]
        if len(keys) != count:
            problems.append(f"{script} 헷갈리는 쌍 {len(keys)}개 ({count}이어야 함)")
        for key in keys:
            t = lines.get(key)
            if t is None:
                problems.append(f"쌍 짚기 {key}: 없음")
            elif (doc_pairs.get(key) or doc_pairs.get(key[::-1])) != t:
                problems.append(f"쌍 짚기 {key}: 문서와 다름")
            else:
                check_text("쌍 짚기", key, t)
    same_keys("쌍 짚기", lines, ["".join(p) for s in ("hiragana", "katakana") for p in pair_file.get(s, [])])

    hints = pair_file.get("writeHint", {})
    if hints != write_hints or len(hints) != 8:
        problems.append(f"다른 글자 피드백: 문서와 다르거나 8개가 아님 ({len(hints)}개)")
    for key, t in hints.items():
        check_text("다른 글자 피드백", key, t)

    cards = json.loads(CARDS.read_text(encoding="utf-8"))["cards"]
    for card in cards:
        cid = card["id"]
        if card.get("giri") != doc["card_giri"].get(cid):
            problems.append(f"규칙 카드 {cid}: 카드 대사가 문서와 다름")
        # 문서가 "(쓰이지 않음) …"으로 적은 안내는 그 단계에 규칙 칸이 든 단어가 없어 화면에 나오지 않는다(hira-handakuten).
        want = (doc["card_word"].get(cid) or "").removeprefix("(쓰이지 않음) ") or None
        if card.get("giriWord") != want:
            problems.append(f"규칙 카드 {cid}: 첫 단어 안내가 문서와 다름")
        if card.get("giri"):
            check_text("규칙 카드", cid, card["giri"])
        if card.get("giriWord"):
            check_text("규칙 첫 단어", cid, card["giriWord"])

    print("센 대사 수와 가장 긴 것: " + ", ".join(f"{k} {len(v)}개 {max(v)}자" for k, v in counted.items()))
    if over:
        print(f"\n상한을 넘는 대사 {len(over)}개 (고치지 않음, planner 확인):")
        for line in over:
            print(f"  - {line}")
    if problems:
        print(f"\n문제 {len(problems)}건:")
        for line in problems:
            print(f"  - {line}")
    if not over and not problems:
        print("\n통과: 빠진 대사 없음, 상한을 넘는 대사 없음")
    return 1 if over or problems else 0


if __name__ == "__main__":
    sys.exit(main())
