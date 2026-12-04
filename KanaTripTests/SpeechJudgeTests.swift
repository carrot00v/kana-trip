import Foundation
import Testing
@testable import KanaTrip

// 말하기 시험(개발용 스파이크)의 판정 순수 함수 (`SpeechJudge`).

struct SpeechJudgeTests {
    @Test func kanjiBecomesReading() {
        #expect(SpeechJudge.normalize("寿司") == "すし")
        #expect(SpeechJudge.normalize("駅") == "えき")
        #expect(SpeechJudge.normalize("焼き鳥") == "やきとり")
        #expect(SpeechJudge.normalize("切符売り場") == "きっぷうりば")
        #expect(SpeechJudge.normalize("りんご飴") == "りんごあめ")
    }

    @Test func kanjiResultMatchesKanaWord() {
        #expect(SpeechJudge.judge(candidates: ["寿司"], target: "すし").topMatch)
        #expect(SpeechJudge.judge(candidates: ["饅頭"], target: "まんじゅう").topMatch)
        #expect(SpeechJudge.judge(candidates: ["靴を脱いでください"], target: "くつをぬいでください").topMatch)
        // を는 お와 같은 소리로 본다.
        #expect(SpeechJudge.judge(candidates: ["靴お脱いで下さい"], target: "くつをぬいでください").topMatch)
    }

    @Test func katakanaAndHiraganaAreSame() {
        #expect(SpeechJudge.normalize("スシ") == SpeechJudge.normalize("すし"))
        #expect(SpeechJudge.judge(candidates: ["イカ"], target: "いか").topMatch)
        #expect(SpeechJudge.judge(candidates: ["ばす"], target: "バス").topMatch)
    }

    @Test func longMarkBecomesVowel() {
        #expect(SpeechJudge.normalize("コーヒー") == "こおひい")
        #expect(SpeechJudge.normalize("ラーメン") == "らあめん")
        #expect(SpeechJudge.normalize("珈琲") == "こおひい")
        #expect(SpeechJudge.judge(candidates: ["パスポート"], target: "パスポート").topMatch)
        // おう와 おー는 같은 소리.
        #expect(SpeechJudge.judge(candidates: ["ホージ茶"], target: "ほうじちゃ").topMatch)
        #expect(SpeechJudge.judge(candidates: ["ほうじ茶"], target: "ほうじちゃ").topMatch)
        #expect(SpeechJudge.judge(candidates: ["ようこそ"], target: "ようこそ").topMatch)
    }

    @Test func vowelLengthStillMatters() {
        #expect(!SpeechJudge.judge(candidates: ["コヒ"], target: "コーヒー").anyMatch)
        #expect(!SpeechJudge.judge(candidates: ["すうし"], target: "すし").anyMatch)
    }

    @Test func punctuationAndSpacesAreIgnored() {
        #expect(SpeechJudge.normalize("バス、") == "ばす")
        #expect(SpeechJudge.normalize("タクシー。") == "たくしい")
        #expect(SpeechJudge.normalize("チェック・イン") == "ちぇっくいん")
        #expect(SpeechJudge.normalize("Coffee") == "")
    }

    @Test func otherWordIsWrong() {
        let verdict = SpeechJudge.judge(candidates: ["烏賊"], target: "たこ")
        #expect(!verdict.topMatch)
        #expect(!verdict.anyMatch)
        #expect(verdict.matchIndex == nil)
    }

    @Test func alternativeCandidateCountsSeparately() {
        let verdict = SpeechJudge.judge(candidates: ["バス", "パス", "ぱす"], target: "パス")
        #expect(!verdict.topMatch)
        #expect(verdict.anyMatch)
        #expect(verdict.matchIndex == 1)
        #expect(verdict.candidates == ["ばす", "ぱす", "ぱす"])
    }

    @Test func emptyNeverMatches() {
        #expect(!SpeechJudge.judge(candidates: [], target: "すし").anyMatch)
        #expect(!SpeechJudge.judge(candidates: [""], target: "").anyMatch)
    }

    #if DEBUG
    /// 시험 단어 20개가 콘텐츠에 다 있고, 목표 읽기가 가나로만 되어 있다(茶 → ちゃ).
    @Test func trialWordsExistInContent() {
        let words = SpeechTrialWords.load()
        #expect(words.count == SpeechTrialWords.picks.flatMap(\.texts).count)
        #expect(words.count == 20)
        #expect(words.first { $0.text == "ほうじ茶" }?.target == "ほうじちゃ")
        #expect(words.first { $0.text == "かつ丼" }?.target == "かつどん")
        // 목표 단어를 그대로 말해 표기대로 나오면 맞는다.
        for word in words {
            #expect(SpeechJudge.judge(candidates: [word.text], target: word.target).topMatch, "\(word.text)")
        }
    }
    #endif
}
