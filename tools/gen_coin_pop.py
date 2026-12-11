#!/usr/bin/env python3
"""C2 2장 동전의 "뿅" 소리를 합성한다 (docs/design/scene-done-split.md 6.4).

  python3 tools/gen_coin_pop.py

- 표준 라이브러리(math, wave, struct)로 WAV를 쓰고 macOS 기본 `afconvert`로 CAF(16bit PCM)로 바꾼다.
- 출력: KanaTrip/Resources/Sound/coin_pop.caf (44.1kHz, 모노, 160ms). 직접 합성이라 출처 표기가 필요 없다.
- 크기(최고점 -6dBFS)는 시작값이다. 단어 소리보다 작게 들리는지는 실기기에서 귀로 맞춘다(10.4).
"""

import math
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "KanaTrip" / "Resources" / "Sound" / "coin_pop.caf"

SAMPLE_RATE = 44_100
DURATION = 0.160          # 초
SWEEP_END = 0.070         # 0~70ms에 주파수가 지수로 오른다
FREQ_START = 520.0        # Hz
FREQ_END = 1560.0         # Hz (한 옥타브 반 위)
HARMONIC_DB = -14.0       # 2배음
ATTACK = 0.004            # 0~4ms 선형으로 0 → 1 (딸깍 없음)
DECAY_TAU = 0.045         # 4ms부터 지수 감쇠
TAPER_START = 0.150       # 150~160ms 코사인으로 0까지
PEAK_DBFS = -6.0


def phase(t):
    """기본음의 위상(라디안). 주파수를 적분한 값."""
    ratio = FREQ_END / FREQ_START
    k = math.log(ratio) / SWEEP_END
    if t <= SWEEP_END:
        return 2 * math.pi * FREQ_START * (math.exp(k * t) - 1) / k
    return phase(SWEEP_END) + 2 * math.pi * FREQ_END * (t - SWEEP_END)


def envelope(t):
    if t < ATTACK:
        env = t / ATTACK
    else:
        env = math.exp(-(t - ATTACK) / DECAY_TAU)
    if t >= TAPER_START:
        env *= 0.5 * (1 + math.cos(math.pi * (t - TAPER_START) / (DURATION - TAPER_START)))
    return env


def synthesize():
    harmonic = 10 ** (HARMONIC_DB / 20)
    count = round(SAMPLE_RATE * DURATION)
    raw = []
    for n in range(count):
        t = n / SAMPLE_RATE
        p = phase(t)
        raw.append(envelope(t) * (math.sin(p) + harmonic * math.sin(2 * p)))
    peak = max(abs(v) for v in raw) or 1
    gain = 10 ** (PEAK_DBFS / 20) / peak
    return [v * gain for v in raw]


def main():
    samples = synthesize()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "coin_pop.wav"
        with wave.open(str(wav_path), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SAMPLE_RATE)
            w.writeframes(b"".join(struct.pack("<h", max(-32768, min(32767, round(v * 32767)))) for v in samples))
        result = subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16", str(wav_path), str(OUT)],
                                capture_output=True, text=True)
        if result.returncode != 0:
            print(result.stderr, file=sys.stderr)
            return 1
    peak = max(abs(v) for v in samples)
    print(f"{OUT.relative_to(ROOT)}  {len(samples)} samples, {DURATION * 1000:.0f}ms, "
          f"peak {20 * math.log10(peak):.1f}dBFS ({OUT.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
