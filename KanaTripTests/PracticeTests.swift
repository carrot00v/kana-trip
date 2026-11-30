import Foundation
import Testing
@testable import KanaTrip

// 다 뗀 뒤 연습 모드 (docs/content/practice-modes.md): 문항 구성, 열리는 조건, 대기 목록 처리, 엔 없음.

private let library = ContentLibrary.shared

private final class PracticeStorage: ProgressStorage {
    var saved: ProgressState?
    func load() -> ProgressState? { saved }
    func save(_ state: ProgressState) { saved = state }
}

/// 앞에서부터 `n`개 세션을 끝낸 메모리 진도. 장면 하나는 세션 3개(히라가나 장면 3 = 9, 장면 8 = 24, 가타카나 장면 1 = 27).
private func store(completed n: Int, queue: [String: Int] = [:]) -> ProgressStore {
    let storage = PracticeStorage()
    let store = ProgressStore(storage: storage)
    for session in library.sessions.prefix(n) {
        _ = SessionRun(session: session, store: store).complete()
    }
    guard !queue.isEmpty else { return store }
    var state = store.state
    state.reviewQueue = queue
    storage.saved = state
    return ProgressStore(storage: storage)
}

/// 히라가나 (다) 총정리 실행을, 1부에 대기 목록 밖의 기본 글자가 있는 것이 나올 때까지 새 진도로 다시 만든다.
/// 1부의 무작위 칸은 시드 없이 고르고, 2026-11-30 요음 카드(8b)로 요음 칸 33개가 배운 글자가 되어
/// 드물게(약 1%) 1부가 파생 글자·요음 칸으로만 채워진다. 그런 실행은 이 테스트들이 보려는 것이 아니다.
private func reviewRunWithBasicKana(queue: [String: Int] = [:]) -> (ProgressStore, PracticeRun) {
    for _ in 0..<20 {
        let s = store(completed: 24, queue: queue)
        let run = PracticeRun(mode: .review, script: .hiragana, store: s, listen: .off)
        if run.quiz?.kana.contains(where: { queue[$0] == nil && library.derivedKana[$0] == nil && library.kana($0) != nil }) == true {
            return (s, run)
        }
    }
    fatalError("1부에 기본 글자가 있는 총정리를 만들지 못했다")
}

/// 모든 문항을 맞힌다. `wrongOnce`에 든 글자는 처음 한 번 틀린다.
private func play(_ run: PracticeRun, wrongOnce: Set<String> = []) {
    var missed: Set<Int> = []
    var guard_ = 0
    while let item = run.quiz?.currentItem, guard_ < 200 {
        guard_ += 1
        if let k = item.kana, wrongOnce.contains(k), !missed.contains(item.id), item.kind != .recallWrite {
            missed.insert(item.id)
            run.answerCurrent(correct: false, wrongKana: k)
        } else {
            run.answerCurrent(correct: true, wrongKana: nil)
        }
    }
}

private func builder(_ store: ProgressStore, _ script: KanaScript = .hiragana, listen: ListenOptions = .off) -> PracticeBuilder {
    PracticeBuilder(library: library, input: store.practiceInput(script), listen: listen)
}

@Suite("연습 (가) 헷갈리는 쌍")
struct PracticePairsTests {
    /// 2.1, 5번: 히라가나 장면 3 직후 배운 쌍은 い–こ, し–つ, ね–れ 3개.
    @Test func threePairsAfterScene3() {
        let b = builder(store(completed: 9))
        #expect(b.learnedPairs().map { $0.0 + $0.1 } == ["いこ", "しつ", "ねれ"])
    }

    /// 2.3: 쌍마다 (가) A, (가) B, (나) 3문항. (가)의 오답에는 짝 글자가, (나)의 보기에는 두 글자가 든다.
    @Test func itemsPerPair() throws {
        var rng = SeededGenerator(seed: 5)
        let b = builder(store(completed: 24))
        let quiz = b.makePairs(using: &rng)
        #expect(quiz.parts.count == 1)
        let items = quiz.parts[0].items
        #expect(items.count == 12)
        #expect(quiz.kana.count == 8)
        for (n, pair) in stride(from: 0, to: 8, by: 2).map({ (quiz.kana[$0], quiz.kana[$0 + 1]) }).enumerated() {
            let a = items[n * 3], bItem = items[n * 3 + 1], c = items[n * 3 + 2]
            #expect(a.kind == .readingChoice && a.kana == pair.0)
            #expect(bItem.kind == .readingChoice && bItem.kana == pair.1)
            #expect(a.wrongs.first?.romaji == library.romaji(of: pair.1) && a.wrongs.count == 3)
            #expect(bItem.wrongs.first?.romaji == library.romaji(of: pair.0) && bItem.wrongs.count == 3)
            #expect(c.kind == .romajiChoice && [pair.0, pair.1].contains(c.kana ?? ""))
            #expect(c.answer == c.kana)
            let options = Set([c.answer] + c.wrongs.map(\.romaji))
            #expect(options.count == 4 && options.isSuperset(of: [pair.0, pair.1]))
            // 다른 두 보기는 이번 쌍들의 글자.
            #expect(options.isSubset(of: Set(quiz.kana)))
            for item in [a, bItem] {
                #expect(Set([item.answer] + item.wrongs.map(\.romaji)).count == 4)
            }
        }
        // (나)를 틀리면 고른 글자가 아니라 물은 글자를 기록한다.
        let c = items[2]
        #expect(c.wrongKana(picked: c.wrongs[0].romaji) == c.kana)
    }

    /// 2.2: 대기 목록 글자가 든 쌍 → 장면 틀린 글자 기록 → 오래 연습하지 않은 쌍 순서.
    @Test func pairOrder() {
        var input = store(completed: 24).practiceInput(.hiragana)
        input.reviewQueue = ["ほ": 8]
        input.sceneWrong = [2: ["わ"]]
        let b = PracticeBuilder(library: library, input: input)
        let chosen = b.choosePairs().map { $0.0 + $0.1 }
        #expect(chosen.count == 4)
        #expect(Set(chosen.prefix(2)) == ["はほ", "まほ"])
        #expect(Set(chosen.dropFirst(2)) == ["ねわ", "れわ"])
        // 연습한 쌍은 뒤로 간다.
        var practiced = store(completed: 24).practiceInput(.hiragana)
        let first = PracticeBuilder(library: library, input: practiced).choosePairs().map { $0.0 + $0.1 }
        practiced.pairLastPracticed = Dictionary(uniqueKeysWithValues: first.map { ($0, Date()) })
        let next = PracticeBuilder(library: library, input: practiced).choosePairs().map { $0.0 + $0.1 }
        #expect(Set(first).isDisjoint(with: next))
    }
}

@Suite("연습 (나) 글자 골라 연습")
struct PracticePickTests {
    /// 3.1: 배운 글자가 있는 행만. 장면 3 직후 ゛ 카드로 だ행(ど)·ば행(び)에도 글자가 생긴다.
    @Test func rowsAfterScene3() {
        let b = builder(store(completed: 9))
        let usable = b.rows.filter { !b.learnedKana(in: $0).isEmpty }.map(\.id)
        #expect(usable.contains("da") && usable.contains("ba") && !usable.contains("pa"))
        let da = b.rows.first { $0.id == "da" }!
        #expect(b.learnedKana(in: da) == ["だ", "ど"])
        // ぢ づ는 행에 없다. で는 て를 배우기 전이라 빠진다.
        #expect(!b.rows.flatMap(\.kana).contains("ぢ") && !b.rows.flatMap(\.kana).contains("づ"))
    }

    /// 3.2·3.3: 8자 이하면 전부, 넘으면 대기 목록 글자 먼저. 1부 (가), 2부 쓰기가 글자마다 하나. 탁음도 쓴다.
    @Test func pickComposition() throws {
        var input = store(completed: 24).practiceInput(.hiragana)
        input.reviewQueue = ["ぬ": 8, "ゆ": 7]
        let b = PracticeBuilder(library: library, input: input)
        var rng = SeededGenerator(seed: 2)
        let rows = b.rows.filter { ["a", "na", "ya", "ga"].contains($0.id) }
        let all = rows.flatMap(b.learnedKana(in:))
        #expect(all.count > PracticeBuilder.pickLimit)
        let chosen = b.choosePickKana(rows: rows, using: &rng)
        #expect(chosen.count == 8)
        #expect(chosen.contains("ぬ") && chosen.contains("ゆ"))
        let quiz = b.makePick(kana: chosen, using: &rng)
        #expect(quiz.parts.map(\.kind) == [.readingChoice, .recallWrite])
        #expect(quiz.parts[0].items.compactMap(\.kana).sorted() == chosen.sorted())
        #expect(quiz.parts[1].items.compactMap(\.kana).sorted() == chosen.sorted())
        // 작은 행은 전부.
        let ga = try #require(b.rows.first { $0.id == "ga" })
        let gaKana = b.choosePickKana(rows: [ga], using: &rng)
        #expect(gaKana == b.learnedKana(in: ga))
        let gaQuiz = b.makePick(kana: gaKana, using: &rng)
        #expect(gaQuiz.parts[1].items.count == gaKana.count)
    }
}

@Suite("연습 (다) 총정리")
struct PracticeReviewTests {
    /// 4.2: 1부 10, 2부 4, 3부 6. 대기 목록 글자가 1부에 먼저 들고 복습 표시가 붙는다. 3부 파생 글자는 1자까지.
    @Test func composition() {
        let s = store(completed: 24, queue: ["ぬ": 8, "ど": 8, "け": 5])
        var rng = SeededGenerator(seed: 9)
        let quiz = builder(s).makeReview(using: &rng)
        #expect(quiz.parts.map(\.kind) == [.readingChoice, .wordReading, .recallWrite])
        // 3부는 6자가 상한이다. 1부 10자 가운데 쓸 수 있는 글자(기본 글자 + 파생 글자 1자)가 6자보다 적으면 그만큼만 낸다.
        // 2026-11-30 히라가나 요음 카드(8b)로 요음 칸 33개가 배운 글자가 되어, 이 시드에서는 1부에 쓰기 없는 칸이 늘어 5자다.
        let writableBasic = quiz.kana.count { library.isWritable($0) && library.derivedKana[$0] == nil }
        let writableDerived = quiz.kana.contains { library.isWritable($0) && library.derivedKana[$0] != nil }
        #expect(quiz.parts.map(\.items.count) == [10, 4, min(6, writableBasic + (writableDerived ? 1 : 0))])
        #expect(quiz.parts[2].items.count == 5)
        #expect(Set(quiz.review) == ["ぬ", "ど", "け"])
        let first = quiz.parts[0].items
        #expect(Set(first.filter(\.isReview).compactMap(\.kana)) == ["ぬ", "ど", "け"])
        #expect(!first.contains { $0.kind.isListening })
        let writing = quiz.parts[2].items.compactMap(\.kana)
        #expect(Set(writing).isSubset(of: Set(quiz.kana)))
        #expect(writing.filter { library.derivedKana[$0] != nil }.count <= 1)
        #expect(writing.contains("ぬ") && writing.contains("け"))
        for item in quiz.parts[1].items {
            let word = library.word(text: item.word ?? "")!
            #expect(QuizBuilder.isEligible(word, readable: builder(s).input.readable))
            #expect(item.wrongs.count == 3)
        }
    }

    /// 4.2: 듣기는 1부 뒤쪽 2문항(대기 목록 글자 아님)과 2부 마지막 1문항.
    @Test func listening() {
        let s = store(completed: 24, queue: ["ぬ": 8])
        var rng = SeededGenerator(seed: 3)
        let quiz = builder(s, listen: .bundled(enabled: true)).makeReview(using: &rng)
        let listen = quiz.parts[0].items.filter { $0.kind == .listenKana }
        #expect(listen.count == 2)
        #expect(listen.allSatisfy { !$0.isReview })
        #expect(quiz.parts[1].items.last?.kind == .listenWord || !VoiceIndex.wordSoundAvailable(quiz.parts[1].items.last?.word ?? ""))
    }

    /// 4.3: 통과하면 1부에 낸 대기 글자 가운데 맞힌 것은 빠지고, 틀린 글자는 9로 들어간다. 장면 틀린 글자 기록은 그대로.
    @Test func passUpdatesQueue() {
        let (s, run) = reviewRunWithBasicKana(queue: ["ぬ": 8, "け": 5])
        let before = s.state.wrongKana
        let other = run.quiz!.kana.first { !["ぬ", "け"].contains($0) && library.derivedKana[$0] == nil }!
        play(run, wrongOnce: ["ぬ", other])
        run.complete()
        #expect(s.state.reviewQueue == ["ぬ": PracticeBuilder.reviewSceneOrder, other: PracticeBuilder.reviewSceneOrder])
        #expect(s.state.wrongKana == before)
        #expect(s.practiceReviewProgress(.hiragana) == nil)
    }

    /// 1부를 끝내면 3부 쓰기에 1부에서 틀린 글자가 들어온다(4.2 3부 ②).
    @Test func writingTakesWrongFromFirstPart() throws {
        let (_, run) = reviewRunWithBasicKana()
        let target = try #require(run.quiz!.kana.last { library.kana($0) != nil })
        while run.quiz?.currentPartIndex == 0 {
            let item = run.quiz!.currentItem!
            let wrong = item.kana == target && !run.progress.quizWrong.contains(target)
            run.answerCurrent(correct: !wrong, wrongKana: wrong ? target : nil)
        }
        #expect(run.quiz!.parts[2].items.contains { $0.kana == target })
    }

    /// 9.2: 총정리는 항목마다 저장해 이어 한다. 도중에 나가면 대기 목록을 고치지 않는다.
    @Test func resumeAndLeave() {
        let s = store(completed: 24, queue: ["ぬ": 8])
        let run = PracticeRun(mode: .review, script: .hiragana, store: s, listen: .off)
        run.answerCurrent(correct: true, wrongKana: nil)
        let saved = s.practiceReviewProgress(.hiragana)
        #expect(saved?.quiz == run.quiz)
        let again = PracticeRun(mode: .review, script: .hiragana, store: s, listen: .off)
        #expect(again.quiz == run.quiz)
        #expect(s.state.reviewQueue == ["ぬ": 8])
    }

    /// 4.4: 대기 목록이 비어 있어도 할 수 있다.
    @Test func emptyQueue() {
        var rng = SeededGenerator(seed: 1)
        let quiz = builder(store(completed: 24)).makeReview(using: &rng)
        #expect(quiz.parts[0].items.count == 10 && quiz.review.isEmpty)
    }
}

@Suite("연습 열림과 엔")
struct PracticeRulesTests {
    /// 5번: (가)(나) 히라가나 장면 3, (다) 장면 8. 가타카나 (나)는 가타카나 장면 하나, (가)는 가타카나 장면 3.
    @Test func unlockConditions() {
        let early = store(completed: 8)
        #expect(!early.isPracticeOpen(.hiragana))
        #expect(early.practiceUnlockScene(.hiragana)?.id == "soba")
        let s3 = store(completed: 9)
        #expect(s3.isPracticeOpen(.pairs, .hiragana) && s3.isPracticeOpen(.pick, .hiragana))
        #expect(s3.practiceLock(.review, .hiragana)?.id == "ryokan")
        #expect(!s3.isPracticeOpen(.katakana))
        let s8 = store(completed: 24)
        #expect(s8.isPracticeOpen(.review, .hiragana))
        #expect(!s8.isPracticeOpen(.katakana))
        #expect(s8.practiceUnlockScene(.katakana)?.order == 1)
        let k1 = store(completed: 27)
        #expect(k1.isPracticeOpen(.pick, .katakana) && !k1.isPracticeOpen(.pairs, .katakana))
        #expect(k1.practiceLock(.pairs, .katakana)?.order == 3)
    }

    /// 6번: 세 모드 모두 엔·아이템·세션 완료를 바꾸지 않는다. (가)(나)는 이어 하기를 저장하지 않는다.
    @Test func noYen() {
        let s = store(completed: 24)
        let rewards = s.rewards
        let sessions = s.state.sessions
        for mode in PracticeMode.allCases {
            let kana = mode == .pick ? ["あ", "い", "う"] : []
            let run = PracticeRun(mode: mode, script: .hiragana, store: s, kana: kana, listen: .off)
            if mode != .review { #expect(s.practiceReviewProgress(.hiragana) == nil) }
            play(run)
            run.complete()
            #expect(run.isFinished)
        }
        #expect(s.rewards == rewards)
        #expect(s.state.sessions == sessions)
        #expect(s.state.practice.pairLastPracticed.count == 4)
        #expect(Set(s.state.practice.kanaLastPracticed.keys) == ["あ", "い", "う"])
    }

    /// 지도: 지역 끝 구간마다 연습 칸 하나(곁길 x 0.76, y 168, 점선 없음).
    @Test func mapHasPracticeNodes() throws {
        let map = try #require(MapDefinition.bundled)
        for region in map.regions {
            let nodes = region.sections.flatMap(\.nodes).filter { $0.kind == .review }
            #expect(nodes.map(\.id) == ["\(region.script)-practice"])
            #expect(nodes.first?.x == 0.76 && nodes.first?.y == 168)
            #expect(!region.sections.flatMap(\.paths).contains { $0.to.hasSuffix("-practice") || $0.from.hasSuffix("-practice") })
        }
    }

    /// 예전 진도(연습 필드 없음)도 그대로 읽는다.
    @Test func oldStateDecodes() throws {
        var state = ProgressState()
        state.reviewQueue = ["ぬ": 3]
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as! [String: Any]
        json["practice"] = nil
        let decoded = try JSONDecoder().decode(ProgressState.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.reviewQueue == ["ぬ": 3] && decoded.practice == PracticeState())
    }
}
