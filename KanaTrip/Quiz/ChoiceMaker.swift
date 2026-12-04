import Foundation

// 고르기 문항의 보기 만들기 (docs/content/quiz-rules.md 4, 12.3, 12.6, 13.4번, learning-steps.md 3.4·3.5).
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

/// 고르기 문항의 오답 보기를 만든다. 글자 퀴즈·복습·단어 읽기(`CourseBuilder`)와 연습 모드(`PracticeBuilder`)가 같이 쓴다.
/// Q(이번에 묻는 글자)와 L(배운 글자)은 부르는 쪽이 정한다.
struct ChoiceMaker {
    let library: ContentLibrary
    let listen: ListenOptions
    /// 배운 기본 글자. 단어 오답에서 바꿔 넣을 글자는 이 글자에서 고른다.
    let learned: Set<String>
    /// 읽히는 칸(L, quiz-rules.md 12.4): 기본 글자 + 규칙 카드로 읽히는 파생 글자.
    let readable: Set<String>
    /// 글자 오답과 듣기 보기에 쓰는 L: 기본 글자 + 퀴즈에 내는 파생 글자(ぢ づ っ ー 등 `quiz: false`는 뺌).
    let choicePool: Set<String>
    /// 단어 오답 등급의 Q (learning-steps.md 3.5: 이번 묶음 + d).
    let quizKana: Set<String>
    /// 글자 오답 등급의 Q.
    let readingKana: Set<String>
    /// L이 모자랄 때 로마자만 빌리는 글자 (learning-steps.md 3.4 ④⑤, 3.5): 이 장면의 안 배운 글자 → 다음 장면 글자.
    let borrow: [String]

    init(library: ContentLibrary, learned: Set<String>, readable: Set<String>, quiz: Set<String>,
         borrow: [String] = [], listen: ListenOptions = .off) {
        self.library = library
        self.listen = listen
        self.learned = learned
        self.readable = readable
        choicePool = readable.filter(library.isQuizKana)
        quizKana = quiz
        readingKana = quiz
        self.borrow = borrow.filter { !readable.contains($0) && library.kana($0) != nil }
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
        for candidate in (tiers + [borrow]).joined() where result.count < 3 {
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
    /// 보기 수는 min(4, L의 글자 수)라 L이 3자면 오답 2개다(learning-steps.md 3.4, 히라가나 1a). 안 배운 글자는 쓰지 않는다.
    /// - Parameter requireSound: false면 소리 파일과 상관없이 고른다((나) 로마자 보고 글자 고르기의 보기).
    func listenKanaWrongs<R: RandomNumberGenerator>(for char: String, requireSound: Bool = true, using rng: inout R) -> [QuizItem.Wrong] {
        let pool = requireSound ? choicePool.filter(listen.kanaHasSound) : choicePool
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
        // 바꿀 수 있는 칸: 배운 기본 글자 칸. 발음 표기 칸, 한자 칸, 장음 칸은 바꾸지 않는다 (learning-steps.md 3.5).
        let indices = word.units.indices.filter {
            let unit = word.units[$0]
            return library.kana(unit.kana) != nil && readable.contains(unit.kana) && !unit.isKanji && !unit.isLong
        }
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
            } + [borrow.filter { $0 != original }]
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

    /// 칸 빼기 오답 (learning-steps.md 3.5): っ·ッ·ー 칸 하나를 뺀 읽기. 고르면 뺀 칸을 기록한다(상자에는 넣지 않음).
    /// 빼면 정답과 같아지는 경우는 없다. 그런 칸이 없으면 nil.
    func dropWrong(for word: TripWord, marks: Set<String>) -> QuizItem.Wrong? {
        guard let index = word.units.indices.first(where: { marks.contains(word.units[$0].kana) }) else { return nil }
        var units = word.units
        units.remove(at: index)
        let reading = TripWord.spell(units, romaji: units.map(\.romaji))
        guard reading != word.spelledReading else { return nil }
        return QuizItem.Wrong(romaji: reading, changedIndex: index, original: word.units[index].kana, replacement: nil)
    }
}

extension ContentLibrary {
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
