# 단어 그림 작업 파일

학습 단어 그림을 로컬 이미지 모델(ComfyUI, Z-Image Turbo)로 그리기 위한 작업 묶음이다. 어떤 단어를 무엇으로 그리는지는 [word-images.md](../../content/word-images.md)가 기준이고, 이 문서는 만드는 방법과 고른 결과만 적는다.

## 1. 화풍

리워드 아이템과 같다. [item-art/brief.md](../item-art/brief.md) 1번(화풍, 1.1 색, 1.2 그림 속 가나)과 3.1(Z-Image용 프롬프트)을 따른다. 슬롯 자리(targetBox, 쥐는 점)는 따르지 않는다.

- 프롬프트는 `tools/gen_item_art.py`의 `STYLE` + `PALETTE` + `Subject: ` + 단어별 Subject + `OBJECT_RULES`로 조립한다. 공통 문장을 고치면 아이템 그림에도 같이 적용된다.
- `word-kutsuonuide`, `word-oheya`만 `OBJECT_RULES`에서 "no floor"를 뺀다(바닥·다다미가 뜻의 일부).
- 움직일 부분(김, 가쓰오부시 등)은 정지 그림에 그리지 않는다(word-images.md 1번).

## 2. 파일

| 위치 | 내용 |
|---|---|
| `tools/word_art.json` | 단어 목록(이름, 가나, 우선순위, Subject, 복사 원본). word-images.md 2·3번을 옮긴 것. 표가 바뀌면 함께 고친다 |
| `source/candidates/word-{이름}_{시드}.png`, `.json` | 생성 후보(옅은 회색 바탕)와 프롬프트·시드. 커밋하지 않는다(.gitignore) |
| `source/candidates/cut/word-{이름}_{시드}.png` | 바탕을 지운 투명본(`tools/remove_bg.py`) |
| `source/word-{이름}.png`, `.json` | 고른 한 장(투명 PNG 1024×1024). 사람이 후보에서 골라 옮긴다 |

- 이름은 `word-{로마자}` (word-images.md 1번).
- 생성하지 않고 복사하는 단어: `word-tonkatsu`, `word-kitsune`(item-art/source에서), `word-hinoki`(`word-ofuro`를 고른 뒤 그 그림을 복사).
- 이번 배치에서 뺀 것: `word-yu`의 ゆ 합성(노렌 그림만 만든다. 고른 뒤 `tools/place_word_art.py`가 그림의 빈 크림색 원을 찾아 KanjiVG 획으로 합성한다. 좌표를 적지 않으므로 다시 그려도 그대로 된다), `word-okame`(고명 구성 확인 전이라 `word_art.json`에 `hold`. 2026-11-16 docs/research/okame-toppings.md로 hold를 지우고 3차 배치에서 그림, 5.3).

## 3. 생성

```bash
.venv/bin/python tools/gen_word_art.py --priority 1        # 생성 26장 + 복사 2
.venv/bin/python tools/gen_word_art.py --priority 2        # 생성 14장 + 복사 1(word-ofuro를 고른 뒤)
.venv/bin/python tools/gen_word_art.py --only word-sushi word-ika --count 3 --seed 100
.venv/bin/python tools/gen_word_art.py --priority 1 --dry-run   # 프롬프트만 출력
```

- 한 번에 한 장씩. 이 Mac에서 1024px 한 장에 3.5~5분, ComfyUI 큐를 다른 작업과 같이 쓰면 더 걸린다.
- 후보가 이미 `--count`장 있는 단어는 건너뛰므로, 끊기면 같은 명령을 다시 돌린다.
- 한 장에 1800초가 넘으면 그 단어를 건너뛰고 prompt_id를 출력한다. ComfyUI는 그 그림을 끝까지 만들므로 `/history/<prompt_id>`에서 꺼내 `word-{이름}_{시드}.png`로 저장하면 된다.

## 4. 진행률

```bash
python3 .claude/skills/image-progress/progress.py --dir docs/design/word-art/source/candidates \
  --expect word-sushi:1 word-ika:1 word-tako:1 word-maguro:1 word-katsudon:1 word-hirekatsu:1 \
  word-gohan:1 word-udon:1 word-soba:1 word-zaru:1 word-eki:1 word-otsuri:1 word-kippuuriba:1 \
  word-omamori:1 word-omikuji:1 word-takoyaki:1 word-ringoame:1 word-yakitori:1 word-tsukune:1 \
  word-onigiri:1 word-yu:1 word-onsen:1 word-yukata:1 word-houjicha:1 word-ofuro:1 word-futon:1
```

위는 우선순위 1(생성 26장, `--count 1`)이다. 우선순위 2는 `word-ikura word-ebi word-inari word-oroshi word-wakame word-tanuki word-noriba word-omatsuri word-yakisoba word-kawa word-shiitake word-uzura word-kutsuonuide word-oheya`.

## 5. 고른 그림

확인할 것: 투명 바탕, 글자·숫자 없음, 금지 색(초록, 분홍빨강)이 넓게 없음, 외곽선 굵기가 기리와 비슷함, 김 등 움직일 부분이 그려져 있지 않음.

비교 시트: `source/contact-sheet.png` (`tools/word_art_sheet.py --priority 1`. 투명본을 푸른 바둑판 위에 놓아 남은 바탕 테가 보인다).

판정 기준: 기리 화풍(굵은 진갈색 외곽선, 평평한 색), word-images.md의 Subject와 맞는지, 글자·얼굴·엉뚱한 사물이 없는지, 바탕 제거가 깨끗한지, 여행자가 현지에서 알아볼 모습인지. 애매하면 다시 그림.

### 5.1 우선순위 1 (2026-11-15, 후보 26장, 단어당 1장)

| 파일 | 후보(시드) | 판정 | 이유 |
|---|---|---|---|
| word-sushi | 20261115 | 통과 | 참치·달걀 초밥 두 점과 게타. 바탕 깨끗 |
| word-ika | 716365333 | 통과 | 칼집 낸 흰 오징어 한 점 |
| word-tako | 716365333 | 다시 그림 | 윗면이 하늘색·보라 얼룩이라 문어로 안 보인다. 빨판도 없음 |
| word-maguro | 716365333 | 다시 그림 | 연한 주황 살에 흰 지방 줄무늬라 연어로 읽힌다 |
| word-katsudon | 716365333 | 통과(보정) | 덮밥으로 잘 읽힌다. 밥 위의 색 점 5개(초록·주황·분홍·보라·하늘)는 엉뚱한 것이라 밥 색으로 덮었다(`source/word-katsudon.json`의 `selected.retouch`) |
| word-hirekatsu | 716365333 | 다시 그림 | 둥근 빵·만두처럼 보인다. 왼쪽 위 조각은 흰 바탕에 하늘색·연두 줄 |
| word-gohan | 716365333 | 통과 | 남색 공기에 밥. 바닥 그림자는 바탕 지우기에서 빠짐 |
| word-udon | 716365333 | 통과 | 굵은 흰 면과 국물. 면이 소용돌이 모양이지만 우동으로 읽힌다. 스티커 흰 테는 지워짐 |
| word-soba | 716365333 | 다시 그림 | 면 위에 노랑·보라·분홍·주황 공 모양 고명. Subject에 없는 것 |
| word-zaru | 716365333 | 다시 그림 | 채반 뒤에 남색·크림·하늘색 공 세 개. 면도 덩어리처럼 보인다 |
| word-eki | 716365333 | 다시 그림 | 역이 아니라 단층 집·가게로 보인다(시계가 작은 점). 스티커 흰 테 부스러기가 남음 |
| word-otsuri | 716365333 | 다시 그림 | 구멍 난 동전이 도넛처럼 보이고, 뒤에 Subject에 없는 보라 동전 |
| word-kippuuriba | 716365333 | 다시 그림 | 세로로 긴 작은 기계에 다리가 달려 휴대 게임기·작은 냉장고처럼 보인다. 발매기로 알아보기 어렵다 |
| word-omamori | 716365333 | 다시 그림 | 끈 묶은 자루(복주머니) 모양. 평평한 직사각 부적이 아니다. 스티커 테 부스러기 |
| word-omikuji | 716365333 | 다시 그림 | 종이 대신 색 공 여덟 개와 흰 띠. 제비로 안 보인다 |
| word-takoyaki | 716365333 | 다시 그림 | 공이 흰색·남색·하늘색·주황·노랑·보라로 제각각. 다코야키가 아니라 색 공 |
| word-ringoame | 716365333 | 통과 | 막대에 꽂은 빨간 사과. 잎(작은 초록)은 허용 범위 |
| word-yakitori | 716365333 | 다시 그림 | 꼬치 조각이 크림·노랑·분홍·주황·보라·하늘색 무지개 |
| word-tsukune | 716365333 | 다시 그림 | 길쭉한 경단 하나가 아니라 둥근 경단 세 개(당고처럼 보임)와 남색 점. 테 부스러기 |
| word-onigiri | 716365333 | 다시 그림 | 얼굴(눈, 입, 볼)이 있다. 김도 붙어 있음(Subject는 김 없음) |
| word-yu | 716365333 | 다시 그림 | 노렌 한쪽 폭이 하늘색, 아랫단이 주황·노랑·초록·분홍·보라 무지개. 원이 가운데가 아닌 왼쪽 폭에 있다. ゆ 합성 자체는 이 후보로 시험해 동작을 확인했다 |
| word-onsen | 716365333 | 통과 | 둥근 돌 테두리와 하늘색 물. 김·물결을 얹으면 온천으로 읽힌다 |
| word-yukata | 716365333 | 통과 | 옷걸이에 건 흰 유카타, 남색 깃, 주황 띠 |
| word-houjicha | 716365333 | 다시 그림 | 손잡이가 달린 찻잔(서양식 컵). 유노미가 아니다 |
| word-ofuro | 716365333 | 통과 | 나무 욕조와 바가지. ひのき도 이 그림을 쓴다 |
| word-futon | 716365333 | 다시 그림 | 다리 달린 침대 틀 위의 이불이라 서양식 침대로 보인다 |

통과 9장(katsudon 보정 1장 포함), 다시 그림 17장. 통과한 그림은 `source/word-{이름}.png`(투명 1024px)와 `.json`(프롬프트, 시드, `selected`)으로 두었다.

다시 그릴 17장의 Subject는 `tools/word_art.json`에 고쳐 두었다(색이 섞이는 문제는 부분마다 색을 적고 "no other colors", "no balls"를 붙였다. 모양이 틀린 것은 틀린 모양을 직접 금지했다). docs/content/word-images.md의 Subject 열은 아직 옛 문장이다.

- 다시 돌릴 때: `gen_word_art.py`는 후보가 `--count`장 있으면 건너뛰므로 `--only word-tako ... --count 2`처럼 장수를 올리거나 옛 후보를 옮긴 뒤 돌린다.
- 무지개색은 공통 PALETTE 문장(색 이름 10개)에서 오는 것으로 보인다(아이템 はちまき와 같은 현상, item-art/brief.md 3.1). onigiri의 얼굴은 STYLE의 "kawaii"가 원인일 수 있다. 공통 문장은 아이템 그림과 같이 쓰므로 고치지 않았다.

### 5.2 2차 검수 (2026-11-15, developer)

1차에서 다시 그린 17장(Subject 고침)과 우선순위 2 배치, 다시 그린 단어를 같은 기준으로 봤다. PM의 1차 의견은 참고만 하고 그림마다 직접 열어 판정했다.

다듬기: 통과한 후보는 `tools/clean_word_art.py`가 `tools/word_art_clean.json`의 설정대로 다듬어 `source/word-{이름}.png`로 확정한다. 하는 일은 셋이다.

- 색 점 자동 지우기: 채도 0.55·밝기 0.45 이상이고 지름이 그림 변의 4.5% 이하인 둥근 얼룩(빨강·초록·파랑·보라·분홍·노랑, 주황 8~45°는 음식 색이라 뺀다). 둘레 색과 비슷한 조각은 건너뛰고, 외곽선(어두운 픽셀)은 건드리지 않고 가장 가까운 면 색으로 메운다. 파 고리(soba 약 7%)·아오노리(작고 어두움)·와사비 같은 정상 부분은 크기·밝기 조건에서 빠지고, 필요하면 `keep`으로 지킨다.
- 좌표 메우기: 자동 범위를 넘는 큰 얼룩(tako 초록 원 약 9%, tsukune 초록 원·빨간 반달), 소스 색과 가까운 주황빨강 점(takoyaki), 채도 낮은 점(inari)은 `fill`/`paint` 좌표로 메운다.
- 스티커 흰 테 지우기(`rim`): 투명 바탕에서 시작해 밝고 채도 낮은 픽셀만 지운다.
- 전후 비교: `build/word-art-clean/{이름}.png`(왼쪽 원본, 지운 점은 빨간 원). 확정한 그림의 `.json`의 `selected.retouch`에 한 일을 적는다.

판정표 (그림이 있는 단어 43개 기준. 1차에 통과해 그대로 둔 단어는 "1차 통과"):

| 파일 | 고른 후보(시드) | 판정 | 이유와 손질 |
|---|---|---|---|
| word-sushi | 20261115 | 1차 통과 | 그대로 |
| word-ika | 716365333 | 1차 통과 | 그대로 |
| word-tako | 1129190929 | 통과(손질) | 빨판 달린 문어 살로 읽힌다. 윗면의 큰 초록 원(약 9%)을 좌표로 메우고 흰 테를 지움 |
| word-maguro | 1496564124 | 통과(손질) | 이번 후보도 연한 살에 흰 줄이라 연어로 읽혔다. 흰 줄을 살 색으로 메우고 살 색을 붉은 참치 색으로 바꿈(`stripes`, `tint`). 모양은 그대로. 1129190929는 같은 문제로 탈락 |
| word-ikura | 977337586 | 통과 | 김 띠 두른 군함에 연어알 |
| word-ebi | 977337586 | 통과 | 줄무늬 새우 초밥 |
| word-inari | 977337586 | 통과(손질) | 밥 위 옅은 파랑 점 2개·살구색 점, 유부 옆 느낌표 모양 자국을 메움 |
| word-tonkatsu | 1574898232 | 통과(새로) | 접시에 썰어 담은 돈카츠와 양배추 채. 아이템 그림 복사본(젓가락이 잘려 보임)을 바꿈. 양배추(연두)는 keep으로 지킴 |
| word-katsudon | 716365333 | 1차 통과 | 그대로 |
| word-hirekatsu | 1574898232 | 통과(다시 그림 1회) | 빵가루 울퉁불퉁한 외곽선의 둥근 안심 세 덩이와 자른 단면. Subject를 빵가루 외곽선 위주로 다시 씀. 1129190929는 빵처럼 보여 탈락 |
| word-oroshi | 1574898232 | 통과(다시 그림 1회) | 썬 돈가스 위 간 무와 파. 1936180909는 팬케이크처럼 보여 탈락(977337586은 PM 탈락) |
| word-gohan | 716365333 | 1차 통과 | 그대로 |
| word-udon | 716365333 | 1차 통과 | 그대로 |
| word-soba | 2070755637 | 통과(손질) | 노랑·보라·빨강 점 3개 자동으로 지움. 파 고리 3개는 남김 |
| word-kitsune | (아이템 복사) | 1차 통과 | 그대로 |
| word-wakame | 977337586 | 통과 | 우동 위 미역 |
| word-tanuki | 1936180909 | 통과(손질) | 튀김 부스러기 사이 빨강·자홍·연두 점을 지움. 파 고리는 keep |
| word-zaru | 2070755637 | 통과(손질) | 김 가닥 가운데의 보라·파랑 점과 끝의 초록 점은 김 외곽선 색으로 칠함, 빨강 점은 자동으로 메움 |
| word-eki | 2070755637 | 통과(손질) | 지붕·시계·선로가 있는 역 건물. 스티커 테 부스러기는 배치에서 지워짐 |
| word-otsuri | 1496564124 | 통과 | 두께가 보이는 동전 세 개와 거스름 접시. 2070755637은 달걀처럼 보여 탈락 |
| word-kippuuriba | 2070755637 | 통과 | 화면·동전 넣는 곳·표 나오는 곳이 있는 발매기. Subject보다 세로로 길지만(가로가 더 넓게 적었음) 화면과 투입구로 기계 종류가 드러나 받아들임 |
| word-noriba | 2124767904 | 통과(다시 그림 1회) | 전철 문과 노란 점자 블록이 있는 승강장 끝. 1936180909는 전철 정면 그림(초록 넓음)이라 "전철"로 읽혀 탈락 |
| word-omamori | 2070755637 | 통과 | 매듭 끈 달린 납작한 부적. 흰 테 지움 |
| word-omikuji | 1496564125 | 통과 | 막대에 리본 매듭으로 묶은 흰 종이 일곱 장. 1496564124는 매듭이 작아 흰 천처럼 보였고, 2070755637은 색 공 |
| word-takoyaki | 2070755637 | 통과(손질) | 공 위 색 점 6개 자동, 주황빨강 점 2개 좌표로 메움. 아오노리(작은 진초록)는 남김 |
| word-omatsuri | 1936180909 | 통과 | 위아래 크림색 테의 빨간 초롱 |
| word-yakisoba | 1936180909 | 통과(손질) | 흰 종이 접시의 볶음면, 생강·양배추. 진갈색 원 안의 청록·자홍 점을 소스 색으로 칠함(갈색 원은 고기처럼 남음) |
| word-ringoame | 716365333 | 1차 통과 | 그대로 |
| word-yakitori | 2070755637 | 통과 | 같은 색 닭고기 네 조각 꼬치. 흰 테 지움 |
| word-tsukune | 2070755637 | 통과(손질) | 길쭉한 경단 하나. 보라 점 자동, 초록 원과 석쇠 자국 밑 빨간 반달은 좌표로 메움 |
| word-kawa | 1936180909 | 통과(손질) | 물결 모양 닭껍질 꼬치. 빨강·보라 점 자동, 초록·노랑 점 좌표 |
| word-shiitake | 1936180909 | 통과 | 십자 칼집 표고 갓. 막대가 둘로 갈라진 모양이지만 표고 꼬치로 읽힘 |
| word-uzura | 1077898383 | 통과(다시 그림 1회) | 맨 위 알을 잘라 노른자를 보인 메추리알 꼬치. 1936180909는 흰 공 세 개라 당고로 읽혀 탈락 |
| word-onigiri | 1496564124 | 통과(다시 그림 1회) | 석쇠 자국 있는 노릇한 삼각 구운 오니기리. 면 무늬가 많아 평평한 색은 아니지만 모양으로 알아봄. 1496564125는 볶음밥 같은 알갱이 무늬, 2070755637은 볶음밥·색 점 |
| word-yu | 2070755637 | 통과 | 한 색 남색 노렌, 가운데 위 빈 원에 ゆ 합성. 흰 테 지움 |
| word-onsen | 716365333 | 1차 통과 | 그대로 |
| word-yukata | 716365333 | 1차 통과 | 그대로 |
| word-kutsuonuide | 1936180909 | 통과(손질) | 돌바닥의 운동화와 나무 단 위 슬리퍼. 운동화 초록을 남색으로 바꿈 |
| word-ofuro (+hinoki) | 716365333 | 1차 통과 | 그대로. ひのき도 같은 그림 |
| word-houjicha | 2070755637 | 통과 | 손잡이 없는 원통 유노미. 흰 테 지움 |
| word-oheya | 1936180909 | 통과 | 다다미 위 낮은 상, 찻주전자·찻잔, 방석 두 장. 흰 테 지움 |
| word-futon | 2070755637 | 통과 | 다리 없이 바닥에 편 이불 |

정리: 그림이 필요한 44개 단어 가운데 42개 파일(ひのき는 word-ofuro 공유)이 앱에 들어갔다. 빈 자리는 word-okame 하나뿐이다(고명 구성 확인 전이라 `hold`, 그리지 않음). 다시 그리기는 단어당 1회로 끝났다(hirekatsu, oroshi, noriba, uzura, tonkatsu 교체). 2회째로 넘어간 단어는 없다.

- 비교 시트: `source/contact-sheet-2.png` (앱에 들어간 600px 그림 42장, 푸른 바둑판 위).
- 생성 대기: ComfyUI 큐가 길어 `gen_word_art.py`의 1800초 제한에 걸린 그림이 있었다. 그 그림은 ComfyUI가 끝까지 만들므로 `/history`에서 프롬프트의 Subject로 단어를 찾아 같은 이름 규칙으로 저장했다(json의 `harvestedFrom`에 prompt_id). 우선순위 2 배치(8:44 시작)의 그림은 PM이 금지 문구를 빼기 전의 공통 문장으로 그려졌다.
- 받아들인 약점: onigiri는 면 무늬가 많고, kippuuriba는 Subject보다 세로로 길고, omikuji는 가로로 길어 176pt에서 종이가 작다. 다시 그릴 때 이 셋부터 본다.

### 5.3 3차 배치: 그림 없던 단어 채우기 (2026-11-16, developer)

사용자 결정("그림 없는 단어도 전부 채워", PLAN.md 단어 그림 행)으로 우선순위 3의 16개와 보류였던 word-okame를 그렸다. 방식은 word-images.md 3.3(A 표지판 빈 판 + 글자 합성, B 부위·구성, C 장면의 물건). 생성·다듬기·배치 절차는 5.2와 같다.

- 생성: `gen_word_art.py --only ... --count 1 --seed 20261116`(17장) 뒤 다시 그림. 이 Mac에서 한 장 3~23분(ComfyUI 큐를 같이 써서 들쭉날쭉).
- **같은 시드는 같은 구도가 된다.** 꼬치 셋(mune, sasami, nankotsu)을 같은 시드로 그렸더니 덩이 세~다섯 개가 붙은 같은 실루엣이 나와 서로 구분되지 않았다. 다시 그릴 때는 단어마다 시드를 달리하고 Subject에서 모양(비스듬한 한 덩이, 사이가 뜬 조각)을 바꿨다. 비슷한 대상 여럿을 그릴 때는 처음부터 시드를 단어마다 다르게 준다.
- 글자 합성(방식 A): 모델에는 글자 없는 빈 판만 그리게 했고(7장 모두 판에 글자·무늬 없이 나옴), `tools/place_word_art.py`의 `KANA_IN_ART`에 판 색(HSV 범위)을 적으면 그 색 칸으로만 된 가장 넓은 사각형을 찾아 가운데에 KanjiVG 획으로 한 줄을 놓는다. 글자 칸은 판 높이·너비의 0.9, 칸 겹침 0.8, 획 굵기 11/109(아이템 간판 9/109보다 굵게). 세로 제비 종이(atari, hazure)는 판이 좁아 겹침 0.74·0.98로 키웠다.
- 탁점(で, ぐ, ず): 앱 획 데이터는 기본 46자뿐이라 `place_item_art.kana_glyph`가 바탕 글자(て, く, す)를 0.86배로 왼쪽 아래에 줄이고 오른쪽 위에 짧은 두 획을 더해 그린다. 湯은 획 데이터가 없어 ぬる湯 팻말에는 ぬる만 넣었다.
- 획 이음매: 꺾이는 점마다 원을 찍어 선 이음매의 밝은 실금을 없앴다(`kana_glyph`, ゆ 노렌과 아이템 간판에도 같이 적용된다. 다시 배치하면 바뀐다).

판정표 (17개):

| 파일 | 고른 후보(시드) | 방식 | 판정 | 이유와 손질 |
|---|---|---|---|---|
| word-deguchi | 20261116 | A | 통과 | 노란 빈 판(막대 둘). でぐち 진갈색 합성. 흰 테 지움 |
| word-iriguchi | 20261116 | A | 통과 | 남색 빈 판. いりぐち 크림색 합성. でぐち와 판 색으로 구분 |
| word-norikae | 1116102 | A | 통과(다시 그림 1회) | 천장 막대에 매단 가로로 긴 흰 판, 아래 주황 띠. 20261116은 정사각에 가까운 판 + 위 띠라 달력·메모장으로 읽혀 탈락 |
| word-kochira | 20261116 | A | 통과 | 오른쪽을 가리키는 화살표 모양 나무 판과 기둥. 나뭇결 줄은 남김(줄을 메우면 기둥이 얼룩짐) |
| word-atari | 20261116 | A | 통과 | 붉은 테 세로 종이. 무늬 없는 카드라 "제비"다움은 글자에 기댄다. 흰 스티커 테 지움 |
| word-hazure | 20261116 | A | 통과 | atari와 같은 모양, 회청 테. 테 색과 글자로 구분 |
| word-nuruyu | 20261116 | A | 통과 | 돌 테 탕 앞의 나무 팻말에 ぬる. 팻말이 앞이라 word-onsen과 구분 |
| word-mune | 20261116 | B | 통과 | 크림색 큰 살 덩이 셋과 연한 석쇠 자국. 갈색 소스의 yakitori와 색으로 구분. 덩이가 붙어 마시멜로 꼬치처럼도 보이는 약점 |
| word-sasami | 3301 | B | 통과(다시 그림 2회) | 비스듬한 꼬치에 잎 모양 흰 살 한 덩이와 와사비(keep). 20261116, 1116102는 mune와 같은 덩이 셋 실루엣이라 탈락 |
| word-nankotsu | 7703 | B | 통과(다시 그림 1회) | 사이로 꼬챙이가 보이는 각진 흰 조각 다섯. 삼각이라기보다 각진 조각. 20261116은 mune와 같은 큰 덩이 실루엣이라 탈락 |
| word-kake | 20261116 | B | 통과 | 크림색 그릇에 고명 없는 소바와 국물. 김 Lottie(word_motion.json, 국물 뒤쪽 끝 0.41) |
| word-okame | 20261116 | B | 통과 | docs/research/okame-toppings.md의 Subject 초안 그대로. 가마보코가 한 쌍이 아니라 넷, 면은 고명에 가려 안 보임. 나루토 소용돌이·시금치는 keep. 김 Lottie |
| word-okawari | 20261116 | C | 통과 | 밥알 셋 남은 빈 남색 공기와 밥주걱. 주걱이 숟가락처럼도 보이고, "더 달라"는 뜻은 그림만으로 드러나지 않아 기리 설명에 기댄다 |
| word-omairi | 20261116 | C | 통과(약점) | 새전함, 들보의 방울, 홍백 꼰 줄. 방울이 둥근 스즈가 아니라 종 모양. 5504(둥근 스즈로 다시 그림)는 흔드는 줄이 짧게 사라져 공 달린 막대처럼 보여 탈락, 처음 그림 유지 |
| word-enmusubi | 20261116 | C | 통과 | 붉은 끈의 하트 모양 나무 에마. 지붕 모양이 없어 하트 나무 장식으로도 보인다 |
| word-youkoso | 20261116 | C | 통과 | 갈색 세 폭 노렌, 문틀, 옆 초롱(글자 없음). 노렌 아래 흰 띠(갇힌 스티커 테)는 안쪽 빛처럼 보여 둠 |
| word-omotenashi | 20261116 | C | 통과 | 칠 쟁반 위 유노미와 연분홍 화과자(keep). 정지 그림(김은 word-houjicha와 겹쳐 뺌) |

정리: 17개 모두 앱에 들어갔고 비운 단어는 없다. 단어 60개 모두 `art`가 있고 그림이 있다. 다시 그리기 5장(norikae 1, sasami 2, nankotsu 1, omairi 1. omairi는 처음 그림 유지).

- 비교 시트: `source/contact-sheet-3.png` (`tools/word_art_sheet.py --placed --only ...`, 앱에 들어간 600px 그림, 합성 글자 포함).
- 시간 제한에 걸린 그림은 없었다. 다시 그리기 중 생성 도구를 멈춘 사이 큐에 남은 sasami 1116102는 `/history`에서 꺼냈다(json의 `harvestedFrom`).
- 받아들인 약점: atari·hazure는 무늬 없는 카드, okawari·enmusubi·omairi는 그림만으로 뜻이 약하고, nankotsu는 가늘어 176pt에서 작다. 다시 그릴 때 omairi(둥근 스즈 + 긴 줄)부터 본다.

### 5.4 まんじゅう 추가 (2026-11-30, developer)

히라가나 요음 카드(8b)의 예 단어로 まんじゅう를 더했다(hiragana-allocation.md 11.5). 리워드 아이템 `manjuu`(머리, 돔 하나)의 원본은 다시 쓰지 않고 따로 그렸다: word-images.md 4.1 규칙 2·PLAN.md 3번 "아이템 그림은 단어 그림과 따로 그린다".

| 파일 | 후보(시드) | 판정 | 이유와 손질 |
|---|---|---|---|
| word-manjuu | 20261130 | 통과 | 나무 쟁반 위 만주 셋과 반으로 가른 하나(팥소). 글자·도장·얼굴 없음. dots·rim(흰 테 25px 지움). 빵 윗면에 옅은 그러데이션이 남음 |
| word-manjuu | 20261131 | 탈락 | 뒤 만주가 가려 두 개처럼 보인다 |

- Subject는 `tools/word_art.json`의 manjuu. 한 장에 811초, 1150초(공유 큐).

### 5.5 가타카나 단어 그림(스티커 겸용) (2026-11-30, developer)

home-map.md 12.6 C의 장면별 스티커 후보 16개를 히라가나 단어 그림과 같은 방법(같은 STYLE·PALETTE·OBJECT_RULES, `gen_word_art.py --only`)으로 그렸다. 단어 목록과 Subject는 `tools/word_art_katakana.json`, 고른 그림 손질은 `tools/word_art_clean.json`. 시드는 단어당 20261130부터 2개까지. 글자·로고·얼굴이 나오면 탈락.

넣는 순서: `clean_word_art.py {이름} --apply` → `set_katakana_art.py`(katakana_scenes.json에 `art`) → `place_word_art.py {이름}`(WordArt-) → `build_map.py`(스티커 고르기) → `build_map_art.py`(map_sticker_) → `katakana_word_art_sheet.py`(확인 시트 docs/review/katakana-word-art.png). 정지 그림만 넣었다(Lottie 움직임 없음).

| 장면 | 파일 | 후보(시드) | 판정 | 이유와 손질 |
|---|---|---|---|---|
| 1 카페 | word-kokoa | 20261130 | 통과(손질) | 무늬 없는 흰 머그에 옅은 갈색 코코아. 손잡이 구멍에 갇힌 회색 바탕을 clear로 지움, 흰 테 지움. 커피와 색으로만 구분되는 약점 |
| 1 카페 | word-tomato | 20261130 | 통과 | 주황빨강 토마토와 작은 꼭지(초록 작은 면 허용). 흰 테 지움 |
| 2 식당 | word-raisu | 20261130 | 통과(약점) | 흰 접시 위 밥 돔. 밥알 표현이 없어 으깬 감자처럼도 보인다 |
| 2 식당 | word-ramen | 20261130 | 통과 | 남색 그릇, 차슈 둘, 반숙 달걀, 김, 파 고리(keep). 흰 테 지움 |
| 3 술집 | word-wain | 20261130 | 통과(약점) | 다리 달린 와인 잔에 짙은 와인. 와인 색이 분홍빨강 범위(약 345°)지만 아주 어둡고 면이 작다. 잔에 반사 줄 하나 |
| 3 술집 | word-remonsawa | 20261130 | 통과(손질) | 손잡이 달린 유리잔에 옅은 레몬 사워, 레몬 조각, 얼음. 손잡이 구멍의 회색 바탕을 clear로 지움 |
