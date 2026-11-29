import Foundation

// 종합 퀴즈의 문항 만들기 (docs/content/quiz-rules.md 1, 3, 4번).
// SwiftUI에 의존하지 않는다. 무작위 자리는 난수를 받아 테스트에서 시드로 재현한다.

/// 듣기 문항을 만들지와 소리 파일이 있는 글자·단어 (quiz-rules.md 13.6, 13.7).
struct ListenOptions {
    /// 앱의 발음 소리 설정. 꺼져 있으면 듣기 문항을 만들지 않는다.
    var enabled: Bool
    /// 글자 소리 파일이 있는지. 가타카나는 같은 소리의 히라가나 파일을 쓴다.
    var kanaHasSound: (String) -> Bool
    /// 단어 소리 파일이 있는지.
    var wordHasSound: (String) -> Bool

    static let off = ListenOptions(enabled: false, kanaHasSound: { _ in false }, wordHasSound: { _ in false })

    /// 번들의 소리 목록(`voice_index.json`)으로 판단한다. 목록에 없으면 기기 내장 음성으로 읽게 되므로 듣기로 내지 않는다.
    static func bundled(enabled: Bool) -> ListenOptions {
        let index = VoiceIndex.bundled
        return ListenOptions(
            enabled: enabled,
            kanaHasSound: { text in
                guard let index, !index.isSilent(text, as: .kana), let name = index.fileName(for: text, as: .kana) else { return false }
                return VoiceIndex.url(of: name) != nil
            },
            wordHasSound: { text in
                guard let name = index?.fileName(for: text, as: .word) else { return false }
                return VoiceIndex.url(of: name) != nil
            }
        )
    }
}

struct QuizBuilder {
    let library: ContentLibrary
    let scene: TripScene
    /// 복습 글자(R). 끝낸 퀴즈를 다시 하면 비운다. 파생 글자(ど)나 요음 칸(シャ)일 수 있다 (12.5).
    let review: [String]
    let listen: ListenOptions

    /// 이 장면까지 배운 기본 글자: 앞 장면들의 새 글자 + 이 장면의 새 글자. 2부 (라)의 바꿔 넣을 글자는 이 글자에서 고른다.
    let learned: Set<String>
    /// 이 장면까지 읽히는 칸(L, quiz-rules.md 12.4): 기본 글자 + 규칙 카드로 읽히는 파생 글자. 2부 단어의 자격과 발음 표기에 쓴다.
    let readable: Set<String>
    /// 1부의 오답과 듣기 보기에 쓰는 L: 기본 글자 + 퀴즈에 내는 파생 글자(ぢ づ っ ー 등 `quiz: false`는 뺌, 12.4).
    let choicePool: Set<String>
    /// 이 장면의 새 글자(N). 단계 순서.
    var newKana: [String] { scene.kana }
    /// 1부에 내는 규칙 글자(D, 12.3). 장면 표의 값에서 R과 겹치는 글자를 빼고 다음 후보로 채운다.
    let ruleKana: [String]
    /// 3부에 내는 파생 글자(W). 획 데이터가 있고, R에 쓸 수 있는 파생 글자가 없을 때만 (12.3).
    let ruleWrite: String?
    /// 이 퀴즈의 글자(Q) = N + R. 2부 (라) 오답의 등급에 쓴다.
    let quizKana: Set<String>
    /// 1부의 Q = N + D + R. 1부 오답과 듣기 오답의 등급에 쓴다.
    let readingKana: Set<String>

    init(library: ContentLibrary, scene: TripScene, review: [String], listen: ListenOptions = .off) {
        self.library = library
        self.scene = scene
        self.review = review
        self.listen = listen
        learned = Self.learned(through: scene, library: library)
        readable = Self.readable(through: scene, library: library)
        choicePool = readable.filter(library.isQuizKana)
        let rule = Self.ruleKana(for: scene, excluding: Set(review), library: library)
        ruleKana = rule
        let reviewWritesDerived = review.contains { library.derivedKana[$0] != nil && library.isWritable($0) }
        ruleWrite = reviewWritesDerived ? nil : rule.first { library.isWritable($0) }
        quizKana = Set(scene.kana + review)
        readingKana = Set(scene.kana + rule + review)
    }

    /// 연습 모드용 (practice-modes.md 1번): 장면이 아니라 진도의 배운 글자와 모드가 정한 Q로 오답을 만든다.
    /// `make(using:)`는 쓰지 않는다. `scene`은 2부 오답의 단어 자리 계산에 쓰이지 않고 자리만 채운다.
    init(library: ContentLibrary, scene: TripScene, learned: Set<String>, readable: Set<String>, quiz: Set<String>,
         listen: ListenOptions = .off) {
        self.library = library
        self.scene = scene
        review = []
        self.listen = listen
        self.learned = learned
        self.readable = readable
        choicePool = readable.filter(library.isQuizKana)
        ruleKana = []
        ruleWrite = nil
        quizKana = quiz
        readingKana = quiz
    }

    static func learned(through scene: TripScene, library: ContentLibrary) -> Set<String> {
        library.kana(before: scene).union(scene.kana)
    }

    static func readable(through scene: TripScene, library: ContentLibrary) -> Set<String> {
        library.readableKana(through: scene)
    }

    /// 단어 문항 수: 장면 1은 이 장면 3개, 그 뒤는 이 장면 2개 + 직전 장면 1개, 장면 5부터 지난 장면 1개 더 (3.1).
    static func thisSceneWordCount(_ scene: TripScene) -> Int { scene.order == 1 ? 3 : 2 }

    // MARK: - 문항 전체

    /// 1부에서 듣기 (바)로 바꾸는 문항 수 (13.3). 2부는 (1)의 마지막 단어 하나를 (사)로 바꾼다.
    static let listenKanaCount = 2

    func make<R: RandomNumberGenerator>(using rng: inout R) -> QuizProgress {
        var nextID = 0
        func newID() -> Int { defer { nextID += 1 }; return nextID }

        // 1부: N과 D를 함께 섞되 첫 문항은 N의 글자. R은 n + d를 기준으로 끼운다 (12.3).
        let first = Self.interleave(Self.shuffleKeepingNewFirst(newKana, extra: ruleKana, using: &rng), review.shuffled(using: &rng))
        var reading = first.map { char in
            QuizItem(id: newID(), kind: .readingChoice, kana: char, word: nil,
                     answer: romaji(char), wrongs: charWrongs(for: char, using: &rng), isReview: review.contains(char))
        }
        // 듣기 (바): 뒤쪽부터 N의 글자 2개. 파생 글자와 복습 글자는 바꾸지 않는다. 소리가 없으면 그 앞 N 글자로 (13.3, 13.6).
        if listen.enabled {
            var converted = 0
            for index in reading.indices.reversed() where converted < Self.listenKanaCount {
                let item = reading[index]
                guard let char = item.kana, newKana.contains(char), !item.isReview, listen.kanaHasSound(char) else { continue }
                let wrongs = listenKanaWrongs(for: char, using: &rng)
                guard wrongs.count == 3 else { continue }
                reading[index] = QuizItem(id: item.id, kind: .listenKana, kana: char, word: nil, answer: char, wrongs: wrongs,
                                          isReview: false, fallback: .init(answer: item.answer, wrongs: item.wrongs))
                converted += 1
            }
        }
        // 듣기 (사): 2부 (1)에서 마지막으로 고른 이 장면 단어. 단어 소리 파일이 없으면 내지 않는다 (13.3, 13.6).
        let thisSceneCount = Self.thisSceneWords(scene, library: library).count
        let words = selectedWords().enumerated().map { offset, word in
            let item = QuizItem(id: newID(), kind: .wordReading, kana: nil, word: word.text,
                                answer: word.spelledReading, wrongs: wordWrongs(for: word, using: &rng), isReview: false)
            guard listen.enabled, offset == thisSceneCount - 1, listen.wordHasSound(word.text) else { return item }
            let wrongs = listenWordWrongs(for: word, using: &rng)
            guard wrongs.count == 3 else { return item }
            return QuizItem(id: item.id, kind: .listenWord, kana: nil, word: word.text, answer: word.text, wrongs: wrongs,
                            isReview: false, fallback: .init(answer: item.answer, wrongs: item.wrongs))
        }
        // 3부: N + W + R. 요음 칸과 획 데이터가 없는 파생 글자는 쓰지 않고, 파생 글자는 1개까지 (12.3, 12.5).
        let third = Self.interleave(Self.shuffleKeepingNewFirst(newKana, extra: ruleWrite.map { [$0] } ?? [], using: &rng),
                                    writableReview().shuffled(using: &rng))
        let writing = third.map { char in
            QuizItem(id: newID(), kind: .recallWrite, kana: char, word: nil,
                     answer: romaji(char), wrongs: [], isReview: review.contains(char))
        }
        return QuizProgress(
            kana: newKana,
            review: review,
            parts: [
                QuizProgress.Part(kind: .readingChoice, items: reading),
                QuizProgress.Part(kind: .wordReading, items: words),
                QuizProgress.Part(kind: .recallWrite, items: writing),
            ].filter { !$0.items.isEmpty }
        )
    }

    /// 3부에 내는 복습 글자: 기본 글자 전부 + 획 데이터가 있는 파생 글자 1개까지 (12.5).
    func writableReview() -> [String] {
        var derivedUsed = false
        return review.filter { char in
            if library.kana(char) != nil { return true }
            guard !derivedUsed, library.isWritable(char) else { return false }
            derivedUsed = true
            return true
        }
    }

    /// N과 extra를 함께 섞되 첫 자리는 N의 글자로 둔다 (12.3).
    static func shuffleKeepingNewFirst<R: RandomNumberGenerator>(_ new: [String], extra: [String], using rng: inout R) -> [String] {
        var all = (new + extra).shuffled(using: &rng)
        if let first = all.first, !new.contains(first), let swap = all.firstIndex(where: new.contains) {
            all.swapAt(0, swap)
        }
        return all
    }

    // MARK: - 규칙 글자 (12.3)

    /// 1부에 내는 규칙 글자 수의 상한.
    static let ruleKanaLimit = 2

    /// 장면 표의 D: 아래 `ruleKanaCandidates`의 앞 2개. 데이터(단어, 카드 자리)에서 정해지므로 다시 하기에서도 같다.
    static func ruleKana(for scene: TripScene, library: ContentLibrary) -> [String] {
        Array(ruleKanaCandidates(for: scene, library: library).prefix(ruleKanaLimit))
    }

    /// 이번 퀴즈의 D: R과 겹치는 글자는 R로 세고, 다음 후보로 채운다 (12.5).
    static func ruleKana(for scene: TripScene, excluding review: Set<String>, library: ContentLibrary) -> [String] {
        Array(ruleKanaCandidates(for: scene, library: library).filter { !review.contains($0) }.prefix(ruleKanaLimit))
    }

    /// D를 고르는 순서 (12.3): 그 문자에서 앞 장면의 D로 낸 적 없는 규칙 글자 가운데
    /// ① 이 장면 단어에 나오는 것 ② 이 장면에서 새로 읽히게 된 것 중 어느 단어에든 나오는 것
    /// ③ 앞 장면 단어에 나오는 것 ④ 이 장면에서 새로 읽히게 된 나머지.
    /// 같은 등급 안에서는 단어의 데이터 순서(장면 → 단계 → 단어), 한 단어 안에서는 왼쪽부터. ④는 글자 코드 순서.
    static func ruleKanaCandidates(for scene: TripScene, library: ContentLibrary) -> [String] {
        let scenes = library.scenes(scene.script)
        var shown: Set<String> = []
        for earlier in scenes where earlier.order < scene.order {
            shown.formUnion(rankedRuleKana(for: earlier, shown: shown, library: library).prefix(ruleKanaLimit))
        }
        return rankedRuleKana(for: scene, shown: shown, library: library)
    }

    private static func rankedRuleKana(for scene: TripScene, shown: Set<String>, library: ContentLibrary) -> [String] {
        let now = library.readableKana(through: scene)
        let before = library.scene(before: scene).map { library.readableKana(through: $0) } ?? []
        let isCandidate = { (c: String) in now.contains(c) && library.isRuleQuizKana(c) && !shown.contains(c) }
        let newly = now.subtracting(before).filter(isCandidate)
        let scenes = library.scenes(scene.script)
        func appearing(in words: [TripWord], where accept: (String) -> Bool) -> [String] {
            words.flatMap { $0.units.map(\.kana) }.filter(accept)
        }
        var result: [String] = []
        func add(_ chars: [String]) {
            for c in chars where !result.contains(c) { result.append(c) }
        }
        add(appearing(in: scene.words, where: isCandidate))
        add(appearing(in: scenes.flatMap(\.words), where: newly.contains))
        add(appearing(in: scenes.filter { $0.order < scene.order }.flatMap(\.words), where: isCandidate))
        add(newly.sorted())
        return result
    }

    /// 1부·3부 순서 (3.2): i번째 복습 글자를 새 글자 `floor(i × n ÷ (r + 1))`개 뒤에 끼운다.
    static func interleave(_ new: [String], _ review: [String]) -> [String] {
        let n = new.count, r = review.count
        var result: [String] = []
        var inserted = 0
        for (index, char) in new.enumerated() {
            result.append(char)
            while inserted < r, (inserted + 1) * n / (r + 1) == index + 1 {
                result.append(review[inserted])
                inserted += 1
            }
        }
        // n이 0이면(없는 경우) 남은 복습 글자를 뒤에 둔다.
        result += review.dropFirst(inserted)
        return result
    }

    // MARK: - 2부 단어 (3.3, 3.4)

    /// 단어 문항에 낼 수 있는 칸 수의 상한 (quiz-rules.md 12.6 E4).
    static let maxWordUnits = 6

    /// 자격 있는 단어: 모든 칸이 L(규칙 글자 포함, 12.6 E1)로 읽히고, 두 칸 이상 여섯 칸 이하(E2, E4),
    /// 칸 로마자를 이으면 읽기와 같다(E3. ー 칸은 앞 모음을 장음 기호로 바꿔 잇는다).
    /// E3의 "띄어쓰기를 지우고 비교"는 넣지 않았다. 넣으면 히라가나 きっぷうりば가 새로 자격을 얻어 지금 퀴즈가 바뀐다.
    static func isEligible(_ word: TripWord, readable: Set<String>) -> Bool {
        (2...maxWordUnits).contains(word.units.count)
            && word.units.allSatisfy { !$0.isKanji && readable.contains($0.kana) }
            && word.spelledReading == word.reading
    }

    /// 2부의 단어. (1) 이 장면 → (2) 직전 장면 → (3) 지난 장면 순서.
    func selectedWords() -> [TripWord] {
        var result = Self.thisSceneWords(scene, library: library)
        if let previous = library.scene(before: scene), let word = previousSceneWord(previous) {
            result.append(word)
        }
        if scene.order >= 5, let word = olderSceneWord() {
            result.append(word)
        }
        return result
    }

    /// (1) 이 장면 단어: 아직 고른 단어에 없는 N의 글자를 많이 담은 단어 → 데이터 순서. 복습 글자와 무관하다.
    static func thisSceneWords(_ scene: TripScene, library: ContentLibrary) -> [TripWord] {
        let readable = readable(through: scene, library: library)
        var candidates = scene.words.filter { isEligible($0, readable: readable) }
        var covered: Set<String> = []
        var picked: [TripWord] = []
        let newKana = Set(scene.kana)
        while picked.count < thisSceneWordCount(scene), !candidates.isEmpty {
            let score = { (word: TripWord) in Set(word.units.map(\.kana)).intersection(newKana).subtracting(covered).count }
            let best = candidates.indices.max { score(candidates[$0]) < score(candidates[$1]) || (score(candidates[$0]) == score(candidates[$1]) && $0 > $1) }!
            let word = candidates.remove(at: best)
            picked.append(word)
            covered.formUnion(word.units.map(\.kana))
        }
        return picked
    }

    private func distinctCount(_ word: TripWord, in set: Set<String>) -> Int {
        Set(word.units.map(\.kana)).intersection(set).count
    }

    /// 자기 장면의 L로는 자격이 없었는데 지금 L로 자격이 생긴 단어인지.
    private func isNewlyReadable(_ word: TripWord, ownScene: TripScene) -> Bool {
        !Self.isEligible(word, readable: Self.readable(through: ownScene, library: library))
    }

    /// 정렬 키를 위에서부터 비교해 가장 앞서는 후보. 키가 모두 같으면 먼저 온 후보.
    private func best(_ candidates: [(word: TripWord, keys: [Int])]) -> TripWord? {
        candidates.enumerated().min { a, b in
            a.element.keys != b.element.keys ? a.element.keys.lexicographicallyPrecedes(b.element.keys) : a.offset < b.offset
        }?.element.word
    }

    /// (2) 직전 장면 단어 1개.
    private func previousSceneWord(_ previous: TripScene) -> TripWord? {
        let usedThere = Set(Self.thisSceneWords(previous, library: library).map(\.text))
        let candidates = previous.words.filter { Self.isEligible($0, readable: readable) }.map { word in
            (word, [
                -distinctCount(word, in: Set(review)),
                -distinctCount(word, in: Set(newKana)),
                isNewlyReadable(word, ownScene: previous) ? 0 : 1,
                usedThere.contains(word.text) ? 1 : 0,
            ])
        }
        return best(candidates)
    }

    /// (3) 지난 장면 단어 1개 (장면 5부터). 후보는 장면 1 ~ k−2.
    private func olderSceneWord() -> TripWord? {
        let older = library.scenes(scene.script).filter { $0.order <= scene.order - 2 }
        var candidates: [(word: TripWord, keys: [Int])] = []
        for other in older {
            let usedThere = Set(Self.thisSceneWords(other, library: library).map(\.text))
            for word in other.words where Self.isEligible(word, readable: readable) {
                candidates.append((word, [
                    -distinctCount(word, in: Set(review)),
                    -distinctCount(word, in: Set(newKana)),
                    isNewlyReadable(word, ownScene: other) ? 0 : 1,
                    other.order == scene.order - 4 ? 0 : 1,
                    usedThere.contains(word.text) ? 1 : 0,
                ]))
            }
        }
        return best(candidates)
    }

    // MARK: - 오답 (4번)

    private func romaji(_ char: String) -> String {
        library.romaji(of: char) ?? char
    }

    /// 헷갈리는 짝 가운데 L에 있는 글자.
    func partners(of char: String) -> Set<String> {
        library.confusablePartners(of: char).intersection(learned)
    }

    /// (가)의 오답 3개 (4.2, 12.3). 같은 등급 안에서는 무작위.
    /// - 기본 글자: 헷갈리는 짝 → 배운 탁음 꼴(と → do) → Q의 다른 글자(N + D + R) → L의 나머지.
    /// - 탁음·반탁음: 탁점 짝(ど → to, ば → ha·pa) → Q → L.
    /// - 요음 칸·외래어 조합 칸: 큰 글자로 푼 읽기(シャ → shiya) → 같은 행의 다른 요음 → Q → L.
    /// 같은 소리로 읽는 보기(お/を)는 함께 두지 않는다. L은 퀴즈에 내는 파생 글자를 포함한다.
    func charWrongs<R: RandomNumberGenerator>(for char: String, using rng: inout R) -> [QuizItem.Wrong] {
        var used: Set<String> = [library.soundKey(char)]
        var result: [QuizItem.Wrong] = []
        if let unpacked = library.unpackedReading(of: char), !used.contains(unpacked) {
            used.insert(unpacked)
            result.append(QuizItem.Wrong(romaji: unpacked, changedIndex: nil, original: nil, replacement: nil))
        }
        let first: [Set<String>] = library.derivedKana[char] != nil
            ? [library.markPartners(of: char).union(library.sameRowSmallForms(of: char))]
            : [library.confusablePartners(of: char), library.markPartners(of: char)]
        let tiers = (first.map { $0.intersection(choicePool) } + [readingKana, choicePool])
            .map { Array($0.subtracting([char])).sorted().shuffled(using: &rng) }
        for candidate in tiers.joined() where result.count < 3 {
            let key = library.soundKey(candidate)
            guard !used.contains(key) else { continue }
            used.insert(key)
            result.append(QuizItem.Wrong(romaji: romaji(candidate), changedIndex: nil, original: nil, replacement: candidate))
        }
        assert(result.count == 3, "오답 후보가 모자람: \(char)")
        return result
    }

    // MARK: - 듣기 오답 (13.4)

    /// (바)의 오답 3개: 소리 짝 → 모양 짝 → Q → L. 같은 등급 안에서는 무작위.
    /// 소리 파일이 없는 글자는 쓰지 않고, 같은 소리로 읽는 글자(お/を)는 한 문항에 함께 두지 않는다.
    /// 모자라면 3개보다 적게 돌려주고, 그 글자는 듣기로 내지 않는다.
    func listenKanaWrongs<R: RandomNumberGenerator>(for char: String, using rng: inout R) -> [QuizItem.Wrong] {
        let pool = choicePool.filter(listen.kanaHasSound)
        let tiers = [library.soundPartners(of: char), library.confusablePartners(of: char), readingKana, pool]
            .map { Array($0.intersection(pool).subtracting([char])).sorted().shuffled(using: &rng) }
        var used: Set<String> = [library.soundKey(char)]
        var result: [QuizItem.Wrong] = []
        for candidate in tiers.joined() where result.count < 3 {
            let key = library.soundKey(candidate)
            guard !used.contains(key) else { continue }
            used.insert(key)
            result.append(QuizItem.Wrong(romaji: candidate, changedIndex: nil, original: nil, replacement: candidate,
                                         reading: romaji(candidate)))
        }
        return result
    }

    /// (사)의 바꿀 칸 순서: 소리 짝이 L에 있는 칸 → 모양 짝이 L에 있는 칸 → Q에 드는 칸 → 나머지. 같은 등급은 왼쪽부터.
    /// 장음 칸, 한자 칸, 작은 っ·ッ 칸은 바꾸지 않는다.
    func listenChangeOrder(for word: TripWord) -> [Int] {
        let indices = word.units.indices.filter { i in
            let unit = word.units[i]
            return !unit.isLong && !unit.isKanji && !unit.isSokuon && choicePool.contains(unit.kana)
        }
        let kana = { (i: Int) in word.units[i].kana }
        let first = indices.filter { !library.soundPartners(of: kana($0)).intersection(choicePool).isEmpty }
        let second = indices.filter { !first.contains($0) && !library.confusablePartners(of: kana($0)).intersection(choicePool).isEmpty }
        let third = indices.filter { !first.contains($0) && !second.contains($0) && readingKana.contains(kana($0)) }
        let rest = indices.filter { !first.contains($0) && !second.contains($0) && !third.contains($0) }
        return first + second + third + rest
    }

    /// (사)의 오답 3개. 칸 하나만 다른 글자로 바꾼 가나 단어이고, 바꾼 칸을 함께 둔다 (13.4).
    /// 바꿔 넣을 글자: 소리 짝 → 모양 짝 → Q → L. 소리가 같은 글자, ん, ん 뒤의 모음·や행은 쓰지 않는다.
    func listenWordWrongs<R: RandomNumberGenerator>(for word: TripWord, using rng: inout R) -> [QuizItem.Wrong] {
        let units = word.units
        let order = listenChangeOrder(for: word)
        guard !order.isEmpty else { return [] }
        var result: [QuizItem.Wrong] = []
        var usedAt: [Int: Set<String>] = [:]
        var slot = 0
        var attempts = 0
        while result.count < 3, attempts < order.count * 3 + 3 {
            let position = order[slot % order.count]
            slot += 1
            attempts += 1
            let original = units[position].kana
            let afterN = position > 0 && Self.moraicN.contains(units[position - 1].kana)
            let tiers = [library.soundPartners(of: original), library.confusablePartners(of: original), readingKana, choicePool]
                .map { Array($0.intersection(choicePool).subtracting([original])).sorted().shuffled(using: &rng) }
            for candidate in tiers.joined() {
                guard !Self.moraicN.contains(candidate),
                      !(afterN && Self.vowelOrGlide.contains(String(candidate.prefix(1)))),
                      library.soundKey(candidate) != library.soundKey(original),
                      !(usedAt[position]?.contains(candidate) ?? false)
                else { continue }
                var texts = units.map(\.kana)
                texts[position] = candidate
                let made = texts.joined()
                guard made != word.text, !result.contains(where: { $0.romaji == made }) else { continue }
                var parts = units.map(\.romaji)
                parts[position] = romaji(candidate)
                usedAt[position, default: []].insert(candidate)
                result.append(QuizItem.Wrong(romaji: made, changedIndex: position, original: original, replacement: candidate,
                                             reading: TripWord.spell(units, romaji: parts)))
                break
            }
        }
        return result
    }

    /// (라)의 바꿀 칸 순서: 헷갈리는 짝이 L에 있는 칸 → Q에 드는 칸 → 나머지. 같은 등급 안에서는 왼쪽부터.
    /// 기본 글자 칸만 바꾼다. 파생 글자 칸(うどん의 ど)의 탁점 짝 오답은 규칙 글자 문항과 함께 넣는다 (quiz-rules.md 12.6).
    func changeOrder(for word: TripWord) -> [Int] {
        let indices = word.units.indices.filter { library.kana(word.units[$0].kana) != nil }
        let first = indices.filter { !partners(of: word.units[$0].kana).isEmpty }
        let second = indices.filter { !first.contains($0) && quizKana.contains(word.units[$0].kana) }
        let rest = indices.filter { !first.contains($0) && !second.contains($0) }
        return first + second + rest
    }

    /// ん·ン은 바꿔 넣지 않고, 그 뒤 칸에는 모음·や행을 넣지 않는다(n'a처럼 읽기가 갈린다).
    private static let moraicN: Set<String> = ["ん", "ン"]
    private static let vowelOrGlide: Set<String> = Set("あいうえおやゆよアイウエオヤユヨ".map(String.init))

    /// (라)의 오답 3개. 칸 하나만 다른 글자로 바꾼 로마자이고, 어느 칸을 바꿨는지 함께 둔다.
    func wordWrongs<R: RandomNumberGenerator>(for word: TripWord, using rng: inout R) -> [QuizItem.Wrong] {
        let units = word.units
        let answer = word.spelledReading
        let order = changeOrder(for: word)
        guard !order.isEmpty else { return [] }
        var result: [QuizItem.Wrong] = []
        var usedAt: [Int: Set<String>] = [:]
        var slot = 0
        var attempts = 0
        while result.count < 3, attempts < order.count * 3 + 3 {
            let position = order[slot % order.count]
            slot += 1
            attempts += 1
            let original = units[position].kana
            let afterN = position > 0 && Self.moraicN.contains(units[position - 1].kana)
            // 바꿔 넣는 글자는 기본 글자만 (R의 파생 글자는 넣지 않는다).
            let tiers = [partners(of: original), quizKana, learned].map {
                Array($0.subtracting([original]).filter { library.kana($0) != nil }).sorted().shuffled(using: &rng)
            }
            for candidate in tiers.joined() {
                guard !Self.moraicN.contains(candidate),
                      !(afterN && Self.vowelOrGlide.contains(candidate)),
                      romaji(candidate) != units[position].romaji,
                      !(usedAt[position]?.contains(candidate) ?? false)
                else { continue }
                var parts = units.map(\.romaji)
                parts[position] = romaji(candidate)
                let made = TripWord.spell(units, romaji: parts)
                guard made != answer, !result.contains(where: { $0.romaji == made }) else { continue }
                usedAt[position, default: []].insert(candidate)
                result.append(QuizItem.Wrong(romaji: made, changedIndex: position, original: original, replacement: candidate))
                break
            }
        }
        return result
    }
}

extension ContentLibrary {
    /// 장면의 종합 퀴즈를 만든다. 복습 글자는 진도에서 고른 값(다시 하기면 빈 배열).
    /// `soundOn`이 false면(앱의 발음 소리 꺼짐) 듣기 문항을 만들지 않는다 (quiz-rules.md 13.6).
    func makeQuiz(for scene: TripScene, review: [String], soundOn: Bool = true) -> QuizProgress {
        var rng = SystemRandomNumberGenerator()
        return QuizBuilder(library: self, scene: scene, review: review, listen: .bundled(enabled: soundOn)).make(using: &rng)
    }

    /// 배우는 순서(1a → 8b, 단계 안 배우기 순서)의 자리. 복습 글자를 고를 때 쓴다.
    /// 파생 글자와 요음 칸은 읽히게 된 단계의 맨 뒤, 같은 단계 안에서는 글자 코드(오십음) 순서다 (12.5).
    func learnOrder(of char: String) -> Int {
        let all = steps.flatMap(\.kana)
        if let index = all.firstIndex(of: char) { return index * 100 }
        guard derivedKana[char] != nil, let script = KanaScript.of(char) else { return .max }
        var end = 0
        for step in steps {
            end += step.kana.count
            guard step.script == script else { continue }
            let newly = readableKana(through: step).subtracting(readableKana(before: step))
            guard newly.contains(char) else { continue }
            let rank = newly.filter { derivedKana[$0] != nil }.sorted().firstIndex(of: char) ?? 0
            return (end - 1) * 100 + 1 + rank
        }
        return .max
    }

    // MARK: - 규칙 글자와 소리 짝 (quiz-rules.md 12.3, 13.4)

    /// 글자(칸)의 로마자. 기본 글자와 파생 글자.
    func romaji(of char: String) -> String? {
        kana(char)?.romaji ?? derivedKana[char]?.romaji
    }

    /// 1부의 문제와 오답 보기로 쓸 수 있는 칸: 기본 글자, 또는 `quiz: false`가 아니고 로마자와 바탕이 있는 파생 글자.
    func isQuizKana(_ char: String) -> Bool {
        if kana(char) != nil { return true }
        guard let entry = derivedKana[char] else { return false }
        return entry.inQuiz && entry.romaji != nil && entry.base != nil
    }

    /// 1부의 규칙 글자(D)로 낼 수 있는 칸: 퀴즈에 내는 파생 글자 (ぢ づ っ ー 등은 빠진다).
    func isRuleQuizKana(_ char: String) -> Bool {
        derivedKana[char] != nil && isQuizKana(char)
    }

    /// 3부에 쓸 수 있는 파생 글자: 탁음·반탁음이고 `write: false`가 아니며 획 데이터가 있다 (12.3).
    func isWritable(_ char: String) -> Bool {
        guard let entry = derivedKana[char] else { return kana(char) != nil }
        return [.dakuten, .handakuten].contains(entry.rule) && entry.write != false && strokeKana(char) != nil
    }

    /// 같은 소리로 읽는 글자를 가리는 열쇠. お/を, オ/ヲ는 같다 (ぢ/づ는 로마자가 같다).
    func soundKey(_ char: String) -> String {
        if char == "を" || char == "ヲ" { return "o" }
        return romaji(of: char) ?? char
    }

    /// 탁점 짝: 파생 글자면 바탕과 같은 바탕의 다른 탁음·반탁음(ば → は, ぱ), 기본 글자면 그 탁음·반탁음(は → ば, ぱ).
    func markPartners(of char: String) -> Set<String> {
        let marks: [ReadingRule] = [.dakuten, .handakuten]
        let base: String
        if let entry = derivedKana[char] {
            guard marks.contains(entry.rule), let b = entry.base else { return [] }
            base = b
        } else {
            base = char
        }
        var result = Set(derivedKana.filter { $0.value.base == base && marks.contains($0.value.rule) && $0.value.inQuiz }.keys)
        if base != char { result.insert(base) }
        result.remove(char)
        return result
    }

    /// 요음 칸·외래어 조합 칸의 같은 행 다른 꼴 (シャ → シュ, ショ).
    func sameRowSmallForms(of char: String) -> Set<String> {
        guard let entry = derivedKana[char], entry.rule == .yoon || entry.rule == .smallVowel, let base = entry.base else { return [] }
        return Set(derivedKana.filter { $0.key != char && $0.value.base == base && $0.value.rule == entry.rule }.keys)
    }

    /// 요음 칸·외래어 조합 칸을 큰 글자 두 칸으로 푼 읽기 (シャ → shiya, チェ → chie). 그 밖의 글자는 nil.
    func unpackedReading(of char: String) -> String? {
        guard let entry = derivedKana[char], entry.rule == .yoon || entry.rule == .smallVowel,
              let base = entry.base, char.hasPrefix(base) else { return nil }
        let small = String(char.dropFirst(base.count))
        guard let big = Self.bigForm(of: small), let a = romaji(of: base), let b = romaji(of: big) else { return nil }
        return a + b
    }

    /// 작은 글자의 큰 꼴 (ゃ → や, ェ → エ).
    static func bigForm(of small: String) -> String? {
        let pairs: [Character: Character] = [
            "ゃ": "や", "ゅ": "ゆ", "ょ": "よ", "ぁ": "あ", "ぃ": "い", "ぅ": "う", "ぇ": "え", "ぉ": "お",
            "ャ": "ヤ", "ュ": "ユ", "ョ": "ヨ", "ァ": "ア", "ィ": "イ", "ゥ": "ウ", "ェ": "エ", "ォ": "オ",
        ]
        guard small.count == 1, let char = small.first, let big = pairs[char] else { return nil }
        return String(big)
    }

    /// 비슷한 소리 짝 (13.4 표의 셋째 줄). 가타카나도 같은 짝이다.
    static let similarSoundPairs: [(String, String)] = [("す", "つ"), ("ち", "つ"), ("ず", "じゅ"), ("ざ", "じゃ"), ("ぞ", "じょ")]

    /// 소리 짝 (13.4): 탁점 유무·반탁점(か–が, ば–ぱ, は–ぱ)과 비슷한 소리(す–つ 등). 배웠는지는 보지 않는다.
    func soundPartners(of char: String) -> Set<String> {
        var result = markPartners(of: char)
        let hira = VoiceIndex.hiraganaForm(of: char) ?? char
        let isKatakana = hira != char
        for (a, b) in Self.similarSoundPairs {
            let other = hira == a ? b : hira == b ? a : nil
            guard let other else { continue }
            result.insert(isKatakana ? Self.katakanaForm(of: other) : other)
        }
        return result
    }

    /// 히라가나를 같은 소리의 가타카나로 (ぁ~ゖ → ァ~ヶ).
    static func katakanaForm(of text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { scalar in
            (0x3041...0x3096).contains(scalar.value) ? Unicode.Scalar(scalar.value + 0x60)! : scalar
        }))
    }
}
