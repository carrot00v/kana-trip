import AVFoundation
import Foundation
import Testing
@testable import KanaTrip

// 발음 소리의 읽는 방식과 음성 고르기 (App/Speaker.swift).

@Suite("발음 소리")
struct SpeakerTests {
    /// へ는 혼자 읽으면 え로 읽혀 ヘ로 바꿔 읽는다. は·を는 맞게 읽혀 그대로 둔다.
    @Test func kanaOverrides() {
        #expect(SpeechStyle.spokenText("へ", as: .kana) == "ヘ")
        #expect(SpeechStyle.spokenText("は", as: .kana) == "は")
        #expect(SpeechStyle.spokenText("を", as: .kana) == "を")
        #expect(SpeechStyle.spokenText("す", as: .kana) == "す")
    }

    /// 단어 안의 へ(おへや)는 바꾸지 않는다. 단어는 한자 표기도 그대로 넘긴다.
    @Test func wordsAreUnchanged() {
        #expect(SpeechStyle.spokenText("おへや", as: .word) == "おへや")
        #expect(SpeechStyle.spokenText("かつ丼", as: .word) == "かつ丼")
    }

    /// 바꿔 읽는 글자는 같은 소리의 가타카나여야 한다(장음 기호 등으로 늘이지 않는다).
    @Test func overridesKeepTheSameSound() {
        for (hira, spoken) in SpeechStyle.kanaOverrides {
            let shifted = hira.unicodeScalars.first!.value + 0x60
            #expect(spoken == String(UnicodeScalar(shifted)!), "\(hira) → \(spoken)")
        }
    }

    /// 글자는 단어보다 느리고, 둘 다 기본 속도(0.5)보다 느리다. 글자도 단어도 한 번 읽는다(노래 합성 한 박).
    @Test func ratesAreSlowerForKana() {
        #expect(SpeechStyle.kanaRate < SpeechStyle.wordRate)
        #expect(SpeechStyle.wordRate < 0.5)
        #expect(SpeechStyle.kanaRepeats == 1)
        #expect(SpeechStyle.repeats(for: .kana) == 1)
        #expect(SpeechStyle.repeats(for: .word) == 1)
    }

    @Test func voicePrefersHigherQuality() {
        typealias C = SpeechStyle.VoiceCandidate
        let compact = C(identifier: "ja.kyoko.compact", quality: 1, excluded: false)
        let enhanced = C(identifier: "ja.kyoko.enhanced", quality: 2, excluded: false)
        let premium = C(identifier: "ja.kyoko.premium", quality: 3, excluded: false)
        let toy = C(identifier: "ja.eloquence.grandpa", quality: 3, excluded: true)

        #expect(SpeechStyle.pickVoice([compact, enhanced, premium], systemDefault: compact.identifier) == premium.identifier)
        #expect(SpeechStyle.pickVoice([compact, enhanced], systemDefault: compact.identifier) == enhanced.identifier)
        #expect(SpeechStyle.pickVoice([compact, toy], systemDefault: compact.identifier) == compact.identifier)
        #expect(SpeechStyle.pickVoice([toy], systemDefault: nil) == nil)
        #expect(SpeechStyle.pickVoice([], systemDefault: "x") == nil)
    }

    /// 같은 품질이면 시스템 기본 음성을 먼저 고른다.
    @Test func voicePrefersSystemDefaultWithinTier() {
        typealias C = SpeechStyle.VoiceCandidate
        let a = C(identifier: "ja.a", quality: 2, excluded: false)
        let b = C(identifier: "ja.b", quality: 2, excluded: false)
        #expect(SpeechStyle.pickVoice([a, b], systemDefault: "ja.b") == "ja.b")
        #expect(SpeechStyle.pickVoice([b, a], systemDefault: "ja.other") == "ja.a")
    }
}

// 번들 음성(글자·단어 모두 Qwen3-TTS Serena, 2026-11-21부터)과 재생 순서.

@Suite("번들 발음 소리")
struct BundledVoiceTests {
    private let library = ContentLibrary.shared

    private func index() throws -> VoiceIndex {
        try #require(VoiceIndex.bundled, "Resources/Voice/voice_index.json을 읽지 못함")
    }

    /// 기본 46자는 모두 번들 파일이 있거나, 의도적으로 뺀 목록(missingKana)에 있다.
    @Test func everyBaseKanaHasAFileOrIsListedMissing() throws {
        let index = try index()
        let kana = KanaStrokeStore.loadHiragana().map(\.char)
        #expect(kana.count == 46)
        for char in kana {
            if index.missingKana.contains(char) { continue }
            let name = try #require(index.kana[char], "\(char): 목록에 없음")
            #expect(VoiceIndex.url(of: name) != nil, "\(char): 번들에 \(name).m4a가 없음")
        }
    }

    /// 단어 61개(60 + まんじゅう)는 모두 번들 파일이 있거나 missingWords에 있다. 키는 화면 표기(かつ丼) 그대로다.
    @Test func everyWordHasAFileOrIsListedMissing() throws {
        let index = try index()
        let words = library.scenes(.hiragana).flatMap(\.words)
        #expect(words.count == 61)
        #expect(index.word["まんじゅう"] == "word_manju")
        for word in words {
            if index.missingWords.contains(word.text) { continue }
            let name = try #require(index.word[word.text], "\(word.text): 목록에 없음")
            #expect(VoiceIndex.url(of: name) != nil, "\(word.text): 번들에 \(name).m4a가 없음")
        }
    }

    /// 단어 칸을 눌러 듣는 글자(탁음, 반탁음 포함)도 모두 파일이 있거나, 소리 없는 글자이거나, 뺀 목록에 있다.
    @Test func everyTappableWordUnitIsCovered() throws {
        let index = try index()
        let units = Set(library.scenes(.hiragana).flatMap(\.words).flatMap(\.kanaUnits).map(\.kana))
        for unit in units.sorted() {
            if index.silentKana.contains(unit) || index.missingKana.contains(unit) { continue }
            let name = try #require(index.kana[unit], "\(unit): 목록에 없음")
            #expect(VoiceIndex.url(of: name) != nil, "\(unit): 번들에 \(name).m4a가 없음")
        }
        #expect(index.silentKana == ["っ"])
    }

    /// 목록의 파일 이름은 ASCII이고 겹치지 않는다. 글자는 kana_, 단어는 word_로 시작한다.
    /// 예외는 같은 소리 글자뿐이다: ぢ·づ는 じ·ず 파일을 같이 쓴다(2026-11-30).
    @Test func fileNamesAreUniqueAscii() throws {
        let index = try index()
        let sameSound = ["ぢ": "じ", "づ": "ず"]
        for (alias, original) in sameSound where index.kana[alias] != nil {
            #expect(index.kana[alias] == index.kana[original], "\(alias)")
        }
        let names = index.kana.filter { sameSound[$0.key] == nil }.map(\.value) + Array(index.word.values)
        #expect(Set(names).count == names.count)
        for name in names {
            #expect(name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }, "\(name)")
        }
        #expect(index.kana.values.allSatisfy { $0.hasPrefix("kana_") })
        #expect(index.word.values.allSatisfy { $0.hasPrefix("word_") })
        #expect(index.kana["を"] == "kana_wo")
        #expect(index.kana["お"] == "kana_o")
    }

    /// 번들의 m4a를 iOS가 실제로 열 수 있고, 길이가 글자 0.4~1.0초(Qwen3-TTS 소리 0.3~0.6초 + 앞 0.025초·뒤 0.1초 무음),
    /// 단어 0.3~2초 안이다.
    @Test func everyBundledFileDecodes() throws {
        let index = try index()
        for (names, range) in [(index.kana.values, 0.4...1.0), (index.word.values, 0.3...2.0)] {
            for name in names {
                let url = try #require(VoiceIndex.url(of: name), "\(name)")
                let player = try AVAudioPlayer(contentsOf: url)
                #expect(range.contains(player.duration), "\(name): \(player.duration)초")
                #expect(player.numberOfChannels == 1, "\(name)")
            }
        }
    }

    /// 번들 소리 목록에는 크레딧 항목이 없다(2026-11-21 VOICEVOX 표기 삭제, 이슈 #6). 도구가 되살리지 않았는지 본다.
    @Test func bundledIndexHasNoCredit() throws {
        let url = try #require(Bundle.main.url(forResource: VoiceIndex.resourceName, withExtension: "json")
            ?? Bundle.main.url(forResource: VoiceIndex.resourceName, withExtension: "json", subdirectory: "Voice"))
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        #expect(object?["credit"] == nil)
    }

    /// 정보 화면의 발음 소리 표기는 Qwen3-TTS 하나다. 번들에 없는 VOICEVOX 목소리는 적지 않는다.
    @Test func creditLinesNameOnlyQwen() {
        #expect(L.qwenVoiceCreditLine == "글자·단어 발음: Qwen3-TTS (Apache 2.0)")
        #expect(L.voiceCreditNote == "글자와 단어 발음은 Qwen3-TTS 음성으로 만들었어요")
        for text in [L.qwenVoiceCreditLine, L.voiceCreditNote] {
            #expect(!text.contains("VOICEVOX") && !text.contains("つむぎ") && !text.contains("波音リツ"))
        }
    }

    // MARK: 무엇으로 읽을지

    private func sampleIndex() throws -> VoiceIndex {
        let json = """
        {"kana": {"す": "kana_su", "あ": "kana_a"},
         "word": {"すし": "word_sushi", "かつ丼": "word_katsudon"},
         "silentKana": ["っ"], "missingKana": ["あ"], "missingWords": []}
        """
        return try JSONDecoder().decode(VoiceIndex.self, from: Data(json.utf8))
    }

    @Test func planUsesFileWhenBundled() throws {
        let index = try sampleIndex()
        let all: (String) -> Bool = { _ in true }
        #expect(SpeechStyle.plan(.resolve("す", as: .kana, index: index, fileExists: all)) == .file(name: "kana_su", repeats: 1))
        #expect(SpeechStyle.plan(.resolve("すし", as: .word, index: index, fileExists: all)) == .file(name: "word_sushi", repeats: 1))
        #expect(SpeechStyle.plan(.resolve("かつ丼", as: .word, index: index, fileExists: all)) == .file(name: "word_katsudon", repeats: 1))
    }

    /// 목록에 없거나 파일이 없으면 내장 음성으로 읽는다(へ는 ヘ로 바꿔 읽는 규칙도 그대로).
    @Test func planFallsBackToSynthesizer() throws {
        let index = try sampleIndex()
        let none: (String) -> Bool = { _ in false }
        let all: (String) -> Bool = { _ in true }
        #expect(SpeechStyle.plan(.resolve("へ", as: .kana, index: index, fileExists: all)) == .synthesized(text: "ヘ", repeats: 1))
        #expect(SpeechStyle.plan(.resolve("す", as: .kana, index: index, fileExists: none)) == .synthesized(text: "す", repeats: 1))
        #expect(SpeechStyle.plan(.resolve("いか", as: .word, index: index, fileExists: all)) == .synthesized(text: "いか", repeats: 1))
        #expect(SpeechStyle.plan(.resolve("す", as: .kana, index: nil, fileExists: all)) == .synthesized(text: "す", repeats: 1))
    }

    /// っ는 혼자 소리가 없어 아무것도 읽지 않는다. 단어로 넘어온 같은 글자는 해당하지 않는다.
    @Test func planIsSilentForSmallTsu() throws {
        let index = try sampleIndex()
        let all: (String) -> Bool = { _ in true }
        #expect(SpeechStyle.plan(.resolve("っ", as: .kana, index: index, fileExists: all)) == .silent)
        #expect(SpeechStyle.plan(.resolve("っ", as: .word, index: index, fileExists: all)) == .synthesized(text: "っ", repeats: 1))
    }

    // MARK: 글자 수

    /// 처음 58자(기본 46자 + 히라가나 단어 칸의 탁음·반탁음 12자)는 모두 번들 파일로 있다.
    /// 2026-11-30에 파생 글자 44자(최종 적용 6의 35 + 최종 적용 7의 9)와 같은 소리 글자 ぢ·づ를 더해 104개다.
    /// 2026-12-07에 녹음 없던 글자 중 ぱ ぽ じょ でぃ를 더해(최종 적용 8) 108개다. 남은 missingKana는 ぶ うぉ.
    /// 넣지 못한 것은 파생 글자(missingKana)와 가타카나 단어(missingWords)뿐이고, 히라가나 단어 칸 글자·단어는 빠지지 않는다.
    @Test func bundledKanaAndMissingLists() throws {
        let index = try index()
        #expect(index.kana.count == 108)
        #expect(index.missingKana.sorted() == ["うぉ", "ぶ"])
        let wordUnits = Set(library.scenes(.hiragana).flatMap(\.words).flatMap(\.kanaUnits).map(\.kana))
        #expect(wordUnits.isDisjoint(with: index.missingKana))
        #expect(index.missingKana.allSatisfy { library.derivedKana[$0] != nil || library.derivedKana[$0.applyingTransform(.hiraganaToKatakana, reverse: false) ?? ""] != nil })
        #expect(Set(index.missingKana).isDisjoint(with: index.kana.keys))
        let katakanaWords = Set(library.scenes(.katakana).flatMap(\.words).map(\.text))
        #expect(Set(index.missingWords).isSubset(of: katakanaWords))
        #expect(Set(index.missingWords).isDisjoint(with: index.word.keys))
        #expect(index.word.count == 61 + katakanaWords.count - index.missingWords.count)
    }
}
