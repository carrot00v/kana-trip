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
    private func session(_ id: String) -> TripSession { library.session(id: id)! }
    private func card(_ id: String) -> RuleCard { library.ruleCards(.hiragana).first { $0.id == id }! }

    /// `sessionID` 앞의 세션을 모두 끝낸 진도.
    private func store(before sessionID: String, storage: RuleCardStorage = RuleCardStorage()) -> ProgressStore {
        let store = ProgressStore(storage: storage, library: library)
        let target = session(sessionID)
        for s in library.sessions(.hiragana) where s.globalIndex < target.globalIndex {
            _ = SessionRun(session: s, store: store, library: library).complete()
        }
        return store
    }

    // MARK: 카드 자리 (hiragana-allocation.md 11.1)

    @Test func cardPlacement() {
        #expect(library.ruleCards(.hiragana).map(\.id) == ["hira-dakuten", "hira-sokuon", "hira-handakuten", "hira-yoon"])
        #expect(library.ruleCards(.hiragana).map(\.stepID) == ["soba-a", "station-a", "station-a", "ryokan-b"])
        #expect(library.ruleCards(.hiragana).map(\.rule) == [.dakuten, .sokuon, .handakuten, .yoon])
        // 한 단계에 카드 둘이면 っ → ゜ (quiz-rules.md 12.2).
        #expect(library.ruleCards(in: step("station-a")).map(\.mark) == ["っ", "゜"])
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
        #expect(word.art == "manjuu")
        let readable = library.readableKana(through: step("ryokan-b"))
        #expect(word.units.allSatisfy { readable.contains($0.kana) })
        // 8a까지는 요음 카드 전이라 じゅ가 읽히지 않는다.
        #expect(!library.readableKana(through: step("ryokan-a")).contains("じゅ"))
        #expect(!library.readableKana(before: step("ryokan-b")).contains("じゅ"))
    }

    @Test func cardDataIsConsistent() {
        for card in library.ruleCards(.hiragana) {
            let step = step(card.stepID)
            // 예 단어는 그 단계 단어다 (12.1).
            for word in card.examples.compactMap(\.word) {
                #expect(step.words.contains { $0.text == word }, "\(card.id): \(word)")
            }
            #expect(card.examples.contains { $0.word != nil }, "\(card.id): 그 단계 단어 예가 없음")
            #expect(card.check.choices.count == 4)
            #expect(Set(card.check.choices).count == 4)
            #expect(card.check.choices.contains(card.check.answer))
            #expect(card.itemKey.hasPrefix(RuleCard.itemKeyPrefix))
            #expect(library.kana(card.itemKey) == nil)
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

        let station = library.readableKana(through: step("station-a"))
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
        #expect(before == 40)
        #expect(after == 28)
        #expect(readableBefore == 35)
        #expect(readableAfter == 43)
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
        let store = store(before: "soba-a")
        let run = SessionRun(session: session("soba-a"), store: store, library: library)
        let udon = try #require(library.word(text: "うどん"))
        let soba = try #require(library.word(text: "そば"))
        // 카드를 보기 전에는 ど에 표기가 남는다.
        #expect(udon.units.map { WordBlock.ruby(for: $0, learned: run.readableKana) } == [nil, "do", nil])
        run.markLearnDone("そ")
        run.markLearnDone("う")
        run.markCardDone(.card(card("hira-dakuten"), pending: false))
        #expect(udon.units.map { WordBlock.ruby(for: $0, learned: run.readableKana) } == [nil, nil, nil])
        // ば는 바탕 は(5b)를 아직 안 배웠다.
        #expect(soba.units.map { WordBlock.ruby(for: $0, learned: run.readableKana) } == [nil, "ba"])
        // 한자는 늘 표기한다.
        let katsudon = try #require(library.word(text: "かつ丼"))
        #expect(katsudon.units.map { WordBlock.ruby(for: $0, learned: run.readableKana) }.last != nil)

        // 4a: っ는 읽히고 ぷ(바탕 ふ 8b), ば(바탕 は 5b)는 표기.
        let kippu = try #require(library.word(text: "きっぷうりば"))
        let station = library.readableKana(through: step("station-a"))
        #expect(kippu.units.map { WordBlock.ruby(for: $0, learned: station) } == [nil, nil, "pu", nil, nil, "ba"])
    }

    // MARK: 세션 안 자리와 저장 (quiz-rules.md 12.2, 14.6)

    @Test func cardComesAfterLastKanaBeforeWords() {
        let storage = RuleCardStorage()
        let store = store(before: "soba-a", storage: storage)
        let run = SessionRun(session: session("soba-a"), store: store, library: library)
        let dakuten = card("hira-dakuten")
        #expect(run.pendingCards.isEmpty)
        #expect(run.learnItems == [.kana("そ"), .kana("う"), .card(dakuten, pending: false)])
        run.markLearnDone("そ")
        run.markLearnDone("う")
        #expect(run.entry == .learn)
        #expect(run.currentLearnItem == .card(dakuten, pending: false))

        // 카드에서 나갔다 들어오면 카드부터 (rule-cards.md 1.9).
        let resumed = SessionRun(session: session("soba-a"), store: store, library: library)
        #expect(resumed.entry == .learn)
        #expect(resumed.currentLearnItem == .card(dakuten, pending: false))

        resumed.markCardDone(.card(dakuten, pending: false))
        #expect(resumed.entry == .words)
        #expect(store.hasSeen(dakuten))
        #expect(storage.state?.seenRuleCards == ["hira-dakuten"])
        #expect(store.progress(for: "soba-a").learnDone == ["そ", "う", "rule:hira-dakuten"])
        #expect(store.progress(for: "soba-a").learnedChars == ["そ", "う"])

        // 다시 읽어도 남는다.
        let reloaded = ProgressStore(storage: storage, library: library)
        #expect(reloaded.hasSeen(dakuten))
        #expect(SessionRun(session: session("soba-a"), store: reloaded, library: library).entry == .words)
    }

    @Test func twoCardsInOneStepKeepDataOrder() {
        let store = store(before: "station-a")
        let run = SessionRun(session: session("station-a"), store: store, library: library)
        #expect(run.learnItems.map { $0.card?.id } == [nil, nil, "hira-sokuon", "hira-handakuten"])
    }

    /// 카드가 생기기 전에 단계를 끝낸 사용자 (hiragana-allocation.md 11.9): 다음 세션 맨 앞에서 한 번 본다.
    @Test func pendingCardForLegacyProgress() throws {
        // soba-a까지 끝냈지만 본 카드가 없는 진도(버전 5, seenRuleCards 없음).
        var legacy = ProgressState()
        for s in library.sessions(.hiragana) where s.globalIndex <= session("soba-a").globalIndex {
            var p = SessionProgress()
            p.completed = true
            legacy.sessions[s.id] = p
        }
        var data = try JSONEncoder().encode(legacy)
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "seenRuleCards")
        data = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(ProgressState.self, from: data)
        #expect(decoded.seenRuleCards.isEmpty)
        #expect(decoded.version == ProgressState.currentVersion)

        let storage = RuleCardStorage(decoded)
        let store = ProgressStore(storage: storage, library: library)
        // 진도는 그대로 남는다(버전을 올려 비우지 않았다).
        #expect(store.isCompleted(session("soba-a")))
        let dakuten = card("hira-dakuten")
        #expect(store.pendingRuleCards(for: session("soba-b")) == [dakuten])
        // 그 단계를 다시 하면 카드는 제자리에 나오므로 밀린 카드가 아니다.
        #expect(store.pendingRuleCards(for: session("soba-a")).isEmpty)

        // 보기 전에는 ど를 배운 글자로 세지 않는다.
        let soba = try #require(library.scene(id: "soba"))
        #expect(!store.learnedKana(in: soba).contains("ど"))

        let run = SessionRun(session: session("soba-b"), store: store, library: library)
        #expect(run.learnItems.first == .card(dakuten, pending: true))
        #expect(run.entry == .learn)
        #expect(!run.readableKana.contains("ど"))
        run.markCardDone(.card(dakuten, pending: true))
        #expect(run.readableKana.contains("ど"))
        #expect(store.hasSeen(dakuten))
        #expect(store.learnedKana(in: soba).contains("ど"))
        // 밀린 카드는 세션 진행에 넣지 않고, 다시 나오지 않는다.
        #expect(store.progress(for: "soba-b").learnDone.isEmpty)
        #expect(store.pendingRuleCards(for: session("soba-b")).isEmpty)
        #expect(run.currentLearnItem == .kana("き"))
    }

    @Test func pendingCardBeforeQuiz() {
        var legacy = ProgressState()
        for s in library.sessions(.hiragana) where s.globalIndex < session("soba-quiz").globalIndex {
            var p = SessionProgress()
            p.completed = true
            legacy.sessions[s.id] = p
        }
        let store = ProgressStore(storage: RuleCardStorage(legacy), library: library)
        let run = SessionRun(session: session("soba-quiz"), store: store, library: library)
        #expect(run.learnItems == [.card(card("hira-dakuten"), pending: true)])
        // 종합 퀴즈 세션의 들어갈 자리는 그대로(QI). 화면이 QI 다음에 카드를 띄운다.
        #expect(run.entry == .quizIntro)
    }

    /// 새 사용자는 단계를 끝낼 때 그 단계의 카드를 본 것으로 남는다(카드는 배우기 안에 있다).
    @Test func completingStepMarksItsCardsSeen() {
        let store = store(before: "shrine-a")
        #expect(Set(store.state.seenRuleCards) == ["hira-dakuten", "hira-sokuon", "hira-handakuten"])
        #expect(store.pendingRuleCards(for: session("shrine-a")).isEmpty)
    }

    // MARK: 예시 카드

    @Test func exampleCardRows() {
        let dakuten = card("hira-dakuten")
        let readable = library.readableKana(through: step("soba-a"))
        // 예의 결과 글자(ど が じ)가 먼저, 나머지는 오십음 순. ぢ·づ는 빼고 5칸까지.
        #expect(RuleExampleCard.nowReadable(card: dakuten, readable: readable, derived: library.derivedKana(.hiragana))
            == ["ど", "が", "じ", "ご", "ず"])
        #expect(RuleExampleCard.words(card: dakuten, library: library, hasGlyphRow: true).map(\.text) == ["うどん"])

        let sokuon = card("hira-sokuon")
        let station = library.readableKana(through: step("station-a"))
        #expect(RuleExampleCard.nowReadable(card: sokuon, readable: station, derived: library.derivedKana(.hiragana)).isEmpty)
        let handakuten = card("hira-handakuten")
        #expect(RuleExampleCard.nowReadable(card: handakuten, readable: station, derived: library.derivedKana(.hiragana)) == ["ぴ"])
    }
}
