import CoreGraphics
import Foundation
import Testing
@testable import KanaTrip

// 가타카나 글 재료 (docs/content/giri-lines.md 12·13번, katakana-tips.md, quiz-rules.md 13.8, practice-modes.md 11번).

private let library = ContentLibrary.shared

private func listenKana(_ c: String, picked k: String) -> QuizItem {
    QuizItem(id: 1, kind: .listenKana, kana: c, word: nil, answer: c,
             wrongs: [.init(romaji: k, changedIndex: nil, original: nil, replacement: k, reading: library.romaji(of: k))],
             isReview: false)
}

/// (사) 문항: `word`의 `index` 칸을 `replacement`로 바꾼(빈 문자열이면 뺀) 오답 하나.
private func listenWord(_ text: String, index: Int, replacement: String) throws -> (QuizItem, String, TripWord) {
    let word = try #require(library.word(text: text))
    var parts = word.units.map(\.kana)
    parts[index] = replacement
    let made = parts.joined()
    let item = QuizItem(id: 1, kind: .listenWord, kana: nil, word: text, answer: text,
                        wrongs: [.init(romaji: made, changedIndex: index, original: word.units[index].kana, replacement: replacement)],
                        isReview: false)
    return (item, made, word)
}

@Suite("가타카나 기리 대사 데이터")
struct KatakanaGiriDataTests {
    /// 단어 설명 73개, 장면 소개 8개, 쓰기 포인트 46개, 쌍 짚기 24개, 다른 글자 피드백 8개 (giri-lines.md 12.7, katakana-tips.md 7.3).
    @Test func everyLineIsInData() {
        let words = library.steps(.katakana).flatMap(\.words)
        #expect(words.count == 73)
        #expect(words.allSatisfy { !($0.giri ?? "").isEmpty })
        #expect(library.scenes(.katakana).allSatisfy { !($0.giriIntro ?? "").isEmpty })
        let all = KanaStrokeStore.loadKatakana()
        #expect(all.count == 46)
        #expect(all.allSatisfy { !($0.tip ?? "").isEmpty }, "\(all.filter { $0.tip == nil }.map(\.char))")
        var pairs = 0
        for kana in all {
            for partner in library.confusablePartners(of: kana.char) {
                #expect(library.pairLine(kana.char, partner) != nil, "\(kana.char)–\(partner)")
                pairs += 1
            }
        }
        #expect(pairs == 24 * 2)
        for key in ["シツ", "ツシ", "ソン", "ンソ", "コユ", "ユコ", "ソリ", "リソ"] {
            #expect(library.writeHint(key) != nil, "\(key)")
        }
        // ソ/リ는 퀴즈의 헷갈리는 쌍에 넣지 않는다 (PLAN.md 9번 2026-11-30).
        #expect(!library.confusablePartners(of: "ソ").contains("リ"))
        #expect(library.ruleCards.allSatisfy { !($0.giri ?? "").isEmpty && !($0.giriWord ?? "").isEmpty })
    }

    @Test func lookupFindsKatakanaLines() {
        #expect(library.word(text: "コーヒー")?.giri == "커피예요. ー가 두 번, kō와 hī로 길게 읽어요")
        #expect(library.scene(id: "airport")?.giriIntro == "마지막은 공항이에요. 안내판이 다 읽힐 거예요")
        #expect(library.pairLine("ン", "ソ") == "ソ는 위에서 내리고, ン은 아래에서 올려요")
        #expect(library.kana("ヲ")?.tip == "を와 같은 o 소리예요. 가로획 둘 다음 3획을 길게 내려요")
        // 근거 없던 탁점 순서 대사를 13번 문구로 바꿨다.
        #expect(library.ruleCards.allSatisfy { !($0.giri ?? "").contains("왼쪽부터") })
        #expect(library.ruleCards.first { $0.id == "hira-dakuten" }?.giri == "바탕 글자를 다 쓰고 점 두 개를 찍어요")
    }

    /// 대사용 짧은 이름은 장면 1개 + 단계 3개 (12.1). 화면 이름은 그대로다.
    @Test func giriNames() throws {
        let drinks = try #require(library.scene(id: "drinks"))
        #expect(drinks.name == "술집 음료" && drinks.speechName == "술집")
        #expect(library.step(id: "konbini-a")?.speechName == "간식")
        #expect(library.step(id: "drugstore-a")?.speechName == "화장품")
        #expect(library.step(id: "rentacar-a")?.speechName == "렌터카")
        #expect(library.step(id: "rentacar-a")?.name == "렌터카·주차")
        let named = library.scenes.filter { $0.giriName != nil }.map(\.id)
            + library.steps.filter { $0.giriName != nil }.map(\.id)
        #expect(Set(named) == ["drinks", "konbini-a", "drugstore-a", "rentacar-a"])
        // 12.3의 예.
        let konbini = try #require(library.scene(id: "konbini"))
        #expect(L.giriHomeNewScene(scene: konbini.speechName, step: konbini.steps[0].speechName) == "다음 여행지는 편의점이에요. 간식부터 봐요")
        let rentacar = try #require(library.scene(id: "rentacar"))
        #expect(L.giriHomeNewScene(scene: rentacar.speechName, step: rentacar.steps[0].speechName) == "다음 여행지는 렌터카·주유예요. 렌터카부터 봐요")
        #expect(L.giriHomeResume(scene: rentacar.speechName, session: rentacar.steps[1].speechName) == "셀프 주유소 하던 데부터 이어서 해요")
        #expect(L.giriHomeNewScene(scene: drinks.speechName, step: drinks.steps[0].speechName) == "다음 여행지는 술집이에요. 맥주·와인부터 봐요")
    }

    /// 규칙이 처음 쓰인 단어와 그 안내 (giri-lines.md 13번 표의 "첫 단어").
    @Test func ruleFirstWords() throws {
        let expected: [(step: String, word: String, card: String)] = [
            ("soba-a", "うどん", "hira-dakuten"),
            ("station-a", "きっぷうりば", "hira-sokuon"),
            ("ryokan-b", "まんじゅう", "hira-yoon"),
            ("cafe-b", "トースト", "kata-chouon"),
            ("drinks-a", "ビール", "kata-dakuten"),
            ("konbini-b", "サンドイッチ", "kata-sokuon"),
            ("konbini-b", "カップヌードル", "kata-handakuten"),
            ("drugstore-b", "シャンプー", "kata-yoon"),
            ("hotel-a", "チェックイン", "kata-small-vowel"),
        ]
        var found: [String] = []
        for step in library.steps {
            for word in step.words {
                if let card = library.ruleFirstCard(for: word, in: step) { found.append("\(step.id) \(word.text) \(card.id)") }
            }
        }
        #expect(found.sorted() == expected.map { "\($0.step) \($0.word) \($0.card)" }.sorted())
        let step = try #require(library.step(id: "station-a"))
        let kippu = try #require(library.word(text: "きっぷうりば"))
        let card = try #require(library.ruleFirstCard(for: kippu, in: step))
        let line = GiriSpeech.beforeReading(GiriSpeech.readingContext(isReread: false, previousStep: nil, isRuleFirst: true,
                                                                     ruleLine: card.giriWord, isFirstRuby: true, hasKanji: false))
        #expect(line == "작은 っ에서 한 박 쉬고 읽어요")
        #expect(GiriSpeech.beforeReading(.ruleFirst(line: nil)) == L.giriRuleFirst)
    }
}

@Suite("가타카나 조사")
struct KatakanaParticleTests {
    @Test func katakanaNIsFinalConsonant() {
        #expect(L.kanaHasFinalConsonant("ン") && L.kanaHasFinalConsonant("ワイン") && L.kanaHasFinalConsonant("ん"))
        #expect(!L.kanaHasFinalConsonant("シ") && !L.kanaHasFinalConsonant("カップ") && !L.kanaHasFinalConsonant("ー"))
        // 오답 틀 문구 (giri-lines.md 6.1, 12.7).
        #expect(L.giriWrongKana(picked: "n", pickedKana: "ン", correct: "ソ", correctRomaji: "so") == "n은 ン이에요. ソ는 so로 읽어요")
        #expect(L.giriWrongKana(picked: "so", pickedKana: "ソ", correct: "ン", correctRomaji: "n") == "so는 ソ예요. ン은 n으로 읽어요")
        #expect(L.giriWrongWord(kana: "ン", romaji: "n") == "이 단어의 ン은 n이에요")
        #expect(L.giriWrongWord(kana: "コ", romaji: "ko") == "이 단어의 コ는 ko예요")
        // 완료 화면과 판정 줄.
        #expect(L.wrongKanaReturns(["シ", "ン"]) == "シ, ン은 다음 장면 퀴즈에 다시 나와요")
        #expect(L.wrongKanaReturns(["ン", "シ"]) == "ン, シ는 다음 장면 퀴즈에 다시 나와요")
        #expect(L.confusedThisTime(["ン"]) == "ン을 이번에 헷갈렸어요")
        #expect(L.confusedThisTime(["ツ"]) == "ツ를 이번에 헷갈렸어요")
        #expect(L.choiceAnswer("カップ") == "정답은 カップ예요")
        #expect(L.choiceAnswer("ワイン") == "정답은 ワイン이에요")
        #expect(L.choiceAnswer("ガ") == "정답은 ガ예요")
        #expect(L.choiceAnswer("ton") == "정답은 ton이에요")
        #expect(L.ruleCheckQuestion("ビ") == "ビ는 어떻게 읽을까요?")
        // 쌍 짚기의 "ン은"(12.5)과 다른 글자 피드백의 "ン을"(katakana-tips.md 5번)은 데이터 문구다.
        #expect(library.writeHint("ソン")?.hasPrefix("혹시 ン을") == true)
    }
}

@Suite("듣기 문항 문구")
struct ListenLineTests {
    @Test func listenKanaWrongLines() {
        func line(_ c: String, _ k: String) -> String? {
            GiriSpeech.wrongAnswer(item: listenKana(c, picked: k), picked: k, word: nil, lookup: library)
        }
        #expect(line("ガ", "カ") == "들린 건 ガ(ga)예요. 점 두 개면 소리가 흐려요")
        #expect(line("カ", "ガ") == "들린 건 カ(ka)예요. 점이 없어 맑은 소리예요")
        #expect(line("パ", "バ") == "들린 건 パ(pa)예요. 동그라미면 p 소리예요")
        #expect(line("パ", "ハ") == "들린 건 パ(pa)예요. 동그라미면 p 소리예요")
        #expect(line("バ", "パ") == "들린 건 バ(ba)예요. 점 두 개면 b 소리예요")
        #expect(line("ツ", "ス") == "들린 건 ツ(tsu)예요. 한 번 더 들어 봐요")
        #expect(line("ン", "ソ") == "들린 건 ン(n)이에요. 한 번 더 들어 봐요")
        #expect(line("が", "か") == "들린 건 が(ga)예요. 점 두 개면 소리가 흐려요")
        // 모양 짝이어도 쌍 짚기를 쓰지 않는다 (13.8).
        #expect(line("シ", "ツ") == "들린 건 シ(shi)예요. 한 번 더 들어 봐요")
        // 가장 긴 경우도 말풍선 28자 안.
        #expect((line("ガ", "カ") ?? "").count == 28)
    }

    @Test func listenWordWrongLines() throws {
        func line(_ text: String, _ index: Int, _ replacement: String) throws -> String? {
            let (item, made, word) = try listenWord(text, index: index, replacement: replacement)
            return GiriSpeech.wrongAnswer(item: item, picked: made, word: word, lookup: library)
        }
        #expect(try line("カップヌードル", 1, "") == "작은 ッ에서 한 박 쉬는 소리가 있었어요")
        #expect(try line("カップヌードル", 1, "ツ") == "작은 ッ는 tsu로 읽지 않고 쉬어요")
        #expect(try line("トースト", 1, "") == "ー에서 소리를 길게 끌었어요")
        #expect(try line("ビール", 0, "ヒ") == "ビ(bi)였어요. 점 두 개면 소리가 흐려요")
        #expect(try line("カップヌードル", 2, "ブ") == "プ(pu)였어요. 동그라미면 p 소리예요")
        #expect(try line("ワイン", 2, "ソ") == "이 단어의 ン은 n이에요")
        #expect(try line("きっぷうりば", 1, "") == "작은 っ에서 한 박 쉬는 소리가 있었어요")
    }

    @Test func listenQuestions() {
        #expect(GiriSpeech.question(kind: .listenKana, isPartStart: false, isRetry: false) == "잘 듣고 골라 봐요")
        #expect(GiriSpeech.question(kind: .listenKana, isPartStart: false, isRetry: false, isListenStart: true) == "이번엔 소리만 듣고 골라요")
        #expect(GiriSpeech.question(kind: .listenWord, isPartStart: false, isRetry: false) == "어떤 단어인지 들어 봐요")
        #expect(GiriSpeech.question(kind: .listenWord, isPartStart: false, isRetry: false, isListenStart: true) == "이번엔 소리만 듣고 골라요")
        #expect(GiriSpeech.question(kind: .listenWord, isPartStart: false, isRetry: true, isListenStart: true) == "한 번 더 들어 봐요")
        #expect(GiriSpeech.question(kind: .romajiChoice, isPartStart: false, isRetry: false) == "이 발음은 어느 글자일까요?")
    }
}

@Suite("다른 글자 피드백")
struct WritingHintTests {
    private let tolerance = JudgeTolerance()
    private let katakana = Dictionary(uniqueKeysWithValues: KanaStrokeStore.loadKatakana().map { ($0.char, $0) })

    /// `strokes`를 `target` 자리에 차례로 쓰다가 처음 틀린 곳에서 기리가 할 말.
    private func hint(writing strokes: [[CGPoint]], as target: Kana) -> String? {
        var attempt = WritingAttempt()
        for stroke in strokes {
            let verdict = attempt.submit(stroke, strokes: target.strokes, tolerance: tolerance, rivals: KanaStrokeStore.rivals(of: target))
            if verdict != .correct { break }
        }
        return GiriSpeech.writingHint(char: target.char, strokeCount: target.strokes.count, feedback: attempt.feedback,
                                      rival: KanaStrokeStore.rivalChar(of: target, at: attempt.lookedLike), lookup: library)
    }

    @Test func rivalHints() throws {
        let ko = try #require(katakana["コ"]), yu = try #require(katakana["ユ"])
        let so = try #require(katakana["ソ"]), ri = try #require(katakana["リ"])
        #expect(hint(writing: yu.strokes, as: ko) == "혹시 ユ를 쓰셨나요? コ는 아래 획을 짧게 써요")
        #expect(hint(writing: ko.strokes, as: yu) == "혹시 コ를 쓰셨나요? ユ는 아래 획을 길게 빼요")
        #expect(hint(writing: ri.strokes, as: so) == "혹시 リ를 쓰셨나요? ソ는 첫 획이 짧은 점이에요")
        #expect(hint(writing: so.strokes, as: ri) == "혹시 ソ를 쓰셨나요? リ는 첫 획을 곧게 내려요")
    }

    @Test func reversedLastStrokeHints() throws {
        for (char, line) in [("シ", "혹시 ツ를 쓰셨나요? シ는 끝 획을 아래에서 올려요"), ("ツ", "혹시 シ를 쓰셨나요? ツ는 끝 획을 위에서 내려요"),
                             ("ソ", "혹시 ン을 쓰셨나요? ソ는 끝 획을 위에서 내려요"), ("ン", "혹시 ソ를 쓰셨나요? ン은 끝 획을 아래에서 올려요")] {
            let kana = try #require(katakana[char])
            var strokes = kana.strokes
            strokes[strokes.count - 1].reverse()
            #expect(hint(writing: strokes, as: kana) == line, "\(char)")
            // 끝 획이 아닌 획이 반대면 띄우지 않는다.
            var first = kana.strokes
            first[0].reverse()
            #expect(hint(writing: first, as: kana) == nil, "\(char) 1획")
        }
    }

    @Test func noHintOtherwise() throws {
        let ko = try #require(katakana["コ"]), shi = try #require(katakana["シ"])
        #expect(hint(writing: ko.strokes, as: ko) == nil)
        // コ의 끝 획을 거꾸로 써도 コ↔ユ 안내는 나오지 않는다(방향 조건이 없는 짝).
        var reversed = ko.strokes
        reversed[1].reverse()
        #expect(hint(writing: reversed, as: ko) == nil)
        // 히라가나는 데이터가 없다.
        let hiragana = Dictionary(uniqueKeysWithValues: KanaStrokeStore.loadHiragana().map { ($0.char, $0) })
        let shiH = try #require(hiragana["し"])
        #expect(hint(writing: shiH.strokes.map { $0.reversed() }, as: shiH) == nil)
        #expect(GiriSpeech.possibleWritingHints(char: "シ", lookup: library, rivals: []).count == 1)
        #expect(GiriSpeech.possibleWritingHints(char: "ソ", lookup: library, rivals: ["リ"]).count == 2)
        _ = shi
    }
}

@Suite("연습 화면 문구")
struct PracticeLineTests {
    @Test func sheetLines() {
        #expect(L.practiceModeName(.pairs) == "헷갈리는 쌍")
        #expect(L.practicePairsLine(4) == "닮은 글자 4쌍을 나란히 봐요")
        #expect(L.practiceReviewLine(waiting: 0, limit: 10) == "배운 글자를 골고루 풀어요")
        #expect(L.practiceReviewLine(waiting: 5, limit: 10) == "다시 볼 글자 5개를 먼저 풀어요")
        #expect(L.practiceReviewLine(waiting: 12, limit: 10) == "다시 볼 글자 12개 중 10개를 먼저 풀어요")
        #expect(L.practiceUnlock(scene: "소바·우동집") == "소바·우동집을 끝내면 열려요")
        #expect(L.practiceUnlock(scene: "료칸") == "료칸을 끝내면 열려요")
        #expect(L.practiceUnlock(mode: .pairs, script: "가타카나", scene: "술집 음료") == "가타카나 쌍은 술집 음료를 끝내면 열려요")
        #expect(L.practiceUnlock(mode: .review, script: "가타카나", scene: "공항") == "가타카나 총정리는 공항을 끝내면 열려요")
        #expect(L.pickOver(12, limit: 8) == "고른 12자 중 8자를 골라 풀어요")
        #expect(L.pickStart(8) == "8자 연습 시작")
    }

    @Test func giriLines() {
        #expect(L.giriPracticeDone(.pairs, waitingBefore: 0, waitingAfter: 0) == "닮은 글자를 나란히 봤어요. 다음엔 덜 헷갈릴 거예요")
        #expect(L.giriPracticeDone(.pick, waitingBefore: 3, waitingAfter: 3) == "고른 글자를 다 읽고 썼어요")
        #expect(L.giriPracticeDone(.review, waitingBefore: 3, waitingAfter: 0) == "다시 볼 글자를 다 비웠어요")
        #expect(L.giriPracticeDone(.review, waitingBefore: 5, waitingAfter: 2) == "다시 볼 글자가 3개 줄었어요")
        #expect(L.giriPracticeDone(.review, waitingBefore: 0, waitingAfter: 0) == "배운 글자를 한 번 더 훑었어요")
        #expect(L.giriPracticeDone(.review, waitingBefore: 2, waitingAfter: 3) == "배운 글자를 한 번 더 훑었어요")
        for mode in PracticeMode.allCases {
            for waiting in [0, 3] { #expect(L.giriPracticeIntro(mode, waiting: waiting).count <= 36) }
            #expect(L.giriPracticeDone(mode, waitingBefore: 9, waitingAfter: 1).count <= 30)
        }
    }
}
