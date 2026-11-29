import Foundation

/// 연습 모드의 문구 (docs/content/practice-modes.md 7번 초안, docs/design/home-map.md 13번).
/// 모드 설명 한 줄과 완료 화면 문구는 문서에 확정 문구가 없어 개발 담당이 붙인 임시 문구다.
extension L {
    static func practiceRegion(_ region: String) -> String { "\(region) 연습" }
    static func practiceStart(_ region: String) -> String { "\(region) 연습 시작" }
    static let practiceStartAll = "연습 시작"
    static let practiceMenu = "연습"

    static func practiceModeName(_ mode: PracticeMode) -> String {
        switch mode {
        case .pairs: "헷갈리는 글자 쌍"
        case .pick: "글자 골라 연습"
        case .review: "총정리"
        }
    }

    static func practiceModeLine(_ mode: PracticeMode) -> String {
        switch mode {
        case .pairs: "닮은 두 글자를 나란히 가려요 · 약 1분"
        case .pick: "행을 골라 읽고 써요 · 약 2분"
        case .review: "배운 글자를 다시 훑어요 · 약 2.5분"
        }
    }

    static func practiceModeIcon(_ mode: PracticeMode) -> String {
        switch mode {
        case .pairs: "arrow.left.arrow.right"
        case .pick: "hand.tap"
        case .review: "checklist"
        }
    }

    /// "소바·우동집을 끝내면 열려요" (practice-modes.md 7번).
    static func practiceUnlock(scene: String) -> String { "\(scene)\(objectParticle(scene)) 끝내면 열려요" }
    static func practiceWaiting(_ n: Int) -> String { "다시 볼 글자 \(n)개" }
    static let practiceResume = "하던 데부터 이어서"

    // 글자 골라 연습의 행 고르기
    static let pickTitle = "연습할 행을 골라요"
    static let pickAll = "배운 글자 전체"
    static func pickCount(learned: Int, total: Int) -> String { "\(learned)/\(total)" }
    static func pickStart(_ n: Int) -> String { n == 0 ? "행을 골라요" : "\(n)자 연습 시작" }
    static let pickMore = "8자가 넘으면 다시 볼 글자부터 8자를 골라요"

    // 완료 화면 (엔 줄 없음, practice-modes.md 6번)
    static func practiceDone(_ mode: PracticeMode) -> String { "\(practiceModeName(mode)) 끝" }
    static func practiceDoneSummary(_ count: Int) -> String { "\(count)문항을 모두 맞혔어요" }
    static func practiceWaitingChange(before: Int, after: Int) -> String { "다시 볼 글자 \(before)개 → \(after)개" }
    static let practiceDoneGiri = "헷갈린 글자는 또 연습해요"
    static let practiceAgain = "한 번 더"
    static let giriPracticeLine = "헷갈린 글자를 연습해 봐요"

    static func practiceNodeLabel(region: String, locked: String?) -> String {
        if let locked { return "\(region) 연습, 잠김, \(locked)" }
        return "\(region) 연습, " + PracticeMode.allCases.map(practiceModeName).joined(separator: ", ")
    }

    /// 받침이 있으면 "을", 없으면 "를".
    private static func objectParticle(_ word: String) -> String {
        guard let last = word.unicodeScalars.last?.value, (0xAC00...0xD7A3).contains(last) else { return "을" }
        return (last - 0xAC00) % 28 == 0 ? "를" : "을"
    }
}
