# 일러스트·캐릭터 방향

- 작성일: 2026-11-14
- 상태: 초안. 스타일과 캐릭터는 안을 나란히 놓고 권장안만 표시했다. 고르기 전에는 어느 안으로도 본 생성을 하지 않는다
- 기준 문서: `PLAN.md` 3번·4번, [visual-rules.md](visual-rules.md), [scene-flow.md](scene-flow.md) 4번·5번·11번·12번, `KanaTrip/Home/HomeView.swift`, `KanaTrip/Home/SceneDetailView.swift`, `tools/gen_image.py`
- 2026-12-02 (designer): 장면 진입 화면(S)은 없어지고 지도의 장면 카드 시트(home-map.md 3.3)로 합쳐졌다(사용자 결정). 이 문서의 "S 장면 진입 맨 위 배너"(3번 표, 배너 절)는 놓을 화면이 없다. 장면 카드에는 그림을 넣지 않는다(scene-art/brief.md 1.2). 학습 화면 기호는 scene-flow.md 1번의 새 기호로 읽는다
- 생성 도구: Z-Image Turbo(ComfyUI), `python3 tools/gen_image.py "<프롬프트>" --name <이름> --count N [--width W --height H]`. 결과는 `docs/design/assets/<이름>_<시드>.png`와 같은 이름의 `.json`

지금 앱은 SF Symbols와 텍스트뿐이다. 이 문서는 그림을 어디에 몇 장 넣을지, 어떤 모양으로 그릴지, 여러 장을 뽑아도 모양이 흔들리지 않게 프롬프트를 어떻게 고정할지를 정한다.

## 0. 그림을 넣는 원칙

visual-rules.md의 규칙과 부딪히지 않게 아래를 지킨다. 스타일 안과 상관없이 공통이다.

1. **그림은 장식이다.** 그림만 보고 알아야 하는 정보는 없다. 장면 이름, 상태(잠김, 완료), 글자는 지금처럼 글자와 SF Symbols가 전한다. 모든 그림은 `accessibilityHidden(true)`.
2. **학습 화면에는 넣지 않는다.** L1, L2, Q1, Q2, W에는 그림을 넣지 않는다. 캔버스와 글자 자리를 지키고, 한 화면에서 할 일을 하나로 두기 위해서다. 그림이 들어가는 곳은 홈, 장면 진입, 완료 화면, 앱 아이콘뿐이다.
3. **그림은 늘 자기 바탕이 있는 사각형으로 쓴다.** 생성 모델은 투명 배경을 만들지 못한다. 흰 바탕에 그린 그림을 그대로 놓으면 다크 모드에서 흰 판이 떠 보인다. 그래서 그림마다 흰색이 아닌 옅은 바탕색을 꽉 채워 그리고, 화면에서는 모서리를 둥글게 잘라 카드처럼 놓는다. 다크 모드용 그림은 따로 만들지 않는다(사진을 넣은 카드와 같은 취급).
4. **피드백 색과 겹치지 않는다.** 화면의 초록·빨강은 맞음·틀림 신호다. 그림에는 밝은 원색 초록과 원색 빨강을 넓게 쓰지 않는다. 신사의 도리이 같은 붉은색은 탁한 주홍(muted vermilion)으로 쓴다.
5. **그림 속에 글자를 그리지 않는다.** 일본어·한글·로마자 모두. 간판, 노렌(가게 천), 등롱, 노면 표시처럼 원래 글자가 있는 물건은 "아무것도 쓰이지 않은" 상태로 그린다. 글자가 섞여 나온 그림은 쓰지 않는다(6.4).
6. **움직이지 않는다.** 그림에 애니메이션, 시차 효과, 색종이를 붙이지 않는다(visual-rules.md 6.2).

## 1. 일러스트 스타일 안

세 안 모두 같은 장면, 같은 크기, 같은 자리에 쓴다고 보고 비교했다. 판단 기준은 (가) 홈 장면 행의 52pt에서도 무엇인지 알아보이는가, (나) 시드를 바꿔 여러 장 뽑았을 때 모양이 흔들리지 않는가, (다) 시스템 색으로 된 지금 화면(흰·회색 바탕, 시스템 파랑 강조)과 어울리는가, (라) 모델이 글자를 끼워 넣을 위험이 적은가다.

### 안 A. 플랫 벡터 (권장)

단순한 도형, 외곽선 없음, 평평한 색 면, 면마다 그림자 한 단계. 색은 6가지로 묶는다.

| 이름 | 대략의 색 | 쓰는 곳 |
|---|---|---|
| 남색(deep indigo) | #2E3A6E 근처 | 앱 아이콘 바탕, 그림의 가장 진한 면 |
| 하늘색(soft sky blue) | #BFD8F0 근처 | 하늘, 정사각 그림의 바탕 |
| 크림(warm cream) | #F6EEDC 근처 | 밝은 면, 배너 바탕 |
| 탁한 주홍(muted vermilion) | #D9643F 근처 | 도리이, 등롱, 해. 그림 하나에 작게 한두 군데 |
| 모래색(sand beige) | #D8C3A0 근처 | 나무, 다다미, 바닥 |
| 연회색(light gray) | #D9DCE1 근처 | 건물, 금속 |

색 값은 모델에 넣는 값이 아니라 고를 때 비교하는 기준이다. 모델에는 색 이름만 넣는다.

- 장점: 52pt로 줄여도 실루엣이 남는다. 모델이 가장 안정적으로 내는 모양이라 시드를 바꿔도 결과가 비슷하다. iOS 시스템 화면(평평한 면, 둥근 모서리)과 결이 같다. 남색·하늘색이 시스템 파랑 강조색과 같은 계열이라 그림이 화면의 버튼 색과 다투지 않는다.
- 단점: 흔한 모양이라 앱의 개성이 약하다. 여행의 질감(빛, 공기)이 덜 산다.
- visual-rules.md와의 관계: 맞는다. 색 면이 단순해서 주황(힌트), 초록·빨강(판정)과 섞여 보이지 않는다. 주홍은 그림 안에서만 작게 쓴다.

### 안 B. 리소그래프 여행 포스터

1950~60년대 일본 관광 포스터처럼 3~4가지 잉크색(남색, 주홍, 겨자색, 종이색), 굵게 줄인 형태, 살짝 어긋난 인쇄와 거친 입자.

- 장점: "일본 여행"이 한눈에 드러나고 개성이 가장 강하다. 아이콘으로 쓰면 스토어에서 눈에 띈다.
- 단점: 포스터라는 말 자체가 제목 글자를 부른다. 이 안에서 글자가 섞여 나오는 비율이 가장 높을 것으로 본다. 입자와 어긋남은 52pt에서 지저분하게 보인다. 겨자색은 다크 모드의 검정 옆에서 강하게 튄다. 시드마다 입자와 잉크 배합이 달라져 8장면을 나란히 놓으면 차이가 보이기 쉽다.
- visual-rules.md와의 관계: 일부 어긋난다. 겨자색·주홍이 큰 면으로 쓰이면 힌트의 주황과 비슷한 무게가 되어, 완료 화면에서 그림과 주황 점(틀린 글자 표시)이 같은 화면에 있을 때 구분이 흐려진다.

### 안 C. 과슈·수채 그림책

부드러운 붓 자국, 탁하고 옅은 색, 오후의 따뜻한 빛, 가장자리가 번진 형태.

- 장점: 가장 따뜻하고 차분하다. 2~3분 쓰고 닫는 앱의 쉬는 느낌과 맞는다.
- 단점: 대비가 낮아서 52pt에서 무엇인지 알아보기 어렵다. 붓 자국과 번짐이 시드마다 크게 달라 장면끼리 같은 화가가 그린 것처럼 맞추기가 가장 어렵다. 종이색 바탕이 밝아 다크 모드에서 가장 크게 튄다. 앱 아이콘으로는 약하다.
- visual-rules.md와의 관계: 색은 맞지만(탁한 색이라 판정 색과 안 겹침) 시스템 화면의 선명한 평면과 결이 다르다. 그림 카드만 다른 앱처럼 보일 수 있다.

### 비교

| 기준 | A 플랫 벡터 | B 리소그래프 포스터 | C 과슈 그림책 |
|---|---|---|---|
| 52pt에서 알아보기 | 좋음 | 보통 | 나쁨 |
| 여러 장의 일관성 | 좋음 | 보통 | 나쁨 |
| 시스템 화면과의 결 | 같음 | 다름(개성으로 볼 수도 있음) | 다름 |
| 글자가 섞일 위험 | 낮음 | 높음 | 보통 |
| 앱 아이콘 | 좋음 | 좋음 | 약함 |
| 다크 모드에서 | 바탕을 하늘색·크림으로 두면 무난 | 겨자색이 튐 | 종이색이 튐 |
| 개성 | 약함 | 강함 | 보통 |

권장: **안 A**. 이 앱의 그림은 화면의 주인공이 아니라 장면을 알아보게 하는 표지다. 작게 쓰이는 자리가 많고, 16장면까지 같은 모양으로 늘려야 한다. 개성이 부족하다고 느끼면 앱 아이콘 하나만 B의 색(남색 + 주홍)을 빌려 오는 정도로 보완한다.

## 2. 캐릭터 안

캐릭터는 아직 기획 결정이 아니다. 아래는 비교와 권장이다. 어느 안이든 캐릭터는 학습 화면(L1~W)에 나오지 않는다. 획이 틀렸을 때 캐릭터가 반응하면 "틀렸다"는 평가로 읽히고(visual-rules.md 6.3), 캔버스 자리를 줄이기 때문이다.

### 안 1. 캐릭터 없음 (권장)

장면 그림에 사람이나 마스코트를 넣지 않는다. 사람이 필요한 장면(축제)은 작은 뒷모습 실루엣만 쓴다.

- 장점: 장면 그림 16장만 맞추면 된다. 생성 도구가 글로만 지시하는 방식이라 "같은 인물"을 여러 장에 걸쳐 고정할 방법이 없는데, 그 문제가 아예 없다. 지금 화면의 차분한 말투(느낌표, 이모지, 축하 효과 없음)와 맞는다.
- 단점: 앱의 얼굴이 없다. 스토어 스크린샷과 아이콘에서 기억에 남을 요소가 적다.
- 그림 수: 아이콘 1 + 장면 16(8장면 × 2) + 선택 2 = 최대 19장.

### 안 2. 여행자 (사람)

배낭을 멘 여행자. 얼굴은 점 두 개로 단순하게, 남색 상의와 크림색 모자를 고정 특징으로 둔다. 장면 배너 안에서 그 장면을 걷는 모습으로 나온다.

- 장점: 사용자가 자기를 겹쳐 보기 쉽다. 장면마다 "내가 여기 와 있다"는 이야기가 생긴다.
- 단점: 사람은 시드마다 얼굴, 체형, 옷 비율이 가장 크게 바뀐다. 8장면 배너에 같은 인물이 나와야 하므로 장면당 많이 뽑아 고르는 수고가 크다. 나이, 성별, 외모를 정해야 하고 그 선택이 사용자 일부를 밀어낼 수 있다.
- 고정 묘사(모든 프롬프트에 그대로 넣는다): `a small simplified traveler figure with a round head, two dot eyes, no other facial details, a cream bucket hat, a deep indigo jacket, a sand beige backpack, shown small in the scene`

### 안 3. 여행 가방 마스코트

둥근 크림색 하드 캐리어에 점 눈과 작은 입, 손발이 짧게 달린 마스코트. 손잡이에 빈 주홍 짐표가 달려 있다. 장면 그림(정사각, 배너)에는 넣지 않고 C2 장면 완료, 빈 상태, 스토어 스크린샷에만 따로 그린 그림으로 나온다.

- 장점: 단순한 도형이라 사람보다 시드 사이 흔들림이 훨씬 적다. 여행이라는 주제와 바로 이어지고 성별·나이가 없다. 아이콘 후보로도 쓸 수 있다.
- 단점: 그래도 글로만 지시하므로 손발 길이, 눈 위치는 장마다 조금씩 다르다. 포즈마다 여러 장 뽑아 골라야 한다. 마스코트가 있으면 화면이 아이 대상 앱처럼 보일 수 있다.
- 고정 묘사(모든 프롬프트에 그대로 넣는다): `a small friendly mascot shaped like a rounded cream-colored hard-shell suitcase, a short deep indigo handle on top, two small black dot eyes and a tiny curved smile on the front, short stubby arms and legs, a blank muted vermilion luggage tag hanging from the handle`

### 비교

| 기준 | 안 1 없음 | 안 2 여행자 | 안 3 가방 마스코트 |
|---|---|---|---|
| 여러 장의 일관성 | 문제 없음 | 가장 어려움 | 보통 |
| 추가 그림 수 | 0 | 배너 8장에 포함되지만 장면마다 다시 뽑기가 많음 | 포즈 4장 |
| 학습 흐름 방해 | 없음 | 없음(배너 안에만) | 없음(장면 완료, 빈 상태) |
| 앱 인상 | 차분함, 얼굴 없음 | 이야기 있음 | 친근함, 어려 보일 수 있음 |

권장: **안 1**. 1차 버전은 캐릭터 없이 장면 그림만으로 간다. 앱의 얼굴이 필요해지면 안 3을 더한다. 안 3은 장면 그림과 따로 그리므로 나중에 더해도 이미 만든 장면 그림을 다시 만들 필요가 없다. 안 2는 장면 배너마다 인물이 들어가 나중에 더하려면 배너를 전부 다시 만들어야 하므로, 고른다면 지금 골라야 한다.

## 3. 필요한 그림 목록

### 3.1 목록

| ID | 그림 | 개수 | 생성 크기(px) | 화면 크기(pt) | 쓰는 곳 | 필수 |
|---|---|---|---|---|---|---|
| `app-icon` | 앱 아이콘 | 1 | 1024×1024 | 시스템이 정함 | 홈 화면, 설정, 스토어 | 필수 |
| `scene01-square` ~ `scene08-square` | 장면 정사각 그림 (대표 물건 하나) | 8 | 1024×1024 | 52×52 / 160×160 | H 장면 행의 왼쪽 / C2 장면 완료의 아이콘 자리 | 필수 |
| `scene01-banner` ~ `scene08-banner` | 장면 배너 (장면 풍경) | 8 | 1536×640 | 폭 = 목록 행 폭, 높이 = 폭 ÷ 4 (343pt 폭에서 86pt, 362pt 폭에서 91pt) | S 장면 진입의 맨 위 | 필수 |
| `hiragana-complete` | 히라가나 8장면을 모두 끝냄 | 1 | 1024×1024 | 160×160 | 장면 8의 C2 (다음 장면 알림 대신) | 선택. 가타카나 장면이 들어오기 전에 장면 8을 끝내는 빌드가 나갈 때만 |
| `scene-placeholder` | 그림이 아직 없는 장면 | 1 | 1024×1024 | 52×52 | 가타카나 장면 행(그림을 만들기 전) | 선택. 가타카나 장면을 홈에 넣을 때 |
| `mascot-*` | 캐릭터 포즈 (안 3을 고른 경우) | 4 | 1024×1024 | 120×120 | 3.5 | 캐릭터를 둘 때만 |

C1 세션 완료에는 그림을 넣지 않는다. 장면 하나에 세 번씩 보는 화면이라 같은 그림이 금방 질리고, 지금의 `checkmark.circle.fill` 64pt가 "끝났다"를 가장 빨리 전한다. 실행 화면(Launch Screen)도 시스템 배경색만 쓴다.

장면별 화면에서 쓰는 SF Symbols(L1 단어 카드의 13pt 장면 아이콘 등)는 그대로 둔다. 13pt에 그림은 알아볼 수 없다.

### 3.2 앱 아이콘

- 1024×1024 PNG, 투명 영역 없음, 바탕이 가장자리까지 꽉 차야 한다. 모서리 둥글리기는 시스템이 하므로 그림에 둥근 모서리나 테두리를 그리지 않는다.
- 주제는 가운데 70% 안에 둔다. 시스템 마스크와 작은 크기(설정 화면의 29pt)에서 잘리지 않게 하기 위해서다.
- 글자를 넣지 않는다. 가나를 아이콘에 넣고 싶다면 모델이 그리게 하지 않고 나중에 따로 얹어야 한다. 이때 앱의 획 데이터(KanjiVG, CC BY-SA 3.0)로 그린 글자를 쓰면 아이콘이 그 라이선스의 2차 저작물이 될 수 있으니, 직접 그린 획을 쓰는 편이 안전하다.
- 다크·틴트 아이콘(iOS 18)은 투명 바탕이 필요해 생성 모델로 바로 만들 수 없다. 1차 버전은 기본 아이콘 하나만 둔다. 이 경우 시스템이 기본 아이콘을 어둡게 처리한다.
- 아이콘 주제(세 스타일 공통): 남색 바탕 위에 끝에서 작은 고리를 만드는 굵은 붓획 하나와, 그 뒤의 작은 주홍 해. "손으로 쓰는 획"과 "고리 판정"(よ의 고리)이 이 앱의 차별점이라 그것을 모양으로 옮겼다.
- 지금 앱에는 에셋 카탈로그(`Assets.xcassets`)가 없다. 아이콘을 넣을 때 개발 담당이 만들어야 한다. 강조색은 지금처럼 시스템 기본값을 쓰고 `AccentColor`는 넣지 않는다(visual-rules.md 1.1).

### 3.3 장면 정사각 그림 (`sceneNN-square`)

물건 하나를 가운데 크게. 52pt에서 실루엣으로 알아보는 것이 목적이다. 바탕은 단색으로 꽉 채운다.

**H 홈 장면 행에 놓는 방법**

지금 행 왼쪽의 상태 아이콘(28pt 폭)을 그림으로 바꾸고, 상태는 그림 위의 작은 표시로 옮긴다.

| 요소 | 값 |
|---|---|
| 그림 | 52×52pt, 모서리 반지름 12pt, `scaledToFill` 후 잘라 냄 |
| 행 높이 | 76pt 이상 (그림 52 + 위아래 12). scene-flow.md 4번의 "76pt 이상"과 같다. 지금 코드는 60pt |
| 그림과 글자 사이 | 12pt (지금과 같음) |
| 상태 표시 | 그림의 오른쪽 아래 모서리에 지름 22pt 원(바탕 `systemBackground`)을 그림 밖으로 4pt 걸쳐 놓고, 그 안에 13pt 심벌 |
| 열린 장면 | 상태 표시 없음. 그림 원래 색 |
| 잠긴 장면 | 상태 표시 `lock.fill`(보조 색). 그림은 채도 0(`saturation(0)`). 불투명도는 낮추지 않는다(visual-rules.md 1.2와 같은 방식) |
| 끝낸 장면 | 상태 표시 `checkmark.circle.fill`(초록). 그림 원래 색 |

- 색만으로 구분하지 않기: 잠김과 끝냄은 상태 표시의 모양(자물쇠, 체크)과 오른쪽 글자(없음, "완료")로 구분된다. 채도 0은 덧붙인 단서일 뿐이다.
- 상태 표시는 누르는 대상이 아니다. 행 전체가 누르는 영역인 것은 지금과 같다.
- 그림이 없는 장면은 지금처럼 SF Symbol 또는 `scene-placeholder`를 같은 52pt 자리에 둔다.

**C2 장면 완료에 놓는 방법**

장면 아이콘(64pt) 자리를 160×160pt 그림(모서리 반지름 20pt)으로 바꾼다. 오른쪽 아래에 겹치던 `checkmark.circle.fill`은 지름 32pt로 키워 그대로 둔다. 375×667pt에서 위 여백이 126pt에서 30pt로 줄고 합계는 530pt로 같다(scene-flow.md 12번의 표). 스크롤 없이 들어간다.

**장면별 대상**

| 장면 | 정사각 그림의 대상 | 바탕 |
|---|---|---|
| 1 공항 | 옆에서 본 흰 여객기, 오른쪽 위로 살짝 오름 | 하늘색 |
| 2 역 | 정면에서 본 통근 전철의 앞부분 | 크림 |
| 3 거리 | 보행자 신호등과 가로등 하나 | 하늘색 |
| 4 밥집 | 김이 오르는 우동 그릇과 젓가락 | 크림 |
| 5 신사 | 주홍 도리이 하나 | 하늘색 |
| 6 축제 | 빈 종이 등롱(초칭) 하나 | 남색(밤) |
| 7 온천 | 김이 오르는 나무 물통(오케)과 수건 | 크림 |
| 8 료칸 | 다다미 위 낮은 상과 찻잔 | 크림 |

바탕을 하늘색과 크림으로 번갈아 두어 홈 목록에서 행이 구분되게 한다. 축제만 밤이라 남색이다.

### 3.4 장면 배너 (`sceneNN-banner`)

장면의 풍경. 장면 진입(S) 화면 맨 위에서 "공항에 도착했다"를 보여 준다. 위쪽 절반은 보기만 하는 정보의 자리라 배치 원칙과 맞는다.

**S 장면 진입에 놓는 방법**

| 요소 | 값 |
|---|---|
| 자리 | `List`의 첫 섹션(목표 단어 카드 위). 행 하나에 그림만, 행 안쪽 여백 0 |
| 크기 | 행 폭 × (행 폭 ÷ 4). `scaledToFill`로 원본 가운데 띠를 잘라 낸다 |
| 모서리 | `insetGrouped` 섹션의 기본 모서리 |
| 제목 | 큰 제목을 인라인 제목으로 바꾼다(`navigationBarTitleDisplayMode(.inline)`). 장면 이름은 배너가 이미 보여 주고, 큰 제목 영역 52pt를 배너에 쓴다 |
| 누름 | 반응 없음. 눌림 표시 없음 |

세로 계산(배너 섹션 + 섹션 간격 16pt를 더하고 큰 제목 52pt를 뺌):

| 화면 | 지금 | 배너를 넣은 뒤 | 결과 |
|---|---|---|---|
| 402×874pt | 804pt | 804 − 52 + 91 + 16 = 859pt | 스크롤 없이 전부 들어감 |
| 375×667pt | 728pt (61pt 넘침) | 728 − 52 + 86 + 16 = 778pt (111pt 넘침) | 스크롤하지 않은 상태에서 세션 행 1개가 온전히, 2번째 행이 위쪽 33pt 보인다. 할 일은 지금처럼 아래 고정 주 버튼으로 시작한다 |

375×667pt에서 넘치는 양이 늘어나는 것이 이 배치의 비용이다. 배너를 3:1로 키우지 않고 4:1로 둔 이유도 이것이다. 이 변경은 scene-flow.md 5번(S 장면 진입)을 고치는 일이라, 스타일이 정해진 뒤 그 문서에 반영한다.

**생성 크기와 잘림**: 모델이 4:1 같은 극단적인 비율에서는 구도를 잘 못 잡으므로 1536×640(약 2.4:1)으로 만들고 화면에서 위아래를 잘라 쓴다. 중요한 것은 세로 가운데 60% 띠 안에 두도록 프롬프트에 적는다(4번 절 본문 예시).

**장면별 대상**

| 장면 | 배너 내용 | 글자가 생기기 쉬운 곳 |
|---|---|---|
| 1 공항 | 도착 로비, 큰 유리창 너머 여객기, 수하물 벨트 위 가방 하나 | 천장 안내판 |
| 2 역 | 전철이 들어오는 승강장, 개찰구 | 역명판, 전광판 |
| 3 거리 | 작은 가게가 늘어선 좁은 골목, 자판기, 횡단보도 | 간판, 노면 표시(とまれ) |
| 4 밥집 | 작은 국수집 카운터, 김 오르는 그릇, 입구의 노렌 | 노렌, 메뉴판 |
| 5 신사 | 도리이와 돌 등롱이 있는 참배길, 새전함 | 새전함, 깃발 |
| 6 축제 | 밤의 노점 거리, 줄지어 걸린 등롱, 사람은 작은 뒷모습만 | 등롱, 노점 천막 |
| 7 온천 | 김 오르는 노천 바위 욕탕, 나무 울타리 | 노렌(ゆ) |
| 8 료칸 | 다다미 방, 열린 장지문 너머 정원, 개어 둔 이불 | 족자 |

"글자가 생기기 쉬운 곳"은 프롬프트에서 따로 "blank"로 짚어 준다.

### 3.5 캐릭터 포즈 (안 3을 고른 경우)

| ID | 포즈와 표정 | 쓰는 곳 |
|---|---|---|
| `mascot-standing` | 정면, 서 있음, 살짝 웃음 | 기준 그림. 다른 포즈를 고를 때 이 그림과 나란히 놓고 비교한다. 스토어 스크린샷 |
| `mascot-wave` | 한 손을 흔듦 | C2 장면 완료. 장면 정사각 그림(160pt)의 왼쪽 아래에 120pt로 겹친다. 이때 체크 표시는 오른쪽 아래 그대로 |
| `mascot-rest` | 앉아서 쉼, 눈을 감음 | 빈 상태 (그림이 없는 장면, 가타카나 준비 중) |
| `mascot-map` | 접은 지도를 펼쳐 봄(지도에 글자 없음) | 히라가나 8장면 완료 |

학습 화면, 판정 줄, C1에는 넣지 않는다. 표정은 웃음과 평온 두 가지만 쓰고 슬픈 표정, 놀란 표정은 만들지 않는다.

## 4. 프롬프트 템플릿

### 4.1 조립 규칙

프롬프트는 항상 아래 순서로 이어 붙인 한 문장 덩어리다.

```
[스타일 접두어] [콘셉트 문장] [본문: 대상 종류 → 대상 → 구도 → 바탕] [피할 요소]
```

**콘셉트 문장** (스타일과 상관없이 모든 그림에 같은 글자로 붙인다)

```
The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go.
```

앱 콘셉트(PLAN.md 1·2번)를 그림의 느낌과 시점으로 옮긴 것이다. 처음 일본에 온 한 사람의 눈높이, 낯선 곳에 조금씩 익숙해지는 차분한 설렘, 이동 중 잠깐 보고 알 수 있는 단순함. "앱", "배우다", "글자", "일본어", "간판을 읽다" 같은 말은 쓰지 않는다. 모델이 스마트폰 테두리나 글자를 그려 넣는다.

1. 스타일 접두어, 콘셉트 문장, 피할 요소는 **한 글자도 바꾸지 않고** 붙인다. 일관성은 이 세 덩어리를 고정하는 데서 나온다.
2. 본문에는 스타일을 말하는 낱말(flat, watercolor, poster 등)을 넣지 않는다. 대상과 구도만 쓴다.
3. 캐릭터를 넣을 때는 2번 절의 고정 묘사를 본문 안에 그대로 넣는다.
4. 이 모델은 네거티브 프롬프트를 쓰지 않는다(`gen_image.py`가 빈 조건을 넣는다). 피할 요소도 긍정 프롬프트 안에 문장으로 넣는다.
5. 크기는 그림 종류별로 고정한다: 정사각 그림과 아이콘 `--width 1024 --height 1024`(기본값), 배너 `--width 1536 --height 640`.
6. `--steps 8 --shift 3.0`(기본값)을 바꾸지 않는다. 장마다 설정이 다르면 비교가 안 된다.
7. "mobile app", "UI", "screen" 같은 말은 넣지 않는다. 이 모델은 그림 둘레에 스마트폰 테두리를 그려 넣는다(2026-11-14 테스트에서 확인).

### 4.2 생성과 고르기

- 한 대상에 `--count 6`으로 6장을 뽑고 하나를 고른다. `--name`은 3번 절의 ID에 스타일 글자를 붙인다(예: `a-scene01-banner`). 시드는 `.json`에 남으므로 고른 그림은 다시 만들 수 있다.
- 장면 8장을 하나의 세트로 맞출 때는, 장면 1에서 고른 시드를 나머지 장면에도 `--seed`로 먼저 넣어 본다. 같은 시드는 빛과 구도의 경향이 비슷하게 나오는 일이 많다. 보장되지는 않으므로 마음에 들지 않으면 `--count 6`으로 다시 뽑는다.
- 스타일을 고르기 전 비교용으로는 세 스타일 각각 아이콘, 공항 정사각, 공항 배너를 `--count 4`씩 뽑아 나란히 본다(스타일당 12장).

### 4.3 고를 때 확인할 것

| 확인 | 기준 |
|---|---|
| 글자 | 확대해서 글자, 숫자, 글자처럼 보이는 낙서가 하나라도 있으면 버린다. 간판과 등롱을 특히 본다 |
| 52pt 축소 | 정사각 그림을 52pt(156px)로 줄였을 때 대상이 무엇인지 알아보이는가 |
| 가운데 띠 | 배너의 위아래 각 20%를 가렸을 때 주요 대상이 남는가 |
| 색 | 밝은 원색 초록·빨강이 넓게 있지 않은가 |
| 세트 | 이미 고른 장면 그림 옆에 놓았을 때 바탕색, 선 굵기, 밝기가 같은 계열인가 |
| 일본 고증 | 도리이, 노렌, 료칸 방의 모양이 다른 나라 것과 섞이지 않았는가 |

고른 그림을 앱에 넣는 일(에셋 카탈로그, 압축)은 개발 담당이 한다. `docs/design/assets/`는 후보 보관 자리이고 앱 번들에 들어가지 않는다.

### 4.4 안 A. 플랫 벡터 (권장)

**스타일 접두어**

```
Flat vector illustration with a clean, modern look. Simple geometric shapes, smooth clean edges, no outlines, flat color fills with at most one soft shade per shape, gently rounded corners. Limited color palette of deep indigo blue, soft sky blue, warm cream, muted vermilion, sand beige and light gray. Calm, friendly, uncluttered composition with generous empty space.
```

**피할 요소**

```
Pure illustration with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Plain smooth surfaces, no photorealism, no 3D rendering, no grain texture, no bright pure green, no bright pure red.
```

**앱 아이콘** (`--name a-app-icon`, 1024×1024)

```bash
python3 tools/gen_image.py "Flat vector illustration with a clean, modern look. Simple geometric shapes, smooth clean edges, no outlines, flat color fills with at most one soft shade per shape, gently rounded corners. Limited color palette of deep indigo blue, soft sky blue, warm cream, muted vermilion, sand beige and light gray. Calm, friendly, uncluttered composition with generous empty space. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. App icon artwork. A solid deep indigo blue background fills the entire square edge to edge. In the center, one thick warm cream brush stroke curves downward and finishes with a small round loop at its end, like a single handwritten pen stroke. Behind the upper right of the stroke sits a small muted vermilion circle like a rising sun. The motif stays inside the central seventy percent of the square with even margins on all sides. Bold and simple, readable at a very small size. No border, no frame, no drawn rounded corners, no drop shadow. Pure illustration with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Plain smooth surfaces, no photorealism, no 3D rendering, no grain texture, no bright pure green, no bright pure red." --name a-app-icon --count 6
```

**공항 장면: 정사각 그림** (`--name a-scene01-square`, 1024×1024)

```bash
python3 tools/gen_image.py "Flat vector illustration with a clean, modern look. Simple geometric shapes, smooth clean edges, no outlines, flat color fills with at most one soft shade per shape, gently rounded corners. Limited color palette of deep indigo blue, soft sky blue, warm cream, muted vermilion, sand beige and light gray. Calm, friendly, uncluttered composition with generous empty space. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. Single object spot illustration. A white passenger airplane seen from the side, climbing gently toward the upper right, with deep indigo windows and tail. One object only, large and centered, a simple silhouette that is still recognizable when shrunk to a tiny thumbnail. A solid soft sky blue background fills the entire square, with two small simple cream clouds. Pure illustration with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Plain smooth surfaces, no photorealism, no 3D rendering, no grain texture, no bright pure green, no bright pure red." --name a-scene01-square --count 6
```

**공항 장면: 배너** (`--name a-scene01-banner`, 1536×640)

```bash
python3 tools/gen_image.py "Flat vector illustration with a clean, modern look. Simple geometric shapes, smooth clean edges, no outlines, flat color fills with at most one soft shade per shape, gently rounded corners. Limited color palette of deep indigo blue, soft sky blue, warm cream, muted vermilion, sand beige and light gray. Calm, friendly, uncluttered composition with generous empty space. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. Wide panoramic scene. A quiet, bright Japanese airport arrival hall. Tall glass windows on the right show a white passenger airplane parked outside under a soft sky blue sky. In the left foreground, a single cream suitcase rides on a gray baggage carousel. Overhead signboards are plain blank deep indigo rectangles. No people. All important elements sit in the middle horizontal band of the image; the top and bottom edges show only ceiling, sky and floor. Pure illustration with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Plain smooth surfaces, no photorealism, no 3D rendering, no grain texture, no bright pure green, no bright pure red." --name a-scene01-banner --width 1536 --height 640 --count 6
```

**캐릭터: 가방 마스코트, 서 있음** (`--name a-mascot-standing`, 1024×1024)

```bash
python3 tools/gen_image.py "Flat vector illustration with a clean, modern look. Simple geometric shapes, smooth clean edges, no outlines, flat color fills with at most one soft shade per shape, gently rounded corners. Limited color palette of deep indigo blue, soft sky blue, warm cream, muted vermilion, sand beige and light gray. Calm, friendly, uncluttered composition with generous empty space. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. Character illustration, full body, centered. A small friendly mascot shaped like a rounded cream-colored hard-shell suitcase, a short deep indigo handle on top, two small black dot eyes and a tiny curved smile on the front, short stubby arms and legs, a blank muted vermilion luggage tag hanging from the handle. Standing upright, facing forward, gentle smile, arms relaxed at its sides. One character only. A solid soft sky blue background fills the entire square with a soft cream oval shadow under its feet. Pure illustration with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Plain smooth surfaces, no photorealism, no 3D rendering, no grain texture, no bright pure green, no bright pure red." --name a-mascot-standing --count 6
```

### 4.5 안 B. 리소그래프 여행 포스터

**스타일 접두어**

```
Mid-century Japanese travel poster style illustration with a risograph print look. Bold simplified shapes printed in four flat inks: deep indigo, muted vermilion, mustard yellow and off-white paper. Fine grain texture, slight ink misregistration, strong clear silhouettes, calm balanced composition.
```

**피할 요소**

```
Pure picture with no typography: no text, no title, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no stamps, no watermark, no signature, no border frame, no margin. Every sign, board, banner, curtain and lantern is completely blank. No photorealism, no 3D rendering, no bright pure green, no bright pure red.
```

**앱 아이콘** (`--name b-app-icon`, 1024×1024)

```bash
python3 tools/gen_image.py "Mid-century Japanese travel poster style illustration with a risograph print look. Bold simplified shapes printed in four flat inks: deep indigo, muted vermilion, mustard yellow and off-white paper. Fine grain texture, slight ink misregistration, strong clear silhouettes, calm balanced composition. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. App icon artwork. A solid deep indigo background fills the entire square edge to edge. In the center, one thick off-white brush stroke curves downward and finishes with a small round loop at its end, like a single handwritten pen stroke. Behind the upper right of the stroke sits a muted vermilion circle like a rising sun. The motif stays inside the central seventy percent of the square with even margins on all sides. Bold and simple, readable at a very small size. No drawn rounded corners, no drop shadow. Pure picture with no typography: no text, no title, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no stamps, no watermark, no signature, no border frame, no margin. Every sign, board, banner, curtain and lantern is completely blank. No photorealism, no 3D rendering, no bright pure green, no bright pure red." --name b-app-icon --count 6
```

**공항 장면: 배너** (`--name b-scene01-banner`, 1536×640)

```bash
python3 tools/gen_image.py "Mid-century Japanese travel poster style illustration with a risograph print look. Bold simplified shapes printed in four flat inks: deep indigo, muted vermilion, mustard yellow and off-white paper. Fine grain texture, slight ink misregistration, strong clear silhouettes, calm balanced composition. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. Wide panoramic scene. A passenger airplane descending over a calm bay toward a Japanese airport runway, a distant mountain silhouette and a large pale sun behind it, the airport terminal as a long low building in the foreground. No people. All important elements sit in the middle horizontal band of the image; the top and bottom edges show only sky and ground. Pure picture with no typography: no text, no title, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no stamps, no watermark, no signature, no border frame, no margin. Every sign, board, banner, curtain and lantern is completely blank. No photorealism, no 3D rendering, no bright pure green, no bright pure red." --name b-scene01-banner --width 1536 --height 640 --count 6
```

공항 정사각 그림은 안 A의 본문("Single object spot illustration. A white passenger airplane …")을 그대로 쓰고 접두어와 피할 요소만 안 B의 것으로 바꾼다.

**캐릭터: 가방 마스코트, 서 있음** (`--name b-mascot-standing`, 1024×1024)

```bash
python3 tools/gen_image.py "Mid-century Japanese travel poster style illustration with a risograph print look. Bold simplified shapes printed in four flat inks: deep indigo, muted vermilion, mustard yellow and off-white paper. Fine grain texture, slight ink misregistration, strong clear silhouettes, calm balanced composition. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. Character illustration, full body, centered. A small friendly mascot shaped like a rounded cream-colored hard-shell suitcase, a short deep indigo handle on top, two small black dot eyes and a tiny curved smile on the front, short stubby arms and legs, a blank muted vermilion luggage tag hanging from the handle. Standing upright, facing forward, gentle smile, arms relaxed at its sides. One character only. A solid off-white paper background fills the entire square. Pure picture with no typography: no text, no title, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no stamps, no watermark, no signature, no border frame, no margin. Every sign, board, banner, curtain and lantern is completely blank. No photorealism, no 3D rendering, no bright pure green, no bright pure red." --name b-mascot-standing --count 6
```

### 4.6 안 C. 과슈·수채 그림책

**스타일 접두어**

```
Soft gouache and watercolor picture book illustration. Hand-painted look with gentle visible brush texture and softly blended edges. Muted calm colors: dusty indigo, pale sky blue, warm cream, soft vermilion, sand beige and pale sage. Warm late afternoon light, cozy and quiet mood, simple shapes.
```

**피할 요소**

```
Pure painting with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Background color fills the whole canvas, no white paper border, no photorealism, no 3D rendering, no bright pure green, no bright pure red.
```

**앱 아이콘** (`--name c-app-icon`, 1024×1024)

```bash
python3 tools/gen_image.py "Soft gouache and watercolor picture book illustration. Hand-painted look with gentle visible brush texture and softly blended edges. Muted calm colors: dusty indigo, pale sky blue, warm cream, soft vermilion, sand beige and pale sage. Warm late afternoon light, cozy and quiet mood, simple shapes. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. App icon artwork. A solid dusty indigo background fills the entire square edge to edge. In the center, one thick warm cream brush stroke curves downward and finishes with a small round loop at its end, like a single handwritten pen stroke. Behind the upper right of the stroke sits a soft vermilion circle like a rising sun. The motif stays inside the central seventy percent of the square with even margins on all sides. Bold and simple, readable at a very small size. No drawn rounded corners, no drop shadow. Pure painting with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Background color fills the whole canvas, no white paper border, no photorealism, no 3D rendering, no bright pure green, no bright pure red." --name c-app-icon --count 6
```

**공항 장면: 배너** (`--name c-scene01-banner`, 1536×640)

```bash
python3 tools/gen_image.py "Soft gouache and watercolor picture book illustration. Hand-painted look with gentle visible brush texture and softly blended edges. Muted calm colors: dusty indigo, pale sky blue, warm cream, soft vermilion, sand beige and pale sage. Warm late afternoon light, cozy and quiet mood, simple shapes. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. Wide panoramic scene. A quiet Japanese airport arrival hall in warm afternoon light. Tall glass windows on the right show a white passenger airplane parked outside under a pale sky. In the left foreground, a single cream suitcase rides on a baggage carousel. Overhead signboards are plain blank dusty indigo rectangles. No people. All important elements sit in the middle horizontal band of the image; the top and bottom edges show only ceiling, sky and floor. Pure painting with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Background color fills the whole canvas, no white paper border, no photorealism, no 3D rendering, no bright pure green, no bright pure red." --name c-scene01-banner --width 1536 --height 640 --count 6
```

공항 정사각 그림은 안 A의 본문을 그대로 쓰고 접두어와 피할 요소만 안 C의 것으로 바꾼다.

**캐릭터: 가방 마스코트, 서 있음** (`--name c-mascot-standing`, 1024×1024)

```bash
python3 tools/gen_image.py "Soft gouache and watercolor picture book illustration. Hand-painted look with gentle visible brush texture and softly blended edges. Muted calm colors: dusty indigo, pale sky blue, warm cream, soft vermilion, sand beige and pale sage. Warm late afternoon light, cozy and quiet mood, simple shapes. The artwork belongs to a gentle companion for a first trip to Japan. It captures the quiet excitement of arriving somewhere new and slowly starting to feel at home: curious, calm, welcoming and hopeful. Everyday travel moments seen at the eye level of one traveler, small and personal rather than grand or touristy. One clear idea per image, easy to take in at a glance during a short pause on the go. Character illustration, full body, centered. A small friendly mascot shaped like a rounded cream-colored hard-shell suitcase, a short deep indigo handle on top, two small black dot eyes and a tiny curved smile on the front, short stubby arms and legs, a blank muted vermilion luggage tag hanging from the handle. Standing upright, facing forward, gentle smile, arms relaxed at its sides. One character only. A solid pale sky blue background fills the entire square. Pure painting with no writing anywhere: no text, no letters, no numbers, no Japanese characters, no Korean characters, no logos, no watermark, no signature. Every sign, board, curtain and lantern is completely blank. Background color fills the whole canvas, no white paper border, no photorealism, no 3D rendering, no bright pure green, no bright pure red." --name c-mascot-standing --count 6
```

### 4.7 나머지 장면의 본문 (스타일 공통)

접두어와 피할 요소 사이에 넣는 본문이다. 공항(장면 1)은 위의 예시를 쓴다.

**정사각 그림** (1024×1024). 모든 장면에서 첫 문장과 끝 문장은 공항과 같다.

```
Single object spot illustration. <대상>. One object only, large and centered, a simple silhouette that is still recognizable when shrunk to a tiny thumbnail. A solid <바탕> background fills the entire square.
```

| 장면 | `<대상>` | `<바탕>` |
|---|---|---|
| 2 역 | The front of a Japanese commuter train seen straight on, with a light gray body, a deep indigo stripe and two round headlights, its destination display blank | warm cream |
| 3 거리 | A Japanese pedestrian crossing signal on a gray pole with a walking figure light, next to a simple street lamp | soft sky blue |
| 4 밥집 | A steaming bowl of udon noodles in a deep indigo bowl with a pair of wooden chopsticks resting on top | warm cream |
| 5 신사 | A single muted vermilion torii gate standing on a small patch of sand-colored ground | soft sky blue |
| 6 축제 | A single glowing round paper lantern hanging from a short wooden rod, the lantern surface completely blank | deep indigo night |
| 7 온천 | A wooden bath bucket with a folded cream towel on its rim, soft steam rising above | warm cream |
| 8 료칸 | A low wooden table on a tatami mat with a small teapot and one teacup, soft steam rising from the cup | warm cream |

**배너** (1536×640). 모든 장면에서 첫 문장과 끝 문장은 공항과 같다.

```
Wide panoramic scene. <풍경>. All important elements sit in the middle horizontal band of the image; the top and bottom edges show only sky, ceiling or ground.
```

| 장면 | `<풍경>` |
|---|---|
| 2 역 | A clean Japanese train platform with a commuter train pulling in on the right and a row of ticket gates on the left. The station name board and the departure display are plain blank panels. No people |
| 3 거리 | A narrow Japanese shopping street with small two-story shops, a vending machine, a pedestrian crossing in the foreground and power lines overhead. Every shop sign is a blank colored panel and the road surface has no painted markings. No people |
| 4 밥집 | The counter of a small Japanese noodle shop with steaming bowls on the counter and a short split curtain hanging over the entrance on the left. The curtain and the menu boards on the wall are completely blank. No people |
| 5 신사 | A stone-paved approach to a small Japanese shrine with a muted vermilion torii gate, two stone lanterns and a wooden offering box in front of the shrine hall. The offering box and every banner are completely blank. No people |
| 6 축제 | A Japanese summer festival street at dusk with food stalls on both sides and rows of glowing round paper lanterns strung overhead. A few small people seen only from behind as simple silhouettes. Every lantern and stall awning is completely blank |
| 7 온천 | An outdoor rock hot spring bath with soft steam rising, a wooden bamboo fence behind it and a short split curtain at a small wooden changing hut on the left. The curtain is completely blank. No people |
| 8 료칸 | A quiet Japanese inn room with tatami mats, a folded futon, a low table with tea, and open sliding paper doors showing a small garden. The hanging scroll on the wall is plain and blank. No people |

캐릭터 안 2(여행자)를 고르면 배너의 "No people"을 지우고 그 자리에 2번 절의 고정 묘사와 그 장면에서의 동작(예: `walking toward the windows pulling a suitcase`)을 넣는다. 축제 배너에서는 "A few small people seen only from behind" 문장을 그대로 두고 여행자를 그 앞에 넣는다.

**그 밖의 그림** (1024×1024)

| ID | 본문 |
|---|---|
| `hiragana-complete` | Single scene spot illustration. A view from a Japanese inn window at sunrise toward soft layered mountains, with a packed cream suitcase standing beside the window. A solid warm cream background fills the entire square. |
| `scene-placeholder` | Single object spot illustration. A folded paper travel map, its surface showing only simple blank colored shapes and dotted lines with no labels. One object only, large and centered. A solid light gray background fills the entire square. |

**캐릭터 포즈** (안 3, 1024×1024). 서 있는 포즈는 4.4에 있다. 나머지는 본문의 포즈 문장만 바꾼다.

| ID | 포즈 문장 (고정 묘사 바로 뒤에 넣음) |
|---|---|
| `mascot-wave` | Standing, facing forward, waving one hand high, gentle smile. |
| `mascot-rest` | Sitting on the ground with legs stretched out, eyes closed in two small curved lines, calm resting expression. |
| `mascot-map` | Standing, holding open a folded paper map with both hands, the map showing only blank colored shapes with no labels, curious smile. |
