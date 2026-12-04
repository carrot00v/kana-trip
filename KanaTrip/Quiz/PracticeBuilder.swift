import Foundation

// 다 뗀 뒤 연습 모드의 문항 만들기 (docs/content/practice-modes.md).
// SwiftUI에 의존하지 않는다. 문항 모양은 코스의 채점 챕터와 같은 `QuizItem`이고, 부(part) 하나가 챕터 하나다. 오답은 `ChoiceMaker`.

/// 연습 모드 세 가지 (practice-modes.md 0번).
enum PracticeMode: String, Codable, CaseIterable, Identifiable {
    /// (가) 닮은 글자.
    case pairs
    /// (나) 글자 골라 연습.
    case pick
    /// (다) 총정리.
    case review

    var id: String { rawValue }
}

/// 글자 골라 연습의 행 하나 (`kana_rows.json`, practice-modes.md 3.1, 9.1).
struct KanaRowGroup: Decodable, Identifiable, Hashable {
    let id: String
    let label: String
    /// basic, voiced, semi.
    let group: String
    let kana: [String]

    private struct File: Decodable {
        let hiragana: [KanaRowGroup]
        let katakana: [KanaRowGroup]
    }

    static let bundled: [KanaScript: [KanaRowGroup]] = {
        guard let url = Bundle.main.url(forResource: "kana_rows", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data)
        else {
            assertionFailure("kana_rows.json을 읽지 못함")
            return [:]
        }
        return [.hiragana: file.hiragana, .katakana: file.katakana]
    }()
}

/// 연습 문항을 만들 때 진도에서 가져오는 값. 모두 한 문자 안의 값이다.
struct PracticeInput {
    var script: KanaScript
    /// 끝낸 단계의 기본 글자.
    var basic: Set<String>
    /// 배운 글자(L): 기본 글자 + 본 규칙 카드로 읽히는 칸 (quiz-rules.md 12.4).
    var readable: Set<String>
    /// 이 문자의 복습 상자 (learning-steps.md 3.7).
    var boxes: [String: KanaBox] = [:]
    /// 지금 시작할 코스 번호. 기한이 지났는지 가린다(문자를 다 뗐으면 코스 수 + 1).
    var courseNow = 25
    /// 장면별 틀린 글자 기록: 장면 번호 → 글자.
    var sceneWrong: [Int: [String]] = [:]
    /// 쌍 키(두 글자를 이은 것) → 마지막 연습 시각.
    var pairLastPracticed: [String: Date] = [:]
    /// 글자 → 마지막 연습 시각 (글자 골라 연습).
    var kanaLastPracticed: [String: Date] = [:]
    /// 본 흐름 단어 읽기 챕터에 나온 단어.
    var shownWords: Set<String> = []
}

struct PracticeBuilder {
    let library: ContentLibrary
    let input: PracticeInput
    var listen: ListenOptions = .off

    /// (가) 한 세션의 쌍 수.
    static let pairCount = 4
    /// (나) 한 세션의 글자 수.
    static let pickLimit = 8
    /// (다) 부마다 문항 수 (4.2).
    static let reviewReadingCount = 10
    static let reviewWordCount = 4
    static let reviewWriteCount = 6
    /// (다) 글자 퀴즈 ④ 본 흐름 d로 나오지 않은 파생 글자의 상한.
    static let reviewUnseenDerivedLimit = 2

    /// 오답 만들기. Q는 모드가 정하고 L은 그 문자의 배운 글자 전체다.
    private func builder(quiz: Set<String>) -> ChoiceMaker {
        ChoiceMaker(library: library, learned: input.basic, readable: input.readable, quiz: quiz, listen: listen)
    }

    private func romaji(_ char: String) -> String { library.romaji(of: char) ?? char }

    // MARK: - 공통 정렬 값

    /// 상자에 있는지 (있으면 0).
    private func queueRank(_ char: String) -> Int { input.boxes[char] == nil ? 1 : 0 }

    /// 장면 틀린 글자 기록에 든 횟수.
    private func wrongCount(_ char: String) -> Int {
        input.sceneWrong.values.reduce(0) { $0 + ($1.contains(char) ? 1 : 0) }
    }

    /// 이 글자가 든 가장 최근 장면 번호(없으면 0).
    private func latestWrongScene(_ char: String) -> Int {
        input.sceneWrong.filter { $0.value.contains(char) }.keys.max() ?? 0
    }

    // MARK: - (가) 닮은 글자 (2번)

    /// 두 글자를 모두 배운 모양 짝. 쌍 표 순서.
    func learnedPairs() -> [(String, String)] {
        library.confusablePairs(input.script).filter { input.basic.contains($0.0) && input.basic.contains($0.1) }
    }

    static func pairKey(_ pair: (String, String)) -> String { pair.0 + pair.1 }

    /// 2.2: 상자 글자 수 → 장면 틀린 글자 기록 글자 수(최근 장면 먼저) → 오래 연습하지 않은 쌍 → 늦게 배운 쌍 → 표 순서.
    func choosePairs() -> [(String, String)] {
        let pairs = learnedPairs()
        func keys(_ p: (String, String), index: Int) -> [Double] {
            let chars = [p.0, p.1]
            let last = input.pairLastPracticed[Self.pairKey(p)]?.timeIntervalSinceReferenceDate ?? -.greatestFiniteMagnitude
            return [
                -Double(chars.count { input.boxes[$0] != nil }),
                -Double(chars.count { wrongCount($0) > 0 }),
                -Double(chars.map(latestWrongScene).max() ?? 0),
                last,
                -Double(chars.map(library.learnOrder(of:)).max() ?? 0),
                Double(index),
            ]
        }
        let ranked = pairs.enumerated().sorted { a, b in
            keys(a.element, index: a.offset).lexicographicallyPrecedes(keys(b.element, index: b.offset))
        }
        return ranked.prefix(Self.pairCount).map(\.element)
    }

    /// 쌍마다 (가) A, (가) B, (나) A 또는 B의 3문항 (2.3). 한 부 안에 이어서 내고, 틀린 문항은 세션 끝에 다시 낸다.
    func makePairs<R: RandomNumberGenerator>(using rng: inout R) -> QuizProgress {
        let pairs = choosePairs()
        let q = Set(pairs.flatMap { [$0.0, $0.1] })
        let b = builder(quiz: q)
        var items: [QuizItem] = []
        func reading(_ char: String, partner: String) -> QuizItem {
            let fixed = QuizItem.Wrong(romaji: romaji(partner), changedIndex: nil, original: nil, replacement: partner)
            let others = b.charWrongs(for: char, using: &rng).filter {
                library.soundKey($0.replacement ?? "") != library.soundKey(partner) && $0.romaji != fixed.romaji
            }
            return QuizItem(id: items.count, kind: .readingChoice, kana: char, word: nil, answer: romaji(char),
                            wrongs: [fixed] + others.prefix(2), isReview: false)
        }
        for pair in pairs {
            items.append(reading(pair.0, partner: pair.1))
            items.append(reading(pair.1, partner: pair.0))
            let asked = Bool.random(using: &rng) ? pair.0 : pair.1
            let partner = asked == pair.0 ? pair.1 : pair.0
            // 보기: A, B + 이번 쌍들의 다른 글자 2 (모자라면 배운 글자에서).
            let used = Set([library.soundKey(asked), library.soundKey(partner)])
            let others = q.subtracting([asked, partner]).sorted().shuffled(using: &rng)
                + input.basic.subtracting(q).sorted().shuffled(using: &rng)
            var picked: [String] = []
            var keys = used
            for c in others where picked.count < 2 && !keys.contains(library.soundKey(c)) {
                keys.insert(library.soundKey(c))
                picked.append(c)
            }
            let wrongs = ([partner] + picked).map {
                QuizItem.Wrong(romaji: $0, changedIndex: nil, original: nil, replacement: $0, reading: romaji($0))
            }
            items.append(QuizItem(id: items.count, kind: .romajiChoice, kana: asked, word: nil, answer: asked,
                                  wrongs: wrongs, isReview: false))
        }
        return QuizProgress(kana: pairs.flatMap { [$0.0, $0.1] }, review: [],
                            parts: [QuizProgress.Part(kind: .readingChoice, items: items)].filter { !$0.items.isEmpty })
    }

    // MARK: - (나) 글자 골라 연습 (3번)

    var rows: [KanaRowGroup] { KanaRowGroup.bundled[input.script] ?? [] }

    /// 행의 배운 글자. 배운 글자가 하나라도 있는 행만 고를 수 있다.
    func learnedKana(in row: KanaRowGroup) -> [String] {
        row.kana.filter { input.readable.contains($0) && library.isQuizKana($0) }
    }

    /// 3.2: 고른 행의 배운 글자가 8자 이하면 전부, 넘으면 상자 → 장면 틀린 글자(최근 장면 먼저) → 오래 연습하지 않은 글자 → 무작위.
    func choosePickKana<R: RandomNumberGenerator>(rows chosen: [KanaRowGroup], using rng: inout R) -> [String] {
        let all = chosen.flatMap(learnedKana(in:))
        guard all.count > Self.pickLimit else { return all }
        let shuffled = all.shuffled(using: &rng)
        func keys(_ c: String) -> [Double] {
            [Double(queueRank(c)),
             wrongCount(c) > 0 ? 0 : 1,
             -Double(latestWrongScene(c)),
             input.kanaLastPracticed[c]?.timeIntervalSinceReferenceDate ?? -.greatestFiniteMagnitude]
        }
        let ranked = shuffled.enumerated().sorted { a, b in
            keys(a.element) != keys(b.element) ? keys(a.element).lexicographicallyPrecedes(keys(b.element)) : a.offset < b.offset
        }
        let picked = Set(ranked.prefix(Self.pickLimit).map(\.element))
        // 행 순서(오십음)로 돌려준다. 문항 순서는 부마다 따로 섞는다.
        return all.filter(picked.contains)
    }

    /// 쓰기에 낼 수 있는 글자: 기본 글자와 획 데이터가 있는 탁음·반탁음.
    func isWritable(_ char: String) -> Bool {
        library.strokeKana(char) != nil && library.isWritable(char)
    }

    /// 글자 퀴즈 (가) 글자마다 하나, 안 보고 쓰기 글자마다 하나 (3.3). 파생 글자 쓰기 한도는 두지 않는다.
    func makePick<R: RandomNumberGenerator>(kana: [String], using rng: inout R) -> QuizProgress {
        let b = builder(quiz: Set(kana))
        var nextID = 0
        let reading = kana.shuffled(using: &rng).map { char -> QuizItem in
            defer { nextID += 1 }
            return QuizItem(id: nextID, kind: .readingChoice, kana: char, word: nil, answer: romaji(char),
                            wrongs: b.charWrongs(for: char, using: &rng), isReview: false)
        }
        let writing = kana.filter(isWritable).shuffled(using: &rng).map { char -> QuizItem in
            defer { nextID += 1 }
            return QuizItem(id: nextID, kind: .recallWrite, kana: char, word: nil, answer: romaji(char), wrongs: [], isReview: false)
        }
        return QuizProgress(kana: kana, review: [], parts: [
            QuizProgress.Part(kind: .readingChoice, items: reading),
            QuizProgress.Part(kind: .recallWrite, items: writing),
        ].filter { !$0.items.isEmpty })
    }

    // MARK: - (다) 총정리 (4번)

    /// 글자 퀴즈 10자 (4.2): ① 기한이 지난 상자 글자(기한이 이른 순) ② 기한 전인 상자 글자 ③ 장면 틀린 글자 기록에 여러 번 든 글자
    /// ④ 본 흐름 d로 한 번도 나오지 않은 파생 글자 최대 2자 ⑤ 배운 글자에서 무작위.
    func chooseReviewKana<R: RandomNumberGenerator>(using rng: inout R) -> [String] {
        let pool = input.readable.filter(library.isQuizKana)
        var result: [String] = []
        func add(_ chars: [String], limit: Int = .max) {
            var added = 0
            for c in chars where result.count < Self.reviewReadingCount && added < limit && pool.contains(c) && !result.contains(c) {
                result.append(c)
                added += 1
            }
        }
        let boxed = input.boxes.sorted { ($0.value.due, library.learnOrder(of: $0.key)) < ($1.value.due, library.learnOrder(of: $1.key)) }
        add(boxed.filter { $0.value.due <= input.courseNow }.map(\.key))
        add(boxed.filter { $0.value.due > input.courseNow }.map(\.key))
        let counts = Dictionary(pool.map { ($0, wrongCount($0)) }, uniquingKeysWith: { a, _ in a })
        add(counts.filter { $0.value >= 2 }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key))
        let course = CourseBuilder(library: library)
        let shownD = Set(library.steps(input.script).compactMap { course.ruleKana(step: $0) })
        add(pool.filter { library.derivedKana[$0] != nil && !shownD.contains($0) }.sorted().shuffled(using: &rng),
            limit: Self.reviewUnseenDerivedLimit)
        add(pool.sorted().shuffled(using: &rng))
        return result
    }

    /// 단어 읽기 4개 (4.2): ① っ·ッ·ー 칸이 장면 틀린 글자 기록에 있으면 그 칸이 든 단어 1개 ② 글자 퀴즈의 상자 글자를 담은 단어
    /// ③ 본 흐름 단어 읽기에 한 번도 나오지 않은 단어 ④ 무작위. 자격은 learning-steps.md 3.5.
    func chooseReviewWords<R: RandomNumberGenerator>(waiting: [String], using rng: inout R) -> [TripWord] {
        let b = builder(quiz: [])
        let course = CourseBuilder(library: library)
        let eligible = library.scenes(input.script).flatMap(\.words)
            .filter { course.isEligible($0, readable: input.readable, isCardWord: false)
                && course.rubyCount($0, readable: input.readable) == 0
                && b.wordWrongs(for: $0, using: &rng).count == 3 }
        var result: [TripWord] = []
        func add(_ words: [TripWord], limit: Int = .max) {
            var added = 0
            for w in words where result.count < Self.reviewWordCount && added < limit && !result.contains(where: { $0.text == w.text }) {
                result.append(w)
                added += 1
            }
        }
        let wrongMarks = Set(input.sceneWrong.values.flatMap { $0 }).intersection(BoxRules.notBoxed)
        add(eligible.filter { !Set($0.units.map(\.kana)).isDisjoint(with: wrongMarks) }, limit: 1)
        let waitingSet = Set(waiting)
        add(eligible.filter { !Set($0.units.map(\.kana)).isDisjoint(with: waitingSet) }
            .sorted { Set($0.units.map(\.kana)).intersection(waitingSet).count > Set($1.units.map(\.kana)).intersection(waitingSet).count })
        add(eligible.filter { !input.shownWords.contains($0.text) }.shuffled(using: &rng))
        add(eligible.shuffled(using: &rng))
        return result
    }

    /// 안 보고 쓰기 6자 (4.2): 글자 퀴즈의 글자 가운데 ① 쓰기 표시 ② 상자 글자 ③ 글자 퀴즈에서 틀린 글자 ④ 무작위.
    /// 파생 글자는 1자까지, 요음 칸은 쓰지 않는다.
    func chooseReviewWriting<R: RandomNumberGenerator>(reading: [String], wrong: Set<String>, using rng: inout R) -> [String] {
        var result: [String] = []
        var derivedUsed = false
        let shuffled = reading.shuffled(using: &rng)
        let groups = [shuffled.filter { input.boxes[$0]?.writeMark == true }, shuffled.filter { input.boxes[$0] != nil },
                      shuffled.filter(wrong.contains), shuffled]
        for group in groups {
            for c in group where result.count < Self.reviewWriteCount && !result.contains(c) && isWritable(c) {
                let derived = library.derivedKana[c] != nil
                if derived && derivedUsed { continue }
                if derived { derivedUsed = true }
                result.append(c)
            }
        }
        return result
    }

    /// 총정리 틀 (4.2): 글자 퀴즈 10 → 단어 읽기 4 → 안 보고 쓰기 6. 글자 퀴즈의 뒤쪽 2문항은 (바), 단어 읽기의 마지막 1문항은 (사)
    /// (소리가 있을 때). `QuizProgress.review`는 글자 퀴즈에 낸 상자 글자다.
    func makeReview<R: RandomNumberGenerator>(using rng: inout R) -> QuizProgress {
        let chosen = chooseReviewKana(using: &rng)
        let waiting = chosen.filter { input.boxes[$0] != nil }
        let b = builder(quiz: Set(chosen))
        var nextID = 0
        func newID() -> Int { defer { nextID += 1 }; return nextID }
        var reading = chosen.shuffled(using: &rng).map { char in
            QuizItem(id: newID(), kind: .readingChoice, kana: char, word: nil, answer: romaji(char),
                     wrongs: b.charWrongs(for: char, using: &rng), isReview: input.boxes[char] != nil)
        }
        // 듣기 2문항: 뒤쪽부터, 상자 글자가 아니고 소리 파일이 있는 글자.
        if listen.enabled {
            var converted = 0
            for index in reading.indices.reversed() where converted < CourseBuilder.listenCount {
                let item = reading[index]
                guard let char = item.kana, !item.isReview, listen.kanaHasSound(char) else { continue }
                let wrongs = b.listenKanaWrongs(for: char, using: &rng)
                guard wrongs.count == 3 else { continue }
                let fallback = b.listenKanaWrongs(for: char, requireSound: false, using: &rng)
                reading[index] = QuizItem(id: item.id, kind: .listenKana, kana: char, word: nil, answer: char, wrongs: wrongs,
                                          isReview: false, fallback: .init(answer: char, wrongs: fallback))
                converted += 1
            }
        }
        let wordList = chooseReviewWords(waiting: waiting, using: &rng)
        let words = wordList.enumerated().map { offset, word -> QuizItem in
            let item = QuizItem(id: newID(), kind: .wordReading, kana: nil, word: word.text, answer: word.spelledReading,
                                wrongs: b.wordWrongs(for: word, using: &rng), isReview: false)
            guard listen.enabled, offset == wordList.count - 1, listen.wordHasSound(word.text) else { return item }
            let wrongs = b.listenWordWrongs(for: word, using: &rng)
            guard wrongs.count == 3 else { return item }
            return QuizItem(id: item.id, kind: .listenWord, kana: nil, word: word.text, answer: word.text, wrongs: wrongs,
                            isReview: false, fallback: .init(answer: item.answer, wrongs: item.wrongs))
        }
        let writing = chooseReviewWriting(reading: chosen, wrong: [], using: &rng).map { char in
            QuizItem(id: newID(), kind: .recallWrite, kana: char, word: nil, answer: romaji(char), wrongs: [],
                     isReview: input.boxes[char] != nil)
        }
        return QuizProgress(kana: chosen, review: waiting, parts: [
            QuizProgress.Part(kind: .readingChoice, items: reading),
            QuizProgress.Part(kind: .wordReading, items: words),
            QuizProgress.Part(kind: .recallWrite, items: writing),
        ].filter { !$0.items.isEmpty })
    }

    /// 글자 퀴즈를 끝낸 뒤 안 보고 쓰기를 다시 고른다: 글자 퀴즈에서 틀린 글자를 ③으로 넣는다. 안 보고 쓰기를 시작하기 전에만 바꾼다.
    func refreshReviewWriting<R: RandomNumberGenerator>(_ quiz: inout QuizProgress, wrong: Set<String>, using rng: inout R) {
        guard let index = quiz.parts.firstIndex(where: { $0.kind == .recallWrite }),
              quiz.parts[index].done.isEmpty, quiz.parts[index].missed.isEmpty else { return }
        var nextID = (quiz.parts.flatMap(\.items).map(\.id).max() ?? 0) + 1
        let items = chooseReviewWriting(reading: quiz.kana, wrong: wrong, using: &rng).map { char -> QuizItem in
            defer { nextID += 1 }
            return QuizItem(id: nextID, kind: .recallWrite, kana: char, word: nil, answer: romaji(char), wrongs: [],
                            isReview: input.boxes[char] != nil)
        }
        guard !items.isEmpty else { return }
        quiz.parts[index] = QuizProgress.Part(kind: .recallWrite, items: items)
    }

    /// 4.3: 통과할 때 상자를 고친다. 낸 상자 글자 가운데 틀리지 않은 것은 졸업, 틀린 글자는 상자 1(가이드면 쓰기 표시).
    static func updateBoxes(_ boxes: inout [String: KanaBox], seq: inout Int, review: [String], wrong: [String], guided: [String],
                            course: Int) {
        let missed = Set(wrong + guided)
        for char in review where !missed.contains(char) {
            boxes[char] = nil
        }
        for char in wrong + guided {
            BoxRules.miss(char, course: course, seq: &seq, boxes: &boxes)
        }
        for char in guided {
            BoxRules.mark(char, seq: &seq, boxes: &boxes)
        }
    }
}

extension ContentLibrary {
    /// 모양 짝 쌍 표 (quiz-rules.md 4.1, katakana-allocation.md 7.1). 파일 순서.
    func confusablePairs(_ script: KanaScript) -> [(String, String)] {
        (script == .hiragana ? Self.pairTable.hiragana : Self.pairTable.katakana).map { ($0[0], $0[1]) }
    }

    private static let pairTable: (hiragana: [[String]], katakana: [[String]]) = {
        struct File: Decodable {
            let hiragana: [[String]]
            let katakana: [[String]]?
        }
        guard let url = Bundle.main.url(forResource: "confusable_pairs", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data)
        else { return ([], []) }
        return (file.hiragana.filter { $0.count == 2 }, (file.katakana ?? []).filter { $0.count == 2 })
    }()
}
