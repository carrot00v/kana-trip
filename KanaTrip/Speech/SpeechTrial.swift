// 말하기 시험은 시험용 메뉴의 한 항목이라 같은 플래그 뒤에 둔다(App/TestBuild.swift). 프로덕션 바이너리에는 들어가지 않는다.
#if DEBUG || TESTFLIGHT_MENU
import Foundation

// 말하기 시험(개발용 스파이크)의 단어 목록과 기록. 화면과 인식기와 떼어 둔다.

/// `-debugSpeech`: 앱을 말하기 시험 화면으로 바로 띄운다.
///   xcrun simctl launch <기기> com.carrotlab.kanatrip -debugSpeech
enum DebugSpeech {
    static var enabled: Bool { ProcessInfo.processInfo.arguments.contains("-debugSpeech") }
}

/// 시험할 단어 하나.
struct SpeechTrialWord: Identifiable, Equatable {
    /// 화면 표기(ほうじ茶처럼 한자가 붙은 그대로).
    let text: String
    let meaning: String
    /// 판정에 쓰는 목표 읽기(가나). 한자 칸은 칸 로마자를 히라가나로 바꿔 넣는다(茶 → ちゃ).
    let target: String
    /// 무엇을 보려고 넣었는지.
    let group: String

    var id: String { text }

    init(word: TripWord, group: String) {
        text = word.text
        meaning = word.meaning
        target = word.units.map { $0.isKanji ? SpeechJudge.latinToHiragana($0.romaji) : $0.kana }.joined()
        self.group = group
    }
}

enum SpeechTrialWords {
    /// 실제 콘텐츠에서 고른 20개. 표기로 고정한다(데이터에서 빠지면 목록에서도 빠진다).
    static let picks: [(group: String, texts: [String])] = [
        ("두 글자", ["すし", "いか", "えき", "そば"]),
        ("서너 글자", ["まぐろ", "おにぎり", "やきとり"]),
        ("긴 단어", ["りんごあめ", "きっぷうりば", "くつをぬいでください"]),
        ("요음·장음·한자", ["まんじゅう", "ようこそ", "ほうじ茶", "かつ丼"]),
        ("가타카나", ["バス", "パスポート", "コーヒー", "チェックイン", "ラーメン", "タクシー"]),
    ]

    static func load(from library: ContentLibrary = .shared) -> [SpeechTrialWord] {
        picks.flatMap { pick in
            pick.texts.compactMap { text in library.word(text: text).map { SpeechTrialWord(word: $0, group: pick.group) } }
        }
    }
}

/// 시도 하나의 기록.
struct SpeechTrialAttempt: Identifiable {
    let id = UUID()
    let wordText: String
    /// contextualStrings에 목표 단어를 넣었는지.
    let usedContext: Bool
    /// requiresOnDeviceRecognition = true로 돌렸는지.
    let onDevice: Bool
    /// 인식기가 준 대안 전사 원문(최상위가 처음).
    let rawCandidates: [String]
    let verdict: SpeechJudge.Verdict
    /// 인식이 실패했으면 그 내용.
    let error: String?
}

/// 결과 묶기와 복사용 글.
enum SpeechTrialReport {
    struct Row: Equatable {
        let word: String
        let attempts: Int
        let top: Int
        let any: Int
    }

    static func rows(_ attempts: [SpeechTrialAttempt], words: [SpeechTrialWord], context: Bool) -> [Row] {
        words.map { word in
            let mine = attempts.filter { $0.wordText == word.text && $0.usedContext == context }
            return Row(word: word.text, attempts: mine.count,
                       top: mine.filter(\.verdict.topMatch).count, any: mine.filter(\.verdict.anyMatch).count)
        }
    }

    static func percent(_ n: Int, _ total: Int) -> String {
        total == 0 ? "-" : "\(Int((Double(n) / Double(total) * 100).rounded()))%"
    }

    static func text(_ attempts: [SpeechTrialAttempt], words: [SpeechTrialWord], device: String) -> String {
        var lines = ["말하기 시험 결과", device, ""]
        for context in [false, true] {
            let rows = rows(attempts, words: words, context: context)
            let total = rows.map(\.attempts).reduce(0, +)
            let top = rows.map(\.top).reduce(0, +)
            let any = rows.map(\.any).reduce(0, +)
            lines.append("[문맥 단어 \(context ? "켬" : "끔")] 시도 \(total), 최상위 맞음 \(top) (\(percent(top, total))), 후보 포함 맞음 \(any) (\(percent(any, total)))")
            for row in rows where row.attempts > 0 {
                lines.append("\(row.word)\t시도 \(row.attempts)\t최상위 \(row.top)\t후보 \(row.any)")
            }
            lines.append("")
        }
        lines.append("[시도 기록] 단어 | 문맥 | 기기 내 | 최상위 | 후보 | 원문 후보 → 읽기")
        for a in attempts {
            let pairs = zip(a.rawCandidates, a.verdict.candidates).map { "\($0)→\($1)" }.joined(separator: " / ")
            let body = a.error.map { "오류: \($0)" } ?? (pairs.isEmpty ? "(인식 없음)" : pairs)
            lines.append("\(a.wordText) | \(a.usedContext ? "켬" : "끔") | \(a.onDevice ? "예" : "아니오") | \(a.verdict.topMatch ? "O" : "X") | \(a.verdict.anyMatch ? "O" : "X") | \(body)")
        }
        return lines.joined(separator: "\n")
    }
}
#endif
