import Foundation
import Testing
@testable import KanaTrip

// 종합 퀴즈의 규칙 글자 문항(quiz-rules.md 12.3, 12.5)과 듣기 문항(13번), 복습 상한 2자(13.5, 15번 선택 4).

private let library = ContentLibrary.shared

private func scene(_ id: String) -> TripScene { library.scene(id: id)! }

private let soundOn = ListenOptions.bundled(enabled: true)

private func quiz(_ id: String, review: [String] = [], listen: ListenOptions = soundOn, seed: UInt64 = 1) -> (QuizBuilder, QuizProgress) {
    var rng = SeededGenerator(seed: seed)
    let b = QuizBuilder(library: library, scene: scene(id), review: review, listen: listen)
    return (b, b.make(using: &rng))
}

private final class ListenMemoryStorage: ProgressStorage {
    var saved: ProgressState?
    func load() -> ProgressState? { saved }
    func save(_ state: ProgressState) { saved = state }
}

@Suite("종합 퀴즈 규칙 글자")
struct QuizRuleKanaTests {
    /// 12.3의 장면별 D 표. 히라가나 장면 8은 まんじゅう를 더해(안 A) じゅ, ぷ다.
    @Test func ruleKanaMatchTables() {
        let hiragana: [String: [String]] = [
            "sushi": [], "tonkatsu": [], "soba": ["ど", "び"], "station": ["ご", "ぴ"],
            "shrine": ["じ", "ば"], "izakaya": ["ぎ", "ず"], "onsen": ["だ", "ぐ"], "ryokan": ["じゅ", "ぷ"],
        ]
        let katakana: [String: [String]] = [
            "cafe": [], "restaurant": [], "drinks": ["ビ", "ド"], "konbini": ["プ", "ジ"],
            "drugstore": ["グ", "シャ"], "hotel": ["チェ", "ベ"], "rentacar": ["ガ", "ボ"], "airport": ["バ", "パ"],
        ]
        for (id, expected) in hiragana.merging(katakana, uniquingKeysWith: { a, _ in a }) {
            #expect(QuizBuilder.ruleKana(for: scene(id), library: library) == expected, "\(id)")
        }
    }

    /// 12.3의 장면별 W 표. 가타카나 장면 6은 D의 첫 글자 チェ가 쓰기 없는 칸이라 ベ.
    /// 히라가나 장면 8도 D의 첫 글자 じゅ(요음 칸)가 쓰기 없는 칸이라 ぷ.
    static let writeTable: [String: String] = [
        "soba": "ど", "station": "ご", "shrine": "じ", "izakaya": "ぎ", "onsen": "だ", "ryokan": "ぷ",
        "drinks": "ビ", "konbini": "プ", "drugstore": "グ", "hotel": "ベ", "rentacar": "ガ", "airport": "バ",
    ]

    /// 1부 = N + D(+ R). 첫 문항은 N의 글자. 3부 = N + W (탁음·반탁음 획 데이터로 쓴다, 12.3).
    @Test func ruleKanaJoinFirstPartOnly() {
        for s in library.scenes {
            for seed in [1, 2, 3] as [UInt64] {
                let (b, q) = quiz(s.id, seed: seed)
                let first = q.parts[0].items
                #expect(first.count == s.kana.count + b.ruleKana.count, "\(s.id)")
                #expect(Set(first.compactMap(\.kana)) == Set(s.kana + b.ruleKana), "\(s.id)")
                #expect(s.kana.contains(first[0].kana ?? ""), "\(s.id) 첫 문항")
                #expect(b.ruleWrite == Self.writeTable[s.id], "\(s.id)")
                #expect(q.parts[2].items.compactMap(\.kana).sorted() == (s.kana + [Self.writeTable[s.id]].compactMap { $0 }).sorted(), "\(s.id)")
                // 쓰기의 파생 글자는 1개 이하, 첫 문항은 N의 글자.
                #expect(q.parts[2].items.filter { library.derivedKana[$0.kana ?? ""] != nil }.count <= 1, "\(s.id)")
                #expect(s.kana.contains(q.parts[2].items[0].kana ?? ""), "\(s.id) 쓰기 첫 문항")
            }
        }
    }

    /// 탁음·반탁음은 획 데이터가 있어 쓸 수 있다. 요음 칸·외래어 조합 칸·っ ッ ー는 쓰지 않는다 (12.3).
    @Test func derivedStrokeDataMakesWritable() throws {
        for char in Self.writeTable.values {
            #expect(library.isWritable(char), "\(char)")
            let kana = try #require(library.strokeKana(char), "\(char)")
            #expect(kana.romaji == library.romaji(of: char), "\(char)")
            // 기본 글자 목록에는 들지 않는다(2부 바꿔 넣기는 기본 글자만).
            #expect(library.kana(char) == nil, "\(char)")
        }
        for char in ["シャ", "チェ", "じゅ", "っ", "ッ", "ー"] {
            #expect(!library.isWritable(char), "\(char)")
        }
    }

    /// 12.3 오답: 파생 글자의 1등급은 탁점 짝, 기본 글자는 모양 짝 뒤에 배운 탁음 꼴, 요음 칸은 큰 글자로 푼 읽기.
    @Test func ruleKanaWrongs() throws {
        var rng = SeededGenerator(seed: 4)
        let soba = QuizBuilder(library: library, scene: scene("soba"), review: [])
        #expect(soba.charWrongs(for: "ど", using: &rng).map(\.romaji).contains("to"))
        #expect(soba.charWrongs(for: "び", using: &rng).map(\.romaji).contains("hi"))
        #expect(soba.charWrongs(for: "と", using: &rng).map(\.romaji).contains("do"))
        let drugstore = QuizBuilder(library: library, scene: scene("drugstore"), review: [])
        let sha = drugstore.charWrongs(for: "シャ", using: &rng)
        #expect(sha.first?.romaji == "shiya")
        #expect(Set(sha.map(\.romaji)).count == 3 && !sha.map(\.romaji).contains("sha"))
        // ぢ づ는 보기로 쓰지 않는다.
        for _ in 0..<20 {
            for wrong in soba.charWrongs(for: "じ", using: &rng) { #expect(!["ぢ", "づ"].contains(wrong.replacement ?? "")) }
        }
    }

    /// 12.5: R과 D가 겹치면 R로 세고 D는 다음 후보로. 파생 글자 R은 W 자리를 쓴다(W는 내지 않는다).
    @Test func reviewOverlapsRuleKana() {
        let (b, q) = quiz("station", review: ["ご"], listen: .off)
        #expect(b.ruleKana == ["ぴ"])
        #expect(b.ruleWrite == nil)
        #expect(q.parts[0].items.count == 5 + 1 + 1)
        #expect(q.parts[0].items.filter(\.isReview).compactMap(\.kana) == ["ご"])
        #expect(q.parts[2].items.filter(\.isReview).compactMap(\.kana) == ["ご"])
        #expect(q.parts[2].items.count == 5 + 1)
        // 파생 글자 R이 둘이면 쓰기에는 앞의 하나만.
        let (_, two) = quiz("onsen", review: ["ど", "ご"], listen: .off)
        #expect(two.parts[2].items.filter(\.isReview).compactMap(\.kana) == ["ど"])
        #expect(two.parts[0].items.filter(\.isReview).compactMap(\.kana).sorted() == ["ご", "ど"])
    }

    /// 틀린 규칙 글자의 복습: 대기 목록에 들어가고, 배우는 순서는 읽히게 된 단계(ど는 3a)의 맨 뒤. っ ッ ー는 넣지 않는다.
    @Test func ruleKanaReviewQueue() {
        var waiting: [String: Int] = [:]
        ReviewQueue.update(&waiting, review: [], wrong: ["ど", "っ", "け"], sceneOrder: 3)
        #expect(waiting == ["ど": 3, "け": 3])
        // ど(3a 끝) < け(3b)
        #expect(ReviewQueue.pick(from: waiting, sceneOrder: 4, learnOrder: library.learnOrder(of:)) == ["ど", "け"])
        // し(1a) < そ(3a) < ど(3a 끝)
        let order = library.learnOrder(of:)
        #expect(order("し") < order("そ") && order("そ") < order("う") && order("う") < order("ど") && order("ど") < order("き"))
        #expect(ReviewQueue.pick(from: ["ど": 3, "し": 3, "そ": 3], sceneOrder: 4, learnOrder: order) == ["し", "そ"])
        // 다음 퀴즈에서 맞히면 빠진다.
        ReviewQueue.update(&waiting, review: ["ど", "け"], wrong: [], sceneOrder: 4)
        #expect(waiting.isEmpty)
    }

    /// 복습 글자 상한 2자 (13.5 추천안, 15번 선택 4).
    @Test func reviewLimitIsTwo() {
        #expect(ReviewQueue.limit == 2)
        let waiting = ["す": 1, "い": 1, "こ": 1, "か": 1]
        #expect(ReviewQueue.pick(from: waiting, sceneOrder: 2, learnOrder: library.learnOrder(of:)) == ["す", "い"])
    }
}

@Suite("종합 퀴즈 듣기 문항")
struct QuizListenTests {
    /// 13.3: 1부의 뒤쪽 N 글자 2개를 (바)로, 2부 (1)의 마지막 단어를 (사)로 바꿔 넣는다. 문항 수는 그대로.
    @Test func listeningReplacesItemsWithoutChangingCounts() throws {
        for s in library.scenes(.hiragana) {
            let (_, on) = quiz(s.id)
            let (_, off) = quiz(s.id, listen: .off)
            #expect(on.parts.map(\.items.count) == off.parts.map(\.items.count), "\(s.id)")
            #expect(on.parts.map(\.kind) == off.parts.map(\.kind), "\(s.id)")
            let first = on.parts[0].items
            let listen = first.filter { $0.kind == .listenKana }
            #expect(listen.count == 2, "\(s.id)")
            // 뒤쪽부터 고른 N의 글자. 그 뒤에는 N의 (가) 문항이 없다.
            let lastListen = try #require(first.lastIndex { $0.kind == .listenKana })
            let firstListen = try #require(first.firstIndex { $0.kind == .listenKana })
            for item in first[firstListen...lastListen] + first[(lastListen + 1)...] where item.kind == .readingChoice {
                #expect(!s.kana.contains(item.kana ?? "") || item.isReview, "\(s.id) \(item.kana ?? "")")
            }
            for item in listen {
                #expect(s.kana.contains(item.kana ?? ""))
                #expect(item.answer == item.kana)
                #expect(item.wrongs.count == 3)
                let keys = ([item.answer] + item.wrongs.map(\.romaji)).map(library.soundKey)
                #expect(Set(keys).count == 4, "\(s.id) 같은 소리 보기")
                #expect(item.fallback?.answer == library.romaji(of: item.kana!))
                #expect(item.fallback?.wrongs.count == 3)
            }
            let words = on.parts[1].items
            let thisScene = QuizBuilder.thisSceneWords(s, library: library)
            let listenWord = words.filter { $0.kind == .listenWord }
            #expect(listenWord.map(\.word) == [thisScene.last?.text], "\(s.id)")
            #expect(words.firstIndex { $0.kind == .listenWord } == thisScene.count - 1)
        }
    }

    /// 히라가나 장면 3의 실제 구성 (12.7: うどん이 듣기 단어).
    @Test func scene3Composition() throws {
        let (_, q) = quiz("soba")
        #expect(q.parts.map(\.items.count) == [8, 3, 7])
        #expect(q.parts[1].items.map(\.word) == ["きつね", "うどん", "とんかつ"])
        #expect(q.parts[1].items.map(\.kind) == [.wordReading, .listenWord, .wordReading])
        let udon = try #require(q.parts[1].items.first { $0.kind == .listenWord })
        // 소리 짝(ど–と)이 L에 있는 칸이 먼저 바뀐다.
        #expect(udon.wrongs[0].romaji == "うとん")
        #expect(udon.wrongs[0].original == "ど")
        #expect(udon.wrongs[0].reading == "uton")
        for wrong in udon.wrongs {
            #expect(wrong.romaji.count == 3 && wrong.romaji != "うどん")
            #expect(udon.wrongKana(picked: wrong.romaji) == wrong.original)
        }
        #expect(udon.fallback?.answer == "udon")
    }

    /// 소리 파일이 없는 글자·단어는 듣기로 내지 않고 보기로도 쓰지 않는다 (13.4, 13.6).
    @Test func noSoundFileMeansNoListening() throws {
        let s = scene("soba")
        let (_, base) = quiz("soba")
        let listened = base.parts[0].items.filter { $0.kind == .listenKana }.compactMap(\.kana)
        let silent = Set(listened + ["ぎ", "ど"])
        let options = ListenOptions(enabled: true, kanaHasSound: { !silent.contains($0) && soundOn.kanaHasSound($0) },
                                    wordHasSound: { $0 != "うどん" })
        let (_, q) = quiz("soba", listen: options)
        let listen = q.parts[0].items.filter { $0.kind == .listenKana }
        #expect(listen.count == 2)
        for item in listen {
            #expect(!silent.contains(item.kana ?? ""))
            #expect(s.kana.contains(item.kana ?? ""))
            #expect(!item.wrongs.contains { silent.contains($0.romaji) })
        }
        #expect(!q.parts[1].items.contains { $0.kind == .listenWord })
        // 번들에 없는 글자(ゔ 등)와 소리 없는 글자(っ)는 소리가 없다. げ·シャ는 2026-11-30부터 파일이 있다.
        #expect(!soundOn.kanaHasSound("ゔ") && soundOn.kanaHasSound("ど") && soundOn.kanaHasSound("ド"))
        #expect(soundOn.kanaHasSound("げ") && soundOn.kanaHasSound("シャ"))
        #expect(!soundOn.kanaHasSound("っ") && !soundOn.kanaHasSound("ッ"))
    }

    /// 발음 소리가 꺼져 있으면 듣기 문항을 만들지 않는다.
    @Test func soundSettingOffMakesNoListening() throws {
        for s in library.scenes {
            let (_, q) = quiz(s.id, listen: .bundled(enabled: false))
            #expect(!q.hasListening, "\(s.id)")
        }
        let storage = ListenMemoryStorage()
        let store = ProgressStore(storage: storage)
        let sessions = library.sessions(in: scene("sushi"))
        _ = SessionRun(session: sessions[0], store: store).complete()
        _ = SessionRun(session: sessions[1], store: store).complete()
        store.soundOn = false
        let off = SessionRun(session: sessions[2], store: store)
        off.prepareQuiz()
        #expect(off.progress.quiz?.hasListening == false)
        #expect(off.progress.quiz?.totalCount == 15)

        var state = try #require(storage.saved)
        state.sessions["sushi-quiz"] = nil
        state.soundOn = true
        let store2 = ProgressStore(storage: { let s = ListenMemoryStorage(); s.saved = state; return s }())
        let on = SessionRun(session: sessions[2], store: store2)
        on.prepareQuiz()
        #expect(on.progress.quiz?.hasListening == true)
        #expect(on.progress.quiz?.totalCount == 15)
    }

    /// 가타카나도 단어 소리가 생겨(2026-11-30, 최종 적용 6) 히라가나와 같이 2부 (1)의 마지막 이 장면 단어가 듣기로 나온다.
    /// 소리를 넣지 못한 단어(missingWords)가 그 자리에 오면 듣기를 내지 않는다.
    @Test func katakanaHasWordListening() throws {
        var listened = 0
        for s in library.scenes(.katakana) {
            let (_, q) = quiz(s.id)
            #expect(q.parts[0].items.filter { $0.kind == .listenKana }.count == 2, "\(s.id)")
            let words = q.parts[1].items
            let thisScene = QuizBuilder.thisSceneWords(s, library: library)
            let listenWord = words.filter { $0.kind == .listenWord }
            let last = try #require(thisScene.last)
            if VoiceIndex.wordSoundAvailable(last.text) {
                #expect(listenWord.map(\.word) == [last.text], "\(s.id)")
                #expect(words.firstIndex { $0.kind == .listenWord } == thisScene.count - 1, "\(s.id)")
                #expect(listenWord.allSatisfy { $0.wrongs.count == 3 }, "\(s.id)")
                listened += listenWord.count
            } else {
                #expect(listenWord.isEmpty, "\(s.id)")
            }
        }
        #expect(listened >= 1)
    }

    /// "지금 들을 수 없어요": 지금 문항과 남은 듣기 문항을 (가)/(라)로 바꾼다. 진행은 그대로, 틀린 것으로 세지 않는다.
    @Test func cannotListenConvertsRemainingItems() throws {
        var (_, q) = quiz("soba")
        let before = q
        // 1부를 듣기 문항 앞까지 맞힌다.
        while let item = q.currentItem, item.kind != .listenKana { q.answerCurrent(correct: true) }
        let current = try #require(q.currentItem)
        q.dropListening()
        #expect(!q.hasListening)
        #expect(q.currentItem?.id == current.id)
        #expect(q.currentItem?.kind == .readingChoice)
        #expect(q.currentItem?.answer == library.romaji(of: current.kana!))
        #expect(q.parts[1].queue == before.parts[1].queue && q.parts[2].queue == before.parts[2].queue)
        #expect(q.parts[0].queue.first == current.id)
        #expect(q.parts[0].missed.isEmpty)
        let word = try #require(q.parts[1].items.first { $0.word == "うどん" })
        #expect(word.kind == .wordReading && word.answer == "udon" && word.wrongs.count == 3)
        // 저장 모양: 바뀐 문항 목록이 그대로 인코딩·디코딩된다.
        let decoded = try JSONDecoder().decode(QuizProgress.self, from: JSONEncoder().encode(q))
        #expect(decoded == q)
    }

    /// 듣기 문항에서 틀리면: (바)는 소리로 낸 글자, (사)는 바꾼 칸의 원래 글자를 기록한다 (13.4).
    @Test func listeningWrongKana() throws {
        let (_, q) = quiz("soba")
        let kanaItem = try #require(q.parts[0].items.first { $0.kind == .listenKana })
        for wrong in kanaItem.wrongs {
            #expect(kanaItem.wrongKana(picked: wrong.romaji) == kanaItem.kana)
        }
    }
}
