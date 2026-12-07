import Foundation
import Testing
@testable import KanaTrip

private final class RuleCardStorage: ProgressStorage {
    var state: ProgressState?
    init(_ state: ProgressState? = nil) { self.state = state }
    func load() -> ProgressState? { state }
    func save(_ state: ProgressState) { self.state = state }
}

@Suite("읽기 규칙 카드")
struct RuleCardTests {
    private let library = ContentLibrary.shared

    private func step(_ id: String) -> TripStep { library.step(id: id)! }
    private func card(_ id: String) -> RuleCard { library.ruleCards(.hiragana).first { $0.id == id }! }

    // MARK: 카드 자리 (hiragana-allocation.md 11.1)

    @Test func cardPlacement() {
        #expect(library.ruleCards(.hiragana).map(\.id) == ["hira-dakuten", "hira-sokuon", "hira-handakuten", "hira-yoon"])
        // ゜ 카드는 4b로 옮겼다 (learning-steps.md 5번, 2026-11-30 채택).
        #expect(library.ruleCards(.hiragana).map(\.stepID) == ["soba-a", "station-a", "station-b", "ryokan-b"])
        #expect(library.ruleCards(.hiragana).map(\.rule) == [.dakuten, .sokuon, .handakuten, .yoon])
        #expect(library.ruleCards(in: step("station-a")).map(\.mark) == ["っ"])
        #expect(library.ruleCards(in: step("station-b")).map(\.mark) == ["゜"])
        // 가타카나 4b는 ゜ → ッ (rule-cards.md 1.1).
        #expect(library.ruleCards(in: library.step(id: "konbini-b")!).map(\.rule) == [.handakuten, .sokuon])
        // 요음 카드는 8b, 예 단어 まんじゅう는 그 단계의 마지막 단어 (hiragana-allocation.md 11.5).
        #expect(library.ruleCards(in: step("ryokan-b")).map(\.id) == ["hira-yoon"])
        #expect(step("ryokan-b").words.map(\.text) == ["おふろ", "おへや", "ふとん", "まんじゅう"])
    }

    /// まんじゅう: 칸 じゅ(요음)와 길게 읽는 う(`long`). 8b 시점에 전부 읽히고, 칸을 이으면 manjū (12.6 E3).
    @Test func manjuuWord() throws {
        let word = try #require(library.word(text: "まんじゅう"))
        #expect(word.units.map(\.kana) == ["ま", "ん", "じゅ", "う"])
        #expect(word.units.map(\.isLong) == [false, false, false, true])
        #expect(word.spelledReading == "manjū" && word.reading == "manjū")
        #expect(word.art?.name == "manjuu")
        let readable = library.readableKana(through: step("ryokan-b"))
        #expect(word.units.allSatisfy { readable.contains($0.kana) })
        // 8a까지는 요음 카드 전이라 じゅ가 읽히지 않는다.
        #expect(!library.readableKana(through: step("ryokan-a")).contains("じゅ"))
        #expect(!library.readableKana(before: step("ryokan-b")).contains("じゅ"))
    }

    @Test func cardDataIsConsistent() {
        for card in library.ruleCards(.hiragana) {
            let step = step(card.stepID)
            // 예 단어는 같은 장면 단어다(゜ 카드는 4a의 きっぷうりば, learning-steps.md 6번 감수한 점).
            let sceneWords = library.scene(of: step)?.words ?? []
            for word in card.examples.compactMap(\.word) {
                #expect(sceneWords.contains { $0.text == word }, "\(card.id): \(word)")
            }
            #expect(card.examples.contains { $0.word != nil }, "\(card.id): 장면 단어 예가 없음")
            #expect(library.derivedKana[card.pair.to]?.rule == card.rule)
        }
    }

    // MARK: 파생 글자 표 (quiz-rules.md 14.2)

    @Test func derivedTable() {
        let table = library.derivedKana(.hiragana)
        #expect(table.count { $0.value.rule == .dakuten } == 20)
        #expect(table.count { $0.value.rule == .handakuten } == 5)
        #expect(table.count { $0.value.rule == .yoon } == 33)
        #expect(table["っ"]?.rule == .sokuon)
        #expect(table["っ"]?.base == nil)
        #expect(table["ど"] == DerivedKana(base: "と", rule: .dakuten, romaji: "do", quiz: nil, write: nil))
        #expect(table["ぢ"]?.inQuiz == false)
        #expect(table["づ"]?.inQuiz == false)
        #expect(table["じゅ"]?.base == "じ")
        // 바탕은 기본 46자이거나(탁음·반탁음) 표 안의 글자다(요음의 じ, ぴ 등).
        for (char, entry) in table {
            if let base = entry.base {
                #expect(library.kana(base) != nil || table[base] != nil, "\(char)의 바탕 \(base)")
            }
        }
    }

    // MARK: 배운 글자 계산 (quiz-rules.md 12.4)

    @Test func readableNeedsRuleAndBase() {
        let soba = library.readableKana(through: step("soba-a"))
        // と(2a) + ゛(3a) → ど. は(5b), さ(6b)는 아직 → ば, ざ는 아님.
        // 11.3 표: 3a에서 배운 글자가 되는 탁음 9자. ぢ는 바탕 ち가 4b라 아직이다.
        let derived = soba.filter { library.derivedKana[$0] != nil }
        #expect(derived == ["が", "ご", "じ", "ず", "ぞ", "だ", "づ", "ど", "び"])
        #expect(!soba.contains("ば"))
        #expect(!soba.contains("ざ"))
        #expect(!soba.contains("っ"))
        // 카드 앞 단계에서는 읽히지 않는다.
        #expect(!library.readableKana(through: step("tonkatsu-b")).contains("ご"))
        #expect(!library.readableKana(before: step("soba-a")).contains("ど"))

        // っ는 4a, ゜(ぴ)는 4b (learning-steps.md 5번).
        #expect(library.readableKana(through: step("station-a")).contains("っ"))
        let station = library.readableKana(through: step("station-b"))
        #expect(station.isSuperset(of: ["っ", "ぴ"]))
        #expect(!station.contains("ぷ"))
        #expect(library.readableKana(through: step("ryokan-b")).isSuperset(of: ["ぷ", "ぺ", "ぶ", "べ", "ぼ", "ぽ"]))
    }

    /// 요음 카드는 데이터 구조만 지원한다: 규칙(゛, 요음)과 바탕(し)이 있어야 じゅ가 읽힌다.
    @Test func yoonReadableThroughDerivedBase() throws {
        let table = library.derivedKana(.hiragana)
        let basic: Set<String> = ["ま", "ん", "し", "う"]
        #expect(ReadingRules.readable(basic: basic, rules: [.dakuten, .yoon], derived: table).contains("じゅ"))
        #expect(ReadingRules.readable(basic: basic, rules: [.dakuten, .yoon], derived: table).contains("しゃ"))
        #expect(!ReadingRules.readable(basic: basic, rules: [.yoon], derived: table).contains("じゅ"))
        #expect(!ReadingRules.readable(basic: ["ま", "ん", "う"], rules: [.dakuten, .yoon], derived: table).contains("じゅ"))

        let json = """
        {"id": "hira-yoon", "script": "hiragana", "rule": "yoon", "stepID": "ryokan-b", "order": 1, "mark": "ゃゅょ",
         "name": "작은", "line": "작은 ゃゅょ는 앞 글자와 붙여 한 소리로 읽어요",
         "pair": {"from": "し", "to": "しゃ", "fromRomaji": "shi", "toRomaji": "sha", "emphasis": [2, 1]},
         "examples": [{"from": "じ", "to": "じゅ", "romaji": "ju", "word": "まんじゅう"}],
         "check": {"prompt": "じゅ", "answer": "ju", "choices": ["ju", "jiyu", "ji", "zu"]}}
        """
        let card = try JSONDecoder().decode(RuleCard.self, from: Data(json.utf8))
        #expect(card.rule == .yoon)
        #expect(card.title == "작은 ゃゅょ")
    }

    /// hiragana-allocation.md 11.6·11.7: 단어 61개(60 + まんじゅう)의 발음 표기 글자 수(한자 제외)를 실제 데이터로 센다.
    /// 문서의 손으로 센 값은 39 → 28, 전부 읽히는 단어 35 → 42 (まんじゅう를 더하면 43 / 61).
    /// まんじゅう는 기본 글자만으로는 じゅ 1자를 못 읽고(40), 카드를 넣으면 다 읽힌다.
    @Test func rubyCountMatchesAllocationTable() {
        var before = 0, after = 0, readableBefore = 0, readableAfter = 0
        var perWord: [String: Int] = [:]
        for step in library.steps(.hiragana) {
            let basic = library.kana(through: step)
            let readable = library.readableKana(through: step)
            for word in step.words {
                let b = word.kanaUnits.count { !basic.contains($0.kana) }
                let a = word.kanaUnits.count { !readable.contains($0.kana) }
                before += b
                after += a
                perWord[word.text] = a
                if b == 0 { readableBefore += 1 }
                if a == 0 { readableAfter += 1 }
            }
        }
        #expect(library.steps(.hiragana).flatMap(\.words).count == 61)
        // 2026-11-30 배정 개정 뒤 (learning-steps.md 11.1 기댓값: 발음 표기 29자, 전부 읽힘 42/61).
        #expect(before == 41)
        #expect(after == 29)
        #expect(readableBefore == 34)
        #expect(readableAfter == 42)
        #expect(perWord["まんじゅう"] == 0)
        // 11.6에서 줄어든 단어들.
        for text in ["うどん", "やきそば", "はずれ", "りんごあめ", "おにぎり", "うずら", "ほうじ茶"] {
            #expect(perWord[text] == 0, "\(text)")
        }
        #expect(perWord["きっぷうりば"] == 2)
        #expect(perWord["おみくじ"] == 1)
        #expect(perWord["えんむすび"] == 1)
        #expect(perWord["くつをぬいでください"] == 1)
        #expect(perWord["そば"] == 1)
        #expect(perWord["ごはん"] == 2)
    }

    // MARK: 단어 표시 (rule-cards.md 2.2)

    @Test func wordBlockRubyFollowsReadable() throws {
        let udon = try #require(library.word(text: "うどん"))
        let soba = try #require(library.word(text: "そば"))
        // 카드를 보기 전에는 ど에 표기가 남는다.
        let before = library.readableKana(before: step("soba-a")).union(["そ", "う"])
        #expect(udon.units.map { WordBlock.ruby(for: $0, learned: before) } == [nil, "do", nil])
        let after = library.readableKana(through: step("soba-a"))
        #expect(udon.units.map { WordBlock.ruby(for: $0, learned: after) } == [nil, nil, nil])
        // ば는 바탕 は(5b)를 아직 안 배웠다.
        #expect(soba.units.map { WordBlock.ruby(for: $0, learned: after) } == [nil, "ba"])
        // 한자는 늘 표기한다.
        let katsudon = try #require(library.word(text: "かつ丼"))
        #expect(katsudon.units.map { WordBlock.ruby(for: $0, learned: after) }.last != nil)

        // 4a: っ는 읽히고 ぷ(바탕 ふ 8b), ば(바탕 は 5b)는 표기.
        let kippu = try #require(library.word(text: "きっぷうりば"))
        let station = library.readableKana(through: step("station-a"))
        #expect(kippu.units.map { WordBlock.ruby(for: $0, learned: station) } == [nil, nil, "pu", nil, nil, "ba"])
    }

    // MARK: 예시 카드

    /// R2 글자 줄은 예의 to 가운데 romaji가 있는 것(데이터 순서), 예 단어는 최대 2개 (rule-cards.md 1.5).
    /// 카드 화면 수: R1 + [R2] + [R3 footnote]. 짝 카드는 한 장 (1.4, 1.8).
    @Test func cardPages() {
        let dakuten = card("hira-dakuten")
        #expect(RuleExamplePage.glyphs(card: dakuten).map(\.chars) == ["ど", "が", "じ"])
        #expect(RuleExamplePage.words(card: dakuten, library: library).map(\.text) == ["うどん"])
        #expect(RuleCardPage.pages(for: dakuten, isPairCard: false, library: library) == [.rule, .examples, .note])
        #expect(RuleCardPage.pages(for: dakuten, isPairCard: true, library: library) == [.rule])

        let sokuon = card("hira-sokuon")
        #expect(RuleExamplePage.glyphs(card: sokuon).isEmpty)
        #expect(RuleCardPage.pages(for: sokuon, isPairCard: false, library: library) == [.rule, .examples])
        #expect(RuleExamplePage.glyphs(card: card("hira-yoon")).map(\.chars) == ["じゅ", "きゃ"])
        #expect(RuleExamplePage.glyphs(card: library.ruleCards.first { $0.id == "kata-yoon" }!).map(\.chars) == ["シャ"])
        // R3이 있는 카드는 5장 (히라가나 탁점·반탁점·요음, 가타카나 탁점·요음. katakana-allocation.md 3.6).
        let withNote = library.ruleCards.filter { RuleCardPage.pages(for: $0, isPairCard: false, library: library).contains(.note) }
        #expect(Set(withNote.map(\.id)) == ["hira-dakuten", "hira-handakuten", "hira-yoon", "kata-dakuten", "kata-yoon"])
        #expect(library.ruleCards.allSatisfy { RuleCardPage.pages(for: $0, isPairCard: false, library: library).contains(.examples) })
        // 칸이 넘치면 44로 줄인다.
        #expect(RuleExamplePage.cellSizes(["ど", "が", "じ"], room: 335).cell == 56)
        #expect(RuleExamplePage.cellSizes(Array(repeating: "ど", count: 6), room: 335) == (44, 64, 24, 6))
    }
}
