import Foundation

// 코스의 챕터 목록과 문항 만들기 (docs/content/learning-steps.md 3번, 11.3).
// SwiftUI와 진도 저장에 의존하지 않는다. 진도에서 필요한 값은 `CourseContext`로 받는다. 무작위 자리는 난수를 받아 시드로 재현한다.

/// 코스를 만들 때 진도에서 가져오는 값.
struct CourseContext {
    /// 이 문자의 복습 상자.
    var boxes: [String: KanaBox] = [:]
    /// 이 코스의 읽기 규칙 챕터 맨 앞에 넣을 밀린 카드 (3.8, 코스당 1장).
    var deferredCard: RuleCard?
    /// 새 글자 챕터 맨 앞에 넣을 옮겨 온 글자 (3.8).
    var carriedKana: [String] = []
    /// 끝낸 코스를 다시 하는지. 복습 챕터, 밀린 카드, 옮겨 온 글자를 넣지 않는다 (3.10).
    var isReplay = false
    var listen: ListenOptions = .off
}

struct CourseBuilder {
    let library: ContentLibrary

    init(library: ContentLibrary = .shared) {
        self.library = library
    }

    // MARK: - 상수 (learning-steps.md 3.7, 3.8)

    /// 읽기 코스 복습 상한. 기본 길이가 길어 줄인 코스는 예외 (4번 표).
    static func readingReviewLimit(courseID: String) -> Int {
        ["ryokan-b": 5, "konbini-b": 4, "hotel-b": 5, "rentacar-b": 5][courseID] ?? 6
    }

    static let writingReviewLimit = 3
    /// 밀린 카드 한 장이 줄이는 복습 문항 수, 옮겨 온 글자 한 자가 줄이는 수.
    static let deferredCardCost = 3
    static let carriedKanaCost = 2
    /// 단어 읽기 최대 수, 듣기 문항 수.
    static let wordLimit = 3
    static let listenCount = 2

    // MARK: - 코스 전체

    func build<R: RandomNumberGenerator>(_ course: TripCourse, context: CourseContext, using rng: inout R) -> CourseProgress {
        guard let scene = library.scene(of: course) else { return CourseProgress() }
        if let step = course.step {
            return buildReading(course, step: step, scene: scene, context: context, using: &rng)
        }
        return buildWriting(course, scene: scene, context: context, using: &rng)
    }

    private func buildReading<R: RandomNumberGenerator>(_ course: TripCourse, step: TripStep, scene: TripScene,
                                                       context: CourseContext, using rng: inout R) -> CourseProgress {
        var progress = CourseProgress()
        var chapters: [CourseChapter] = []
        let carried = context.isReplay ? [] : context.carriedKana.filter { library.homeStep(of: $0).map { $0.globalIndex < step.globalIndex } ?? false }
        let deferred = context.isReplay ? nil : context.deferredCard
        progress.carriedKana = carried
        progress.deferredCards = deferred.map { [$0.id] } ?? []

        // 복습
        if !context.isReplay {
            var limit = Self.readingReviewLimit(courseID: course.id)
            if deferred != nil { limit -= Self.deferredCardCost }
            limit -= Self.carriedKanaCost * carried.count
            let picked = reviewReading(course: course, step: step, boxes: context.boxes, limit: limit)
            if !picked.isEmpty {
                let maker = reviewMaker(step: step, review: picked, listen: context.listen)
                var id = 0
                let items = picked.enumerated().map { offset, char -> QuizItem in
                    defer { id += 1 }
                    // 보고 소리 고르기와 듣고 글자 고르기를 번갈아, 첫 문항은 보고 고르기 (3.7).
                    if offset % 2 == 1 { return listenOrRomajiItem(char, id: id, maker: maker, isReview: true, using: &rng) }
                    return readingItem(char, id: id, maker: maker, isReview: true, using: &rng)
                }
                chapters.append(CourseChapter(kind: .review, quiz: QuizProgress.Part(kind: .readingChoice, items: items)))
                progress.reviewKana = picked
            }
        }

        // 새 글자
        let newItems = newKanaItems(step: step, carried: carried)
        chapters.append(CourseChapter(kind: .newKana, items: newItems))

        // 읽기 규칙
        let rules = ruleItems(step: step, deferred: deferred)
        if !rules.isEmpty { chapters.append(CourseChapter(kind: .rules, items: rules)) }

        // 글자 퀴즈
        let bundle = carried + step.kana
        let words = readingWords(step: step)
        let d = ruleKana(step: step, deferred: deferred, words: words)
        let maker = courseMaker(step: step, scene: scene, quiz: Set(bundle + (d.map { [$0] } ?? [])), listen: context.listen)
        var quizItems: [QuizItem] = []
        let lastSeen = newItems.last { if case .kana = $0 { true } else { false } }.flatMap { item -> String? in
            if case .kana(let c) = item { return c }
            return nil
        }
        for char in Self.shuffledAvoidingFirst(bundle, avoid: lastSeen, using: &rng) {
            quizItems.append(readingItem(char, id: quizItems.count, maker: maker, isReview: false, using: &rng))
        }
        if let d { quizItems.append(readingItem(d, id: quizItems.count, maker: maker, isReview: false, using: &rng)) }
        for char in listenKana(bundle: bundle, step: step) {
            quizItems.append(listenOrRomajiItem(char, id: quizItems.count, maker: maker, isReview: false, using: &rng))
        }
        chapters.append(CourseChapter(kind: .kanaQuiz, quiz: QuizProgress.Part(kind: .readingChoice, items: quizItems)))
        progress.newKana = bundle
        progress.ruleKana = d

        // 단어 읽기
        let marks = dropMarks(step: step)
        let wordItems = words.enumerated().map { offset, word -> QuizItem in
            var wrongs = maker.wordWrongs(for: word, using: &rng)
            if let drop = maker.dropWrong(for: word, marks: marks), !wrongs.contains(where: { $0.romaji == drop.romaji }) {
                // 칸 빼기 오답은 오답 하나를 대신한다 (3.5).
                if wrongs.count >= 3 { wrongs.removeLast() }
                wrongs.append(drop)
            }
            return QuizItem(id: offset, kind: .wordReading, kana: nil, word: word.text, answer: word.spelledReading,
                            wrongs: wrongs, isReview: false)
        }
        if !wordItems.isEmpty {
            chapters.append(CourseChapter(kind: .words, quiz: QuizProgress.Part(kind: .wordReading, items: wordItems)))
        }
        progress.words = words.map(\.text)
        progress.chapters = chapters
        return progress
    }

    private func buildWriting<R: RandomNumberGenerator>(_ course: TripCourse, scene: TripScene, context: CourseContext,
                                                       using rng: inout R) -> CourseProgress {
        var progress = CourseProgress()
        var chapters: [CourseChapter] = []
        var reviewHasDerived = false
        if !context.isReplay {
            let picked = BoxRules.pickWriting(
                boxes: context.boxes, course: course.courseNumber, limit: Self.writingReviewLimit,
                excluding: Set(scene.kana), isWritable: isWritable, isDerived: { library.derivedKana[$0] != nil },
                learnOrder: library.learnOrder(of:))
            if !picked.isEmpty {
                let items = picked.enumerated().map { offset, char in
                    QuizItem(id: offset, kind: .recallWrite, kana: char, word: nil, answer: library.romaji(of: char) ?? char,
                             wrongs: [], isReview: true)
                }
                chapters.append(CourseChapter(kind: .review, quiz: QuizProgress.Part(kind: .recallWrite, items: items)))
                progress.reviewKana = picked
                reviewHasDerived = picked.contains { library.derivedKana[$0] != nil }
            }
        }
        let kana = writingKana(scene: scene, reviewHasDerived: reviewHasDerived)
        chapters.append(CourseChapter(kind: .trace, items: kana.map(CourseItem.trace)))
        let recall = Self.shuffledAvoidingFirst(kana, avoid: kana.last, using: &rng).enumerated().map { offset, char in
            QuizItem(id: offset, kind: .recallWrite, kana: char, word: nil, answer: library.romaji(of: char) ?? char,
                     wrongs: [], isReview: false)
        }
        chapters.append(CourseChapter(kind: .recall, quiz: QuizProgress.Part(kind: .recallWrite, items: recall)))
        progress.newKana = kana
        progress.chapters = chapters
        return progress
    }

    // MARK: - 새 글자와 닮은 글자 (3.1)

    /// 새 글자 챕터: 옮겨 온 글자 → 묶음 글자(배정표 순서). 글자 X 화면 바로 뒤에, X의 헷갈리는 짝 Y가 이미 배운 글자면 짝마다 닮은 글자 화면.
    func newKanaItems(step: TripStep, carried: [String] = []) -> [CourseItem] {
        var learned = library.kana(before: step).subtracting(carried)
        var items: [CourseItem] = []
        let pairs = library.confusablePairs(step.script)
        for char in carried + step.kana {
            items.append(.kana(char))
            for pair in pairs where pair.0 == char || pair.1 == char {
                let partner = pair.0 == char ? pair.1 : pair.0
                if learned.contains(partner) { items.append(.pair(char, partner)) }
            }
            learned.insert(char)
        }
        return items
    }

    // MARK: - 읽기 규칙 (3.2)

    /// 읽기 규칙 챕터: 밀린 카드 → 이 코스의 카드(데이터 순서) → 짝 카드(바탕 글자를 배운 순서).
    func ruleItems(step: TripStep, deferred: RuleCard?) -> [CourseItem] {
        var items: [CourseItem] = []
        if let deferred { items.append(.card(deferred.id, deferred: true)) }
        items += library.ruleCards(in: step).sorted { $0.order < $1.order }.map { .card($0.id, deferred: false) }
        items += pairCards(step: step, deferred: deferred).map { .pairCard($0.base, results: $0.results) }
        return items
    }

    /// 짝 카드: 이 코스 묶음 글자 가운데, 앞 코스(또는 이 코스의 밀린 카드)에서 배운 탁점·반탁점 규칙으로 읽히는 꼴이 있는 글자.
    /// 퀴즈에 내지 않는 꼴(ぢ づ ヂ ヅ)은 넣지 않는다.
    func pairCards(step: TripStep, deferred: RuleCard?) -> [(base: String, results: [String])] {
        var rules = Set(library.ruleCards(step.script)
            .filter { (library.step(of: $0)?.globalIndex ?? .max) < step.globalIndex }.map(\.rule))
        if let deferred { rules.insert(deferred.rule) }
        let derived = library.derivedKana(step.script)
        return step.kana.compactMap { base in
            let results = derived.filter { entry in
                entry.value.base == base && [.dakuten, .handakuten].contains(entry.value.rule)
                    && rules.contains(entry.value.rule) && entry.value.inQuiz
            }.keys.sorted()
            return results.isEmpty ? nil : (base, results)
        }
    }

    // MARK: - 글자 퀴즈 (3.4)

    /// 규칙 글자 d: 이 코스의 카드·짝 카드로 배운 글자가 된 칸 가운데 ① 이 코스 단어 읽기 단어에 나오는 것
    /// ② 카드의 예 → 짝 카드 결과의 데이터 순서 첫 칸. っ·ッ·ー, ぢ·づ, 외래어 작은 글자 단독은 내지 않는다.
    func ruleKana(step: TripStep, deferred: RuleCard? = nil, words: [TripWord]? = nil) -> String? {
        let before = library.readableKana(before: step)
        let after = library.readableKana(through: step)
        let cards = library.ruleCards(in: step).sorted { $0.order < $1.order } + (deferred.map { [$0] } ?? [])
        let rules = Set(cards.map(\.rule))
        let pairResults = pairCards(step: step, deferred: deferred).flatMap(\.results)
        // 이 코스의 카드 규칙으로 읽히게 된 칸, 또는 짝 카드의 결과.
        let newly = after.subtracting(before).filter { char in
            guard let entry = library.derivedKana[char], library.isRuleQuizKana(char), !BoxRules.notBoxed.contains(char) else { return false }
            if entry.rule == .smallVowel && char.count == 1 { return false }
            return rules.contains(entry.rule) || pairResults.contains(char)
        }
        guard !newly.isEmpty else { return nil }
        let words = words ?? readingWords(step: step)
        for word in words {
            for unit in word.units where newly.contains(unit.kana) { return unit.kana }
        }
        let order = cards.flatMap { [$0.pair.to] + $0.examples.map(\.to) } + pairResults
        return order.first(where: newly.contains) ?? newly.sorted().first
    }

    /// 듣고 글자 고르기 2자: 묶음 글자 가운데 ① 짝이 L에 있는 글자 ② 나중에 본 글자 순. 묶음이 2자면 둘 다.
    func listenKana(bundle: [String], step: TripStep) -> [String] {
        let learned = library.kana(through: step)
        let ranked = bundle.enumerated().sorted { a, b in
            let pa = library.confusablePartners(of: a.element).subtracting([a.element]).isDisjoint(with: learned) ? 1 : 0
            let pb = library.confusablePartners(of: b.element).subtracting([b.element]).isDisjoint(with: learned) ? 1 : 0
            return (pa, -a.offset) < (pb, -b.offset)
        }
        return Array(ranked.prefix(Self.listenCount).map(\.element))
    }

    // MARK: - 단어 읽기 (3.5)

    /// 단어 읽기 단어 (최대 3개). 후보: ① 이 자리 단어 ② (읽기 b) 같은 장면 a 자리 단어 가운데 이번 묶음 글자를 담은 것
    /// ③ 앞 장면 단어 가운데 이 코스에서 처음 다 읽히게 된 것. 정렬 키: 0 카드의 예 단어 1 아직 고른 단어에 없는 묶음 글자 수
    /// 2 새로 읽히는 단어 3 발음 표기 칸이 적은 단어 4 데이터 순서.
    func readingWords(step: TripStep) -> [TripWord] {
        // 데이터에 고른 단어가 있으면 그것(문서 3.5 표). 계산 규칙은 표를 손으로 고른 몇 자리와 다르게 나온다(보고).
        if let texts = step.readingWords { return texts.compactMap(library.word(text:)) }
        return computedReadingWords(step: step)
    }

    /// 3.5의 고르기 규칙으로 계산한 단어. 데이터에 단어 목록이 없는 자리에 쓴다.
    func computedReadingWords(step: TripStep) -> [TripWord] {
        guard let scene = library.scene(of: step) else { return [] }
        let readable = library.readableKana(through: step)
        let before = library.readableKana(before: step)
        let bundle = Set(step.kana)
        let cardWords = Set(library.ruleCards(in: step).flatMap { $0.examples.compactMap(\.word) })
        var candidates: [(word: TripWord, newly: Bool)] = step.words.map { ($0, false) }
        if step.index > 0, let first = scene.steps.first {
            candidates += first.words.filter { !Set($0.kanaUnits.map(\.kana)).isDisjoint(with: bundle) }.map { ($0, false) }
        }
        for earlier in library.scenes(step.script) where earlier.order < scene.order {
            for word in earlier.words where word.isReadable(with: readable) && !word.isReadable(with: before) {
                candidates.append((word, true))
            }
        }
        var eligible = candidates.filter { isEligible($0.word, readable: readable, isCardWord: cardWords.contains($0.word.text)) }
        var picked: [TripWord] = []
        var covered: Set<String> = []
        while picked.count < Self.wordLimit, !eligible.isEmpty {
            func keys(_ c: (word: TripWord, newly: Bool)) -> [Int] {
                [cardWords.contains(c.word.text) ? 0 : 1,
                 -Set(c.word.kanaUnits.map(\.kana)).intersection(bundle).subtracting(covered).count,
                 c.newly ? 0 : 1,
                 rubyCount(c.word, readable: readable)]
            }
            let best = eligible.indices.min { a, b in
                let ka = keys(eligible[a]), kb = keys(eligible[b])
                return ka != kb ? ka.lexicographicallyPrecedes(kb) : a < b
            }!
            let word = eligible.remove(at: best).word
            picked.append(word)
            covered.formUnion(word.kanaUnits.map(\.kana))
        }
        return picked
    }

    /// 발음 표기 칸 수: 한자 칸을 뺀 칸 가운데 못 읽는 칸.
    func rubyCount(_ word: TripWord, readable: Set<String>) -> Int {
        word.kanaUnits.count { !readable.contains($0.kana) }
    }

    /// 단어 읽기 자격 (3.5): 2~6칸(카드 예 단어 7칸), 바꿀 수 있는 칸 1칸 이상, 발음 표기 칸 1칸 이하(카드 예 단어 2칸), 띄어 쓴 문구가 아님.
    func isEligible(_ word: TripWord, readable: Set<String>, isCardWord: Bool) -> Bool {
        let units = word.units.count
        guard (2...(isCardWord ? 7 : 6)).contains(units), !word.text.contains(" ") else { return false }
        let changeable = word.units.contains {
            !$0.isKanji && !$0.isLong && library.kana($0.kana) != nil && readable.contains($0.kana)
        }
        return changeable && rubyCount(word, readable: readable) <= (isCardWord ? 2 : 1)
    }

    /// 칸 빼기 오답을 만들 칸: 이 코스의 っ·ッ·ー 카드 (3.5).
    func dropMarks(step: TripStep) -> Set<String> {
        var marks: Set<String> = []
        for card in library.ruleCards(in: step) {
            switch card.rule {
            case .sokuon: marks.formUnion(["っ", "ッ"])
            case .chouon: marks.insert("ー")
            default: break
            }
        }
        return marks
    }

    // MARK: - 쓰기 코스 (3.6)

    /// 쓰기 코스 글자: 장면의 새 글자(배운 순서) + W. 복습 챕터에 파생 글자 쓰기가 있으면 W는 내지 않는다.
    func writingKana(scene: TripScene, reviewHasDerived: Bool = false) -> [String] {
        guard !reviewHasDerived, let w = writeRuleKana(scene: scene) else { return scene.kana }
        return scene.kana + [w]
    }

    /// W: 그 장면 글자 퀴즈에서 낸 d 가운데 쓸 수 있는 첫 글자.
    func writeRuleKana(scene: TripScene) -> String? {
        scene.steps.compactMap { ruleKana(step: $0) }.first(where: isWritable)
    }

    func isWritable(_ char: String) -> Bool {
        library.strokeKana(char) != nil && library.isWritable(char)
    }

    // MARK: - 복습 (3.7)

    func reviewReading(course: TripCourse, step: TripStep, boxes: [String: KanaBox], limit: Int) -> [String] {
        let pool = library.readableKana(before: step)
        return BoxRules.pickReading(boxes: boxes.filter { KanaScript.of($0.key) == step.script }, course: course.courseNumber,
                                    limit: limit, isEligible: { pool.contains($0) && library.isQuizKana($0) },
                                    learnOrder: library.learnOrder(of:))
    }

    // MARK: - 문항

    /// 이 코스의 오답 만들기: L은 이 코스를 끝냈을 때 읽히는 칸, 빌리는 로마자는 이 장면 → 다음 장면 글자.
    func courseMaker(step: TripStep, scene: TripScene, quiz: Set<String>, listen: ListenOptions) -> ChoiceMaker {
        let next = library.scene(after: scene).flatMap { $0.script == scene.script ? $0.kana : nil } ?? []
        return ChoiceMaker(library: library, learned: library.kana(through: step), readable: library.readableKana(through: step),
                           quiz: quiz, borrow: scene.kana + next, listen: listen)
    }

    /// 복습의 오답 만들기: L은 이 코스를 시작할 때 읽히는 칸.
    func reviewMaker(step: TripStep, review: [String], listen: ListenOptions) -> ChoiceMaker {
        let scene = library.scene(of: step)
        let borrow = (scene?.kana ?? []) + (scene.flatMap { library.scene(after: $0) }?.kana ?? [])
        return ChoiceMaker(library: library, learned: library.kana(before: step), readable: library.readableKana(before: step),
                           quiz: Set(review), borrow: borrow, listen: listen)
    }

    func readingItem<R: RandomNumberGenerator>(_ char: String, id: Int, maker: ChoiceMaker, isReview: Bool,
                                               using rng: inout R) -> QuizItem {
        QuizItem(id: id, kind: .readingChoice, kana: char, word: nil, answer: library.romaji(of: char) ?? char,
                 wrongs: maker.charWrongs(for: char, using: &rng), isReview: isReview)
    }

    /// 듣고 글자 고르기. 소리가 꺼져 있거나 그 글자 소리 파일이 없으면 로마자 보고 글자 고르기 (3.4).
    /// 보기 수는 min(4, L의 글자 수).
    func listenOrRomajiItem<R: RandomNumberGenerator>(_ char: String, id: Int, maker: ChoiceMaker, isReview: Bool,
                                                      using rng: inout R) -> QuizItem {
        let romaji = maker.listenKanaWrongs(for: char, requireSound: false, using: &rng)
        let fallback = QuizItem.Fallback(answer: char, wrongs: romaji)
        if maker.listen.enabled, maker.listen.kanaHasSound(char) {
            let wrongs = maker.listenKanaWrongs(for: char, using: &rng)
            if wrongs.count >= min(3, romaji.count), wrongs.count >= 2 {
                return QuizItem(id: id, kind: .listenKana, kana: char, word: nil, answer: char, wrongs: wrongs,
                                isReview: isReview, fallback: fallback)
            }
        }
        return QuizItem(id: id, kind: .romajiChoice, kana: char, word: nil, answer: char, wrongs: romaji, isReview: isReview)
    }

    /// 섞되 첫 자리는 `avoid`가 아니게 (3.4 첫 문항은 마지막에 본 글자가 아니다, 3.6 첫 문항은 마지막에 따라 쓴 글자가 아니다).
    static func shuffledAvoidingFirst<R: RandomNumberGenerator>(_ items: [String], avoid: String?, using rng: inout R) -> [String] {
        var result = items.shuffled(using: &rng)
        if result.count > 1, let avoid, result.first == avoid {
            result.swapAt(0, Int.random(in: 1..<result.count, using: &rng))
        }
        return result
    }
}
