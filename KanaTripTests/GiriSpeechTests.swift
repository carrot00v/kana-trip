import Foundation
import Testing
@testable import KanaTrip

// 기리 대사 찾기와 고르기 (docs/design/giri-companion.md 3번, docs/content/giri-lines.md).

private let library = ContentLibrary.shared

private final class GiriMemoryStorage: ProgressStorage {
    var saved: ProgressState?
    func load() -> ProgressState? { saved }
    func save(_ state: ProgressState) { saved = state }
}

/// 테스트용 조회: 쌍은 い–こ 하나, 로마자 → 글자는 앱 데이터.
private struct StubLookup: GiriLookup {
    func pairLine(_ a: String, _ b: String) -> String? {
        Set([a, b]) == ["い", "こ"] ? "쌍 짚기" : nil
    }
    func kana(forRomaji romaji: String) -> String? { library.kana(forRomaji: romaji) }
}

private func choiceItem(_ kana: String, answer: String, wrong: String, replacement: String?) -> QuizItem {
    QuizItem(id: 1, kind: .readingChoice, kana: kana, word: nil, answer: answer,
             wrongs: [.init(romaji: wrong, changedIndex: nil, original: nil, replacement: replacement)], isReview: false)
}

private func wordItem(_ word: TripWord, index: Int, replacement: String) -> (QuizItem, String) {
    var parts = word.units.map(\.romaji)
    parts[index] = library.kana(replacement)!.romaji
    let made = parts.joined()
    let item = QuizItem(id: 1, kind: .wordReading, kana: nil, word: word.text, answer: word.reading,
                        wrongs: [.init(romaji: made, changedIndex: index, original: word.units[index].kana, replacement: replacement)],
                        isReview: false)
    return (item, made)
}

@Suite("기리 대사 데이터")
struct GiriDataTests {
    /// 단어 설명 61개(60 + まんじゅう), 장면 소개 8개, 쓰기 포인트 46개, 쌍 짚기 19개가 빠짐없이 들어 있다 (giri-lines.md 9.4).
    @Test func everyLineIsInData() {
        let words = library.steps(.hiragana).flatMap(\.words)
        #expect(words.count == 61)
        #expect(words.allSatisfy { !($0.giri ?? "").isEmpty })
        #expect(library.scenes(.hiragana).count == 8)
        #expect(library.scenes(.hiragana).allSatisfy { !($0.giriIntro ?? "").isEmpty })
        let kana = library.steps(.hiragana).flatMap(\.kana)
        #expect(kana.count == 46)
        #expect(kana.allSatisfy { !(library.kana($0)?.tip ?? "").isEmpty })
        var pairs = 0
        for char in kana {
            for partner in library.confusablePartners(of: char) {
                #expect(library.pairLine(char, partner) != nil, "\(char)–\(partner)")
                pairs += 1
            }
        }
        #expect(pairs == 19 * 2)
    }

    /// 쓰기 포인트는 44자 이하: 96pt 기리 옆 4줄 = 11자 × 4 (giri-companion.md 2.3, 2026-11-15에 48자에서 낮춤).
    /// 히라가나와 가타카나(katakana-tips.md 2번) 모두.
    @Test func writingTipsFitFourLinesBesideGiri() {
        let chars = library.steps.flatMap(\.kana)
        #expect(chars.count == 92)
        let over = chars.compactMap { char -> String? in
            guard let tip = library.kana(char)?.tip, tip.count > 44 else { return nil }
            return "\(char) \(tip.count)자"
        }
        #expect(over.isEmpty, "\(over)")
    }

    @Test func lookupFindsDataLines() {
        #expect(library.word(text: "すし")?.giri == "초밥이에요. すしざんまい처럼 가게 이름에 써요")
        #expect(library.scene(id: "sushi")?.giriIntro == "스시집 간판과 메뉴를 읽어요")
        // 쌍은 두 순서 모두 같은 말.
        #expect(library.pairLine("い", "こ") == "い는 세로, こ는 가로로 놓여요")
        #expect(library.pairLine("こ", "い") == library.pairLine("い", "こ"))
        #expect(library.pairLine("い", "か") == nil)
        #expect(library.kana(forRomaji: "shi") == "し")
        #expect(library.kana(forRomaji: "n") == "ん")
    }

    /// 고정 대사(Strings.swift)를 실제 데이터로 채워 상한 안인지 센다 (giri-lines.md 맨 위 표, 12.3).
    /// 히라가나·가타카나 16장면 모두. 장면·단계 이름은 대사용 이름(`speechName`, 12.1)으로 채운다.
    /// 자리별 상한은 모두 지킨다. 한 문장 22자는 C2 1장 헷갈린 글자 말풍선(가안, 2026-12-11)이 넘어
    /// 알려진 문제로 남겨 둔다. 문구를 고치면 이 표시가 실패로 바뀐다.
    @Test func fixedLinesFitLimits() {
        var over: [String] = []
        var longSentences: [String] = []
        func check(_ text: String, _ limit: Int) {
            if text.count > limit { over.append("\(text.count)>\(limit) \(text)") }
            // 문장은 ". "로 나누고 마침표까지 센다.
            let parts = text.components(separatedBy: ". ")
            for (i, part) in parts.enumerated() {
                let n = part.count + (i < parts.count - 1 ? 1 : 0)
                if n > 22 { longSentences.append("문장 \(n) \(part)") }
            }
        }
        #expect(library.scenes.count == 16)
        for scene in library.scenes {
            let name = scene.speechName
            let a = scene.steps[0].speechName, b = scene.steps[1].speechName
            // 지도 한 줄 대사 (home-map.md 2.5, 20자).
            check(L.giriHomeLineFirst(name), 20)
            check(L.giriHomeLineNewScene(name), 20)
            check(L.giriHomeLineStepB(b), 20)
            if let intro = scene.giriIntro { check(intro, 20) }
            check(L.giriReread(a), 28)
            check(L.giriDoneStepA(step: a, next: b), 30)
        }
        // C2 1장 말풍선(가안): 장면 글자 전부(최대 6자)를 헷갈렸을 때도 30자 이하 (scene-done-split.md 4.2).
        // 글자 사이를 띄어 써서 "다음 여행지에서" 꼴은 한 문장이 22자를 넘는다(6자면 26자). 아래 알려진 문제에 잡힌다.
        for scene in library.scenes {
            check(L.giriDoneSceneConfused(scene.kana), 30)
            check(L.giriDoneSceneConfusedPractice(scene.kana), 30)
        }
        for text in [L.giriHomeLineWriting, L.giriHomeLineResume, L.giriComingSoon, L.giriAllDone] { check(text, 20) }
        for text in [L.giriReadAloud, L.giriKanjiWord, L.giriFirstRuby] { check(text, 28) }
        for text in [L.giriAskKana, L.giriAskWord, L.giriAskWrite, L.giriPartWord, L.giriPartWrite,
                     L.giriRetryRead, L.giriRetryWrite, L.giriGuideNoTip, L.giriAskRomaji,
                     L.giriAskListenKana, L.giriAskListenWord, L.giriListenStart, L.giriRetryListen,
                     L.giriListenLongDropped, L.giriAskKanaQuizStart, L.giriAskReviewStart, L.giriDroppedLong] { check(text, 28) }
        for small in ["っ", "ッ"] {
            check(L.giriListenSokuonDropped(small), 28)
            check(L.giriListenSokuonBig(small), 28)
            check(L.giriDroppedSokuon(small), 28)
        }
        for text in [L.giriDoneStepB, L.giriDoneStepReplay, L.giriDoneWritingReplay] {
            check(text, 30)
        }
        // 오답 틀 문구: 문자마다 46자의 모든 짝으로 채워 본다.
        for script in KanaScript.allCases {
            let all = library.steps(script).flatMap(\.kana)
            for c in all {
                for k in all where k != c {
                    let rk = library.kana(k)!.romaji, rc = library.kana(c)!.romaji
                    check(L.giriWrongKana(picked: rk, pickedKana: k, correct: c, correctRomaji: rc), 28)
                }
                check(L.giriWrongWord(kana: c, romaji: library.kana(c)!.romaji), 28)
            }
        }
        // 듣기 오답 (quiz-rules.md 13.8): 들려줄 수 있는 모든 글자(파생 글자 포함)와, 그 글자와 바탕이 이어진 글자를
        // 고른 경우(탁점·반탁점 짝)와 이어지지 않은 아무 글자(그 밖)를 고른 경우.
        let chars = Set(library.steps.flatMap(\.kana)).union(library.derivedKana.keys)
        for c in chars {
            guard let r = library.romaji(of: c) else { continue }
            let base = library.derivedKana[c]?.base
            let related = chars.filter { k in
                k != c && (k == base || library.derivedKana[k]?.base == c || (base != nil && library.derivedKana[k]?.base == base))
            }
            for k in related + ["ノ"] where k != c {
                let item = QuizItem(id: 1, kind: .listenKana, kana: c, word: nil, answer: c,
                                    wrongs: [.init(romaji: k, changedIndex: nil, original: nil, replacement: k)], isReview: false)
                if let line = GiriSpeech.wrongAnswer(item: item, picked: k, word: nil, lookup: library) { check(line, 28) }
                if let sound = GiriSpeech.soundPairLine(heard: c, picked: k, lookup: library) {
                    check("\(L.giriWasKana(c, romaji: r)). \(sound)", 28)
                }
            }
        }
        #expect(over.isEmpty, "\(over)")
        withKnownIssue("C2 1장 헷갈린 글자 말풍선(가안)이 한 문장 22자를 넘음. planner 확정 문구 대기 (scene-done-split.md 12번 1)") {
            #expect(longSentences.isEmpty, "\(longSentences)")
        }
    }
}

@Suite("기리 대사 고르기")
struct GiriSpeechTests {
    @Test func particlesFollowFinalConsonant() {
        #expect(L.giriHomeLineFirst("스시집") == "첫 여행지는 스시집이에요")
        #expect(L.giriDoneStepA(step: "간판", next: "메뉴") == "간판 다 읽었어요. 다음은 메뉴예요")
        #expect(L.rulesTask(rule: "점 두 개") == "점 두 개를 읽는 법을 봐요")
        #expect(L.courseLocked(previous: "간판 읽기") == "간판 읽기를 끝내면 열려요")
        #expect(L.sceneCardOrder(a: "간판", b: "메뉴") == "간판과 메뉴를 읽으며 글자를 익힌 뒤, 마지막에 손으로 써요")
    }

    /// 읽기 전 안내: 다시 읽기 단어 → 발음 표기 첫 단어 → 한자 → 보통 (giri-lines.md 4.2).
    @Test func readingContextOrder() {
        #expect(GiriSpeech.readingContext(isReread: true, previousStep: "간판", isFirstRuby: true, hasKanji: true)
            == .reread(previousStep: "간판"))
        #expect(GiriSpeech.readingContext(isReread: false, previousStep: "간판", isFirstRuby: true, hasKanji: true) == .firstRuby)
        #expect(GiriSpeech.readingContext(isReread: false, previousStep: nil, isFirstRuby: false, hasKanji: true) == .kanji)
        #expect(GiriSpeech.readingContext(isReread: false, previousStep: nil, isFirstRuby: false, hasKanji: false) == .plain)
        #expect(GiriSpeech.beforeReading(.reread(previousStep: "간판")) == "간판에서 본 단어예요. 다시 읽어 봐요")
        #expect(GiriSpeech.afterReading(nil, scene: "스시집", step: "메뉴") == "스시집 메뉴에서 볼 수 있어요")
        #expect(GiriSpeech.afterReading("설명", scene: "스시집", step: "메뉴") == "설명")
    }

    @Test func writingTipFallbacks() {
        #expect(GiriSpeech.writingTip(nil) == L.giriNoTip)
        #expect(GiriSpeech.writingTip("팁") == "팁")
        #expect(GiriSpeech.guideTip(nil) == L.giriGuideNoTip)
    }

    /// 질문: 다시 내는 문항 → 챕터의 첫 문항 → 질문 (giri-companion.md 3.11).
    @Test func questionSelection() {
        #expect(GiriSpeech.question(kind: .readingChoice, chapterStart: nil, isRetry: false) == L.giriAskKana)
        #expect(GiriSpeech.question(kind: .readingChoice, chapterStart: .kanaQuiz, isRetry: false) == L.giriAskKanaQuizStart)
        #expect(GiriSpeech.question(kind: .readingChoice, chapterStart: .review, isRetry: false) == L.giriAskReviewStart)
        #expect(GiriSpeech.question(kind: .wordReading, chapterStart: .words, isRetry: false) == L.giriPartWord)
        #expect(GiriSpeech.question(kind: .recallWrite, chapterStart: .recall, isRetry: false) == L.giriPartWrite)
        #expect(GiriSpeech.question(kind: .wordReading, chapterStart: .words, isRetry: true) == L.giriRetryRead)
        #expect(GiriSpeech.question(kind: .recallWrite, chapterStart: nil, isRetry: true) == L.giriRetryWrite)
    }

    /// QA 오답: 헷갈리는 쌍이면 쌍의 말, 아니면 틀 문구 (giri-lines.md 6.1).
    @Test func choiceWrongLine() {
        let pair = choiceItem("い", answer: "i", wrong: "ko", replacement: "こ")
        #expect(GiriSpeech.wrongAnswer(item: pair, picked: "ko", word: nil, lookup: library) == "い는 세로, こ는 가로로 놓여요")

        let plain = choiceItem("た", answer: "ta", wrong: "ko", replacement: "こ")
        #expect(GiriSpeech.wrongAnswer(item: plain, picked: "ko", word: nil, lookup: library) == "ko는 こ예요. た는 ta로 읽어요")

        // ん과 로마자 n은 받침으로 본다.
        let n = choiceItem("な", answer: "na", wrong: "n", replacement: "ん")
        #expect(GiriSpeech.wrongAnswer(item: n, picked: "n", word: nil, lookup: library) == "n은 ん이에요. な는 na로 읽어요")
        let toN = choiceItem("ん", answer: "n", wrong: "na", replacement: "な")
        #expect(GiriSpeech.wrongAnswer(item: toN, picked: "na", word: nil, lookup: library) == "na는 な예요. ん은 n으로 읽어요")

        // 바꿔 넣은 글자를 저장하기 전의 문항은 로마자로 글자를 찾는다.
        let legacy = choiceItem("い", answer: "i", wrong: "ko", replacement: nil)
        #expect(GiriSpeech.wrongAnswer(item: legacy, picked: "ko", word: nil, lookup: StubLookup()) == "쌍 짚기")
    }

    /// QD 오답: 원래 글자 k와 바꿔 넣은 글자 s가 쌍이면 쌍의 말, 아니면 "이 단어의 {k}는 {k의 로마자}예요".
    @Test func wordWrongLine() throws {
        let ika = try #require(library.word(text: "いか"))
        let (pairItem, pairPick) = wordItem(ika, index: 0, replacement: "こ")
        #expect(GiriSpeech.wrongAnswer(item: pairItem, picked: pairPick, word: ika, lookup: library) == "い는 세로, こ는 가로로 놓여요")

        let (plainItem, plainPick) = wordItem(ika, index: 1, replacement: "た")
        #expect(GiriSpeech.wrongAnswer(item: plainItem, picked: plainPick, word: ika, lookup: library) == "이 단어의 か는 ka예요")

        let tonkatsu = try #require(library.word(text: "とんかつ"))
        let (nItem, nPick) = wordItem(tonkatsu, index: 1, replacement: "つ")
        #expect(GiriSpeech.wrongAnswer(item: nItem, picked: nPick, word: tonkatsu, lookup: library) == "이 단어의 ん은 n이에요")
    }

    /// 앱이 만든 문항의 오답에는 바꿔 넣은 글자가 저장된다(칸 빼기 오답만 비어 있다).
    @Test func builderStoresReplacement() {
        var rng = SeededGenerator(seed: 3)
        for id in ["sushi-a", "sushi-b", "station-a"] {
            let course = library.course(id: id)!
            let progress = CourseBuilder(library: library).build(course, context: CourseContext(), using: &rng)
            for chapter in progress.chapters ?? [] {
                for item in chapter.quiz?.items ?? [] where item.kind != .recallWrite {
                    for wrong in item.wrongs where !(wrong.replacement == nil && BoxRules.notBoxed.contains(wrong.original ?? "")) {
                        #expect(wrong.replacement != nil, "\(id) \(item)")
                        if item.kind == .readingChoice, let s = wrong.replacement {
                            #expect(library.romaji(of: s) == wrong.romaji)
                        }
                    }
                }
            }
        }
    }

    /// 홈의 한 줄 대사 상태: 처음(장면 소개) → 읽기 b → 하던 중 → 쓰기 → 다음 장면(장면 소개).
    @Test func homeTurns() {
        let store = ProgressStore(storage: GiriMemoryStorage())
        let sushi = library.scene(id: "sushi")!
        let courses = library.courses(in: sushi)
        #expect(store.giriHomeTurn() == .sceneIntro(sushi.giriIntro!))
        #expect(GiriSpeech.homeLine(store.giriHomeTurn()) == "스시집 간판과 메뉴를 읽어요")

        DebugCourse.complete(courses[0], store: store)
        #expect(store.giriHomeTurn() == .stepB(scene: "스시집", step: sushi.steps[1].name))

        let run = CourseRun(course: courses[1], store: store)
        run.prepare()
        let index = run.currentChapterIndex!
        if run.chapters[index].isScored { run.answer(chapter: index, correct: true, wrongKana: nil) } else { run.finishItem(chapter: index) }
        #expect(store.giriHomeTurn() == .resume(scene: "스시집", course: L.readingCourseName(sushi.steps[1].name)))

        DebugCourse.complete(courses[1], store: store)
        #expect(store.giriHomeTurn() == .writing(scene: "스시집"))
        #expect(GiriSpeech.homeLine(store.giriHomeTurn()) == "이제 손으로 써 봐요")

        DebugCourse.complete(courses[2], store: store)
        let tonkatsu = library.scene(id: "tonkatsu")!
        #expect(store.giriHomeTurn() == .sceneIntro(tonkatsu.giriIntro!))
    }

    @Test func completionLines() {
        // C2 1장: 헷갈린 글자가 있을 때만 말풍선 (scene-done-split.md 4.2, 가안 문구).
        #expect(GiriSpeech.sceneDoneLine(confused: [], lastOfScript: false) == nil)
        #expect(GiriSpeech.sceneDoneLine(confused: ["し", "こ"], lastOfScript: false) == "し こ는 다음 여행지에서 또 봐요")
        #expect(GiriSpeech.sceneDoneLine(confused: ["よ", "ん"], lastOfScript: true) == "よ ん은 연습에서 또 봐요")
        #expect(GiriSpeech.completion(.stepB) == "두 번 읽었으니 이제 써 볼 차례예요")
        #expect(GiriSpeech.completion(.writingReplay) == "다시 써 보니 손에 익었어요")
    }
}
