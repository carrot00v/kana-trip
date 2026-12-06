# 단어 그림 목록 (히라가나 60단어)

- 작성: 2026-11-15, planner
- 근거: 사용자 지시(2026-11-15) "장면별 대표 단어·메뉴, 특히 여행 중 많이 보는 단어 위주로 그림을 그려 둔다. 돈카츠 그림은 기리 꾸미기 아이템에 넣지 말고 단어 학습할 때 보여 준다. 움직임은 Lottie로."
- 기준 문서: `PLAN.md` 3·4·5번, `docs/content/hiragana-allocation.md`(단어 60개, 뜻), `docs/content/giri-lines.md` 3번(단어 설명), `docs/design/item-art/brief.md`(화풍·색 규칙), `KanaTrip/Resources/rewards.json`
- 웹 조사 없이 썼다. 단어의 뜻과 현지 표기는 `hiragana-allocation.md` 4번을 그대로 따르고, 그 문서와 giri-lines.md에서 "확인 필요"인 단어는 여기서도 그렇게 표시했다. 조사 결과가 오면 우선순위를 다시 맞춘다.

## 0. 요약

| 우선순위 | 뜻 | 단어 수 | 새로 그릴 장수 | 기존 그림 복사 |
|---|---|---|---|---|
| 1 | 장면 대표, 여행 중 자주 봄 | 28 | 26 | 2 (tonkatsu, kitsune) |
| 2 | 그리면 도움이 됨 | 16 | 15 | 1 (ひのき ← word-ofuro) |
| 3 | 처음엔 그림 없이 두었다가 2026-11-15 사용자 결정으로 채움(3차 배치) | 16 | 16 | |
| 합계 | | 60 | 57 | 3 |

- 우선순위 1을 장면마다 3~4개 두었다: 4, 4, 4, 3, 4, 3, 3, 3.
- 한 장에 5~15분이면 우선순위 1의 새 그림 26장은 약 2시간 10분~6시간 30분이다.
- 움직임(Lottie)을 붙일 추천 단어는 10개다 (5번).

## 1. 공통 규격

아이템 그림(`docs/design/item-art/brief.md` 1번)과 같은 화풍·색 규칙을 따르고, 슬롯 자리(targetBox, 쥐는 점)는 따르지 않는다.

| 항목 | 값 |
|---|---|
| 파일 이름 | `word-{로마자}` (예: `word-tonkatsu`). 로마자는 `hiragana-allocation.md`의 읽기에서 공백·장음 기호를 뺀 소문자. 장음 う는 그대로 쓴다(`houjicha`, 아이템 `youkan`과 같은 방식) |
| 형식·크기 | PNG 1024×1024, 생성은 옅은 회색 단색 바탕 → `tools/remove_bg.py`로 투명. 대상이 가운데, 둘레 여백 10% 정도 |
| 프롬프트 조립 | `tools/gen_item_art.py`의 `STYLE` + `PALETTE` + `"Subject: "` + 이 문서의 Subject + `OBJECT_RULES`. 아이템과 똑같이 조립하므로 Subject만 바꿔 넣으면 된다 |
| 한 장에 | 대상 하나(접시·그릇·꼬치처럼 그 음식을 알아보는 데 필요한 것까지). 탁자, 바닥, 배경, 사람, 손, 젓가락은 Subject에 적은 경우만 |
| 글자 | 그림 안에 글자·숫자를 그리지 않는다. 간판·표·버튼은 빈칸으로. `word-yu`만 빈 자리에 ゆ를 KanjiVG 획으로 합성한다(brief.md 1.2와 같은 방식) |
| 색 | 초록(125°~160°)과 분홍빨강(330°~359°)을 넓게 쓰지 않는다(brief.md 1.1). 참치·문어·사과 사탕의 빨강은 주황빨강 `#E2533F` 쪽으로, 미역은 김 색 `#34402F`나 MOSS 쪽으로 Subject에 적어 두었다. 파 고명처럼 작은 초록은 허용 |
| 움직이는 부분 | **정지 그림에 그리지 않는다.** 김, 가쓰오부시, 떨어지는 동전처럼 Lottie로 움직일 부분은 Subject에 "no steam" 등으로 빼 두었다. 정지 그림에 김이 그려져 있으면 Lottie 김과 겹친다 |
| 저장 위치 (제안) | `docs/design/word-art/source/word-{로마자}.png`와 같은 이름의 `.json`(프롬프트, 시드). item-art와 같은 구조. 앱 에셋 이름과 화면 크기는 developer·designer가 정한다 |

## 2. 단어 60개

열 설명:

- **그림**: 필요 / 없음. 2026-11-15 사용자 결정("그림 없는 단어도 전부 채워")으로 60개 모두 필요. 우선순위 3은 3차 배치로 그린 16개이고, 비고 첫머리에 방식(A 표지판 빈 판 + 글자 합성, B 부위·구성이 보이게, C 장면의 물건)을 적었다.
- **우선순위**: 1 = 장면 대표·여행 중 자주 봄, 2 = 그리면 도움이 됨, 3 = 그림 없이 감(이유를 비고에 적음).
- **Subject**: 이미지 모델 프롬프트의 Subject에 그대로 넣는 영어 한 줄.
- **움직임 후보**: 실제로 움직이는 요소가 있을 때만 적었다. 5번의 추천은 이 가운데서 골랐다.
- **재사용**: 기존 그림을 복사해 쓰면 그 경로. 비어 있으면 새로 그린다.
- 장면 그림(`docs/design/scene-art/source/thumb-*.png`)과 같은 대상이 있지만(가츠동, 자루소바, 야키토리, 찻잔) 재사용하지 않는다. 장면 그림은 칸색 바탕과 김이 그려져 있고 52pt용 구도라서다.

### 2.1 장면 1 스시집

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 1a | すし | 초밥 | 필요 | 1 | word-sushi | Two pieces of nigiri sushi side by side on a small low wooden geta board, one topped with a soft orange-red tuna slice and one with a yellow rolled egg omelet tied with a thin dark nori band, seen from the front and slightly above. | | | 장면 1a의 유일한 단어. 리워드 아이템 `sushi`(손)와 같은 대상 (4.3) |
| 1b | いか | 오징어 | 필요 | 1 | word-ika | One single piece of squid nigiri sushi: a pale off-white squid slice with fine diagonal score lines draped over an oval block of white rice, seen from the front and slightly above, no plate. | | | 1b 목표 단어 (い か까지 배우면 완성) |
| 1b | たこ | 문어 | 필요 | 1 | word-tako | One single piece of octopus nigiri sushi: a white octopus slice with a wavy plum-purple and soft orange-red skin edge over an oval block of white rice, seen from the front and slightly above, no plate. | | | 1b 목표 단어. 문어 껍질을 진홍·자주로 칠하지 않게 plum purple로 적음 |
| 1b | いくら | 연어알 | 필요 | 2 | word-ikura | One single gunkan sushi: an oval of white rice wrapped in a band of dark nori, heaped on top with round shiny orange salmon roe beads, seen from the front and slightly above, no plate. | | | |
| 1b | まぐろ | 참치 | 필요 | 1 | word-maguro | One single piece of tuna nigiri sushi: a thick soft orange-red tuna slice draped over an oval block of white rice, seen from the front and slightly above, no plate. | | | 회전초밥의 대표 메뉴. 빨강은 주황빨강으로 (분홍빨강 금지 색) |
| 1b | えび | 새우 | 필요 | 2 | word-ebi | One single piece of shrimp nigiri sushi: a butterflied cooked shrimp with soft orange-red and white stripes and a fanned tail, over an oval block of white rice, seen from the front and slightly above, no plate. | | | |
| 1b | いなり | 유부초밥 | 필요 | 2 | word-inari | One single inari sushi: a plump oval pouch of golden-brown sweet fried tofu stuffed with white rice, the rice showing at the open top, seen from the front and slightly above, no plate. | | | |

### 2.2 장면 2 돈카츠집

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 2a | とんかつ | 돈가스 | 필요 | 1 | word-tonkatsu | (재사용. 원래 Subject는 `item-art/source/tonkatsu.json`) | | `docs/design/item-art/source/tonkatsu.png` 복사 | 사용자 지시로 리워드 아이템에서 빼고 단어 그림으로 씀 (4.2) |
| 2a | かつ丼 | 돈가스덮밥 | 필요 | 1 | word-katsudon | A dark indigo donburi bowl of rice topped with sliced golden tonkatsu simmered in soft yellow egg and thin onion strips, a few small moss olive leaves on top, seen from the front and slightly above, no lid, no chopsticks, no steam. | 김 | | 장면 그림(thumb-tonkatsu)도 가츠동이지만 김·젓가락이 그려져 있어 새로 그림 |
| 2b | ひれかつ | 안심 돈가스 | 필요 | 1 | word-hirekatsu | Three thick round medallions of pork fillet cutlet with jagged golden panko crust, the front piece cut open to show pale pink-white meat, standing close together, seen from the front and slightly above, no plate, no cabbage. | | | 2b 목표 단어. word-tonkatsu(길쭉한 한 조각)와 모양이 달라야 한다: 두툼한 동그란 조각 |
| 2b | おろし | 간 무를 올린 | 필요 | 2 | word-oroshi | A round golden panko-crusted fillet cutlet with a small white mound of grated daikon radish on top and a few thin moss olive scallion rings, seen from the front and slightly above, no plate. | | | 단독 품명이 아니라 앞에 붙는 말(おろしひれかつ). 그림은 "간 무를 올린 돈가스" |
| 2b | ごはん | 밥 | 필요 | 1 | word-gohan | A small round dark indigo rice bowl filled with a soft dome of white rice, seen from the front and slightly above, no chopsticks, no steam. | 김 | | 여행 중 정식마다 나오는 말 |
| 2b | おかわり | 리필 | 필요 | 3 | word-okawari | An empty dark indigo rice bowl seen from the front and slightly above, the inside bare except for a few single white rice grains stuck to its inner wall, with a flat pale wood shamoji rice paddle resting beside the bowl, leaning against it. | | | 방식 C. 빈 공기(밥알 몇 개)와 밥주걱으로 "더 담는다"를 보인다. word-gohan(밥 담긴 공기)과는 빈 그릇과 주걱으로 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |

### 2.3 장면 3 소바·우동집

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 3a | うどん | 우동 | 필요 | 1 | word-udon | A deep round dark indigo bowl of hot udon: thick glossy white udon noodles in light brown broth with a few thin moss olive scallion rings, seen from the front and slightly above, no chopsticks, no steam. | 김 | | 굵고 흰 면. word-soba와 면 굵기·색으로 구분 |
| 3a | そば | 메밀국수 | 필요 | 1 | word-soba | A deep round dark indigo bowl of hot soba: thin light brown buckwheat noodles in dark brown broth with a few thin moss olive scallion rings, seen from the front and slightly above, no chopsticks, no steam. | 김 | | 가는 갈색 면. 면에 옅은 회색을 쓰면 바탕 지우기에서 지워질 수 있어 light brown으로 적음 |
| 3b | きつね | 유부 올린 | 필요 | 1 | word-kitsune | (재사용. 원래 Subject는 `item-art/source/kitsune.json`) | 김 | `docs/design/item-art/source/kitsune.png` 복사 | 김이 그려져 있지 않아 Lottie 김을 얹을 수 있다. 리워드 아이템 `kitsune`(손)와 같은 그림 (4.3) |
| 3b | かけ | 국물만 부은 기본 | 필요 | 3 | word-kake | A deep round pale cream ceramic bowl of plain kake soba: light brown thin buckwheat noodles neatly folded in clear amber broth, the noodles and broth alone in the bowl with a smooth plain surface, seen from the front and slightly above. | 김 | | 방식 B. 고명 없이 맑은 국물과 면만. 크림색 그릇으로 word-soba·word-udon(남색 그릇, 파 고명)과 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 3b | おかめ | 어묵 등을 올린 | 필요 | 2 | word-okame | A deep round dark indigo bowl of soba in clear brown broth, topped with five separate toppings laid side by side: two half-moon slices of white kamaboko fish cake with pink rims placed as a pair, one round narutomaki slice with a pink spiral, one brown simmered shiitake cap with a cross cut on top, and a small bundle of green spinach, seen from the front and slightly above, no steam. | 김 | | 방식 B. 고명 구성은 docs/research/okame-toppings.md(가마보코 한 쌍, 나루토, 표고, 시금치). 고명을 얼굴 모양으로 놓지 않는다(물건에 얼굴 금지) |
| 3b | わかめ | 미역 올린 | 필요 | 2 | word-wakame | A deep round dark indigo bowl of hot udon with thick white noodles, topped with a heap of dark olive (#34402F) wakame seaweed, seen from the front and slightly above, no steam. | 김 | | 미역은 초록이 넓어지기 쉬워 김 색으로 적음 |
| 3b | たぬき | 튀김 부스러기 올린 | 필요 | 2 | word-tanuki | A deep round dark indigo bowl of hot soba with thin light brown noodles, topped with a heap of small crunchy golden tempura bits and a few scallion rings, seen from the front and slightly above, no steam. | 김 | | 간토 기준 그림. 간사이에서는 가리키는 것이 다르다(giri-lines.md) |
| 3b | ざる | 채반에 담은 찬 면 | 필요 | 1 | word-zaru | A square flat bamboo slatted zaru tray in warm wood brown with a neat heap of cold thin light brown soba noodles on it and a few thin dark nori strips on top, seen from the front and slightly above, no dipping cup. | | | 장면 그림(thumb-soba)도 자루소바지만 칸색 바탕이라 새로 그림 |

### 2.4 장면 4 역

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 4a | えき | 역 | 필요 | 1 | word-eki | A small Japanese local train station building seen from the front: pale cream walls, a dark indigo tiled roof, a round clock above the open entrance, a blank plain board where the station name would be. | | | 리워드 배경 `eki`(승강장)와 대상이 겹치지만 구도가 다르다 (4.1 규칙 2) |
| 4a | おつり | 거스름돈 | 필요 | 1 | word-otsuri | A small rounded metal change tray in pale sky blue holding three Japanese coins: one warm yellow coin with a round center hole and two pale cream silver coins, seen from the front and slightly above, no numbers on the coins. | 떨어짐 (동전) | | 발매기·자판기에서 늘 보는 말. 확인 필요(hiragana-allocation.md [지식]) |
| 4a | きっぷうりば | 표 파는 곳 | 필요 | 1 | word-kippuuriba | A Japanese train ticket vending machine seen from the front: a pale cream boxy machine with a blank pale sky blue touch screen, a round coin slot, a narrow ticket slot, and a few blank round buttons, no text, no numbers. | | | 아이템 `kippu`(표 한 장)를 쓰면 "표"로 읽혀 "파는 곳"이 드러나지 않는다 |
| 4b | のりかえ | 환승 | 필요 | 3 | word-norikae | A wide horizontal rectangular train station guide sign board hanging from two short thin rods at the top: a plain white face with one thick soft orange band along its top edge, the large white area below the band completely plain and empty, front view, flat. | | | 방식 A. 흰 판과 주황 띠의 환승 안내판(모델은 빈 판만 그림)에 のりかえ를 KanjiVG 획으로 합성. 글자가 뜻이라 글자를 보인다. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 4b | こちら | 이쪽 | 필요 | 3 | word-kochira | A wooden direction signpost: one wide horizontal pale light wood board shaped like a big arrow pointing to the right, with a pointed right end and a straight left end, mounted on a short warm wood brown post, the board face plain and empty, front view. | | | 방식 A. 화살표 모양 나무 판에 こちら를 합성. 방향은 판 모양(오른쪽 끝이 뾰족)이 보이고 따로 화살표를 그리지 않는다. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 4b | のりば | 타는 곳 | 필요 | 2 | word-noriba | A short section of a train platform edge with a yellow tactile paving strip, and the side of a pale cream commuter train with an open door stopped beside it, seen from the front at a slight angle, no signs. | | | word-eki와 구분되게 승강장 끝과 열린 문 |
| 4b | でぐち | 출구 | 필요 | 3 | word-deguchi | A wide horizontal rectangular train station exit sign board in bright warm yellow, hanging from two short thin rods at the top, the whole yellow face plain and empty, front view, flat. | | | 방식 A. 노란 역 출구 표지판(빈 판)에 でぐち를 합성. 탁점은 바탕 글자에 두 획을 더해 그린다(획 데이터는 기본 46자). 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 4a | いりぐち | 입구 | 필요 | 3 | word-iriguchi | A wide horizontal rectangular train station entrance sign board in solid dark indigo, hanging from two short thin rods at the top, the whole dark indigo face plain and empty, front view, flat. | | | 방식 A. でぐち와 같은 모양의 남색 판에 크림색 いりぐち를 합성. 판 색(노랑/남색)으로 でぐち와 구분. 2026-11-15 사용자 결정으로 채움(3차 배치). 2026-11-30 단계를 4b → 4a로 옮김(그림은 그대로) |

### 2.5 장면 5 신사·축제

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 5a | おまもり | 부적 | 필요 | 1 | word-omamori | One small Japanese omamori charm: a flat rectangular soft orange-red brocade pouch with a simple warm yellow pattern and a pointed top tied with a looped cord and knot, front view, upright, blank front with no characters. | 흔들림 (끈) | | 확인 필요(현지 표기). 예전 리워드 아이템 후보였으나 빠져 그림이 없다 |
| 5a | おまいり | 참배 | 필요 | 3 | word-omairi | A Japanese shrine offering spot seen from the front: a wide warm wood brown saisen offering box with a slatted top on the ground, and above it one round golden suzu bell hanging from a short wooden beam, with a thick braided rope in soft orange-red and white hanging straight down from the bell in front of the box. | | | 방식 C. 새전함, 그 위 방울과 굵은 줄. 참배하는 자리를 물건으로 보인다(사람 없음). 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 5a | おみくじ | 운세 제비 | 필요 | 1 | word-omikuji | Several narrow white paper fortune slips folded lengthwise and tied in knots along a short horizontal warm wood brown rail, front view, blank paper with no writing. | 팔랑임 (종이) | | 확인 필요(현지 표기). 신사에서 묶어 둔 모습 |
| 5a | えんむすび | 인연 맺기 | 필요 | 3 | word-enmusubi | One heart-shaped wooden ema prayer plaque in pale warm wood with a small peaked wooden roof edge on top, hanging from a short thin soft orange-red cord tied in a small bow, the wooden face plain, front view. | | | 방식 C. 하트 모양 나무 에마와 붉은 끈. 인연 기원 신사에서 보는 물건. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 5b | たこやき | 다코야키 | 필요 | 1 | word-takoyaki | Six round takoyaki balls in a boat-shaped warm wood brown tray, covered with dark brown sauce and thin white mayonnaise zigzags, a few tiny moss olive aonori flakes, one wooden pick, seen from the front and slightly above, no bonito flakes, no steam. | 가쓰오부시 흔들림, 김 | | 축제 노점의 대표. 가쓰오부시는 Lottie 레이어로 얹으므로 정지 그림에서 뺌 |
| 5b | おまつり | 축제 | 필요 | 2 | word-omatsuri | One round paper chochin lantern in soft orange-red with a pale cream band at the top and bottom, hanging from a short cord, front view, blank with no characters. | 흔들림, 불빛 깜박임 | | 확인 필요(현지 표기). 축제 자체는 장면이라 노점 초롱 하나로 대신함 |
| 5b | あたり | 당첨 | 필요 | 3 | word-atari | One single rectangular paper lottery slip lying flat, pale cream paper with a thick soft orange-red border frame around all four edges, the large inner cream area plain and empty, front view, flat like a card. | | | 방식 A. 붉은 테의 제비 종이 한 장(빈 칸)에 あたり를 합성. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 5b | やきそば | 볶음국수 | 필요 | 2 | word-yakisoba | A heap of brown sauce-fried yakisoba noodles with small pieces of cabbage and a little soft orange-red pickled ginger on top, in a rectangular white paper food tray, seen from the front and slightly above, no steam. | 김 | | |
| 5b | はずれ | 꽝 | 필요 | 3 | word-hazure | One single rectangular paper lottery slip lying flat, pale cream paper with a thick muted gray-blue border frame around all four edges, the large inner cream area plain and empty, front view, flat like a card. | | | 방식 A. 회청색 테의 제비 종이 한 장에 はずれ를 합성. 테 색과 글자로 あたり와 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 5b | りんごあめ | 사과 사탕 | 필요 | 1 | word-ringoame | One whole candy apple coated in a smooth soft orange-red candy shell, on a straight wooden stick pointing down, upright, front view. | | | 노점 깃발 근거 있음. 빨강은 주황빨강으로 |

### 2.6 장면 6 이자카야

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 6a | やきとり | 닭꼬치 | 필요 | 1 | word-yakitori | One bamboo skewer with four glazed grilled chicken pieces in warm brown, upright with the bare stick end at the bottom, front view, no plate. | 김 (연기) | | 장면 그림(thumb-izakaya)은 접시 위 여러 꼬치. 단어 그림은 꼬치 하나 |
| 6a | つくね | 다진 닭고기 꼬치 | 필요 | 1 | word-tsukune | One bamboo skewer with a single long oval glazed chicken meatball in shiny dark brown sauce, upright with the bare stick end at the bottom, front view, no plate. | | | word-yakitori와 구분되게 길쭉한 경단 하나 |
| 6a | かわ | 닭껍질 꼬치 | 필요 | 2 | word-kawa | One bamboo skewer threaded with wavy, crispy golden-brown folded chicken skin, upright with the bare stick end at the bottom, front view, no plate. | | | |
| 6a | むね | 닭가슴살 | 필요 | 3 | word-mune | One bamboo skewer of salt-grilled chicken breast: three large plump chunks of pale cream-white chicken meat, each chunk much bigger than a bite, with only a few light golden grill marks, threaded in a straight vertical line, upright with the bare stick end at the bottom, front view. | | | 방식 B. 크고 흰 살 덩이 세 개의 소금구이 꼬치. word-yakitori(갈색 소스 네 조각)와 색·덩이 크기로 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 6b | ささみ | 닭안심 | 필요 | 3 | word-sasami | One bamboo skewer of chicken tenderloin: one long narrow strip of pale cream-white chicken threaded lengthwise along the stick, lightly seared, with three small dabs of green wasabi paste dotted on top of the white meat, upright with the bare stick end at the bottom, front view. | | | 방식 B. 길쭉한 흰 살 한 줄 꼬치 위에 와사비 점. 와사비가 ささみ의 단서. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 6b | なんこつ | 오돌뼈 | 필요 | 3 | word-nankotsu | One bamboo skewer of chicken cartilage: eight small pale cream-white triangular pieces of crunchy cartilage with light golden edges packed tightly one after another along the stick, much smaller than chicken chunks, upright with the bare stick end at the bottom, front view. | | | 방식 B. 작고 흰 삼각 연골 조각이 여러 개 꿰인 꼬치. 조각 수와 크기로 다른 꼬치와 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 6b | しいたけ | 표고버섯 | 필요 | 2 | word-shiitake | One bamboo skewer with two grilled shiitake mushroom caps in warm brown, each cap with a cross-shaped cut on top, upright with the bare stick end at the bottom, front view, no plate. | | | |
| 6b | おにぎり | 주먹밥 | 필요 | 1 | word-onigiri | One grilled yaki onigiri: a rounded triangle of rice with a toasty golden-brown soy glaze and a few darker grill marks, no nori, front view, upright. | | | 기리(김 두른 흰 오니기리)와 헷갈리지 않게 구운 오니기리. 이자카야 마무리 메뉴(확인 필요) |
| 6b | うずら | 메추리알 꼬치 | 필요 | 2 | word-uzura | One bamboo skewer with four small boiled quail eggs, pale cream with a light brown glaze, upright with the bare stick end at the bottom, front view, no plate. | | | |

### 2.7 장면 7 온천

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 7a | ゆ | 목욕탕 | 필요 | 1 | word-yu | A short dark indigo split noren curtain with two panels hanging from a thin warm wood brown rod, front view, with a large plain pale cream circle in the middle of the cloth left completely empty. | 흔들림 (노렌 아랫단) | | **그림 속 가나: ゆ.** 가운데 원에 KanjiVG 획으로 합성(brief.md 1.2). 리워드 배경 `yu`와 대상이 겹치지만 구도가 다르다(4.1 규칙 2). 확인 필요 |
| 7a | おんせん | 온천 | 필요 | 1 | word-onsen | A small round outdoor hot spring pool seen from the front and slightly above: a ring of rounded warm beige-brown stones around pale sky blue water, no people, no steam. | 김, 물결 | | 확인 필요(현지 표기). 돌에 옅은 회색을 쓰면 바탕 지우기에서 지워질 수 있어 beige-brown으로 적음 |
| 7a | ゆかた | 유카타 | 필요 | 1 | word-yukata | A cotton yukata robe with a simple dark indigo and white pattern, hung open flat on a horizontal warm wood brown kimono hanger with a narrow soft orange-red sash draped over it, front view. | 흔들림 | | 확인 필요(현지 표기) |
| 7b | ぬる湯 | 미지근한 탕 | 필요 | 3 | word-nuruyu | A wooden hot spring bath sign: one large horizontal pale light wood plank on a short warm wood brown post, standing in front of the rounded stone edge of a small bath with pale sky blue water, the plank big and in front, its face plain and empty, front view. | | | 방식 A. 탕 옆 나무 팻말(빈 판)에 ぬる를 합성. 湯은 획 데이터가 없어 넣지 않는다. 팻말로 word-onsen과 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 7b | ひのき | 편백나무 | 필요 | 2 | word-hinoki | (재사용) | 김 | `word-ofuro` 복사 (2.8) | ひのき風呂(편백 욕조)로 쓰는 말이라 word-ofuro의 편백 욕조를 같이 쓴다. 새로 그리지 않음 |
| 7b | くつをぬいでください | 신발을 벗어 주세요 | 필요 | 2 | word-kutsuonuide | A small section of a Japanese entrance: a low stone floor with a pair of sneakers placed neatly side by side, and a raised warm wood brown step behind it with a pair of pale cream slippers on top, seen from the front at a slight angle. | | | 공통 끝 문장(OBJECT_RULES)의 "no floor"를 뺀다. 단(段)이 뜻이라 필요. 문구 처리는 PLAN.md 8번 미정 |

### 2.8 장면 8 료칸

| 단계 | 단어 | 뜻 | 그림 | 우선순위 | 파일 | Subject | 움직임 후보 | 재사용 | 비고 |
|---|---|---|---|---|---|---|---|---|---|
| 8a | ようこそ | 환영합니다 | 필요 | 3 | word-youkoso | The entrance of a Japanese ryokan inn seen from the front: a short split noren curtain of solid deep warm brown cloth in three panels hanging from a wooden rod over a wooden sliding door frame, and one round pale cream paper lantern hanging at the side, the cloth and lantern plain. | | | 방식 C. 료칸 현관의 갈색 노렌과 초롱(글자 없음). word-yu(남색 노렌, ゆ)와 색과 초롱으로 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 8a | おもてなし | 환대 | 필요 | 3 | word-omotenashi | A welcome tea set on a small round dark lacquer tray seen from the front and slightly above: one pale cream yunomi teacup without a handle filled with pale golden tea, and beside it a small plate with one round soft wagashi sweet in very pale pink and white. | | | 방식 C. 쟁반 위 찻잔과 화과자. 손님 맞이 차림. word-houjicha(찻잔 하나), word-oheya(상과 방석)와 구분. 2026-11-15 사용자 결정으로 채움(3차 배치) |
| 8a | ほうじ茶 | 호지차 | 필요 | 1 | word-houjicha | One cylindrical Japanese yunomi teacup without a handle, pale cream with a thin dark indigo band, filled with reddish warm brown roasted tea, seen from the front and slightly above so the tea surface shows, no saucer, no steam. | 김 | | 장면 그림(thumb-ryokan)은 찻주전자와 찻잔. 단어 그림은 찻잔 하나 |
| 8b | おふろ | 욕실, 목욕 | 필요 | 1 | word-ofuro | A square Japanese bathtub made of pale warm wood planks (hinoki cypress), filled with pale sky blue water, a small round wooden bucket resting on the rim, seen from the front and slightly above, no steam. | 김 | | ひのき(2.7)가 이 그림을 같이 쓴다 |
| 8b | おへや | 객실 | 필요 | 2 | word-oheya | A low square warm wood brown Japanese table with a small teapot and one teacup on it and two flat square floor cushions beside it, resting on a single pale tatami mat, seen from the front and slightly above, no walls. | | | 공통 끝 문장의 "no floor"를 뺀다(다다미 한 장이 뜻의 일부) |
| 8b | ふとん | 이불 | 필요 | 1 | word-futon | A Japanese futon bed laid flat, seen from the front and slightly above at an angle: a white mattress, a dark indigo patterned quilt folded back halfway, and a small rectangular pillow. | | | |

## 3. 그리는 순서

`gen_item_art.py`와 같은 방식(한 번에 한 장, 후보 여러 장 → 사람이 고름)을 가정했다. 복사는 생성 없이 파일만 옮긴다.

### 3.1 우선순위 1 (28개: 새로 26, 복사 2)

| 순서 | 장면 | 파일 | 할 일 |
|---|---|---|---|
| 1 | 1 스시집 | word-sushi | 생성 |
| 2 | 1 스시집 | word-ika | 생성 |
| 3 | 1 스시집 | word-tako | 생성 |
| 4 | 1 스시집 | word-maguro | 생성 |
| - | 2 돈카츠집 | word-tonkatsu | 복사 (`item-art/source/tonkatsu.png`) |
| 5 | 2 돈카츠집 | word-katsudon | 생성 |
| 6 | 2 돈카츠집 | word-hirekatsu | 생성 |
| 7 | 2 돈카츠집 | word-gohan | 생성 |
| 8 | 3 소바·우동집 | word-udon | 생성 |
| 9 | 3 소바·우동집 | word-soba | 생성 |
| - | 3 소바·우동집 | word-kitsune | 복사 (`item-art/source/kitsune.png`) |
| 10 | 3 소바·우동집 | word-zaru | 생성 |
| 11 | 4 역 | word-eki | 생성 |
| 12 | 4 역 | word-otsuri | 생성 |
| 13 | 4 역 | word-kippuuriba | 생성 |
| 14 | 5 신사·축제 | word-omamori | 생성 |
| 15 | 5 신사·축제 | word-omikuji | 생성 |
| 16 | 5 신사·축제 | word-takoyaki | 생성 |
| 17 | 5 신사·축제 | word-ringoame | 생성 |
| 18 | 6 이자카야 | word-yakitori | 생성 |
| 19 | 6 이자카야 | word-tsukune | 생성 |
| 20 | 6 이자카야 | word-onigiri | 생성 |
| 21 | 7 온천 | word-yu | 생성 → ゆ 합성 |
| 22 | 7 온천 | word-onsen | 생성 |
| 23 | 7 온천 | word-yukata | 생성 |
| 24 | 8 료칸 | word-houjicha | 생성 |
| 25 | 8 료칸 | word-ofuro | 생성 |
| 26 | 8 료칸 | word-futon | 생성 |

### 3.2 우선순위 2 (16개: 새로 15, 복사 1)

| 순서 | 장면 | 파일 | 할 일 |
|---|---|---|---|
| 27 | 1 스시집 | word-ikura | 생성 |
| 28 | 1 스시집 | word-ebi | 생성 |
| 29 | 1 스시집 | word-inari | 생성 |
| 30 | 2 돈카츠집 | word-oroshi | 생성 |
| 31 | 3 소바·우동집 | word-wakame | 생성 |
| 32 | 3 소바·우동집 | word-tanuki | 생성 |
| 33 | 3 소바·우동집 | word-okame | 고명 구성 확인 뒤 생성 |
| 34 | 4 역 | word-noriba | 생성 |
| 35 | 5 신사·축제 | word-omatsuri | 생성 |
| 36 | 5 신사·축제 | word-yakisoba | 생성 |
| 37 | 6 이자카야 | word-kawa | 생성 |
| 38 | 6 이자카야 | word-shiitake | 생성 |
| 39 | 6 이자카야 | word-uzura | 생성 |
| - | 7 온천 | word-hinoki | 복사 (`word-ofuro`) |
| 40 | 7 온천 | word-kutsuonuide | 생성 (no floor 뺌) |
| 41 | 8 료칸 | word-oheya | 생성 (no floor 뺌) |

### 3.3 우선순위 3 (16개, 3차 배치. 2026-11-15 사용자 결정으로 채움)

처음에는 그리지 않았다(행동·기원·인사 같은 추상어, 짝이 되는 말과 그림이 같아지는 말, 다른 단어 그림과 구분되지 않는 말). 사용자 결정으로 모두 채우면서 그 문제를 아래 세 방식으로 푼다. 단어별 이유는 2번 표의 비고.

| 방식 | 단어 | 하는 일 |
|---|---|---|
| A 표지판 + 글자 합성 | でぐち, いりぐち, のりかえ, こちら, ぬる湯, あたり, はずれ | 모델은 글자 없는 빈 판만 그린다. `tools/place_word_art.py`가 판의 빈 면을 찾아 KanjiVG 획으로 가나를 합성한다. 짝(でぐち·いりぐち, あたり·はずれ)은 판·테 색과 글자로 구분한다. 湯은 획 데이터가 없어 ぬる만 넣는다 |
| B 부위·구성이 보이게 | むね, ささみ, なんこつ, かけ (+ おかめ) | 꼬치는 살의 색·덩이 크기·모양(큰 흰 덩이, 길쭉한 한 줄과 와사비, 작은 삼각 연골)으로 word-yakitori와 가른다. かけ는 고명 없는 맑은 국물과 크림색 그릇 |
| C 장면의 물건 | おかわり, おまいり, えんむすび, ようこそ, おもてなし | 그 말을 쓰는 자리의 물건(빈 공기와 주걱, 새전함과 방울, 하트 에마, 료칸 현관 노렌과 초롱, 쟁반 위 차와 화과자) |

순서: 장면 순서대로 한 번에 한 장(`gen_word_art.py --only ...`). おかめ(우선순위 2)도 이 배치에서 함께 그린다.

## 4. 리워드 아이템과의 관계

### 4.1 규칙

1. **같은 대상을 단어 그림과 손에 드는 아이템으로 함께 쓰지 않는다.** 학습 단어인 물건은 단어 그림으로 보여 주고, 리워드 아이템으로 팔지 않는다. 사용자 지시(とんかつ)를 일반화한 규칙이다. 같은 그림이 단어 읽기와 꾸미기 상점에 함께 나오면 "배운 단어"와 "산 물건"이 섞인다.
2. **배경 아이템은 단어와 같은 말이어도 둔다.** のれん(스시집), えき(역), ゆ(온천) 배경은 기리가 서는 장소이고, 단어 그림은 그 물건 하나를 가까이서 본 그림이라 구도와 쓰임이 다르다. 원본 그림은 나눠 쓰지 않고 따로 그린다(word-eki, word-yu는 새로).
3. **학습 단어가 아닌 아이템은 그대로 둔다.** おひつ, たすき, きっぷ, とりい, おめん, はちまき, まえかけ, てぬぐい, ふろしき, ようかん. きっぷ는 단어 きっぷうりば와 이어지지만 단어 그림은 발매기로 그려 겹치지 않는다.
4. **아이템 그림을 단어 그림으로 옮길 때는 원본을 복사한다.** 아이템에서 빠지는 시점에 앱 에셋(`Item-{id}-*`, `ItemThumb-{id}`)을 정리하는 일은 developer가 rewards.json 변경과 함께 한다.
5. 단어 그림은 화풍·색 규칙만 아이템과 같고, 슬롯 자리 규격은 따르지 않는다.

### 4.2 돈카츠집의 빈 아이템 자리: おしんこ (손) 추천

| 항목 | 내용 |
|---|---|
| 아이템 | おしんこ, 한국어 "절임 반찬"(예: 다쿠앙), 슬롯 손 |
| 읽기 | お(2b) し(1a) ん(2a) こ(1a, 2026-11-30 전에는 1b). 장면 2까지 배운 글자로 다 읽힌다(못 읽는 글자 0). 장면 2 글자 お ん이 들어간다 |
| 장면과 맞음 | 돈카츠 정식은 밥·된장국과 함께 절임 반찬이 붙어 나온다. 같은 장면의 おひつ(밥통)와 함께 "정식 한 상"을 이룬다 |
| 꾸미기와 맞음 | 오니기리 곁에 노란 다쿠앙을 곁들이는 차림과 맞다. 그림은 tonkatsu.png처럼 **젓가락으로 집은 노란 다쿠앙 한두 조각**으로 그리면 손 슬롯 규격(세로로 선 모양, 아래 가운데가 쥐는 점)과 64pt에서의 단순한 실루엣(노란 반달)을 지킨다 |
| 학습 단어와 겹침 | 60단어에 없다. 규칙 1에 걸리지 않는다 |
| 슬롯 | 손 5개(すし, とんかつ, きつね, きっぷ, ようかん) 중 とんかつ가 빠진 자리를 같은 슬롯으로 채워 슬롯 수(배경 4, 손 5, 모자 4, 두건 3)가 그대로다 |
| 확인 필요 | 현지 표기. お新香로 쓰는 곳이 많고, おしんこ 히라가나 표기가 돈카츠집 메뉴에 나오는지는 확인하지 못했다 [지식]. PLAN.md 8번의 "리워드 아이템 이름의 현지 표기 확인"에 들어간다 |

검토하고 뺀 후보:

- たれ (た れ, 다 읽힘): 소스 단지. 메뉴에서는 タレ(가타카나)가 흔해 보여 [지식] 히라가나 근거가 약하고, 단지를 든 모습이 어색하다.
- おかし, こたつ, たいこ, すいか (다 읽힘): 돈카츠집과 관계가 없다.
- はし (젓가락): 꾸미기로는 가장 자연스럽지만 は가 5b라 장면 2 시점에 1자를 못 읽는다.

**전제**: 사용자가 とんかつ를 뺀 이유가 "학습 단어는 단어 그림으로"라면 おしんこ가 맞다. 이유가 "음식은 꾸미기 아이템으로 두지 않는다"라면 おしんこ도 음식이라 맞지 않고, 그때는 はし(1자 못 읽음)를 차선으로 둔다.

### 4.3 다른 장면의 음식 아이템에 같은 원칙을 적용할지

| 아이템 | 학습 단어인가 | 규칙 1 적용 | 판단 |
|---|---|---|---|
| すし (1 스시집, 손) | 예 (1a すし) | 걸림 | 같은 원칙을 적용해 아이템에서 빼고 word-sushi로만 쓰기를 권한다. 아이템 그림은 아직 없어 버리는 작업이 없다 |
| きつね (3 소바·우동집, 손) | 예 (3b きつね) | 걸림 | 같은 원칙을 적용해 아이템에서 빼기를 권한다. 이미 그린 kitsune.png는 word-kitsune으로 옮겨 쓰므로 버리는 그림이 없다 |
| ようかん (8 료칸, 손) | 아니요 | 안 걸림 | 그대로 둔다. "음식은 아이템에서 뺀다"가 이유라면 함께 뺀다 |

- 판단 근거: 사용자 지시의 핵심을 "단어 그림은 학습에서 보여 준다"로 읽으면, 같은 경우인 すし와 きつね를 남기는 것은 일관되지 않다.
- 영향: 두 개를 빼면 대체 아이템 2개가 더 필요하다(스시집, 소바·우동집). 손 아이템은 きっぷ, ようかん, おしんこ의 3개가 되고 나머지 둘은 다른 슬롯으로 채워 슬롯 균형을 맞출 수 있다. 대체 후보는 적용이 결정되면 따로 고른다.
- PLAN.md(3번 "리워드 아이템", 8번 재배정 항목)와 rewards.json은 고치지 않았다.

## 5. 움직임(Lottie) 추천

PLAN.md 3번 "그림 움직임"대로 정지 그림 + 움직이는 벡터 레이어의 Lottie 파일 하나로 만든다. 정지 그림에는 움직이는 부분을 그리지 않았다(1번 공통 규격).

| 순서 | 파일 | 움직임 | 효과가 큰 이유 |
|---|---|---|---|
| 1 | word-takoyaki | 가쓰오부시 3~4조각이 하늘하늘 흔들림 + 김 | 다코야키를 다른 둥근 음식과 가르는 특징이 움직임이다 |
| 2 | word-onsen | 김이 피어오름 + 물결 | 김 없는 온천 그림은 "연못"으로 보인다. 움직임이 뜻을 보탠다 |
| 3 | word-yu | 노렌 아랫단이 좌우로 살랑 | 목욕탕 입구의 노렌을 지나가는 느낌. 장면 7의 첫 단어 |
| 4 | word-omatsuri | 초롱이 좌우로 흔들림 + 불빛 깜박임 | 저녁 축제의 분위기를 한 물건으로 전한다 |
| 5 | word-gohan | 김 | 갓 지은 밥. 김 레이어를 다른 뜨거운 음식과 같이 쓴다 |
| 6 | word-udon | 김 | 같은 김 레이어. word-soba, word-kitsune에도 그대로 쓸 수 있다 |
| 7 | word-katsudon | 김 | 같은 김 레이어 |
| 8 | word-houjicha | 김 (가늘게 한두 줄) | 찻잔 하나라 김이 없으면 무엇인지 약하다 |
| 9 | word-otsuri | 동전이 위에서 떨어져 접시에서 한 번 튐 (반복 없이 한 번) | "거스름돈이 나온다"는 장면을 움직임으로 보여 준다 |
| 10 | word-omikuji | 묶은 종이 끝이 바람에 팔랑 | 매달린 종이라는 모양이 또렷해진다 |

- 김 레이어 하나(3줄, 위로 오르며 사라짐)를 만들어 뜨거운 음식·온천·차에 위치와 크기만 바꿔 쓰면 작업량이 줄어든다.
- 움직임 후보는 있지만 추천에서 뺀 것: word-soba·word-kitsune·word-wakame·word-tanuki·word-okame·word-yakisoba·word-ofuro·word-hinoki(김, 같은 레이어로 나중에 붙이기 쉬움), word-yakitori(연기), word-omamori(끈), word-yukata(흔들림, 걸린 옷이라 움직임이 약함).
- 단어 그림이 나오는 화면에는 기리도 나온다. 한 화면에 반복 움직임 하나라는 규칙(PLAN.md 3번 "시각 스타일"은 기리의 움직임 기준)과 단어 그림 움직임이 함께 있을 때의 처리는 designer가 정한다.

## 6. 가타카나 57단어

- 작성: 2026-12-05, planner
- 근거: 사용자 요청 "이미지 없는 화면들 확인해서 요청해 놔"(PM 전달). 단어 읽기에서 맞힌 뒤 그림이 안 나오는 가타카나 단어 57개의 주문서다. 이미 그린 16장(`tools/word_art_katakana.json`, `docs/design/word-art/brief.md` 5.5)은 여기 넣지 않았다.
- 기준 문서: `docs/content/katakana-allocation.md`(단어, 뜻, 단계), `KanaTrip/Resources/katakana_scenes.json`(뜻 `meaning`), `docs/research/katakana-word-verification.md`, `docs/content/reward-system.md` 4.6(가타카나 아이템 후보), `docs/design/home-map.md` 12.6 A(장면 띠 그림 대상).
- 웹 검색 없이 썼다. 현지 모습을 작성자 지식으로만 적은 곳은 [지식], 확인이 필요한 곳은 "조사 필요"로 적었다.

### 6.0 요약

| 우선순위 | 뜻 | 단어 수 | 새로 그릴 장수 | 기존 그림 재사용 |
|---|---|---|---|---|
| 1 | 장면 대표, 여행 중 자주 봄 | 19 | 17 | 2 (ヒレ ← word-hirekatsu, カツ ← word-tonkatsu) |
| 2 | 그리면 도움이 됨 | 26 | 26 | |
| 3 | 물건이 아니거나 짝과 구분이 약해 그림이 덜 분명함(방식 C 또는 약점 있음) | 9 | 9 | |
| 그림 없음 권장 | 그리면 뜻을 잘못 떠올리게 하거나 상표 없이 알아볼 수 없음 | 3 | 0 | |
| 합계 | | 57 | 52 | 2 |

- 그림 없음 권장 3개: ノンアルコール, マツキヨ, ハイオク (이유는 각 표의 비고, 대안은 6.10).
- 예상 시간(한 장 4~5분, 후보 1장 기준): 새로 그릴 52장 약 3시간 30분~4시간 20분. 이미 그린 16장처럼 단어당 시드 2개까지 쓰면 최대 약 7시간~8시간 40분. 우선순위 1의 17장만 먼저 하면 약 1시간 10분~1시간 25분.
- 먼저 그릴 순서: 우선순위 1 → 2 → 3, 같은 우선순위 안에서는 장면 순서(6.10).
- 장면마다 우선순위 1은 2~3개다: 카페 3, 식당 3(재사용 2 포함), 술집 2, 편의점 3, 드럭스토어 2, 호텔 2, 렌터카 2, 공항 2. 이미 그린 16장(장면당 2장)과 합치면 장면마다 그림 4~5장이 먼저 생긴다.

### 6.1 공통 규격 (1번과 다른 점만)

1번 공통 규격(화풍, 조립, 1024×1024, 옅은 회색 바탕 → 투명, 글자 없음, 색 규칙, 움직이는 부분 없음)을 그대로 따른다. 다른 점:

| 항목 | 값 |
|---|---|
| 파일 이름 | `word-{로마자}`. 이미 그린 16장과 같은 규칙: 장음 ー는 쓰지 않고(`pasupoto`, `remonsawa`), ッ는 다음 자음을 겹쳐 쓰고(`beddo`, `sandoicchi`), ン은 n, 아포스트로피는 뺀다(non'arukōru → `nonarukoru`). 히라가나 단어·이미 그린 가타카나와 겹치는 이름은 없다 |
| json으로 옮길 때 | `tools/word_art_katakana.json`의 `words`에 한 줄씩: `name`(파일 이름에서 `word-` 뺀 것), `kana`(단어 열), `ko`(뜻 열), `scene`(절 제목의 장면 id), `step`(단어 열 괄호 안 a/b → `{장면 id}-a`), `subject`(Subject 열). 재사용 2개와 그림 없음 3개는 넣지 않는다 |
| 재사용 | ヒレ, カツ는 히라가나 단어 그림을 그대로 쓴다. 새 파일을 만들지 않고 `katakana_scenes.json`의 `art`가 기존 그림을 가리키게 하는 방식은 developer가 정한다 |
| 바닥 | ユニットバス만 공통 끝 문장(OBJECT_RULES)의 "no floor"를 뺀다(2.7 くつをぬいでください와 같은 처리). 비고에 적었다 |
| 장면 띠 그림과 같은 대상 | コーヒー(thumb-cafe), カレー(thumb-restaurant), ビール(thumb-drinks), カップヌードル(thumb-konbini)는 띠 그림과 대상이 같다. 띠 그림은 칸색 바탕·김이 있고 72pt용이라 재사용하지 않고 새로 그린다(2번 표 위의 규칙과 같다). 구도나 세부를 다르게 적었다 |
| 리워드 아이템과 같은 말 | トースト(`toast`, 머리), フランク(`frank`, 속재료)는 가타카나 아이템 후보(reward-system.md 4.6, PM 확인 전)와 이름이 같다. とんかつ 예외(2026-11-16)와 같은 취급으로 보고, 단어 그림은 아이템과 다른 모습(접시 위 토스트, 꼬치에 세운 소시지)으로 적었다 |
| 얼음·흰 물건 | 옅은 회색 얼음·은색은 바탕 지우기에서 지워질 수 있어 얼음은 "outlined in pale sky blue", 은색은 하늘색 쪽으로 적었다 |

열 설명: **단어**는 표기와 단계(a/b), **우선순위**는 6.0 표의 뜻, **방식**은 물건(그 물건 하나) / B 구성(모양·색·구성으로 짝과 구분) / C 장면의 물건(물건이 아닌 말을 그 말이 쓰이는 자리의 물건으로) / 재사용 / 없음.

### 6.2 장면 1 카페 (`cafe`)

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| アイス (a) | 아이스(차가운) | 1 | word-aisu | One tall clear plastic cafe takeout cup with a flat clear lid and a straight warm yellow straw, packed to the top with large clear ice cubes outlined in pale sky blue, light warm brown iced coffee filling the gaps between the ice, seen from the front, the cup completely plain with no logo and no print. | C 장면의 물건. 뜻은 "차가운"이라 얼음 가득한 컵으로 보인다(アイスコーヒー의 アイス). 일본에서 アイス 단독은 아이스크림도 뜻한다[지식]. 그림은 장면의 뜻을 따른다. コーヒー(뜨거운 잔)와 컵·얼음으로 구분 |
| ラテ (a) | 라테 | 2 | word-rate | One tall clear glass of cafe latte seen from the front, showing three flat layers: pale beige milk at the bottom, a band of warm brown coffee in the middle and a thick white milk foam layer on top, no handle, no saucer, no spoon, no straw, no steam. | B 구성. 층이 보이는 유리잔으로 word-kokoa(흰 머그)·コーヒー(받침 있는 잔)와 구분 |
| ミルク (a) | 우유 | 2 | word-miruku | One short thick glass milk bottle filled with white milk, with a rounded shoulder and a plain round pale sky blue paper cap on top, seen from the front, no label, no writing. | 물건. 일본 병우유 모양[지식]. 카페 메뉴에서는 복합어 안에서만 확인됐다(verification) |
| トースト (b) | 토스트 | 1 | word-tosuto | One thick square slice of Japanese shokupan toast with a golden brown toasted top and pale crust edges, cut diagonally into two triangles placed side by side, a small square pat of pale yellow butter on one half, on a small round plain white plate, seen from the front and slightly above. | 물건. 리워드 아이템 후보 `toast`(머리, 식빵 한 장)와 같은 말이라 접시·대각선 자름·버터로 다르게 그린다(6.1) |
| コーヒー (b) | 커피 | 1 | word-kohi | One white coffee cup with a small round handle on a matching white saucer, filled with very dark brown black coffee, a small plain teaspoon resting on the saucer, seen from the front and slightly above, no steam. | 물건. 띠 그림 thumb-cafe와 대상이 같아 새로 그림(6.1). word-kokoa(받침 없는 흰 머그, 옅은 갈색)와 받침·짙은 색·스푼으로 구분 |
| ハム (b) | 햄 | 2 | word-hamu | Three round thin slices of ham in soft pale pink with a thin pale cream rim, fanned out and overlapping each other, seen from the front and slightly above, no plate, no bread. | 물건. 분홍은 팔레트 분홍(`#F5A7A0`) 쪽 옅은 색. 진한 분홍빨강이 나오면 탈락. 메뉴에서는 복합어(ハムサンド 등) 안에서만 확인 |

### 6.3 장면 2 식당 (`restaurant`)

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| カレー (a) | 카레 | 1 | word-kare | A shallow oval plain white plate of Japanese curry rice seen from the front and slightly above: a neat mound of white rice on the left half and thick warm brown curry sauce on the right half with a few chunks of soft orange carrot and pale yellow potato, no spoon, no steam. | 물건. 띠 그림 thumb-restaurant와 대상이 같아 새로 그림. 당근·감자 덩이로 조금 다르게. 아이템 후보 `curry_rice`는 밥 색이라 물건이 겹치지 않는다 |
| ヒレ (a) | 안심 | 1 | word-hirekatsu (재사용) | (재사용. 원래 Subject는 2.2 word-hirekatsu) | 재사용. 히라가나 2b ひれかつ와 같은 그림(두툼한 동그란 조각, 단면). allocation이 두 단어를 잇는다 |
| ロース (a) | 등심 | 2 | word-rosu | One wide oval pork loin cutlet with a jagged golden panko crust, sliced crosswise into five strips lined up in a row, each cut face showing pale pink-white meat with a clear thick white band of fat along the top edge, seen from the front and slightly above, no plate, no cabbage. | B 구성. **구별**: 단면 위쪽의 흰 기름 띠가 등심의 단서. ヒレ(동그란 두툼한 조각, 기름 없음), カツ(한 줄을 젓가락으로 듦)와 모양이 다르다 |
| カツ (a) | 커틀릿 | 1 | word-tonkatsu (재사용) | (재사용. 원래 Subject는 `item-art/source/tonkatsu.json`) | 재사용. 젓가락으로 든 돈카츠 한 줄. カツ는 ロースカツ, カツ丼처럼 쓰는 "커틀릿" 일반이라 대표 그림으로 충분하다 |
| メンマ (b) | 죽순 절임 | 2 | word-menma | A small round dark indigo dish heaped with menma: about ten thick flat strips of seasoned bamboo shoot in warm light brown with fine lengthwise lines, seen from the front and slightly above, no chopsticks. | 물건. word-ramen에는 멘마가 없어 겹치지 않는다 |
| マヨ (b) | 마요네즈 (줄임말) | 3 | word-mayo | One soft clear squeeze bottle filled with pale cream yellow mayonnaise, with a plain white cap and a thin star-shaped nozzle, a short curl of mayonnaise coming out of the nozzle, standing upright, completely plain with no label, no logo, no net bag. | 물건, 상표 주의. 일본 대표 상품의 빨간 뚜껑·그물 봉투는 상표 디자인이라 흰 뚜껑으로 적었다. 병만으로는 머스터드·소스와 헷갈릴 수 있어 우선순위 3. 단독 품명이 아니라 明太マヨ처럼 뒤에 붙는 말 |
| オクラ (b) | 오크라 | 2 | word-okura | Two whole okra pods with short stems in muted moss olive and, in front of them, four round okra slices showing a pale cream star-shaped cross section with small white seeds, seen from the front and slightly above, no plate. | 물건, 색 주의. 오크라는 초록이라 MOSS(`#8C9A6B`, 금지 범위 밖)로 적었다. 넓은 면이라 생성 뒤 색 검사 필수. 별 모양 단면이 단서 |

### 6.4 장면 3 술집 (`drinks`)

**구별**: 이 장면은 유리잔이 많다. 잔 모양과 음료 색으로 가른다. 이미 그린 word-wain(다리 달린 잔, 짙은 빨강), word-remonsawa(손잡이 잔, 옅은 레몬색, 레몬 조각)와도 겹치지 않게 했다.

| 단어 | 잔 | 음료 색 | 그 밖의 단서 |
|---|---|---|---|
| ビール | 손잡이 잔 | 금색 | 두꺼운 흰 거품, 얼음 없음 |
| ハイボール | 손잡이 없는 가늘고 긴 잔 | 아주 옅은 금색 | 기포, 얼음, 거품 없음 |
| サワー | 손잡이 잔 | 옅은 보라 | 잔 가장자리의 포도 |
| カシス | 낮고 둥근 잔 | 아래 짙은 보라 + 위 주황 두 층 | 오렌지 조각 |
| コーラ | 곧은 긴 잔 | 거의 검은 갈색 | 기포, 굽은 빨대 |
| ウーロンハイ | 낮고 넓은 잔 | 맑은 붉은 호박색 | 기포 없음, 큰 얼음 |

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| ノンアルコール (a) | 무알코올 | 없음 | - | (그림 없음 권장) | **그림 없음 권장.** 뜻이 "알코올이 없음"이라 그릴 물건이 없다. 무알코올 맥주를 그리면 ビール와 같은 그림이 되어 "맥주"로 읽힌다. 금지 기호(사선 원)는 금지 색 빨강이 넓고 "술 금지"로 잘못 읽힌다. 대안은 6.10 |
| ビール (a) | 맥주 | 1 | word-biru | One thick clear glass beer mug with a sturdy handle, filled with golden yellow beer with a few small bubbles and topped with a thick dome of white foam rising slightly over the rim, seen from the front, the mug plain with no print, no ice. | 물건. 띠 그림 thumb-drinks와 대상이 같아 새로 그림. 거품이 단서 |
| ハイボール (a) | 하이볼 | 1 | word-haiboru | One tall slim straight clear highball glass without a handle, filled with very pale golden whisky soda with many tiny bubbles and three clear ice cubes outlined in pale sky blue, no foam on top, no fruit, no straw, seen from the front, the glass plain with no print. | B 구성. 체인 이자카야는 손잡이 잔(ジョッキ)에도 낸다[지식]. ビール와 가르려고 손잡이 없는 긴 잔으로 |
| サワー (b) | 사와 (과즙 소주 칵테일) | 2 | word-sawa | One clear glass mug with a handle, filled with pale translucent lavender grape sour with ice cubes outlined in pale sky blue and a few small bubbles, a small cluster of three round plum purple grapes hanging on the rim, seen from the front, the glass plain with no print. | B 구성. 사와는 맛이 여러 가지다. 이미 그린 word-remonsawa(레몬)와 겹치지 않게 메뉴에 있는 ぶどうサワー(verification)로 |
| カシス (b) | 카시스 | 3 | word-kashisu | One short round clear tumbler of cassis orange cocktail with two flat color layers, a deep plum purple layer at the bottom and a soft orange layer on top, two clear ice cubes outlined in pale sky blue, and one round orange slice on the rim, seen from the front, no straw. | B 구성. カシス는 단독 품명이 없고 カシスオレンジ 등으로만 쓰인다(verification). 가장 흔한 카시스 오렌지를 그린다. 열매만 그리면 블루베리로 보이기 쉽다. 그림이 "오렌지 칵테일"로 읽힐 수 있어 우선순위 3 |
| コーラ (b) | 콜라 | 2 | word-kora | One tall straight clear glass of cola: very dark brown nearly black fizzy drink with many small bubbles and a few clear ice cubes outlined in pale sky blue at the top, a bent warm yellow straw, seen from the front, the glass plain with no print, no bottle, no can, no logo. | 물건, 상표 주의. 곡선 병과 빨간 캔은 특정 상표 디자인이라 피하고 유리잔에 담은 일반 콜라로. 아이스커피로도 보일 수 있는 약점 |
| ウーロンハイ (b) | 우롱차 소주 | 2 | word-uronhai | One short wide clear tumbler filled with clear reddish amber brown oolong tea, no bubbles, with three large clear ice cubes outlined in pale sky blue, no fruit, no straw, no foam, seen from the front, the glass plain with no print. | B 구성. 소주는 그림에 안 보인다. 우롱차 색이 단서 |

### 6.5 장면 4 편의점 (`konbini`)

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| フランク (a) | 프랑크소시지 | 1 | word-furanku | One thick grilled frankfurter sausage in warm orange brown with a few darker grill marks, on a straight wooden stick, upright with the bare stick end at the bottom, front view, no paper, no mustard, no ketchup. | 물건. 아이템 후보 `frank`(속재료, 꼬치 없는 소시지)와 같은 말이라 꼬치에 세운 모습으로(6.1). 분홍빨강으로 가지 않게 주황 갈색 |
| コロッケ (a) | 고로케 | 1 | word-korokke | One single deep-fried Japanese korokke croquette, a flat thick oval patty like a small fried cutlet, not a potato: its whole outside is a crunchy golden brown breadcrumb panko coating, drawn as many small rounded bumps all along the outline and many small irregular darker golden crumbs scattered over the whole surface. A big bite is taken out of one end, and the bitten end shows a smooth pale cream mashed potato filling inside a thin golden crust rim. Seen from the front and slightly above, lying flat. Only the croquette, no plate, no paper bag, no wrapper, no sauce, no cabbage. | B 구성. **구별**: 오돌토돌한 빵가루 외곽선의 타원형 하나 + 한 입 베어 문 자리의 크림색 감자 속. word-chikin(흰 종이 슬리브), word-hirekatsu(고기 단면)와 다르다. 2026-12-06 Subject를 고침(`tools/word_art_katakana.json`과 같음): 처음 문구(두 개, 반으로 가른 노란 감자 속)는 두 번 다 매끈한 날감자로 나와 탈락해, 하나로 줄이고 "not a potato"와 빵가루 알갱이를 직접 적고 베어 문 자리로 속을 보이게 했다(`docs/design/word-art/brief.md` 5.6 기록, 시드 20261207 통과) |
| スイーツ (b) | 디저트류 | 2 | word-suitsu | One custard pudding in a small round clear plastic cup, pale yellow custard with a dark caramel brown layer on top and a small swirl of white whipped cream, seen from the front and slightly above, no lid, no spoon, no label. | 물건. 상품 분류 이름이라 대표 하나(편의점 푸딩[지식])로 보인다. 기리 설명은 "디저트류"로 해야 "푸딩"으로 외우지 않는다 |
| レシート (b) | 영수증 | 2 | word-reshito | One long narrow strip of white receipt paper slightly curled at the bottom, with a zigzag torn top edge, printed with rows of short thin muted gray blue lines of different lengths in place of text and one short thick line near the bottom, front view, no letters, no numbers. | 물건. 글자 대신 줄. 모델이 가짜 글자·숫자를 그리면 탈락 |
| カップヌードル (b) | 컵라면 상품명 | 1 | word-kappunudoru | One tall tapered paper instant noodle cup, warm off-white with one plain wide pale sky blue band around the middle, its plain paper lid peeled back halfway showing dry wavy pale yellow noodles with a few tiny toppings of soft orange shrimp, warm yellow egg bits and small brown meat cubes, seen from the front and slightly above, no chopsticks, no logo, no writing. | 물건, 상표 주의. 상품명이지만 일반 컵라면 모양으로 알아볼 수 있어 그린다. 실제 상품의 로고와 띠 디자인을 피하려 하늘색 띠. 띠 그림 thumb-konbini(남색 띠, 젓가락)와 띠 색·건더기로 다르게 |
| レジ (b) | 계산대 | 2 | word-reji | One compact cash register seen from the front at a slight angle: a pale cream body with a small blank pale sky blue screen on a short stand, a grid of plain blank square keys and a closed cash drawer at the bottom, no numbers, no letters, no receipt. | 물건. 지금 편의점 계산대는 터치 화면 기계[지식]지만 작은 그림에서는 금전등록기 모양이 더 잘 읽힌다. 키에 숫자가 생기면 탈락 |

### 6.6 장면 5 드럭스토어 (`drugstore`)

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| コスメ (a) | 화장품 | 1 | word-kosume | A small set of makeup standing side by side: one open lipstick with a soft orange red tip in a warm yellow metal case, and one round open compact with a pale sky blue mirror in the lid and a pale peach powder cake, seen from the front and slightly above, no brand marks, no letters. | 물건(묶음 둘). 립스틱은 분홍빨강 금지라 주황빨강 |
| スキンケア (a) | 스킨케어 | 3 | word-sukinkea | One short round pale cream jar of skin cream with its warm wood lid leaning beside it and a smooth swirl of thick white cream showing at the top, and one slim pale cream lotion bottle with a dark indigo cap standing behind the jar, completely plain with no label and no writing. | B 구성. 분류 이름이라 크림 통 + 로션 병으로. コスメ(립스틱·콤팩트), リンス(펌프 병)와 구분되지만 "화장품"과의 경계가 약해 우선순위 3 |
| ネイル (a) | 네일 | 2 | word-neiru | One small square glass bottle of nail polish filled with plum purple polish, with a tall dark indigo cap, and its thin brush lying in front of the bottle with a drop of plum purple on the tip, seen from the front, no label, no hand, no fingers. | 물건. 손은 그리지 않는다. 보라로 분홍빨강을 피함 |
| ヘアカラー (a) | 염색약 | 3 | word-heakara | A small round dark indigo plastic mixing bowl filled with smooth warm brown hair dye cream, a flat hair dye brush with a pointed comb tail resting across the rim, and one small lock of warm wood brown hair tied with a band lying beside the bowl, seen from the front and slightly above. | C 장면의 물건. 상품 상자는 사진·글자가 있어 그리지 않는다. 머리카락 다발로 "염색"을 보이지만 초콜릿 소스로 읽힐 약점. 아이템 후보 `hair_color`(밥 색)와 물건이 겹치지 않는다 |
| ドラッグストア (a) | 드럭스토어 | 2 | word-doraggusutoa | One dark indigo plastic shopping basket with two handles, seen from the front and slightly above, filled with a few plain drugstore goods: a small white medicine box, a pale sky blue pump bottle, a white pleated face mask and a small plain tube, all completely blank with no labels and no writing. | C 장면의 물건. 가게 앞모습은 간판을 비우면 편의점과 구분되지 않아 장바구니로. 노란 바구니는 특정 체인 색이라[지식] 남색. word-shanpu·word-masuku와 같은 물건이 들어 있어 "드럭스토어에서 사는 것"이 보인다 |
| クスリ (b) | 약 | 1 | word-kusuri | One blister pack sheet of medicine seen from the front at a slight tilt: a flat rounded rectangle in pale sky blue silver with two rows of five round white tablets in clear bubbles, one bubble pressed open and empty, no writing on the foil. | 물건. 띠 그림 thumb-drugstore(약병)와 다른 물건으로. 은색은 옅은 회색이라 지워지기 쉬워 하늘색 쪽 |
| リンス (b) | 린스 | 3 | word-rinsu | One conditioner pump bottle seen from the front: a tall rounded bottle in soft pale pink with a white pump head and nozzle, and a small round dollop of thick white conditioner cream on the tip of the nozzle, the bottle completely plain with no label and no writing. | B 구성. 이미 그린 word-shanpu(하늘색 펌프 병)와 모양이 같아 병 색과 크림으로만 갈린다. 샴푸로 보일 약점이라 우선순위 3. 분홍은 옅은 분홍(`#F5A7A0`) |
| マツキヨ (b) | 마쓰모토키요시 (줄임말) | 없음 | - | (그림 없음 권장) | **그림 없음 권장.** 가게 이름(상표)이다. 로고·간판 색 없이 그리면 일반 드럭스토어가 되어 ドラッグストア 그림과 같아지고, 로고를 그리면 상표를 그리게 된다. 대안은 6.10 |

### 6.7 장면 6 호텔 (`hotel`)

**구별**: 호텔 관련 말이 여러 장면에 있다. ホテル(공항 장면)는 건물 바깥, ルーム은 객실 문, ツイン은 침대 둘, word-beddo(이미 그림)는 침대 하나, フロント는 나무 카운터와 벨, カウンター(공항)는 수하물 저울과 가방, トイレ는 변기 하나, ユニットバス는 욕조·변기·세면대가 한 방에 있는 모습.

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| フロント (a) | 프런트 | 1 | word-furonto | A hotel front desk counter seen straight from the front: a wide warm wood brown counter with a pale cream top, one round shiny warm yellow metal service call bell sitting on top in the middle, and a small plain dark indigo key tray beside it, no people, no sign, no letters. | C 장면의 물건. 호출 벨이 단서 |
| ルーム (a) | 방 | 2 | word-rumu | One hotel room door seen straight from the front: a closed dark indigo door in a pale cream frame, a slim warm yellow metal handle, a small card key lock panel above the handle, and a small completely blank pale cream plate beside the door at eye level, no number, no letters, no walls beyond the frame. | C 장면의 물건. 띠 그림 thumb-hotel이 방 열쇠라 겹치지 않게 객실 문으로. 문 번호판은 비운다 |
| ツイン (a) | 트윈룸 | 2 | word-tsuin | Two identical neatly made single hotel beds side by side seen from the front at a slight angle, each with a low warm wood frame, a smooth white duvet and one plain white pillow, with a small warm wood nightstand and a small lamp with a pale cream shade between them. | B 구성. word-beddo(침대 하나, 베개 둘)와 침대 수·협탁으로 구분 |
| チェックイン (a) | 체크인 | 2 | word-chekkuin | One free-standing hotel self check-in kiosk seen from the front at a slight angle: a slim pale cream body on a short base, a tilted blank pale sky blue touch screen near the top, and a slot below it with one plain white card key sticking halfway out, no letters, no numbers, no logo. | C 장면의 물건. 단어의 현장이 자동 체크인기다(allocation 5.6, [공식 25]). 카드 키가 나오는 것이 단서. word-kippuuriba(발매기)와 비슷해 기둥형·카드 키로 구분. "체크인한다"는 행동은 그림으로 약하다 |
| ロビー (a) | 로비 | 3 | word-robi | A small hotel lobby seating corner seen from the front: one long low dark indigo sofa with two cushions, a small round warm wood coffee table in front of it, and one tall potted plant in a pale cream pot at the side with muted moss olive leaves. | C 장면의 물건. "소파"로 읽힐 약점이라 우선순위 3. 잎은 MOSS로(초록 금지) |
| ケトル (b) | 전기주전자 | 2 | word-ketoru | One electric kettle seen from the front at a slight angle: a rounded pale cream body with a short spout, a dark indigo handle and lid button, standing on a flat round dark indigo power base with a short cord, no steam, no letters, no light. | 물건 |
| トイレ (b) | 화장실 | 1 | word-toire | One western-style toilet seen from the front at a slight angle: a white bowl with the seat and lid closed, a white tank behind it, and a small pale cream control panel attached at the side of the seat with a few plain round blank buttons, no letters, no symbols. | 물건. 옆의 비데 조작판이 일본 화장실의 단서. 버튼에 그림 기호가 생기면 탈락 |
| ユニットバス (b) | 일체형 욕실 | 3 | word-yunittobasu | A compact hotel unit bathroom seen from the open doorway: smooth pale cream molded walls and floor all in one piece, a small white bathtub along the back with a pale sky blue shower curtain pulled to one side, a white toilet next to the tub, and a small white washbasin on the wall, no people, no towels. | B 구성. **공통 끝 문장의 "no floor"를 뺀다**(한 덩어리 욕실이 뜻). word-ofuro(편백 욕조), word-toire(변기 하나)와 구분. 물건이 많아 작은 크기에서 흐릴 수 있어 우선순위 3 |

### 6.8 장면 7 렌터카·주유 (`rentacar`)

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| レンタカー (a) | 렌터카 | 1 | word-rentaka | One small rounded compact car seen from the side: a pale cream body, pale sky blue windows, black tires with plain light silver gray wheels, no roof sign, no license plate, no logo, no letters. | 물건. 렌터카 번호판의 わ·れ는 글자라 그리지 않아 그림은 "차"로 읽힌다(뜻과 어긋나지는 않음). 띠 그림 thumb-rentacar(정면, 주황빨강)와 색·옆모습으로, タクシー(남색, 지붕 표시등)와 구분 |
| スマホ (a) | 스마트폰 | 2 | word-sumaho | One smartphone standing upright seen from the front: a rounded rectangle with a dark indigo body, a blank pale sky blue screen with no icons, and a small camera dot at the top, no letters, no hand. | 물건 |
| カーナビ (a) | 내비게이션 | 2 | word-kanabi | One car navigation screen seen from the front: a wide dark charcoal gray frame with a few blank round buttons along the side, showing a simple flat map of pale cream roads on a pale sky blue background with one thick warm yellow route line and a small soft orange red arrow marker, no letters, no numbers, no green. | 물건. 지도에 공원 초록이 생기기 쉬워 no green. 차 안 계기판은 그리지 않는다 |
| セルフ (b) | 셀프 주유소 | 1 | word-serufu | One self-service gas station pump seen from the front: a tall boxy pale cream pump with a dark indigo top band, a blank pale sky blue touch screen in the middle, and three fuel nozzles hanging in holsters on the side, one soft orange red, one warm yellow and one dark charcoal, the pump completely blank with no letters, no numbers, no logo. | C 장면의 물건. 주유기 한 대. "혼자 넣는다"는 터치 화면으로만 약하게 보인다. word-gasorin(노즐 하나와 호스)과 주유기 전체로 구분. 노즐 색은 6.10 ハイオク 참고(셋째 노즐은 초록 대신 짙은 회색) |
| ハイオク (b) | 고급휘발유 | 없음 | - | (그림 없음 권장) | **그림 없음 권장.** 고급휘발유는 보통 휘발유와 겉모습이 같아 노즐 색으로만 가를 수 있다. 일본은 레귤러 빨강, 하이오크 노랑, 경유 초록 노즐이 일반적이라고 알고 있다[지식, 조사 필요]. 그런데 이미 그린 word-gasorin이 노란 노즐이라 새로 그리면 ガソリン과 같은 그림이 된다. 대안은 6.10 |
| オイル (b) | 엔진오일 | 3 | word-oiru | One old-fashioned metal oil can with a round dark indigo body, a pale cream handle on top and a long thin straight spout, with one round drop of golden amber oil at the tip of the spout, seen from the side, no label, no letters. | 물건. 실제 엔진오일은 플라스틱 통[지식]이지만 작은 그림에서는 기름통 모양이 더 잘 읽힌다. "오일 교환"의 뜻은 약해 우선순위 3 |
| カード (b) | 카드 | 2 | word-kado | One plain credit card seen from the front, slightly tilted: a rounded rectangle in dark indigo with a small warm yellow chip on the left and one thin pale sky blue stripe along the bottom, no numbers, no letters, no logo. | 물건. 숫자가 생기면 탈락. word-pasupoto(남색 책자 + 노란 원)와 색이 같아 칩·얇은 판 모양으로 구분 |

### 6.9 장면 8 공항 (`airport`)

| 단어 | 뜻 | 우선순위 | 파일 이름 | Subject | 방식·비고 |
|---|---|---|---|---|---|
| タクシー (a) | 택시 | 1 | word-takushi | One Japanese taxi seen from the side: a tall boxy rounded car in dark indigo with pale sky blue windows, a small blank warm yellow lamp sign standing on the roof, and black tires with plain silver gray wheels, no letters, no numbers, no logo, no checkered pattern. | 물건. 지붕 표시등이 단서(글자는 넣지 않음). word-rentaka(크림색, 표시등 없음)와 구분. 일본 택시 색은 회사마다 달라 남색은 한 예[지식] |
| ターミナル (a) | 터미널 | 1 | word-taminaru | A wide low modern airport terminal building seen from the front and slightly above: a long glass front in pale sky blue under a big gently curved warm off-white roof, and a slim control tower with a rounded dark indigo top at one end, no airplanes, no letters, no signs. | 물건. **구별**: 넓고 낮은 유리 건물 + 관제탑. ホテル(높고 좁은 건물, 창 줄)와 다르다 |
| ホテル (a) | 호텔 | 2 | word-hoteru | One tall narrow city hotel building seen from the front: a pale cream tower with even rows of small pale sky blue windows, a dark indigo entrance canopy at the bottom and a completely blank dark indigo sign board on the roof, no letters, no logo. | 물건. 이 장면에서는 리무진버스 행선지로 나오는 말. ルーム·ツイン(객실 안)과 건물 바깥으로 구분 |
| モノレール (a) | 모노레일 | 2 | word-monoreru | A short rounded monorail train of two cars seen from the side, riding on top of a single thick warm beige concrete beam held up by one T-shaped pillar, the train body warm off-white with one soft orange red stripe and pale sky blue windows, no letters, no logo. | 물건. 굵은 선로 하나 위에 걸터앉은 모양이 단서. 실제 노선 도장은 따르지 않는다. word-basu(크림색 + 남색 줄)와 줄 색을 다르게. 콘크리트를 회색으로 쓰면 지워질 수 있어 beige |
| カウンター (b) | 카운터 | 2 | word-kaunta | One airport check-in counter seen from the front: a long low pale cream desk with a flat baggage scale belt set into the front, a blank dark indigo display panel standing above it, and one plain warm yellow suitcase standing on the scale, no people, no letters, no numbers. | C 장면의 물건. フロント(나무 카운터·벨)와 수하물 저울·가방으로 구분. 공항의 カウンター는 체크인 말고도 있지만 대표로 |
| エアライン (b) | 항공사 | 3 | word-earain | The tail fin of a passenger airplane seen from the side, standing up from a short section of the rear body: a tall swept-back tail in dark indigo with two plain broad warm yellow diagonal stripes, the body warm off-white, no letters, no logo. | C 장면의 물건. 항공사를 꼬리 날개 도장으로 가르는 점을 이용. "비행기"로 읽힐 수 있어 우선순위 3. 그림 없음으로 돌려도 된다(6.10). 복합어 "エアラインインフォメーション"의 앞부분 |
| フライト (b) | 항공편 | 2 | word-furaito | One small rounded passenger airplane climbing upward at an angle seen from the side, warm off-white body with a dark indigo tail and pale sky blue windows, landing gear tucked away, with two small soft white clouds outlined in pale sky blue below it, no letters, no logo, no trail. | C 장면의 물건. 띠 그림 thumb-airport(옆모습 비행기)와 대상이 같아 기울어 오르는 모습과 구름으로. "항공편"이 "비행"으로 가깝게 읽힌다 |
| エスカレーター (b) | 에스컬레이터 | 2 | word-esukareta | One escalator seen from the side: a diagonal run of flat pale silver blue steps rising from lower left to upper right between two dark indigo side panels with a black handrail on top, flat landing plates at the bottom and top, no people, no signs. | 물건 |

### 6.10 그리는 순서와 정할 것

**순서** (`gen_word_art.py --only`로 한 번에 한 장. 재사용 2개는 생성 없음, 그림 없음 3개는 넣지 않음):

| 차례 | 우선순위 | 파일 (장면 순서) | 장수 |
|---|---|---|---|
| 1 | 1 | aisu, tosuto, kohi, kare, biru, haiboru, furanku, korokke, kappunudoru, kosume, kusuri, furonto, toire, rentaka, serufu, takushi, taminaru | 17 |
| - | 1 | hire → word-hirekatsu, katsu → word-tonkatsu 연결 | 0 |
| 2 | 2 | rate, miruku, hamu, rosu, menma, okura, sawa, kora, uronhai, suitsu, reshito, reji, neiru, doraggusutoa, rumu, tsuin, chekkuin, ketoru, sumaho, kanabi, kado, hoteru, monoreru, kaunta, furaito, esukareta | 26 |
| 3 | 3 | mayo, kashisu, sukinkea, heakara, rinsu, robi, yunittobasu, oiru, earain | 9 |

- 우선순위 1 끝에 장면별 확인 시트(`katakana_word_art_sheet.py`)를 한 번 보고, 구별 표(6.4, 6.7)대로 짝이 갈리는지 본 뒤 2로 넘어가기를 권한다.

**그림 없음 권장 3개의 대안** (PM·사용자 결정):

| 단어 | 대안 1 | 대안 2 |
|---|---|---|
| ノンアルコール | 그림 없이 둔다 (권장) | 방식 A: 빈 메뉴판(이자카야 나무 메뉴 판)에 ノンアルコール를 KanjiVG 획으로 합성. 7자라 판이 넓어야 하고, 그림이 글자 반복일 뿐이라 효과가 작다 |
| マツキヨ | 그림 없이 둔다 (권장) | word-doraggusutoa 재사용. 기리 설명이 "드럭스토어 체인 이름"이면 어긋나지 않는다 |
| ハイオク | 그림 없이 둔다 | 노즐 색 조사 후, 맞다면 word-gasorin(노란 노즐)을 ハイオク로 옮기고 ガソリン은 빨간(레귤러) 노즐로 다시 그린다. 이미 통과한 그림 하나를 다시 그리는 일이 생긴다 |

**조사 필요** (researcher에게 넘길 질문):

1. 일본 셀프 주유소 노즐 색: 레귤러·하이오크·경유가 빨강·노랑·초록으로 정해져 있는가(업계 기준인지, 회사마다 다른지). word-gasorin(노란 노즐)과 ハイオク, セルフ 그림에 걸린다.
