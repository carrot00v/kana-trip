#!/usr/bin/env python3
"""스타일 비교 배치(gen_style_compare.py)의 진행률과 남은 시간을 보여준다.

  python3 tools/gen_progress.py [전체 장수, 기본 36]
"""

import sys
import time
from datetime import datetime, timedelta
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "docs" / "design" / "assets" / "compare"

total = int(sys.argv[1]) if len(sys.argv) > 1 else 36
times = sorted(p.stat().st_mtime for p in OUT.glob("*.png"))
done = len(times)
print(f"완료 {done}/{total}장 ({done * 100 // total}%)")
if done >= total:
    sys.exit(0)
if done < 2:
    print("남은 시간: 두 장 이상 나와야 계산할 수 있음")
    sys.exit(0)
recent = times[-6:]
per = (recent[-1] - recent[0]) / (len(recent) - 1)
left = (total - done) * per - (time.time() - times[-1])
eta = datetime.now() + timedelta(seconds=max(left, 0))
print(f"장당 평균 {per / 60:.1f}분 · 남은 시간 약 {max(left, 0) / 60:.0f}분 · 예상 완료 {eta:%H:%M}")
