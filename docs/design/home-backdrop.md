# 홈 바탕 고르기 (배경 안 3)

- 작성일: 2026-11-21 (designer)
- 상태: **확정 사양** (화면·그림·데이터). 기획 결정이 필요한 곳은 0.2에 모았고, 결정 전에는 0.2의 "결정 전 임시 동작"으로 구현한다
- 근거: 이슈 #7 사용자 답 "3안으로, 스킨, 그냥 다 열리게"(2026-11-21). PM 해석: 배경은 안 3(장면마다 넓은 풍경을 모아 홈 바탕으로 고름), 탭 이름은 "스킨" 그대로, 색 5개는 처음부터 모두 열림
- 기준 문서: [app-skin.md](app-skin.md)(색 스킨, 2.4 대비 기준, 5번 K 스킨 탭), [home-map.md](home-map.md) 1~5번(안 A)과 11번(구현 메모), [visual-rules.md](visual-rules.md) 1.4·6.2·8.4, [scene-art/brief.md](scene-art/brief.md) 3·4·6번, [reward-flow.md](reward-flow.md) 3.2·3.5·6.2, `docs/content/reward-system.md` 2.3·7번, `PLAN.md` 3·4번, CLAUDE.md "그림 생성"
- 이 문서만 보고 (1) 풍경 8장 생성과 선별, (2) 홈 바탕 구현, (3) K에서 고르기를 할 수 있게 썼다. 색 전부 열기는 app-skin.md "2026-11-21 개정 2"

수치는 pt다(안드로이드는 같은 숫자를 dp로). 기준 화면은 402×874pt(iPhone 17), 함께 360·375·393·440pt 폭을 센다. 화면 기호는 app-skin.md와 같다(H 홈, K 기리 꾸미기, C2 장면 완료).

## 0. 요약

| 정한 것 | 값 | 절 |
|---|---|---|
| 무엇 | 장면마다 그 장소의 **바깥 풍경** 한 장(가로 2:1 띠). 끝낸 장면의 풍경 가운데 하나를 홈 바탕으로 고른다. 처음은 "없음"(지금 단색 바탕) | 1, 4 |
| 어디에 | H의 지도 뷰포트 **위 끝에 붙은 화면 폭 × 폭의 절반** 띠 하나. **스크롤해도 움직이지 않는다** | 2.1, 2.2 |
| 세기 | 라이트: 바탕색 위에 **곱하기**(multiply), 불투명도 약 0.28. 다크: **스크린**(screen), 불투명도 약 0.18(2026-11-23에 0.13에서 올림). 값은 도구가 그림마다 계산해 `backdrops.json`에 적는다. 흐림 없음 | 2.3 |
| 대비 | 풍경 위에 **글자를 바로 놓지 않는다.** 칸·말풍선은 제 면이, 면이 없는 것(띠 글자, 점선 점, 띠 그림, 표지 글자)은 2pt 바탕색 테가 풍경과 떼어 놓는다. 풍경 자체는 라이트 휘도 ≥ 0.55, 다크 ≤ 0.06 | 2.4 |
| 장면 그림과의 겹침 | 자리(위 띠 vs 스크롤되는 72pt), 세기(씻긴 판화 vs 원래 색), 테(띠 그림 밑 4pt 받침), 내용(바깥 장소 vs 대표 물건, 같은 대상 금지)으로 가른다 | 2.5 |
| 색 스킨과 | 바탕색은 그대로 보이고 풍경이 그 위에 찍힌다(곱하기·스크린이라 풍경이 없는 곳은 정확히 그 색). 한 그림이 5색 × 2모드에 맞게 불투명도를 정한다 | 2.6 |
| 다크 | **따로 그리지 않는다.** 같은 그림을 스크린으로 옅게 | 2.7 |
| 고르는 곳 | K "스킨" 탭 안, 색 줄 아래 "홈 바탕" 줄(없음 + 장면 칸, 3열, 아이템 칸 규격. 가타카나가 들어오면 최대 17칸 6행) | 4 |
| 얻는 법 (추천, 기획 결정) | 장면을 처음 끝내면 그 장면 풍경이 열린다. 값 없음, 자동으로 바꾸지 않음 | 3 |
| 저장 | `RewardState.backdrop` = 장면 id (없으면 없음) | 6.2 |
| 그림 | 히라가나 8장 + 가타카나 8장(7.10), 1280×640 생성, 장면당 후보 4장 | 7 |
| 연출 | 새로 더하지 않는다 | 5 |
| 규모 | 그림 약 3~4시간(생성 2시간 남짓 + 고르기), 코드 약 2~2.5일 | 9 |

### 0.1 장면 그림과 겹친다는 문제를 어떻게 풀었나

app-skin.md B1은 안 3을 "스크롤되는 칸 뒤 그림이라 덮개가 필요하고, 장면 띠 그림과 겹친다"고 적었다. 겹침은 두 가지였다.

| 겹침 | 해법 | 절 |
|---|---|---|
| **눈에 겹침**: 72pt 장면 그림(굵은 외곽선, 원래 색) 밑에 같은 화풍의 그림이 깔리면 그림 위 그림이 되고, 홈이 다시 "난잡"해진다(2026-11-18 피드백) | ① 풍경은 뷰포트 위쪽 띠(높이의 30~35%)에만 있고 가운데·아래는 비어 있다. ② 풍경은 씻긴 판화처럼 옅게(라이트 가장 진한 곳도 휘도 0.55 이상) 찍혀 원래 색의 장면 그림과 위계가 갈린다. ③ 장면 그림 밑에 바탕색 받침 4pt를 깔아 그림 가장자리가 풍경에 닿지 않는다(스티커의 크림 테와 같은 생각) | 2.2, 2.3, 2.4 |
| **뜻이 겹침**: 바탕이 스시집 풍경인데 띠는 돈카츠집이면 "지금 어디인가"가 흐려진다. 같은 물건(초밥, 도리이)이 두 번 나오면 같은 그림이 되풀이된다 | ④ 풍경은 그 장면의 **바깥 장소**(항구, 상점가, 신사 숲)이고, 장면 그림은 **대표 물건**(초밥, 가츠동, 도리이)이다. 풍경에 그 장면 그림의 대상을 넣지 않는다(7.4 검사 B4). ⑤ 바탕은 사용자가 고른 벽지라 지금 장면을 따라 바뀌지 않는다. "지금 어디"는 바 제목과 노랑 칸이 말한다 | 1.2, 7.3 |

home-map.md의 옛 "장면 바탕 띠"(구간마다 한 장씩 스크롤되는 풍경, 2단계 계획, 2026-12-02 그 문서에서 지움)는 이 문서로 **대신한다**(home-map.md 6.2). 구간마다 풍경이 바뀌면 띠 그림과 뜻이 겹치고 장수도 10장이 든다.

### 0.2 기획 결정이 필요한 것 (직접 정하지 않았다)

| # | 무엇 | 선택지 | 추천 | 결정 전 임시 동작 |
|---|---|---|---|---|
| D1 | 풍경을 얻는 법 | **가.** 장면을 처음 끝내면 그 장면 풍경이 열림, 값 없음 / 나. 처음부터 8장 모두 열림("다 열리게"를 풍경에도 적용) / 다. 아이템처럼 300엔에 삼 | **가.** 장면을 끝낼 때마다 하나씩 모이는 것이 안 3의 재미이고(B1 "장면 수집"), 엔 경제(reward-system.md 2.2)를 건드리지 않는다. 사용자 답의 "다 열리게"를 PM은 색에 대한 것으로 읽었다. 풍경에도 해당하는 말이었다면 나 | 가 |
| D2 | 풍경이 열릴 때 바로 바꿀지 | **가.** 바꾸지 않음(지금 바탕 유지) / 나. 처음 열린 풍경만 자동으로 씀 / 다. 열릴 때마다 새 풍경으로 | **가.** 아이템도 "자동 착용 없음"(reward-system.md 2.4)이다. 사용자가 고른 바탕을 앱이 바꾸지 않는다 | 가 |
| D3 | C2에서 열린 풍경을 알릴지 | **가.** 열린 아이템 줄에 "홈 바탕" 묶음을 하나 더함 / 나. 알리지 않음(K에서만 보임) | **가.** 알리지 않으면 거의 찾지 못한다. 자리는 reward-flow.md 6.3의 "묶음 3개까지 한 줄" 안이라 세로 비용이 없다(5.2) | 가 |

색 아이템 4개와 300엔은 app-skin.md "2026-11-21 개정 2"의 Q1·Q2다.

## 1. 풍경이 무엇인가

### 1.1 정의

- 장면 하나에 풍경 하나. 그 장면에 가면 보이는 **바깥 장소의 넓은 모습**을 기리 화풍으로 그린 가로 띠다. 바깥 모습으로 그 장소를 알아보기 어려운 장면은 **가게 실내**(카운터, 자리, 주방 앞)를 그려도 된다(2026-11-27 사용자 결정, 이슈 #7).
- 홈 바탕으로 한 번에 하나만 쓴다. 고르지 않으면(처음) 지금처럼 단색 바탕이다.
- 홈(H)에만 깔린다. K, S, 학습·퀴즈, 완료 화면에는 깔리지 않는다. 이름이 "홈 바탕"인 이유다.
- 대비 증가가 켜져 있으면 그리지 않는다(2.8).

### 1.2 장면 그림과 나눠 맡는 것

| | 장면 그림 (지금) | 풍경 (새로) |
|---|---|---|
| 보여 주는 것 | 그 장면의 **대표 물건** 하나 (초밥, 가츠동, 자루소바, 전철 정면, 도리이, 야키토리, 목욕통, 찻주전자) | 그 장면의 **바깥 장소** (항구, 상점가, 메밀밭 마을, 철길과 육교, 신사 숲, 식당 골목, 온천 마을, 료칸 정원) |
| 자리 | 장면 띠 왼쪽 72pt, 스크롤됨 | 뷰포트 위쪽 띠, 고정 |
| 세기 | 원래 색, 지금 장면은 `Outline` 2pt | 씻긴 판화(라이트 곱하기 약 0.28, 가장 진한 곳도 휘도 0.55 이상) |
| 바뀌는 때 | 장면 상태(잠김 흑백, 열림 컬러) | 사용자가 고를 때만 |
| 같은 대상 | – | **장면 그림의 대상을 넣지 않는다** (7.4 B4) |

## 2. 홈에 까는 방법

### 2.1 층 순서 (H, 아래에서 위)

| 층 | 무엇 | 스크롤 | 새로/지금 |
|---|---|---|---|
| 1 | 화면 바탕 `AppBackground` (스킨, `.skinBackground(.strong)`) | – | 지금 |
| 2 | **풍경 띠** (2.2) | **고정** | 새로 |
| 3 | **위 씻김**: 뷰포트 위 끝부터 16pt, `ground` 불투명 1 → 0 세로 그라데이션 | 고정 | 새로 |
| 4 | 지도 구간: 점선(+점 테), 세션 칸(+칸 테), 장면 띠(띠 그림 + 받침, 글자 + 글자 테, 스티커), 출발·끝 표지(+글자 테) | 스크롤 | 지금 + 테(2.4) |
| 5 | 기리 덮개 층: 기리, 말풍선(+말풍선 테) | 스크롤 | 지금 + 테 |
| 6 | 아래 씻김 16pt(`ground` 0 → 1)과 "지금 칸으로" 44pt 버튼 | 고정 | 지금 |
| 바깥 | 내비게이션 바(불투명 `ground`), 아래 고정 영역 72pt(불투명 `ground`) | – | 지금 그대로 |

`ground` = `MapPalette.ground`(저장된 스킨의 `AppBackground`, 다크 값 포함).

- 바와 아래 고정 영역은 지금처럼 불투명하게 둔다. 바 뒤로 풍경을 비치게 하면 제목 두 줄이 풍경 위 글자가 된다.
- 위 씻김(층 3)은 풍경이 바 아래 끝에서 칼로 자른 듯 끊기지 않게 한다. 아래 씻김(층 6)과 같은 값이다. 풍경을 쓰지 않을 때도 그려도 된다(바탕과 같은 색이라 보이지 않는다).

### 2.2 풍경 띠의 자리와 크기

- **틀**: 지도 뷰포트(바 아래 끝 ~ 아래 고정 영역 위 끝, `MapView`의 `GeometryReader` 크기)의 위 끝에 붙인다. 폭 = 뷰포트 폭 W, 높이 = **W × 0.5**(그림 비율 2:1 그대로). 가로로 자르지 않고, 세로로 늘이지 않는다(`resizable().aspectRatio(2, contentMode: .fit)`, 위 정렬).
- **스크롤**: 고정. 지도가 스크롤돼도 풍경은 같은 자리에 있고 칸·띠가 그 위로 지나간다.
  - 고정으로 한 이유: 지도는 9,000pt가 넘어 한 장으로 덮을 수 없고, 구간마다 그리면 장면 그림과 뜻이 겹친다(0.1). 시차 스크롤은 스크롤에 붙은 움직임이 하나 더 생기고(visual-rules.md 6.2 "반복 움직임 하나") 동작 줄이기 대응이 따로 든다.
- **뷰포트 아래 나머지**: 풍경이 없다. 바탕색 그대로다. 지금 칸이 쉬는 자리(뷰포트 70%)와 기리·말풍선은 늘 이 빈 곳에 있다.

| 화면 (pt) | 바 아래 끝 y | 아래 고정 위 끝 y | 뷰포트 높이 | 풍경 띠 (W × W/2) | 띠 / 뷰포트 | 쉼 자리 y (70%) |
|---|---|---|---|---|---|---|
| 402×874 | 106 | 768 | 662 | 402 × 201 (y 106~307) | 30% | 569 |
| 393×852 | 103 | 746 | 643 | 393 × 196.5 | 31% | 553 |
| 440×956 | 106 | 850 | 744 | 440 × 220 | 30% | 627 |
| 375×667 | 64 | 595 | 531 | 375 × 187.5 (y 64~251.5) | 35% | 436 |
| 360dp 폭 | (기기마다) | | | 360 × 180 | | |

- 띠 아래쪽 30%(402에서 y 247~307)는 도구가 미리 알파를 1 → 0으로 줄여 구워 두었다(7.5). 그래서 풍경은 아래로 부드럽게 사라지고 뷰포트 가운데로 선이 생기지 않는다.
- 띠 위쪽 8%(402에서 16pt)는 그림에서 비어 있다(하늘 자리, 7.3 구도). 위 씻김 16pt와 겹쳐 바 아래가 깨끗하다.
- 큰 글자 크기(`accessibility1` 이상)에서도 같다. 말풍선이 아래 고정 영역 카드로 옮겨 가는 것과 상관없다.

### 2.3 씻김(스크림)과 흐림

| 값 | 라이트 | 다크 |
|---|---|---|
| 섞는 법 | **곱하기** (`.blendMode(.multiply)`) | **스크린** (`.blendMode(.screen)`) |
| 식 (sRGB 부호화 값 0~1, 채널마다. B = 바탕색, A = 그림 색, a = 그림 알파, o = 불투명도) | C = B × (1 − o·a·(1 − A)) | C = B + o·a·A·(1 − B) |
| 불투명도 o | `backdrops.json`의 `opacity.light` (도구가 계산, 예상 0.25~0.40) | `opacity.dark` (도구가 계산, 지금 0.17~0.19) |
| 계산 조건 (5색 모두) | 합성 결과의 상대 휘도 **0.1백분위 ≥ 0.55** | 합성 결과의 상대 휘도 **99.9백분위 ≤ 0.06** (2026-11-23, 0.045에서 올림. 2.7) |
| 상한 (조용함) | o ≤ 0.40 | o ≤ 0.25 |
| 하한 (합격 조건, 7.4 N7) | o ≥ 0.20. 밑이면 그 후보를 버린다(너무 진하거나 외곽선이 굵다) | o ≥ 0.06 |
| 흐림 | 없음 (단색 면 그림이라 흐리면 탁해진다) | 없음 |
| 띠 아래 30% 알파 줄임 | 그림에 구움 (7.5) | 같음 |
| 위 씻김 / 아래 씻김 | 16pt / 16pt (2.1) | 같음 |

- 곱하기와 스크린을 고른 이유: 그림의 투명한 곳(하늘, 뷰포트 아래)은 **바탕색이 정확히 그대로** 남는다. 보통 섞기(opacity)로 하면 그림의 색이 화면 전체 바탕을 물들여 색 스킨이 탁해진다. 라이트는 곱하기라 풍경이 바탕색 종이에 찍힌 판화처럼 보이고, 다크는 스크린이라 어두운 바탕 위에 풍경의 밝은 면만 은은하게 떠오른다(외곽선은 거의 보이지 않는다).
- 구현: `ZStack { 바탕색; 풍경 Image.blendMode(…).opacity(o) }.compositingGroup()`으로 묶어 이 둘끼리만 섞이게 한다. 지도 내용은 보통으로 위에 얹는다.
- **식 맞추기**: 개발자는 기본 색 라이트·다크에서 시뮬레이터 화면의 풍경 픽셀 몇 개를 위 식과 비교한다(차이 3/255 이하). 다르면(합성이 선형 공간에서 일어나는 등) 검사 도구의 식을 앱에 맞추고 불투명도를 다시 계산한다.
- 0.55의 뜻: 가장 진한 풍경 선도 회색으로 치면 `#C4C4C4` 정도다. 색 스킨의 점선 색 `PathEdge`(휘도 0.55~0.69)보다 진해지지 않게 잡았다. 점선보다 풍경이 눈에 먼저 들어오면 위계가 뒤집힌다(home-map.md 2.7).
- 0.06의 뜻: 다크 바탕(휘도 0.009~0.014)보다 조금 밝고, 다크 `PathEdge`(0.047~0.061) 언저리다. 2.4대로 지도 요소가 풍경에 직접 닿지 않으므로 대비 기준이 아니라 눈부심·조용함의 기준이다. 처음 값 0.045에서는 다크에서 풍경이 거의 보이지 않아(구현 메모) 2.7의 상한 0.06까지 올렸다.
- 예상 값은 손 계산이다. 라이트: 그림의 가장 진한 픽셀을 휘도 0.18로 들어 올린 뒤(7.5) 기본 색에서 o ≈ 0.37, 가장 어두운 바탕인 보라에서 o ≈ 0.28이라 한 값은 약 0.28이다. 다크: 흰 면이 가장 밝은 바탕인 청록을 묶어 o ≈ 0.13. 최종 값은 도구가 낸다.

### 2.4 대비: 풍경 위에 글자를 바로 놓지 않는다

**규칙**: 지도 요소는 풍경에 직접 닿지 않는다. 면이 있는 요소는 그 면이, 면이 없는 요소는 바탕색(`ground`) 테가 풍경과 떼어 놓는다. 그래서 모든 글자와 상태 표시의 대비는 **지금 바탕 위의 대비 그대로**다(visual-rules.md 1.4: 글자 4.5:1, 글자 아닌 표시 3:1, app-skin.md 2.4).

| 요소 | 지금 | 풍경 위에서 떼어 놓는 것 | 값 |
|---|---|---|---|
| 세션 칸 (지금·완료·잠김) | 면 있음(`Highlight` / `CardBackground` / `ground`) | 면 + **칸 테** | 칸 모양을 사방 2pt 키운 캡슐(402에서 156×56, 모서리 28)을 `ground`로 칠해 칸 밑에 깐다. 완료 칸 테(`InkSecondary` 1.5pt)와 잠김 칸 테(`PathEdge`)가 바탕색과 맞닿는다 |
| 말풍선 (몸통 + 꼬리) | `CardBackground` + `Outline` 2pt | 면 + **말풍선 테** | 같은 모양을 바깥으로 2pt 넓혀 `ground`로 밑에 깐다(같은 Path를 `stroke(ground, lineWidth: 외곽선 2 + 4)`) |
| 장면 띠 그림 72pt | 그림 자체 바탕(SKY·SAND), 지금 장면만 `Outline` 2pt | **받침** | 그림 밑에 80×80pt `ground` 둥근 사각(모서리 16, 그림과 가운데 맞춤). 그림 둘레 4pt |
| 장면 띠 글자 2줄 (이름 `.headline`, 가나 17pt `InkSecondary`), 상태 아이콘 | 면 없음 | **글자 테** | 같은 글자를 `ground` 색으로 8방향(가로·세로 ±2pt, 대각 ±1.4pt)에 밀어 그린 뒤 그 위에 원래 글자. 아이콘(`checkmark.circle.fill`, `lock.fill`)도 같게 |
| 출발·끝 표지 글자 (`.footnote` 굵게 `InkSecondary`) | 면 없음 | 글자 테 | 위와 같음 |
| 점선 점 (지름 4, `PathEdge`) | 면 없음 | **점 테** | 점 밑에 지름 8 `ground` 원 |
| 스티커 48pt | 크림 테 3pt + 25% 선 | 없음 (이미 테가 있음) | – |
| 기리 72pt | 흰 몸 + 진갈색 외곽선 | 없음 | 외곽선 `#4A2219`(휘도 0.025)와 풍경(≥ 0.55)의 대비 7 이상. 다크는 흰 몸이 스스로 떼어 놓는다 |
| "지금 칸으로" 44pt | `ground` 원 위 12% 강조색 | 없음 (이미 바탕색 면) | – |
| 바, 아래 고정 영역 | 불투명 `ground` | 없음 | – |

- 테는 **풍경을 쓰는 동안에만** 그린다(권장). 풍경이 없으면 테가 바탕과 같은 색이라 보이지 않지만, 그리지 않으면 지금 화면과 픽셀 단위로 같음을 보장할 수 있다.
- 테는 굵은 외곽선이 아니다. 바탕색이라 테두리로 보이지 않고 풍경 쪽에서 "비켜 난 자리"로 보인다. 한 화면 예산(home-map.md 2.7: 요소 종류 11, `Outline` 2pt 2개, 노랑 면 1, 진한 면 1)은 바뀌지 않는다.
- 연출 중 기리가 띠 위를 지나갈 때(0.3초)와 말풍선이 점선 몇 개를 덮는 것(home-map.md 2.4, 2.7)은 지금과 같다.
- 나중에 지도에 요소를 더할 때도 이 규칙을 따른다: 면이 없는 글자·선을 풍경 자리에 놓으려면 글자 테를 준다.

**대비 계산 확인** (기준 수치):

| 조합 | 값 | 기준 | 비고 |
|---|---|---|---|
| 글자·아이콘 / `ground` (테 안) | 지금과 같음 (`InkSecondary` / 바탕 5.4 이상, app-skin.md 3.5) | 4.5 / 3 | 테가 글자 둘레를 바탕으로 만든다 |
| 기리 외곽선 `#4A2219` / 풍경 최저 0.55 | (0.55 + 0.05) / (0.025 + 0.05) = 8.0 | 3 | 라이트 |
| 다크 `Outline` `#8C7366`(0.188) / 풍경 최고 0.06 | 2.2 | (적용 안 함) | 말풍선은 테가 있어 풍경에 닿지 않는다. 테 없이 닿는 다크 `Outline`은 없다 |
| 풍경 최저 / 최고 (라이트 / 다크) | ≥ 0.55 / ≤ 0.06 | 2.3 | 도구가 5색 × 2모드로 검사 (6.4) |

### 2.5 장면 띠 그림과 겹쳐 보이지 않게 (0.1의 해법을 구현으로)

1. 자리: 풍경은 뷰포트 위 30~35%에만 있다. 장면 띠가 위쪽에 올 때(A-1, A-3 상태, home-map.md 5.2)만 띠 그림과 풍경이 같은 높이에 온다.
2. 받침: 그때 띠 그림 둘레 4pt가 바탕색이라 그림 가장자리가 풍경 선과 이어지지 않는다(2.4).
3. 세기: 풍경 선은 휘도 0.55 이상(옅은 회갈색), 장면 그림 외곽선은 `#4A2219` 원래 굵기와 색이다. 크기도 풍경 선이 가늘다(그림 폭의 약 0.5%, 7.2 → 402pt에서 약 2pt, 씻겨서 더 가늘게 보임).
4. 내용: 풍경에 장면 그림의 대상(1.2 표)을 넣지 않는다. 고를 때 검사한다(7.4 B4).
5. 잠긴 장면 띠의 그림은 흑백이다. 풍경은 늘 바탕색 판화라 흑백 그림과 섞여 "잠긴 그림"처럼 보이지 않는지 7.4 N8 스크린샷에서 본다.

### 2.6 색 스킨과 함께 쓸 때

- 풍경이 없는 곳은 그 색의 `AppBackground` 그대로다(곱하기의 흰색, 스크린의 검정은 바탕을 바꾸지 않는다. 그림의 투명한 곳도 같다).
- 풍경은 그 색 위에 찍혀 색을 띤다. 라이트 파랑이면 풍경이 푸른 종이에 찍힌 판화, 주황이면 주황 종이에 찍힌 판화가 된다. 풍경마다 따로 그리지 않는다.
- 불투명도는 그림 하나에 모드마다 한 값이고, **5색 모두에서** 2.3의 조건을 넘는 값 가운데 가장 큰 값이다(가장 어두운 라이트 바탕인 보라 `#ECE6F2`·파랑 `#E3E9F4`, 가장 밝은 다크 바탕인 청록 `#0E2224`가 값을 정한다).
- 색을 바꿀 때 K의 0.3초 교차 페이드는 K 화면에서만 일어난다. 홈은 K에서 돌아올 때 이미 새 색이다(지금과 같음).
- 대비 증가에서는 풍경을 그리지 않는다(2.8). 색을 늘리면(app-skin.md 3.6) 그 색으로 도구를 다시 돌려 불투명도를 다시 계산한다.

### 2.7 다크 모드: 따로 그리지 않는다

- 같은 그림 한 장을 다크에서는 스크린 섞기, 낮은 불투명도로 쓴다(2.3).
- 따로 그리지 않는 이유: 다크 바탕은 휘도 0.029 아래로 묶여 있어(app-skin.md 2.3) 밤 풍경을 따로 그려도 휘도 0.06 안에서는 거의 같은 모습이 된다. 장수가 두 배가 되고 낮·밤 두 장의 구도를 맞추는 일이 생긴다. 그림 속 밝은 면(하늘색 물, 흰 벽, 김)만 은은하게 떠오르는 모습이 밤 느낌을 낸다.
- 스크린 섞기에서 진갈색 외곽선은 거의 더해지지 않아 보이지 않는다. 면이 외곽선 자리에서 끊겨 보이는 것은 의도한 모습이다.
- 다크 상한은 2026-11-23에 0.045에서 0.06으로 올렸다(이슈 #7 저장소 주인 결정 "다크 바탕을 더 진하게"). 0.06이 이 절에서 허용한 끝이다. 더 올리려면 다크 `PathEdge`(0.047~0.061)보다 풍경이 밝아져 점선과 위계가 뒤집히므로 designer 판단이 필요하다. 근거와 결과는 구현 메모 "다크 바탕 진하게".

### 2.8 접근성 설정

| 설정 | 홈 바탕 |
|---|---|
| 대비 증가 | **그리지 않는다.** 바탕은 `AppBackgroundQuiet`(app-skin.md 2.5), 테도 그리지 않는다. K의 고르기는 그대로 되고, 안내 줄이 알린다(4.4) |
| 동작 줄이기 | 바꿀 것 없음 (풍경은 움직이지 않는다) |
| 투명도 줄이기 | 바꿀 것 없음 (반투명 판·흐림이 없다) |
| 다크 | 2.7 |
| VoiceOver | 풍경은 읽지 않는다(`accessibilityHidden(true)`). 지도 레이블은 지금 그대로 |
| 큰 글자 크기 | 바꿀 것 없음 |

## 3. 얻는 방법 (D1·D2 추천안 기준)

| 항목 | 규칙 |
|---|---|
| 열림 | 장면 X의 풍경은 X의 쓰기 코스를 처음 끝내면 열린다. 판단은 `rewards.paid`에 `"{X}-write"`(예전 `"{X}-quiz"`도 받은 것으로 봄, reward-system.md의 지급 키 규칙과 learning-steps.md 10번)가 있는지(저장하지 않고 계산). `paid`는 진도 초기화에도 남는다(reward-system.md 6.3) |
| 값 | 없음. 엔을 쓰지 않는다 |
| 처음 상태 | "없음" = 지금의 단색 바탕. 앱을 새로 깐 사람, 아무 장면도 끝내지 않은 사람 모두 |
| 열릴 때 | 바탕을 바꾸지 않는다(D2 가). C2가 알린다(D3 가, 5.2) |
| 되돌리기 | K에서 다른 풍경이나 "없음"을 누르면 바로 바뀐다. 확인 창 없음(되돌릴 수 있는 조작, reward-flow.md 3.7의 "바꾸기"와 같음) |
| "기본 차림으로" | 건드리지 않는다(스킨과 같은 이유, app-skin.md 5.5) |
| 가타카나 | 8장면(`cafe`, `restaurant`, `drinks`, `konbini`, `drugstore`, `hotel`, `rentacar`, `airport`)에 같은 규칙으로 8장 더. 열림·값·되돌리기 모두 위와 같다(그 장면의 쓰기 코스를 처음 끝내면 열림). 그림 주문은 7.10, K 칸은 4.1 "가타카나가 들어온 뒤" |

## 4. 고르는 곳: K "스킨" 탭의 "홈 바탕" 줄

### 4.1 탭 안의 배치 (위에서 아래, 격자 영역 안, 함께 스크롤)

reward-flow.md 3.2 표의 9번 "아이템 격자" 자리에 스킨 탭일 때 아래가 들어간다. 미리보기 카드, 안내 줄, 슬롯 탭은 그대로다.

```
 ┌───────────────── W ─────────────────┐
 │ 앱 색                                │  섹션 머리 18 (+ 아래 8)
 │  ╭─╮    ╭─╮    ╭─╮    ╭─╮    ╭─╮     │
 │ ( ✓ )  (   )  (   )  (   )  (   )    │  색 견본 52pt, 칸 높이 90 (app-skin.md 5.2)
 │  기본   파랑   청록   주황   보라     │
 │                                      │  간격 20
 │ 홈 바탕                              │  섹션 머리 18 (+ 아래 8)
 │ ┌────────┐ ┌────────┐ ┌────────┐     │
 │ │   ⊘    │ │▁▂▃▂▁▂▃│ │▁▃▂▁▂▃▁│     │  칸 126 (reward-flow.md 3.5 규격)
 │ │  없음  │ │ 스시집 │ │돈카츠집│     │  썸네일 100×50
 │ │✓쓰는 중│ │        │ │🔒 잠김 │     │
 │ └────────┘ └────────┘ └────────┘     │
 │ ┌────────┐ ┌────────┐ ┌────────┐     │  (스크롤)
 │   … 소바·우동집, 역, 신사·축제 …     │
 │   … 이자카야, 온천, 료칸 …           │
 └──────────────────────────────────────┘
```

| 순서 | 요소 | 값 |
|---|---|---|
| 1 | 위 여백 | 12 |
| 2 | 섹션 머리 "앱 색" | `.footnote.weight(.semibold)`, `InkSecondary`, 왼쪽 여백 16, 높이 18, `.isHeader` |
| 3 | 간격 | 8 |
| 4 | 색 견본 줄 | app-skin.md 5.2 (5열, 칸 높이 90) |
| 5 | 간격 | 20 |
| 6 | 섹션 머리 "홈 바탕" | 2와 같음 |
| 7 | 간격 | 8 |
| 8 | 홈 바탕 격자 | `LazyVGrid` **3열** `.flexible()`, 열·행 사이 8, 좌우 여백 16. 칸 순서: 없음, 장면 순서대로 8칸. 칸은 4.2 |
| 9 | 아래 여백 | 8 |

세로 계산 (스크롤 내용 전체 = 12 + 26 + 90 + 20 + 26 + (126 × 3 + 8 × 2) + 8 = **576pt**):

| 화면 | 격자 영역 높이 (reward-flow.md 3.4) | 처음에 보이는 것 |
|---|---|---|
| 402×874 | 340 (y 492~832) | 색 줄 전부 + "홈 바탕" 첫 행(없음, 스시집, 돈카츠집) 전부 + 둘째 행 위 32pt |
| 375×667 | 269 | 색 줄 전부 + 첫 행 위 95pt (칸 이름 줄까지 보임) |

**가타카나가 들어온 뒤** (2026-12-05, 7.10): 격자는 **하나 그대로** 두고 칸만 늘린다. 칸 순서는 없음 → 히라가나 장면 순서(스시집 … 료칸) → 가타카나 장면 순서(카페, 식당, 술집 음료, 편의점, 드럭스토어, 호텔, 렌터카·주유, 공항). `backdrops.json`의 순서가 곧 칸 순서다(6.1). 그림이 없는 장면은 칸이 없다(지금 료칸).

| 칸 수 | 행 (3열) | 격자 높이 | 스크롤 내용 전체 | 접근성 크기 (2열) |
|---|---|---|---|---|
| 없음 + 7 + 8 = 16 (료칸 없음) | 6 | 126 × 6 + 8 × 5 = 796 | 12 + 26 + 90 + 20 + 26 + 796 + 8 = **978pt** | 8행, 격자 1,064pt |
| 없음 + 8 + 8 = 17 (료칸 들어옴) | 6 | 796 | 978pt | 9행, 격자 1,198pt |

- 처음에 보이는 것(위 표)은 바뀌지 않는다. 첫 행은 여전히 없음, 스시집, 돈카츠집이다.
- 히라가나·가타카나 사이에 섹션 머리나 구분선을 두지 않는다. 칸마다 장면 이름이 있어 구분되고, 머리를 더하면 스킨 탭 안 섹션이 셋이 되어 "앱 색"과 "홈 바탕"의 두 갈래가 흐려진다. 칸 수가 늘어 찾기 어렵다는 피드백이 나오면 그때 "히라가나 여행"·"가타카나 여행" 소제목(`.caption` `InkSecondary`, 높이 16 + 아래 4)을 검토한다.
- 새 사용자는 잠긴 칸 15~16개를 보게 된다. 잠긴 칸도 그림을 보이는 이유(4.2 끝)는 그대로다.

- 스킨 탭을 고르면 스크롤은 맨 위에서 시작한다.
- 접근성 크기(`accessibility1` 이상): 색 견본 3열(app-skin.md 5.2), 홈 바탕 2열(reward-flow.md의 접근성 격자와 같음).
- 탭을 하나 더 만들지 않은 이유: 꾸미기 탭은 4개로 정해져 있고(PLAN.md 3번), 색과 바탕은 둘 다 "앱이 입는 것"이라 "스킨" 한 탭에 묶인다. 색 줄이 한 줄이라 바탕 줄이 첫 화면 안에 들어온다.

### 4.2 홈 바탕 칸

규격은 reward-flow.md 3.5의 아이템 칸(폭 = 열 폭, 높이 126, `CardBackground`, 모서리 12, `Outline` 2pt, 칸 전체가 `Button(.plain)`)을 그대로 쓰고, 썸네일과 이름 줄만 다르다.

| 위에서 아래 | 높이 | 내용 |
|---|---|---|
| 위 안쪽 여백 | 6 | |
| 썸네일 자리 | 60 | 가운데에 **썸네일 100×50** (`BackdropThumb-{id}`, 풍경 띠 전체를 줄인 것, 모서리 8, 안쪽 테 1pt `Ink` 15%). 칸 바탕 위에 바로(그림의 투명한 하늘은 `CardBackground`로 보임). 칸 폭 375에서 109, 402에서 118이라 들어간다 |
| 간격 | 4 | |
| 발음 표기 줄 | 12 | 비움 (가나 이름이 없다) |
| 이름 줄 | 20 | 장면 이름 한국어(`scene.name`: 스시집, 돈카츠집, 소바·우동집, 역, 신사·축제, 이자카야, 온천, 료칸 / 카페, 식당, 술집 음료, 편의점, 드럭스토어, 호텔, 렌터카·주유, 공항), `.subheadline`(15pt), `lineLimit(1)`, `minimumScaleFactor(0.8)`. 가장 긴 "렌터카·주유"·"소바·우동집"(6자, 약 88pt)도 375pt의 칸 폭 109pt 안에 든다 |
| 간격 | 2 | |
| 상태 줄 | 16 | 아래 표 |
| 아래 안쪽 여백 | 6 | |

| 상태 | 조건 | 썸네일 | 이름 | 상태 줄 | 외곽선·표시 | 색 밖의 표시 |
|---|---|---|---|---|---|---|
| 쓰는 중 | `rewards.backdrop` = 이 장면 | 원래 색 | `Ink` | `checkmark` + "쓰는 중" (`Ink`) | `AccentText` 3pt + 오른쪽 위 `checkmark.circle.fill` 20pt 배지(reward-flow.md 3.5 쓰는 중과 같음) | 굵은 외곽선, 체크 배지, "쓰는 중" |
| 열림 | 그 장면을 끝냄, 쓰지 않음 | 원래 색 | `Ink` | 비움 | `Outline` 2pt | (상태 줄이 빔) |
| 잠김 | 그 장면을 아직 끝내지 않음 | **채도 0**(`.saturation(0)`, 홈의 잠긴 띠 그림과 같음). 불투명도는 낮추지 않는다 | `InkSecondary` | `lock.fill` + "잠김" (`InkSecondary`) | `Outline` 2pt | 흑백, 자물쇠, "잠김" |
| 없음 칸 | 늘 | `circle.slash` 28pt `InkSecondary` | "없음" | `rewards.backdrop`이 없으면 "쓰는 중" 모양(외곽선 3pt, 배지 포함), 아니면 비움 | | |

- 잠긴 풍경도 그림을 보여 준다. 풍경에는 글자가 없고, 장면 이름은 홈 지도에 이미 다 보인다. 갖고 싶은 풍경이 보이는 것이 장면을 끝낼 이유가 된다(app-skin.md 5.2의 잠긴 색과 같은 이유).
- 엔 표시, 확인 창, 미리 보는 중 점선은 없다(값이 없다).

### 4.3 누를 때

| 누른 칸 | 저장 | K 화면 | 안내 줄 (1줄 / 2줄) | 햅틱 |
|---|---|---|---|---|
| 열림 | `rewards.backdrop` = 장면 id | 칸 표시만 바뀜(외곽선·배지 0.15초). K 바탕은 바뀌지 않는다 | {장면} 바탕 / 홈 바탕을 바꿨어요 | `.impact(weight: .light)` |
| 쓰는 중 | 없음 | 그대로 | {장면} 바탕 / 홈 바탕으로 쓰고 있어요 | 없음 |
| 없음 (쓰는 풍경이 있을 때) | `rewards.backdrop` 삭제 | 칸 표시만 | 없음 / 홈 바탕을 비웠어요 | `.impact(weight: .light)` |
| 없음 (이미 없음) | 없음 | 그대로 | 없음 / 홈 바탕을 쓰지 않고 있어요 | 없음 |
| 잠김 | 없음 | 그대로 | {장면} 바탕 / {장면} 장면을 끝내면 열려요 | 없음 |
| 열림 + 대비 증가가 켜져 있음 | 위 "열림"과 같음 | 같음 | {장면} 바탕 / 대비 증가를 켜 두면 홈 바탕이 보이지 않아요 | `.impact(weight: .light)` |

- **K 화면에는 풍경을 깔지 않는다.** K는 미리보기 카드, 안내 줄, 탭, 격자가 화면을 다 쓰고, 격자 칸 사이로 풍경이 비치면 칸이 읽히지 않는다. 미리 보기는 썸네일이 맡고, 바로 적용되며 언제든 되돌릴 수 있다. 홈에 돌아가면 보인다.
- 색 견본과 홈 바탕은 서로 따로다. 색을 누르면 K 전체가 그 색으로 바뀌고(app-skin.md 5.3) 홈 바탕 썸네일은 바뀌지 않는다(썸네일은 `CardBackground` 위 그림이다).
- 안내 줄의 "처음" 문구(스킨 탭을 처음 고를 때)는 색 기준 그대로다(app-skin.md 5.3).

### 4.4 VoiceOver

- 섹션 머리 "앱 색", "홈 바탕"은 `.isHeader`.
- 홈 바탕 칸 하나가 한 요소. 레이블 "{장면} 바탕"(없음 칸은 "홈 바탕 없음"). 값: "쓰는 중" / 없음 / "잠김, {장면} 장면을 끝내면 열려요". 쓰는 중 칸은 `.isSelected`.
- 안내 줄이 바뀌면 2줄 문구를 알림으로 읽는다(지금 규칙).
- 썸네일은 읽지 않는다.

## 5. 완료 순간과 연출

### 5.1 연출

새로 더하는 움직임은 없다(C2 2장의 움직임은 받은 엔의 동전 하나, visual-rules.md 6.2). 풍경은 열려도 바탕이 바뀌지 않으므로(D2) 홈에서도 일어나는 일이 없다. K에서 고른 뒤 홈으로 돌아오면 내비게이션 뒤로 가기 전환 안에서 이미 새 바탕이다.

### 5.2 C2 열린 아이템 줄 (D3 가)

**2026-12-11 바뀜 (C2 두 장, scene-done-split.md 5.2)**: 홈 바탕은 C2 2장 썸네일 줄의 맨 끝 칸 **128×64**(`CardBackground`, 모서리 16, `Outline` 2pt, 안에 `BackdropThumb-{id}`를 칸에 맞춤)이다. 칸 아래 발음 표기 줄과 "홈 바탕" 이름은 **없다**(머리 "…와 홈 바탕이 열렸어요"가 말한다). 줄 머리와 VoiceOver는 아래 표 그대로. "기리 꾸미기" 글자 버튼은 C2에서 없어져 아래 표의 마지막 줄은 해당 없다. 84×42로 내보낸 썸네일이 128×64에서 흐리면 내보내기 크기를 키운다(scene-done-split.md 12번 3). 아래 표는 2026-12-10까지의 한 장 구성 기준이다.

reward-flow.md 6.9.2의 6 "열린 아이템 줄"에 묶음 하나를 **맨 끝에** 더한다.

| 요소 | 값 |
|---|---|
| 줄 머리 | "새 아이템 {n}개와 홈 바탕이 열렸어요" (`.subheadline`, `InkSecondary`). 아이템이 0개면 "홈 바탕이 열렸어요" |
| 묶음 | [썸네일 칸 **88×44** (`CardBackground`, 모서리 10, `Outline` 2pt, 안에 `BackdropThumb-{id}` 84×42) / 간격 2 / 발음 표기 줄 12 비움 / 이름 "홈 바탕" 15pt 20]. 높이는 다른 묶음과 같은 78 |
| 폭 확인 | 아이템 2 + 바탕 1: 약 64 + 16 + 64 + 16 + 88 = 248pt (375pt 내용 폭 343 안). reward-flow.md 6.3의 "3개까지 한 줄" 안 |
| 세로 | 줄 수가 같아 6.4의 세로 계산은 바뀌지 않는다 |
| 누름 | 없음 (지금 묶음과 같음) |
| VoiceOver | "{장면} 홈 바탕" |
| "기리 꾸미기" 글자 버튼 | 지금 조건(살 것이 있거나 이번에 받음)에 **"홈 바탕이 열림"을 더한다** |

## 6. 데이터와 구현

### 6.1 데이터 파일 `KanaTrip/Resources/backdrops.json`

iOS는 번들에서, 안드로이드는 같은 파일을 `assets/`로 복사해 읽는다. `opacity`는 도구가 쓴다(7.5). 손으로 쓰는 값은 `layout`과 `limits`뿐이다.

```json
{
  "schemaVersion": 1,
  "_comment": "홈 바탕 (docs/design/home-backdrop.md). 순서 = 장면 순서 = K 칸 순서. 에셋은 Backdrop-{id}, BackdropThumb-{id}. opacity는 tools/make_backdrop_art.py가 계산해 쓴다.",
  "layout": {
    "stripAspect": 2.0,
    "fadeTop": 16,
    "haloWidth": 2,
    "artMatInset": 4,
    "artMatCorner": 16,
    "dotHaloDiameter": 8
  },
  "blend": { "light": "multiply", "dark": "screen" },
  "limits": {
    "lightMinLuminance": 0.55, "lightPercentile": 0.1,
    "darkMaxLuminance": 0.06, "darkPercentile": 99.9,
    "lightOpacity": { "min": 0.20, "max": 0.40 },
    "darkOpacity":  { "min": 0.06, "max": 0.25 }
  },
  "backdrops": [
    { "id": "sushi",    "sceneID": "sushi",    "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "tonkatsu", "sceneID": "tonkatsu", "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "soba",     "sceneID": "soba",     "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "station",  "sceneID": "station",  "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "shrine",   "sceneID": "shrine",   "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "izakaya",  "sceneID": "izakaya",  "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "onsen",    "sceneID": "onsen",    "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "ryokan",   "sceneID": "ryokan",   "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "cafe",       "sceneID": "cafe",       "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "restaurant", "sceneID": "restaurant", "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "drinks",     "sceneID": "drinks",     "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "konbini",    "sceneID": "konbini",    "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "drugstore",  "sceneID": "drugstore",  "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "hotel",      "sceneID": "hotel",      "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "rentacar",   "sceneID": "rentacar",   "opacity": { "light": 0.0, "dark": 0.0 } },
    { "id": "airport",    "sceneID": "airport",    "opacity": { "light": 0.0, "dark": 0.0 } }
  ]
}
```

(가타카나 8항목은 2026-12-05에 더함, 7.10.5. 지금 파일의 `unlock` 키는 구현 메모 참고.)

읽기 규칙:

- 버전 1만 읽는다. 다르면 파일 전체를 버리고 풍경 없음으로 그린다.
- `opacity`가 0이거나 에셋이 없는 항목은 **칸을 만들지 않는다**(그림이 아직 없는 장면). 그래서 그림이 한 장씩 들어와도 코드를 고치지 않는다. 그림이 하나도 없으면 "홈 바탕" 섹션 머리와 격자를 숨긴다.
- 이름은 장면 데이터의 `name`을 쓴다(파일에 이름을 두지 않는다).
- 모르는 키는 무시한다.

### 6.2 저장

| 키 | 값 | 없을 때 |
|---|---|---|
| `RewardState.backdrop` (JSON `"backdrop"`) | 풍경 id(= 장면 id) | 없음 |

- `decodeIfPresent`로 읽는다(reward-system.md 7번의 호환 규칙). 저장 버전은 올리지 않는다.
- `equipped`에 두지 않는 이유: `equipped`는 리워드 아이템의 슬롯이고 `RewardRules.sanitized`가 아이템 목록에 없는 id를 지운다. 풍경은 아이템이 아니다. 색도 같은 이유로 `RewardState.skin`으로 옮긴다(app-skin.md 개정 2의 저장).
- 읽은 값이 `backdrops.json`에 없거나 아직 열리지 않은 장면이면 **지우지 않고** 없음으로 그린다(데이터가 다시 들어오면 살아난다).
- "기본 차림으로"(`RewardRules.resetOutfit`)는 건드리지 않는다.
- 홈은 저장된 값만 읽는다(K에 미리 보기가 없어 환경값이 필요 없다). 색처럼 `SkinStore`에 `backdrop`을 두어 홈이 `Observation`으로 다시 그려지게 하면 된다.

### 6.3 고칠 곳

| 파일 | 할 일 |
|---|---|
| `KanaTrip/Resources/backdrops.json` | 6.1 (새) |
| `KanaTrip/Rewards/RewardModel.swift` | `RewardState.backdrop: String?` (`decodeIfPresent`) |
| `KanaTrip/Skin/` 새 파일 `BackdropModel.swift` | `backdrops.json` 읽기, 열림 판단(`paid`), 지금 풍경(`SkinStore`에 `backdrop` 계산 속성) |
| `KanaTrip/Home/Map/MapView.swift` | `.background(MapPalette.groundLayer)` 자리에 바탕색 + 풍경 띠(2.2, 2.3) + 위 씻김(2.1)을 `compositingGroup`으로. 대비 증가면 풍경 없음 |
| `KanaTrip/Home/Map/MapSectionView.swift` | 칸 테, 띠 그림 받침, 띠 글자 테, 점 테, 표지 글자 테 (2.4). 풍경이 있을 때만 |
| `KanaTrip/Home/Map/MapGiriLayer.swift` | 말풍선 테 (2.4) |
| `KanaTrip/Home/Map/MapStyle.swift` | `MapPalette`에 `backdrop`(지금 풍경 또는 nil), `MapShape`에 테 값(`layout`에서 읽어도 됨) |
| `KanaTrip/Rewards/CustomizeView.swift` | 스킨 탭 격자를 두 섹션으로(4.1), 홈 바탕 칸(4.2), 누름(4.3), VoiceOver(4.4) |
| `KanaTrip/Session/CompletionViews.swift` | C2 열린 아이템 줄의 홈 바탕 묶음, 줄 머리 문구, 글자 버튼 조건 (5.2) |
| `KanaTrip/App/Strings.swift` | 4.3, 4.4, 5.2 문구 |
| `Assets.xcassets` | Image Set `Backdrop-{id}`(@2x 880×440, @3x 1320×660), `BackdropThumb-{id}`(@2x 200×100, @3x 300×150). Render As Original |
| `tools/make_backdrop_art.py` (새, 파이썬 + Pillow) | 7.5 |
| DEBUG | `-backdropDebug <id>`: 저장과 상관없이 그 풍경을 홈에 깐다(열림 판단 무시). `-mapDebugCompleted`와 함께 쓴다 |

### 6.4 검사

`tools/make_backdrop_art.py verify`가 `backdrops.json`, `skins.json`, 에셋의 띠 PNG(@3x)를 읽어 풍경 × 5색 × {라이트, 다크}마다 2.3의 식으로 합성하고 아래를 검사한다. 하나라도 못 넘으면 0이 아닌 값으로 끝난다.

| # | 검사 | 기준 |
|---|---|---|
| V1 | 라이트 합성 휘도의 0.1백분위 (알파 > 0인 픽셀) | ≥ 0.55 |
| V2 | 다크 합성 휘도의 99.9백분위 | ≤ 0.06 |
| V3 | `opacity`가 `limits` 안 | 2.3 표 |
| V4 | 합성 색의 HSV 색상 125°~160°(채도 25% 이상) 또는 330°~359° 픽셀 비율 (app-skin.md 2.4의 9번을 바탕 픽셀에) | 각각 1% 이하 |
| V5 | 띠 PNG 크기 1320×660, 아래 30%의 알파가 줄어들어 맨 아래 줄 알파 0 | |
| V6 | 썸네일 PNG가 있음 | |

`make_backdrop_art.py --markdown`은 결과 표를 낸다. 개발자는 구현 뒤 이 문서 맨 끝에 붙인다.

### 6.5 구현 순서

| 순서 | 할 일 | 끝난 상태의 기준 |
|---|---|---|
| 1 | 그림 8장 생성·선별(7번, designer) | `docs/design/backdrop-art/source/backdrop-{id}.png`·`.json` 8쌍 |
| 2 | `make_backdrop_art.py build` + `verify` | `backdrops.json`의 `opacity` 채움, verify 실패 0 |
| 3 | 저장·모델·홈 층 | 기본 색 라이트·다크에서 2.3 식과 화면 픽셀 차이 3/255 이하. **풍경이 없을 때 홈이 지금과 픽셀 단위로 같음** |
| 4 | 테(2.4) | 6.6 스크린샷에서 글자·점선이 풍경에 닿는 곳이 없음 |
| 5 | K 두 섹션, C2 묶음 | 4.3 표의 모든 갈래 동작 |
| 6 | 6.6 스크린샷 | 목록이 다 있음 |

그림이 늦으면 2~6은 그림 1장(아무 후보)으로 먼저 해도 된다. 그림이 하나도 없으면 홈 바탕 섹션이 숨겨져(6.1) 지금 화면과 같다.

### 6.6 확인할 화면 (스크린샷)

시뮬레이터 iPhone 17 Pro(없으면 iPhone 17). `-mapDebugCompleted`, `-skinDebug`, `-backdropDebug`. 파일은 `docs/review/backdrop-{풍경}-{색}-{light|dark}-{번호}.png`.

| 번호 | 화면 | 상태 |
|---|---|---|
| 01 | H | A-1 상태(지금 장면 띠가 풍경 띠 안에 옴) |
| 02 | H | A-2 상태(띠가 풍경 띠 아래) |
| 03 | H | 완료 칸이 풍경 띠 안에 오도록 위로 스크롤 |
| 04 | K 스킨 탭 | 홈 바탕 첫 행이 보임, 하나는 쓰는 중, 하나는 잠김 |
| 05 | C2 | 홈 바탕 묶음 |

| 묶음 | 풍경 | 색 | 모드 | 화면 | 보는 것 |
|---|---|---|---|---|---|
| A | 8장 모두 | 기본 | light | 01 | 세트로 밝기·선 굵기가 맞는지, 장면 띠 그림이 풍경보다 먼저 보이는지 |
| B | 2장(가장 진한 것, 가장 옅은 것) | 5색 | light, dark | 01 | 색마다 풍경이 그 색 종이에 찍힌 것처럼 보이는지, 다크에서 보이기는 하는지(N8) |
| C | 1장 | 기본, 보라 | light, dark | 02, 03 | 칸 테·글자 테가 풍경과 떼어 놓는지, 테가 "흰 테두리"로 튀지 않는지 |
| D | 1장 | 기본 | light | 04, 05 | 썸네일이 알아보이는지 |
| E | – | 기본 | light, dark | 01 | 풍경 없음 = 지금 화면과 같음 (회귀) |

## 7. 그림 주문서 (Z-Image Turbo, 로컬)

### 7.0 그리기 전에

- CLAUDE.md "그림 생성"대로: `curl -s -m 2 http://127.0.0.1:8188/system_stats` 응답과 모델 파일 세 개를 먼저 본다. 하나라도 없으면 생성하지 않고 이 절의 장면 목록과 7.3 프롬프트를 `docs/schedule.md` 보류 작업에 올린다. 다른 방법(SVG, 외부 서비스)으로 대신 그리지 않는다.
- 화풍은 기리다. `visual-rules.md`, `item-art/brief.md` 1번(공통 규격·색)을 읽는다. 같은 폴더의 `art-direction.md`(초안)는 따르지 않는다.
- 한 번에 한 장씩, 오래 걸리면 백그라운드로.

### 7.1 무엇을 그리나

| 순서 | id | 장면 | 풍경 (바깥 장소) | 넣지 않는 것 (장면 그림의 대상 등) | 주된 색 |
|---|---|---|---|---|---|
| 1 | `sushi` | 스시집 | 고요한 어항: 나무 창고, 작은 방파제와 등대, 고깃배 두 척, 옅은 물띠, 먼 낮은 언덕 | 초밥, 생선 모양, 접시, 게타, 노렌 | 옅은 하늘색 물, 남색 배, 나무색 |
| 2 | `tonkatsu` | 돈카츠집 | **카운터 위 돈카츠 접시** (5차, 7.9. 실내 허용, 2026-11-27 사용자 결정): 오른쪽 끝에 그림 폭 1/3의 흰 접시(양배추 산 + 썬 돈카츠 4조각), 왼쪽에 멀리 작은 가게(변형 A) 또는 노렌만(변형 B), 땅 띠는 높은 나무 카운터. 1~3차 "옛 상점가"는 아무 가게로, 4차 지붕 간판·진열 접시는 빵·소시지로 읽혔다 | 덮밥 그릇(깊은 그릇), 밥, 달걀, 젓가락, 김 줄기, 국그릇, 쟁반, 소스병, 글자 있는 간판·노렌, 동물(돼지) 간판. **썬 돈카츠 한 접시는 넣는다**(7.8.2) | 나무색(카운터), 황금빛 노랑(돈카츠 겉), 흰 접시, 옅은 크림(양배추), 중간 남색(노렌) |
| 3 | `soba` | 소바·우동집 | 산골 마을: 둥근 올리브 언덕, 초가집과 물레방아, 소나무, 가운데 작은 흰 꽃이 핀 메밀밭 | 면, 대발, 그릇, 잔 | 올리브, 흰 꽃, 나무색 |
| 4 | `station` | 역 | 작은 마을 철길(옆에서 봄): 가는 기둥 위 긴 승강장 지붕, 전신주와 전선, 왼쪽 육교, 오른쪽 먼 둥근 나무와 낮은 집 | **전철**, 시계, 행선지판, 글자 | 회색, 남색 조금, 올리브 |
| 5 | `shrine` | 신사·축제 | 축제 날 신사 숲: 양끝 키 큰 삼나무, 가운데 낮은 신사 본전 지붕, 가로로 걸린 둥근 종이 초롱 줄, 작은 돌등 둘 | **도리이**(문 이름을 프롬프트에 쓰지 않는다), 가면, 노점 음식 | 올리브, 나무색, 주황빨강 조금 |
| 6 | `izakaya` | 이자카야 | 작은 식당 골목(낮 색): 양쪽 낮은 나무 건물, 처마 밑 둥근 종이 초롱 몇 개, 나무 걸상, 쌓은 나무 상자, 무지 흰 문 천 | 꼬치, 화로, 음식, 맥주잔, 초롱 글자 | 나무색, 회색, 주황빨강 조금 |
| 7 | `onsen` | 온천 | 언덕 온천 마을: 둥근 올리브 언덕과 작은 소나무, 왼쪽 나무 목욕탕 건물, 오른쪽 작은 나무 다리와 개울, 가운데 땅에서 오르는 김 몇 줄기 | **목욕통**, 사람, 노렌의 ゆ | 올리브, 흰 김, 나무색 |
| 8 | `ryokan` | 료칸 | 료칸 정원: 왼쪽 긴 나무 여관 건물과 툇마루, 오른쪽 둥글게 다듬은 소나무와 돌등, 가운데 작은 연못과 징검돌, 낮은 생울타리 | **찻주전자·찻잔**, 이불, 다다미 방 안 | 하늘색 연못, 나무색, 올리브 |

- 이웃 장면끼리 가장 크게 보이는 것을 다르게 했다: 물(1), 카운터 위 돈카츠 접시(2, 5차), 밭(3), 구조물과 선(4), 숲과 초롱 줄(5), 골목(6), 언덕과 김(7), 정원과 연못(8).
- 넓은 면에 쓰지 않는 색: 초록(색상 125°~160°, 채도 25% 이상)과 분홍빨강(330°~359°). scene-art/brief.md 3.1과 같다. 언덕과 나무는 **muted olive**(색상 약 75°)로 그린다.
- 가타카나 8장면(순서 9~16)은 7.10.1.

### 7.2 규격

| 항목 | 값 |
|---|---|
| 생성 크기 | **1280×640** (2:1, 약 0.82MP. 64의 배수). `--width 1280 --height 640` |
| 앱 에셋 | 띠 @3x 1320×660, @2x 880×440 (LANCZOS. 1280 → 1320은 1.03배). 썸네일 @3x 300×150, @2x 200×100 |
| 형식 | 생성은 불투명 PNG(단색 바탕). 도구가 바탕을 지워 RGBA로 |
| 외곽선 굵기 | 그림 폭의 약 0.5% (1280에서 약 6px → 402pt 화면에서 약 2pt). 장면 그림(72pt에 약 2pt)과 화면에서 같은 굵기 |
| 시점 | 정면 눈높이, 무대 배경처럼 원근이 거의 없음 |
| 구도 | 7.3의 LAYOUT. 위 1/8 비움(하늘 자리), 양끝이 높고 가운데 1/3이 낮고 성김, 맨 아래 땅 띠 |
| 기리, 사람, 동물, 얼굴, 글자 | 넣지 않는다 |

**왜 세로 화면용인데 가로 띠로 그리나**: 세로 그림(예 768×1280)에 "아래 3분의 2는 비워라"고 하면 모델이 빈 곳을 채우려 하고(가운데를 비우라는 지시를 모델이 어기기 쉽다. home-map.md의 옛 2단계 띠 초안에서 본 문제), 비운 곳이 바탕 지우기의 가장자리와 이어지지 않으면 지워지지 않는다. 보통의 넓은 풍경을 그리게 하고 도구가 뷰포트 위에 놓으면 빈 곳은 구도가 아니라 배치로 생긴다. 화면 폭이 360~440pt 어디든 띠를 자르지 않고 폭에 맞춰 줄이기만 하면 된다.

### 7.3 프롬프트

조립: `{BACKDROP_STYLE} {PALETTE} Subject: {대상} {BACKDROP_LAYOUT}`

**BACKDROP_STYLE**: scene-art/brief.md 4.2의 STYLE을 그대로 쓰되 **선 굵기 세 곳만** 바꿨다(굵은 글씨). STYLE의 "약 3%"는 72pt 물건 하나 기준이라 화면 폭 풍경에서는 선이 12pt가 된다.

```
Flat cartoon illustration with **clean** outlines. Every shape is outlined with one **thin**, uniform, dark chocolate brown line (#4A2219), **about half of one percent of the image width**, with rounded line ends and rounded joins, and every outline is fully closed. Flat solid color fills only: no gradients, no texture, no shading, no highlights, no shine, no reflections, no drop shadow. Soft, rounded, chunky shapes, simple and friendly.
```

(위 블록의 `**`는 바뀐 곳 표시다. 프롬프트에는 넣지 않는다. 원문: "bold clean outlines" → "clean outlines", "thick" → "thin", "about three percent of the image width" → "about half of one percent of the image width".)

**PALETTE**: scene-art/brief.md 4.2 그대로.

```
Colors: warm off-white, pale cream, dark indigo blue, pale sky blue, warm wood brown, warm yellow, soft orange red, soft pink, muted olive, and the dark chocolate brown of the outlines. No bright green, no emerald, no crimson, no magenta, no pure red, no neon colors.
```

**BACKDROP_LAYOUT**

```
A wide, calm landscape panorama seen straight from the front at eye level, like a flat stage backdrop, with almost no perspective and no road leading into the distance. Taller shapes stand near the left and right ends of the image; the middle third is lower, simpler and more open, with only small, distant shapes. The top eighth of the image is completely empty. The scenery stands on one simple flat ground strip that runs along the whole bottom of the image. Behind the scenery there is no sky: everything that is not scenery is one flat solid pale sand beige color, with no clouds, no sun, no birds, no gradient. No people, no animals, no characters, no faces. No text, no letters, no numbers, no logos, no symbols on any surface; every sign, curtain, lantern, awning and panel is completely plain. No border, no frame, no vignette.
```

**대상 문장** (`{대상}`):

| id | 대상 문장 |
|---|---|
| `sushi` | `A quiet small fishing harbor. On the left, a low wooden harbor shed with a gently sloped gray tiled roof. On the right, a short stone breakwater with a small round off-white lighthouse. In the middle, two small wooden fishing boats with dark indigo hulls float on a calm flat strip of pale sky blue water, and low rounded hills lie far behind the water. The ground strip is a pale gray stone quay.` |
| `tonkatsu` | **5차 문장은 7.9.4** (변형 A·B), 4차 문장은 7.8.4. 아래는 1차 문장으로 기록만 남긴다: `A small old shopping street. On the left and on the right, low two-story wooden shop houses with dark gray tiled roofs, plain off-white walls and plain warm yellow fabric awnings, with a few potted plants by the doors. In the middle, the street opens to a few small distant roofs and one round tree. The ground strip is a pale gray paved street.` |
| `soba` | `A gentle mountain village. Rounded muted olive hills lie behind. On the left, a small thatched farmhouse with a wooden water wheel. On the right, a few tall pine trees in muted olive. In the middle, a low field of buckwheat with many tiny off-white flowers on muted olive stems. The ground strip is a warm wood brown dirt path.` |
| `station` | `A small town railway seen from the side. A long low platform roof on thin gray posts runs across the middle, with a row of thin overhead wire poles behind it. On the left, a pedestrian footbridge with a plain off-white railing. On the right, a row of rounded muted olive trees and low houses far behind. The ground strip is a pale gray gravel track bed with one straight rail.` |
| `shrine` | `A shrine forest on a festival day. Tall rounded cedar trees in muted olive stand at both ends. Between them, the low roof of a small wooden shrine hall with gently upturned eaves. A string of round soft orange red paper lanterns hangs across the middle. Two small gray stone lanterns stand on the ground. The ground strip is pale gray gravel.` |
| `izakaya` | `A narrow lane of small eateries in daytime colors. Low wooden buildings with gray tiled roofs stand on the left and on the right, with a few round soft orange red paper lanterns hanging under the eaves, plain off-white cloth hanging in the doorways, a wooden bench and stacked wooden crates by a door. In the middle, small distant rooftops. The ground strip is pale gray stone paving.` |
| `onsen` | `A hot spring town in the hills. Rounded muted olive hills with a few small pine trees lie behind. On the left, a wooden bathhouse with a gray tiled roof. On the right, a small arched wooden footbridge over a narrow pale sky blue stream. In the middle, several soft wavy pale off-white steam wisps rise from the ground. The ground strip is rounded gray rocks.` |
| `ryokan` | `A traditional inn garden. On the left, a long low wooden inn building with a dark gray tiled roof and a wooden veranda. On the right, a round trimmed pine tree in muted olive and a gray stone lantern. In the middle, a small calm pale sky blue pond with stepping stones and a low trimmed hedge. The ground strip is pale raked gravel.` |

- 장면 그림의 대상(초밥, 그릇, 전철, 도리이, 꼬치, 목욕통, 찻주전자)은 **이름을 쓰지 않는다.** 금지어로 적어도 모델이 그려 넣는다(scene-art/brief.md 5.2의 표, "이름을 적으면 오히려 그려 넣으므로").
- 바탕을 "pale sand beige"로 둔 이유: 지난 지도 띠 초안(home-map.md의 옛 2단계 프롬프트, 2026-12-02 지움)과 장면 그림의 SAND와 같아 모델이 잘 따르고, `remove_bg.py`가 가장자리부터 지운다. 하늘을 하늘색으로 그리게 하면 물(하늘색)과 하늘 사이에 외곽선이 없을 때 물까지 지워진다.

**명령** (예: `sushi`, 저장소 루트에서):

```bash
.venv/bin/python tools/gen_image.py "{BACKDROP_STYLE} {PALETTE} Subject: {sushi 대상 문장} {BACKDROP_LAYOUT}" \
  --name backdrop-sushi --out docs/design/backdrop-art/source/candidates \
  --width 1280 --height 640 --seed 301 --count 4
```

`--steps 8 --shift 3.0`(기본값)은 바꾸지 않는다. 다른 장면은 대상 문장과 `--name backdrop-{id}`만 바꾼다. `{…}` 자리에는 위 블록의 문장을 그대로 넣는다(`**` 표시 없이).

### 7.4 후보 수와 합격 검사

- **장면마다 후보 4장**(시드 301~304). 합격이 없으면 7.6.
- 먼저 `tools/make_backdrop_art.py check {후보.png}…`로 바탕을 지우고 수치(N)를 낸 뒤, 눈 검사(B)를 한다. 하나라도 걸리면 버린다.

**수치 검사** (바탕을 지운 1280×640 RGBA에서. "불투명" = 알파 ≥ 128):

| # | 무엇 | 기준 | 뜻 |
|---|---|---|---|
| N1 | 지운 바탕 비율 | 30% ~ 70% | 풍경이 너무 비거나 벽처럼 꽉 차지 않음 |
| N2 | 위 1/8(80줄)의 불투명 비율 | ≤ 2% | 바 아래 16pt가 비어 있음 |
| N3 | 가운데 1/3 열(x 427~853)의 불투명 비율 ÷ 양옆 1/3 평균 | ≤ 0.85 | 가운데가 낮고 성김. 다가오는 칸이 지나가는 자리 |
| N4 | 진한 픽셀(상대 휘도 < 0.05, 불투명) 비율 | ≤ 6% | 외곽선이 가늘고 그림이 조용함 |
| N5 | 불투명 픽셀 가운데 색상 125°~160°(채도 ≥ 25%) / 330°~359°(채도 ≥ 25%) | ≤ 3% / ≤ 1% | 판정 색과 섞이지 않음 (화면 폭 그림이라 장면 그림의 10%보다 엄하게) |
| N6 | 지운 뒤 풍경 안에 생긴 투명 구멍(투명 영역 가운데 가장자리와 이어지지 않은 것) | 0 | 바탕 지우기가 풍경을 먹지 않음 |
| N7 | `build` 뒤 계산된 불투명도 | 라이트 ≥ 0.20, 다크 ≥ 0.06 | 씻긴 뒤에도 보임 (2.3 하한) |
| N8 | (참고) 라이트 기본 색 합성의 띠 영역 휘도 표준편차, 다크 기본 색 합성의 최대 휘도 | 낮을수록 조용함 / 0.025 이상이면 다크에서 보임 | 여러 장이 통과하면 고르는 순서에 쓴다. 고른 8장의 값을 이 문서에 적는다 |

**눈 검사** (1280×640 원본을 100%로, 그리고 402×201pt 크기로 줄여 본다):

| # | 확인 | 탈락 조건 |
|---|---|---|
| B1 | 틀 | 테두리, 둥근 사각 틀, 비네트 |
| B2 | 글자 | 확대했을 때 글자, 숫자, 글자처럼 보이는 낙서. 간판·차양·초롱·문 천을 특히 본다 |
| B3 | 생물 | 사람, 동물, 새, 얼굴(창문 두 개 + 문이 얼굴처럼 보이는 집 포함) |
| B4 | **장면 그림의 대상** | 7.1 "넣지 않는 것"이 알아볼 만한 크기로 있다 (전철, 도리이, 초밥, 그릇, 꼬치, 목욕통, 찻주전자) |
| B5 | 하늘 | 구름, 해, 그라데이션 하늘. 지워지지 않고 남는다 |
| B6 | 원근 | 가운데로 빨려 들어가는 길, 소실점 |
| B7 | 선 | 외곽선이 그림 폭의 1%(13px)보다 굵거나, 끊기거나, 스케치처럼 여러 겹 |
| B8 | 바탕 지우기 | 지운 결과(체크무늬 위)에서 풍경 가장자리에 베이지 테, 지워진 지붕·물 |
| B9 | 세트 | 이미 고른 풍경 옆에 놓았을 때 선 굵기, 밝기, 물건 크기가 다른 계열 |
| B10 | 고증 | 기와, 신사 지붕, 승강장, 료칸이 다른 나라 모양과 섞임 |
| B11 | **장소 식별** (2026-11-25 추가) | 홈에 깔린 모습(`build` 뒤 기본 색 라이트 합성, 402×201pt 크기, 아래 30% 씻김 포함)을 **장면 이름을 가리고 3초** 봤을 때 그 장면으로 읽히지 않는다. 읽히게 하는 단서(7.8.1처럼 장면마다 하나 정함)가 (a) 402pt 폭에서 40pt(원본 1280에서 128px) 이상, (b) 원본 높이 0.65H(416px)보다 위에 있어 아래 30% 씻김에 묻히지 않음, (c) 다른 장면 풍경으로 바꿔 붙여도 말이 되는 물건(가게 일반, 나무, 화분)이 아님. 셋 중 하나라도 아니면 탈락. 판정자는 대상을 알고 보므로 치우친다. 그래서 고른 그림은 7.4 끝의 비교 시트로 사용자에게 **이름 없이 먼저** 보여 확인받는다 |

- B11은 돈카츠집 4차(7.8)와 료칸의 다음 시도부터 쓴다. 돈카츠집 5차는 7.9.5의 체크 항목 T1~T12로 본다. 이미 고른 6장(스시집, 소바·우동집, 역, 신사·축제, 이자카야, 온천)은 이 기준으로 다시 판정하지 않았다. 다시 볼지는 PM이 정한다.
- 통과한 후보가 여럿이면: B4에서 가장 먼 것(장면 그림 대상의 흔적이 없음) → N3이 작은 것(가운데가 조용함) → N8 표준편차가 작은 것 순.
- 고른 뒤 사용자에게 8장 비교 시트(`build/backdrop/sheet.png`, 기본 색 라이트·다크 합성)를 보여 확인받는다(장면 그림 때와 같음).

### 7.5 넣는 방법 (`tools/make_backdrop_art.py`)

파이썬 + Pillow. 이름과 인자는 developer가 정해도 되고, 아래 단계를 한다.

| 하위 명령 | 하는 일 |
|---|---|
| `check 후보.png…` | `remove_bg.py`의 `remove_bg()`(허용차 40)로 바탕을 지우고 N1~N6을 출력 |
| `build` | `docs/design/backdrop-art/source/backdrop-{id}.png`마다: ① 바탕 지우기 ② **어두운 끝 들어올리기**: 상대 휘도 0.18 미만인 불투명 픽셀을 선형 RGB에서 흰색 쪽으로 섞어 휘도 0.18로 맞춤(색상은 유지). 외곽선이 묶는 불투명도를 풀어 면이 더 보이게 한다 ③ 1320×660으로 LANCZOS ④ **아래 30% 알파 줄임**: 행 y가 0.70H → H로 갈 때 알파 × (1 − smoothstep(t)) ⑤ 썸네일 300×150 ⑥ `skins.json`의 5색 × 2모드에서 2.3 조건을 만족하는 가장 큰 o를 0.01 단위 내림으로 찾고 `limits`로 자름 ⑦ `build/backdrop/`에 쓰고 에셋 카탈로그로 복사, `backdrops.json`의 `opacity`를 씀 ⑧ 비교 시트 |
| `verify` | 6.4 V1~V6 |

- 입력은 고른 원본(불투명)이고, 지우기·들어올리기·씻김은 모두 도구가 한다. 원본을 손으로 고치지 않는다.
- 고른 그림: `docs/design/backdrop-art/source/backdrop-{id}.png`와 같은 이름의 `.json`(프롬프트, 시드). 후보 폴더 `docs/design/backdrop-art/source/candidates/`는 커밋하지 않는다(`.gitignore`에 더해 두었다).

### 7.6 안 될 때

- 4장 중 3장 이상이 같은 이유로 걸리면 시드가 아니라 문장 탓이다. STYLE·PALETTE·LAYOUT은 그대로 두고 대상 문장만 고쳐 4장을 더 뽑는다(`--seed 305 --count 4`).
  - N3(가운데가 꽉 참): 대상 문장의 "In the middle, …"를 "In the middle, only …, small and far away."로.
  - N2(위가 참): 키 큰 것(삼나무, 등대)에 "short"를 붙인다.
  - B4(대상이 나옴): 그 물건을 부르는 단어(예: shrine → "shrine hall"만 남기고 "festival" 빼기)를 줄인다.
  - B7(선이 굵음): BACKDROP_STYLE의 "about half of one percent"를 그대로 두고 대상 문장 끝에 "All lines are thin."을 더한다. 그래도 굵으면 "about one percent"(화면에서 약 4pt)로 올려 전체를 다시 맞춘다(8장 모두 같은 값).
- 같은 이유로 두 번 실패하면 PM에게 알린다.

### 7.7 장수와 시간

| 그림 | 생성 | 시간 (기준 Mac, 0.82MP 한 장 약 3~4분) |
|---|---|---|
| 8장면 × 후보 4 | 32 | 약 1.6~2.2시간 |
| 다시 뽑기 (예상 2~3장면) | 8~12 | 약 0.5~0.8시간 |
| 고르기, 비교 시트, 확인 | | 약 0.5~1시간 |
| 합계 | 40~44 | **약 3~4시간** |

### 7.8 돈카츠집 4차 주문 (2026-11-25, designer)

이슈 #7 저장소 주인: 지금 넣은 309가 "전혀 돈카츠집 같지 않음". 이 절만 보고 `SUBJECTS["tonkatsu"]`를 고쳐 4장을 그리고 판정한다. STYLE·PALETTE·LAYOUT, 생성 크기, 7.4의 N1~N8·B1~B10은 그대로다. B11(장소 식별)을 더해 판정한다.

#### 7.8.0 309가 왜 돈카츠집으로 안 읽히나

- 3차 문장은 N4(진한 픽셀 6%)를 맞추려고 "낮은 단층 가게, 넓은 무지 벽, 무지 노랑 차양, 화분, 나무"만 남겼다. 이 가운데 **돈카츠와 이어지는 물건이 하나도 없다.** 노랑 차양 가게 두 채와 둥근 나무는 어느 나라 어느 동네의 가게로도 읽힌다.
- 홈에서는 더 약해진다. 라이트 곱하기 0.27로 씻기고, 모델이 풍경을 원본 아래 40~50%에만 그려 홈에서는 띠 201pt 가운데 y 약 70~170pt의 가는 띠가 된다(구현 메모 "화면에서 본 것"). 작은 물건(화분, 문 손잡이)은 보이지 않고 **큰 덩어리의 모양과 색**만 남는다.
- 다른 통과 장면은 큰 덩어리 하나가 장소를 말한다: 스시집은 등대와 물띠, 온천은 김 줄기와 아치 다리, 신사는 초롱 줄과 큰 삼나무. 돈카츠집에는 그런 덩어리가 없었다.
- 7.1의 "넣지 않는 것"이 **음식 전부**를 막고 있어 돈카츠를 알릴 길이 처음부터 없었다. 이 목록은 장면 그림(가츠동 그릇)과 같은 그림이 되풀이되는 것을 막으려던 것이다(1.2, B4). 4차는 이 목록을 "덮밥 그릇과 그 부속"으로 좁힌다(7.8.2).

#### 7.8.1 단서: 무엇을, 어디에, 얼마나 크게

장소 단서는 **썬 돈카츠** 하나로 정한다. 황갈색 길쭉한 덩이 + 썬 단면의 세로 줄 4개 + 흰 타원 접시. 홈에서 씻겨도 남는 것은 색 덩어리와 실루엣이고, "황갈색 덩이에 세로로 썬 줄"은 돈카츠(돈가스) 말고 다른 것으로 읽히기 어렵다. 한국 사용자에게도 썬 돈가스는 익숙한 모양이다. 보조 단서는 **무지 남색 노렌**(세 폭, 글자 없음)으로, "일본 밥집"임을 알린다(노랑 차양 대신).

| 항목 | 변형 A: 지붕 위 큰 돈카츠 간판 | 변형 B: 벽 진열창의 돈카츠 접시 |
|---|---|---|
| 현지 근거 | 일본 식당가의 입체 음식 간판(지붕 위나 처마 위에 음식 모양을 크게 올린 간판) | 식당 앞 음식 모형 진열창(쇼윈도). 학습 단어 とんかつ, ひれかつ가 메뉴 단계의 단어다 |
| 자리 | **오른쪽 가게 지붕 위.** 오른쪽 1/3(원본 x 853~1280)이 홈에서 가장 덜 가려진다. 왼쪽 위(402pt에서 x 16~88pt, 띠 y 0~70pt)는 장면 띠 그림 72pt가 지나가는 자리라 큰 단서를 두지 않는다 | **양쪽 가게 벽, 문 옆 진열창 안 선반.** 선반 높이는 문 위쪽 절반. 원본 0.70H(448px)부터 시작하는 아래 30% 씻김보다 위에 있어야 한다 |
| 크기 (원본 1280×640 → 402pt) | 간판 폭 ≈ 지붕 폭, 약 340~400px(107~126pt), 높이 약 120~150px(38~47pt). 돈카츠 조각 5개, 조각 하나 폭 약 60~70px(약 20pt) | 접시 하나 폭 약 180~220px(57~69pt), 가게 앞면 폭의 약 절반. 가게마다 접시 하나 |
| 단서 바닥 높이 | 간판 아래 끝이 지붕 꼭대기. 원본 y 약 220~370px | 접시 아래 끝 원본 y ≤ 416px(0.65H) |
| 돈카츠 색 | 겉 warm yellow + warm wood brown 사이의 황갈색 면, 썬 면 pale cream(단면 둘레만 황갈색 테) | 같음. 접시 옆에 연노랑 양배추 덩이 하나(곡선 3~4개만) |
| 보조 | 두 가게 모두 무지 남색 노렌 | 같음 |
| 빼는 것 | 노랑 차양, 화분, 양끝 큰 나무, 창살, 지붕 줄무늬 | 같음 |
| 예상 강점 / 약점 | 단서가 가장 크고 가장 높아 씻김에 안 묻힌다. 간판이 너무 크면 "기괴한 지붕"이나 빵으로 읽힐 수 있다 | 현실적이고 조용하다. 단서가 A보다 작고, 모델이 선반을 아래로 내리면 씻김에 묻힌다(B11 b) |

**N4(진한 픽셀 ≤ 6%)와 양립시키는 법**: 단서는 **크고 면이 넓은 물건 하나**라 둘레 길이 대비 면적이 크다. 1280×640에서 간판 하나의 외곽선(둘레 약 1,000px + 썬 줄 4개 약 500px, 굵기 6px)은 약 9,000px = 전체의 약 1.1%다. 309가 5.3%였으므로 그대로 더하면 6.4%로 넘는다. 그래서 309에 있던 작은 선을 같은 몫만큼 뺀다: 노랑 차양(물결 가장자리와 줄무늬), 화분 두 개, 양끝 큰 원 나무 두 그루, 문 손잡이, 땅의 차선 점선. 왼쪽 가게는 오른쪽보다 작고 창이 없다. 빵가루 점무늬, 양배추 채는 그리지 않는다(문장에 "smooth, no dots", "only a few curved lines"). 예상 N4 5~6%.

**N3(가운데 ≤ 0.85)와 양립시키는 법**: 단서는 양끝 1/3에만 있다. 가운데는 "작고 먼 낮은 덤불 하나"뿐이다. 간판이 오른쪽을 키우므로 양옆 평균이 올라가 N3는 오히려 내려간다(309 0.38).

**N2(위 1/8 ≤ 2%)**: 간판 꼭대기가 원본 y 80px보다 아래여야 한다. 모델이 풍경을 아래 절반에 그려 온 경향(구현 메모)으로 보면 여유가 있다. 넘으면 7.6의 "short"처럼 "a low wide sign"으로 고친다.

**N5**: 양배추를 "pale yellow"로 쓴다. 연두로 나오면 색상 80~110° 언저리라 125° 밑이 보통이지만, 넘으면 B의 양배추를 빼고 다시 판정한다(접시와 돈카츠만으로도 단서는 선다).

**양립이 안 될 때의 장면 단위 조정 (제안, PM 확인 필요)**: 4장 중 단서가 B11을 통과하고 N4만 6.0~7.0%이며 B7(선 굵기 13px 이하)과 N7(라이트 o ≥ 0.20)이 통과하는 후보가 있으면, 돈카츠집에 한해 N4 상한을 **7%**로 올려 그 후보를 쓰기를 제안한다. 근거: N4는 "선이 굵지 않고 그림이 조용함"의 대리 수치이고, 실제로 홈의 세기를 묶는 것은 V1(휘도 0.55)과 N7이다. 단서가 큰 면이라 생기는 외곽선 몫은 조용함을 크게 해치지 않는다. **이 조정은 기준 변경이라 designer가 정하지 않는다.** developer는 그런 후보가 나오면 고르지 말고 수치와 함께 PM에게 올린다.

#### 7.8.2 장면 그림과 겹치지 않는가 (B4, PM 확인 필요)

- 장면 그림 `thumb-tonkatsu`는 **가츠동**이다: 깊은 남색 그릇, 흰 밥, 달걀 얹은 돈카츠, 젓가락, 김 세 줄기. 4차 단서는 **얕은 흰 타원 접시 위 썬 돈카츠**(A는 간판, B는 진열 접시)라 그릇·밥·달걀·젓가락·김이 없고 실루엣이 다르다(깊은 둥근 그릇 vs 납작한 타원). 1.2의 "같은 대상 금지"에는 걸리지 않는다고 본다.
- 그래서 7.1의 "넣지 않는 것"을 "그릇, 음식, 젓가락"에서 "**덮밥 그릇(깊은 그릇), 밥, 달걀, 젓가락, 김 줄기**"로 좁혔다. B4 판정은 이 좁힌 목록으로 한다. 가츠동처럼 보이는 그릇이 나오면 탈락이다.
- 다만 **같은 음식이 홈에 두 번 나온다**(띠 그림의 가츠동 속 돈카츠, 바탕의 돈카츠). 또 단어 그림 `word-tonkatsu`(접시의 썬 돈카츠 + 양배추)와 리워드 머리 아이템 `tonkatsu_slice`와도 같은 음식이다. 단어 그림·아이템은 홈 바탕과 같은 화면에 나오지 않고(바탕은 홈에만), 리워드 아이템을 기리 머리에 얹으면 홈에서 기리 머리의 돈카츠와 바탕의 돈카츠가 한 화면에 보인다. 장소를 알리려면 이 겹침은 피할 수 없다고 판단했다. **0.1의 "같은 물건이 두 번 나오면 되풀이" 원칙을 돈카츠집에서 푸는 것이라 PM 확인이 필요하다.** 받아들이지 않으면 남는 단서는 노렌뿐이고, 노렌만으로는 이자카야·스시집과 구별되지 않아 B11을 넘기 어렵다.

#### 7.8.3 변형과 장수

| 변형 | 시드 | 장수 | 고른 이유 |
|---|---|---|---|
| A 지붕 위 큰 돈카츠 간판 | **313, 314** | 2 | 단서가 가장 크고 높다. 씻김·가림에 가장 강하다 |
| B 벽 진열창의 돈카츠 접시 | **315, 316** | 2 | A가 기괴하거나 빵으로 읽히면 쓸 현실적인 대안. 단서는 작지만 조용하다 |

- 1~3차가 301~312를 썼다. 4차는 **313~316**.
- 2장씩 나눈 이유: 두 접근 가운데 어느 쪽이 모델에서 잘 나오는지 아직 모른다. 4장을 한쪽에 몰면 그 접근이 안 될 때 5차가 또 든다.
- 7.6의 "4장 중 3장 이상 같은 이유" 규칙은 변형마다 2장 중 2장으로 읽는다. 두 변형 모두 같은 이유로 실패하면 PM에게 알린다(돈카츠집은 이미 세 번 다시 뽑았으므로 5차는 PM이 정한다).

#### 7.8.4 대상 문장 (`SUBJECTS["tonkatsu"]`)

변형 A로 313~314를 그리고, 문장을 변형 B로 바꿔 315~316을 그린다. 고른 뒤에는 **고른 변형의 문장을 `SUBJECTS["tonkatsu"]`에 남긴다**(`source/backdrop-tonkatsu.json`과 글자 하나 다르지 않게, 구현 메모의 규칙). 주석에는 "4차(2026-11-25, 시드 313~316), 7.8"과 변형 이름을 적는다.

변형 A (313, 314):

```
A small Japanese pork cutlet restaurant street seen straight from the front. On the right, a low one-story wooden restaurant with a smooth plain dark gray roof, a wide plain off-white wall and a short plain dark indigo noren curtain of three panels over the door. On top of its roof stands one big low flat sign, as wide as the roof, shaped like a golden brown breaded pork cutlet cut into five thick slices, each slice showing a pale cream cut face, lying on a flat oval off-white plate. On the left, a smaller low one-story wooden restaurant with a smooth plain dark gray roof, a plain off-white wall with no windows and the same short plain dark indigo noren curtain. In the middle, only one low round muted olive bush, small and far away. No trees at the ends. Large simple shapes with few small details; the cutlet surface is smooth, with no dots. The ground strip is a plain pale gray paved strip. All lines are thin.
```

변형 B (315, 316):

```
A small Japanese pork cutlet restaurant street seen straight from the front. On the left and on the right, low one-story wooden restaurants with smooth plain dark gray roofs, wide plain off-white walls and short plain dark indigo noren curtains of three panels over the doors. Beside each door, a wide open display window is set high in the wall, level with the top half of the door, with one wooden shelf holding one big flat oval off-white plate, about half as wide as the shop front. On each plate lies a golden brown breaded pork cutlet cut into five thick slices, each slice showing a pale cream cut face, next to a small rounded mound of pale yellow shredded cabbage drawn with only a few curved lines. In the middle, only one low round muted olive bush, small and far away. No trees at the ends. Large simple shapes with few small details; the cutlet surface is smooth, with no dots. The ground strip is a plain pale gray paved strip. All lines are thin.
```

- 쓰지 않은 말: katsudon, rice, bowl, egg, chopsticks, steam(장면 그림의 대상과 부속. 7.3 끝의 "이름을 적으면 그려 넣는다"), awning(309의 노랑 차양이 "아무 가게"로 읽힌 원인), sign 위 글자(LAYOUT이 이미 막는다).
- "pork cutlet restaurant"는 장소를 모델에 알리려고 넣었다. 탁자·의자 같은 실내가 나오면 B6·N3로 걸리므로 그때는 "restaurant street"를 "street of small wooden eateries"로 바꾼다.

명령 (저장소 루트):

```bash
.venv/bin/python tools/gen_image.py "$(.venv/bin/python tools/make_backdrop_art.py prompt tonkatsu)" \
  --name backdrop-tonkatsu --out docs/design/backdrop-art/source/candidates \
  --width 1280 --height 640 --seed 313 --count 2
# SUBJECTS["tonkatsu"]를 변형 B로 바꾼 뒤
.venv/bin/python tools/gen_image.py "$(.venv/bin/python tools/make_backdrop_art.py prompt tonkatsu)" \
  --name backdrop-tonkatsu --out docs/design/backdrop-art/source/candidates \
  --width 1280 --height 640 --seed 315 --count 2
```

#### 7.8.5 판정 순서와 고르기

1. `make_backdrop_art.py check`로 N1~N6. 7.4 기준 그대로(N4 6%). N4만 6~7%인 후보는 7.8.1 끝대로 표시만 해 둔다.
2. 눈 검사 B1~B10. B4는 7.8.2의 좁힌 목록으로. 돈카츠가 빵·바나나·통나무로 보이면 B11에서 다룬다.
3. **B11 장소 식별**: 후보마다 `build`와 같은 처리(지우기, 들어올리기, 아래 30% 씻김)를 한 뒤 기본 색 라이트 o 0.27로 합성해 402×201로 줄인 그림을 본다. 이름을 가리고 3초 안에 "돈카츠(돈가스) 가게"로 읽히는가, 단서가 128px(40pt) 이상이고 0.65H 위에 있는가.
4. 여럿 통과하면: B11에서 단서가 더 큰 것 → 7.4 순서(B4, N3, N8).
5. 309와 나란히 둔 비교 시트(`docs/review/backdrop-tonkatsu-r3.png`, 위 칸 원본, 아래 칸 홈 합성 + 판정)와 홈 스크린샷 `backdrop-tonkatsu-light.png`·`-dark.png`를 다시 찍는다. PM이 이슈 #7에 **장면 이름을 밝히지 않은 홈 합성본을 먼저** 올려 "어느 가게로 보이는지" 저장소 주인에게 묻는다.
6. 통과가 없으면 309를 빼지 말고(바탕이 없는 것보다 낫다는 판단은 PM이 한다) 판정을 `verdicts.json`에 적고 PM에게 알린다.

### 7.9 돈카츠집 5차 주문 (2026-11-27, designer)

4차 314도 사용자가 반려했다("저게 무슨 돈가스집이야", 2026-11-27). 이 절만 보고 4장(317~320)을 그리고 판정한다. STYLE·PALETTE·LAYOUT, 생성 크기, 명령의 다른 인자, 7.4의 N1~N8·B1~B10 기준값은 그대로다. B11은 7.9.5의 체크 항목으로 본다. 7.8의 문장과 자리 값은 쓰지 않는다.

#### 7.9.0 왜 두 번 다 돈카츠집으로 읽히지 않았나

| 차수 | 무엇이 단서였나 | 읽힌 것 | 원인 |
|---|---|---|---|
| 3차 309 | 없음 (가게 두 채, 노랑 차양, 나무) | 어느 동네 가게 | 돈카츠와 이어지는 물건이 하나도 없었다(7.8.0) |
| 4차 313·314 (A 지붕 간판) | 지붕 위 큰 썬 돈카츠 간판 | 빵 덩이, 애벌레, "음식 간판 노점" | 아래 넷 |
| 4차 315·316 (B 진열 접시) | 벽 선반의 작은 접시 | 소시지, 핫도그 | 아래 넷 + 단서가 0.65H 아래로 내려가 씻김에 묻힘 |

1. **돈카츠를 돈카츠답게 하는 모양이 빠졌다.** 모델은 "썬 돈카츠"를 끝이 둥근 통에 빵가루 점, 크림 단면 + 갈색 테로 그렸다. 이것은 그대로 **썬 빵의 모양**이다. 사람이 돈카츠로 알아보는 모양은 (가) 위가 평평하고 모서리가 각진 납작한 조각, (나) 조각이 한 줄로 기대어 단면이 보임, (다) 뒤의 **채 썬 양배추 산**, (라) 흰 접시 셋이 함께 있을 때다. 4차 A에는 양배추가 없었고 B는 양배추가 작았다.
2. **가게가 주제였고 음식은 부품이었다.** 문장의 앞 절반이 가게였고, 모델은 가게를 앞이 뚫린 노점 틀(기둥·선반·지붕 줄)로 그렸다. 선 예산(N4)을 가게가 먹고, 음식은 남은 자리에 작게 들어갔다. 지붕 위 음식 간판은 모양 자체가 낯설어(기괴한 지붕) 주의를 "이게 뭐지"로 돌렸다.
3. **색이 주황으로 갔다.** "golden brown"이 주황 덩이로 나와 소시지·핫도그 쪽으로 읽혔다.
4. **자리가 모델 습관과 맞지 않았다.** 모델은 풍경을 그림 아래 40~50%에 그린다(구현 메모). 벽 선반은 그 습관대로 내려가 아래 30% 씻김에 묻혔다.

**5차의 방향**: 위계를 뒤집는다. **돈카츠 접시가 주제**(그림 폭의 1/3, 오른쪽 끝)이고, 장소는 **노렌 하나**가 보조로 말한다. 가게 건물은 작게 멀리(변형 A) 두거나 아예 없앤다(변형 B). 선 예산은 음식에 먼저 준다.

#### 7.9.1 기존 제약과의 관계

| 제약 | 5차와 충돌하나 | 처리 |
|---|---|---|
| 1.1 "풍경 = 그 장면의 **바깥 장소**의 넓은 모습" | **충돌한다.** 5차는 장소보다 음식이 주제인 정물에 가깝다(카운터 위 접시 + 뒤의 가게나 노렌) | 실내를 그려도 된다고 사용자가 정함(2026-11-27, 이슈 #7). 1.1에 반영 |
| 1.2·7.8.2 같은 음식이 홈에 두 번 (띠 그림 가츠동 속 돈카츠, 바탕 돈카츠) | 4차와 같다 | 7.8.2의 판단 그대로. 4차를 그렸으므로 이미 받아들인 것으로 읽지만, PM 확인 기록이 없으면 여전히 확인 필요 |
| 7.1 "넣지 않는 것" (덮밥 그릇, 밥, 달걀, 젓가락, 김) | 정식 쟁반(밥·국)을 넣으면 충돌 | **밥·국·쟁반을 넣지 않는다.** 흰 밥이 든 그릇은 띠 그림 가츠동과 가장 비슷한 실루엣이고(B4), 국그릇 옻칠은 진한 면(N4), 쟁반은 선이 는다. 정식 느낌은 양배추 산이 맡는다. 7.1 표에 국그릇·쟁반·소스병을 더했다 |
| 7.2·LAYOUT "글자 넣지 않는다", B2 | 노렌에 「とんかつ」를 쓰면 충돌 | 5차에서 쓰지 않는다. 7.9.6 안 C로 따로 둔다(사용자 결정) |
| 7.2·LAYOUT "동물 넣지 않는다", B3 | 돼지 그림 간판은 충돌 | 쓰지 않는다. 돼지만으로는 고깃집·정육점으로도 읽혀 B11 (c)도 약하다 |
| 7.2 "정면 눈높이, 원근 거의 없음" | 접시를 납작한 타원으로 그리는 정도는 4차와 같다 | 그대로 |
| 0.65H 위(B11 b), 위 1/8 비움(N2), 가운데 1/3 성김(N3) | 접시를 "앞에 크게" 두면 아래로 내려가 씻김에 묻힌다 | 카운터를 땅 띠로 삼아 **높게**(아래 절반 조금 못 미치게) 세우고 접시를 그 위에 둔다(7.9.2) |

#### 7.9.2 구성과 자리

원본 1280×640 기준. 괄호는 402×201pt 띠에서의 값(× 0.314).

| 요소 | 자리 | 크기 | 색 | 몫 |
|---|---|---|---|---|
| 카운터 (= 땅 띠) | 그림 폭 전체. 위 끝 y ≈ 380~400px (119~126pt) | 높이 = 아래 끝까지(그림의 아래 40% 조금 못 됨) | warm wood brown 단색, 나뭇결 없음 | 접시를 높이 올리는 받침. 아래 30%는 도구가 씻긴다 |
| **접시** | **오른쪽 끝**, x ≈ 860~1260px (270~396pt). 아래 끝 ≤ 416px (≤ 131pt) | 폭 ≈ 400px (126pt, 그림 폭 1/3) | off-white 납작한 타원 | 주 단서의 바닥 |
| **양배추 산** | 접시 뒤쪽 | 폭 ≈ 220~260px, 꼭대기 y ≈ 150~200px (47~63pt) | pale cream + pale yellow, 한 덩어리 + 짧은 곡선 3개 | 주 단서. "돈카츠 정식"을 말한다 |
| **썬 돈카츠** | 양배추 앞, 한 줄로 기댐 | 조각 4개, 줄 전체 폭 ≈ 260~320px (82~100pt), 높이 ≈ 90~110px | 겉 warm golden yellow(주황 아님), 단면 아주 옅은 분홍기 off-white | 주 단서. 위가 평평하고 모서리가 각짐 |
| 가게 (변형 A만) | 왼쪽 끝, 카운터 뒤 멀리 | 폭 ≈ 180~240px, 지붕 꼭대기 y ≥ 230px | 옅은 회색 지붕, off-white 벽, 창 없음 | 보조: "밥집" |
| 노렌 | A: 가게 문을 다 덮음. B: 왼쪽 끝에서 들어온 짧은 나무 보에 매달림, 아래 끝이 카운터에 닿음. x ≤ 320px (≤ 100pt) | 세 폭, 두 틈 | **medium indigo blue**(외곽선보다 확실히 밝게) | 보조: "일본" |
| 가운데 1/3 (x 427~853) | 빈 카운터만 | – | – | N3, 지나가는 칸 자리 |

**왜 오른쪽 끝인가 (지도 요소에 가리지 않는 자리)**: 홈에서 이 띠 위를 지나가는 것과 그 x 범위(402pt).

| 지도 요소 | x (pt) | 접시(270~396pt)와 |
|---|---|---|
| 세션 칸 (가운데 x 0.40·0.52·0.46, 폭 152) | 약 85~285 | 오른쪽 15pt만 걸침. 칸은 지나갈 뿐이다 |
| 점선 길 (칸 가운데를 이음) | 약 161~209 | 겹치지 않음 |
| 장면 띠 그림 72pt + 받침 | 12~92 | 겹치지 않음. 그래서 왼쪽 위(원본 x < 300, y < 230)에는 큰 단서를 두지 않는다 |
| 장면 띠 글자 두 줄 | 약 100~222 | 겹치지 않음 |
| 장면 띠 스티커 2장 | 282~386 (띠 세로 가운데) | 장면 띠가 이 높이를 지나갈 때만 잠깐 겹친다. 피할 자리가 없어 받아들인다 |
| 기리·말풍선, "지금 칸으로" | 뷰포트 70% 언저리, 아래 | 띠 밖 |

- 세로: 단서는 원본 y 150~416px(47~131pt)에 모인다. 위 1/8(80px)보다 아래이고, 아래 30% 씻김(448px~)보다 위다. 모델이 그림을 아래로 내리는 습관에 맞서 **카운터 자체를 높게** 세우는 것이 핵심이다. 카운터 위 끝이 448px 아래로 내려가면 B11 (b)로 탈락이다.

#### 7.9.3 선이 진해지지 않게 (N4 ≤ 6%, 한도는 그대로)

4차의 진한 픽셀은 거의 모두 외곽선이었고, A는 큰 면 둘레에서 선이 약 10px로 굵어졌고, B는 기둥·선반·창틀 같은 작은 선이 많았다(가는 선 6px에서도 9.9%). 한도를 넘지 않으려면 **선 길이 합**을 줄이고 **선 굵기를 큰 면에서도 같게** 해야 한다.

예산: 전체 819,200px의 6% = 약 49,000px. 선 굵기 8px이면 선 길이 합 약 6,100px, 10px이면 약 4,900px. 309(통과, 5.3%, 약 8px)의 선 길이는 약 5,400px였다. **목표 선 길이 합 ≤ 5,500px.**

| 요소 | 어림 선 길이 (px) | 줄인 방법 |
|---|---|---|
| 카운터 위 끝 선 | 1,280 | 나뭇결·판자 줄 없음, 앞면은 단색 한 면 |
| 접시 타원 | 약 850 | 테두리 무늬 없음, 겹 테 없음 |
| 양배추 산 | 약 600 + 곡선 3개 150 | 채 썬 줄 대신 한 덩어리 + 짧은 곡선 셋 |
| 돈카츠 조각 4개 (겉 테 + 단면) | 약 1,900 | 5조각 → 4조각. 빵가루 점·결 없음. 위 가장자리만 살짝 울퉁불퉁 |
| A: 작은 가게 (지붕, 벽, 노렌 세 폭) | 약 1,100 | 창·문틀·기와 줄·기둥 없음. 노렌이 문을 다 덮어 문 선이 없다 |
| B: 보 + 노렌 세 폭 | 약 900 | 건물 없음 |
| 합 | A 약 5,900 / B 약 5,700 | 굵기 8px에서 5.8% / 5.6%. 경계선이라 아래 문장 장치를 함께 쓴다 |

대상 문장에 넣은 장치:

1. **선이 큰 면 둘레에서도 같은 굵기**: "The outline stays equally thin around big shapes." (4차 A의 10px 대책)
2. **작은 선 금지 목록**: "no dots, no crumbs, no texture, no stripes, no tile lines, no posts, no shelves, no window bars, no wood grain".
3. **진한 면 금지**: "No black, dark brown or dark gray filled areas; the only dark color is the thin outline." 4차 314의 가게 안 진한 회갈색 면 같은 것을 막는다. 노렌은 팔레트의 dark indigo 대신 **medium indigo blue**로 쓴다. dark indigo(휘도 약 0.03~0.05)는 면 하나로 N4를 1~3% 먹는다. 지붕은 dark gray 대신 **pale gray**.
4. **열린 곳 없음**: 문은 노렌이 덮는다("covers the whole doorway"). 열린 가게 안은 진한 면과 선반을 부른다.
5. **큰 단색 면**: 카운터 앞면, 접시, 양배추 산이 넓은 면이라 둘레 대비 면적이 크다.
6. 끝에 "All lines are thin." (7.6의 B7 대책, 다른 장면과 같은 말)

#### 7.9.4 변형, 장수, 대상 문장

| 변형 | 시드 | 장수 | 다른 점 | 보려는 것 |
|---|---|---|---|---|
| A 접시 + 멀리 작은 가게 | **317, 318** | 2 | 왼쪽에 작은 단층 가게. "tonkatsu"라는 말을 쓰지 않음 | 가게가 있어도 선 예산 안에 드는가, "가게 앞"의 장소감이 B11을 돕는가 |
| B 접시 + 노렌만 | **319, 320** | 2 | 건물 없이 보에 매달린 노렌. 음식에 "Japanese tonkatsu"를 더함 | 선이 가장 적은 구성. 모델이 아는 "tonkatsu" 모양이 빵 읽힘을 줄이는가 |

- B에만 "tonkatsu"를 넣은 이유: 모델이 이 낱말의 전형(양배추 + 썬 조각)을 알면 4차의 빵 모양을 가장 크게 줄인다. 다만 낱말을 쓰면 노렌에 글자로 써 넣을 위험이 있다(B2). 네 장을 한쪽에 걸지 않으려고 한 변형에만 넣었다. 그래서 A·B 차이는 두 가지(건물, 낱말)이고, 결과는 7.9.5의 체크로 무엇 탓인지 나눠 적는다.
- 쓰지 않은 말: katsudon, rice, bowl, egg, chopsticks, steam, soup, tray, sauce(진한 면), bread·loaf·sausage(금지어로 적어도 그려 넣는다, 7.3 끝), awning, stall, shelf(노점 틀), sign(간판을 부른다), menu(글자를 부른다).
- 고른 뒤 **고른 변형의 문장을 `SUBJECTS["tonkatsu"]`에** 남긴다(`source/backdrop-tonkatsu.json`과 글자 하나 다르지 않게). 주석: "5차(2026-11-27, 시드 317~320), home-backdrop.md 7.9" + 변형 이름. 고른 것이 없으면 마지막에 그린 변형 B를 남기고 A 문장은 이 절에 있다고 주석에 적는다.

변형 A (317, 318):

```
A Japanese pork cutlet restaurant, shown as one big plate of sliced pork cutlet on a wooden counter, with the small restaurant far behind. A long plain warm wood brown counter runs across the whole width of the image; its flat front fills a little less than the lower half of the image and is the ground strip, with no wood grain. On the right end of the counter sits one big flat oval off-white plate, about one third as wide as the image. At the back of the plate stands a tall soft rounded mound of shredded cabbage in pale cream and pale yellow, drawn as one smooth shape with only three short curved lines. In front of the mound, one flat breaded pork cutlet is cut straight across into four thick slices with square corners; the slices stand in a neat row leaning on the cabbage, and each slice shows a large very pale pinkish off-white cut face inside a thin warm golden yellow crust with a slightly bumpy top edge. The cutlet is flat and straight-edged, never round. On the far left, small and far away behind the counter, one low one-story restaurant with a plain pale gray roof, a plain off-white wall with no windows, and a short plain medium indigo blue noren curtain of three panels that covers the whole doorway. In the middle there is only the empty counter. Very few lines: no dots, no crumbs, no texture, no stripes, no tile lines, no posts, no shelves, no window bars. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

변형 B (319, 320):

```
A Japanese tonkatsu restaurant entrance, shown as one big plate of sliced Japanese tonkatsu pork cutlet on a wooden counter beside the restaurant's noren curtain. A long plain warm wood brown counter runs across the whole width of the image; its flat front fills a little less than the lower half of the image and is the ground strip, with no wood grain. On the left, a short plain warm wood brown beam comes in from the left edge of the image, and from it hangs a plain medium indigo blue noren curtain of three panels with two slits, reaching down to the counter; there is no building, no wall and no roof. On the right end of the counter sits one big flat oval off-white plate, about one third as wide as the image. At the back of the plate stands a tall soft rounded mound of shredded cabbage in pale cream and pale yellow, drawn as one smooth shape with only three short curved lines. In front of the mound, the breaded pork cutlet is cut straight across into four thick slices with square corners; the slices stand in a neat row leaning on the cabbage, and each slice shows a large very pale pinkish off-white cut face inside a thin warm golden yellow crust with a slightly bumpy top edge. The cutlet is flat and straight-edged, never round. In the middle there is only the empty counter. Very few lines: no dots, no crumbs, no texture, no stripes, no posts, no shelves. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

명령 (저장소 루트. 7.0의 환경 확인을 먼저):

```bash
# SUBJECTS["tonkatsu"]를 변형 A로 바꾼 뒤
.venv/bin/python tools/gen_image.py "$(.venv/bin/python tools/make_backdrop_art.py prompt tonkatsu)" \
  --name backdrop-tonkatsu --out docs/design/backdrop-art/source/candidates \
  --width 1280 --height 640 --seed 317 --count 2
# SUBJECTS["tonkatsu"]를 변형 B로 바꾼 뒤
.venv/bin/python tools/gen_image.py "$(.venv/bin/python tools/make_backdrop_art.py prompt tonkatsu)" \
  --name backdrop-tonkatsu --out docs/design/backdrop-art/source/candidates \
  --width 1280 --height 640 --seed 319 --count 2
```

#### 7.9.5 판정 순서와 B11 체크 항목 (5차용)

1. `make_backdrop_art.py check`로 N1~N6(기준 그대로, N4 6%). 외곽선 폭 중앙값도 4차처럼 적는다. N4만 6.0~7.0%이고 나머지와 B11을 통과하면 7.8.1 끝의 제안대로 고르지 말고 PM에게 올린다.
2. 눈 검사 B1~B10. **B2는 노렌과 접시 둘레를 확대해** 본다(B는 "tonkatsu" 낱말을 썼다). 글자처럼 보이는 획이 하나라도 있으면 탈락. B3은 양배추 산의 곡선·점이 얼굴로 보이는지(316). B4는 7.1의 좁힌 목록에 국그릇·쟁반을 더해 본다.
3. **B11**: 후보마다 `build`와 같은 처리(지우기, 들어올리기, 아래 30% 씻김) 뒤 기본 색 라이트 o 0.27로 합성, 402×201pt로 줄인 그림에서 아래를 모두 본다. 하나라도 "아니오"면 탈락.

| # | 체크 | 통과 조건 | 4차에서 걸린 것 |
|---|---|---|---|
| T1 | 첫인상 (이름 가리고 3초) | 떠오르는 말이 "돈가스/돈카츠(집)". "빵, 식빵, 바게트, 소시지, 핫도그, 고로케, 튀김, 케이크, 와플, 노점"이면 아니오 | 313·314 빵 덩이, 315·316 소시지·핫도그 |
| T2 | 조각 모양 | 402pt에서 조각 3개 이상이 따로 보이고, 위가 평평하며 모서리가 각짐. 위가 둥근 지붕형(식빵)이나 끝이 둥근 통(소시지)이면 아니오 | 끝이 둥근 통 |
| T3 | 단면 | 조각 단면이 겉보다 밝게 보이는 조각이 3개 이상. 단면이 크림·노랑으로 겉과 거의 같은 밝기면 아니오(씻긴 판화에서 구별이 사라짐) | 단면 크림 2개뿐 |
| T4 | 겉 색 | 원본에서 겉이 황금빛 노랑~옅은 갈색. 주황·주황빨강이면 아니오 | 주황 덩이 |
| T5 | 결·점 | 겉에 점·빵가루 무늬 없음(원본 100%) | 빵가루 점 |
| T6 | 양배추 | 접시 위 조각 뒤에 옅은 산이 402pt에서 따로 보임(폭 40pt 이상). 없거나 접시 옆 작은 덩이면 아니오 | A에 없음, B는 작음 |
| T7 | 크기 (B11 a) | 접시 폭 ≥ 128px(40pt), 목표 400px(126pt) | B 접시 150px |
| T8 | 높이 (B11 b) | 접시 아래 끝 원본 y ≤ 416px, 양배추 꼭대기 y ≥ 80px(N2) | B 접시 아래 끝 450~480px |
| T9 | 가로 자리 | 접시가 원본 x ≥ 853(오른쪽 1/3) 안. 가운데 1/3에는 빈 카운터만 | – |
| T10 | 일본 밥집 | 노렌이 남색 세 폭 천으로 402pt에서 보임(높이 30pt 이상). 차양·물결 지붕처럼 보이면 아니오 | 노렌이 물결 차양으로 나옴 |
| T11 | 바꿔 붙이기 (B11 c) | 이 그림을 스시집·이자카야 바탕 자리에 두면 말이 안 된다(돈카츠 접시가 장면을 정한다) | – |
| T12 | 가츠동과 구별 (B4) | 깊은 그릇, 흰 밥, 달걀, 젓가락이 없음. 띠 그림 72pt 가츠동과 나란히 두었을 때 다른 그림으로 보임 | – |

4. 여럿 통과하면: T1이 가장 빠른 것(판정자 둘 이상이면 다수) → 접시가 더 큰 것 → 7.4 순서(B4, N3, N8).
5. 4차와 같은 비교 시트를 `docs/review/backdrop-tonkatsu-r5.png`로 만든다(위 칸 원본, 아래 칸 홈 합성 + T1~T12 표). 고른 후보로 홈 스크린샷 `backdrop-tonkatsu-light.png`·`-dark.png`를 다시 찍는다. 장면 띠가 바탕 높이를 지나가는 상태(home-map.md 5.2 A-1)도 한 장 찍어 스티커가 접시를 얼마나 덮는지 본다. PM이 이슈 #7에 **이름 없이 홈 합성본을 먼저** 올려 "어느 가게로 보이는지" 묻는다.
6. 판정은 `verdicts.json`에 T 번호로 적는다(예: "B11 탈락: T2·T6").

#### 7.9.6 안 될 때

- 7.6 규칙은 변형마다 2장 중 2장으로 읽는다. 돈카츠집은 이번이 다섯 번째라 **어느 경우든 통과가 없으면 6차를 designer가 바로 쓰지 않고 PM에게 넘긴다.** 그때 고를 수 있는 다음 안(모두 결정이 필요하다):

| 안 | 내용 | 필요한 결정 |
|---|---|---|
| C 노렌에 「とんかつ」 | 모델에는 무지 노렌을 그리게 하고, 글자는 **도구가 KanjiVG 획으로 합성**한다(`place_item_art.py`가 리워드 배경 아이템의 남색 노렌에 가나를 합성하는 것과 같은 방식). 모델이 가나를 그리게 하지 않는다: 가나 학습 앱에서 틀린 글자는 탈락이 아니라 해가 되고, LAYOUT의 "No text"를 장면 하나만 풀 수 없다. 글자는 씻긴 뒤에도 노렌 면 위에 있어 지도 글자에 닿지 않는다(2.4). 검사: 합성한 네 글자가 と·ん·か·つ와 획 수·모양이 같은가, 노렌 폭 하나에 한 글자, 402pt에서 글자 높이 12pt 이상 | 사용자: 바탕 그림에 글자를 허용할지(7.2·B2 예외). 학습 글자와 헷갈리지 않는지(아직 배우지 않은 장면에서도 보임) |
| D 선 1% | 7.6의 "about one percent"로 8장 전체를 다시 맞춤 | designer + PM (고른 6장을 다시 그림) |
| E N4 7% | 7.8.1 끝의 장면 단위 완화 | PM |
| F 돈카츠집 바탕 없음 | 지금처럼 칸을 비워 둔다 | PM |

### 7.10 가타카나 8장면 주문 (2026-12-05, designer)

홈 바탕 그림은 히라가나 7장(료칸 없음)뿐이라, 가타카나 장면을 끝내도 열릴 풍경이 없다. 이 절만 보고 8장면 × 후보 4장을 그리고 판정한다. 그대로 쓰는 것: BACKDROP_STYLE·PALETTE·BACKDROP_LAYOUT(7.3), 생성 크기와 명령 인자(7.2), 수치 검사 N1~N8과 눈 검사 B1~B11(7.4), 넣는 방법(7.5). 더하는 것: 공통 조건 K1~K9(7.10.0), 상표 검사 B12(7.10.2), 장면별 B11 체크(7.10.4).

료칸은 이 절에서 다루지 않는다(이슈 #7에서 사용자 답을 기다린다).

#### 7.10.0 히라가나에서 실패한 것 → 공통 조건 K1~K9

| # | 실패 (어디서) | 조건 | 대상 문장에 넣은 말 |
|---|---|---|---|
| K1 | **얼굴** (B3): 료칸 301·302·303·306·308의 정면 대칭 "창-문-창", 스시집 301의 배 창 두 개, 돈카츠집 316의 양배추 곡선 | 건물 앞면을 정면 대칭으로 세우지 않는다. 창은 **이어진 넓은 유리 띠 하나**이거나 없다. 문은 가장자리에 두거나 유리·천으로 덮는다. **같은 크기의 작고 진한 구멍 두 개를 나란히 두지 않는다**(창, 손잡이, 화면, 걸쇠, 버튼) | "one long continuous plain flat pale sky blue glass front with nothing visible inside", "no latches", 문은 "at its far left edge" |
| K2 | **선이 굵고 많음** (N4·B7): 료칸 305~307 N4 6.3~8.4%, 돈카츠집 1·2·4차. 건물이 화면 폭에서 차지하는 몫이 크면 창살·지붕 줄 같은 작은 선이 늘어난다 | 선 길이 합 **≤ 5,500px**(7.9.3 예산, 굵기 8px에서 N4 약 5.4%). 격자를 그리지 않는다: 창살·창틀, 미닫이 칸, 기와 줄, 선반, 상자 칸막이, 바퀴살, 차선, 상품 라벨, 버튼 줄, 가격표 | 공통 끝 문장(아래 KATA_GUARD) |
| K3 | **진한 면** (N4): 돈카츠집 314 가게 안의 진한 회갈색, dark indigo 면 하나가 N4를 1~3% 먹음 | 외곽선 말고는 진한 면이 없다. 남색은 **medium indigo blue**, 지붕은 **pale gray**. 유리는 안이 비치지 않는 하늘색 단색. 열린 문간(안이 어두움)을 두지 않는다 | "No black, dark brown or dark gray filled areas", "nothing visible inside" |
| K4 | **초록** (N5): 료칸 1차 생울타리·덤불 8.4~18.4% | 식물을 넣지 않는다. 넣어야 하면 muted olive 하나, 작게 | 식물 낱말 없음 |
| K5 | **땅 띠가 지워짐** (N1·B8): 료칸 304·306·308, 돈카츠집 310 | 땅 띠를 바탕(pale sand beige)과 **다른 색 이름**으로, 그림 폭 전체에, 무늬 없이 | "The ground strip is plain pale gray …" |
| K6 | **단서가 씻김에 묻힘** (B11 b, T8): 돈카츠집 315·316(벽 선반), 317~320(접시가 카운터 앞면으로 내려옴). 모델은 풍경을 그림 아래 40~50%에 그린다(구현 메모) | 주 단서는 **땅 띠 위에 바로 서 있는 키 큰 물건** 하나. 꼭대기가 그림 위에서 약 1/4(y ≈ 140~200px), 단서를 알아보게 하는 부분이 y 416px(0.65H)보다 위. "무엇 위에 얹힌 물건"(카운터 위 접시)으로 짜지 않는다 | "its top is about one quarter of the way down from the top of the image" |
| K7 | **아무 가게로 읽힘** (B11 c, T1): 돈카츠집 309(차양 가게 두 채와 나무), 4차(빵 덩이) | 단서는 **그 장소에만 있는 물건의 실루엣** 하나. 차양·화분·창·간판 틀 같은 가게 일반은 단서로 치지 않는다 | 장면마다 7.10.1 "주 단서" |
| K8 | **이름을 적으면 그려 넣음** (7.3 끝, 역 1차 전철, 신사 1차 도리이) | 장면 그림의 대상(7.10.1 "넣지 않는 것")은 이름을 쓰지 않는다. 장소 낱말이 대상을 부를 위험은 7.10.4에 적고 7.10.6에서 그 낱말을 뺀다 | – |
| K9 | (새) **실제 상표를 닮음** | 간판 띠, 천막 가장자리, 캐노피 가장자리, 통·상자는 **한 색 단색, 줄무늬 없음, 도형 없음**. 장면별로 피할 색 조합은 7.10.2 | "with nothing on it", "no stripes" |

**KATA_GUARD** (모든 가타카나 대상 문장의 끝에 그대로 붙인다. 7.9.3의 선 대책 문장에 격자·라벨·버튼을 더했다):

```
Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

#### 7.10.1 무엇을 그리나

| 순서 | id | 장면 (`scene.name`) | 풍경 | 주 단서 (B11, 오른쪽 1/3) | 보조 (왼쪽, 낮게) | 넣지 않는 것 | 주된 색 |
|---|---|---|---|---|---|---|---|
| 9 | `cafe` | 카페 | 동네 카페의 바깥 자리(테라스) | 큰 둥근 파라솔 하나 + 그 아래 작은 둥근 탁자와 의자 둘 | 낮은 가게 앞면(넓은 유리창 하나), 비어 있는 입간판 | **잔·받침·컵**(장면 그림), 코코아·토마토(스티커), 케이크·음식, 탁자 위 물건 | 크림(파라솔), 나무색, 하늘색 유리, 옅은 회색 땅 |
| 10 | `restaurant` | 식당 | 조용한 뒷골목의 나무 포장마차(야타이)를 옆에서 | 바퀴 둘 달린 나무 수레 + 작은 지붕 + 짧은 노렌 세 폭 + 큰 냄비와 김 | 창 없는 낮은 벽과 나무 벤치 | **카레라이스·접시·밥**(장면 그림), 그릇 안의 면(스티커 ラーメン), 초롱(이자카야 바탕과 겹침), 글자 있는 노렌 | 나무색, 중간 남색(노렌), 옅은 회색(냄비·지붕), 흰 김 |
| 11 | `drinks` | 술집 음료 | 서서 마시는 작은 술집의 뒷문 앞 | 은색 맥주 통(케그) 세 개를 쌓은 더미 | 나무 술통 하나를 세워 만든 작은 선술 탁자 | **맥주잔·잔**(장면 그림), 병·와인잔·레몬(스티커 ワイン·レモンサワー), 초롱·노렌(이자카야 바탕), 상자 더미(드럭스토어와 겹침) | 옅은 회색(통), 나무색, 크림 벽 |
| 12 | `konbini` | 편의점 | 길모퉁이의 상표 없는 편의점 | 넓은 유리 앞면의 낮은 상자 건물 + 간판 띠 + 오른쪽 끝 기둥 간판 | 키 큰 자동판매기 하나 | **컵라면·젓가락**(장면 그림), 치킨·샌드위치(스티커), 상품이 보이는 진열창, 주차선, 자동차 | 크림 벽, 따뜻한 노랑(간판 띠 한 색), 하늘색 유리, 옅은 회색 |
| 13 | `drugstore` | 드럭스토어 | 상점가의 상표 없는 드럭스토어 앞 | 가게 앞 계단식 나무 진열대 위 파스텔 상자 더미(키 큼) | 장바구니 더미, 비어 있는 입간판 | **흰 약병·남색 뚜껑**(장면 그림), 마스크·펌프 병(스티커 マスク·シャンプー), 가격표, 노랑 간판 | 옅은 분홍, 하늘색, 크림, 나무색 |
| 14 | `hotel` | 호텔 | 작은 도시 호텔의 로비 안 (실내, 1.1 예외) | 황동 짐수레(위가 아치) + 수레 위 여행가방 둘 | 낮은 프런트 데스크와 그 위 작은 둥근 호출 벨 | **열쇠·열쇠패**(장면 그림), 수건·침대(스티커), 시계(숫자), 액자, 선반, 창 | 따뜻한 노랑(수레), 주황빨강·하늘색(가방), 나무색, 옅은 회색 바닥 |
| 15 | `rentacar` | 렌터카·주유 | 길가의 상표 없는 셀프 주유소 | 넓은 평지붕 캐노피 + 그 아래 키 큰 주유기 둘 | 주차장 차단기(기계 상자 + 흰 막대), 작은 원뿔 셋 | **자동차·탈것**(장면 그림), 타이어 더미(스티커 タイヤ), 가격 기둥 간판(숫자), 차선, 색 띠 캐노피 | 크림·옅은 회색(캐노피·주유기), 하늘색 화면, 주황빨강 조금(원뿔) |
| 16 | `airport` | 공항 | 작은 공항을 바깥에서 | 관제탑 하나(가는 기둥 + 훨씬 넓은 유리 관제실) | 둥근 지붕의 낮은 터미널, 작은 바람자루 | **비행기**(장면 그림), 버스·여권(스티커 バス·パスポート), 여행가방(호텔 바탕과 겹침), 활주로 원근, 안내판 | 크림(탑), 하늘색 유리, 옅은 회색, 주황빨강 조금(바람자루) |

- 이웃 장면끼리 가장 크게 보이는 것의 모양을 다르게 했다: 둥근 우산(9), 바퀴 수레와 지붕(10), 둥근 통 더미(11), 유리 상자와 기둥 간판(12), 상자 피라미드(13), 아치 수레와 가방(14), 평지붕 캐노피(15), 높은 탑(16).
- 히라가나 풍경과 헷갈릴 짝은 검사에서 따로 본다: 공항 관제탑 ↔ 스시집 등대, 주유소 캐노피 ↔ 역 승강장 지붕, 포장마차 노렌 ↔ 돈카츠집 노렌. 7.10.4의 "아니오가 되는 말"에 넣었다.
- 호텔은 바깥(여러 층 건물 앞면)을 그리면 창이 격자로 늘어나 료칸과 같은 이유(K1·K2)로 떨어질 가능성이 커서 로비 안으로 했다. 1.1의 "바깥 모습으로 그 장소를 알아보기 어려운 장면은 가게 실내를 그려도 된다"(2026-11-27 사용자 결정) 안이다.

#### 7.10.2 자리, 크기, 상표

원본 1280×640 기준. 괄호는 402×201pt 띠에서의 값(× 0.314). 왜 이 자리인지는 7.9.2의 "지도 요소에 가리지 않는 자리" 표와 같다.

| 요소 | 자리 | 크기 | 비고 |
|---|---|---|---|
| 주 단서 | 오른쪽 1/3, x 853~1260 (268~396pt) | 폭 ≥ 200px (63pt), 꼭대기 y 140~200px (44~63pt). 공항 탑만 꼭대기 y ≥ 90px(N2 80px 아래) | 땅 띠 위에 바로 선다. 알아보게 하는 부분(파라솔 지붕, 수레 지붕·노렌, 통 더미 윗단, 간판 띠·기둥 간판, 상자 더미 윗단, 수레 아치·가방, 캐노피·주유기 윗부분, 관제실)이 y 416px(131pt)보다 위 |
| 보조 | 왼쪽 1/3, x 20~420 | 꼭대기 y ≥ 230px (72pt) | 왼쪽 위(x < 300, y < 230)는 장면 띠 그림 72pt와 받침이 지나가는 자리라 비운다. 편의점 자판기만 y 230 언저리까지 |
| 가운데 1/3 | x 427~853 | 땅 띠와 작은 것 하나까지 | N3 ≤ 0.85. 공항은 터미널 지붕 끝이 조금 들어와도 된다(낮게) |
| 땅 띠 | 그림 폭 전체 | 아래 끝까지 | 바탕과 다른 색, 무늬 없음(K5). 아래 30%는 도구가 씻긴다 |

**상표 (B12, 새 눈 검사)**: 이름을 가리고 본 사람이 **특정 체인·회사**를 떠올리면 탈락. 간판 띠·천막·캐노피 가장자리·통·상자에 두 색 이상의 줄무늬, 둥근 엠블럼, 로고 같은 도형이 있으면 탈락. 장면별로 피할 모양:

| id | 닮으면 안 되는 예 | 그래서 정한 색 |
|---|---|---|
| `konbini` | 흰 바탕에 세 색 줄무늬(세븐일레븐), 흰 바탕에 파랑·초록 줄무늬(패밀리마트), 파란 간판(로손) | 간판 띠는 **warm yellow 한 색**, 띠 위아래에 다른 색 줄 없음. 건물 면에 파랑·남색 없음(유리의 옅은 하늘색만) |
| `drugstore` | 노란 간판에 진한 글자색(마쓰모토키요시), 노랑·빨강 큰 POP | 간판 띠 **pale pink 한 색**. warm yellow를 쓰지 않는다 |
| `rentacar` | 주황빨강 캐노피 띠(ENEOS), 노랑·빨강 조개 모양(Shell), 노랑·검정(Times 주차장), 렌터카 회사 색 띠 | 캐노피 가장자리와 주유기는 **off-white·pale gray**만. 차단기 막대도 off-white 한 색(노랑·검정 줄 없음). 원뿔만 작게 soft orange red |
| `airport` | 항공사 도장(비행기를 넣지 않으므로 생기지 않음), 공항 회사 표지 | 탑·터미널 모두 무지 |
| `cafe` | 초록 둥근 엠블럼(스타벅스) | 초록은 팔레트에서 이미 금지. 파라솔 **pale cream 한 색**, 줄무늬 없음 |
| `drinks` | 맥주 회사의 별·동물·글자가 찍힌 통 | 통은 무지 은색(pale gray), 술통은 무지 나무색 |
| `restaurant`, `hotel` | (닮을 체인 모양이 없다) | 노렌·가방에 무늬 없음 |

#### 7.10.3 대상 문장 (`SUBJECTS[id]`)

각 문장은 KATA_GUARD까지 붙인 **완성 문장**이다. developer는 이 블록을 글자 하나 다르지 않게 `tools/make_backdrop_art.py`의 `SUBJECTS`에 넣는다(공통 끝 문장을 상수로 빼서 이어 붙여도 되지만, `prompt {id}` 출력은 이 블록과 같아야 한다). 주석: "가타카나 1차(2026-12-05, 시드 301~304), home-backdrop.md 7.10".

`cafe`:

```
A small neighborhood cafe terrace seen straight from the front. On the right, one big round parasol in plain pale cream stands tall on a single thin warm wood brown pole; its top is about one quarter of the way down from the top of the image. Under the parasol stand one small round warm wood brown table with nothing on it and two simple warm wood brown chairs with solid backs. On the left, a low narrow one-story cafe front with a plain off-white wall, a flat pale gray roof and one wide plain flat pale sky blue glass window with nothing visible inside; in front of the window stands one small plain pale cream A-frame board with nothing on it. In the middle there is only the empty ground. The ground strip is plain pale gray paving. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

`restaurant`:

```
A small wooden Japanese street food stall cart, a yatai, standing in a quiet back street, seen straight from the side. On the right, the stall cart: a long warm wood brown cart box on two big solid warm wood brown wheels with no spokes, a small plain pale gray roof held up by two thin wooden posts, its top about one quarter of the way down from the top of the image, and a short plain medium indigo blue noren curtain of three panels hanging from the front edge of the roof. On the cart sits one big plain pale gray cooking pot with three soft wavy pale off-white steam wisps rising from it. Two low round warm wood brown stools stand beside the cart. On the left, the side of a low one-story building with a plain off-white wall and no windows, and one short plain warm wood brown bench in front of it. In the middle there is only the empty street. The ground strip is plain pale gray paving. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

`drinks`:

```
The back door of a small standing bar on a quiet lane, in daytime colors. On the right, a tall stack of three short, wide, plain pale gray metal kegs with rounded top edges, two raised rings around each keg and one small round fitting in the middle of each top: two kegs side by side at the bottom and one keg on top of them; the top of the stack is about one quarter of the way down from the top of the image. On the left, a plain off-white back wall of the bar with one plain warm wood brown door at its far left edge, and in front of the wall one big upright warm wood brown wooden barrel with two pale gray hoops, used as a small standing table, with nothing on it. In the middle there is only the empty lane. The ground strip is plain pale gray stone paving. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

`konbini`:

```
A small unbranded Japanese convenience store on a quiet street corner, seen straight from the front. On the right third of the image, the store: a low wide one-story box building with a flat roof and a plain off-white wall; along the top of the front runs one plain warm yellow sign band with nothing on it, and below it one long continuous plain flat pale sky blue glass front with nothing visible inside, with a plain glass sliding door at its far left end. At the right edge of the image, one tall thin pale gray pole holds a plain square off-white sign box with nothing on it; the top of the sign box is about one quarter of the way down from the top of the image. On the left, one tall plain off-white vending machine with one plain pale sky blue front panel, a little shorter than the store. In the middle there is only an empty stretch of paved lot. The ground strip is plain pale gray asphalt with no lines. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

`drugstore`:

```
The front of a small unbranded Japanese drugstore on a shopping street, seen straight from the front. On the right third of the image, a low one-story shop front with a plain off-white wall, one plain pale pink sign band with nothing on it along the top, and one long continuous plain flat pale sky blue glass front with nothing visible inside. In front of the shop, a tall tidy display stands on a low stepped warm wood brown stand: neat stacked piles of plain small boxes in pale pink, pale sky blue and pale cream, and a few small round plain pale cream jars with pale pink lids, all with nothing printed on them; the top of the display is about one quarter of the way down from the top of the image. On the left, a short stack of plain pale sky blue shopping baskets with solid sides and one small plain pale cream A-frame board with nothing on it. In the middle there is only the empty pavement. The ground strip is plain pale gray paving. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

`hotel`:

```
Inside the lobby of a small city hotel, seen straight from the front. On the right, one tall brass luggage trolley: a flat warm wood brown base on four small solid wheels, two thin warm yellow side poles joined at the top by one high round warm yellow arch, its top about one quarter of the way down from the top of the image. On the base stand two plain hard suitcases, one on top of the other, one soft orange red and one pale sky blue, with smooth plain faces, one small handle each, no latches and no stickers. On the left, a long low plain warm wood brown front desk with a flat top, and on the desk one small round pale gray service bell. Behind everything there is only a plain wall with nothing on it: no shelves, no clock, no pictures, no windows. In the middle there is only the empty floor. The ground strip is a plain pale gray stone floor. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

(로비 뒤 벽은 하늘이 아니라 벽이지만 "plain wall"만 쓰고 색을 주지 않았다. LAYOUT의 "everything that is not scenery is one flat solid pale sand beige color"가 벽을 바탕색으로 칠하게 해 바탕 지우기가 벽을 지운다. 벽이 다른 색으로 나오면 N1·B8로 걸리므로 그때는 7.10.6.)

`rentacar`:

```
A small unbranded self-service fuel station by a quiet road, seen straight from the side. On the right, one wide flat canopy roof on two thin pale gray posts, its top about one quarter of the way down from the top of the image, with a plain off-white canopy edge with nothing on it. Under the canopy stand two fuel pumps, each a tall plain pale cream box with one plain pale sky blue panel at the top and one pale gray hose hanging in a loop on its side. On the left, a parking lot gate: one short plain pale gray machine box with one long plain off-white barrier arm, and three small soft orange red traffic cones in a row. In the middle there is only the empty paved ground. The ground strip is plain pale gray asphalt with no lines. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

`airport`:

```
A small airport seen from outside, straight from the front at eye level. On the right, one tall airport control tower: a slim plain off-white round column, and on top of it a cab much wider than the column, with one continuous band of plain flat pale sky blue glass that leans outward, a flat pale gray roof and one short thin antenna; the top of the antenna is about one sixth of the way down from the top of the image. On the left, a long low terminal building with a gently curved pale gray roof and one long continuous plain flat pale sky blue glass front with nothing visible inside; its low end reaches a little into the middle. In the middle, only one small windsock on a thin pale gray pole: a plain soft orange red cone of cloth. The ground strip is plain pale gray tarmac with no lines. Large simple shapes with few small details. Very few lines: no dots, no texture, no stripes, no grids, no window bars, no tile lines, no shelves, no labels, no rows of buttons. No black, dark brown or dark gray filled areas; the only dark color is the thin outline. The outline stays equally thin around big shapes. All lines are thin.
```

쓰지 않은 말 (K8, 이름을 적으면 그려 넣는다):

| id | 쓰지 않은 말 | 대신 |
|---|---|---|
| `cafe` | coffee, cup, mug, saucer, cake, menu | 탁자에 "with nothing on it" |
| `restaurant` | ramen, curry, rice, bowl, plate, noodles, lantern | "street food stall cart, a yatai", "cooking pot" |
| `drinks` | beer, glass, mug, bottle, wine, lemon, lantern, noren | "kegs", "barrel used as a small standing table" |
| `konbini` | instant noodles, cup, chopsticks, products, car, parking lines | "convenience store"는 장소를 알리려고 썼다(7.10.6에서 뺄 수 있음) |
| `drugstore` | medicine, pill, bottle, mask, shampoo, cosmetics, price | "boxes", "jars with pale pink lids" |
| `hotel` | key, room key, bed, towel, room | "luggage trolley", "service bell" |
| `rentacar` | car, vehicle, rental car, tire, price sign, gas station brand | "self-service fuel station", "fuel pumps" |
| `airport` | airplane, plane, jet, runway, bus, passport, suitcase, departure board | "control tower", "terminal building", "windsock" |

#### 7.10.4 판정 (7.4 + B12 + 장면별 B11 체크)

순서: (1) `check`로 N1~N6(기준 그대로, N4 6%) → (2) 눈 검사 B1~B10, **B12** → (3) B11: 후보마다 `build`와 같은 처리 뒤 기본 색 라이트 o 0.27로 합성한 402×201pt 그림을 이름을 가리고 3초 보고 아래 표의 네 칸을 모두 본다. 하나라도 "아니오"면 탈락 → (4) 여럿 통과하면 B11 첫인상이 가장 빠른 것 → 단서가 더 큰 것 → 7.4 순서(B4, N3, N8).

| id | 첫인상 통과 (떠오르는 말) | 아니오가 되는 말 (오독) | B3 얼굴로 특히 볼 곳 | B4 장면 그림과 구별 |
|---|---|---|---|---|
| `cafe` | 카페, 커피집, 카페 테라스 | 해변·수영장, 아이스크림 가게, 노점 | 의자 등받이 두 개 + 탁자 | 탁자·창가에 잔·받침이 없다 |
| `restaurant` | 포장마차, 라멘집, 일본 노점 식당 | 이자카야 골목, 마차, 장난감 수레, 돈카츠집 바탕과 같은 그림 | 바퀴 두 개 + 노렌 사이 틈 | 카레 접시·밥이 없다. 냄비 안에 음식이 보이지 않는다 |
| `drinks` | 술집, 생맥주(가게), 선술집 | 드럼통·가스통, 공장·창고, 주유소 | 통 꼭대기 둥근 꼭지 둘이 나란히 보이는 곳 | 맥주잔·잔·병이 없다 |
| `konbini` | 편의점 | 주유소, 슈퍼, 아무 가게, **특정 체인 이름**(B12) | 자판기 판 + 유리문 | 컵라면·젓가락이 없다. 유리 안 진열이 없다 |
| `drugstore` | 드럭스토어, 화장품 가게, 약국 | 편의점, 슈퍼, 선물·장난감 가게, **마쓰키요**(B12) | 단지 뚜껑 둘이 나란히 놓인 곳 | 흰 병에 남색 뚜껑이 없다 |
| `hotel` | 호텔(로비) | 공항, 역, 사무실, 새장(아치) | 가방 앞면, 호출 벨 | 열쇠·열쇠패가 없다 |
| `rentacar` | 주유소 | 역 승강장(역 바탕), 버스 정류장, 주차장만, 휴게소 | 주유기 화면 + 호스 걸이 | 자동차·탈것이 없다 |
| `airport` | 공항, 관제탑 | **등대**(스시집 바탕), 항구, 역, 전망대 | 관제실 유리 띠가 두 칸으로 나뉜 곳 | 비행기가 없다(작게라도) |

- 단서 크기·자리는 7.10.2 표로 잰다(폭 ≥ 200px, 꼭대기 y 140~200px, 알아보게 하는 부분이 y 416px 위, x ≥ 853). 5차 T7~T9와 같은 뜻이다.
- B9(세트): 고른 히라가나 7장 옆에 놓아 선 굵기·밝기가 같은 계열인지 본다. 가타카나 풍경이 건물 앞면 위주라 히라가나 풍경(자연 위주)보다 진하면 탈락이다(N8 표준편차가 히라가나 7장의 범위 0.070~0.097를 크게 넘으면 경계로 적는다).
- 판정은 `docs/design/backdrop-art/verdicts.json`에 장면 id 아래 시드별로(`{"eye", "fails", "picked"}`) 적는다. B11 탈락은 위 표의 열 이름으로(예: "B11 탈락: 첫인상 '드럼통'").

#### 7.10.5 준비, 명령, 장수

**준비 (developer, 생성 전)**:

1. 7.0의 환경 확인(ComfyUI 응답, 모델 파일 셋). 하나라도 없으면 생성하지 않고 이 절을 `docs/schedule.md` 보류 작업에 올린다.
2. `tools/make_backdrop_art.py`의 `SUBJECTS`에 7.10.3의 8문장을 더한다.
3. `KanaTrip/Resources/backdrops.json`의 `backdrops` 끝(료칸 다음)에 6.1의 가타카나 8항목을 `opacity` 0으로 더한다. 순서가 K 칸 순서다. 0인 항목은 앱이 칸을 만들지 않으므로(6.1) 그림이 들어오기 전에 더해도 화면은 바뀌지 않는다.

**생성** (저장소 루트. 한 번에 하나씩, 백그라운드로):

```bash
for id in cafe restaurant drinks konbini drugstore hotel rentacar airport; do
  .venv/bin/python tools/make_backdrop_art.py generate "$id" --seed 301 --count 4
done
```

결과는 `docs/design/backdrop-art/source/candidates/backdrop-{id}_{301~304}.png`와 `.json`. `--steps 8 --shift 3.0`(기본값)은 바꾸지 않는다. 다시 뽑기는 `--seed 305 --count 4`.

**검사와 시트** (장면마다):

```bash
.venv/bin/python tools/make_backdrop_art.py check \
  docs/design/backdrop-art/source/candidates/backdrop-cafe_30{1,2,3,4}.png \
  --sheet docs/review/backdrop-candidates-cafe.png --scene cafe \
  --verdict docs/design/backdrop-art/verdicts.json
```

**넣기**: 고른 후보를 `source/backdrop-{id}.png`·`.json`으로 복사 → `build` → `verify --markdown`(결과를 구현 메모에 붙임). 히라가나 7장 에셋은 바이트까지 그대로여야 한다(`build`가 같은 파일을 냄).

**확인 화면**: 장면마다 `docs/review/backdrop-{id}-light.png`·`-dark.png`(iPhone 17 Pro, 기본 색, `-backdropDebug {id}`, 장면 띠가 풍경 띠 안에 오는 A-1 상태). K 스킨 탭 `docs/review/backdrop-skin-tab-16.png`(4.1, 맨 아래까지 스크롤한 것 한 장 더). PM이 고른 8장의 홈 합성본을 **장면 이름 없이** 한 시트로 이슈에 올려 "각각 어떤 곳으로 보이는지" 사용자에게 먼저 묻는다(7.4 끝과 같음).

| 그림 | 생성 | 시간 (기준 Mac, 한 장 3.5~5분) |
|---|---|---|
| 8장면 × 후보 4 | 32 | 약 1.9~2.7시간 |
| 다시 뽑기 (예상 3~4장면: 호텔·편의점·드럭스토어·공항이 위험이 크다) | 12~16 | 약 0.7~1.3시간 |
| 검사, 시트, 넣기, 스크린샷 | | 약 1~1.5시간 |
| 합계 | 44~48 | **약 3.6~5.5시간** |

#### 7.10.6 안 될 때

7.6의 규칙(4장 중 3장 이상 같은 이유 → 문장 탓, STYLE·PALETTE·LAYOUT은 두고 대상 문장만 고쳐 305~308, 같은 이유로 두 번 실패하면 PM)을 그대로 쓴다. 장면별로 먼저 고칠 곳:

| id | 걸리기 쉬운 것 | 고칠 곳 (다시 뽑기 1회째) |
|---|---|---|
| `cafe` | B11 "해변 파라솔" | 파라솔을 "a big round cafe parasol"로, 왼쪽 가게 앞면을 조금 넓혀 "the cafe's own terrace"로 잇는다. 탁자에 잔이 나오면(B4) "cafe" 낱말을 앞 문장에서 한 번만 남긴다 |
| `restaurant` | 초롱이 나옴(이자카야와 겹침), 노렌에 글자(B2) | 노렌을 빼고 지붕 끝을 "a short plain medium indigo blue cloth valance"로. 그래도 글자가 나오면 "yatai" 낱말을 빼고 모양만 남긴다 |
| `drinks` | B11 "드럼통·가스통" | 통을 "beer kegs"로 바꾸고(잔이 나오면 B4로 다시 확인), 술통 탁자를 오른쪽 통 더미 옆으로 옮겨 단서를 한데 모은다 |
| `konbini` | 체인 줄무늬(B12), 유리 안 진열(N4) | "convenience store"를 빼고 "a small twenty-four-hour corner shop"으로. 유리는 그대로 "nothing visible inside" |
| `drugstore` | 편의점과 같아 보임(B11), 상자 칸막이 선(N4) | 상자 더미를 더 크고 더 적게("five big plain boxes"), 왼쪽 장바구니를 빼고 가게 앞면을 낮게 |
| `hotel` | 벽이 다른 색으로 남아 N1·B8, 아치가 새장으로 읽힘 | 벽 문장을 빼고("Behind everything …" 삭제) LAYOUT의 바탕에 맡긴다. 아치를 "a tall brass hotel luggage cart"로 |
| `rentacar` | 자동차가 나옴(B4), 가격 숫자(B2) | "fuel station"을 "a wide flat canopy roof over two tall fuel pumps"로만. 그래도 자동차가 나오면 PM에게(B4 완화는 기준 변경) |
| `airport` | 비행기가 나옴(B4), 등대로 읽힘(B11) | "airport"를 빼고 "a tall control tower beside a low terminal building"으로. 등대로 읽히면 관제실을 "about three times as wide as the column"으로 |

- 두 번째 실패의 다음 안은 돈카츠집 6차처럼 **밑그림 방식**(`generate --init-image … --denoise 0.7`)이다. 자리·크기·높이를 문장으로 못 맞출 때 밑그림으로 첫 번에 맞춘 선례가 있다(구현 메모 "돈카츠집 6차 결과"). 다만 밑그림(사진이나 도형 스케치)을 무엇으로 할지는 designer·PM이 정하고, 사진을 쓰면 사용자가 고른다(6차와 같음). 이 절에서는 정하지 않는다.
- 상표 검사(B12)에 걸린 후보는 다른 검사를 모두 통과해도 쓰지 않는다. 판정이 갈리면(한 사람은 체인을 떠올리고 다른 사람은 아님) PM에게 올린다.

## 8. 다른 문서와의 관계

| 문서 | 이 문서가 바꾸는 것 | 처리 |
|---|---|---|
| app-skin.md | B 절을 "안 3 채택"으로, K 스킨 탭에 두 섹션 | 함께 고쳤다 |
| home-map.md | 옛 "장면 바탕 띠"(2단계)를 이 문서가 대신함 | 반영함(2026-12-02, home-map.md 6.2가 이 문서를 가리키고 옛 띠 계획은 지움) |
| reward-flow.md | 6.2의 열린 아이템 줄에 홈 바탕 묶음(5.2) | 고치지 않았다(다음 reward-flow 작업 때) |
| visual-rules.md | 머리말 "그림은 …만 쓴다"에 홈 바탕 그림 | 고치지 않았다 |
| `docs/content/reward-system.md` | 3.2(C2에 드러나는 것), 7번(`backdrop` 필드) | planner (D1~D3 결정 뒤, PM 경유) |
| `PLAN.md` 3번 "기리 꾸미기", 8번 배경 항목 | | PM |

## 9. 규모

| 일 | 담당 | 추정 |
|---|---|---|
| 풍경 8장 생성·선별 | designer | 약 3~4시간 (7.7) |
| `make_backdrop_art.py` (check, build, verify, 시트) | developer | 0.5일 |
| 저장·모델·`backdrops.json` | developer | 0.25일 |
| 홈 층(풍경 띠, 씻김, 섞기 확인) | developer | 0.5일 |
| 테 6종(칸, 말풍선, 띠 그림 받침, 글자, 점, 표지) | developer | 0.5일 |
| K 두 섹션, 칸, 문구, VoiceOver | developer | 0.5일 |
| C2 묶음 | developer | 0.25일 |
| 스크린샷 6.6 | developer | 0.25일 |
| 합계 | | 그림 약 0.5일 + 코드 **약 2.5~2.75일** |

색 전부 열기(app-skin.md 개정 2)는 따로 약 0.5일이다.

## 10. 실기기에서 확인할 것

| 값 | 확인할 것 |
|---|---|
| 라이트 최저 휘도 0.55, 불투명도 0.25~0.40 | 풍경이 "보상"으로 보일 만큼 보이는지, 다시 "난잡"해지지 않는지. 햇빛 아래에서 사라지지 않는지 |
| 다크 최고 휘도 0.06 | 어두운 곳에서 보이기는 하는지, 눈부시지 않은지 |
| 바탕색 테 2pt | 테가 흰 테두리처럼 튀지 않고 "비켜 난 자리"로 보이는지 |
| 고정된 풍경 띠 | 스크롤할 때 칸이 풍경 위로 지나가는 것이 어지럽지 않은지 |
| 썸네일 100×50 | 375pt에서 무슨 풍경인지 알아보이는지 |
| 풍경과 장면 띠 그림 | 같은 화면에 있을 때 띠 그림이 먼저 보이는지, 다른 장면 풍경이 "지금 어디"를 흐리지 않는지 |

## 구현 메모 (2026-11-22, developer)

문서에 없어 정한 것과 문서와 다르게 나온 것. 기획 결정은 바꾸지 않았다.

**결정 전 기본값이 있는 곳** (답이 오면 이 값만 고친다)

| 결정 | 지금 값 | 바꾸는 곳 |
|---|---|---|
| D1 풍경 얻는 법 | 가(장면 완료로 열림) | `KanaTrip/Resources/backdrops.json`의 `"unlock": "sceneComplete"` → `"all"`이면 처음부터 모두 열림. 그때 C2 알림은 자동으로 사라진다(`BackdropCatalog.newlyUnlocked`) |
| D2 자동으로 바꿀지 | 가(바꾸지 않음) | 코드에 갈래가 없다(열려도 `rewards.backdrop`을 건드리지 않음) |
| D3 C2 알림 | 가(묶음 추가) | `KanaTrip/Session/CompletionViews.swift` `SceneDoneView`의 `backdrop` |
| Q1 색 아이템 4개 | 가(팔지 않음, 목록에서 뺌) | `KanaTrip/Skin/SkinModel.swift` `SkinPolicy.sellsColorItems = false`. `RewardCatalog.retiredSlots`가 열림·살 수 있음·C2·16장면 지급·K 격자에서 뺀다. `owned`는 지우지 않는다 |

**구현에서 정한 것**

- 열림 판단은 `paid`의 `scene/{장면 id}`로 했다(3번 표의 `"{X}-quiz"` 대신). 장면의 세션을 모두 끝낸 첫 저장에서 들어가는 키라 같은 때 생기고, 진도 초기화에도 남는다.
- 홈의 풍경은 `MapView`의 `.background`에 둔다(`MapBackdropLayer`). 풍경이 없거나 대비 증가면 이전과 같은 `MapPalette.groundLayer` 한 장을 그리고 테도 그리지 않는다. 이전 빌드와 픽셀을 직접 비교하지는 않았다(코드 경로가 같다).
- 식 맞추기(2.3): 시뮬레이터(iPhone 17, 기본 색)에서 풍경 픽셀과 도구의 식을 비교해 라이트·다크 모두 채널 차이 중앙값 0~1/255, 90백분위 1/255였다. 합성은 sRGB 부호화 값에서 일어난다. 이때 뷰포트 위 끝은 402×874에서 y = 116pt였다(2.2 표의 106pt는 추정값).
- 글자 테(2.4)는 같은 글자를 바탕색으로 칠한 사본(`ground.mask(content)`)을 8방향으로 밀어 깔았다(`MapHalo`, 대각은 ±0.7 × 2pt).
- DEBUG 인자: `-backdropDebug <id>`(저장·열림 무시, `-mapDebugCompleted`와 쓰면 저장 상태에도 씀), `-backdropUnlockAll`(열림 규칙만 "모두 열림"), `-debugSceneDone <장면 id>`(그 장면을 방금 끝낸 C2).
- 스킨 탭: 홈 바탕 그림이 하나도 없으면 두 섹션 머리를 숨기고 색 견본 줄만 둔다(app-skin.md 5.2).

**검사 도구(`tools/make_backdrop_art.py`)에서 정한 것**

- 바탕 지우기: `remove_bg()`(허용차 40)에 바탕색을 직접 준다. 위 변 세 줄의 중앙값이다. 네 변 중앙값은 땅 띠가 아래 변을 다 차지하면 땅 색이 되어 하늘 대신 땅을 지웠다(돈카츠집 302). `remove_bg.py`에는 기본값 그대로인 `bg` 인자만 더했다.
- N4는 **전체 픽셀에 대한 비율**로 셌다(N1과 같은 분모). 불투명 픽셀 대비 값도 함께 적는다. 불투명 대비로 세면 선 굵기 약 6px인 그림도 10% 안팎이라 기준 6%를 넘는다.
- N5는 진한 픽셀(휘도 0.05 미만, N4의 외곽선)을 빼고 센다. 모델이 그린 진갈색 선이 `(35, 4, 6)`처럼 색상 350° 언저리로 나와 외곽선만으로 분홍빨강 5%가 나왔다(스시집 301).
- N6은 알파 128 미만 영역 가운데 가장자리에 닿지 않는 20픽셀 이상 덩어리 수다.
- V4 예외: **청록 다크**(`#0E2224`, 색상 186°) 위에 스크린으로 올리브·하늘색이 더해지면 색상이 125°~160° 안으로 들어온다(역 9.1%, 이자카야 2.5%, 온천 1.4%). 휘도 0.045 이하의 아주 어두운 청록이라 판정 초록과 헷갈릴 밝기는 아니라고 보고 `V4_EXCEPTIONS`에 명시해 표에 따로 적었다. **designer 확인 필요.**
- 생성: `gen_image.py`는 기본 1800초 기다림이 지나면 실패로 끝난다. 큐를 함께 쓰는 동안 한 장에 13~28분 걸려 돈카츠집 304가 한 번 걸렸고, ComfyUI 기록(`/history`)에서 그림을 받아 같은 이름으로 두었다.

**고른 그림과 결과** (후보 44장 = 8장면 × 4 + 다시 뽑기 3장면 × 4. 판정은 `docs/design/backdrop-art/verdicts.json`, 시트는 `docs/review/backdrop-candidates-*.png`)

| 장면 | 고름 | 라이트 / 다크 o | N8 표준편차 / 다크 최대 | 비고 |
|---|---|---|---|---|
| 스시집 | 302 | 0.28 / 0.13 | 0.070 / 0.038 | 301은 배 창이 눈처럼 보임(B3), 303 지붕 무늬가 글자처럼(B2), 304 땅이 지워짐 |
| 돈카츠집 | **322** (6차, 2026-11-30 PM 예외 T5, 사용자 확인 대기) | 0.27 / 0.17 | – | 309는 2026-11-25 사용자 반려로 뺌. 1차 301~304, 2차 305~308은 모두 선이 굵다(N4 6.3~9.1%). 3차 309만 통과(N4 5.3%)해 넣었으나 "전혀 돈카츠집 같지 않음"(B11)으로 반려. 4차 313~316도 통과 없음(아래 "돈카츠집 4차 결과"). 5차 317~320도 통과 없음(아래 "돈카츠집 5차 결과") |
| 소바·우동집 | 301 | 0.27 / 0.14 | 0.093 / 0.039 | 302~304는 언덕이 가로로 다 차서 N3 탈락 |
| 역 | 306 (2차) | 0.27 / 0.13 | 0.073 / 0.037 | 1차 4장 모두 전철(B4)과 가운데 승강장(N3). 2차 문장: "railway"를 빼고 "In the middle, only a short low platform roof …, small and far away", 끝에 "All lines are thin." 306은 육교가 없다 |
| 신사·축제 | 305 (2차) | 0.26 / 0.13 | 0.097 / 0.038 | 1차 4장 모두 도리이(B4). 2차 문장: "festival day" 빼고 "only the low roof of a small wooden shrine hall … solid wooden walls, small and far away". 풍경이 그림 양끝까지 닿지 않는다 |
| 이자카야 | 304 | 0.27 / 0.13 | 0.086 / 0.037 | 건물이 가운데로 작아져 깊이감이 조금 있다(B6 경계, 통과로 봄) |
| 온천 | 303 | 0.28 / 0.13 | 0.084 / 0.037 | N3 0.84로 기준에 가깝다 |
| 료칸 | **없음** | – | – | 1차 301~304: 4장 모두 선 굵기(B7)·초록 덤불(N5), 3장은 창-문-창 얼굴(B3). 2차 305~308(2026-11-23): 초록과 얼굴은 대체로 피했으나 3장이 다시 선 굵기(N4 6.3~8.4%), 308은 땅 띠 없음(N1 76%). 같은 이유로 두 번 실패(7.6) |

`make_backdrop_art.py verify --markdown` (2026-11-22):

| 풍경 | 불투명도 라이트/다크 | V1 라이트 0.1%ile (최저) | V2 다크 99.9%ile (최고) | V3 | V4 초록/분홍 (최대) | V5, V6 | 결과 |
|---|---|---|---|---|---|---|---|
| sushi | 0.28 / 0.13 | 0.551 | 0.0445 | 통과 | 0.00% / 0.00% (예외 teal dark 0.14%) | 통과, 통과 | 통과 |
| tonkatsu | 0.27 / 0.18 (309, 2026-11-25 뺌) | 0.551 | 0.0600 | 통과 | 0.00% / 0.00% (예외 teal dark 6.83%) | 통과, 통과 | 통과 → 지금은 그림 없음(칸 없음) |
| soba | 0.27 / 0.14 | 0.557 | 0.0436 | 통과 | 0.00% / 0.00% (예외 teal dark 0.01%) | 통과, 통과 | 통과 |
| station | 0.27 / 0.13 | 0.556 | 0.0430 | 통과 | 0.00% / 0.00% (예외 teal dark 9.08%) | 통과, 통과 | 통과 |
| shrine | 0.26 / 0.13 | 0.557 | 0.0430 | 통과 | 0.00% / 0.00% (예외 teal dark 0.34%) | 통과, 통과 | 통과 |
| izakaya | 0.27 / 0.13 | 0.553 | 0.0428 | 통과 | 0.00% / 0.00% (예외 teal dark 2.47%) | 통과, 통과 | 통과 |
| onsen | 0.28 / 0.13 | 0.554 | 0.0436 | 통과 | 0.00% / 0.00% (예외 teal dark 1.36%) | 통과, 통과 | 통과 |
| ryokan | 그림 없음(칸 없음) |  |  |  |  |  | – |

**화면에서 본 것** (`docs/review/backdrop-home-all.png`, `-all-dark`, `-skins`, `-scroll`, `backdrop-skin-tab.png`, `backdrop-c2.png`)

- 모델은 풍경을 그림 **아래 40~50%**에만 그렸다(위 절반은 빈 베이지). 여기에 아래 30% 알파 줄임이 겹쳐, 홈에서 보이는 풍경은 띠 201pt 가운데 y 약 90~170pt의 가는 띠가 된다. 땅 띠와 물가는 거의 사라진다. 조용하다는 목표에는 맞지만 "넓은 풍경"보다 "얇은 지평선"에 가깝다. 구도 문장(LAYOUT)이나 알파 줄임 범위를 다시 볼지는 designer 판단이 필요하다.
- 라이트: 글자·칸·말풍선은 테 덕분에 풍경 위에서도 그대로 읽힌다. 장면 띠 그림(원래 색, 외곽선)이 풍경(씻긴 판화)보다 먼저 보인다. 띠 그림 받침 4pt는 풍경이 있는 높이에서만 "비켜 난 자리"로 보이고 흰 테두리처럼 튀지는 않는다.
- 다크: 보이기는 하지만 아주 옅다. 스시집은 거의 보이지 않고, 소바·역·온천은 밝은 면(하늘색·흰 면)만 희미하게 떠오른다. 2.7의 "0.06까지 올리기"를 검토할 만하다.
- 색 스킨(주황·파랑): 풍경이 그 색 종이에 찍힌 판화처럼 보인다. 파랑 다크에서 가장 잘 보인다.

**다크 바탕 진하게** (2026-11-23, developer. 이슈 #7 저장소 주인 결정 (2))

| 값 | 전 | 후 |
|---|---|---|
| 다크 상한 `limits.darkMaxLuminance` (2.3, V2) | 0.045 | **0.06** |
| 다크 불투명도 `opacity.dark` (도구가 계산) | 스시 0.13, 소바 0.14, 역·신사·이자카야·온천 0.13 | 스시 0.17, 소바 0.19, 역 0.18, 신사 0.18, 이자카야 0.18, 온천 0.17 |
| 기본 색 다크 99.9백분위 (예: 소바) | 0.037 | 0.052 |
| 5색 중 최고 (V2, 청록이 정함) | 0.0428~0.0445 | 0.0572~0.0599 |

- 고른 값: 2.7이 허용한 끝인 **0.06**. 0.06보다 올리면 풍경의 가장 밝은 곳이 다크 `PathEdge`(기본 0.047, 청록 0.061)보다 밝아져 점선보다 풍경이 먼저 보인다(라이트에서 0.55를 `PathEdge`에 맞춘 것과 같은 위계 기준). 그래서 이 문서 안에서 고를 수 있는 가장 진한 값이다. 더 올리는 것은 designer 결정이다.
- 대비·후광 검사 (2.4): 지도 요소는 모두 면이나 바탕색 테 위에 있어 글자·아이콘 대비는 지금 바탕 위 값 그대로다(바뀌지 않음). 테가 없다고 쳐도 풍경 최고 0.06에서 `Ink` 다크(0.863) 8.3:1, `InkSecondary` 다크(0.402) 4.1:1, 다크 `Outline`(0.188) 2.2:1(2.4 표대로 적용 안 함). `InkSecondary`가 4.5:1을 넘으려면 0.05 이하여야 하므로 **띠 글자의 가독은 글자 테(2px)에 기댄다.** 스티커는 크림 테, 기리는 흰 몸이 떼어 놓는다. 스크린샷(`docs/review/backdrop-dark-after.png`, 소바, 기본 색)에서 띠 글자·가나·자물쇠 칸·점선 점·말풍선이 풍경에 닿는 곳이 없다.
- 화면 픽셀(같은 자리, sRGB 0~255): 언덕 (52, 51, 53) → (58, 60, 63), 밭 (47, 46, 35) → (53, 54, 40). 풍경이 없는 곳은 (31, 23, 20) 그대로. 전·후 스크린샷 `docs/review/backdrop-dark-before.png`, `-after.png`(iPhone 17, `-backdropDebug soba`).
- 라이트는 건드리지 않았다(불투명도·에셋 PNG 그대로, `build`가 같은 파일을 냈다).
- V4 예외(청록 다크의 초록 비율)가 커졌다: 역 12.8%, 이자카야 12.4%, 온천 20.3%, 소바 29.0%, 신사 44.0%, 스시 0.14%. 휘도는 0.06 이하라 여전히 아주 어둡지만 비율이 커졌으므로 **designer 확인 필요**(위 V4 예외 항목과 같은 건).
- 테스트: `BackdropTests`의 다크 기준은 `backdrops.json`의 `limits`를 읽으므로 자동으로 0.06을 쓴다. `BackdropLimits` 기본값과 테스트 픽스처의 0.045도 0.06으로 맞췄다.

**돈카츠집·료칸 다시 그리기** (2026-11-23, developer. 이슈 #7 결정 (1))

- 대상 문장은 `tools/make_backdrop_art.py`의 `SUBJECTS`로 옮겼다(`prompt {id}`가 7.3대로 조립해 출력). 고른 6장의 문장은 `source/backdrop-{id}.json`과 글자 하나 다르지 않게 맞췄다. STYLE·PALETTE·LAYOUT은 그대로다.
- 돈카츠집 3차(시드 309~312): 1·2차 탈락 이유는 2층 가게집의 창·기와 줄 같은 작은 선(N4), 가운데로 빨려 드는 길(B6), 초록 나무(N5). 통과한 이자카야처럼 **낮은 단층 가게, 넓은 무지 벽, 무늬 없는 지붕, 길 대신 땅 띠**, 가운데는 나무 하나만, "Large simple shapes with few small details."를 더했다. 결과: 309 통과(N4 5.3%), 310 땅 띠 지워짐(B8), 311·312 선 굵음(B7). **309를 골랐다.** 약점: 문 손잡이 두 점이 원본 100%에서 눈처럼 보일 수 있다(402pt에서는 보이지 않음), 양끝의 큰 하늘색 원과 땅의 차선 점선은 옛 상점가 고증이 약하다(B10 약함). 시트 `docs/review/backdrop-tonkatsu-r2.png`, 홈 `backdrop-tonkatsu-light.png`·`-dark.png`.
- 료칸 2차(시드 305~308): 1차 탈락 이유는 정면 대칭 앞면의 창-문-창 얼굴(B3), 선 굵음(B7), 생울타리·덤불 초록(N5). **비스듬히 옆에서 본 여관**(넓은 처마, 무지 남색 노렌, 기둥 위 종이 등롱, 툇마루 뒤 같은 미닫이 칸의 줄), 생울타리를 빼고, 가운데는 작은 연못만, "Large simple shapes with few small details.", "All lines are thin."으로 고쳤다. 결과: 초록은 모두 사라졌고(N5 0.0%) 305·307은 얼굴도 피했지만, 305·306·307의 선이 굵고(N4 8.4%, 6.3%, 7.8%) 308은 선은 가늘지만(5.9%) 땅 띠가 없어 지운 비율이 76%이고 정면 대칭이다. 306·308은 다시 정면이 되었다. **통과 없음, 에셋을 넣지 않았다.** 선 굵기로 두 번 실패라 7.6대로 PM에 알린다. 건물이 화면 폭에서 차지하는 몫이 큰 장면은 창살·지붕 줄 같은 작은 선이 많아 N4(전체 픽셀 대비 6%)를 넘기 쉽다. 다음 시도 후보: 7.6의 "about one percent"로 8장 전체를 다시 맞추기(designer 결정), 또는 여관을 더 작게 멀리 두고 정원(연못·소나무)을 크게. 시트 `docs/review/backdrop-ryokan-r2.png`.

**돈카츠집 4차 결과** (2026-11-25, developer. 이슈 #7, 7.8)

- 309를 먼저 뺐다(PM 지시. 7.8.5의 6 "통과가 없으면 309를 빼지 말고"와 다르지만 PM이 "4차 통과가 없어도 309는 빠진 상태"로 정함). 에셋 2개를 지우고 `backdrops.json` opacity 0, 원본과 프롬프트는 `backdrop-art/rejected/backdrop-tonkatsu_309.*`로 옮겨 `build`가 다시 넣지 않게 했다. 풍경은 6장.
- 4장 모두 탈락, **통과 없음**, N4 6~7%로 "PM 판단 필요"에 드는 후보도 없다. 판정 `verdicts.json`, 시트 `docs/review/backdrop-tonkatsu-r4.png`.

| 시드 | 변형 | N1 | N2 | N3 | N4 | 외곽선 폭(중앙값) | 라이트/다크 o | 탈락 |
|---|---|---|---|---|---|---|---|---|
| 313 | A 지붕 간판 | 58% | 3.3% | 0.89 | 10.2% | 약 10px | 0.27 / 0.17 | N2, N3, N4, B11 |
| 314 | A 지붕 간판 | 60% | 0.0% | 0.71 | 9.8% | 약 10px | 0.27 / 0.17 | N4 |
| 315 | B 진열 접시 | 34% | 0.0% | 0.75 | 9.9% | 약 6px | 0.26 / 0.17 | N4, B11 |
| 316 | B 진열 접시 | 60% | 0.0% | 0.44 | 7.6% | 약 8px | 0.26 / 0.17 | N4, B3, B11 |

- 두 변형 모두 같은 이유(N4)로 2장 중 2장 실패(7.8.3). 7.8.1의 예상(5~6%)과 달리 모델은 309에서 뺀 작은 선 대신 가게를 앞이 뚫린 노점 틀(기둥·선반·지붕 세로줄)로 그렸고, A는 외곽선 자체도 309(약 8px)보다 굵었다. 진한 픽셀은 거의 모두 외곽선의 진갈색이다(지붕 면이 아님).
- B11: A(313·314)는 단서가 홈에서 약 120pt, 0.65H 위로 크기·자리는 맞다. 그러나 끝이 둥근 통 모양에 빵가루 점이 있어 "썬 돈카츠"보다 "썬 빵 덩이"로도 읽힌다. B(315·316)는 접시가 0.65H 아래로 내려와 씻김 띠에 걸리고, 홈 크기에서 소시지·핫도그로 보인다.
- 가장 나은 314를 스크린샷용으로만 넣어 찍고 되돌렸다(`docs/review/backdrop-tonkatsu-r4-light.png`, `-dark.png`, iPhone 17, 기본 색). 홈에서는 간판이 띠 오른쪽 위(장면 띠 이름·가나 줄 오른쪽 옆)에 가장 크고 진한 덩어리로 올라와, 다른 풍경보다 눈에 띈다.
- `SUBJECTS["tonkatsu"]`에는 마지막으로 그린 변형 B 문장이 남아 있다(고른 것이 없어 7.8.4의 "고른 변형"은 해당 없음). 변형 A 문장은 7.8.4에 있다.

**돈카츠집 5차 결과** (2026-11-27, developer. 이슈 #7, 7.9)

- 4장 모두 탈락, **통과 없음**. N4만 6~7%이고 나머지를 통과해 PM에게 올릴 후보도 없다. 판정 `verdicts.json`(T 번호), 시트 `docs/review/backdrop-tonkatsu-r5.png`. 원본은 `source/candidates/`에 강제로 더해 커밋했다(이번만, PM 지시).

| 시드 | 변형 | N1 | N3 | N4 | 외곽선 폭(중앙값) | 접시 x / 아래 끝 y (px) | 탈락 |
|---|---|---|---|---|---|---|---|
| 317 | A 접시 + 가게 | 49% | 0.79 | 7.4% | 약 10px | 593~1234 / 약 580 | N4, T1·T8·T9·T10 |
| 318 | A 접시 + 가게 | 49% | 0.77 | 5.7% | 약 9px | 608~1213 / 약 565 | T1·T2·T8·T9·T10 |
| 319 | B 접시 + 노렌 | 46% | 0.57 | 5.97% | 약 9px | 715~1235 / 약 550 | T1·T2·T8·T9 |
| 320 | B 접시 + 노렌 | 51% | 0.61 | 6.2% | 약 9px | 739~1229 / 약 540 | N4, T4·T5·T8·T9 |

- **4장 모두 같은 이유로 T8·T9에 걸렸다.** 카운터 위 끝은 y 385~433px로 문장대로 높게 섰지만, 모델은 접시를 카운터 윗면이 아니라 **카운터 앞면에 겹쳐** 그렸다. 그래서 접시 아래 끝이 540~580px(기준 ≤ 416)로 씻김 띠에 걸리고, 접시가 폭 1/3보다 커서(490~640px) 왼쪽 끝이 가운데 1/3 안까지 들어온다. 7.6대로 시드가 아니라 문장 탓이다.
- 선 예산은 대체로 맞았다(5.7~7.4%, 4차 7.6~10.2%보다 낮음). 진한 면 금지·작은 선 금지 문장이 들었다. 그래도 A는 카운터에 판자 줄, B 319는 문장의 "no roof"를 어기고 하늘색 지붕을 얹었다.
- 조각 모양(T2): "four slices with square corners"를 넣었어도 318·319는 양끝이 둥근 한 통(롤케이크·썬 소시지 빵)으로 나왔다. 317만 4조각이 각지게 나왔다. 320은 가운데 셋은 각졌지만 양끝 조각이 빵가루 점 있는 주황 덩이(T4·T5)다. "tonkatsu" 낱말(B)이 빵 모양을 줄였다고 보기 어렵다.
- 노렌(T10): A는 두 장 모두 지붕 아래 물결 차양, B는 두 장 모두 남색 세 폭 노렌으로 분명하다. 건물을 그리게 하면 차양이 된다.
- 돈카츠집으로 읽히는 정도(판정자가 답을 알고 본 것, 엄격히): 320 > 317 > 319 ≈ 318. 320은 "썬 돈카츠 + 양배추"에 가장 가깝지만 끝 조각 때문에 고로케·치킨가스로도 갈린다. 317은 조각은 가장 돈카츠답지만 양배추 산이 흰 밥처럼도 보인다. 318·319는 롤케이크·소시지 빵.
- 가장 나은 320을 스크린샷용으로만 넣어 찍고 되돌렸다(`docs/review/backdrop-tonkatsu-r5-light.png`, `-dark.png`, iPhone 17, 기본 색, 장면 띠가 첫 칸에 있는 상태). 홈에서 접시는 띠 오른쪽 x 약 230~390pt에 크게 보이고 지금까지 중 가장 "음식 접시"로 읽힌다. 노렌은 장면 띠 그림(72pt)과 받침에 위쪽이 가려 반쯤만 보인다(7.9.2 표의 "왼쪽 위에 큰 단서를 두지 않는다"와 같은 이유). 다크에서는 단면이 어두운 회갈색이 되어 조각이 고기보다 어두운 덩이로 보인다.
- `SUBJECTS["tonkatsu"]`에는 변형 B 문장을 남겼다(노렌이 노렌으로 나왔고 읽힘이 가장 나은 320이 B). 변형 A 문장은 7.9.4에 있다.
- 7.9.6에 따라 6차는 PM에게 넘긴다. 문장으로 다시 시도한다면 고칠 곳은 접시 자리 하나다(예: 접시를 카운터 윗면 뒤쪽에 "resting on the top surface, its bottom edge above the counter's front edge"로, 폭 "about one quarter"로). 이것은 designer 판단이다.

**돈카츠집 6차 결과(밑그림 방식)** (2026-11-30, developer. 이슈 #7, 사용자가 고른 사진 `reference/tonkatsu-akira-cc0.jpg`)

- **밑그림 만드는 법**: `tools/make_tonkatsu_init.py`(Pillow만)가 `build/backdrop/init/tonkatsu-r6a.png`, `-r6b.png`(1280×640)를 만든다. 다시 만들 수 있으므로 밑그림 파일은 커밋하지 않는다(5차 후보 320이 `source/candidates/`에 있어야 A에 노렌이 들어간다).
  - 변형 A "접시만": 사진에서 식탁 나무색을 가장자리부터 채워 접시(+ 음식)만 떼고, 파란 무늬는 흰 접시 한 면으로 덮었다(음식 색은 남김). 폭 400px(1/3), 세로 0.85배로 눌러 오른쪽 끝 x 850~1250, 아래 끝 y 400(0.625H)에 놓았다. 바탕은 320의 모래 베이지, 카운터는 윗면(y 340~400)과 앞면(400~)을 따로 칠해 접시가 **윗면 위에** 앉게 했다(5차 T8·T9 원인 대책). 왼쪽에 320의 보 + 노렌을 그대로 붙였다. 좌우는 뒤집지 않았다(조각 줄이 접시 가운데라 어느 쪽이든 같고, 사진 그대로가 양배추·레몬 자리가 자연스럽다).
  - 변형 B "한 상": 사진 y 80~1040(2:1). 위쪽 띠(주전자, 병, 빈 검은 간장 접시, 글자 있는 메뉴판·종이, 타일)와 초록 젓가락 받침을 식탁 색으로 덮고, 국그릇 검은 옻칠은 중간 적갈색으로, 파란 무늬(접시·찻잔·절임 접시)는 흰색으로 덮었다.
- 프롬프트: STYLE·PALETTE·LAYOUT과 7.9의 선 대책 문장(작은 선 금지 목록 + "no wood grain", 진한 면 금지, 큰 면 둘레도 같은 굵기, All lines are thin.)은 그대로, 대상 문장만 밑그림에 맞췄다(`make_backdrop_art.py`의 `SUBJECT_VARIANTS["tonkatsu-r6a"/"tonkatsu-r6b"]`, `generate tonkatsu-r6a --init-image … --denoise 0.7`). 조각은 "six thick slices with square corners … bright pale pink cut face inside a thin warm golden yellow crust … never round". `SUBJECTS["tonkatsu"]`는 바꾸지 않았다(고른 그림 없음).
- **denoise 시험** (변형 A, 640×320, 시드 321, 3장): 0.8은 구도(노렌·카운터 두 면·오른쪽 접시)를 따르고 기리 화풍 선화로 바뀌었지만 카운터 앞면에 판자 줄·점이 생겼다. 0.7도 같은 구도·화풍, 판자 줄은 남았다. 0.6은 카운터가 밑그림처럼 깨끗했으나 조각이 5개로 줄고 기울어 단면이 빨갛게 됐다. **0.7을 골랐다**: 사진 구도와 조각 수를 지키면서 사진 질감이 남지 않는 가장 낮은 값. 본 크기에서는 0.7에서 카운터가 판자 줄 없이 나왔다(A 두 장).
- **결과** (본 크기 4장, denoise 0.7): **통과 없음.** 판정 `verdicts.json`, 시트 `docs/review/backdrop-tonkatsu-r6.png`(맨 위에 밑그림 두 장).

| 시드 | 변형 | N1 | N2 | N3 | N4 | 접시 x / 아래 끝 y (px) | 탈락 |
|---|---|---|---|---|---|---|---|
| 321 | A 접시만 | 36% | 0.0% | 0.67 | 4.1% | 856~1194 / 약 394 | B11: T1·T5 |
| 322 | A 접시만 | 36% | 0.0% | 0.66 | 3.6% | 약 843~1210 / 약 390 | B11: T5 |
| 323 | B 한 상 | 38% | 17.6% | 0.94 | 3.7% | 약 30~680 / 약 600 | N2·N3·B7·B9, B11: T5·T8·T9·T10·T12. 규칙 예외 필요(7.1 밥·국) |
| 324 | B 한 상 | 21% | 11.7% | 1.13 | 4.0% | 약 30~680 / 약 600 | N1·N2·N3·B4(쟁반)·B7·B9, B11: T2·T3·T5·T8·T9·T10·T12. 규칙 예외 필요(7.1 밥·국·쟁반) |

- **A는 5차의 두 문제를 풀었다.** 접시가 카운터 윗면에 앉아 아래 끝이 y 390~394(기준 ≤ 416, T8 통과), 오른쪽 1/3 안(T9, 322는 왼쪽 테 약 25px가 걸쳐 경계), N4는 3.6~4.1%로 1~6차 중 가장 낮다. 노렌은 남색 세 폭(T10). 남은 것은 **겉의 빵가루 점(T5)** 하나다. 사진의 빵가루 질감이 0.7에서도 점으로 남는다. 겉 색상 중앙값은 약 31~32°(황금빛 갈색)로 T4는 통과로 봤다(5차 320의 주황 끝 조각은 26°).
- **B는 화풍이 무너졌다.** 사진 전체가 밑그림이면 0.7에서 외곽선 판화가 아니라 음영 있는 일러스트(페인팅)가 되고(B7·B9), 화면이 위까지 차서 N2·N3에 걸린다. 324는 밑그림에 없던 쟁반과 젓가락을 그렸다. 대신 밥·국·절임이 함께 있어 "돈카츠 정식"으로는 가장 또렷하다. 이 방향을 쓰려면 7.1 예외(사용자)와 화풍 대책(더 낮은 denoise로는 사진이 남고, 높이면 구도를 잃는다)이 함께 필요하다.
- 돈카츠집으로 읽히는 정도(판정자가 답을 알고 본 것, 엄격히): 323 > 322 > 324 > 321. 322는 홈 크기에서 "양배추·레몬과 썬 돈카츠 한 접시"로 읽히고 1~6차 중 바탕 규칙 안에서 가장 낫다. 다만 양 끝 조각이 둥근 덩이라 고로케·치킨가스 쪽으로 조금 끌린다. 321은 양배추가 콜리플라워·감자샐러드처럼 뭉치고 겉 점이 많아 "튀김 접시". 323·324는 정식 한 상으로 바로 읽히지만 다른 7장 풍경과 화풍이 다르다.
- 가장 나은 322를 스크린샷용으로만 넣어 찍고 되돌렸다(`docs/review/backdrop-tonkatsu-r6-light.png`, `-dark.png`, iPhone 17, 기본 색, `-backdropDebug tonkatsu`). 라이트에서 접시는 띠 오른쪽 x 약 250~385pt, 카운터 윗면 위에 보이고 5차 320보다 높고 작다. 노렌은 5차처럼 장면 띠 그림·받침에 위쪽이 가려 회색 천 세 폭으로 반쯤 보인다. 다크에서는 단면이 어두운 회갈색이 되어 조각이 덩이로 보인다(5차와 같음).
- **밑그림 방식이 글 주문보다 나았나**: A는 그렇다. 자리·크기·높이(T7~T9)와 선 예산(N4)을 문장으로는 다섯 번 못 맞췄는데 밑그림으로 첫 번에 맞췄다. 사진에서 온 조각 모양(각진 단면 + 양배추 산 + 레몬)도 4·5차보다 돈카츠에 가깝다. 남은 T5(빵가루 점)는 사진 질감이 남은 것이라, 다음 시도는 밑그림 단계에서 겉을 단색 황금색으로 칠해(점 지우기) 같은 0.7로 그리는 것이 가장 작은 변경이다(designer·PM 판단). B(사진 전체)는 화풍을 지키지 못해 글 주문보다 낫다고 보기 어렵다.
- 후보 원본 321~324와 json은 커밋하지 않고(7.5) 메인 작업 트리의 `source/candidates/`에 복사해 두었다.
- **322를 넣음** (2026-11-30, developer): PM 예외로 채택(T5 빵가루 점, "홈 크기에서 돈카츠 접시로 읽힌다"), 사용자 확인 대기(이슈 #7). `source/backdrop-tonkatsu.png`·`.json`(322 원본 그대로) → `build`, opacity 라이트 0.27 / 다크 0.17(시트 값과 같음), `verify` 통과(V1 0.553, V2 0.0582, V4 분홍 0.04%, 청록 다크 예외 0.26%). 다른 6장 에셋은 바이트까지 그대로. 풍경 7장.

## 11. 변경 기록

- 2026-11-21 (designer): 처음 씀. 이슈 #7 답 "3안으로, 스킨, 그냥 다 열리게"에 따라 안 3을 확정 사양으로. 뷰포트 위 고정 띠(W × W/2), 라이트 곱하기·다크 스크린 씻김(도구가 그림마다 불투명도 계산, 라이트 휘도 ≥ 0.55, 다크 ≤ 0.045), 지도 요소의 바탕색 테 규칙, 장면 그림과의 겹침 해법(자리·세기·받침·내용), K 스킨 탭의 "홈 바탕" 줄, C2 묶음, `backdrops.json`, `RewardState.backdrop`, 그림 주문서(1280×640, 8장면 대상 문장, 후보 4장, 수치·눈 검사, 다크는 같은 그림). 기획 결정 D1~D3은 0.2.
- 2026-11-22 (developer): 끝에 "구현 메모"를 더함(기본값 바꾸는 곳, 검사 도구에서 정한 것, 고른 그림 6장과 돈카츠집·료칸 없음, verify 결과, 화면에서 본 것).
- 2026-11-23 (developer): 다크 상한 0.045 → 0.06(이슈 #7 결정), 다크 불투명도 0.13~0.14 → 0.17~0.19. 0번 요약, 2.3, 2.4, 2.7, 6.1, 6.4, 10번 수치와 구현 메모 "다크 바탕 진하게".
- 2026-11-23 (developer): 돈카츠집 3차(309~312)에서 309를 넣음, 료칸 2차(305~308)는 통과 없음. 대상 문장은 `make_backdrop_art.py` `SUBJECTS`로. 구현 메모 "돈카츠집·료칸 다시 그리기".
- 2026-11-25 (designer): 이슈 #7 "309가 전혀 돈카츠집 같지 않음"에 따라 돈카츠집 4차 주문(7.8)을 씀. 단서를 썬 돈카츠(변형 A 지붕 위 간판 313~314, 변형 B 벽 진열창 접시 315~316)와 무지 남색 노렌으로. 7.1 돈카츠집 행(넣지 않는 것을 덮밥 그릇과 부속으로 좁힘), 7.3 표의 돈카츠집 행, 7.4에 B11(장소 식별) 추가. N4 장면 단위 완화(7%)와 같은 음식 중복 허용은 PM 확인 필요로 표시.
- 2026-11-25 (developer): 309를 앱에서 뺌(사용자 반려, 풍경 6장). 4차 313~316 모두 탈락(N4 7.6~10.2%, B11). 구현 메모 표와 "돈카츠집 4차 결과".
- 2026-11-27 (designer): 4차 314도 사용자 반려("저게 무슨 돈가스집이야")에 따라 돈카츠집 5차 주문(7.9)을 씀. 가게가 아니라 카운터 위 돈카츠 접시(양배추 산 + 각진 썬 조각 4개)를 오른쪽 끝에 그림 폭 1/3로, 장소는 노렌이 보조. 변형 A 접시 + 멀리 작은 가게(317~318), B 접시 + 노렌만(319~320). 선 길이 예산과 진한 면 금지 문장, B11 체크 T1~T12. 7.1 돈카츠집 행(국그릇·쟁반·소스병·돼지 간판을 넣지 않는 것에), 7.1 이웃 장면 줄, 7.3 표, 7.4 B11 메모. 1.1 예외와 노렌 글자 합성(안 C)은 사용자 확인 필요.
- 2026-11-27 (developer): 5차 317~320 모두 탈락(4장 모두 접시가 카운터 앞면으로 내려와 T8·T9). 구현 메모 "돈카츠집 5차 결과".
- 2026-11-30 (developer): 돈카츠집 6차(밑그림 방식, 사용자가 고른 사진). A 접시만 321·322, B 한 상 323·324, denoise 0.7. 통과 없음(A는 T5 빵가루 점만, B는 화풍·N2·N3, 규칙 예외 필요). 구현 메모 "돈카츠집 6차 결과(밑그림 방식)", 도구 `make_tonkatsu_init.py`, `make_backdrop_art.py`의 `SUBJECT_VARIANTS`·`--name`·`--header`.
- 2026-11-30 (developer): 6차 322를 PM 예외(T5)로 앱에 넣음(사용자 확인 대기, 이슈 #7). 풍경 7장. 구현 메모 표의 돈카츠집 행과 "돈카츠집 6차 결과" 끝 줄.
- 2026-12-02 (designer): home-map.md를 구현 전 정리로 다시 써 절 번호가 바뀐 것을 맞춤(안 A → 1~5번, 구현 메모 → 11번, 한 화면 예산·위계 → 2.7, 와이어프레임 → 5.2). 옛 2단계 바탕 띠 계획은 그 문서에서 지워졌다(6.2가 이 문서를 가리킴). 풍경이 열리는 조건의 "종합 퀴즈 통과·`-quiz`"를 reward-system.md에 이미 정해진 "쓰기 코스 처음 끝냄·`-write`(예전 `-quiz` 인정)"로 맞춤.
- 2026-12-05 (designer): 가타카나 8장면 풍경 주문(7.10)을 씀. 료칸·돈카츠집 실패에서 뽑은 공통 조건 K1~K9(대칭 앞면·나란한 구멍 금지, 선 길이 ≤ 5,500px와 격자 금지, 진한 면 금지, 식물 최소, 땅 띠 색, 주 단서는 땅에 선 키 큰 물건으로 오른쪽 1/3·꼭대기 y 140~200px, 상표 단색)과 공통 끝 문장 KATA_GUARD, 장면별 대상 문장 8개, 상표 검사 B12, 장면별 B11 체크, 명령과 장수, 안 될 때. 0번 요약, 3번 가타카나 행, 4.1 "가타카나가 들어온 뒤"(격자 하나, 최대 17칸 6행, 스크롤 978pt), 4.2 이름 줄, 6.1 `backdrops.json` 8항목, 7.1 끝 줄. 료칸은 다루지 않음(이슈 #7 답 대기).
