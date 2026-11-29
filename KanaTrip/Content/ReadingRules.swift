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

    /// 확인 문제. 채점하지 않고 틀린 글자로 기록하지 않는다 (12.1).
    struct Check: Decodable, Hashable {
        let prompt: String
        let word: String?
        let answer: String
        let choices: [String]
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
    let check: Check
    /// 규칙 카드 화면의 기리 대사 (giri-lines.md 13번).
    let giri: String?
    /// 단어 읽기에서 이 카드의 규칙이 처음 쓰인 단어의 읽기 전 안내 (giri-lines.md 13번, rule-cards.md 2.6).
    /// 없으면 `L.giriRuleFirst`.
    let giriWord: String?

    /// 세션 진행(`SessionProgress.learnDone`)에 저장하는 키. 글자와 겹치지 않는다 (rule-cards.md 1.1).
    var itemKey: String { RuleCard.itemKeyPrefix + id }
    static let itemKeyPrefix = "rule:"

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
    /// false면 기억으로 쓰기에 내지 않는다.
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
