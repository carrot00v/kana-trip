import Foundation
import Testing
@testable import KanaTrip

// docs/content/learning-steps.md 11.3의 계산 규칙을 문서 표로 확인한다:
// 챕터 구성(0번), 닮은 글자 화면 수(3.1), 읽기 규칙 챕터(3.2), 글자 퀴즈(3.4), 단어 읽기(3.5), d·W(3.6), 상자(3.7), 진도 옮기기(10번).

private let library = ContentLibrary.shared
private let builder = CourseBuilder(library: library)

private final class CourseStorage: ProgressStorage {
    var saved: ProgressState?
    var raw: Data?
    func load() -> ProgressState? {
        if let raw { return try? JSONDecoder().decode(ProgressState.self, from: raw) }
        return saved
    }
    func save(_ state: ProgressState) { saved = state }
}

private func steps(_ script: KanaScript) -> [TripStep] { library.steps(script) }
private func labels(_ script: KanaScript) -> [String] {
    library.scenes(script).flatMap { scene in ["\(scene.order)a", "\(scene.order)b"] }
}

@Suite("코스 구성 (learning-steps.md 3번)")
struct CourseCompositionTests {
    /// 3.1 표: 닮은 글자 화면 수(쌍의 늦게 배우는 글자가 그 묶음에 있는 쌍).
    @Test func pairScreensPerCourse() {
        let expected: [KanaScript: [Int]] = [
            .hiragana: [0, 1, 1, 0, 0, 1, 1, 1, 0, 3, 3, 3, 0, 1, 2, 2],
            .katakana: [0, 1, 0, 0, 1, 1, 1, 3, 1, 1, 2, 4, 2, 3, 1, 3],
        ]
        for (script, counts) in expected {
            let got = steps(script).map { step in
                builder.newKanaItems(step: step).count { if case .pair = $0 { true } else { false } }
            }
            #expect(got == counts, "\(script): \(zip(labels(script), got).map { "\($0) \($1)" })")
        }
    }

    /// 1b의 い 뒤에 い–こ (scene-flow.md 7.2, 17번).
    @Test func sushiBPairComesAfterI() throws {
        let items = builder.newKanaItems(step: try #require(library.step(id: "sushi-b")))
        #expect(items == [.kana("い"), .pair("い", "こ"), .kana("か"), .kana("た")])
    }

    /// 3.2: 읽기 규칙 챕터가 있는 코스(밀린 카드 없을 때).
    @Test func rulesChapterCourses() {
        let expected: [KanaScript: Set<String>] = [
            .hiragana: ["3a", "3b", "4a", "4b", "5b", "6a", "6b", "7a", "8a", "8b"],
            .katakana: ["1b", "3a", "3b", "4a", "4b", "5a", "5b", "6a", "6b", "7a", "7b", "8a"],
        ]
        for (script, want) in expected {
            let got = Set(zip(labels(script), steps(script)).filter { !builder.ruleItems(step: $0.1, deferred: nil).isEmpty }.map(\.0))
            #expect(got == want, "\(script): 더 있음 \(got.subtracting(want).sorted()), 빠짐 \(want.subtracting(got).sorted())")
        }
    }

    /// 4번 표의 p(짝 카드 수). 히라가나는 표와 같다. 가타카나 표는 결과 글자 수(ヂ·ヅ 포함)로 센 값이라(4a 4, 4b 1, 5a 3, 7a 2, 7b 4)
    /// 바탕 글자마다 한 장(rule-cards.md 1.8), ヂ·ヅ 제외로 만든 이 값과 다르다(보고).
    @Test func pairCardsPerCourse() {
        let expected: [KanaScript: [Int]] = [
            .hiragana: [0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 1, 1, 1, 0, 2, 2],
            .katakana: [0, 0, 0, 0, 0, 2, 3, 0, 2, 0, 0, 1, 1, 3, 1, 0],
        ]
        for (script, counts) in expected {
            let got = steps(script).map { builder.pairCards(step: $0, deferred: nil).count }
            #expect(got == counts, "\(script): \(zip(labels(script), got).map { "\($0) \($1)" })")
        }
    }

    /// 3.6 표: 글자 퀴즈의 규칙 글자 d(a / b)와 쓰기 코스의 W.
    @Test func ruleKanaAndWriteKana() {
        let d: [KanaScript: [String?]] = [
            .hiragana: [nil, nil, nil, nil, "ど", "ぎ", nil, "ぴ", nil, "ば", "ぐ", "ざ", "ぜ", nil, "で", "じゅ"],
            .katakana: [nil, nil, nil, nil, "ビ", "ザ", "ギ", "プ", "ゲ", "シャ", "チェ", "ダ", "ボ", "ゼ", "デ", nil],
        ]
        let w: [KanaScript: [String?]] = [
            .hiragana: [nil, nil, "ど", "ぴ", "ば", "ぐ", "ぜ", "で"],
            .katakana: [nil, nil, "ビ", "ギ", "ゲ", "ダ", "ボ", "デ"],
        ]
        for script in KanaScript.allCases {
            let got = steps(script).map { builder.ruleKana(step: $0) }
            #expect(got == d[script]!, "\(script) d: \(zip(labels(script), got).map { "\($0) \($1 ?? "—")" })")
            let gotW = library.scenes(script).map { builder.writeRuleKana(scene: $0) }
            #expect(gotW == w[script]!, "\(script) W: \(gotW)")
            // 쓰기 코스 글자 수 m (3.6).
            let m = library.scenes(script).map { builder.writingKana(scene: $0).count }
            #expect(m == (script == .hiragana ? [6, 6, 7, 6, 7, 7, 6, 7] : [6, 6, 7, 7, 6, 7, 7, 6]), "\(script) m: \(m)")
        }
    }

    /// 3.5 표: 자리별 단어 읽기 단어(고른 순서).
    @Test func readingWords() {
        let expected: [KanaScript: [[String]]] = [
            .hiragana: [
                ["すし"], ["いか", "たこ"], ["とんかつ", "かつ丼"], ["ひれかつ", "おろし"],
                ["うどん", "そば"], ["きつね", "かけ", "おかめ"], ["きっぷうりば", "えき", "いりぐち"], ["のりかえ", "こちら", "のりば"],
                ["おまいり", "おみくじ", "おまもり"], ["おまもり", "たこやき", "あたり"], ["つくね", "かわ", "むね"], ["ささみ", "おにぎり", "なんこつ"],
                ["おんせん", "ゆかた"], ["ぬる湯", "たぬき", "ひのき"], ["ようこそ", "おもてなし", "ほうじ茶"], ["まんじゅう", "おふろ", "おへや"],
            ],
            .katakana: [
                ["アイス", "ココア"], ["トースト", "トマト", "コーヒー"], ["カレー", "ライス", "ヒレ"], ["ラーメン", "メンマ", "マヨ"],
                ["ビール", "ワイン"], ["レモンサワー", "カシス", "サワー"], ["チキン", "フランク"], ["カップヌードル", "スイーツ", "カツ"],
                ["スキンケア", "ネイル", "ヘアカラー", "コスメ"], ["シャンプー", "クスリ", "マツキヨ"], ["チェックイン", "フロント", "ルーム", "コロッケ"], ["タオル", "ユニットバス", "トイレ"],
                ["タイヤ", "スマホ", "カーナビ", "レンタカー"], ["セルフ", "ハイオク", "ガソリン"], ["ホテル", "ターミナル", "タクシー"], ["カウンター", "エアライン", "ウーロンハイ"],
            ],
        ]
        for (script, words) in expected {
            for (label, (step, want)) in zip(labels(script), zip(steps(script), words)) {
                let got = builder.readingWords(step: step).map(\.text)
                #expect(got == want, "\(script) \(label): \(got) / 문서 \(want)")
                // 데이터의 단어가 3.5 자격을 지키는지.
                for word in builder.readingWords(step: step) {
                    let card = library.ruleCards(in: step).contains { $0.examples.contains { $0.word == word.text } }
                    #expect(builder.isEligible(word, readable: library.readableKana(through: step), isCardWord: card), "\(label) \(word.text)")
                }
            }
        }
    }

    /// 0번·3.4: 1a는 새 글자 → 글자 퀴즈 → 단어 읽기. 글자 퀴즈는 묶음 글자마다 (가) 1 + (바)/(나) 2.
    /// 첫 문항은 새 글자 챕터에서 마지막에 본 글자가 아니다. 1a의 듣기 보기는 3개(배운 글자 3자).
    @Test func sushiAKanaQuiz() throws {
        let course = try #require(library.course(id: "sushi-a"))
        for seed in 0..<20 {
            var rng = SeededGenerator(seed: UInt64(seed))
            let progress = builder.build(course, context: CourseContext(), using: &rng)
            let chapters = try #require(progress.chapters)
            #expect(chapters.map(\.kind) == [.newKana, .kanaQuiz, .words])
            let quiz = try #require(chapters[1].quiz)
            #expect(quiz.items.map(\.kind) == [.readingChoice, .readingChoice, .readingChoice, .romajiChoice, .romajiChoice])
            #expect(quiz.items.first?.kana != "こ")
            #expect(Set(quiz.items.prefix(3).compactMap(\.kana)) == ["す", "し", "こ"])
            for item in quiz.items.suffix(2) { #expect(item.wrongs.count == 2) }
            // (가) 보기 4개: 배운 글자가 3자라 이 장면의 안 배운 글자 로마자를 빌린다 (3.4 ④).
            for item in quiz.items.prefix(3) {
                #expect(item.wrongs.count == 3)
                #expect(item.wrongs.contains { ["i", "ka", "ta"].contains($0.romaji) })
            }
            let words = try #require(chapters[2].quiz)
            #expect(words.items.map(\.word) == ["すし"])
        }
    }

    /// 3a: 읽기 규칙 챕터(゛), 글자 퀴즈의 d = ど, 단어 읽기 うどん(카드 예 단어) 먼저.
    @Test func sobaAHasRulesChapter() throws {
        let course = try #require(library.course(id: "soba-a"))
        var rng = SeededGenerator(seed: 4)
        let progress = builder.build(course, context: CourseContext(), using: &rng)
        let chapters = try #require(progress.chapters)
        #expect(chapters.map(\.kind) == [.newKana, .rules, .kanaQuiz, .words])
        #expect(chapters[1].items == [.card("hira-dakuten", deferred: false)])
        #expect(chapters[2].quiz?.items.compactMap(\.kana).contains("ど") == true)
        #expect(chapters[3].quiz?.items.first?.word == "うどん")
        #expect(progress.ruleKana == "ど")
    }

    /// 4a: 칸 빼기 오답 (きっぷうりば → kipuuriba).
    @Test func dropWrongForSokuon() throws {
        let course = try #require(library.course(id: "station-a"))
        var rng = SeededGenerator(seed: 2)
        let progress = builder.build(course, context: CourseContext(), using: &rng)
        let words = try #require(progress.chapters?.first { $0.kind == .words }?.quiz)
        let kippu = try #require(words.items.first { $0.word == "きっぷうりば" })
        #expect(kippu.wrongs.contains { $0.romaji == "kipuuriba" && $0.original == "っ" && $0.replacement == nil })
        #expect(kippu.wrongs.count == 3)
    }

    /// 3.6: 쓰기 코스는 따라 쓰기 → 안 보고 쓰기. 첫 안 보고 쓰기 문항은 마지막에 따라 쓴 글자가 아니다.
    @Test func writingCourse() throws {
        let course = try #require(library.course(id: "soba-write"))
        for seed in 0..<10 {
            var rng = SeededGenerator(seed: UInt64(seed))
            let progress = builder.build(course, context: CourseContext(), using: &rng)
            let chapters = try #require(progress.chapters)
            #expect(chapters.map(\.kind) == [.trace, .recall])
            #expect(chapters[0].items == ["そ", "う", "き", "ね", "け", "め", "ど"].map(CourseItem.trace))
            #expect(chapters[1].quiz?.items.first?.kana != "ど")
            #expect(Set(chapters[1].quiz?.items.compactMap(\.kana) ?? []) == ["そ", "う", "き", "ね", "け", "め", "ど"])
        }
    }
}

@Suite("복습 상자 (learning-steps.md 3.7, 7번)")
struct BoxTests {
    /// 7번 예시: 스시집을 모두 맞히고 쓰기에서 こ만 가이드를 봤을 때.
    @Test func sushiExample() throws {
        let storage = CourseStorage()
        let store = ProgressStore(storage: storage)
        let courses = library.courses(in: try #require(library.scene(id: "sushi")))
        DebugCourse.complete(courses[0], store: store)
        // 코스 1이 끝나면 す し こ 상자 1, 기한 코스 2.
        for c in ["す", "し", "こ"] { #expect(store.state.boxes[c] == KanaBox(box: 1, due: 2, seq: store.state.boxes[c]!.seq)) }

        // 코스 2: 복습 3문항(す し こ).
        let b = CourseRun(course: courses[1], store: store)
        var rng = SeededGenerator(seed: 5)
        b.prepare(using: &rng)
        #expect(b.chapters.map(\.kind) == [.review, .newKana, .kanaQuiz, .words])
        #expect(Set(b.progress.reviewKana) == ["す", "し", "こ"])
        // 보고 고르기와 듣고 고르기를 번갈아(소리 파일이 없으면 로마자 보고 고르기).
        let kinds = b.chapters[0].quiz?.items.map(\.kind) ?? []
        #expect(kinds.count == 3 && kinds[0] == .readingChoice && kinds[2] == .readingChoice)
        #expect([.listenKana, .romajiChoice].contains(kinds[1]))
        DebugCourse.advance(b, toChapter: nil, item: 0)
        _ = b.complete()
        for c in ["す", "し", "こ"] { #expect(store.state.boxes[c]?.box == 2 && store.state.boxes[c]?.due == 4) }
        for c in ["い", "か", "た"] { #expect(store.state.boxes[c]?.box == 1 && store.state.boxes[c]?.due == 3) }

        // 코스 3: 복습 없음. こ만 가이드.
        let w = CourseRun(course: courses[2], store: store)
        w.prepare(using: &rng)
        #expect(w.chapters.map(\.kind) == [.trace, .recall])
        while let index = w.currentChapterIndex {
            if w.chapters[index].isScored {
                let item = w.chapters[index].quiz!.currentItem!
                let guided = item.kana == "こ" && !w.progress.guided.contains("こ")
                if guided { w.markGuideUsed("こ") }
                w.answer(chapter: index, correct: !guided, wrongKana: guided ? "こ" : nil)
            } else {
                w.finishItem(chapter: index)
            }
        }
        _ = w.complete()
        for c in ["す", "し", "い", "か", "た"] { #expect(store.state.boxes[c]?.box == 2 && store.state.boxes[c]?.due == 4, "\(c)") }
        #expect(store.state.boxes["こ"]?.box == 1 && store.state.boxes["こ"]?.due == 4 && store.state.boxes["こ"]?.writeMark == true)
        #expect(store.wrongKana(sceneID: "sushi") == ["こ"])

        // 코스 4(돈카츠 간판 읽기): 복습 6자, こ(틀린 글자) 먼저.
        let tonkatsu = library.courses(in: try #require(library.scene(id: "tonkatsu")))
        let next = CourseRun(course: tonkatsu[0], store: store)
        next.prepare(using: &rng)
        #expect(next.progress.reviewKana.first == "こ")
        #expect(Set(next.progress.reviewKana) == ["こ", "す", "し", "い", "か", "た"])
        DebugCourse.advance(next, toChapter: nil, item: 0)
        _ = next.complete()
        // す는 상자 3, 기한 장면 4 첫 코스(코스 10). こ는 상자 2.
        #expect(store.state.boxes["す"]?.box == 3 && store.state.boxes["す"]?.due == 10)
        #expect(store.state.boxes["こ"]?.box == 2 && store.state.boxes["こ"]?.writeMark == true)

        // 코스 6(돈카츠 쓰기) 복습: 쓰기 표시 こ.
        DebugCourse.complete(tonkatsu[1], store: store)
        let write = CourseRun(course: tonkatsu[2], store: store)
        write.prepare(using: &rng)
        #expect(write.progress.reviewKana == ["こ"])
        #expect(write.chapters.first?.kind == .review)
    }

    /// 넘치면 남아 다음 코스 후보가 된다. 상한은 읽기 6, 쓰기 3.
    @Test func limits() {
        var boxes: [String: KanaBox] = [:]
        for (i, c) in ["す", "し", "こ", "い", "か", "た", "と", "ん"].enumerated() { boxes[c] = KanaBox(box: 2, due: 4, seq: i) }
        let picked = BoxRules.pickReading(boxes: boxes, course: 4, limit: 6, isEligible: { _ in true }, learnOrder: library.learnOrder(of:))
        #expect(picked.count == 6)
        #expect(BoxRules.pickReading(boxes: boxes, course: 3, limit: 6, isEligible: { _ in true }, learnOrder: library.learnOrder(of:)).isEmpty)
        let written = BoxRules.pickWriting(boxes: boxes, course: 6, limit: 3, excluding: ["と", "ん"], isWritable: { _ in true },
                                           isDerived: { _ in false }, learnOrder: library.learnOrder(of:))
        #expect(written.count == 3 && !written.contains("と"))
        #expect(CourseBuilder.readingReviewLimit(courseID: "ryokan-b") == 5)
        #expect(CourseBuilder.readingReviewLimit(courseID: "konbini-b") == 4)
        #expect(CourseBuilder.readingReviewLimit(courseID: "sushi-b") == 6)
    }

    /// っ·ッ·ー는 틀려도 상자에 넣지 않는다.
    @Test func marksNotBoxed() {
        var boxes: [String: KanaBox] = [:]
        var seq = 0
        BoxRules.finishReading(course: 10, sceneOrder: 4, reviewed: [], newKana: [], wrong: ["っ", "え"], seq: &seq, boxes: &boxes)
        #expect(boxes.keys.sorted() == ["え"])
    }
}

@Suite("진도 옮기기 (learning-steps.md 10번)")
struct MigrationTests {
    private func legacy(_ sessions: [String], paid: [String] = [], queue: [String: Int] = [:]) -> Data {
        let done = #"{"completed": true, "learnDone": [], "wordsDone": [], "quizWrong": []}"#
        let body = sessions.map { "\"\($0)\": \(done)" }.joined(separator: ", ")
        let queueJSON = queue.map { "\"\($0.key)\": \($0.value)" }.joined(separator: ", ")
        let paidJSON = paid.map { "\"\($0)\"" }.joined(separator: ", ")
        return Data("""
        {"version": 5, "soundOn": true, "sessions": {\(body)}, "reviewQueue": {\(queueJSON)},
         "seenRuleCards": ["hira-dakuten"],
         "rewards": {"coins": 900, "paid": [\(paidJSON)], "owned": [], "equipped": {}}}
        """.utf8)
    }

    /// 장면 1~3을 끝낸 사용자: 쓰기 코스 완료로, 엔 그대로. 최근 장면(소바) = 상자 2, 그 앞(돈카츠) = 상자 3, 기한 = 다음 읽기 코스(10). 스시는 졸업.
    @Test func completedScenes() throws {
        let ids = ["sushi", "tonkatsu", "soba"].flatMap { ["\($0)-a", "\($0)-b", "\($0)-quiz"] }
        let storage = CourseStorage()
        storage.raw = legacy(ids, paid: ids + ["scene/sushi", "scene/tonkatsu", "scene/soba"], queue: ["ね": 3])
        let store = ProgressStore(storage: storage)
        #expect(store.state.version == 6)
        #expect(store.rewards.coins == 900)
        #expect(store.isSceneCompleted(try #require(library.scene(id: "soba"))))
        #expect(store.homeTarget()?.course.id == "station-a")
        #expect(store.rewards.paid.contains("soba-write"))
        #expect(store.state.boxes["そ"]?.box == 2 && store.state.boxes["そ"]?.due == 10)
        #expect(store.state.boxes["と"]?.box == 3 && store.state.boxes["と"]?.due == 10)
        #expect(store.state.boxes["す"] == nil)
        #expect(store.state.boxes["ね"]?.box == 1 && store.state.boxes["ね"]?.wasWrong == true)
        // 다시 읽어도 엔을 다시 주지 않는다.
        let again = ProgressStore(storage: storage)
        #expect(again.rewards.coins == 900)
    }

    /// 1a만 끝낸 사용자: こ는 다음 읽기 코스(1b) 새 글자 챕터 맨 앞에 (3.8). 복습 상한 −2.
    @Test func carriedKana() throws {
        let storage = CourseStorage()
        storage.raw = legacy(["sushi-a"], paid: ["sushi-a"])
        let store = ProgressStore(storage: storage)
        #expect(store.state.carriedKana == ["こ"])
        let run = CourseRun(course: try #require(library.course(id: "sushi-b")), store: store)
        var rng = SeededGenerator(seed: 1)
        run.prepare(using: &rng)
        let newKana = try #require(run.chapters.first { $0.kind == .newKana })
        #expect(newKana.items == [.kana("こ"), .kana("い"), .pair("い", "こ"), .kana("か"), .kana("た")])
        #expect(run.chapters.first { $0.kind == .kanaQuiz }?.quiz?.items.contains { $0.kana == "こ" && $0.kind == .readingChoice } == true)
        DebugCourse.advance(run, toChapter: nil, item: 0)
        _ = run.complete()
        #expect(store.state.carriedKana.isEmpty)
    }

    /// 밀린 카드: 4a를 끝냈지만 ゜ 카드(4b로 옮김)를 안 본 사용자는 ゜ 카드가 4b 자기 자리에 나온다. 4a의 っ 카드를 안 봤으면 다음 읽기 코스 맨 앞.
    @Test func deferredCard() throws {
        let ids = ["sushi", "tonkatsu", "soba"].flatMap { ["\($0)-a", "\($0)-b", "\($0)-quiz"] } + ["station-a"]
        let storage = CourseStorage()
        storage.raw = legacy(ids, paid: ids)
        let store = ProgressStore(storage: storage)
        let course = try #require(library.course(id: "station-b"))
        #expect(store.deferredCard(for: course)?.id == "hira-sokuon")
        let run = CourseRun(course: course, store: store)
        run.prepare()
        let rules = try #require(run.chapters.first { $0.kind == .rules })
        #expect(rules.items.first == .card("hira-sokuon", deferred: true))
        #expect(rules.items.contains(.card("hira-handakuten", deferred: false)))
    }
}
