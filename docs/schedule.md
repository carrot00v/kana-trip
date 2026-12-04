# 일정

PM(메인 세션)이 관리한다. 기획 결정과 미정 항목은 [PLAN.md](../PLAN.md)에 두고, 이 문서에는 일정과 우선순위, 보류 작업만 둔다.

## 보류 작업

지금 할 수 없어 미룬 작업이다. 조건이 갖춰지면 위에서부터 처리하고, 끝난 줄은 지운다(기록은 git에 남는다).

| 올린 날 | 작업 | 미룬 이유 | 다시 할 조건 | 참고 |
|---|---|---|---|---|
| 2026-11-24 | 료칸 홈 바탕 풍경 | 1·2차 후보 8장이 모두 탈락(선 굵기 N4 6% 초과, 정면이 얼굴로 읽힘). 같은 실패 두 번이라 규칙상 PM 판단 필요 | 이슈 #7에서 사용자가 방향(탈락 후보 중 고르기 / 건물을 작게 다시 그리기 / 비워 두기)을 고르면 | `docs/design/home-backdrop.md`, `docs/design/backdrop-art/verdicts.json`, `docs/review/backdrop-ryokan-r2.png` |
| 2026-12-05 | 가타카나 단어 그림: 새로 그릴 52장(우선순위 1이 17장), 기존 그림 재사용 2개(ヒレ, カツ), 그림 없음 권장 3개(ノンアルコール, マツキヨ, ハイオク) | 주문서는 끝남(2026-12-05). 우선순위 1의 16장(カップヌードル 제외)을 시작했으나 첫 장이 30분 넘게 안 나와 멈춤: 맥의 스왑 32GB가 거의 다 찼고 ComfyUI가 응답하지 않음. 그려진 그림 없음. 그림 없음 3개·재사용·상표 단어 처리는 사용자 결정 대기(이슈) | ComfyUI를 다시 시작하고 `curl -s -m 2 http://127.0.0.1:8188/system_stats`가 응답하면 `gen_word_art.py --only`(목록은 `tools/word_art_katakana.json`의 새 16개, `--count 1 --seed 20261205`)로 우선순위 1부터 | `docs/content/word-images.md` 6번, `tools/word_art_katakana.json`, `docs/design/word-art/brief.md` 5.5 |
| 2026-12-05 | 가타카나 8장면 홈 바탕 풍경 (cafe, restaurant, drinks, konbini, drugstore, hotel, rentacar, airport) | 주문서는 끝남(2026-12-05, 료칸 실패를 피하는 조건 K1~K9 포함). 후보 44~48장에 3.6~5.5시간이 걸리고, 식당 풍경을 포장마차로 둘지와 편의점·드럭스토어 간판 색이 실제 체인과 닮았는지 판단이 필요함 | 사용자가 생성 시작을 정하면. 고른 8장은 장면 이름 없이 사용자에게 보여 확인 | `docs/design/home-backdrop.md` 7.10 |
| 2026-12-05 | 신사 띠의 지도 스티커 おまいり (`map_sticker_omairi`) | 지도를 다시 만들며 스티커가 바뀌었는데 내보낸 파일이 없음. 새로 그릴 필요 없이 기존 단어 그림에서 내보내면 됨 | 다음 developer 작업 때 `tools/build_map_art.py`로 | PLAN.md 8번 |
