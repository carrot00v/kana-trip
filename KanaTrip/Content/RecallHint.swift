import Foundation

/// 안 보고 쓰기에서 힌트 보기로 여는 문구 (docs/content/write-hint.md 3.4, docs/design/write-hint.md 4.5).
/// 기본 글자는 새 글자 화면(N1)의 읽기 힌트 그대로, 탁음·반탁음은 바탕 글자의 힌트 + 강제 줄바꿈 + 덧붙임 한 줄이다.
struct RecallHint: Equatable {
    /// 그 글자(기본 글자) 또는 바탕 글자(탁음·반탁음)의 읽기 힌트. 한 글자도 바꾸지 않는다.
    let base: String
    /// 탁음·반탁음의 덧붙임 줄. 기본 글자는 nil.
    let addendum: String?
    /// VoiceOver용 덧붙임(기호 괄호를 뺌).
    let spokenAddendum: String?

    /// 말풍선에 그리는 문구. 두 부분 사이는 강제 줄바꿈.
    var text: String { addendum.map { "\(base)\n\($0)" } ?? base }
    /// VoiceOver 레이블·알림 문구: "{바탕 힌트}. {덧붙임}".
    var spoken: String { spokenAddendum.map { "\(base). \($0)" } ?? base }

    /// 문구를 만든다. 만들 수 없으면 nil(버튼을 그리지 않는다, 설계 문서 4.1의 1번).
    /// - Parameters:
    ///   - derived: 그 글자의 파생 글자 표 항목. 기본 글자는 nil.
    ///   - readHint: 글자 → 읽기 힌트 (`kana_read_hints.json`).
    ///   - romaji: 글자 → 로마자 (바탕 글자의 로마자를 찾는다).
    static func make(char: String, derived: DerivedKana?,
                     readHint: (String) -> String?, romaji: (String) -> String?) -> RecallHint? {
        guard let derived else {
            return readHint(char).map { RecallHint(base: $0, addendum: nil, spokenAddendum: nil) }
        }
        guard [.dakuten, .handakuten].contains(derived.rule), let baseChar = derived.base,
              let baseHint = readHint(baseChar), let baseRomaji = romaji(baseChar), let charRomaji = derived.romaji
        else { return nil }
        return RecallHint(
            base: baseHint,
            addendum: L.writeHintAddendum(baseRomaji: baseRomaji, rule: derived.rule, romaji: charRomaji),
            spokenAddendum: L.writeHintAddendumSpoken(baseRomaji: baseRomaji, rule: derived.rule, romaji: charRomaji)
        )
    }
}

extension ContentLibrary {
    /// 안 보고 쓰기의 힌트 문구. 기본 글자 92자와 탁음·반탁음 50자는 모두 만들 수 있다.
    func recallHint(_ char: String) -> RecallHint? {
        RecallHint.make(char: char, derived: derivedKana[char], readHint: readHint, romaji: romaji(of:))
    }
}
