#!/usr/bin/env python3
"""Qwen3-TTS(MLX)로 가나 한 글자 발음 소리를 시험한다 (6차, docs/design/voice/samples6).

VOICEVOX용 tools/gen_voice.py와 따로 둔다. 앱 파일(KanaTrip/Resources/Voice)은 건드리지 않는다.
준비(Python 3.11~3.13 필요. 이 Mac에는 Comfy Desktop에 든 3.13만 있어 그것으로 가상환경을 만들었다):

    <python3.13> -m venv .venv-tts
    .venv-tts/bin/pip install -U mlx-audio soundfile

실행:

    .venv-tts/bin/python -I tools/gen_voice_qwen.py speakers        # 화자·언어 목록
    .venv-tts/bin/python -I tools/gen_voice_qwen.py round6          # Q1·Q2·Q3, 단어, 미리듣기
    .venv-tts/bin/python -I tools/gen_voice_qwen.py round6 --takes 2 --letters あ,は   # 일부만
    .venv-tts/bin/python -I tools/gen_voice_qwen.py probe7          # 7차: 지시문 언어·화자별 문장 톤 지표 (build/voice7)
    .venv-tts/bin/python -I tools/gen_voice_qwen.py round7          # 7차: 톤 변형 T0~T4 (docs/design/voice/samples7)
    .venv-tts/bin/python -I tools/gen_voice_qwen.py final           # 최종 적용 3: 앱 글자 58자
    .venv-tts/bin/python -I tools/gen_voice_qwen.py words           # 최종 적용 4: 앱 단어 60개(Whisper 확인, 5번까지 다시)
    .venv-tts/bin/python -I tools/gen_voice_qwen.py words-extra     # 최종 적용 5: words에서 남은 단어(たこ)를 Serena로 더 시도
    HF_HUB_OFFLINE=1 .venv-tts/bin/python -I tools/gen_voice_qwen.py extra-kana   # 최종 적용 6: 빠진 탁음·반탁음·요음·외래어 조합 글자
    HF_HUB_OFFLINE=1 .venv-tts/bin/python -I tools/gen_voice_qwen.py kata-words   # 최종 적용 6: 가타카나 단어 73개
    HF_HUB_OFFLINE=1 .venv-tts/bin/python -I tools/gen_voice_qwen.py retry8 --kana ぱ   # 최종 적용 8: 녹음 없는 글자(A 새 시드 → B 입력 바꿔 자르기 → C 단어에서 자르기)
    HF_HUB_OFFLINE=1 .venv-tts/bin/python -I tools/gen_voice_qwen.py hira-words   # 색인에 없는 히라가나 단어(まんじゅう, kata-words와 같은 방식)

모델 mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-bf16 은 첫 실행 때 ~/.cache/huggingface/hub/에 받아진다(4.5GB).
측정은 numpy로 한다. 정의는 gen_voice.py의 measure4와 맞췄다(소리 구간 -45 dBFS, 10ms 창, F0는 정규화 자기상관).
"""

from __future__ import annotations

import argparse
import json
import math
import statistics as st
import time
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent

CFG = {
    "model": "mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-bf16",
    "speaker": "Ono_Anna",
    "language": "Japanese",
    "output_dir": "docs/design/voice/samples6",
    "takes_dir": "build/voice6/takes",          # 후보 전부(커밋하지 않음, build/는 gitignore)
    "app_wav_dir": "docs/design/voice/final/kana",
    "letters": [["あ", "a"], ["か", "ka"], ["さ", "sa"], ["た", "ta"], ["な", "na"], ["は", "ha"],
                ["ま", "ma"], ["や", "ya"], ["ら", "ra"], ["ん", "n"], ["を", "wo"]],
    "words": [["すし", "sushi", 2], ["でぐち", "deguchi", 3], ["おんせん", "onsen", 4]],  # 마지막은 모라 수
    "takes": 5,
    # 샘플링: 기본값(temperature 0.9)은 한 글자 입력에서 3~15초짜리 엉뚱한 말이 자주 붙었다(6차 README).
    # 0.5로 낮추고, 글자는 max_tokens로 길이를 막는다(12.5Hz라 40토큰 = 3.2초). 끝까지 가면 뒤는 무음이라 잘라 낸다.
    "temperature": 0.5,
    "methods": {
        "Q1": {"kind": "single", "text": "{k}。", "max_tokens": 40, "comment": "한 글자만(마침표)"},
        "Q1b": {"kind": "single", "text": "{k}", "max_tokens": 40, "comment": "추가 비교: 한 글자만(마침표 없음)"},
        "Q2": {"kind": "middle", "text": "{k}、{k}、{k}。", "max_tokens": 80,
               "comment": "세 번 읽고 가운데를 무음 기준으로 잘라 냄"},
        "Q3": {"kind": "single", "text": "{k}。", "max_tokens": 40,
               "instruct": "日本語の先生が、ひらがなを一文字だけ、ゆっくりはっきり、落ち着いた声で読み上げる。",
               "comment": "중립 지시문 + 한 글자"},
    },
    "sentence": "すみません、出口はどこですか。",  # 목소리 판단용 문장 하나(짧은 입력이 아니면 안정적인지 비교)
    "word_takes": 4,
    "word_mora_s": 0.2,  # 단어 후보는 소리 길이가 모라 수 x 0.2초에 가까운 것을 고른다(긴 것은 말이 붙은 것)
    "word_max_tokens": 60,
    "measure": {"frame_ms": 10, "silence_dbfs": -45.0, "floor_dbfs": -60.0},
    "f0": {"win_s": 0.025, "hop_s": 0.01, "fmin": 150, "fmax": 700, "periodic_nacf": 0.7, "edge_s": 0.02},
    "split": {"seg_dbfs": -40.0, "min_gap_s": 0.04, "min_seg_s": 0.04, "fade_s": 0.008},
    "post": {"lead_s": 0.05, "tail_s": 0.10, "fade_in_s": 0.005, "fade_out_s": 0.01,
             "rms_dbfs": -20.0, "peak_dbfs": -1.0},
    "limits": {"voiced_min": 0.3, "voiced_max": 0.6, "jump_c": 300, "silent_rms": -60.0},
    "preview_gap_s": 0.5,
}

SR = 24000


# ---------------------------------------------------------------- 측정

def db(x: float) -> float:
    return round(20 * math.log10(x), 1) if x > 0 else -120.0


def frame_rms(y: np.ndarray, n: int) -> np.ndarray:
    k = len(y) // n
    if k == 0:
        return np.zeros(0)
    return np.sqrt(np.mean(y[:k * n].reshape(k, n) ** 2, axis=1))


def voiced_bounds(y: np.ndarray, thr_dbfs: float, frame_ms: int = 10) -> tuple[int, int]:
    n = SR * frame_ms // 1000
    r = frame_rms(y, n)
    idx = np.nonzero(r >= 10 ** (thr_dbfs / 20))[0]
    if len(idx) == 0:
        return 0, 0
    return int(idx[0] * n), int(min(len(y), (idx[-1] + 1) * n))


def segments(y: np.ndarray, thr_dbfs: float, min_gap_s: float, min_seg_s: float) -> list[tuple[int, int]]:
    """thr 이상인 10ms 창의 묶음. min_gap보다 짧은 틈은 잇고, min_seg보다 짧은 묶음은 버린다."""
    n = SR // 100
    on = frame_rms(y, n) >= 10 ** (thr_dbfs / 20)
    segs: list[list[int]] = []
    for i, v in enumerate(on):
        if not v:
            continue
        if segs and (i - segs[-1][1]) * n / SR < min_gap_s:
            segs[-1][1] = i + 1
        else:
            segs.append([i, i + 1])
    return [(a * n, b * n) for a, b in segs if (b - a) * n / SR >= min_seg_s]


def f0_track(y: np.ndarray, f: dict) -> list[tuple[float, float | None, float]]:
    W, H = int(SR * f["win_s"]), int(SR * f["hop_s"])
    tmin, tmax = int(SR / f["fmax"]), int(SR / f["fmin"]) + 1
    out = []
    floor = 10 ** (-45 / 20)
    for s in range(0, len(y) - W - tmax - 1, H):
        t = (s + W / 2) / SR
        x0 = y[s:s + W]
        if np.sqrt(np.mean(x0 ** 2)) < floor:
            out.append((t, None, 0.0))
            continue
        e0 = float(np.dot(x0, x0))
        # 지연마다 정규화 자기상관
        frames = np.lib.stride_tricks.sliding_window_view(y[s:s + W + tmax + 1], W)[tmin:tmax + 1]
        num = frames @ x0
        e1 = np.einsum("ij,ij->i", frames, frames)
        nacf = num / np.sqrt(e0 * np.maximum(e1, 1e-12))
        cmax = float(nacf.max())
        best = None
        for j in range(1, len(nacf) - 1):  # 최댓값의 90% 이상인 첫 봉우리(옥타브 아래 오검출 방지)
            if nacf[j] >= 0.9 * cmax and nacf[j] >= nacf[j - 1] and nacf[j] >= nacf[j + 1]:
                best = j
                break
        if best is None:
            out.append((t, None, cmax))
            continue
        a, b, c = nacf[best - 1], nacf[best], nacf[best + 1]
        den = a - 2 * b + c
        off = 0.5 * (a - c) / den if den else 0.0
        out.append((t, SR / (tmin + best + off), cmax))
    return out


def measure(y: np.ndarray) -> dict:
    """앞뒤 처리 뒤의 파일을 잰다.
    voiced: -45 dBFS 위 구간 길이. decay_s: 소리 구간 RMS의 절반(-6dB) 이상인 마지막 창 끝에서 -45로 사라질 때까지.
    f0_sd_c / f0_jump_c: 주기가 또렷한 창(NACF 0.7 이상, 앞뒤 20ms 제외)의 F0 표준편차와 이웃 창 사이 최대 변화(센트).
    onset_noise_s: 소리 시작에서 첫 주기 창까지(は가 ha인지 보는 근거. 무성 h가 있으면 길어진다).
    segs: -40 dBFS 위 묶음 수(1보다 크면 말이 더 붙었을 수 있다)."""
    m, f, lim = CFG["measure"], CFG["f0"], CFG["limits"]
    vs, ve = voiced_bounds(y, m["silence_dbfs"])
    seg = y[vs:ve]
    rms = float(np.sqrt(np.mean(seg ** 2))) if len(seg) else 0.0
    n = SR // 100
    res = {"duration": round(len(y) / SR, 3), "voiced": round((ve - vs) / SR, 3),
           "rms_dbfs": db(rms), "peak_dbfs": db(float(np.max(np.abs(y))) if len(y) else 0.0)}
    loud = [i for i in range(vs, ve, n) if np.sqrt(np.mean(y[i:i + n] ** 2)) >= rms / 2] if rms else []
    res["decay_s"] = round(max(0.0, (ve - (loud[-1] + n)) / SR), 3) if loud else 0.0
    res["segs"] = len(segments(y, CFG["split"]["seg_dbfs"], 0.06, 0.03))
    tr = f0_track(y, f)
    per = [(t, fr) for t, fr, c in tr if fr and c >= f["periodic_nacf"] and vs / SR <= t <= ve / SR]
    res["periodic"] = round(len(per) / max(1, sum(1 for t, _, _ in tr if vs / SR <= t <= ve / SR)), 2)
    res["onset_noise_s"] = round(per[0][0] - vs / SR, 3) if per else None
    core = [(t, fr) for t, fr in per if per[0][0] + f["edge_s"] <= t <= per[-1][0] - f["edge_s"]] if per else []
    if len(core) >= 3:
        med = st.median(fr for _, fr in core)
        cents = [1200 * math.log2(fr / med) for _, fr in core]
        jumps = [abs(cents[i + 1] - cents[i]) for i in range(len(cents) - 1)
                 if core[i + 1][0] - core[i][0] < 0.015]
        res.update(f0=round(med), f0_sd_c=round(st.pstdev(cents), 1),
                   f0_jump_c=round(max(jumps), 1) if jumps else 0.0,
                   f0_range_c=round(max(cents) - min(cents)))
    else:
        res.update(f0=None, f0_sd_c=None, f0_jump_c=None, f0_range_c=None)
    flags = []
    if res["rms_dbfs"] <= lim["silent_rms"]:
        flags.append("silent")
    if res["voiced"] < lim["voiced_min"]:
        flags.append("short")
    if res["voiced"] > lim["voiced_max"]:
        flags.append("long")
    if res["segs"] > 1:
        flags.append("extra_segment")
    if res["f0_jump_c"] is None:
        flags.append("no_pitch")
    elif res["f0_jump_c"] > lim["jump_c"]:
        flags.append("pitch_jump")
    res["flags"] = flags
    return res


def echo_index(y: np.ndarray) -> float | None:
    """40ms 메아리 지표(약한 근거). 소리 구간 실수 켑스트럼에서 35~45ms 봉우리가
    20~80ms(35~45ms 제외)의 중앙값보다 몇 배인지. 메아리가 있으면 커진다. 앱 소리와 견주어 본다."""
    vs, ve = voiced_bounds(y, -45.0)
    x = y[vs:ve]
    if len(x) < int(0.15 * SR):
        return None
    nfft = 1 << int(math.ceil(math.log2(len(x) * 2)))
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x)), nfft)) + 1e-9
    cep = np.abs(np.fft.irfft(np.log(spec)))
    q = np.arange(len(cep)) / SR
    band = (q >= 0.035) & (q <= 0.045)
    ref = ((q >= 0.02) & (q <= 0.08)) & ~band
    return round(float(cep[band].max() / np.median(cep[ref])), 2)


# ---------------------------------------------------------------- 뒤처리

def fade(y: np.ndarray, fin: float, fout: float) -> np.ndarray:
    y = y.copy()
    a, b = int(SR * fin), int(SR * fout)
    if a:
        y[:a] *= np.linspace(0, 1, a, endpoint=False)
    if b:
        y[-b:] *= np.linspace(1, 0, b)
    return y


def trim_pad(y: np.ndarray) -> np.ndarray:
    p = CFG["post"]
    s, e = voiced_bounds(y, CFG["measure"]["floor_dbfs"])
    y = fade(y[s:e], p["fade_in_s"], p["fade_out_s"])
    return np.concatenate([np.zeros(int(SR * p["lead_s"])), y, np.zeros(int(SR * p["tail_s"]))])


def normalize(y: np.ndarray, rms_dbfs: float, peak_dbfs: float) -> np.ndarray:
    """소리 구간 RMS를 맞춘다. 이득을 올리면 -45 dBFS를 넘는 구간이 넓어져 RMS가 다시 내려가므로
    구간을 다시 정해 세 번까지 되풀이한다(최종 적용 3에서 고침. 6·7차 파일은 한 번만 맞췄다)."""
    for _ in range(3):
        s, e = voiced_bounds(y, CFG["measure"]["silence_dbfs"])
        seg = y[s:e]
        if not len(seg):
            return y
        g = 10 ** (rms_dbfs / 20) / float(np.sqrt(np.mean(seg ** 2)))
        g = min(g, 10 ** (peak_dbfs / 20) / float(np.max(np.abs(y))))
        y = y * g
        if abs(20 * math.log10(g)) < 0.05:
            break
    return y


def cut_middle(y: np.ndarray) -> tuple[np.ndarray | None, int]:
    """'X、X、X。'에서 가운데 묶음을 잘라 낸다. 묶음이 3개가 아니면 None.
    경계는 묶음 바깥으로 -60 dBFS까지 넓히되 이웃 틈의 가운데를 넘지 않는다."""
    sp = CFG["split"]
    segs = segments(y, sp["seg_dbfs"], sp["min_gap_s"], sp["min_seg_s"])
    if len(segs) != 3:
        return None, len(segs)
    (_, e0), (s1, e1), (s2, _) = segs
    lo, hi = (e0 + s1) // 2, (e1 + s2) // 2
    n = SR // 100
    thr = 10 ** (CFG["measure"]["floor_dbfs"] / 20)
    a = s1
    while a - n >= lo and np.sqrt(np.mean(y[a - n:a] ** 2)) >= thr:
        a -= n
    b = e1
    while b + n <= hi and np.sqrt(np.mean(y[b:b + n] ** 2)) >= thr:
        b += n
    return fade(y[a:b], sp["fade_s"], sp["fade_s"]), 3


def write(path: Path, y: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    sf.write(path, np.clip(y, -1, 1), SR, subtype="PCM_16")


def concat(paths: list[Path], gap: float) -> np.ndarray:
    parts = []
    for p in paths:
        y, sr = sf.read(p, dtype="float64")
        assert sr == SR, (p, sr)
        parts += [y, np.zeros(int(SR * gap))]
    return np.concatenate(parts[:-1]) if parts else np.zeros(0)


# ---------------------------------------------------------------- 모델

def load():
    from mlx_audio.tts.utils import load_model
    t0 = time.perf_counter()
    model = load_model(CFG["model"])
    return model, time.perf_counter() - t0


def check_speaker(model, name: str | None = None) -> None:
    name = name or CFG["speaker"]
    spk = getattr(model.config.talker_config, "spk_id", None) or {}
    if name.lower() not in spk:
        # mlx-audio는 모르는 화자를 조용히 무시하므로 여기서 멈춘다
        raise SystemExit(f"화자 {name}가 없다. 있는 화자: {sorted(spk)}")


def synth(model, text: str, instruct: str | None, seed: int, max_tokens: int,
          speaker: str | None = None) -> tuple[np.ndarray, float]:
    import mlx.core as mx
    mx.random.seed(seed)
    t0 = time.perf_counter()
    res = list(model.generate_custom_voice(text=text, speaker=speaker or CFG["speaker"], language=CFG["language"],
                                           instruct=instruct, temperature=CFG["temperature"],
                                           max_tokens=max_tokens))
    audio = np.concatenate([np.array(r.audio, dtype=np.float64).reshape(-1) for r in res])
    assert res[0].sample_rate == SR, res[0].sample_rate
    return audio, time.perf_counter() - t0


# ---------------------------------------------------------------- 명령

def cmd_speakers() -> None:
    model, sec = load()
    tc = model.config.talker_config
    print(f"load {sec:.1f}s")
    print("speakers:", json.dumps(getattr(tc, "spk_id", None), ensure_ascii=False))
    print("dialect:", json.dumps(getattr(tc, "spk_is_dialect", None), ensure_ascii=False))
    print("languages:", model.get_supported_languages())
    print("model type:", model.config.tts_model_type)


def score(m: dict) -> float:
    """작을수록 좋다. 이상치 하나에 10점, 그다음 길이 0.45초에서 먼 정도, F0 흔들림."""
    s = 10.0 * len(m["flags"]) + 2.0 * abs(m["voiced"] - 0.45)
    s += (m["f0_sd_c"] or 100) / 100 + (m["f0_jump_c"] or 300) / 300
    return round(s, 3)


def cmd_round6(takes: int, only: list[str] | None, methods: list[str], words: bool = True) -> None:
    out = ROOT / CFG["output_dir"]
    tdir = ROOT / CFG["takes_dir"]
    p = CFG["post"]
    model, load_s = load()
    check_speaker(model)
    print(f"model load {load_s:.1f}s")
    synth(model, "あ。", None, 0, 40)  # 첫 호출 준비(시간 측정에서 뺀다)

    letters = [l for l in CFG["letters"] if not only or l[0] in only]
    mpath = out / "measurements.json"
    old = json.loads(mpath.read_text(encoding="utf-8")) if mpath.exists() else {}
    report: dict = {"model": CFG["model"], "speaker": CFG["speaker"], "language": CFG["language"],
                    "temperature": CFG["temperature"], "load_s": round(load_s, 1),
                    "methods": old.get("methods", {}), "words": [], "app": []}  # 일부 방식만 돌리면 나머지는 이전 값 유지
    for mk in methods:
        meth = CFG["methods"][mk]
        rows = []
        for kana, rom in letters:
            text = meth["text"].format(k=kana)
            cands = []
            for t in range(1, takes + 1):
                raw, gen_s = synth(model, text, meth.get("instruct"), 1000 * t + ord(kana), meth["max_tokens"])
                write(tdir / mk / f"kana_{rom}_{t}_raw.wav", raw)
                info = {"take": t, "gen_s": round(gen_s, 2), "raw_s": round(len(raw) / SR, 3)}
                y = raw
                if meth["kind"] == "middle":
                    y, nseg = cut_middle(raw)
                    info["split_segs"] = nseg
                    if y is None:
                        info["flags"] = ["split_fail"]
                        info["score"] = 99.0
                        cands.append(info)
                        print(f"{mk} {kana} take{t}: 묶음 {nseg}개라 자르지 못함 ({gen_s:.2f}s)")
                        continue
                y = normalize(trim_pad(y), p["rms_dbfs"], p["peak_dbfs"])
                write(tdir / mk / f"kana_{rom}_{t}.wav", y)
                info.update(measure(y))
                info["score"] = score(info)
                cands.append(info)
                print(f"{mk} {kana} take{t}: voiced {info['voiced']:.3f} decay {info['decay_s']:.3f} "
                      f"sd {info['f0_sd_c']} jump {info['f0_jump_c']} onset {info['onset_noise_s']} "
                      f"flags {info['flags']} ({gen_s:.2f}s)")
            ok = [c for c in cands if "voiced" in c]
            best = min(ok, key=lambda c: c["score"]) if ok else None
            if best:
                y, _ = sf.read(tdir / mk / f"kana_{rom}_{best['take']}.wav", dtype="float64")
                write(out / mk / f"kana_{rom}.wav", y)
            rows.append({"kana": kana, "rom": rom, "text": text, "best": best["take"] if best else None,
                         "takes": cands})
        report["methods"][mk] = {"comment": meth["comment"], "text": meth["text"], "max_tokens": meth["max_tokens"],
                                 "instruct": meth.get("instruct"), "letters": rows}
        files = [out / mk / f"kana_{r['rom']}.wav" for r in rows if r["best"]]
        write(out / f"preview-{mk}.wav", concat(files, CFG["preview_gap_s"]))

    # 단어: 목소리 판단용
    wfiles = []
    for word, rom, moras in CFG["words"] if words else []:
        cands = []
        for t in range(1, CFG["word_takes"] + 1):
            raw, gen_s = synth(model, f"{word}。", None, 2000 * t + len(word), CFG["word_max_tokens"])
            y = normalize(trim_pad(raw), p["rms_dbfs"], p["peak_dbfs"])
            write(tdir / "words" / f"word_{rom}_{t}.wav", y)
            m = measure(y)
            m["flags"] = [f for f in m["flags"] if f not in ("long", "extra_segment")]
            cands.append({"take": t, "gen_s": round(gen_s, 2), **m, "echo40": echo_index(y)})
        best = min(cands, key=lambda c: (len(c["flags"]), abs(c["voiced"] - moras * CFG["word_mora_s"])))
        y, _ = sf.read(tdir / "words" / f"word_{rom}_{best['take']}.wav", dtype="float64")
        write(out / "words" / f"word_{rom}.wav", y)
        wfiles.append(out / "words" / f"word_{rom}.wav")
        report["words"].append({"word": word, "rom": rom, "best": best["take"], "takes": cands})
        print(f"word {word}: " + ", ".join(f"t{c['take']} {c['voiced']:.2f}s jump {c['f0_jump_c']}" for c in cands))
    if words:
        write(out / "preview-words.wav", concat(wfiles, CFG["preview_gap_s"]))
        raw, gen_s = synth(model, CFG["sentence"], None, 3001, 200)
        y = normalize(trim_pad(raw), p["rms_dbfs"], p["peak_dbfs"])
        write(out / "preview-sentence.wav", y)
        report["sentence"] = {"text": CFG["sentence"], "gen_s": round(gen_s, 2), "voiced": measure(y)["voiced"],
                              "echo40": echo_index(y)}
        print(f"sentence: {report['sentence']}")
    else:
        report["words"] = old.get("words", [])
        report["sentence"] = old.get("sentence")

    # 지금 앱 소리(같은 11자, 같은 측정)
    app_dir = ROOT / CFG["app_wav_dir"]
    afiles = []
    for kana, rom in letters:
        path = app_dir / f"kana_{rom}.wav"
        y, sr = sf.read(path, dtype="float64")
        assert sr == SR
        afiles.append(path)
        report["app"].append({"kana": kana, "rom": rom, **measure(y), "echo40": echo_index(y)})
    write(out / "preview-app.wav", concat(afiles, CFG["preview_gap_s"]))
    # 앱 단어(つむぎ)의 메아리 지표: Qwen 단어와 견주는 기준
    report["app_words_echo40"] = {w: echo_index(sf.read(ROOT / "docs/design/voice/final/word" / f"word_{w}.wav",
                                                        dtype="float64")[0])
                                  for w in ("sushi", "deguchi", "onsen")
                                  if (ROOT / "docs/design/voice/final/word" / f"word_{w}.wav").exists()}

    mpath.write_text(json.dumps(report, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("wrote", out)


# ---------------------------------------------------------------- 7차: 톤(더 귀엽고 어리게)

TONE = {
    # 사용자: "좋긴 한데 톤이 너무 야하다, 좀 더 귀엽고 어린 톤". 숨소리 섞임, 낮고 느린 톤, 끝을 끄는 말투를 피하게 쓴다.
    "instructs": {
        "ja1": "明るくてかわいい、元気な小さな女の子の声。息を混ぜず、ささやかず、高めの声で、はきはきと一音ずつはっきり話す。語尾は伸ばさず短く切る。",
        "en1": "A bright, cute, cheerful little girl's voice. Clear and crisp with no breathiness and no whispering. "
               "Higher pitch, lively and articulate, every sound distinct, short clean endings without trailing off.",
        "zh1": "明亮、可爱、清脆的小女孩声音。不要气声，不要耳语。音调偏高，活泼开朗，每个音都清清楚楚，句尾干脆利落，不拖音。",
        "ja2": "アニメのマスコットキャラクターのような、とても幼い女の子の声。高くて弾むような、元気いっぱいの明るい声。"
               "息っぽさ、ささやき、色っぽさは一切なし。テンポよく、はきはきと短く話す。",
        "en2": "A very young girl's voice like an anime mascot character. High-pitched, bouncy, super energetic and bright. "
               "Absolutely no breathiness, no whispering, no sultry or sensual tone. Quick, crisp and short.",
        "zh2": "像动画吉祥物角色一样的非常年幼的小女孩声音。声音很高，蹦蹦跳跳，元气满满，非常明亮。"
               "完全没有气声、耳语或性感的感觉。节奏轻快，干脆短促。",
    },
    "letter_suffix": {"ja": "ひらがなを一文字だけ読む。", "en": "Read just this one kana.", "zh": "只读这一个假名。"},
    "sentence": "すみません、出口はどこですか。",
    "sentence_moras": 14,  # す み ま せ ん で ぐ ち は ど こ で す か
    "probe_seeds": [11, 12, 13],
    "output_dir": "docs/design/voice/samples7",
    "takes_dir": "build/voice7/takes",
    "letter_takes": 10,
    "letter_max_tokens": 40,
}


def tone_metrics(y: np.ndarray, moras: int | None = None) -> dict:
    """톤 지표.
    f0_mean: 주기 창(NACF 0.7 이상) F0 평균(Hz). f0_p90: 90백분위(높은 쪽).
    hnr_db: 소리 창(-45 dBFS 위)의 NACF r로 10*log10(r/(1-r))의 중앙값. 숨소리가 섞이면 낮아진다.
    breath_pct: 소리 창 중 NACF 0.45 미만(주기가 거의 없는 잡음) 비율. 무성 자음도 들어간다.
    hf_db: 소리 구간에서 4kHz 위 에너지 / 전체(dB). 숨소리·마찰음이 많으면, 또 맑은 고음이면 커진다.
    rate: 모라 / 소리 창 시간(초). 쉼은 빼고 센다.
    tail_s: 마지막 소리 창의 끝 감쇠(measure의 decay_s와 같은 정의)."""
    f = CFG["f0"]
    tr = f0_track(y, f)
    on = [(t, fr, c) for t, fr, c in tr if c > 0]  # f0_track은 -45 dBFS 아래 창을 c=0으로 둔다
    per = [fr for t, fr, c in on if fr and c >= f["periodic_nacf"]]
    rs = np.clip(np.array([c for _, _, c in on]), 1e-3, 0.999) if on else np.array([0.5])
    hnr = 10 * np.log10(rs / (1 - rs))
    vs, ve = voiced_bounds(y, -45.0)
    seg = y[vs:ve]
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)))) ** 2 if len(seg) else np.ones(2)
    freqs = np.fft.rfftfreq(len(seg), 1 / SR) if len(seg) else np.array([0, 1])
    active = len(on) * f["hop_s"]
    res = {"f0_mean": round(float(np.mean(per)), 1) if per else None,
           "f0_p90": round(float(np.percentile(per, 90)), 1) if per else None,
           "hnr_db": round(float(np.median(hnr)), 1),
           "breath_pct": round(100 * float(np.mean(rs < 0.45)), 1),
           "hf_db": round(10 * math.log10(spec[freqs >= 4000].sum() / spec.sum()), 1),
           "active_s": round(active, 2), "tail_s": measure(y)["decay_s"]}
    if moras:
        res["rate"] = round(moras / active, 2) if active else None
    return res


def variants() -> dict:
    """T0은 6차 기준(지시문 없음). T1~T4는 probe 결과로 고른 것(README 7차)."""
    ins = TONE["instructs"]
    return {
        "T0": {"speaker": "Ono_Anna", "instruct": None, "lang": None, "comment": "6차 기준: Ono_Anna, 지시문 없음"},
        "T1": {"speaker": "Ono_Anna", "instruct": ins["en1"], "lang": "en",
               "comment": "Ono_Anna + 귀엽고 어린 톤(영어 지시문: probe에서 숨소리 지표가 가장 낮고 F0가 오름)"},
        "T2": {"speaker": "Ono_Anna", "instruct": ins["zh2"], "lang": "zh",
               "comment": "Ono_Anna + 더 강하게(중국어 지시문: probe에서 F0가 가장 많이 오름. 영어 en2는 거의 안 바뀜)"},
        "T3": {"speaker": "Vivian", "instruct": ins["en1"], "lang": "en", "comment": "Vivian(밝고 또렷한 젊은 여성) + T1 지시문"},
        "T4": {"speaker": "Serena", "instruct": ins["en1"], "lang": "en",
               "comment": "Serena + T1 지시문(Sohee는 zh1에서 소리가 무너지고 en1에서 F0가 오르지 않아 뺐다)"},
    }


def cmd_probe7() -> None:
    """지시문 언어·화자 고르기: 문장 하나를 시드 3개로 만들어 톤 지표를 잰다."""
    model, _ = load()
    out = ROOT / TONE["takes_dir"] / "probe"
    rows = []
    combos = [("Ono_Anna", None)] + [("Ono_Anna", k) for k in TONE["instructs"]]
    combos += [(spk, k) for spk in ("Vivian", "Serena", "Sohee") for k in (None, "ja1", "zh1", "en1")]
    for spk, key in combos:
        check_speaker(model, spk)
        ms = []
        for seed in TONE["probe_seeds"]:
            raw, gen_s = synth(model, TONE["sentence"], TONE["instructs"].get(key), seed, 200, spk)
            y = normalize(trim_pad(raw), -20.0, -1.0)
            write(out / f"{spk}_{key}_{seed}.wav", y)
            ms.append(tone_metrics(y, TONE["sentence_moras"]))
        agg = {k: round(st.median(m[k] for m in ms if m[k] is not None), 2) for k in ms[0]}
        rows.append({"speaker": spk, "instruct": key, **agg, "takes": ms})
        print(f"{spk:9s} {str(key):4s} " + " ".join(f"{k} {v}" for k, v in agg.items()), flush=True)
    (out / "probe.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


def cmd_round7(names: list[str]) -> None:
    out = ROOT / TONE["output_dir"]
    tdir = ROOT / TONE["takes_dir"]
    p = CFG["post"]
    model, _ = load()
    synth(model, "あ。", None, 0, 40)
    mpath = out / "measurements.json"
    report = json.loads(mpath.read_text(encoding="utf-8")) if mpath.exists() else {}
    report.setdefault("variants", {})
    for name in names:
        v = variants()[name]
        spk, ins = v["speaker"], v["instruct"]
        check_speaker(model, spk)
        letter_ins = (ins + " " + TONE["letter_suffix"][v["lang"]]) if ins else CFG["methods"]["Q3"]["instruct"]
        rec = {**v, "letter_instruct": letter_ins, "sentence": [], "words": [], "letters": []}
        files: list[Path] = []
        # 문장: 시드 3개 중 길이가 중앙값인 것
        cands = []
        for seed in TONE["probe_seeds"]:
            raw, gen_s = synth(model, TONE["sentence"], ins, seed, 200, spk)
            y = normalize(trim_pad(raw), p["rms_dbfs"], p["peak_dbfs"])
            write(tdir / name / f"sentence_{seed}.wav", y)
            cands.append({"seed": seed, "gen_s": round(gen_s, 2), **tone_metrics(y, TONE["sentence_moras"])})
        best = sorted(cands, key=lambda c: c["active_s"])[len(cands) // 2]
        rec["sentence"] = {"best": best["seed"], "takes": cands}
        y, _ = sf.read(tdir / name / f"sentence_{best['seed']}.wav", dtype="float64")
        write(out / name / "sentence.wav", y)
        files.append(out / name / "sentence.wav")
        # 단어: 6차와 같은 선택(이상치 없고 소리 길이가 모라 x 0.2초에 가까운 것)
        for word, rom, moras in CFG["words"]:
            wc = []
            for t in range(1, CFG["word_takes"] + 1):
                raw, gen_s = synth(model, f"{word}。", ins, 2000 * t + len(word), CFG["word_max_tokens"], spk)
                y = normalize(trim_pad(raw), p["rms_dbfs"], p["peak_dbfs"])
                write(tdir / name / f"word_{rom}_{t}.wav", y)
                m = measure(y)
                m["flags"] = [f for f in m["flags"] if f not in ("long", "extra_segment")]
                wc.append({"take": t, "gen_s": round(gen_s, 2), **m, **tone_metrics(y, moras)})
            b = min(wc, key=lambda c: (len(c["flags"]), abs(c["voiced"] - moras * CFG["word_mora_s"])))
            y, _ = sf.read(tdir / name / f"word_{rom}_{b['take']}.wav", dtype="float64")
            write(out / name / f"word_{rom}.wav", y)
            files.append(out / name / f"word_{rom}.wav")
            rec["words"].append({"word": word, "rom": rom, "best": b["take"], "takes": wc})
        # 글자: 6차 Q3와 같은 선택
        for kana, rom in CFG["letters"]:
            lc = []
            for t in range(1, TONE["letter_takes"] + 1):
                raw, gen_s = synth(model, f"{kana}。", letter_ins, 1000 * t + ord(kana), TONE["letter_max_tokens"], spk)
                y = normalize(trim_pad(raw), p["rms_dbfs"], p["peak_dbfs"])
                write(tdir / name / f"kana_{rom}_{t}.wav", y)
                m = measure(y)
                lc.append({"take": t, "gen_s": round(gen_s, 2), **m, "score": score(m), **tone_metrics(y)})
            b = min(lc, key=lambda c: c["score"])
            y, _ = sf.read(tdir / name / f"kana_{rom}_{b['take']}.wav", dtype="float64")
            write(out / name / f"kana_{rom}.wav", y)
            files.append(out / name / f"kana_{rom}.wav")
            rec["letters"].append({"kana": kana, "rom": rom, "best": b["take"], "takes": lc})
            print(f"{name} {kana}: best t{b['take']} voiced {b['voiced']} flags {b['flags']} "
                  f"clean {sum(1 for c in lc if not c['flags'])}/10", flush=True)
        write(out / f"preview-{name}.wav", concat(files, CFG["preview_gap_s"]))
        report["variants"][name] = rec
        mpath.write_text(json.dumps(report, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print("wrote", out / f"preview-{name}.wav", flush=True)


# ---------------------------------------------------------------- 최종 적용 3: 글자 58자를 T4(Serena + en1)로

FINAL = {
    # 사용자가 7차 T4를 골랐다(2026-11-17).
    "speaker": "Serena",
    "instruct": TONE["instructs"]["en1"] + " " + TONE["letter_suffix"]["en"],
    "max_tokens": 40,
    "min_takes": 8,        # 처음에 글자마다 만드는 수
    "max_takes": 30,       # 좋은 후보가 없으면 이만큼까지 더 만든다
    "kata_takes": 10,      # 그래도 좋은 후보(이상치·읽기 확인·음높이 통과)가 없으면 같은 소리의 가타카나(「プ。」)로 이만큼 더 만든다
    "lead_s": 0.025,       # 앞 무음(누른 뒤 소리까지의 지연을 줄인다)
    "tail_s": 0.10,        # 끝은 -60 dBFS까지 살리고 뒤에 무음
    "fade_in_s": 0.003,
    "fade_out_s": 0.01,
    "pitch_off_c": 350,    # 58자 F0 중앙값에서 이만큼(센트) 넘게 벗어나면 피한다
    "h_noise_min_s": 0.025,  # は·へ: 주기 시작 전 무성 마찰 구간이 이만큼 있어야 h로 본다
    "app_dir": "KanaTrip/Resources/Voice",
    "wav_dir": "docs/design/voice/final/kana",
    "measurements": "docs/design/voice/final/measurements-qwen.json",
    "takes_dir": "build/voice_final/takes",
    "aac_bitrate": 64000,
    "preview": ["あ", "い", "う", "え", "お", "か", "き", "く", "け", "こ"],
    "preview_gap_s": 0.8,
}
VOWELS = {"a": "あ", "i": "い", "u": "う", "e": "え", "o": "お"}


def mel_bank(n_fft: int, n_mels: int = 24, fmin: float = 150, fmax: float = 6000) -> np.ndarray:
    mel = lambda f: 2595 * np.log10(1 + f / 700)
    imel = lambda m: 700 * (10 ** (m / 2595) - 1)
    pts = imel(np.linspace(mel(fmin), mel(fmax), n_mels + 2))
    bins = np.fft.rfftfreq(n_fft, 1 / SR)
    fb = np.zeros((n_mels, len(bins)))
    for i in range(n_mels):
        lo, c, hi = pts[i], pts[i + 1], pts[i + 2]
        fb[i] = np.clip(np.minimum((bins - lo) / (c - lo), (hi - bins) / (hi - c)), 0, None)
    return fb


def mfcc_mean(y: np.ndarray, t0: float, t1: float, n_coef: int = 12) -> np.ndarray | None:
    """t0~t1 구간 25ms 창 MFCC(c1..c12)의 평균. 음높이 배음이 아니라 성도 모양(모음)을 본다."""
    W, H = int(0.025 * SR), int(0.01 * SR)
    a, b = int(t0 * SR), int(t1 * SR)
    if b - a < W:
        return None
    fb = mel_bank(1024)
    k = np.arange(fb.shape[0])
    dct = np.cos(np.pi / fb.shape[0] * (k + 0.5)[None, :] * np.arange(1, n_coef + 1)[:, None])
    out = []
    for s in range(a, b - W + 1, H):
        spec = np.abs(np.fft.rfft(y[s:s + W] * np.hanning(W), 1024)) ** 2
        out.append(dct @ np.log(fb @ spec + 1e-10))
    return np.mean(out, axis=0)


def letter_features(y: np.ndarray) -> dict:
    """읽기 확인용 특징.
    vowel_mfcc: 주기 구간의 45~85%(모음이 자리 잡은 곳). onset_mfcc: 주기 시작부터 40ms(わ·を의 w 같은 미끄러짐).
    h_noise_s: 소리(-50 dBFS) 시작부터 첫 주기 창까지 NACF 0.5 미만인 창의 시간(무성 마찰 h, s 등).
    hf1k_db: 주기 구간에서 1kHz 위 에너지 / 전체(ん 같은 콧소리는 낮다).
    onset_s: 파일 앞에서 10ms 창이 처음 -30 dBFS를 넘는 곳(누른 뒤 들리기까지)."""
    f = CFG["f0"]
    tr = f0_track(y, f)
    per = [t for t, fr, c in tr if fr and c >= f["periodic_nacf"]]
    n = SR // 100
    r = frame_rms(y, n)
    loud = np.nonzero(r >= 10 ** (-30 / 20))[0]
    res: dict = {"onset_s": round(float(loud[0]) * n / SR, 3) if len(loud) else None}
    if len(per) < 3:
        return {**res, "vowel_mfcc": None, "onset_mfcc": None, "h_noise_s": None, "hf1k_db": None}
    p0, p1 = per[0], per[-1]
    res["vowel_mfcc"] = mfcc_mean(y, p0 + 0.45 * (p1 - p0), p0 + 0.85 * (p1 - p0))
    res["onset_mfcc"] = mfcc_mean(y, p0, min(p1, p0 + 0.04))
    start = voiced_bounds(y, -50.0)[0] / SR
    res["h_noise_s"] = round(sum(f["hop_s"] for t, fr, c in tr if start <= t < p0 and 0 < c < 0.5), 3)
    seg = y[int(p0 * SR):int(p1 * SR)]
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)))) ** 2
    freqs = np.fft.rfftfreq(len(seg), 1 / SR)
    res["hf1k_db"] = round(10 * math.log10(spec[freqs >= 1000].sum() / spec.sum()), 1)
    return res


def expected_vowel(rom: str) -> str | None:
    return None if rom == "n" else rom[-1]


def final_post(raw: np.ndarray) -> np.ndarray:
    s, e = voiced_bounds(raw, CFG["measure"]["floor_dbfs"])
    y = fade(raw[s:e], FINAL["fade_in_s"], FINAL["fade_out_s"])
    y = np.concatenate([np.zeros(int(SR * FINAL["lead_s"])), y, np.zeros(int(SR * FINAL["tail_s"]))])
    return normalize(y, CFG["post"]["rms_dbfs"], CFG["post"]["peak_dbfs"])


def gen_letter_takes(model, kana: str, rom: str, start: int, stop: int, tdir: Path, text: str | None = None) -> list[dict]:
    rows = []
    text = text or kana
    for t in range(start, stop + 1):
        raw, gen_s = synth(model, f"{text}。", FINAL["instruct"], 1000 * t + ord(kana), FINAL["max_tokens"],
                           FINAL["speaker"])
        y = final_post(raw)
        write(tdir / f"kana_{rom}_{t}.wav", y)
        m = measure(y)
        rows.append({"take": t, "text": f"{text}。", "gen_s": round(gen_s, 2), "raw_s": round(len(raw) / SR, 3), **m})
    return rows


def judge(rows_by_kana: dict, roms: dict, tdir: Path) -> tuple[dict, dict]:
    """후보마다 읽기 확인과 음높이 거리를 붙이고 글자마다 하나를 고른다."""
    feats = {}
    for kana, rows in rows_by_kana.items():
        for row in rows:
            y, _ = sf.read(tdir / f"kana_{roms[kana]}_{row['take']}.wav", dtype="float64")
            feats[(kana, row["take"])] = letter_features(y)
    clean = lambda r: not r["flags"]
    # 모음 기준: 모음이 같은 글자들(あ段·い段…)의 깨끗한 후보 MFCC 평균. 판정하는 글자 자신은 빼고 만든다
    # (한 후보를 기준으로 쓰면 그 후보가 틀렸을 때 전체가 흔들린다). MFCC는 계수마다 전체 후보로 표준화한다.
    allv = np.array([fe["vowel_mfcc"] for fe in feats.values() if fe["vowel_mfcc"] is not None])
    mu, sd = allv.mean(axis=0), allv.std(axis=0) + 1e-9
    z = lambda v: (v - mu) / sd
    groups: dict = {}
    for kana, rows in rows_by_kana.items():
        ev = expected_vowel(roms[kana])
        if ev is None:
            continue
        for r in rows:
            fv = feats[(kana, r["take"])]["vowel_mfcc"]
            if clean(r) and fv is not None:
                groups.setdefault(ev, {}).setdefault(kana, []).append(z(fv))
    sums = {v: (sum(np.sum(x, axis=0) for x in g.values()), sum(len(x) for x in g.values())) for v, g in groups.items()}

    def centroid(v: str, exclude: str) -> np.ndarray | None:
        tot, n = sums[v]
        own = groups[v].get(exclude, [])
        if n - len(own) < 3:
            return None
        return (tot - (np.sum(own, axis=0) if own else 0)) / (n - len(own))
    refs = {v: True for v in groups}
    onset_refs = {k: feats[(k, min([r for r in rows_by_kana[k] if clean(r)] or rows_by_kana[k],
                                    key=lambda r: r["score"])["take"])]["onset_mfcc"]
                  for k in ("お", "わ") if k in rows_by_kana}
    # 58자 음높이 중앙값: 글자마다 깨끗한 후보 F0 중앙값의 중앙값
    per_kana = [st.median(r["f0"] for r in rows if clean(r) and r["f0"])
                for rows in rows_by_kana.values() if any(clean(r) and r["f0"] for r in rows)]
    f0_center = st.median(per_kana)
    info = {"f0_center": round(f0_center, 1),
            "vowel_refs": {v: {k: len(x) for k, x in g.items()} for v, g in groups.items()}}
    picks = {}
    for kana, rows in rows_by_kana.items():
        rom = roms[kana]
        ev = expected_vowel(rom)
        for r in rows:
            fe = feats[(kana, r["take"])]
            r["onset_s"] = fe["onset_s"]
            r["h_noise_s"] = fe["h_noise_s"]
            r["hf1k_db"] = fe["hf1k_db"]
            r["pitch_off_c"] = round(abs(1200 * math.log2(r["f0"] / f0_center))) if r["f0"] else None
            checks = []
            if fe["vowel_mfcc"] is not None and refs:
                cs = {v: centroid(v, kana) for v in groups}
                d = {v: float(np.linalg.norm(z(fe["vowel_mfcc"]) - c)) for v, c in cs.items() if c is not None}
                r["vowel_dist"] = {v: round(x, 1) for v, x in d.items()}
                r["vowel"] = min(d, key=d.get)
                if ev and r["vowel"] != ev:
                    checks.append(f"vowel_{r['vowel']}")
            else:
                r["vowel"] = None
                checks.append("vowel_unknown")
            if kana in ("は", "ひ", "ふ", "へ", "ほ") and (fe["h_noise_s"] or 0) < FINAL["h_noise_min_s"]:
                checks.append("no_h")
            if kana == "を" and fe["onset_mfcc"] is not None and len(onset_refs) == 2:
                do = float(np.linalg.norm(fe["onset_mfcc"] - onset_refs["お"]))
                dw = float(np.linalg.norm(fe["onset_mfcc"] - onset_refs["わ"]))
                r["onset_dist_o_w"] = [round(do, 1), round(dw, 1)]
                if dw < do:
                    checks.append("onset_like_wa")
            if r["pitch_off_c"] is None or r["pitch_off_c"] > FINAL["pitch_off_c"]:
                checks.append("pitch_off")
            r["checks"] = checks
            r["good"] = clean(r) and not checks
            # 이상치 > 읽기 확인 > 음높이 거리 > 6차 점수
            r["rank"] = round(10 * len(r["flags"]) + 5 * len(checks) + (r["pitch_off_c"] or 1200) / 300
                              + r["score"], 3)
        picks[kana] = min(rows, key=lambda r: r["rank"])
    return picks, info


def cmd_final(select_only: bool) -> None:
    import subprocess
    app_dir = ROOT / FINAL["app_dir"]
    index = json.loads((app_dir / "voice_index.json").read_text(encoding="utf-8"))
    roms = {k: v.removeprefix("kana_") for k, v in index["kana"].items()}
    tdir = ROOT / FINAL["takes_dir"]
    cache = tdir / "takes.json"
    rows_by_kana: dict = json.loads(cache.read_text(encoding="utf-8")) if cache.exists() else {}
    t_start = time.perf_counter()
    if not select_only:
        model, _ = load()
        check_speaker(model, FINAL["speaker"])
        synth(model, "あ。", None, 0, 40, FINAL["speaker"])
        for kana, rom in roms.items():
            have = len(rows_by_kana.get(kana, []))
            if have < FINAL["min_takes"]:
                rows = gen_letter_takes(model, kana, rom, have + 1, FINAL["min_takes"], tdir)
                for r in rows:
                    r["score"] = score(r)
                rows_by_kana.setdefault(kana, []).extend(rows)
                print(f"{kana}: clean {sum(1 for r in rows_by_kana[kana] if not r['flags'])}/{FINAL['min_takes']}",
                      flush=True)
            cache.write_text(json.dumps(rows_by_kana, ensure_ascii=False) + "\n", encoding="utf-8")
        # 좋은 후보(이상치·읽기 확인·음높이 모두 통과)가 없는 글자는 더 만든다
        for _ in range(FINAL["max_takes"]):
            picks, info = judge(rows_by_kana, roms, tdir)
            todo = [k for k, p in picks.items() if not p["good"] and len(rows_by_kana[k]) < FINAL["max_takes"]]
            if not todo:
                break
            for kana in todo:
                have = len(rows_by_kana[kana])
                rows = gen_letter_takes(model, kana, roms[kana], have + 1, min(have + 4, FINAL["max_takes"]), tdir)
                for r in rows:
                    r["score"] = score(r)
                rows_by_kana[kana].extend(rows)
            cache.write_text(json.dumps(rows_by_kana, ensure_ascii=False) + "\n", encoding="utf-8")
            print(f"more takes: {''.join(todo)}", flush=True)
        for kana, rows in rows_by_kana.items():
            if not any(r.get("good") for r in rows) and len(rows) < FINAL["max_takes"] + FINAL["kata_takes"]:
                kata = chr(ord(kana) + 0x60)
                new = gen_letter_takes(model, kana, roms[kana], len(rows) + 1,
                                       FINAL["max_takes"] + FINAL["kata_takes"], tdir, kata)
                for r in new:
                    r["score"] = score(r)
                rows.extend(new)
                print(f"katakana {kata}: clean {sum(1 for r in new if not r['flags'])}/{len(new)}", flush=True)
                judge(rows_by_kana, roms, tdir)
            cache.write_text(json.dumps(rows_by_kana, ensure_ascii=False) + "\n", encoding="utf-8")
    picks, info = judge(rows_by_kana, roms, tdir)

    # 앱 m4a 교체(글자만), 기록용 wav
    wav_dir = ROOT / FINAL["wav_dir"]
    wav_dir.mkdir(parents=True, exist_ok=True)
    out_rows = []
    for kana, rom in roms.items():
        p = picks[kana]
        y, _ = sf.read(tdir / f"kana_{rom}_{p['take']}.wav", dtype="float64")
        y = normalize(y, CFG["post"]["rms_dbfs"], CFG["post"]["peak_dbfs"])  # 후보는 한 번만 맞춘 것이라 다시
        p = {**p, **{k: v for k, v in measure(y).items() if k in ("duration", "voiced", "rms_dbfs", "peak_dbfs",
                                                                  "decay_s")}}
        name = index["kana"][kana]
        wav = wav_dir / f"{name}.wav"
        write(wav, y)
        dst = app_dir / f"{name}.m4a"
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", str(FINAL["aac_bitrate"]), "-c", "1",
                        str(wav), str(dst)], check=True)
        back = tdir / "_decoded.wav"
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16", str(dst), str(back)], check=True)
        yb, _ = sf.read(back, dtype="float64")
        back.unlink()
        mb = measure(yb)
        out_rows.append({"kana": kana, "file": name, "take": p["take"], "text": p.get("text", f"{kana}。"),
                         "takes": len(rows_by_kana[kana]),
                         "good_takes": sum(1 for r in rows_by_kana[kana] if r["good"]),
                         **{k: p.get(k) for k in ("duration", "voiced", "rms_dbfs", "peak_dbfs", "decay_s", "f0",
                                                  "f0_sd_c", "f0_jump_c", "pitch_off_c", "segs", "flags", "checks",
                                                  "vowel", "vowel_dist", "h_noise_s", "hf1k_db", "onset_s",
                                                  "onset_dist_o_w", "gen_s")},
                         "m4a_bytes": dst.stat().st_size, "m4a_duration": mb["duration"], "m4a_voiced": mb["voiced"],
                         "m4a_rms_dbfs": mb["rms_dbfs"]})
        print(f"{kana} t{p['take']}/{len(rows_by_kana[kana])} voiced {p['voiced']} f0 {p['f0']} "
              f"off {p['pitch_off_c']} vowel {p.get('vowel')} h {p['h_noise_s']} flags {p['flags']} {p['checks']}")
    write(ROOT / "docs/design/voice/final/preview-kana.wav",
          concat([wav_dir / f"{index['kana'][k]}.wav" for k in FINAL["preview"]], FINAL["preview_gap_s"]))
    # 모음 판정 자체 확인: 깨끗한 후보가 자기 모음으로 분류되는 비율(글자 하나를 빼고 만든 기준으로)
    vt = [(k, r) for k, rows in rows_by_kana.items() for r in rows
          if not r["flags"] and r.get("vowel") and expected_vowel(roms[k])]
    info["vowel_self_check"] = f"{sum(1 for k, r in vt if r['vowel'] == expected_vowel(roms[k]))}/{len(vt)}"
    info["h_noise_by_kana"] = {k: [r["h_noise_s"] for r in rows_by_kana[k] if not r["flags"]]
                               for k in ("あ", "え", "は", "ひ", "ふ", "へ", "ほ", "わ")}
    summary = {"model": CFG["model"], "speaker": FINAL["speaker"], "instruct": FINAL["instruct"],
               "temperature": CFG["temperature"], "generated": time.strftime("%Y-%m-%d"),
               "settings": {k: v for k, v in FINAL.items() if k not in ("instruct", "preview")},
               **info, "total_takes": sum(len(v) for v in rows_by_kana.values()),
               "gen_wall_s": round(time.perf_counter() - t_start), "kana": out_rows}
    (ROOT / FINAL["measurements"]).write_text(json.dumps(summary, ensure_ascii=False, indent=1) + "\n",
                                              encoding="utf-8")
    index["generated"] = time.strftime("%Y-%m-%d")
    index.pop("credit", None)  # 2026-11-21 VOICEVOX 표기 삭제(이슈 #6). 크레딧 항목을 되살리지 않는다.
    index["comment"] = ("글자 m4a는 tools/gen_voice_qwen.py final, 단어 m4a는 tools/gen_voice_qwen.py words"
                        "(둘 다 Qwen3-TTS Serena)가 만든다. 값은 번들 안 m4a 파일 이름(확장자 제외).")
    (app_dir / "voice_index.json").write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n",
                                              encoding="utf-8")
    print("f0 center", info["f0_center"], "vowel refs", info["vowel_refs"], "self", info["vowel_self_check"])


def cmd_words8(select_only: bool = False) -> None:
    """단어 60개 후보(앱에 넣지 않음). 읽기는 장면 데이터의 가나 칸(한자 칸은 voice.json의 kanji_readings)."""
    vcfg = json.loads((ROOT / "tools/voice.json").read_text(encoding="utf-8"))["final"]
    scenes = json.loads((ROOT / vcfg["scenes"]).read_text(encoding="utf-8"))
    index = json.loads((ROOT / FINAL["app_dir"] / "voice_index.json").read_text(encoding="utf-8"))
    words = []
    for scene in scenes["scenes"]:
        for step in scene["steps"]:
            for w in step["words"]:
                reading = "".join(vcfg["kanji_readings"][u["kana"]] if u.get("kanji") else u["kana"]
                                  for u in w["units"])
                words.append((w["text"], reading, index["word"][w["text"]]))
    out = ROOT / "docs/design/voice/samples8"
    tdir = ROOT / "build/voice8/takes"
    p = CFG["post"]
    ins = TONE["instructs"]["en1"]
    old = {}
    if select_only:
        prev = json.loads((out / "measurements.json").read_text(encoding="utf-8"))
        old = {(w["file"], c["take"]): c["gen_s"] for w in prev["words"] for c in w["takes"]}
    else:
        model, _ = load()
        synth(model, "あ。", None, 0, 40, FINAL["speaker"])
    small = set("ゃゅょぁぃぅぇぉ")
    rows, files = [], []
    for text, reading, name in words:
        moras = sum(1 for c in reading if c not in small)
        app_y, _ = sf.read(ROOT / "docs/design/voice/final/word" / f"{name}.wav", dtype="float64")
        app_voiced = measure(app_y)["voiced"]
        # 기대 길이: 모라당 0.2초(7차 Serena 문장 7.1 모라/초보다 느리게 잡음). 말이 붙었다고 볼 상한은 모라 x 0.25 + 0.35초.
        expect = 0.2 * moras
        long_s, short_s = 0.25 * moras + 0.35, 0.08 * moras
        cands = []
        for t in range(1, 5):
            if select_only:
                y, _ = sf.read(tdir / f"{name}_{t}.wav", dtype="float64")
                gen_s = old.get((name, t), 0.0)
            else:
                raw, gen_s = synth(model, f"{reading}。", ins, 3000 * t + len(reading), CFG["word_max_tokens"],
                                   FINAL["speaker"])
                y = normalize(trim_pad(raw), p["rms_dbfs"], p["peak_dbfs"])
                write(tdir / f"{name}_{t}.wav", y)
            m = measure(y)
            # 0.15초 넘게 쉬고 다시 나는 소리(파열음 막힘보다 긴 쉼)는 말이 붙은 것으로 본다
            pauses = len(segments(y, CFG["split"]["seg_dbfs"], 0.15, 0.03)) - 1
            flags = []
            if m["voiced"] > long_s:
                flags.append("long")
            if m["voiced"] < short_s:
                flags.append("short")
            if pauses > 0 and "っ" not in reading:
                flags.append("pause")
            if "silent" in m["flags"]:
                flags.append("silent")
            cands.append({"take": t, "gen_s": round(gen_s, 2), "voiced": m["voiced"], "pauses": pauses,
                          "f0": m["f0"], "f0_jump_c": m["f0_jump_c"], "flags": flags})
        best = min(cands, key=lambda c: (len(c["flags"]), abs(c["voiced"] - expect)))
        y, _ = sf.read(tdir / f"{name}_{best['take']}.wav", dtype="float64")
        write(out / "words" / f"{name}.wav", y)
        files.append(out / "words" / f"{name}.wav")
        rows.append({"word": text, "reading": reading, "file": name, "moras": moras, "app_voiced": app_voiced,
                     "expect": round(expect, 2), "long_s": round(long_s, 2), "best": best["take"], "best_flags": best["flags"],
                     "clean_takes": sum(1 for c in cands if not c["flags"]), "takes": cands})
        print(f"{text} ({reading}): t{best['take']} {best['voiced']}s expect {expect:.2f} {best['flags']}", flush=True)
    write(out / "preview-words-all.wav", concat(files, CFG["preview_gap_s"]))
    (out / "measurements.json").write_text(json.dumps({"speaker": FINAL["speaker"], "instruct": ins,
                                                       "temperature": CFG["temperature"], "words": rows},
                                                      ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


# ---------------------------------------------------------------- 최종 적용 4: 단어 60개를 글자와 같은 Serena로

WORDS = {
    # 사용자 결정(이슈 #6, 2026-11-21): 단어 소리도 글자와 같은 목소리로 맞춘다.
    # 합성은 samples8과 같다(Serena, en1, temperature 0.5, 상한 60토큰, 입력 「{읽기}。」, 시드 3000 x take + 읽기 글자 수).
    # 뒤처리는 글자(final_post)와 같다: 앞 0.025초·뒤 0.10초 무음, 앞 3ms·뒤 10ms 페이드, RMS -20 dBFS, 피크 -1 dBFS.
    "first": "docs/design/voice/verify/words.json",   # samples8에서 Whisper로 고른 take를 첫 후보로 다시 만든다
    "retries": 5,          # 첫 후보가 통과하지 못하면 이만큼 더 만든다(아래 RETRY 순서)
    "retry_take0": 101,    # 새 시드는 take 101부터(build/voice8의 1~20과 겹치지 않게)
    "slow_s_per_mora": 0.33,  # 2모라 이상 단어에서 소리 길이 / 모라가 이보다 길면 다시 만든다
    "clip": 0.99,         # 원본(뒤처리 전) 표본이 이 값 이상이면 클리핑으로 본다
    "ratio": (0.6, 1.6),   # VOICEVOX 단어(앱에서 쓰던 것) 소리 길이 대비. 벗어나면 귀로 확인 목록에 올린다(통과 조건은 아님)
    "wav_dir": "docs/design/voice/final/wordQ",
    "vv_wav_dir": "docs/design/voice/final/word",  # VOICEVOX 단어 wav(기록·selftest 기준, 그대로 둔다)
    "takes_dir": "build/voice_words/takes",
    "measurements": "docs/design/voice/final/measurements-qwen-words.json",
    "preview": "docs/design/voice/final/preview-words-qwen.wav",
}
# 다시 만들 때의 순서: (표기, 로마자 힌트). 표기 hira = 히라가나 그대로, kata = 가타카나(글자 た·ぷ에서 쓴 방법).
# 로마자 힌트는 지시문 끝에 읽기를 영어로 덧붙인다(톤 지시는 그대로).
RETRY = [("hira", False), ("kata", False), ("hira", True), ("hira", False), ("kata", False)]


def word_entries() -> list[tuple[str, str, str]]:
    vcfg = json.loads((ROOT / "tools/voice.json").read_text(encoding="utf-8"))["final"]
    scenes = json.loads((ROOT / vcfg["scenes"]).read_text(encoding="utf-8"))
    index = json.loads((ROOT / FINAL["app_dir"] / "voice_index.json").read_text(encoding="utf-8"))
    out = []
    for scene in scenes["scenes"]:
        for step in scene["steps"]:
            for w in step["words"]:
                reading = "".join(vcfg["kanji_readings"][u["kana"]] if u.get("kanji") else u["kana"]
                                  for u in w["units"])
                out.append((w["text"], reading, index["word"][w["text"]]))
    return out


def hira_to_kata(s: str) -> str:
    return "".join(chr(ord(c) + 0x60) if "ぁ" <= c <= "ゖ" else c for c in s)


def f0_contour(y: np.ndarray, parts: int) -> dict:
    """액센트 관찰용. 소리 구간의 주기 창 F0를 반음(소리 전체 중앙값 기준)으로 바꿔
    소리 구간을 parts 등분한 칸마다 중앙값을 낸다(모라 경계를 모르므로 거친 근사). 20ms 간격 곡선도 함께."""
    f = CFG["f0"]
    vs, ve = voiced_bounds(y, CFG["measure"]["silence_dbfs"])
    tr = [(t, fr) for t, fr, c in f0_track(y, f) if fr and c >= f["periodic_nacf"] and vs / SR <= t <= ve / SR]
    if len(tr) < 3:
        return {"slices_st": None, "curve": []}
    med = st.median(fr for _, fr in tr)
    t0, t1 = vs / SR, ve / SR
    slices = []
    for i in range(parts):
        a, b = t0 + (t1 - t0) * i / parts, t0 + (t1 - t0) * (i + 1) / parts
        xs = [12 * math.log2(fr / med) for t, fr in tr if a <= t < b]
        slices.append(round(st.median(xs), 1) if xs else None)
    curve = [(round(t - t0, 2), round(12 * math.log2(fr / med), 1)) for t, fr in tr[::2]]
    return {"f0_median": round(med), "slices_st": slices, "curve": curve}


def word_attempt(ctx: dict, name: str, reading: str, take: int, form: str, hint: bool, punct: str = "。") -> dict:
    """단어 후보 하나를 만들고(또는 select_only면 저장된 원본을 읽고) 확인한다. fails가 비면 통과.
    입력은 (히라가나|가타카나) + punct. punct 기본은 「。」(samples8과 같음), 「」이면 문장 부호 없이 넣는다."""
    text = (hira_to_kata(reading) if form == "kata" else reading) + punct
    romaji = name.removeprefix("word_").replace("_", " ")
    instruct = ctx["ins"] + (f" The word is pronounced '{romaji}'." if hint else "")
    key = (f"{name}_{take}{'_k' if form == 'kata' else ''}{'_r' if hint else ''}"
           f"{'' if punct == '。' else '_np' if punct == '' else '_p' + str(ord(punct[0]))}")
    tdir = ctx["tdir"]
    raw_path, path = tdir / f"{key}_raw.wav", tdir / f"{key}.wav"
    if ctx["select_only"] and raw_path.exists():
        raw, _ = sf.read(raw_path, dtype="float64")
        gen_s = None
    else:
        raw, gen_s = synth(ctx["model"], text, instruct, 3000 * take + len(reading), CFG["word_max_tokens"],
                           FINAL["speaker"])
        write(raw_path, raw)
    y = final_post(raw)
    write(path, y)
    m = measure(y)
    moras = sum(1 for c in reading if c not in set("ゃゅょぁぃぅぇぉ"))
    pauses = len(segments(y, CFG["split"]["seg_dbfs"], 0.15, 0.03)) - 1
    clip_n = int(np.sum(np.abs(raw) >= WORDS["clip"]))
    fails = []
    if m["voiced"] > 0.25 * moras + 0.35:
        fails.append("long")
    if m["voiced"] < 0.08 * moras:
        fails.append("short")
    # 모라당 길이가 60개 중앙값(첫 실행 0.207초)의 약 1.6배를 넘으면 늘어지거나 말이 붙은 것으로 본다.
    # 한 모라 단어(ゆ)는 혼자 읽어 길어지는 것이 자연스러워 뺀다.
    if moras >= 2 and m["voiced"] / moras > WORDS["slow_s_per_mora"]:
        fails.append("slow")
    if pauses > 0 and "っ" not in reading:
        fails.append("pause")
    if "silent" in m["flags"] or m["voiced"] == 0:
        fails.append("silent")
    if clip_n:
        fails.append("clip")
    v = ctx["vv"].check_word(ctx["rec"], y, reading, ctx["table"])
    if not v["ok"]:
        fails.append("whisper")
    return {"take": take, "form": form, "romaji_hint": hint, "text": text, "key": key,
            "gen_s": round(gen_s, 2) if gen_s else None, "raw_s": round(len(raw) / SR, 3),
            "raw_peak": round(float(np.max(np.abs(raw))), 3), "clip_samples": clip_n,
            "voiced": m["voiced"], "duration": m["duration"], "rms_dbfs": m["rms_dbfs"],
            "peak_dbfs": m["peak_dbfs"], "pauses": pauses, "f0": m["f0"], "moras": moras,
            "whisper": v["text"], "whisper_norm": v["norm"], "whisper_how": v["how"],
            "no_speech": v["no_speech"], "avg_logprob": v["avg_logprob"], "fails": fails}


def word_install(ctx: dict, name: str, reading: str, pick: dict, vv_voiced: float) -> dict:
    """고른 후보를 final/wordQ/ wav와 앱 m4a로 넣고, m4a를 다시 풀어 재고 받아쓴다. row에 더할 값을 돌려준다."""
    import subprocess
    tdir, wav_dir, app_dir = ctx["tdir"], ROOT / WORDS["wav_dir"], ROOT / FINAL["app_dir"]
    y, _ = sf.read(tdir / f"{pick['key']}.wav", dtype="float64")
    write(wav_dir / f"{name}.wav", y)
    dst = app_dir / f"{name}.m4a"
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", str(FINAL["aac_bitrate"]), "-c", "1",
                    str(wav_dir / f"{name}.wav"), str(dst)], check=True)
    back = tdir / "_decoded.wav"
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16", str(dst), str(back)], check=True)
    yb, _ = sf.read(back, dtype="float64")
    back.unlink()
    mb = measure(yb)
    vb = ctx["vv"].check_word(ctx["rec"], yb, reading, ctx["table"])  # 앱에 들어가는 m4a를 다시 받아쓴다
    ratio = round(pick["voiced"] / vv_voiced, 2) if vv_voiced else None
    notes = []
    if ratio and not WORDS["ratio"][0] <= ratio <= WORDS["ratio"][1]:
        notes.append(f"length_ratio_{ratio}")
    if "ー" in pick["whisper"]:
        notes.append("whisper_long_mark")
    if "?" in pick["whisper"] or "？" in pick["whisper"]:
        notes.append("whisper_question")
    if pick["form"] != "hira" or pick["romaji_hint"]:
        notes.append(f"input_{pick['form']}{'_romaji' if pick['romaji_hint'] else ''}")
    if not pick["text"].endswith("。"):
        notes.append("input_no_period" if pick["text"][-1] not in "！？!?" else f"input_punct_{pick['text'][-1]}")
    if pick["fails"]:
        notes.append("checks_failed_" + "_".join(pick["fails"]))
    return dict(result="qwen", pick=pick["key"], voiced=pick["voiced"], ratio_to_vv=ratio, notes=notes,
                m4a_bytes=dst.stat().st_size, m4a_duration=mb["duration"], m4a_voiced=mb["voiced"],
                m4a_rms_dbfs=mb["rms_dbfs"], m4a_peak_dbfs=mb["peak_dbfs"], m4a_whisper=vb["text"],
                m4a_whisper_ok=vb["ok"])


def word_ctx(select_only: bool) -> dict:
    import sys
    sys.path.insert(0, str(ROOT / "tools"))  # -I로 실행하면 스크립트 폴더가 sys.path에 없다
    import verify_voice as vv  # Whisper(mlx-whisper) 받아쓰기
    ctx = {"vv": vv, "rec": vv.Recognizer(), "table": vv.word_table(), "model": None, "select_only": select_only,
           "tdir": ROOT / WORDS["takes_dir"], "ins": TONE["instructs"]["en1"]}
    if not select_only:
        ctx["model"], _ = load()
        check_speaker(ctx["model"], FINAL["speaker"])
        synth(ctx["model"], "あ。", None, 0, 40, FINAL["speaker"])
    return ctx


def write_word_index(kept: list[str], extra: str = "") -> None:
    index_path = ROOT / FINAL["app_dir"] / "voice_index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["generated"] = time.strftime("%Y-%m-%d")
    index.pop("credit", None)  # 2026-11-21 VOICEVOX 표기 삭제(이슈 #6). 크레딧 항목을 되살리지 않는다.
    index["comment"] = ("글자 m4a는 tools/gen_voice_qwen.py final, 단어 m4a는 tools/gen_voice_qwen.py words"
                        "(둘 다 Qwen3-TTS Serena)가 만든다." + extra
                        + (f" 단어 중 {'·'.join(kept)}는 Serena로 확인을 통과하지 못해 tools/gen_voice.py final"
                           "(VOICEVOX 春日部つむぎ) 소리를 그대로 쓴다." if kept else "")
                        + " 값은 번들 안 m4a 파일 이름(확장자 제외).")
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


def cmd_words(select_only: bool = False) -> None:
    """단어 60개를 Serena로 만들어 앱의 word_*.m4a를 바꾼다. 단어마다:
    1) samples8에서 Whisper로 고른 take를 같은 시드로 다시 합성해 글자와 같은 뒤처리를 한다.
    2) 확인: Whisper 받아쓰기(verify_voice.check_word), 길이(모라 x 0.08초 이상, 모라 x 0.25 + 0.35초 이하),
       0.15초 넘는 쉼(っ 없는 단어), 무음, 원본 클리핑. 하나라도 걸리면 RETRY 순서로 5번까지 다시 만든다.
    3) 5번 모두 걸리면 그 단어는 VOICEVOX 소리를 그대로 둔다."""
    ctx = word_ctx(select_only)
    tdir, wav_dir = ctx["tdir"], ROOT / WORDS["wav_dir"]
    first = {r["file"]: r["take"] for r in json.loads((ROOT / WORDS["first"]).read_text(encoding="utf-8"))["words"]}
    ins, rec, vv = ctx["ins"], ctx["rec"], ctx["vv"]
    t_start = time.perf_counter()

    rows = []
    for text, reading, name in word_entries():
        tries = [word_attempt(ctx, name, reading, first[name], "hira", False)]
        for i, (form, hint) in enumerate(RETRY[:WORDS["retries"]]):
            if not tries[-1]["fails"]:
                break
            tries.append(word_attempt(ctx, name, reading, WORDS["retry_take0"] + i, form, hint))
        ok = [t for t in tries if not t["fails"]]
        vv_y, _ = sf.read(ROOT / WORDS["vv_wav_dir"] / f"{name}.wav", dtype="float64")
        vv_voiced = measure(vv_y)["voiced"]
        row = {"word": text, "reading": reading, "file": name, "vv_voiced": vv_voiced,
               "retries": len(tries) - 1, "tries": tries}
        if ok:
            row.update(word_install(ctx, name, reading, ok[0], vv_voiced))
        else:
            row.update(result="voicevox_kept", pick=None)
            (wav_dir / f"{name}.wav").unlink(missing_ok=True)
            # 앱 m4a는 이 실행에서 건드리지 않는다. 앞선 실행이 Serena로 바꿔 놓았다면 저장소의 VOICEVOX 파일로 되돌린다:
            print(f"  {name}: VOICEVOX 유지. 필요하면 git checkout HEAD -- {FINAL['app_dir']}/{name}.m4a", flush=True)
        rows.append(row)
        print(f"{text}: {row['result']} retries {row['retries']} "
              f"{[(t['key'], t['whisper'], t['voiced'], t['fails']) for t in tries]} {row.get('notes', '')}",
              flush=True)

    # 액센트 관찰(とんかつ·おかわり는 VOICEVOX에서 액센트를 손으로 고쳤다)
    accent = {}
    for name, parts in (("word_tonkatsu", 4), ("word_okawari", 4)):
        r = next(x for x in rows if x["file"] == name)
        vv_y, _ = sf.read(ROOT / WORDS["vv_wav_dir"] / f"{name}.wav", dtype="float64")
        accent[name] = {"voicevox": f0_contour(vv_y, parts)}
        if r["result"] == "qwen":
            qy, _ = sf.read(wav_dir / f"{name}.wav", dtype="float64")
            accent[name]["qwen"] = f0_contour(qy, parts)
        print(name, json.dumps({k: v["slices_st"] for k, v in accent[name].items()}), flush=True)

    kept = [r["word"] for r in rows if r["result"] != "qwen"]
    write(ROOT / WORDS["preview"], concat([wav_dir / f"{r['file']}.wav" for r in rows if r["result"] == "qwen"],
                                          CFG["preview_gap_s"]))
    summary = {"model": CFG["model"], "speaker": FINAL["speaker"], "instruct": ins,
               "temperature": CFG["temperature"], "max_tokens": CFG["word_max_tokens"],
               "post": {k: FINAL[k] for k in ("lead_s", "tail_s", "fade_in_s", "fade_out_s")} | {
                   "rms_dbfs": CFG["post"]["rms_dbfs"], "peak_dbfs": CFG["post"]["peak_dbfs"]},
               "retry_order": RETRY[:WORDS["retries"]], "whisper": vv.MODEL, "generated": time.strftime("%Y-%m-%d"),
               "first_pass": sum(1 for r in rows if r["retries"] == 0 and r["result"] == "qwen"),
               "qwen": sum(1 for r in rows if r["result"] == "qwen"), "voicevox_kept": kept,
               "m4a_whisper_ok": sum(1 for r in rows if r.get("m4a_whisper_ok")),
               "whisper_calls": rec.calls, "wall_s": round(time.perf_counter() - t_start),
               "accent": accent, "words": rows}
    (ROOT / WORDS["measurements"]).write_text(json.dumps(summary, ensure_ascii=False, indent=1) + "\n",
                                              encoding="utf-8")
    write_word_index(kept)
    print(json.dumps({k: summary[k] for k in ("first_pass", "qwen", "voicevox_kept", "m4a_whisper_ok", "wall_s")},
                     ensure_ascii=False))


# 사용자 지시(이슈 #6, 2026-11-21 「세레나로만 해」): words에서 VOICEVOX로 남은 단어를 Serena로 더 시도한다.
# 확인 기준은 words와 같다(word_attempt). 시드는 take마다 3000 x take + 읽기 글자 수, take는 take0부터 하나씩.
# 시도 순서: (표기, 로마자 힌트, 문장 부호). 부호 「」은 문장 부호 없이 넣는다. 통과한 첫 후보를 쓰고,
# 하나도 통과하지 못하면 가장 나은 후보(받아쓰기 일치 > 걸린 기준 수 > 모라당 길이)를 넣는다(VOICEVOX로 되돌리지 않는다).
WORDS_EXTRA = {
    "word_tako": {"take0": 106, "plan": [
        ("hira", False, "。"), ("kata", False, "。"), ("hira", False, ""), ("kata", False, ""),
        ("hira", True, "。"), ("kata", True, ""),
        ("hira", False, "。"), ("kata", False, "。"), ("hira", False, ""), ("kata", False, ""),
        ("hira", True, "。"), ("kata", True, ""),
    ]},
}


def cmd_words_extra(select_only: bool = False) -> None:
    """words 실행 뒤에 돌린다(words가 measurements를 다시 쓰므로). WORDS_EXTRA의 단어마다 plan 순서로
    다시 만들어 통과한 첫 후보(없으면 가장 나은 후보)를 앱 m4a로 넣고, measurements·미리듣기·voice_index를 고친다."""
    ctx = word_ctx(select_only)
    mpath = ROOT / WORDS["measurements"]
    summary = json.loads(mpath.read_text(encoding="utf-8"))
    rows = summary["words"]
    t_start = time.perf_counter()
    for name, cfg in WORDS_EXTRA.items():
        row = next(r for r in rows if r["file"] == name)
        reading = row["reading"]
        extra = []
        for i, (form, hint, punct) in enumerate(cfg["plan"]):
            t = word_attempt(ctx, name, reading, cfg["take0"] + i, form, hint, punct)
            extra.append(t)
            print(f"{row['word']} {t['key']} {t['text']} {t['whisper']} voiced {t['voiced']} "
                  f"per_mora {t['voiced'] / t['moras']:.3f} {t['fails']}", flush=True)
            if not t["fails"]:
                break
        ok = [t for t in extra if not t["fails"]]
        pick = ok[0] if ok else min(extra, key=lambda t: ("whisper" in t["fails"], len(t["fails"]),
                                                            t["voiced"] / t["moras"]))
        for k in [k for k in row if k not in ("word", "reading", "file", "vv_voiced", "retries", "tries")]:
            del row[k]
        row["extra_tries"] = extra
        row.update(word_install(ctx, name, reading, pick, row["vv_voiced"]))
        row["result"] = "qwen" if ok else "qwen_checks_failed"
        print(f"{row['word']}: {row['result']} pick {pick['key']} m4a {row['m4a_voiced']}s "
              f"{row['m4a_whisper']} {row['notes']}", flush=True)
    wav_dir = ROOT / WORDS["wav_dir"]
    qwen = [r for r in rows if r["result"].startswith("qwen")]
    write(ROOT / WORDS["preview"], concat([wav_dir / f"{r['file']}.wav" for r in qwen], CFG["preview_gap_s"]))
    kept = [r["word"] for r in rows if not r["result"].startswith("qwen")]
    summary.update(qwen=len(qwen), voicevox_kept=kept,
                   checks_failed=[r["word"] for r in rows if r["result"] == "qwen_checks_failed"],
                   m4a_whisper_ok=sum(1 for r in rows if r.get("m4a_whisper_ok")),
                   extra={"plan": {n: c for n, c in WORDS_EXTRA.items()}, "generated": time.strftime("%Y-%m-%d"),
                          "whisper_calls": ctx["rec"].calls, "wall_s": round(time.perf_counter() - t_start)})
    mpath.write_text(json.dumps(summary, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    words = "·".join(r["word"] for r in rows if r.get("extra_tries"))
    write_word_index(kept, f" {words}는 words 뒤에 words-extra로 다시 만든다.")
    print(json.dumps({k: summary[k] for k in ("qwen", "voicevox_kept", "checks_failed", "m4a_whisper_ok")},
                     ensure_ascii=False))


# ---------------------------------------------------------------- 최종 적용 6: 빠진 파생 글자와 가타카나 단어 73개
# 사용자 결정(2026-11-30): 글자·단어와 같은 모델·화자·설정(Serena, en1, temperature 0.5)으로만 만든다. 새 모델을 받지 않는다.
# 글자: final과 같은 입력(「X。」 + FINAL["instruct"], 상한 40토큰)·뒤처리(final_post)·이상치(measure)·음높이(58자 중앙값
#   ±350센트)·は행 마찰 확인. 처음 8번(final의 min_takes), 맞는 후보가 없으면 4번씩 3번까지 더 만든다.
#   외래어 조합(ちぇ てぃ …)은 가타카나 글자라 입력을 가타카나(「ティ。」)로 넣는다. 나머지는 히라가나.
#   ぢ·づ는 じ·ず와 같은 소리라 만들지 않고 그 파일을 같이 쓴다.
# 단어: words와 같은 지시문(en1)·상한 60토큰·뒤처리·확인(길이·늘어짐·쉼·무음·클리핑). 입력은 가타카나 표기 그대로 「X。」.
#   처음 1번, 받아쓰기나 확인에 걸리면 시드를 바꿔 3번까지 다시 만든다.
# 받아쓰기: Whisper large-v3-turbo(verify_voice). 글자는 P·R3 중 하나라도 맞음, 단어는 장음까지 같아야 맞음.
# 통과한 후보가 없으면 넣지 않는다(글자는 missingKana에 올려 내장 음성, 단어는 소리 버튼을 두지 않는다).

EXTRA = {
    "letter_first": 8,
    "letter_more": 4,
    "letter_retries": 3,
    "word_retries": 3,
    "rms_tol_db": 1.0,       # 뒤처리 뒤 소리 구간 RMS가 -20 dBFS에서 이만큼 넘게 벗어나면(피크 제한에 걸림) 이상치
    "word_file_max_s": 1.95,  # 앱 테스트의 단어 파일 길이 상한(2초) 안쪽
    "same_sound": {"ぢ": "じ", "づ": "ず"},
    "name_override": {"うぉ": "kana_uwo"},  # romaji wo가 を(kana_wo)와 겹친다
    "kata_input_rules": ["smallVowel"],
    "h_kana": ["ひゃ", "ひゅ", "ひょ", "ふぇ"],
    "takes_dir": "build/voice_extra/takes",
    "measurements": "docs/design/voice/final/measurements-qwen-extra.json",
    "preview_kana": "docs/design/voice/final/preview-kana-extra.wav",
    "preview_words": "docs/design/voice/final/preview-words-kata.wav",
    "preview_words_hira": "docs/design/voice/final/preview-words-hira-extra.wav",
}


def ascii_name(text: str) -> str:
    """gen_voice.py의 ascii_name과 같은 규칙(장음 기호의 마크론은 지우고, 띄어쓰기·하이픈은 _, 아포스트로피는 뺀다)."""
    table = str.maketrans({"ā": "a", "ī": "i", "ū": "u", "ē": "e", "ō": "o", " ": "_", "-": "_", "'": ""})
    name = text.lower().translate(table)
    if not name or any(not (c.isascii() and (c.isalnum() or c == "_")) for c in name):
        raise SystemExit(f"ASCII 이름으로 바꿀 수 없다: {text!r} → {name!r}")
    return name


def kata_to_hira(s: str) -> str:
    return "".join(chr(ord(c) - 0x60) if "ァ" <= c <= "ヶ" else c for c in s)


def extra_ctx() -> dict:
    import sys
    sys.path.insert(0, str(ROOT / "tools"))
    import verify_voice as vv
    model = load()[0]
    check_speaker(model, FINAL["speaker"])
    synth(model, "あ。", None, 0, 40, FINAL["speaker"])
    return {"vv": vv, "rec": vv.Recognizer(), "model": model, "tdir": ROOT / EXTRA["takes_dir"]}


def synth_cached(ctx: dict, key: str, text: str, instruct: str, seed: int, max_tokens: int) -> tuple[np.ndarray, float | None]:
    """원본을 build/에 남기고, 이미 있으면 다시 합성하지 않는다(같은 시드면 결과가 같다)."""
    raw_path = ctx["tdir"] / f"{key}_raw.wav"
    if raw_path.exists():
        return sf.read(raw_path, dtype="float64")[0], None
    raw, gen_s = synth(ctx["model"], text, instruct, seed, max_tokens, FINAL["speaker"])
    write(raw_path, raw)
    return raw, gen_s


def to_m4a(wav: Path, dst: Path, tdir: Path) -> np.ndarray:
    import subprocess
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", str(FINAL["aac_bitrate"]), "-c", "1",
                    str(wav), str(dst)], check=True)
    back = tdir / "_decoded.wav"
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16", str(dst), str(back)], check=True)
    yb, _ = sf.read(back, dtype="float64")
    back.unlink()
    return yb


def extra_letters() -> list[dict]:
    """derived_kana.json에서 소리 파일이 없는 글자(っ·ー 빼고). 히라가나 꼴로 모은다."""
    app_dir = ROOT / FINAL["app_dir"]
    index = json.loads((app_dir / "voice_index.json").read_text(encoding="utf-8"))
    derived = json.loads((ROOT / "KanaTrip/Resources/derived_kana.json").read_text(encoding="utf-8"))
    out, seen = [], set()
    for script in ("hiragana", "katakana"):
        for char, v in derived[script].items():
            hira = kata_to_hira(char)
            if hira in seen or hira in index["kana"] or v["rule"] in ("sokuon", "chouon"):
                continue
            seen.add(hira)
            same = EXTRA["same_sound"].get(hira)
            text = char if v["rule"] in EXTRA["kata_input_rules"] else hira
            out.append({"kana": hira, "char": char, "rule": v["rule"], "romaji": v["romaji"], "text": text,
                        "same_as": same,
                        "file": index["kana"][same] if same else
                        EXTRA["name_override"].get(hira, f"kana_{ascii_name(v['romaji'])}")})
    return out


def letter_take(ctx: dict, L: dict, t: int, center: float) -> dict:
    vv = ctx["vv"]
    seed = 1000 * t + sum(ord(c) for c in L["kana"])
    key = f"{L['file']}_{t}"
    raw, gen_s = synth_cached(ctx, key, f"{L['text']}。", FINAL["instruct"], seed, FINAL["max_tokens"])
    y = final_post(raw)
    write(ctx["tdir"] / f"{key}.wav", y)
    m = measure(y)
    m["score"] = score(m)
    fe = letter_features(y)
    vs, ve = voiced_bounds(raw, CFG["measure"]["silence_dbfs"])
    raw_rms = db(float(np.sqrt(np.mean(raw[vs:ve] ** 2)))) if ve > vs else -120.0
    checks = []
    off = round(abs(1200 * math.log2(m["f0"] / center))) if m["f0"] else None
    if off is None or off > FINAL["pitch_off_c"]:
        checks.append("pitch_off")
    if L["kana"] in EXTRA["h_kana"] and (fe["h_noise_s"] or 0) < FINAL["h_noise_min_s"]:
        checks.append("no_h")
    if abs(m["rms_dbfs"] - CFG["post"]["rms_dbfs"]) > EXTRA["rms_tol_db"]:
        checks.append("rms")
    row = {"take": t, "seed": seed, "key": key, "text": f"{L['text']}。", "gen_s": round(gen_s, 2) if gen_s else None,
           "raw_s": round(len(raw) / SR, 3), "raw_peak": round(float(np.max(np.abs(raw))), 3), "raw_rms_dbfs": raw_rms,
           **{k: m[k] for k in ("duration", "voiced", "rms_dbfs", "peak_dbfs", "decay_s", "segs", "f0", "f0_sd_c",
                                "f0_jump_c", "flags", "score")},
           "pitch_off_c": off, "h_noise_s": fe["h_noise_s"], "onset_s": fe["onset_s"], "checks": checks}
    if not m["flags"] and not checks and not L.get("_no_whisper"):  # 받아쓰기는 다른 확인을 통과한 후보만
        v = vv.check_mora(ctx["rec"], y, L["kana"], vv.KANA_METHODS)
        row["whisper"] = {k: v[k]["text"] for k in vv.KANA_METHODS}
        row["whisper_ok"] = any(v[k]["ok"] for k in vv.KANA_METHODS)
        if not row["whisper_ok"]:
            checks.append("whisper")
    row["good"] = not m["flags"] and not checks
    return row


def cmd_extra_kana() -> None:
    ctx = extra_ctx()
    vv = ctx["vv"]
    app_dir, wav_dir = ROOT / FINAL["app_dir"], ROOT / FINAL["wav_dir"]
    center = json.loads((ROOT / FINAL["measurements"]).read_text(encoding="utf-8"))["f0_center"]
    t_start = time.perf_counter()
    rows, failed, done = [], [], []
    for L in extra_letters():
        if L["same_as"]:
            rows.append({**L, "result": "same_sound"})
            print(f"{L['kana']}: {L['same_as']}와 같은 소리 → {L['file']}", flush=True)
            continue
        takes, t, rounds = [], 0, 0
        while True:
            n = EXTRA["letter_first"] if rounds == 0 else EXTRA["letter_more"]
            for _ in range(n):
                t += 1
                takes.append(letter_take(ctx, L, t, center))
            if any(r["good"] for r in takes) or rounds >= EXTRA["letter_retries"]:
                break
            rounds += 1
        good = [r for r in takes if r["good"]]
        row = {**L, "rounds": rounds, "takes": takes, "whisper_calls": sum(1 for r in takes if "whisper" in r)}
        if not good:
            row["result"] = "failed"
            failed.append(L["kana"])
            print(f"{L['kana']}: 실패 {len(takes)}번 "
                  f"{[(r['take'], r['flags'], r['checks'], r.get('whisper')) for r in takes]}", flush=True)
            rows.append(row)
            continue
        pick = min(good, key=lambda r: (r["pitch_off_c"] or 1200) / 300 + r["score"])
        y, _ = sf.read(ctx["tdir"] / f"{pick['key']}.wav", dtype="float64")
        wav = wav_dir / f"{L['file']}.wav"
        write(wav, y)
        dst = app_dir / f"{L['file']}.m4a"
        yb = to_m4a(wav, dst, ctx["tdir"])
        mb = measure(yb)
        vb = vv.check_mora(ctx["rec"], yb, L["kana"], vv.KANA_METHODS)
        row.update(result="ok", pick=pick["take"], m4a_bytes=dst.stat().st_size, m4a_duration=mb["duration"],
                   m4a_voiced=mb["voiced"], m4a_rms_dbfs=mb["rms_dbfs"], m4a_peak_dbfs=mb["peak_dbfs"],
                   m4a_whisper={k: vb[k]["text"] for k in vv.KANA_METHODS},
                   m4a_whisper_ok=any(vb[k]["ok"] for k in vv.KANA_METHODS))
        rows.append(row)
        done.append(L)
        print(f"{L['kana']} ({L['text']}): t{pick['take']}/{len(takes)} voiced {pick['voiced']} f0 {pick['f0']} "
              f"off {pick['pitch_off_c']} whisper {pick['whisper']} m4a {row['m4a_whisper']}", flush=True)
    write(ROOT / EXTRA["preview_kana"], concat([wav_dir / f"{L['file']}.wav" for L in done], FINAL["preview_gap_s"]))
    ok = [r for r in rows if r["result"] == "ok"]
    summary = {"model": CFG["model"], "speaker": FINAL["speaker"], "instruct": FINAL["instruct"],
               "temperature": CFG["temperature"], "max_tokens": FINAL["max_tokens"], "f0_center": center,
               "whisper": vv.MODEL, "settings": {k: v for k, v in EXTRA.items() if not k.startswith("preview")},
               "generated": time.strftime("%Y-%m-%d"), "wall_s": round(time.perf_counter() - t_start),
               "ok": len(ok), "same_sound": [r["kana"] for r in rows if r["result"] == "same_sound"],
               "failed": failed, "total_takes": sum(len(r.get("takes", [])) for r in rows),
               "whisper_calls": ctx["rec"].calls, "kana": rows}
    mpath = ROOT / EXTRA["measurements"]
    old = json.loads(mpath.read_text(encoding="utf-8")) if mpath.exists() else {}
    old["kana"] = summary
    mpath.write_text(json.dumps(old, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    # 색인: 만든 글자와 같은 소리 글자를 더하고, 실패한 글자는 missingKana에 올린다
    index_path = app_dir / "voice_index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    for r in rows:
        if r["result"] in ("ok", "same_sound"):
            index["kana"][r["kana"]] = r["file"]
    index["missingKana"] = sorted(set(index["missingKana"]) | set(failed))
    write_extra_comment(index)
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(json.dumps({k: summary[k] for k in ("ok", "same_sound", "failed", "total_takes", "wall_s")},
                     ensure_ascii=False))


def write_extra_comment(index: dict) -> None:
    index["generated"] = time.strftime("%Y-%m-%d")
    index.pop("credit", None)
    index["comment"] = ("글자 m4a는 tools/gen_voice_qwen.py final, 단어 m4a는 tools/gen_voice_qwen.py words"
                        "(둘 다 Qwen3-TTS Serena)가 만든다. たこ는 words 뒤에 words-extra로 다시 만든다."
                        " 탁음·반탁음·요음·외래어 조합 글자는 extra-kana, 가타카나 단어는 kata-words가 더한다"
                        "(ぢ·づ는 じ·ず 파일을 같이 쓴다). 가타카나 글자는 같은 소리의 히라가나 키로 찾는다."
                        " 값은 번들 안 m4a 파일 이름(확장자 제외).")


def kata_word_take(ctx: dict, w: dict, t: int) -> dict:
    vv = ctx["vv"]
    seed = 3000 * t + len(w["text"])
    key = f"{w['file']}_{t}"
    raw, gen_s = synth_cached(ctx, key, f"{w['text']}。", TONE["instructs"]["en1"], seed, CFG["word_max_tokens"])
    y = final_post(raw)
    write(ctx["tdir"] / f"{key}.wav", y)
    m = measure(y)
    hira = kata_to_hira(w["text"])
    moras = sum(1 for c in hira if c not in set("ゃゅょぁぃぅぇぉ"))
    pauses = len(segments(y, CFG["split"]["seg_dbfs"], 0.15, 0.03)) - 1
    clip_n = int(np.sum(np.abs(raw) >= WORDS["clip"]))
    fails = []
    if m["voiced"] > 0.25 * moras + 0.35:
        fails.append("long")
    if m["voiced"] < 0.08 * moras:
        fails.append("short")
    if moras >= 2 and m["voiced"] / moras > WORDS["slow_s_per_mora"]:
        fails.append("slow")
    if pauses > 0 and "っ" not in hira:
        fails.append("pause")
    if "silent" in m["flags"] or m["voiced"] == 0:
        fails.append("silent")
    if clip_n:
        fails.append("clip")
    if m["duration"] > EXTRA["word_file_max_s"]:
        fails.append("file_long")
    if abs(m["rms_dbfs"] - CFG["post"]["rms_dbfs"]) > EXTRA["rms_tol_db"]:
        fails.append("rms")
    v = vv.check_kata_word(ctx["rec"], y, w["text"])
    if not v["ok"]:
        fails.append("whisper")
    return {"take": t, "seed": seed, "key": key, "text": f"{w['text']}。", "gen_s": round(gen_s, 2) if gen_s else None,
            "raw_s": round(len(raw) / SR, 3), "raw_peak": round(float(np.max(np.abs(raw))), 3), "clip_samples": clip_n,
            "voiced": m["voiced"], "duration": m["duration"], "rms_dbfs": m["rms_dbfs"], "peak_dbfs": m["peak_dbfs"],
            "pauses": pauses, "f0": m["f0"], "moras": moras, "per_mora": round(m["voiced"] / moras, 3),
            "whisper": v["text"], "whisper_norm": v["norm"], "whisper_how": v["how"], "no_speech": v["no_speech"],
            "avg_logprob": v["avg_logprob"], "fails": fails}


def kata_words(script: str = "katakana", missing_only: bool = False) -> list[dict]:
    """script 장면 데이터의 단어. missing_only면 색인에 아직 없는 단어만(히라가나 まんじゅう처럼 나중에 더한 단어)."""
    scenes = json.loads((ROOT / f"KanaTrip/Resources/{script}_scenes.json").read_text(encoding="utf-8"))
    index = json.loads((ROOT / FINAL["app_dir"] / "voice_index.json").read_text(encoding="utf-8"))
    taken = set(index["kana"].values()) | {v for k, v in index["word"].items()}
    out = []
    for scene in scenes["scenes"]:
        for step in scene["steps"]:
            for w in step["words"]:
                if missing_only and w["text"] in index["word"]:
                    continue
                if any(u.get("kanji") for u in w["units"]):
                    continue
                name = index["word"].get(w["text"]) or f"word_{ascii_name(w['reading'])}"
                if w["text"] not in index["word"]:
                    if name in taken:
                        raise SystemExit(f"파일 이름이 겹친다: {name} ({w['text']})")
                    taken.add(name)
                out.append({"text": w["text"], "reading": w["reading"], "file": name, "scene": scene["id"]})
    return out


def cmd_kata_words(script: str = "katakana") -> None:
    """가타카나 단어 73개(kata-words). script="hiragana"면 색인에 없는 히라가나 단어만(hira-words, 2026-11-30 まんじゅう).
    입력·지시문·확인·뒤처리는 같다. 결과는 measurements-qwen-extra.json의 kata_words / hira_words."""
    ctx = extra_ctx()
    vv = ctx["vv"]
    app_dir, wav_dir = ROOT / FINAL["app_dir"], ROOT / WORDS["wav_dir"]
    t_start = time.perf_counter()
    rows, failed = [], []
    hira = script == "hiragana"
    targets = kata_words(script, missing_only=hira)
    if not targets:
        print("새로 만들 단어가 없다")
        return
    for w in targets:
        tries = [kata_word_take(ctx, w, 1)]
        while tries[-1]["fails"] and len(tries) <= EXTRA["word_retries"]:
            tries.append(kata_word_take(ctx, w, len(tries) + 1))
        ok = [t for t in tries if not t["fails"]]
        row = {**w, "retries": len(tries) - 1, "tries": tries}
        if not ok:
            row["result"] = "failed"
            failed.append(w["text"])
            (wav_dir / f"{w['file']}.wav").unlink(missing_ok=True)
            (app_dir / f"{w['file']}.m4a").unlink(missing_ok=True)
        else:
            pick = ok[0]
            y, _ = sf.read(ctx["tdir"] / f"{pick['key']}.wav", dtype="float64")
            wav = wav_dir / f"{w['file']}.wav"
            write(wav, y)
            dst = app_dir / f"{w['file']}.m4a"
            yb = to_m4a(wav, dst, ctx["tdir"])
            mb = measure(yb)
            vb = vv.check_kata_word(ctx["rec"], yb, w["text"])
            notes = []
            if "?" in pick["whisper"] or "？" in pick["whisper"]:
                notes.append("whisper_question")
            if pick["per_mora"] > 0.28:
                notes.append("slowish")
            row.update(result="ok", pick=pick["take"], notes=notes, m4a_bytes=dst.stat().st_size,
                       m4a_duration=mb["duration"], m4a_voiced=mb["voiced"], m4a_rms_dbfs=mb["rms_dbfs"],
                       m4a_peak_dbfs=mb["peak_dbfs"], m4a_whisper=vb["text"], m4a_whisper_ok=vb["ok"])
        rows.append(row)
        print(f"{w['text']}: {row['result']} retries {row['retries']} "
              f"{[(t['take'], t['whisper'], t['voiced'], t['fails']) for t in tries]}", flush=True)
    okrows = [r for r in rows if r["result"] == "ok"]
    preview = EXTRA["preview_words_hira" if hira else "preview_words"]
    if okrows:
        write(ROOT / preview, concat([wav_dir / f"{r['file']}.wav" for r in okrows], CFG["preview_gap_s"]))
    summary = {"model": CFG["model"], "speaker": FINAL["speaker"], "instruct": TONE["instructs"]["en1"],
               "temperature": CFG["temperature"], "max_tokens": CFG["word_max_tokens"], "whisper": vv.MODEL,
               "generated": time.strftime("%Y-%m-%d"), "wall_s": round(time.perf_counter() - t_start),
               "ok": len(okrows), "first_pass": sum(1 for r in okrows if r["retries"] == 0), "failed": failed,
               "m4a_whisper_ok": sum(1 for r in okrows if r.get("m4a_whisper_ok")),
               "whisper_calls": ctx["rec"].calls, "words": rows}
    mpath = ROOT / EXTRA["measurements"]
    old = json.loads(mpath.read_text(encoding="utf-8")) if mpath.exists() else {}
    old["hira_words" if hira else "kata_words"] = summary
    mpath.write_text(json.dumps(old, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    index_path = app_dir / "voice_index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    for r in rows:
        if r["result"] == "ok":
            index["word"][r["text"]] = r["file"]
        else:
            index["word"].pop(r["text"], None)
    index["missingWords"] = sorted(set(index["missingWords"]) | set(failed))
    write_extra_comment(index)
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(json.dumps({k: summary[k] for k in ("ok", "first_pass", "failed", "m4a_whisper_ok", "wall_s")},
                     ensure_ascii=False))


# ---------------------------------------------------------------- 최종 적용 7: 빠진 27개(글자 15, 단어 12) 다시 시도
# PM 결정(2026-11-30):
# 1) 요음·외래어 조합 글자만 소리 길이 상한 0.6 → 0.85초(기존 58자·탁음 한 글자는 0.6 그대로).
#    단어의 "박 수 x 박당 허용치(0.33초)" 상한은 기존 단어 ゆ(1박 0.37초)가 통과하지 못해 넣지 않았다(README 최종 적용 7).
# 2) 글자는 처음부터 가타카나 입력(「ブ。」「ディ。」「ウォ。」). 모델·화자·설정은 그대로.
# 3) 음높이 기준(±350센트)은 그대로, 새 시드로 파일당 12번까지.
# 넣기 전에 m4a로 바꾼 소리를 다시 받아써서 틀리면 다음 후보로 넘어간다(최종 적용 6의 うぉ 같은 경우를 막는다).
RETRY7 = {
    "long_rules": ["yoon", "smallVowel"],
    "long_max_s": 0.85,
    "new_takes": 12,
    "batch": 4,
    "take0": 21,           # 최종 적용 6의 take 1~20과 겹치지 않게
    "word_new_takes": 8,   # 단어: 처음 4번에 더해 파일당 12번까지
    "word_take0": 5,
    "tail_noise_max_dbfs": -50.0,
    "kana_file_max_s": 1.0,
}


def rejudge_long(row: dict, L: dict) -> dict:
    """요음·외래어 조합은 0.6~0.85초를 long으로 보지 않는다."""
    if L["rule"] in RETRY7["long_rules"] and "long" in row["flags"] and row["voiced"] <= RETRY7["long_max_s"]:
        row["flags"] = [f for f in row["flags"] if f != "long"]
        row["long_relaxed"] = True
    return row


def letter_take7(ctx: dict, L: dict, t: int, center: float) -> dict:
    """letter_take와 같지만 길이 상한을 묶음별로 정하고 나서 받아쓴다."""
    vv = ctx["vv"]
    r = letter_take(ctx, {**L, "_no_whisper": True}, t, center)
    rejudge_long(r, L)
    r["checks"] = [c for c in r["checks"] if c != "whisper"]
    r.pop("whisper", None)
    r.pop("whisper_ok", None)
    # PM 결정 4: 정규화 전 음량이 작았던 것은 정규화 뒤 잡음이 커진다. 원본의 끝 무음(소리 끝 50ms 뒤) 잡음 + 이득이
    # -50 dBFS를 넘으면 뺀다(최종 적용 6에 넣은 글자 중앙 -71, にゃ -35). 파일이 앱 테스트 상한(1.0초)을 넘어도 뺀다.
    raw, _ = sf.read(ctx["tdir"] / f"{r['key']}_raw.wav", dtype="float64")
    r["tail_noise_dbfs"] = tail_noise(raw, r["rms_dbfs"])
    if r["tail_noise_dbfs"] is not None and r["tail_noise_dbfs"] > RETRY7["tail_noise_max_dbfs"]:
        r["checks"].append("tail_noise")
    if r["duration"] > RETRY7["kana_file_max_s"]:
        r["checks"].append("file_long")
    if not r["flags"] and not r["checks"]:
        y, _ = sf.read(ctx["tdir"] / f"{r['key']}.wav", dtype="float64")
        v = vv.check_mora(ctx["rec"], y, L["kana"], vv.KANA_METHODS)
        r["whisper"] = {k: v[k]["text"] for k in vv.KANA_METHODS}
        r["whisper_ok"] = any(v[k]["ok"] for k in vv.KANA_METHODS)
        if not r["whisper_ok"]:
            r["checks"].append("whisper")
    r["good"] = not r["flags"] and not r["checks"]
    return r


def tail_noise(raw: np.ndarray, rms_after: float) -> float | None:
    """원본의 끝 무음(-45 dBFS 소리 구간 끝 50ms 뒤부터) 10ms 창 RMS 중앙값에 뒤처리 이득을 더한 값(dBFS).
    같은 수준의 잡음이 소리 밑과 꼬리에 깔려 있다고 보고 정규화 뒤 잡음 수준으로 쓴다. 끝 무음이 없으면 None."""
    n = SR // 100
    vs, ve = voiced_bounds(raw, CFG["measure"]["silence_dbfs"])
    if ve <= vs:
        return None
    rr = frame_rms(raw, n)[(ve + n - 1) // n + 5:]
    rr = rr[rr > 0]
    if not len(rr):
        return None
    gain = rms_after - db(float(np.sqrt(np.mean(raw[vs:ve] ** 2))))
    return round(db(float(np.median(rr))) + gain, 1)


def install_letter7(ctx: dict, L: dict, cands: list[dict]) -> dict | None:
    """좋은 후보를 순서대로 m4a로 바꿔 다시 받아쓰고, 맞는 첫 후보를 넣는다."""
    vv = ctx["vv"]
    app_dir, wav_dir = ROOT / FINAL["app_dir"], ROOT / FINAL["wav_dir"]
    for p in sorted(cands, key=lambda r: (r["pitch_off_c"] or 1200) / 300 + r["score"]):
        y, _ = sf.read(ctx["tdir"] / f"{p['key']}.wav", dtype="float64")
        tmp_wav, tmp_m4a = ctx["tdir"] / "_try.wav", ctx["tdir"] / "_try.m4a"
        write(tmp_wav, y)
        yb = to_m4a(tmp_wav, tmp_m4a, ctx["tdir"])
        vb = vv.check_mora(ctx["rec"], yb, L["kana"], vv.KANA_METHODS)
        p["m4a_whisper"] = {k: vb[k]["text"] for k in vv.KANA_METHODS}
        if not any(vb[k]["ok"] for k in vv.KANA_METHODS):
            p["m4a_rejected"] = True
            continue
        write(wav_dir / f"{L['file']}.wav", y)
        dst = app_dir / f"{L['file']}.m4a"
        tmp_m4a.replace(dst)
        mb = measure(yb)
        return dict(result="ok", pick=p["take"], m4a_bytes=dst.stat().st_size, m4a_duration=mb["duration"],
                    m4a_voiced=mb["voiced"], m4a_rms_dbfs=mb["rms_dbfs"], m4a_peak_dbfs=mb["peak_dbfs"],
                    m4a_whisper=p["m4a_whisper"], m4a_whisper_ok=True)
    return None


def cmd_retry7(only: list[str] | None = None, tag: str = "retry7") -> None:
    """only를 주면 그 글자만 다시 한다(이미 넣은 글자도 빼고 다시 고른다). 단어는 건너뛴다."""
    ctx = extra_ctx()
    vv = ctx["vv"]
    center = json.loads((ROOT / FINAL["measurements"]).read_text(encoding="utf-8"))["f0_center"]
    mpath = ROOT / EXTRA["measurements"]
    meas = json.loads(mpath.read_text(encoding="utf-8"))
    index_path = ROOT / FINAL["app_dir"] / "voice_index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    t_start = time.perf_counter()
    letters = {L["kana"]: L for L in extra_letters_all()}
    out_kana = []
    if only:
        for kana in only:
            if kana in index["kana"]:
                del index["kana"][kana]
                index["missingKana"] = sorted(set(index["missingKana"]) | {kana})
    for kana in only or list(index["missingKana"]):
        L = dict(letters[kana])
        prev = next(r for r in meas["kana"]["kana"] if r["kana"] == kana)
        for t in [r for r in meas.get("retry7", {}).get("kana", []) if r["kana"] == kana]:
            prev = {**prev, "takes": prev["takes"] + [x for x in t["new_takes"]]}
        # (가) 최종 적용 6의 후보를 새 길이 기준으로 다시 판정(원본은 build/에 있어 다시 합성하지 않는다)
        old = [letter_take7(ctx, {**L, "text": t["text"].removesuffix("。")}, t["take"], center) for t in prev["takes"]]
        good = [r for r in old if r["good"]]
        res = install_letter7(ctx, L, good) if good else None
        new = []
        # (나) 가타카나 입력으로 새 시드 12번까지
        if not res:
            kata = "".join(chr(ord(c) + 0x60) if "ぁ" <= c <= "ゖ" else c for c in kana)
            L["text"] = kata
            t = RETRY7["take0"]
            while len(new) < RETRY7["new_takes"]:
                for _ in range(RETRY7["batch"]):
                    new.append(letter_take7(ctx, L, t, center))
                    t += 1
                good = [r for r in new if r["good"]]
                if good and (res := install_letter7(ctx, L, good)):
                    break
        row = {"kana": kana, "rule": L["rule"], "file": L["file"], "rejudged": old, "new_takes": new,
               **(res or {"result": "failed"})}
        out_kana.append(row)
        if res:
            index["kana"][kana] = L["file"]
            index["missingKana"].remove(kana)
        else:
            (ROOT / FINAL["app_dir"] / f"{L['file']}.m4a").unlink(missing_ok=True)
            (ROOT / FINAL["wav_dir"] / f"{L['file']}.wav").unlink(missing_ok=True)
        src = "rejudged" if res and any(r["take"] == res["pick"] for r in old) else "new"
        print(f"{kana}: {row['result']} {src if res else ''} pick {row.get('pick')} "
              f"new {len(new)} m4a {row.get('m4a_whisper')}", flush=True)
        if not res:
            print("   ", [(r["take"], r["voiced"], r["flags"], r["checks"], r.get("whisper"), r.get("m4a_whisper"))
                         for r in old + new if r["good"] or "whisper" in r], flush=True)
    # 단어: 길이 기준은 그대로, 새 시드로 파일당 12번까지
    out_words = []
    names = {w["text"]: w for w in kata_words()}
    for text in [] if only else list(index["missingWords"]):
        w = names[text]
        tries = []
        for i in range(RETRY7["word_new_takes"]):
            tries.append(kata_word_take(ctx, w, RETRY7["word_take0"] + i))
            if not tries[-1]["fails"]:
                break
        row = {**w, "tries": tries, "result": "failed"}
        if not tries[-1]["fails"]:
            pick = tries[-1]
            y, _ = sf.read(ctx["tdir"] / f"{pick['key']}.wav", dtype="float64")
            wav = ROOT / WORDS["wav_dir"] / f"{w['file']}.wav"
            write(wav, y)
            dst = ROOT / FINAL["app_dir"] / f"{w['file']}.m4a"
            yb = to_m4a(wav, dst, ctx["tdir"])
            vb = vv.check_kata_word(ctx["rec"], yb, text)
            mb = measure(yb)
            if vb["ok"]:
                row.update(result="ok", pick=pick["take"], m4a_bytes=dst.stat().st_size, m4a_duration=mb["duration"],
                           m4a_voiced=mb["voiced"], m4a_rms_dbfs=mb["rms_dbfs"], m4a_peak_dbfs=mb["peak_dbfs"],
                           m4a_whisper=vb["text"], m4a_whisper_ok=True)
                index["word"][text] = w["file"]
                index["missingWords"].remove(text)
            else:
                wav.unlink()
                dst.unlink()
                row["m4a_whisper"] = vb["text"]
        out_words.append(row)
        print(f"{text}: {row['result']} {[(t['take'], t['whisper'], t['voiced'], t['fails']) for t in tries]}", flush=True)
    meas[tag] = {"settings": RETRY7, "generated": time.strftime("%Y-%m-%d"),
                      "wall_s": round(time.perf_counter() - t_start), "whisper_calls": ctx["rec"].calls,
                      "kana": out_kana, "words": out_words,
                      "still_missing_kana": index["missingKana"], "still_missing_words": index["missingWords"]}
    mpath.write_text(json.dumps(meas, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    write_extra_comment(index)
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(json.dumps({"missingKana": index["missingKana"], "missingWords": index["missingWords"]}, ensure_ascii=False))


# ---------------------------------------------------------------- 최종 적용 8: 녹음 없는 6글자(ぱ ぶ ぽ じょ でぃ うぉ) 다시 시도
# 사용자 신고(2026-12-07) "파 소리가 이상하다": ぱ가 녹음이 없어 내장 음성으로 읽혔다. 기준은 최종 적용 7 그대로다
# (letter_take7과 같은 이상치·음높이·RMS·끝 잡음·파일 길이, 받아쓰기 P·R3 중 하나, 넣기 전 m4a 다시 받아쓰기).
# 방법은 위에서부터 시도하고, 한 방법에서 넣으면 그 글자는 멈춘다.
#  A: 예전과 같은 입력(「ぱ。」「パ。」)을 새 시드로.
#  B: 입력을 바꿔(「パ、パ、パ。」 등) 읽게 하고 소리 묶음 하나(첫째·가운데)를 잘라 낸다. 잘라 낸 뒤 뒤처리는 final_post와 같다.
#  C: 이미 넣은 단어 녹음(같은 Serena)에서 그 박을 잘라 낸다(パスポート의 パ·ポ).
RETRY8 = {
    "a_takes": 12,            # A: 입력꼴마다 새 시드 수(히라가나 12 + 가타카나 12 = 글자당 24번)
    "a_take0": 41,            # 최종 적용 6·7의 take 1~32와 겹치지 않게
    "b_forms": ["{k}、{k}、{k}。", "{k}、{k}。"],   # B: 입력꼴(가타카나 표기로 넣는다). 묶음 첫째와(3번이면) 가운데를 후보로 쓴다
    "b_takes": 12,            # B: 입력꼴마다 새 시드 수(2꼴 x 12 = 글자당 24번 합성, 후보는 최대 36개)
    "b_take0": 101,
    "b_max_tokens": 80,
    "c_words": {"ぱ": ("word_pasupoto", 0), "ぽ": ("word_pasupoto", 1)},  # C: 단어 wav와 몇째 소리 묶음(0부터)
    "c_fric_db": -3.0,        # C: 3kHz 위 에너지 비율(dB)이 이 이상이면 마찰(ス)로 보고 끊는다
    "c_fric_zcr": 0.4,        # C: 그리고 영교차율이 이 이상
}


def kata_of(kana: str) -> str:
    return "".join(chr(ord(c) + 0x60) if "ぁ" <= c <= "ゖ" else c for c in kana)


def cut_piece(y: np.ndarray, which: str) -> tuple[np.ndarray | None, int]:
    """X、X(、X)。에서 묶음(-40 dBFS) 하나를 잘라 낸다. which: first | middle.
    경계는 cut_middle과 같다: 묶음 바깥으로 -60 dBFS까지 넓히되 이웃 틈의 가운데를 넘지 않는다. 페이드는 뒤처리에서 한다."""
    sp = CFG["split"]
    segs = segments(y, sp["seg_dbfs"], sp["min_gap_s"], sp["min_seg_s"])
    if which == "middle" and len(segs) != 3 or which == "first" and len(segs) < 2:
        return None, len(segs)
    i = 1 if which == "middle" else 0
    s1, e1 = segs[i]
    lo = (segs[i - 1][1] + s1) // 2 if i else 0
    hi = (e1 + segs[i + 1][0]) // 2
    n = SR // 100
    thr = 10 ** (CFG["measure"]["floor_dbfs"] / 20)
    a = s1
    while a - n >= lo and np.sqrt(np.mean(y[a - n:a] ** 2)) >= thr:
        a -= n
    b = e1
    while b + n <= hi and np.sqrt(np.mean(y[b:b + n] ** 2)) >= thr:
        b += n
    return y[a:b], len(segs)


def cut_word_mora(y: np.ndarray, seg: int) -> tuple[np.ndarray | None, dict]:
    """단어 wav에서 seg번째 소리 묶음(-40 dBFS, cut_piece와 같은 경계)을 잘라 내고, 그 안에서 뒤 자음의 마찰
    (3kHz 위 에너지 비율이 c_fric_db 이상이고 영교차율이 c_fric_zcr 이상인 10ms 창, 묶음 시작 50ms 뒤부터)이
    시작되면 거기서 끊는다(パス의 ス). 단어 녹음은 주기성(NACF)이 낮아 모음 구간을 F0로는 가르지 못했다."""
    sp = CFG["split"]
    segs = segments(y, sp["seg_dbfs"], sp["min_gap_s"], sp["min_seg_s"])
    info: dict = {"segs": [[round(a / SR, 3), round(b / SR, 3)] for a, b in segs]}
    if seg >= len(segs):
        return None, info
    n = SR // 100
    s1, e1 = segs[seg]
    lo = (segs[seg - 1][1] + s1) // 2 if seg else 0
    hi = (e1 + segs[seg + 1][0]) // 2 if seg + 1 < len(segs) else len(y)
    thr = 10 ** (CFG["measure"]["floor_dbfs"] / 20)
    a = s1
    while a - n >= lo and np.sqrt(np.mean(y[a - n:a] ** 2)) >= thr:
        a -= n
    b = e1
    while b + n <= hi and np.sqrt(np.mean(y[b:b + n] ** 2)) >= thr:
        b += n
    freqs = np.fft.rfftfreq(2 * n, 1 / SR)
    for i in range(s1 + 5 * n, e1, n):
        x = y[i:i + 2 * n]
        if len(x) < 2 * n:
            break
        spec = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
        hf = 10 * math.log10(spec[freqs >= 3000].sum() / (spec.sum() + 1e-12) + 1e-12)
        zcr = float(np.mean(np.abs(np.diff(np.sign(x)))) / 2)
        if hf >= RETRY8["c_fric_db"] and zcr >= RETRY8["c_fric_zcr"]:
            b = i
            info["fricative_s"] = round(i / SR, 3)
            break
    info["cut_s"] = [round(a / SR, 3), round(b / SR, 3)]
    return y[a:b], info


def judge_letter_wav(ctx: dict, L: dict, key: str, raw: np.ndarray, center: float, meta: dict) -> dict:
    """잘라 낸 원본(raw)을 final_post로 처리하고 letter_take7과 같은 기준으로 판정한다."""
    vv = ctx["vv"]
    y = final_post(raw)
    write(ctx["tdir"] / f"{key}.wav", y)
    m = measure(y)
    m["score"] = score(m)
    fe = letter_features(y)
    vs, ve = voiced_bounds(raw, CFG["measure"]["silence_dbfs"])
    checks = []
    off = round(abs(1200 * math.log2(m["f0"] / center))) if m["f0"] else None
    if off is None or off > FINAL["pitch_off_c"]:
        checks.append("pitch_off")
    if L["kana"] in EXTRA["h_kana"] and (fe["h_noise_s"] or 0) < FINAL["h_noise_min_s"]:
        checks.append("no_h")
    if abs(m["rms_dbfs"] - CFG["post"]["rms_dbfs"]) > EXTRA["rms_tol_db"]:
        checks.append("rms")
    r = {**meta, "key": key, "raw_s": round(len(raw) / SR, 3),
         "raw_rms_dbfs": db(float(np.sqrt(np.mean(raw[vs:ve] ** 2)))) if ve > vs else -120.0,
         **{k: m[k] for k in ("duration", "voiced", "rms_dbfs", "peak_dbfs", "decay_s", "segs", "f0", "f0_sd_c",
                              "f0_jump_c", "flags", "score")},
         "pitch_off_c": off, "h_noise_s": fe["h_noise_s"], "onset_s": fe["onset_s"], "checks": checks}
    rejudge_long(r, L)
    r["tail_noise_dbfs"] = tail_noise(raw, r["rms_dbfs"])
    if r["tail_noise_dbfs"] is not None and r["tail_noise_dbfs"] > RETRY7["tail_noise_max_dbfs"]:
        checks.append("tail_noise")
    if r["duration"] > RETRY7["kana_file_max_s"]:
        checks.append("file_long")
    if not r["flags"] and not checks:
        v = vv.check_mora(ctx["rec"], y, L["kana"], vv.KANA_METHODS)
        r["whisper"] = {k: v[k]["text"] for k in vv.KANA_METHODS}
        r["whisper_ok"] = any(v[k]["ok"] for k in vv.KANA_METHODS)
        if not r["whisper_ok"]:
            checks.append("whisper")
    r["good"] = not r["flags"] and not checks
    return r


def retry8_method(ctx: dict, L: dict, method: str, center: float) -> list[dict]:
    """한 방법의 후보를 모두 만들고 판정한다(넣기는 부른 쪽에서)."""
    kana, rows = L["kana"], []
    if method == "A":
        for text in (kana, kata_of(kana)):
            base = RETRY8["a_take0"] + (0 if text == kana else 20)
            for t in range(base, base + RETRY8["a_takes"]):
                r = letter_take7(ctx, {**L, "text": text}, t, center)
                r["method"] = "A"
                rows.append(r)
        return rows
    if method == "B":
        kata = kata_of(kana)
        for fi, form in enumerate(RETRY8["b_forms"]):
            text = form.format(k=kata)
            for j in range(RETRY8["b_takes"]):
                t = RETRY8["b_take0"] + 20 * fi + j
                seed = 1000 * t + sum(ord(c) for c in kana)
                skey = f"{L['file']}_b{fi}_{t}"
                raw, gen_s = synth_cached(ctx, skey, text, FINAL["instruct"], seed, RETRY8["b_max_tokens"])
                for which in ("first", "middle") if form.count("{k}") == 3 else ("first",):
                    piece, nseg = cut_piece(raw, which)
                    meta = {"method": "B", "take": t, "seed": seed, "text": text, "cut": which, "raw_segs": nseg,
                            "gen_s": round(gen_s, 2) if gen_s else None, "src_s": round(len(raw) / SR, 3)}
                    if piece is None:
                        rows.append({**meta, "key": f"{skey}_{which}", "good": False, "flags": [],
                                     "checks": [f"segs_{nseg}"], "voiced": None, "f0": None, "pitch_off_c": None})
                        continue
                    rows.append(judge_letter_wav(ctx, L, f"{skey}_{which}", piece, center, meta))
        return rows
    if method == "C":
        if kana not in RETRY8["c_words"]:
            return []
        name, run = RETRY8["c_words"][kana]
        src = ROOT / WORDS["wav_dir"] / f"{name}.wav"
        y, _ = sf.read(src, dtype="float64")
        piece, info = cut_word_mora(y, run)
        meta = {"method": "C", "take": 0, "text": name, "src": str(src.relative_to(ROOT)), **info}
        if piece is None:
            return [{**meta, "key": f"{L['file']}_c_{name}", "good": False, "flags": [], "checks": ["no_run"]}]
        return [judge_letter_wav(ctx, L, f"{L['file']}_c_{name}", piece, center, meta)]
    raise SystemExit(f"모르는 방법: {method}")


def cmd_retry8(only: list[str] | None, methods: list[str], tag: str = "retry8") -> None:
    ctx = extra_ctx()
    center = json.loads((ROOT / FINAL["measurements"]).read_text(encoding="utf-8"))["f0_center"]
    mpath = ROOT / EXTRA["measurements"]
    meas = json.loads(mpath.read_text(encoding="utf-8"))
    index_path = ROOT / FINAL["app_dir"] / "voice_index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    t_start = time.perf_counter()
    letters = {L["kana"]: L for L in extra_letters_all()}
    out = []
    for kana in only or list(index["missingKana"]):
        if kana not in index["missingKana"]:
            print(f"{kana}: missingKana에 없어 건너뜀", flush=True)
            continue
        L = dict(letters[kana])
        row = {"kana": kana, "rule": L["rule"], "file": L["file"], "methods": {}, "result": "failed"}
        for method in methods:
            cands = retry8_method(ctx, L, method, center)
            good = [r for r in cands if r["good"]]
            res = install_letter7(ctx, L, good) if good else None
            row["methods"][method] = cands
            fails: dict = {}
            for r in cands:
                for x in r["flags"] + r["checks"]:
                    fails[x] = fails.get(x, 0) + 1
            print(f"{kana} {method}: 후보 {len(cands)}, 받아쓰기 {sum(1 for r in cands if 'whisper' in r)}, "
                  f"좋음 {len(good)}, 걸린 것 {fails}", flush=True)
            for r in cands:
                if "whisper" in r:
                    print("    ", r.get("text"), r.get("cut", ""), r["take"], r["voiced"], r["f0"], r["pitch_off_c"],
                          r["whisper"], r.get("m4a_whisper"), flush=True)
            if res:
                row.update(res, method=method)
                index["kana"][kana] = L["file"]
                index["missingKana"].remove(kana)
                print(f"{kana}: 넣음 방법 {method} pick {res['pick']} m4a {res['m4a_whisper']}", flush=True)
                break
        out.append(row)
    meas[tag] = {"settings": {"retry8": {k: (list(v) if isinstance(v, tuple) else v) for k, v in RETRY8.items()},
                              "retry7": RETRY7, "methods": methods},
                 "generated": time.strftime("%Y-%m-%d"), "wall_s": round(time.perf_counter() - t_start),
                 "whisper_calls": ctx["rec"].calls, "kana": out, "still_missing_kana": index["missingKana"]}
    mpath.write_text(json.dumps(meas, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    write_extra_comment(index)
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(json.dumps({"missingKana": index["missingKana"], "wall_s": meas[tag]["wall_s"]}, ensure_ascii=False))


def extra_letters_all() -> list[dict]:
    """extra_letters와 같지만 이미 색인에 있는 글자도 돌려준다(다시 시도용)."""
    derived = json.loads((ROOT / "KanaTrip/Resources/derived_kana.json").read_text(encoding="utf-8"))
    out, seen = [], set()
    for script in ("hiragana", "katakana"):
        for char, v in derived[script].items():
            hira = kata_to_hira(char)
            if hira in seen or v["rule"] in ("sokuon", "chouon") or hira in EXTRA["same_sound"]:
                continue
            seen.add(hira)
            text = char if v["rule"] in EXTRA["kata_input_rules"] else hira
            out.append({"kana": hira, "char": char, "rule": v["rule"], "romaji": v["romaji"], "text": text,
                        "same_as": None,
                        "file": EXTRA["name_override"].get(hira, f"kana_{ascii_name(v['romaji'])}")})
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("speakers")
    r8 = sub.add_parser("retry8")
    r8.add_argument("--kana", default="", help="쉼표로 구분한 글자만(기본: missingKana 전부)")
    r8.add_argument("--methods", default="A,B,C", help="위에서부터 시도할 방법(A 새 시드, B 입력 바꿔 자르기, C 단어에서 자르기)")
    r8.add_argument("--tag", default="retry8", help="measurements-qwen-extra.json에 남길 키")
    r7x = sub.add_parser("retry7")
    r7x.add_argument("--kana", default="", help="쉼표로 구분한 글자만 다시(단어는 건너뜀)")
    r7x.add_argument("--tag", default="retry7", help="measurements-qwen-extra.json에 남길 키")
    sub.add_parser("extra-kana")
    sub.add_parser("kata-words")
    sub.add_parser("hira-words")
    wf = sub.add_parser("words")
    wf.add_argument("--select-only", action="store_true", help="만든 원본(build/voice_words)에서 다시 확인·고르기만")
    wx = sub.add_parser("words-extra")
    wx.add_argument("--select-only", action="store_true", help="만든 원본(build/voice_words)에서 다시 확인·고르기만")
    fin = sub.add_parser("final")
    fin.add_argument("--select-only", action="store_true", help="만든 후보(build/voice_final)에서 다시 고르기만")
    w8 = sub.add_parser("words8")
    w8.add_argument("--select-only", action="store_true")
    sub.add_parser("probe7")
    r7 = sub.add_parser("round7")
    r7.add_argument("--variants", default="T0,T1,T2,T3,T4")
    r6 = sub.add_parser("round6")
    r6.add_argument("--takes", type=int, default=CFG["takes"])
    r6.add_argument("--letters", default="", help="쉼표로 구분한 가나(기본: 11자 전부)")
    r6.add_argument("--methods", default="Q1,Q1b,Q2,Q3")
    r6.add_argument("--no-words", action="store_true")
    r6.add_argument("--temperature", type=float, default=CFG["temperature"])
    a = ap.parse_args()
    if a.cmd == "round6":
        CFG["temperature"] = a.temperature
    if a.cmd == "speakers":
        cmd_speakers()
    elif a.cmd == "retry8":
        cmd_retry8([x for x in a.kana.split(",") if x] or None, [x for x in a.methods.split(",") if x], a.tag)
    elif a.cmd == "retry7":
        cmd_retry7([x for x in a.kana.split(",") if x] or None, a.tag)
    elif a.cmd == "extra-kana":
        cmd_extra_kana()
    elif a.cmd == "kata-words":
        cmd_kata_words()
    elif a.cmd == "hira-words":
        cmd_kata_words("hiragana")
    elif a.cmd == "final":
        cmd_final(a.select_only)
    elif a.cmd == "words8":
        cmd_words8(a.select_only)
    elif a.cmd == "words":
        cmd_words(a.select_only)
    elif a.cmd == "words-extra":
        cmd_words_extra(a.select_only)
    elif a.cmd == "probe7":
        cmd_probe7()
    elif a.cmd == "round7":
        cmd_round7([x for x in a.variants.split(",") if x])
    else:
        cmd_round6(a.takes, [x for x in a.letters.split(",") if x] or None,
                   [x for x in a.methods.split(",") if x], not a.no_words)


if __name__ == "__main__":
    main()
