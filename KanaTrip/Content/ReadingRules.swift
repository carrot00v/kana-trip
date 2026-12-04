import Foundation

// 읽기 규칙 카드와 파생 글자 (docs/content/quiz-rules.md 12, 14번, hiragana-allocation.md 11번).
// SwiftUI에 의존하지 않는다. 데이터는 `rule_cards.json`, `derived_kana.json`.

/// 카드로 배우는 읽기 규칙.
enum ReadingRule: String, Codable, Hashable {
    case dakuten, handakuten, sokuon, chouon, yoon, smallVowel
}

/// 읽기 규칙 카드 한 장.
struct RuleCard: Decodable, Identifiable, Hashable {
    /// 바꿈 패널: 바탕 → 결과 한 쌍 (rule-cards.md 1.3).
    struct Pair: Decodable, Hashable {
        let from: String
        let to: String
        let fromRomaji: String
        /// 결과의 로마자. 작은 っ처럼 소리가 없으면 nil이고 `toLabel`을 쓴다.
        let toRomaji: String?
        /// 결과 로마자에서 규칙이 바꾼 부분 [시작, 길이].
        let emphasis: [Int]?
        let toLabel: String?
    }

    struct Example: Decodable, Hashable {
        let from: String
        let to: String
        let romaji: String
        /// 그 단계 단어의 `text`.
        let word: String?
        let note: String?
    }

    let id: String
    let script: String
    let rule: ReadingRule
    let stepID: String
    let order: Int
    let mark: String
    let name: String
    let line: String
    /// VoiceOver용 규칙 한 줄(k→g를 풀어 쓴 것). 없으면 `line`.
    let lineLabel: String?
    let pair: Pair
    let examples: [Example]
    let footnote: String?
    /// 옛 규칙 카드 화면의 기리 대사 (giri-lines.md 13번). 카드에는 기리를 두지 않고(rule-cards.md 1.6),
    /// 탁점·반탁점 카드의 쓰는 순서 대사는 따라 쓰기의 탁음 글자(W) 말풍선에 쓴다.
    let giri: String?
    /// 단어 읽기에서 이 카드의 규칙이 처음 쓰인 단어의 읽기 전 안내 (giri-lines.md 13번, rule-cards.md 2.6).
    /// 없으면 `L.giriRuleFirst`.
    let giriWord: String?

    /// 머리글의 이름과 기호 (예: "점 두 개 ゛").
    var title: String { "\(name) \(mark)" }
}

/// 파생 글자 하나: 탁음·반탁음, 작은 っ, 요음 칸.
struct DerivedKana: Decodable, Hashable {
    /// 바탕 글자. 작은 っ처럼 바탕이 없으면 nil.
    let base: String?
    let rule: ReadingRule
    let romaji: String?
    /// false면 퀴즈 문제와 오답 보기에 쓰지 않는다(배운 글자로는 센다).
    let quiz: Bool?
    /// false면 안 보고 쓰기에 내지 않는다.
    let write: Bool?

    var inQuiz: Bool { quiz ?? true }
}

/// 배운 글자 계산 (quiz-rules.md 12.4). 기본 글자와 본 규칙으로 읽히는 칸 전부.
enum ReadingRules {
    /// 기본 글자 `basic`과 배운 규칙 `rules`로 읽히는 칸.
    /// 파생 글자는 규칙을 배웠고 바탕이 읽히면 읽힌다. 바탕이 파생 글자인 요음(じゅ)도 같은 조건을 거듭 따른다.
    static func readable(basic: Set<String>, rules: Set<ReadingRule>, derived: [String: DerivedKana]) -> Set<String> {
        var result = basic
        guard !rules.isEmpty else { return result }
        var changed = true
        while changed {
            changed = false
            for (char, entry) in derived where !result.contains(char) && rules.contains(entry.rule) {
                if entry.base.map(result.contains) ?? true {
                    result.insert(char)
                    changed = true
                }
            }
        }
        return result
    }

    struct CardsFile: Decodable {
        let cards: [RuleCard]
    }

    struct DerivedFile: Decodable {
        let hiragana: [String: DerivedKana]
        let katakana: [String: DerivedKana]?
    }

    static func loadCards(from bundle: Bundle = .main) -> [RuleCard] {
        guard let url = bundle.url(forResource: "rule_cards", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(CardsFile.self, from: data)
        else { return [] }
        return file.cards
    }

    /// 히라가나 파생 글자 표.
    static func loadDerived(from bundle: Bundle = .main) -> [String: DerivedKana] {
        loadDerivedTables(from: bundle)[.hiragana] ?? [:]
    }

    /// 문자별 파생 글자 표.
    static func loadDerivedTables(from bundle: Bundle = .main) -> [KanaScript: [String: DerivedKana]] {
        guard let url = bundle.url(forResource: "derived_kana", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(DerivedFile.self, from: data)
        else { return [:] }
        var tables: [KanaScript: [String: DerivedKana]] = [.hiragana: file.hiragana]
        if let katakana = file.katakana { tables[.katakana] = katakana }
        return tables
    }
}

extension ContentLibrary {
    /// R′ 짝 카드의 화면 값 (rule-cards.md 1.8): 바탕 → 결과(둘이면 공백으로 나눈 타일 둘), 고정 틀 규칙 한 줄,
    /// 예 단어 0~1개(그 결과 글자가 든 장면 단어).
    func pairCard(base: String, results: [String], step: TripStep) -> RuleCard? {
        let cards = ruleCards(step.script)
        let parts: [(card: RuleCard, result: String, romaji: String)] = results.compactMap { result in
            guard let entry = derivedKana[result], let card = cards.first(where: { $0.rule == entry.rule }) else { return nil }
            return (card, result, entry.romaji ?? "")
        }
        guard let first = parts.first else { return nil }
        let name = parts.map(\.card.name).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: " · ")
        let mark = parts.map(\.card.mark).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined()
        let line = L.pairCardLine(base: base, parts: parts.map { ($0.card.mark, $0.result, $0.romaji) })
        let word = scene(of: step)?.words.first { word in word.kanaUnits.contains { results.contains($0.kana) } }
        let pair = RuleCard.Pair(from: base, to: results.joined(separator: " "), fromRomaji: romaji(of: base) ?? "",
                                 toRomaji: parts.map(\.romaji).joined(separator: " "), emphasis: [0, 1], toLabel: nil)
        let examples = word.map { [RuleCard.Example(from: base, to: first.result, romaji: first.romaji, word: $0.text, note: nil)] } ?? []
        return RuleCard(id: "pair:\(base)", script: step.script.rawValue, rule: first.card.rule, stepID: step.id, order: 99,
                        mark: mark, name: name, line: line, lineLabel: nil, pair: pair, examples: examples, footnote: nil,
                        giri: nil, giriWord: nil)
    }
}
