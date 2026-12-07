import Testing
import UIKit
@testable import KanaTrip

/// 콘텐츠와 재료(그림·소리)를 잇는 값 타입 (docs/dev/structure.md).
/// 2026-12-07 구조 정리 때 뷰·Speaker·듣기 문항이 각자 하던 판정을 옮겼다. 예전 판정을 여기 그대로 적어 두고 결과가 같은지 본다.
@Suite("콘텐츠 재료")
struct ContentMediaTests {
    private let library = ContentLibrary.shared
    private var allWords: [TripWord] { library.steps.flatMap(\.words) }

    // MARK: 단어 그림

    @Test func wordArtAssetNames() {
        let art = WordArt(name: "tonkatsu")
        #expect(art.imageName == "WordArt-tonkatsu")
        #expect(art.lottieResource == "word_tonkatsu.lottie")
    }

    /// 데이터의 `art`는 이름 문자열 그대로 읽힌다(JSON 형식은 바뀌지 않았다).
    @Test func wordArtDecodesFromPlainString() throws {
        struct Holder: Decodable { let art: WordArt? }
        let some = try JSONDecoder().decode(Holder.self, from: Data(#"{"art": "ofuro"}"#.utf8))
        #expect(some.art == WordArt(name: "ofuro"))
        let none = try JSONDecoder().decode(Holder.self, from: Data("{}".utf8))
        #expect(none.art == nil)
    }

    /// 그림이 있는 단어(히라가나 61, 가타카나 32)는 모두 정지 그림 에셋을 찾는다.
    @Test func everyWordArtFindsItsImage() {
        let hiragana = library.steps(.hiragana).flatMap(\.words).compactMap(\.art)
        let katakana = library.steps(.katakana).flatMap(\.words).compactMap(\.art)
        #expect(hiragana.count == 61)
        #expect(katakana.count == 32)
        for art in hiragana + katakana {
            #expect(art.image != nil, "\(art.imageName)")
        }
    }

    /// 움직이는 그림 파일이 있는 단어 그림은 같은 이름 규칙으로 찾는다(파일 18개, 모두 히라가나).
    @Test func lottieFilesFollowTheSameName() {
        let names = Set(allWords.compactMap(\.art))
        let withLottie = names.filter { $0.lottieURL() != nil }
        #expect(withLottie.count == 18)
        #expect(withLottie.contains(WordArt(name: "udon")))
    }

    // MARK: 단어 소리

    private func sampleIndex() throws -> VoiceIndex {
        let json = """
        {"kana": {"す": "kana_su", "あ": "kana_a", "ど": "kana_do"},
         "word": {"すし": "word_sushi", "かつ丼": "word_katsudon"},
         "silentKana": ["っ"], "missingKana": [], "missingWords": ["いか"]}
        """
        return try JSONDecoder().decode(VoiceIndex.self, from: Data(json.utf8))
    }

    @Test func wordVoiceKinds() throws {
        let index = try sampleIndex()
        let all: (String) -> Bool = { _ in true }
        let none: (String) -> Bool = { _ in false }
        #expect(WordVoice.resolve("すし", index: index, fileExists: all) == .recorded(file: "word_sushi"))
        #expect(WordVoice.resolve("いか", index: index, fileExists: all) == .none)
        // 목록에 있지만 파일이 없으면 버튼은 두고 내장 음성으로 읽는다(예전 동작).
        #expect(WordVoice.resolve("すし", index: index, fileExists: none) == .synthesized)
        // 소리 목록을 읽지 못하면 버튼은 두고 내장 음성으로 읽는다.
        #expect(WordVoice.resolve("すし", index: nil, fileExists: all) == .synthesized)
        #expect(!WordVoice.none.isAvailable && WordVoice.synthesized.isAvailable)
        #expect(WordVoice.recorded(file: "x").hasRecording && !WordVoice.synthesized.hasRecording)
    }

    /// 번들의 모든 단어에서 새 판정이 예전 세 곳(소리 버튼, 듣기 문항, Speaker)의 판정과 같다.
    @Test func wordVoiceMatchesOldRules() throws {
        let index = try #require(VoiceIndex.bundled)
        for word in allWords {
            let voice = word.voice
            // 예전 `VoiceIndex.wordSoundAvailable`
            #expect(voice.isAvailable == index.hasWordSound(word.text), "\(word.text)")
            // 예전 `ListenOptions.bundled`의 wordHasSound
            let oldListen = index.fileName(for: word.text, as: .word).map { VoiceIndex.url(of: $0) != nil } ?? false
            #expect(voice.hasRecording == oldListen, "\(word.text)")
            // 예전 `SpeechStyle.plan`(.word)
            let oldPlan: SpeechPlan = if let name = index.fileName(for: word.text, as: .word), VoiceIndex.url(of: name) != nil {
                .file(name: name, repeats: 1)
            } else {
                .synthesized(text: word.text, repeats: 1)
            }
            #expect(SpeechStyle.plan(voice, text: word.text) == oldPlan, "\(word.text)")
        }
        // 지금 데이터: 소리 목록에 있는 단어는 모두 녹음 파일이 번들에 있다(내장 음성으로 내려가는 단어가 없다).
        #expect(!allWords.contains { $0.voice == .synthesized })
    }

    // MARK: 글자 소리

    @Test func kanaVoiceKinds() throws {
        let index = try sampleIndex()
        let all: (String) -> Bool = { _ in true }
        #expect(KanaVoice.resolve("す", index: index, fileExists: all) == .recorded(file: "kana_su"))
        // 가타카나는 같은 소리의 히라가나 파일
        #expect(KanaVoice.resolve("ド", index: index, fileExists: all) == .recorded(file: "kana_do"))
        #expect(KanaVoice.resolve("っ", index: index, fileExists: all) == .silent)
        #expect(KanaVoice.resolve("ッ", index: index, fileExists: all) == .silent)
        #expect(KanaVoice.resolve("ー", index: index, fileExists: all) == .silent)
        // 목록에 없는 글자, 파일이 없는 글자, 목록을 못 읽은 경우는 내장 음성(へ → ヘ)
        #expect(KanaVoice.resolve("へ", index: index, fileExists: all) == .synthesized(spoken: "ヘ"))
        #expect(KanaVoice.resolve("す", index: index, fileExists: { _ in false }) == .synthesized(spoken: "す"))
        #expect(KanaVoice.resolve("っ", index: nil, fileExists: all) == .synthesized(spoken: "っ"))
    }

    /// 앱에 나오는 모든 칸(기본 글자, 탁음·반탁음, 파생 글자 표, 단어 칸)에서 새 판정이 예전 판정과 같다:
    /// 듣기 문항의 kanaHasSound, 규칙 카드의 소리 없음, Speaker의 읽기 계획.
    @Test func kanaVoiceMatchesOldRules() throws {
        let index = try #require(VoiceIndex.bundled)
        var chars = Set(library.steps.flatMap(\.kana))
        chars.formUnion(library.derivedKana.keys)
        chars.formUnion(allWords.flatMap(\.kanaUnits).map(\.kana))
        chars.formUnion(["ー", "ッ", "っ"])
        #expect(chars.count > 200)
        for char in chars {
            let voice = KanaVoice.bundled(char)
            let oldSilent = index.isSilent(char, as: .kana)
            #expect(voice.isSilent == oldSilent, "\(char)")
            let oldListen = !oldSilent && (index.fileName(for: char, as: .kana).map { VoiceIndex.url(of: $0) != nil } ?? false)
            #expect(voice.hasRecording == oldListen, "\(char)")
            let oldPlan: SpeechPlan = if oldSilent {
                .silent
            } else if let name = index.fileName(for: char, as: .kana), VoiceIndex.url(of: name) != nil {
                .file(name: name, repeats: 1)
            } else {
                .synthesized(text: SpeechStyle.spokenText(char, as: .kana), repeats: 1)
            }
            #expect(SpeechStyle.plan(voice) == oldPlan, "\(char)")
        }
        #expect(library.kana("ア")?.voice == KanaVoice.bundled("あ"))
    }

    // MARK: Speaker가 받는 값 (SpeakTarget)

    /// 예전 `Speaker.speak(text, as: kind)`가 안에서 하던 판정(`SpeechStyle.plan(for:as:index:fileExists:)`)을 그대로 적은 것.
    private func oldPlan(_ text: String, as kind: SpeechKind, index: VoiceIndex) -> SpeechPlan {
        let fileExists = VoiceIndex.bundledFileExists
        switch kind {
        case .kana: return SpeechStyle.plan(KanaVoice.resolve(text, index: index, fileExists: fileExists))
        case .word: return SpeechStyle.plan(WordVoice.resolve(text, index: index, fileExists: fileExists), text: text)
        }
    }

    /// 앱의 모든 칸과 단어에서, 부르는 곳이 넘기는 값의 읽기 계획이 예전과 같다.
    /// 글자·단어 객체로 만든 값(`.kana(kana)`, `.word(word)`)과 표기로 만든 값(`.bundled`)도 서로 같다.
    @Test func speakTargetMatchesOldSpeakerPlan() throws {
        let index = try #require(VoiceIndex.bundled)
        var chars = Set(library.steps.flatMap(\.kana))
        chars.formUnion(library.derivedKana.keys)
        chars.formUnion(allWords.flatMap(\.kanaUnits).map(\.kana))
        chars.formUnion(["ー", "ッ", "っ"])
        for char in chars {
            let target = SpeakTarget.bundled(char, as: .kana)
            #expect(target.text == char && target.kind == .kana)
            #expect(SpeechStyle.plan(target) == oldPlan(char, as: .kana, index: index), "\(char)")
            if let kana = library.strokeKana(char) {
                #expect(SpeakTarget.kana(kana) == target, "\(char)")
            }
        }
        for word in allWords {
            let target = SpeakTarget.word(word)
            #expect(target == .bundled(word.text, as: .word), "\(word.text)")
            #expect(target.kind == .word)
            #expect(SpeechStyle.plan(target) == oldPlan(word.text, as: .word, index: index), "\(word.text)")
        }
        // 녹음이 있는 ぱ(2026-12-07 최종 적용 8)는 파일, 내장 음성으로 읽는 글자(ぶ うぉ)와 녹음이 없는 단어는 예전처럼 내장 음성이다.
        #expect(SpeechStyle.plan(.bundled("ぱ", as: .kana)) == .file(name: "kana_pa", repeats: 1))
        #expect(SpeechStyle.plan(.bundled("パ", as: .kana)) == .file(name: "kana_pa", repeats: 1))
        #expect(SpeechStyle.plan(.bundled("ぶ", as: .kana)) == .synthesized(text: "ぶ", repeats: 1))
        #expect(SpeechStyle.plan(.bundled("ヒレ", as: .word)) == .synthesized(text: "ヒレ", repeats: 1))
        #expect(SpeechStyle.plan(.bundled("っ", as: .kana)) == .silent)
    }

    /// 퀴즈 문항은 표기만 든다(저장 형식). 소리 값으로 바꾸는 곳(`QuizItem.sound(as:)`, `answerSound`)이
    /// 예전 부르는 곳의 식과 같은 표기·종류를 넘긴다.
    @Test func quizItemSoundMatchesOldCallSites() {
        func item(_ kind: QuizKind, kana: String?, word: String?) -> QuizItem {
            QuizItem(id: 1, kind: kind, kana: kana, word: word, answer: "x", wrongs: [], isReview: false)
        }
        let items = [
            item(.readingChoice, kana: "す", word: nil),
            item(.listenKana, kana: "ド", word: nil),
            item(.romajiChoice, kana: "ぱ", word: nil),
            item(.wordReading, kana: nil, word: "すし"),
            item(.listenWord, kana: nil, word: "カウンター"),
            item(.recallWrite, kana: "へ", word: nil),
        ]
        for item in items {
            // 예전 ChapterQuizView.playAnswerSound / prepareAnswerSound: 단어가 있으면 단어, 아니면 글자.
            let oldAnswer: (String, SpeechKind)? = if let word = item.word { (word, .word) }
                else if let kana = item.kana { (kana, .kana) } else { nil }
            #expect(item.answerSound == oldAnswer.map { SpeakTarget.bundled($0.0, as: $0.1) })
            // 예전 ListenQuestionView에 넘기던 값: (isWord ? item.word : item.kana) ?? ""
            for kind in [SpeechKind.kana, .word] {
                let oldText = (kind == .word ? item.word : item.kana) ?? ""
                #expect(item.sound(as: kind) == .bundled(oldText, as: kind))
            }
        }
        #expect(item(.wordReading, kana: nil, word: nil).answerSound == nil)
    }

    // MARK: 히라가나 ↔ 가타카나

    /// `KanaScript`로 모은 변환이 예전 두 곳(`VoiceIndex.hiraganaForm`, `ChoiceMaker.katakanaForm`)의 규칙과 같다.
    @Test func kanaScriptConversion() {
        #expect(KanaScript.hiraganaForm(of: "シャ") == "しゃ")
        #expect(KanaScript.hiraganaForm(of: "ヲ") == "を")
        #expect(KanaScript.hiraganaForm(of: "ヴ") == "ゔ")
        #expect(KanaScript.hiraganaForm(of: "ヵ") == "ゕ")
        // 바꿀 것이 없거나(히라가나만) 바꿀 수 없는 글자(ー, 한자, 로마자)가 섞이면 nil.
        #expect(KanaScript.hiraganaForm(of: "す") == nil)
        #expect(KanaScript.hiraganaForm(of: "ー") == nil)
        #expect(KanaScript.hiraganaForm(of: "コーヒー") == nil)
        #expect(KanaScript.hiraganaForm(of: "丼") == nil)
        #expect(KanaScript.katakanaForm(of: "じゅ") == "ジュ")
        #expect(KanaScript.katakanaForm(of: "つ") == "ツ")
        // 히라가나가 아닌 글자는 그대로 둔다.
        #expect(KanaScript.katakanaForm(of: "ス") == "ス")
        #expect(KanaScript.katakanaForm(of: "ー") == "ー")
        #expect(KanaScript.katakanaForm(of: "かつ丼") == "カツ丼")
        // 앱의 모든 가타카나 칸은 오가도 같다.
        let katakana = Set(library.steps(.katakana).flatMap(\.kana)).union(library.derivedKana.keys.filter { KanaScript.of($0) == .katakana })
        #expect(katakana.count > 46)
        for char in katakana where !char.contains("ー") {
            let hira = KanaScript.hiraganaForm(of: char)
            #expect(hira.map(KanaScript.katakanaForm(of:)) == char, "\(char)")
        }
    }

    // MARK: 장면 그림

    @Test func sceneArtAssetNames() {
        let art = SceneArt(sceneID: "cafe")
        #expect(art.thumbnailName == "SceneThumb-cafe")
        #expect(art.mapBuildingName == "map_building_cafe")
        #expect(SceneArt.placeholderName == "SceneThumb-placeholder")
        #expect(library.scene(id: "sushi")?.art == SceneArt(sceneID: "sushi"))
    }

    /// 지금 데이터: 16개 장면 모두 지도 건물과 썸네일이 있다. 그림 찾기 순서(건물 → 썸네일 → 대체)는 예전과 같다.
    @Test func everySceneFindsItsArt() {
        #expect(library.scenes.count == 16)
        for scene in library.scenes {
            #expect(UIImage(named: scene.art.mapBuildingName) != nil, "\(scene.art.mapBuildingName)")
            #expect(UIImage(named: scene.art.thumbnailName) != nil, "\(scene.art.thumbnailName)")
            #expect(scene.art.mapBandImage != nil)
        }
        #expect(UIImage(named: SceneArt.placeholderName) != nil)
        // 에셋이 없는 장면은 대체 그림으로 내려간다.
        #expect(SceneArt(sceneID: "no-such-scene").mapBandImage?.pngData() == UIImage(named: SceneArt.placeholderName)?.pngData())
    }

    // MARK: 글자 쓰기 포인트

    /// 기본 글자는 획 데이터의 포인트, 탁음 글자는 그 규칙 카드 대사 (예전 CourseView.writingTip).
    @Test func writingTipFallsBackToRuleCard() throws {
        #expect(library.writingTip("す") == library.kana("す")?.tip)
        let rule = try #require(library.derivedKana["が"]?.rule)
        let card = try #require(library.ruleCards(.hiragana).first { $0.rule == rule })
        if (library.strokeKana("が")?.tip ?? "").isEmpty {
            #expect(library.writingTip("が") == card.giri)
        }
        #expect(library.writingTip("ガ") != nil)
    }
}
