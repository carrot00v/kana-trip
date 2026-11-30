import CoreGraphics
import Foundation
import Testing
import UIKit
@testable import KanaTrip

private let library = ContentLibrary.shared

private final class KatakanaStorage: ProgressStorage {
    var state: ProgressState?
    init(_ state: ProgressState? = nil) { self.state = state }
    func load() -> ProgressState? { state }
    func save(_ state: ProgressState) { self.state = state }
}

/// 앞에서부터 n개 세션을 끝낸 진도(세션 실행으로 끝내서 카드도 본 것으로 남는다).
private func store(completing n: Int) -> ProgressStore {
    let store = ProgressStore(storage: KatakanaStorage(), library: library)
    for session in library.sessions.prefix(n) {
        _ = SessionRun(session: session, store: store, library: library).complete()
    }
    return store
}

@Suite("가타카나 장면 데이터")
struct KatakanaDataTests {
    private let scenes = library.scenes(.katakana)
    private let steps = library.steps(.katakana)

    /// 그림이 들어간 가타카나 단어 → 그림 이름 (tools/word_art_katakana.json, home-map.md 12.6 C의 스티커 후보).
    /// 16개 모두. 장면 띠 스티커는 MapTests.katakanaStickers.
    static let wordArt: [String: String] = [
        "ココア": "kokoa", "トマト": "tomato", "ライス": "raisu", "ラーメン": "ramen",
        "ワイン": "wain", "レモンサワー": "remonsawa",
        "チキン": "chikin", "サンドイッチ": "sandoicchi", "マスク": "masuku", "シャンプー": "shanpu",
        "タオル": "taoru", "ベッド": "beddo",
        "タイヤ": "taiya", "ガソリン": "gasorin",
        "バス": "basu", "パスポート": "pasupoto",
    ]

    /// PLAN.md 4번 표, katakana-allocation.md 2.1·4.1.
    @Test func scenesAndStepsFollowAllocation() {
        #expect(scenes.map(\.id) == ["cafe", "restaurant", "drinks", "konbini", "drugstore", "hotel", "rentacar", "airport"])
        #expect(scenes.map(\.order) == Array(1...8))
        #expect(scenes.allSatisfy { $0.script == .katakana && $0.hasContent })
        #expect(steps.map(\.id) == scenes.flatMap { [$0.id + "-a", $0.id + "-b"] })
        #expect(steps.map { $0.kana.joined() } == ["アイスコ", "トマ", "カレラヒ", "メン", "ワルノ", "サシモ", "チキフク", "ツヌ",
                                                 "ケネヘ", "リヨ", "ロム", "タオユニ", "ヤホナ", "セハソ", "テミ", "ウエヲ"])
        #expect(library.title(of: .katakana) == "가타카나")
        // 기본 46자를 한 번씩.
        let all = steps.flatMap(\.kana)
        #expect(all.count == 46 && Set(all).count == 46)
        #expect(Set(all) == Set(KanaStrokeStore.loadKatakana().map(\.char)))
        // 가타카나 글자는 히라가나 단계에 없고 반대도 같다.
        #expect(Set(all).isDisjoint(with: library.steps(.hiragana).flatMap(\.kana)))
    }

    @Test func wordsHaveUnitsMatchingReading() {
        let words = steps.flatMap(\.words)
        #expect(words.count == 73)
        #expect(Set(words.map(\.text)).count == 73)
        #expect(Set(words.map(\.text)).isDisjoint(with: library.steps(.hiragana).flatMap(\.words).map(\.text)))
        for word in words {
            #expect(word.units.map(\.kana).joined() == word.text, "\(word.text) 칸")
            // 칸 로마자를 이으면(ー는 장음 기호) 읽기와 같다. ノンアルコール만 n'a 표기라 다르다(quiz-rules.md 12.6 E3).
            if word.text == "ノンアルコール" {
                #expect(word.spelledReading == "nonarukōru" && word.reading == "non'arukōru")
            } else {
                #expect(word.spelledReading == word.reading, "\(word.text): \(word.spelledReading) ≠ \(word.reading)")
            }
            // 칸은 기본 글자, 파생 글자 표의 칸(탁음·요음·외래어 조합·ッ·ー) 가운데 하나다.
            for unit in word.units {
                #expect(library.kana(unit.kana) != nil || library.derivedKana(.katakana)[unit.kana] != nil, "\(word.text) \(unit.kana)")
                #expect(unit.isLong == (unit.kana == "ー"))
            }
            // 단어 그림은 스티커 겸용으로 그린 단어에만 있다(home-map.md 12.6 C). 기리 설명은 giri-lines.md 12.4에서 옮겼다.
            #expect(word.art == Self.wordArt[word.text], "\(word.text) 그림")
            #expect(!(word.giri ?? "").isEmpty)
        }
        // 그림 이름마다 앱 에셋이 있다(WordArtView가 찾는 이름).
        for art in Self.wordArt.values {
            #expect(UIImage(named: "WordArt-\(art)") != nil, "WordArt-\(art)")
        }
        let toast = try? #require(words.first { $0.text == "トースト" })
        #expect(toast?.units.map(\.romaji) == ["to", "ō", "su", "to"])
        let cup = words.first { $0.text == "カップヌードル" }
        #expect(cup?.units.map(\.romaji) == ["ka", "p", "pu", "nu", "ū", "do", "ru"])
        #expect(words.first { $0.text == "シャンプー" }?.units.map(\.kana) == ["シャ", "ン", "プ", "ー"])
    }

    /// 새 글자는 자기 단계 단어에 나온다. ヲ만 단어 없이 둔다(katakana-allocation.md 4.4).
    @Test func newKanaAppearInStepWords() {
        var missing: [String] = []
        for step in steps {
            let used = Set(step.words.flatMap(\.units).map(\.kana))
            missing += step.kana.filter { !used.contains($0) }
        }
        #expect(missing == ["ヲ"])
    }

    /// katakana-allocation.md 6.2·6.4의 손으로 센 값을 실제 데이터로 다시 센다(tools/check_kana_allocation.py와 같은 값).
    @Test func readableCountsMatchAllocation() {
        var perStep: [Int] = []
        var ruby = 0
        var readableWords = 0
        for step in steps {
            let readable = library.readableKana(through: step)
            var full = 0
            for word in step.words {
                let left = word.kanaUnits.count { !readable.contains($0.kana) }
                ruby += left
                if left == 0 { full += 1 }
            }
            readableWords += full
            perStep.append(full)
        }
        #expect(readableWords == 61)
        #expect(ruby == 22)
        #expect(perStep == [2, 2, 3, 2, 3, 4, 2, 5, 5, 5, 5, 4, 4, 5, 5, 5])
    }
}

@Suite("가타카나 규칙 카드와 파생 글자")
struct KatakanaRuleTests {
    @Test func cardPlacement() {
        let cards = library.ruleCards(.katakana)
        #expect(cards.map(\.stepID) == ["cafe-b", "drinks-a", "konbini-b", "konbini-b", "drugstore-b", "hotel-a"])
        #expect(cards.map(\.rule) == [.chouon, .dakuten, .sokuon, .handakuten, .yoon, .smallVowel])
        // 한 단계에 카드 둘이면 ッ → ゜ (quiz-rules.md 12.2).
        #expect(library.ruleCards(in: library.step(id: "konbini-b")!).map(\.mark) == ["ッ", "゜"])
        // 히라가나 카드는 4장(요음 카드 8b 포함).
        #expect(library.ruleCards(.hiragana).count == 4)
        for card in cards {
            let step = library.step(id: card.stepID)!
            for word in card.examples.compactMap(\.word) {
                #expect(step.words.contains { $0.text == word }, "\(card.id): \(word)")
            }
            #expect(Set(card.check.choices).count == 4 && card.check.choices.contains(card.check.answer))
            // 결과 칸(トー는 마지막 ー)은 이 문자의 파생 글자 표에서 카드 규칙이다.
            let table = library.derivedKana(.katakana)
            #expect((table[card.pair.to] ?? card.pair.to.last.flatMap { table[String($0)] })?.rule == card.rule, "\(card.id)")
        }
    }

    @Test func derivedTable() {
        let table = library.derivedKana(.katakana)
        #expect(table.count { $0.value.rule == .dakuten } == 20)
        #expect(table.count { $0.value.rule == .handakuten } == 5)
        #expect(table.count { $0.value.rule == .yoon } == 33)
        #expect(table.count { $0.value.rule == .smallVowel } == 6)
        #expect(table["ッ"]?.rule == .sokuon && table["ッ"]?.base == nil)
        #expect(table["ー"]?.rule == .chouon && table["ー"]?.inQuiz == false)
        #expect(table["ヂ"]?.inQuiz == false && table["ヅ"]?.inQuiz == false)
        #expect(table["ジュ"]?.base == "ジ" && table["ジュ"]?.romaji == "ju")
        #expect(table["チェ"] == DerivedKana(base: "チ", rule: .smallVowel, romaji: "che", quiz: nil, write: false))
        for (char, entry) in table {
            if let base = entry.base {
                #expect(library.kana(base) != nil || table[base] != nil, "\(char)의 바탕 \(base)")
            }
        }
        // 두 문자 표의 키는 겹치지 않고, 합친 표는 두 표의 합이다.
        #expect(library.derivedKana.count == table.count + library.derivedKana(.hiragana).count)
    }

    /// 배운 글자 계산은 문자별로 따로 한다 (quiz-rules.md 12.4).
    @Test func readableIsPerScript() {
        let step = { (id: String) in library.step(id: id)! }
        // 1a에는 ー가 아직 없고, 1b 카드 뒤에 생긴다.
        #expect(!library.readableKana(through: step("cafe-a")).contains("ー"))
        #expect(library.readableKana(through: step("cafe-b")).contains("ー"))
        // 히라가나 ゛·っ 카드는 가타카나에 넘어오지 않는다.
        #expect(!library.readableKana(through: step("restaurant-b")).contains("ガ"))
        #expect(!library.readableKana(through: step("restaurant-b")).contains("ッ"))
        // 3a ゛ 카드: 바탕을 배운 탁음 ガ ゴ ズ ド ビ (katakana-allocation.md 3.2).
        let drinks = library.readableKana(through: step("drinks-a"))
        #expect(Set(drinks.filter { library.derivedKana(.katakana)[$0]?.rule == .dakuten }) == ["ガ", "ゴ", "ズ", "ド", "ビ"])
        // 가타카나 글자로는 히라가나 계산이 바뀌지 않는다.
        #expect(!library.readableKana(through: step("ryokan-b")).contains { KanaScript.of($0) == .katakana })
        // 4b: ッ, ゜. 5b: 요음 シャ. 6a: 외래어 조합 チェ.
        #expect(library.readableKana(through: step("konbini-b")).isSuperset(of: ["ッ", "プ", "ピ"]))
        #expect(library.readableKana(through: step("drugstore-b")).contains("シャ"))
        #expect(!library.readableKana(through: step("drugstore-b")).contains("チェ"))
        #expect(library.readableKana(through: step("hotel-a")).contains("チェ"))
        // 짝 카드가 열리는 예: ハ(7b) 전에는 バ가 읽히지 않는다(ユニットバス).
        #expect(!library.readableKana(through: step("hotel-b")).contains("バ"))
        #expect(library.readableKana(through: step("rentacar-b")).isSuperset(of: ["バ", "パ"]))
    }

    /// 배우기 세션 항목: 새 글자 → 이 단계 카드 (quiz-rules.md 12.2).
    @Test func learnItemsIncludeKatakanaCards() throws {
        let store = store(completing: 25)  // 카페 a까지 끝냄
        let session = try #require(library.session(id: "cafe-b"))
        let run = SessionRun(session: session, store: store, library: library)
        #expect(run.learnItems.count == 3)
        #expect(run.learnItems.prefix(2) == [.kana("ト"), .kana("マ")])
        #expect(run.learnItems.last?.card?.id == "kata-chouon")
        // 히라가나 카드는 이미 봤으므로 밀린 카드가 없다.
        #expect(run.pendingCards.isEmpty)
        // 단계 b는 단계 a 첫 단어를 다시 읽고 시작한다.
        #expect(run.orderedWords.first?.text == "ココア")
    }
}

@Suite("가타카나 진행과 보상")
struct KatakanaProgressTests {
    /// 히라가나 장면 8 종합 퀴즈를 끝내야 가타카나 장면 1이 열린다.
    @Test func katakanaOpensAfterHiraganaScene8() throws {
        let cafeA = try #require(library.session(id: "cafe-a"))
        let ryokanQuiz = try #require(library.session(id: "ryokan-quiz"))
        #expect(library.sessions.firstIndex { $0.id == "cafe-a" } == library.sessions.firstIndex { $0.id == "ryokan-quiz" }! + 1)

        let before = store(completing: 23)
        #expect(!before.isUnlocked(cafeA))
        #expect(before.homeTarget()?.session.id == ryokanQuiz.id)

        let after = store(completing: 24)
        #expect(after.isUnlocked(cafeA))
        #expect(!after.isUnlocked(try #require(library.session(id: "cafe-b"))))
        #expect(after.homeTarget()?.session.id == "cafe-a")
        #expect(after.giriHomeTurn() == .katakanaStart(scene: "카페"))
        // C2의 "다음 장면이 열렸어요"는 가타카나 카페를 가리킨다.
        #expect(library.scene(after: try #require(library.scene(id: "ryokan")))?.id == "cafe")
        #expect(library.scene(after: try #require(library.scene(id: "airport"))) == nil)
        // 종합 퀴즈 2부의 "직전 장면"은 같은 문자 안에서만 본다.
        #expect(library.scene(before: try #require(library.scene(id: "cafe"))) == nil)
    }

    /// reward-system.md 3.1: 가타카나 세션도 처음 끝낼 때마다 100엔. 가타카나 아이템이 없어 장면 완료에 열리는 것은 없다.
    @Test func katakanaSessionsPayButUnlockNoItems() {
        let store = store(completing: 24)
        let coins = store.rewards.coins
        var grants: [RewardGrant] = []
        for session in library.sessions(in: library.scene(id: "cafe")!) {
            grants.append(SessionRun(session: session, store: store, library: library).complete())
        }
        #expect(grants.map(\.coins) == [100, 100, 100])
        #expect(grants.allSatisfy { $0.unlockedItemIDs.isEmpty && $0.milestoneCoins == 0 })
        #expect(store.rewards.coins == coins + 300)
        #expect(store.rewardCatalog.items(forScene: "cafe").isEmpty)
        #expect(store.rewardCatalog.katakanaSceneIDs == library.scenes(.katakana).map(\.id))
    }

    /// 16장면을 모두 끝내면 안 산 아이템을 모두 받는다(reward-system.md 2.2).
    @Test func allScenesGrantRemainingItems() {
        let store = store(completing: library.sessions.count)
        #expect(store.rewards.paid.contains(RewardRules.allMilestoneKey))
        let sale = store.rewardCatalog.saleItems.filter { !$0.isDefault }.map(\.id)
        #expect(Set(sale).isSubset(of: store.rewards.owned))
        #expect(store.giriHomeTurn() == .allDone)
    }

    /// 복습 대기 목록은 문자별로 본다: 히라가나 글자는 가타카나 퀴즈에 섞이지 않는다 (quiz-rules.md 5.4).
    @Test func reviewQueueIsPerScript() throws {
        var state = ProgressState()
        state.reviewQueue = ["さ": 3, "ア": 1]
        let store = ProgressStore(storage: KatakanaStorage(state), library: library)
        #expect(store.reviewKana(for: try #require(library.scene(id: "restaurant"))) == ["ア"])
        #expect(store.reviewKana(for: try #require(library.scene(id: "station"))) == ["さ"])
    }
}

@Suite("가타카나 종합 퀴즈")
struct KatakanaQuizTests {
    @Test func everySceneBuildsAQuiz() throws {
        for scene in library.scenes(.katakana) {
            var rng = SeededGenerator(seed: 11)
            let quiz = QuizBuilder(library: library, scene: scene, review: []).make(using: &rng)
            let reading = try #require(quiz.parts.first { $0.kind == .readingChoice })
            // 1부는 새 글자 + 규칙 글자 D (quiz-rules.md 12.3).
            #expect(reading.items.compactMap(\.kana).sorted() == (scene.kana + QuizBuilder.ruleKana(for: scene, library: library)).sorted(), "\(scene.id)")
            for item in reading.items {
                #expect(Set(item.wrongs.map(\.romaji)).count == 3, "\(scene.id) \(item.kana ?? "")")
                #expect(!item.wrongs.contains { $0.romaji == item.answer })
            }
            let words = try #require(quiz.parts.first { $0.kind == .wordReading })
            // 장면 1은 이 장면 3개, 그 뒤 4개 장면은 2 + 직전 1, 장면 5부터 지난 장면 1개 더 (quiz-rules.md 3.1).
            #expect(words.items.count == (scene.order == 1 ? 3 : scene.order < 5 ? 3 : 4), "\(scene.id)")
            for item in words.items {
                let word = try #require(library.word(text: item.word ?? ""))
                #expect(item.answer == word.reading)
                #expect(word.units.count <= QuizBuilder.maxWordUnits)
                #expect(word.units.allSatisfy { library.readableKana(through: scene).contains($0.kana) })
                #expect(Set(item.wrongs.map(\.romaji)).count == item.wrongs.count && !item.wrongs.contains { $0.romaji == item.answer })
                // 오답은 칸 하나만 바꾼다. ー 칸은 바꾸지 않는다.
                for wrong in item.wrongs {
                    let index = try #require(wrong.changedIndex)
                    #expect(!word.units[index].isLong)
                }
                // 히라가나 단어는 섞이지 않는다.
                #expect(KanaScript.of(word.text) == .katakana)
            }
            let writing = try #require(quiz.parts.first { $0.kind == .recallWrite })
            let write = QuizRuleKanaTests.writeTable[scene.id].map { [$0] } ?? []
            #expect(writing.items.compactMap(\.kana).sorted() == (scene.kana + write).sorted())
        }
    }

    /// 장음이 든 단어도 2부에 나온다(결정 6 A: ー 칸은 앞 모음 장음). 카페는 トースト를 넣을 수 있다.
    @Test func longVowelWordsAreEligible() throws {
        let readable = library.readableKana(through: try #require(library.scene(id: "cafe")))
        let toast = try #require(library.word(text: "トースト"))
        #expect(QuizBuilder.isEligible(toast, readable: readable))
        // 7칸 단어(カップヌードル)는 E4로 빠진다.
        let cup = try #require(library.word(text: "カップヌードル"))
        #expect(!QuizBuilder.isEligible(cup, readable: library.readableKana(through: try #require(library.scene(id: "konbini")))))
        // 오답 로마자도 장음 기호로 만든다: トースト의 ト를 ア로 바꾸면 ー가 바꾼 칸의 모음을 늘려 "āsuto".
        var rng = SeededGenerator(seed: 3)
        let builder = QuizBuilder(library: library, scene: try #require(library.scene(id: "cafe")), review: [])
        for wrong in builder.wordWrongs(for: toast, using: &rng) where wrong.changedIndex == 0 {
            #expect(wrong.romaji.hasSuffix("suto") && wrong.romaji.contains { "āīūēō".contains($0) }, "\(wrong.romaji)")
        }
        #expect(TripWord.spell(toast.units, romaji: ["a", "ō", "su", "to"]) == "āsuto")
    }
}

@Suite("가타카나 소리")
struct KatakanaVoiceTests {
    @Test func katakanaUsesHiraganaFiles() throws {
        let index = try #require(VoiceIndex.load(from: Bundle(for: ProgressStore.self)))
        for kana in KanaStrokeStore.loadKatakana() {
            let name = try #require(index.fileName(for: kana.char, as: .kana), "\(kana.char)")
            #expect(name == index.kana[VoiceIndex.hiraganaForm(of: kana.char) ?? ""])
        }
        #expect(index.fileName(for: "ヲ", as: .kana) == index.kana["を"])
        #expect(index.fileName(for: "ド", as: .kana) == index.kana["ど"])
        #expect(index.isSilent("ッ", as: .kana) && index.isSilent("ー", as: .kana))
        #expect(!index.isSilent("ツ", as: .kana))
        #expect(VoiceIndex.hiraganaForm(of: "シャ") == "しゃ")
        #expect(VoiceIndex.hiraganaForm(of: "ー") == nil)
        // 가타카나 단어도 소리 파일이 있다(2026-11-30, 최종 적용 6). 넣지 못한 단어는 missingWords에 있고 소리 버튼을 숨긴다.
        let katakanaWords = library.steps(.katakana).flatMap(\.words)
        #expect(katakanaWords.count == 73)
        for word in katakanaWords {
            if index.missingWords.contains(word.text) {
                #expect(!index.hasWordSound(word.text), "\(word.text)")
                continue
            }
            let name = try #require(index.fileName(for: word.text, as: .word), "\(word.text)")
            #expect(VoiceIndex.url(of: name, in: Bundle(for: ProgressStore.self)) != nil, "\(word.text): \(name).m4a 없음")
        }
        #expect(library.steps(.hiragana).flatMap(\.words).allSatisfy { index.hasWordSound($0.text) })
    }

    /// 요음·외래어 조합 칸(シャ, チェ, ティ)도 같은 소리의 히라가나 키(しゃ, ちぇ, てぃ)로 파일을 찾는다.
    /// ヂ·ヅ는 ジ·ズ와 같은 파일이고, 따로 만들지 않은 글자는 missingKana에 있다.
    @Test func derivedKanaUseHiraganaKeys() throws {
        let index = try #require(VoiceIndex.load(from: Bundle(for: ProgressStore.self)))
        for char in library.derivedKana.keys.sorted() {
            if index.isSilent(char, as: .kana) { continue }
            let hira = VoiceIndex.hiraganaForm(of: char) ?? char
            if index.missingKana.contains(hira) { continue }
            let name = try #require(index.fileName(for: char, as: .kana), "\(char): 목록에 없음")
            #expect(VoiceIndex.url(of: name, in: Bundle(for: ProgressStore.self)) != nil, "\(char): \(name).m4a 없음")
        }
        #expect(index.fileName(for: "ヂ", as: .kana) == index.kana["じ"])
        #expect(index.fileName(for: "づ", as: .kana) == index.kana["ず"])
        #expect(index.fileName(for: "ウォ", as: .kana) != index.kana["を"])
    }
}

@Suite("닮은 글자 가리기 (コ/ユ)")
struct RivalJudgeTests {
    private let tolerance = JudgeTolerance()
    private let katakana = Dictionary(uniqueKeysWithValues: KanaStrokeStore.loadKatakana().map { ($0.char, $0) })
    private let hiragana = KanaStrokeStore.loadHiragana()

    /// A의 기준 획을 B 자리에 차례로 쓴다. 모두 맞으면 nil, 아니면 처음 틀린 획과 판정.
    private func write(_ strokes: [[CGPoint]], as target: Kana) -> (stroke: Int, verdict: StrokeVerdict)? {
        var attempt = WritingAttempt()
        for (n, stroke) in strokes.enumerated() {
            let verdict = attempt.submit(stroke, strokes: target.strokes, tolerance: tolerance, rivals: KanaStrokeStore.rivals(of: target))
            if verdict != .correct { return (n, verdict ?? .offTarget) }
        }
        return nil
    }

    @Test func rivalsAreFoundFromStrokeData() throws {
        let ko = try #require(katakana["コ"]), yu = try #require(katakana["ユ"])
        #expect(KanaStrokeStore.rivals(of: ko) == [yu.strokes])
        #expect(KanaStrokeStore.rivals(of: yu) == [ko.strokes])
        // 닮은 글자가 있는 글자는 몇 개뿐이다. 히라가나는 한 획 글자(そ, る)만이라 이 판정이 걸리지 않는다.
        let withRivals = (hiragana + katakana.values).filter { !KanaStrokeStore.rivals(of: $0).isEmpty }.map(\.char).sorted()
        #expect(withRivals == ["そ", "る", "コ", "ソ", "ユ", "リ"])
    }

    /// PLAN.md 8번: 지금 허용 오차로는 コ를 써도 ユ가 통과했다. 이제 두 번째 획에서 걸린다(반대도).
    @Test func koAndYuNoLongerPassForEachOther() throws {
        let ko = try #require(katakana["コ"]), yu = try #require(katakana["ユ"])
        let so = try #require(katakana["ソ"]), ri = try #require(katakana["リ"])
        for (drawn, target) in [(ko, yu), (yu, ko), (ri, so), (so, ri)] {
            // 예전 판정(닮은 글자 없이)으로는 모두 통과했다.
            var old = WritingAttempt()
            for stroke in drawn.strokes { _ = old.submit(stroke, strokes: target.strokes, tolerance: tolerance) }
            #expect(old.isFinished(strokeCount: target.strokes.count) && old.mistakes == 0, "\(drawn.char) → \(target.char) 예전")
            let result = write(drawn.strokes, as: target)
            #expect(result?.stroke == 1 && result?.verdict == .offTarget, "\(drawn.char)를 \(target.char) 자리에: \(String(describing: result))")
        }
    }

    /// 정답 획은 떨어지지 않는다: 기준 획, 촘촘한 점, 글자 전체를 옮기고 키우고 줄이고 기울인 것.
    @Test func correctWritingStillPasses() throws {
        var failures: [String] = []
        let variants: [(String, (CGPoint) -> CGPoint)] = [
            ("그대로", { $0 }),
            ("이동", { CGPoint(x: $0.x + 12, y: $0.y - 10) }),
            ("작게", { CGPoint(x: 54.5 + ($0.x - 54.5) * 0.8, y: 54.5 + ($0.y - 54.5) * 0.8) }),
            ("크게", { CGPoint(x: 54.5 + ($0.x - 54.5) * 1.2, y: 54.5 + ($0.y - 54.5) * 1.2) }),
            ("좁게", { CGPoint(x: 54.5 + ($0.x - 54.5) * 0.85, y: $0.y) }),
            ("넓게", { CGPoint(x: 54.5 + ($0.x - 54.5) * 1.15, y: $0.y) }),
        ]
        for kana in hiragana + katakana.values {
            for (name, transform) in variants {
                let strokes = kana.strokes.map { StrokeShaper.densify($0.map(transform), step: 0.7) }
                // 변형이 예전 판정에서도 통과하는 경우만 본다(새 판정이 더 떨어뜨리지 않는지).
                var old = WritingAttempt()
                for s in strokes { _ = old.submit(s, strokes: kana.strokes, tolerance: tolerance) }
                guard old.mistakes == 0 else { continue }
                if let miss = write(strokes, as: kana) { failures.append("\(kana.char) \(name) 획\(miss.stroke + 1): \(miss.verdict)") }
            }
        }
        #expect(failures.isEmpty, "\(failures)")
    }

    /// 가타카나 기준 획도 히라가나와 같은 판정 성질을 가진다: 그대로면 정답, 거꾸로면 역방향.
    @Test func katakanaReferenceAndReversed() {
        var failures: [String] = []
        for kana in katakana.values {
            var attempt = WritingAttempt()
            for (n, stroke) in kana.strokes.enumerated() {
                let reversed = StrokeJudge.judge(drawn: stroke.reversed(), strokes: kana.strokes, index: n, tolerance: tolerance,
                                                 previous: attempt.accepted, rivals: KanaStrokeStore.rivals(of: kana))
                if reversed != .reversed { failures.append("\(kana.char) 획\(n + 1) 역방향: \(reversed)") }
                let verdict = attempt.submit(stroke, strokes: kana.strokes, tolerance: tolerance, rivals: KanaStrokeStore.rivals(of: kana))
                if verdict != .correct { failures.append("\(kana.char) 획\(n + 1): \(String(describing: verdict))") }
            }
        }
        #expect(failures.isEmpty, "\(failures)")
    }

    /// 다른 획(뒤 획)을 먼저 그으면 순서 오류로 남는다(닮은 글자 판정이 앞서지 않는다).
    @Test func otherStrokeIsStillWrongOrder() throws {
        let yu = try #require(katakana["ユ"])
        #expect(StrokeJudge.judge(drawn: yu.strokes[1], strokes: yu.strokes, index: 0, tolerance: tolerance,
                                  rivals: KanaStrokeStore.rivals(of: yu)) == .wrongOrder(drawn: 1))
    }

    @Test func toleranceScalesRivalValues() {
        let base = JudgeTolerance()
        let loose = base.scaled(by: 1.5)
        #expect(loose.rivalEndpoint == base.rivalEndpoint * 1.5 && loose.rivalMargin == base.rivalMargin * 1.5)
        #expect(loose.frameScale == base.frameScale)
    }
}
