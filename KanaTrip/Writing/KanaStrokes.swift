import CoreGraphics
import Foundation

/// 가나 한 글자와 그 획. 획 좌표는 KanjiVG의 109x109 좌표계이고, 점 순서가 쓰는 방향이다.
struct Kana: Identifiable {
    let char: String
    let romaji: String
    let strokes: [[CGPoint]]
    /// 이 글자를 쓸 때의 주요 포인트. 없는 글자도 있다.
    let tip: String?

    var id: String { char }
}

enum KanaStrokeStore {
    /// 획 좌표계의 한 변 길이.
    static let viewBox: CGFloat = 109

    static func loadHiragana() -> [Kana] {
        load(resource: "hiragana_strokes", tips: "hiragana_tips")
    }

    /// 가타카나 기본 46자(ア~ン, ヲ 포함). 쓰기 포인트는 `katakana_tips.json` (docs/content/katakana-tips.md 2번).
    static func loadKatakana() -> [Kana] {
        load(resource: "katakana_strokes", tips: "katakana_tips")
    }

    /// 글자 → 닮은 글자들 (`StrokeJudge.rivals`). 같은 문자 안에서 앱이 켜진 뒤 한 번 계산한다.
    private static let rivalTable: [String: [Kana]] = {
        var table: [String: [Kana]] = [:]
        for group in [loadHiragana() + loadHiraganaVoiced(), loadKatakana() + loadKatakanaVoiced()] {
            let candidates = group.map(\.strokes)
            for kana in group {
                let found = StrokeJudge.rivals(of: kana.strokes, among: candidates, tolerance: JudgeTolerance())
                if !found.isEmpty { table[kana.char] = group.filter { found.contains($0.strokes) } }
            }
        }
        return table
    }()

    /// 이 글자를 쓸 때 가려야 할 닮은 글자들의 기준 획. 대부분 비어 있다(지금 데이터: コ↔ユ, ソ↔リ 등).
    static func rivals(of kana: Kana) -> [[[CGPoint]]] {
        (rivalTable[kana.char] ?? []).map(\.strokes)
    }

    /// `rivals(of:)`의 `index`번째 닮은 글자. `WritingAttempt.lookedLike`를 글자로 바꿀 때 쓴다.
    static func rivalChar(of kana: Kana, at index: Int?) -> String? {
        guard let index, let list = rivalTable[kana.char], list.indices.contains(index) else { return nil }
        return list[index].char
    }

    /// 히라가나 탁음·반탁음 25자(が~ぽ, ぢ づ 포함). 기본 46자 목록과 섞지 않는다. 탁점·반탁점은 마지막 획이다.
    static func loadHiraganaVoiced() -> [Kana] {
        load(resource: "hiragana_strokes", tips: "hiragana_tips", group: .voiced)
    }

    /// 가타카나 탁음·반탁음 25자(ガ~ポ, ヂ ヅ 포함).
    static func loadKatakanaVoiced() -> [Kana] {
        load(resource: "katakana_strokes", tips: "katakana_tips", group: .voiced)
    }

    /// 가타카나 기본 글자 밖의 표기 기호(장음 기호 ー, 작은 ッ).
    /// 획 데이터만 준비해 둔 것이고, 쓰기 판정에 쓸지는 미정이다.
    static func loadKatakanaExtras() -> [Kana] {
        load(resource: "katakana_strokes", tips: "katakana_tips", group: .extras)
    }

    private struct File: Decodable {
        struct Entry: Decodable {
            let char: String
            let romaji: String
            let strokes: [[[Double]]]
        }
        let kana: [Entry]
        /// 기본 글자 목록과 섞지 않는 기호. 없는 파일도 있다.
        let extras: [Entry]?
        /// 탁음·반탁음. 기본 글자 목록과 섞지 않는다.
        let voiced: [Entry]?
    }

    /// 파일 안의 묶음: 기본 46자, 기호(ー ッ), 탁음·반탁음.
    private enum Group { case basic, extras, voiced }

    private static func load(resource: String, tips tipsResource: String, group: Group = .basic) -> [Kana] {
        var tips: [String: String] = [:]
        if let url = Bundle.main.url(forResource: tipsResource, withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            tips = decoded
        }
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data)
        else {
            assertionFailure("\(resource).json을 읽지 못함")
            return []
        }
        let entries = switch group {
        case .basic: file.kana
        case .extras: file.extras ?? []
        case .voiced: file.voiced ?? []
        }
        return entries.map { entry in
            Kana(
                char: entry.char,
                romaji: entry.romaji,
                strokes: entry.strokes.map { $0.map { CGPoint(x: $0[0], y: $0[1]) } },
                tip: tips[entry.char]
            )
        }
    }
}
