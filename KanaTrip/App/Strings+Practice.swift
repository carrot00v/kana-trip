import Foundation

/// 연습 모드의 문구 (docs/content/practice-modes.md 11번, docs/design/home-map.md 13번).
extension L {
    static func practiceRegion(_ region: String) -> String { "\(region) 연습" }
    static func practiceStart(_ region: String) -> String { "\(region) 연습 시작" }
    static let practiceStartAll = "연습 시작"
    static let practiceMenu = "연습"

    // MARK: 연습 고르기 시트 (11.1, 11.2)

    static func practiceModeName(_ mode: PracticeMode) -> String {
        switch mode {
        case .pairs: "헷갈리는 쌍"
        case .pick: "글자 골라 연습"
        case .review: "총정리"
        }
    }

    /// (가) 열림: "닮은 글자 {n}쌍을 나란히 봐요". n은 이번 세션의 쌍 수(최대 4).
    static func practicePairsLine(_ n: Int) -> String { "닮은 글자 \(n)쌍을 나란히 봐요" }
    static let practicePickLine = "행을 골라 읽고 써요"
    /// (다) 열림: 대기 목록 0 → "배운 글자를 골고루 풀어요", 10 이하 → "다시 볼 글자 {n}개를 먼저 풀어요",
    /// 10 초과 → "다시 볼 글자 {n}개 중 10개를 먼저 풀어요".
    static func practiceReviewLine(waiting n: Int, limit: Int) -> String {
        if n == 0 { return "배운 글자를 골고루 풀어요" }
        return n > limit ? "다시 볼 글자 \(n)개 중 \(limit)개를 먼저 풀어요" : "다시 볼 글자 \(n)개를 먼저 풀어요"
    }

    static func practiceModeIcon(_ mode: PracticeMode) -> String {
        switch mode {
        case .pairs: "arrow.left.arrow.right"
        case .pick: "hand.tap"
        case .review: "checklist"
        }
    }

    /// 잠김: "소바·우동집을 끝내면 열려요". {장면}은 화면 이름(`name`)이다(11.1).
    static func practiceUnlock(scene: String) -> String { "\(scene)\(objectParticle(scene)) 끝내면 열려요" }
    /// 가타카나를 골랐는데 가타카나 조건 장면 전 (11.2): "가타카나 쌍은 술집 음료를 끝내면 열려요".
    static func practiceUnlock(mode: PracticeMode, script: String, scene: String) -> String {
        switch mode {
        case .pairs: "\(script) 쌍은 \(practiceUnlock(scene: scene))"
        case .review: "\(script) 총정리는 \(practiceUnlock(scene: scene))"
        case .pick: practiceUnlock(scene: scene)
        }
    }
    static let practiceResume = "하던 데부터 이어서"

    // MARK: 글자 골라 연습의 행 고르기 (11.2, 11.3)

    static let pickTitle = "연습할 행을 골라요"
    static let pickAll = "배운 글자 전체"
    static func pickCount(learned: Int, total: Int) -> String { "\(learned)/\(total)" }
    static func pickStart(_ n: Int) -> String { n == 0 ? practiceStartAll : "\(n)자 연습 시작" }
    static let pickNone = "행을 하나 이상 골라요"
    static func pickOver(_ m: Int, limit: Int) -> String { "고른 \(m)자 중 \(limit)자를 골라 풀어요" }
    static let pickRowEmpty = "아직 배운 글자가 없어요"
    static func pickRowWaiting(_ kana: [String]) -> String { "다시 볼 글자 \(kana.joined(separator: " "))" }

    // MARK: 기리 대사 (11.4)

    /// 시작 안내 (QI 자리, 36자). 연습에는 아직 QI 화면이 없어 화면에 쓰지 않는다(designer 확인).
    static func giriPracticeIntro(_ mode: PracticeMode, waiting: Int) -> String {
        switch mode {
        case .pairs: "닮은 글자끼리 나란히 놓고 봐요. 틀리면 한 번 더 나와요"
        case .pick: "고른 글자를 읽고, 기억으로 써 봐요"
        case .review: waiting > 0 ? "헷갈렸던 글자부터 다시 봐요. 맞히면 목록에서 빠져요" : "다시 볼 글자가 없어요. 배운 글자로 풀어요"
        }
    }

    /// 완료 (C 자리, 30자). (다)는 위 줄부터: 비었음 → 줄었음 → 줄지 않음.
    static func giriPracticeDone(_ mode: PracticeMode, waitingBefore: Int, waitingAfter: Int) -> String {
        switch mode {
        case .pairs: return "닮은 글자를 나란히 봤어요. 다음엔 덜 헷갈릴 거예요"
        case .pick: return "고른 글자를 다 읽고 썼어요"
        case .review:
            if waitingBefore > 0, waitingAfter == 0 { return "다시 볼 글자를 다 비웠어요" }
            if waitingAfter < waitingBefore { return "다시 볼 글자가 \(waitingBefore - waitingAfter)개 줄었어요" }
            return "배운 글자를 한 번 더 훑었어요"
        }
    }

    // MARK: 완료 화면 (엔 줄 없음, 6번·11.5)

    static func practiceDone(_ mode: PracticeMode) -> String { "\(practiceModeName(mode)) 끝" }
    static func practiceDoneSummary(_ count: Int) -> String { quizAllCorrect(count) }
    static func practiceWaitingChange(before: Int, after: Int) -> String { "다시 볼 글자 \(before)개 → \(after)개" }
    static let practiceAgain = "한 번 더"
    static let practiceToMap = "지도로"

    static func practiceNodeLabel(region: String, locked: String?) -> String {
        if let locked { return "\(region) 연습, 잠김, \(locked)" }
        return "\(region) 연습, " + PracticeMode.allCases.map(practiceModeName).joined(separator: ", ")
    }

    /// 받침이 있으면 "을", 없으면 "를".
    private static func objectParticle(_ word: String) -> String {
        hasFinalConsonant(word) ? "을" : "를"
    }
}
