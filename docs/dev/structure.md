# 앱 코드 구조: 콘텐츠와 재료

2026-12-07 구조 정리(동작 변화 없음)의 결과다. 콘텐츠(단어, 글자, 장면 등)와 그 재료(그림 에셋, 소리 파일, 획 데이터, 힌트)가 어디서 이어지는지 적는다.
에셋 이름이나 소리 판정을 바꿀 때는 아래 표의 "정하는 곳" 한 군데만 고친다.

## 1. 도메인 객체와 재료

### 단어 (`TripWord`, KanaTrip/Content/SceneContent.swift)

| 재료 | 얻는 법 | 정하는 곳 | 데이터 |
|---|---|---|---|
| 그림(정지) | `word.art?.image` | `WordArt.imageName` = `WordArt-{name}` (Content/WordArt.swift) | 장면 JSON의 `art`, 에셋 Assets.xcassets |
| 그림(움직임) | `WordLottie.load(art:)` | `WordArt.lottieResource` = `word_{name}.lottie(.json)` | Resources/word_*.lottie.json |
| 소리 | `word.voice` → `WordVoice` | `WordVoice.resolve` (Content/ContentVoice.swift) | Resources/Voice/voice_index.json의 `word`, m4a |
| 읽기·뜻·기리 설명 | `word.reading`, `meaning`, `giri` | 장면 JSON | hiragana/katakana_scenes.json |

`WordVoice`는 셋 중 하나다.

| 값 | 언제 | 소리 버튼(`isAvailable`) | 듣기 문항(`hasRecording`) | Speaker |
|---|---|---|---|---|
| `.recorded(file:)` | 목록에 있고 파일이 번들에 있음 | 둔다 | 낸다 | 파일 재생 |
| `.synthesized` | 목록을 못 읽음, 또는 목록에 있으나 파일이 없음 | 둔다 | 내지 않는다 | 내장 음성 |
| `.none` | 목록에 없음(`missingWords`: ハイオク, ヒレ) | 두지 않는다 | 내지 않는다 | (불리면) 내장 음성 |

문자열만 있는 곳(퀴즈 문항 `QuizItem.word`, 말하기 연습)은 `WordVoice.bundled(text)`를 쓴다.

### 글자 (`Kana`, KanaTrip/Writing/KanaStrokes.swift)

| 재료 | 얻는 법 | 정하는 곳 | 데이터 |
|---|---|---|---|
| 획(기본 46자) | `library.kana(char)` | `KanaStrokeStore` | *_strokes.json `kana` |
| 획(+ 탁음·반탁음) | `library.strokeKana(char)` | 같음 | `voiced` |
| 획(+ ー ッ, 그리기 전용) | `library.glyphKana(char)` | 같음 | `extras` |
| 소리 | `kana.voice`, `KanaVoice.bundled(char)` | `KanaVoice.resolve` (Content/ContentVoice.swift) | voice_index.json의 `kana`, `silentKana` |
| 내장 음성 표기(へ → ヘ) | `KanaVoice.synthesized(spoken:)` | `SpeechStyle.kanaOverrides` (App/Speaker.swift) | 코드 |
| 외우는 힌트(N1) | `library.readHint(char)` | `ContentLibrary` | kana_read_hints.json |
| 쓰기 포인트(L2) | `library.writingTip(char)` | `ContentLibrary.writingTip` (획 데이터 `tip`, 없으면 규칙 카드 대사) | *_tips.json, rule_cards.json |
| 헷갈리는 짝·짝 대사·쓰기 힌트 | `confusablePartners`, `pairLine`, `writeHint` | `ContentLibrary` | confusable_pairs.json |
| 파생 글자(탁음·요음 등) | `library.derivedKana` | `ReadingRules` | derived_kana.json |

`KanaVoice`는 `.silent`(っ·ッ·ー), `.recorded(file:)`, `.synthesized(spoken:)`다. 가타카나는 같은 소리의 히라가나 파일을 쓴다(`VoiceIndex.fileName`).
소리 파일 위치 규칙(확장자 m4a, `Voice` 폴더)은 `VoiceIndex.url(of:)` 한 곳이다. 파일 이름 자체는 voice_index.json이 정한다.

### 장면 (`TripScene`, KanaTrip/Content/SceneContent.swift)

| 재료 | 얻는 법 | 정하는 곳 |
|---|---|---|
| 썸네일 | `scene.art.thumbnailName` | `SceneArt` = `SceneThumb-{id}`, 대체 `SceneThumb-placeholder` (Content/SceneArt.swift) |
| 지도 건물 | `scene.art.mapBuildingName` | `SceneArt` = `map_building_{id}` |
| 지도 띠 그림(건물 → 썸네일 → 대체) | `SceneArt.mapBandImage` | `SceneArt` |
| 지도 스티커 | `MapSticker.assetName` | `map_sticker_{art}` (Home/Map/MapData.swift), 자리는 map.json |
| 홈 바탕 풍경 | `SkinStore.shared.backdrops.backdrop(forScene:)` | `Backdrop.stripAssetName`/`thumbAssetName` = `Backdrop-{id}`/`BackdropThumb-{id}` (Skin/BackdropModel.swift), backdrops.json |
| SF Symbols 아이콘 | `scene.icon` | 장면 JSON |

### 그 밖 (이번에 손대지 않음, 이미 한 곳에서 정함)

| 대상 | 정하는 곳 |
|---|---|
| 리워드 아이템 그림 | `RewardArt.layerAsset` = `Item-{id}`, `thumbnailAsset` = `ItemThumb-{id}` (Rewards/GiriView.swift) |
| 기리 움직임 | Resources/giri.lottie.json (Giri/GiriLottie.swift) |
| 색 스킨 | skins.json, `SkinToken.assetName` |

## 2. 새 재료를 더할 때 고칠 곳

**새 단어**
1. 장면 JSON(`hiragana_scenes.json` 또는 `katakana_scenes.json`)의 단계 `words`에 넣는다. 그림이 있으면 `"art": "이름"`.
2. 소리: `tools/gen_voice_qwen.py`로 m4a를 만들고 voice_index.json의 `word`에 표기 → 파일 이름을 넣는다. 만들지 못하면 `missingWords`에 넣는다(소리 버튼이 숨는다).
3. 코드는 고치지 않는다. `ContentMediaTests`가 그림 에셋과 소리 판정을 확인한다(단어 수가 바뀌면 그 테스트와 `SceneContentTests`·`KatakanaTests`의 개수를 고친다).

**새 단어 그림**
1. 정지 그림: 이미지 에셋 `WordArt-{name}`을 Assets.xcassets에 넣는다(`tools/place_word_art.py`).
2. 움직이는 그림(선택): `Resources/word_{name}.lottie.json`(`tools/build_word_lottie.py`). `still` 마커가 있어야 한다.
3. 장면 JSON의 단어에 `"art": "{name}"`.
4. 이름 규칙을 바꾸려면 `WordArt`와 위 도구 두 개를 같이 고친다(아래 3번).

**새 소리(글자)**: voice_index.json의 `kana`에 히라가나 키로 넣는다. 가타카나는 따로 넣지 않는다. 소리 없는 글자는 `silentKana`.

**새 장면**: 장면 JSON, 에셋 `SceneThumb-{id}`와 `map_building_{id}`, map.json의 자리. 그림이 없으면 `SceneThumb-placeholder`로 그린다.

## 3. 이번에 하지 않은 구조화 후보

| 후보 | 하지 않은 이유 |
|---|---|
| `Speaker.speak`가 `WordVoice`/`KanaVoice`를 직접 받기 | 퀴즈 문항(`QuizItem`)과 규칙 카드가 표기 문자열을 들고 있어 부르는 곳 15곳 정도가 바뀐다. 지금은 `Speaker` 안에서 같은 판정(`SpeechStyle.plan` → `KanaVoice`/`WordVoice`)을 쓰므로 결과는 한 곳에서 나온다. |
| `QuizItem`이 단어·글자 객체를 들기 | `QuizItem`은 저장되는 진도(`Codable`)라 형식을 바꾸면 진도 옮기기가 필요하다. |
| `VoiceIndex`를 App/Speaker.swift에서 Content로 옮기기 | 파일 이동만이라 이득이 작고 diff가 커진다. 다음에 Speaker를 손볼 때 같이 한다. |
| 글자 재료를 한 값(`KanaProfile` 등)으로 묶기 | 힌트·짝·쓰기 힌트는 각각 한 화면에서만 쓴다. 묶으면 부르는 곳보다 타입이 늘어난다. |
| 히라가나 ↔ 가타카나 변환 | `VoiceIndex.hiraganaForm`(소리)과 `ChoiceMaker.katakanaForm`(소리 짝)에 나뉘어 있다. `KanaScript` 쪽 유틸로 모을 만하나 소리·퀴즈 양쪽 테스트를 같이 봐야 한다. |
| 말하기 연습 단어(`SpeechTrialWord`) | 디버그 전용 화면의 따로 된 단어 타입이다. `WordVoice.bundled(text)`로 소리만 맞췄다. |
| `KanaStrokeStore`가 획 JSON을 여러 번 읽음 | 구조가 아니라 성능 문제다(앱 시작 때 `ContentLibrary`와 `rivalTable`이 따로 읽는다). |
| MapTests의 `map_sticker_` 이름 | 테스트가 이름을 직접 적어 두는 것은 독립 확인이라 그대로 두었다. |

### 파이썬 도구(`tools/`)의 이름 규칙 중복 (이번에 고치지 않음)

앱의 이름 규칙이 도구에도 따로 적혀 있다. 규칙을 바꾸면 아래를 같이 고쳐야 한다. 공통 모듈(예: `tools/asset_names.py`)로 모으는 것이 후보다.

| 규칙 | 앱(한 곳) | 같은 규칙을 적은 도구 |
|---|---|---|
| `WordArt-{name}`, `word_{name}.lottie.json` | `WordArt` | place_word_art.py, build_word_lottie.py, build_map.py, build_map_art.py, katakana_word_art_sheet.py, lottie_steam.py, build_giri_lottie.py |
| 소리 파일 이름(`kana_*`, `word_*`)과 voice_index.json | voice_index.json + `VoiceIndex.url(of:)` | gen_voice.py, gen_voice_qwen.py, verify_voice.py, check_hiragana_scenes.py, build_kana_read_hints.py 등 |
| `SceneThumb-{id}`, `map_building_{id}`, `map_sticker_{art}` | `SceneArt`, `MapSticker.assetName` | build_map_art.py, compose_scene_thumb.py, place_scene_thumbs.py |
| `Item-{id}`, `ItemThumb-{id}`, `Backdrop-{id}`, `BackdropThumb-{id}` | `RewardArt`, `Backdrop` | place_item_art.py, make_backdrop_art.py |
