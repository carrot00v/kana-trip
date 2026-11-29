import Foundation

// 화면마다 기리가 할 말을 고르는 규칙 (docs/design/giri-companion.md 3번, docs/content/giri-lines.md).
// SwiftUI에 의존하지 않는다. planner 대사는 데이터(단어 `giri`, 장면 `giriIntro`, hiragana_tips.json·katakana_tips.json,
// confusable_pairs.json `giri`·`writeHint`, rule_cards.json `giri`·`giriWord`), designer 고정 대사는 Strings.swift에 있다.

/// 대사를 고를 때 필요한 데이터 조회. 앱은 `ContentLibrary`, 테스트는 작은 표를 쓴다.
protocol GiriLookup {
    /// 두 글자가 헷갈리는 쌍이면 짚는 말.
    func pairLine(_ a: String, _ b: String) -> String?
    /// 46자 가운데 이 로마자로 읽는 글자.
    func kana(forRomaji romaji: String) -> String?
    /// 글자(파생 글자 포함)의 로마자. 듣기 문항의 짚는 말에 쓴다.
    func romaji(of char: String) -> String?
    /// 파생 글자(탁음·반탁음 등)의 바탕 글자와 규칙. 기본 글자면 nil. 듣기 오답의 탁점 짚기에 쓴다 (quiz-rules.md 13.8).
    func derivation(of char: String) -> (base: String?, rule: ReadingRule)?
    /// 쓰기에서 다른 글자를 쓴 것 같을 때의 말. 키는 "써야 할 글자 + 쓴 것 같은 글자" (katakana-tips.md 5번).
    func writeHint(_ key: String) -> String?
}

extension GiriLookup {
    func romaji(of char: String) -> String? { nil }
    func derivation(of char: String) -> (base: String?, rule: ReadingRule)? { nil }
    func writeHint(_ key: String) -> String? { nil }
}

extension ContentLibrary: GiriLookup {
    func kana(forRomaji romaji: String) -> String? {
        steps.flatMap(\.kana).first { kana($0)?.romaji == romaji }
    }

    func derivation(of char: String) -> (base: String?, rule: ReadingRule)? {
        derivedKana[char].map { ($0.base, $0.rule) }
    }
}

enum GiriSpeech {
    // MARK: 쓰기 포인트 (L1, L2, QC 가이드)

    static func writingTip(_ tip: String?) -> String {
        guard let tip, !tip.isEmpty else { return L.giriNoTip }
        return tip
    }

    /// QC에서 가이드가 켜졌을 때. 쓰기 포인트가 없으면 가이드 문구.
    static func guideTip(_ tip: String?) -> String {
        guard let tip, !tip.isEmpty else { return L.giriGuideNoTip }
        return tip
    }

    /// 판정 끝 획이 반대일 때 쓴 것 같은 글자 (katakana-tips.md 5번 "띄우는 조건"). シ·ツ의 3획, ソ·ン의 2획.
    static let reversedLastStrokePartner: [String: String] = ["シ": "ツ", "ツ": "シ", "ソ": "ン", "ン": "ソ"]

    /// 다른 글자를 쓴 것 같을 때 기리가 쓰기 포인트 대신 하는 말 (katakana-tips.md 5번). 판정 줄은 그대로 둔다.
    /// - 끝 획이 반대 방향(`.reversed`) → 반대 방향이 다른 글자가 되는 짝(シ↔ツ, ソ↔ン)
    /// - 닮은 글자 쪽에 더 가까워 떨어짐(`.offTarget`, `rival`) → 그 닮은 글자(コ↔ユ, ソ↔リ)
    /// 둘이 한 번에 걸릴 수는 없다: 판정이 방향을 먼저 본다(ソ→ン이 ソ→リ보다 먼저, 5번).
    /// 다음 획을 그어 판정이 바뀌면 nil이 되어 쓰기 포인트로 돌아간다.
    /// - Parameters:
    ///   - feedback: 지금 판정. `.bad`일 때만 본다.
    ///   - rival: 방금 획이 더 가까웠던 닮은 글자 (`KanaStrokeStore.rivalChar`).
    static func writingHint(char: String, strokeCount: Int, feedback: WritingAttempt.Feedback, rival: String?,
                            lookup: GiriLookup) -> String? {
        guard case .bad(let verdict, let expected) = feedback else { return nil }
        let other: String?
        switch verdict {
        case .reversed where expected == strokeCount: other = reversedLastStrokePartner[char]
        case .offTarget: other = rival
        default: other = nil
        }
        return other.flatMap { lookup.writeHint(char + $0) }
    }

    /// 이 글자에서 나올 수 있는 다른 글자 안내 전부. 말풍선 높이를 글자 안에서 고정할 때 쓴다.
    static func possibleWritingHints(char: String, lookup: GiriLookup, rivals: [String]) -> [String] {
        ([reversedLastStrokePartner[char]].compactMap { $0 } + rivals).compactMap { lookup.writeHint(char + $0) }
    }

    // MARK: 단어 읽기 (W)

    /// 읽기 전 안내의 상태. 위에서부터 먼저 맞는 것 하나를 쓴다 (giri-lines.md 4.2).
    enum ReadingContext: Equatable {
        /// 단계 b 맨 앞의 다시 읽기 단어. 값은 단계 a 이름.
        case reread(previousStep: String)
        /// 이 단계에서 배운 읽기 규칙이 처음 쓰인 단어 (rule-cards.md 2.6). 값은 그 카드의 첫 단어 안내(`giriWord`).
        case ruleFirst(line: String?)
        /// 이 세션에서 발음 표기가 붙은 첫 단어.
        case firstRuby
        /// 붙여 쓴 한자가 있는 단어.
        case kanji
        case plain
    }

    static func readingContext(isReread: Bool, previousStep: String?, isRuleFirst: Bool = false, ruleLine: String? = nil,
                               isFirstRuby: Bool, hasKanji: Bool) -> ReadingContext {
        if isReread, let previousStep { return .reread(previousStep: previousStep) }
        if isRuleFirst { return .ruleFirst(line: ruleLine) }
        if isFirstRuby { return .firstRuby }
        if hasKanji { return .kanji }
        return .plain
    }

    static func beforeReading(_ context: ReadingContext) -> String {
        switch context {
        case .reread(let previous): L.giriReread(previous)
        case .ruleFirst(let line): line.flatMap { $0.isEmpty ? nil : $0 } ?? L.giriRuleFirst
        case .firstRuby: L.giriFirstRuby
        case .kanji: L.giriKanjiWord
        case .plain: L.giriReadAloud
        }
    }

    /// "읽기 확인" 뒤. 단어 설명이 없으면 대체 문구.
    static func afterReading(_ explanation: String?, scene: String, step: String) -> String {
        guard let explanation, !explanation.isEmpty else { return L.giriWordFallback(scene: scene, step: step) }
        return explanation
    }

    // MARK: 종합 퀴즈 (QA, QD, QC)

    /// 문항이 나올 때의 말. 다시 내는 문항 → 부의 첫 문항(2부, 3부) → 질문 순서로 고른다.
    /// - Parameter isListenStart: 부 안에서 앞 문항이 듣기가 아니고 이 문항이 듣기 (quiz-rules.md 13.8 "듣기로 바뀌는 첫 문항").
    static func question(kind: QuizKind, isPartStart: Bool, isRetry: Bool, isListenStart: Bool = false) -> String {
        if isRetry {
            if kind.isListening { return L.giriRetryListen }
            return kind == .recallWrite ? L.giriRetryWrite : L.giriRetryRead
        }
        switch kind {
        case .readingChoice: return L.giriAskKana
        case .wordReading: return isPartStart ? L.giriPartWord : L.giriAskWord
        case .recallWrite: return isPartStart ? L.giriPartWrite : L.giriAskWrite
        // 듣기 문항은 1부·2부 안에 들어가므로 부의 첫 문항 말 대신, 듣기로 바뀌는 첫 문항이면 그 말 (13.8).
        case .listenKana: return isListenStart || isPartStart ? L.giriListenStart : L.giriAskListenKana
        case .listenWord: return isListenStart || isPartStart ? L.giriListenStart : L.giriAskListenWord
        case .romajiChoice: return L.giriAskRomaji
        }
    }

    /// QA·QD 오답 때 짚는 말 (giri-lines.md 6.1). 헷갈리는 쌍이면 쌍의 짚는 말, 아니면 틀 문구.
    /// - Parameters:
    ///   - picked: 고른 보기의 로마자.
    ///   - word: QD의 단어. 바꾼 칸의 읽기를 쓴다.
    static func wrongAnswer(item: QuizItem, picked: String, word: TripWord?, lookup: GiriLookup) -> String? {
        let wrong = item.wrong(picked: picked)
        switch item.kind {
        case .readingChoice:
            guard let c = item.kana else { return nil }
            let k = wrong?.replacement ?? lookup.kana(forRomaji: picked)
            if let k, let line = lookup.pairLine(c, k) { return line }
            if let k {
                return L.giriWrongKana(picked: picked, pickedKana: k, correct: c, correctRomaji: item.answer)
            }
            return nil
        case .listenKana:
            // 들은 글자 c 대신 k를 골랐다 (quiz-rules.md 13.8). 귀로 고른 문제라 모양 짝의 말은 쓰지 않는다.
            guard let c = item.kana, let k = wrong?.replacement, let r = lookup.romaji(of: c) else { return nil }
            return "\(L.giriHeard(c, romaji: r)). \(soundPairLine(heard: c, picked: k, lookup: lookup) ?? L.giriListenAgain)"
        case .listenWord:
            return listenWordWrong(wrong, word: word, lookup: lookup)
        case .wordReading:
            guard let wrong, let k = wrong.original else { return nil }
            if let s = wrong.replacement, let line = lookup.pairLine(k, s) { return line }
            let romaji = wrong.changedIndex.flatMap { i in word?.units.indices.contains(i) == true ? word?.units[i].romaji : nil }
            guard let romaji else { return nil }
            return L.giriWrongWord(kana: k, romaji: romaji)
        case .romajiChoice:
            // 발음 c를 보고 k를 골랐다: 쌍이면 쌍의 말, 아니면 "{k의 로마자}는 k예요. c는 …".
            guard let c = item.kana, let k = wrong?.replacement else { return nil }
            if let line = lookup.pairLine(c, k) { return line }
            guard let pickedRomaji = wrong?.reading, let correctRomaji = lookup.romaji(of: c) else { return nil }
            return L.giriWrongKana(picked: pickedRomaji, pickedKana: k, correct: c, correctRomaji: correctRomaji)
        case .recallWrite:
            return nil
        }
    }

    /// 들은 글자 c와 고른 글자 k가 탁점·반탁점 짝이면 짚는 말 (quiz-rules.md 13.8의 (바) 위 네 줄). 아니면 nil.
    static func soundPairLine(heard c: String, picked k: String, lookup: GiriLookup) -> String? {
        let dc = lookup.derivation(of: c), dk = lookup.derivation(of: k)
        if dc?.rule == .dakuten, dc?.base == k { return L.giriListenVoiced }
        if dk?.rule == .dakuten, dk?.base == c { return L.giriListenPlain }
        if let dc, dc.rule == .handakuten, k == dc.base || (dk?.rule == .dakuten && dk?.base == dc.base) {
            return L.giriListenSemiVoiced
        }
        if let dc, dc.rule == .dakuten, let dk, dk.rule == .handakuten, dk.base == dc.base { return L.giriListenB }
        return nil
    }

    /// (사) 오답 (13.8): っ·ー 칸 빼기 → 작은 ッ를 큰 ツ로 → 탁점·반탁점 칸 → 그 밖("이 단어의 {칸}는 {r}예요").
    /// 칸을 뺀 오답은 바꿔 넣은 글자(`replacement`)가 비어 있다.
    private static func listenWordWrong(_ wrong: QuizItem.Wrong?, word: TripWord?, lookup: GiriLookup) -> String? {
        guard let wrong, let o = wrong.original else { return nil }
        let s = wrong.replacement ?? ""
        if s.isEmpty {
            if o == "っ" || o == "ッ" { return L.giriListenSokuonDropped(o) }
            if o == "ー" { return L.giriListenLongDropped }
        }
        if (o == "っ" && s == "つ") || (o == "ッ" && s == "ツ") { return L.giriListenSokuonBig(o) }
        let unitRomaji = wrong.changedIndex.flatMap { i in word?.units.indices.contains(i) == true ? word?.units[i].romaji : nil }
        guard let r = unitRomaji ?? lookup.romaji(of: o) else { return nil }
        if let line = soundPairLine(heard: o, picked: s, lookup: lookup) {
            return "\(L.giriWasKana(o, romaji: r)). \(line)"
        }
        return L.giriWrongWord(kana: o, romaji: r)
    }

    // MARK: 홈 (H)

    enum HomeTurn: Equatable {
        /// 아무것도 하지 않음 (장면 1 단계 a 처음).
        case first(scene: String)
        /// 다음 장면 단계 a 차례.
        case newScene(scene: String, step: String)
        /// 단계 b 차례.
        case stepB(scene: String, step: String)
        /// 종합 퀴즈 차례.
        case quiz(scene: String)
        /// 하던 중. `session`은 단계 이름 또는 "종합 퀴즈".
        case resume(scene: String, session: String)
        /// 가타카나 장면 1 단계 a 처음 (home-map.md 12.4).
        case katakanaStart(scene: String)
        case allDone
        case comingSoon
    }

    static func home(_ turn: HomeTurn) -> String {
        switch turn {
        case .first(let scene): L.giriHomeFirst(scene)
        case .katakanaStart: L.giriHomeLineKatakanaStart
        case .newScene(let scene, let step): L.giriHomeNewScene(scene: scene, step: step)
        case .stepB(let scene, let step): L.giriHomeStepB(scene: scene, step: step)
        case .quiz(let scene): L.giriHomeQuiz(scene)
        case .resume(let scene, let session): L.giriHomeResume(scene: scene, session: session)
        case .allDone: L.giriAllDone
        case .comingSoon: L.giriComingSoon
        }
    }

    /// 홈 지도 기리의 한 줄 대사 (home-map.md R2.5). 지도 말풍선과 큰 글자 크기의 아래 카드, VoiceOver가 쓴다.
    static func homeLine(_ turn: HomeTurn) -> String {
        switch turn {
        case .first(let scene): L.giriHomeLineFirst(scene)
        case .katakanaStart: L.giriHomeLineKatakanaStart
        case .newScene(let scene, _): L.giriHomeLineNewScene(scene)
        case .stepB(_, let step): L.giriHomeLineStepB(step)
        case .quiz: L.giriHomeLineQuiz
        case .resume: L.giriHomeLineResume
        case .allDone: L.giriAllDone
        case .comingSoon: L.giriComingSoon
        }
    }

    // MARK: 장면 진입 (S)

    enum SceneTurn: Equatable {
        case stepA(scene: String, step: String, intro: String?)
        case stepB(step: String)
        case quiz
        case resume(session: String)
        case done(scene: String)
    }

    static func scene(_ turn: SceneTurn) -> String {
        switch turn {
        case .stepA(let scene, let step, let intro):
            if let intro, !intro.isEmpty { intro } else { L.giriSceneStepA(scene: scene, step: step) }
        case .stepB(let step): L.giriSceneStepB(step)
        case .quiz: L.giriSceneQuiz
        case .resume(let session): L.giriSceneResume(session)
        case .done(let scene): L.giriSceneDone(scene)
        }
    }

    // MARK: 퀴즈 안내 (QI)

    static func quizIntro(scene: String, isReplay: Bool) -> String {
        isReplay ? L.giriQuizIntroReplay : L.giriQuizIntro(scene)
    }

    // MARK: 완료 (C1, C2)

    enum Completion: Equatable {
        /// 단계 a를 처음 끝냄.
        case stepA(step: String, next: String)
        /// 단계 b를 처음 끝냄.
        case stepB
        /// 끝낸 단계를 다시 함.
        case stepReplay
        /// 통과한 퀴즈를 다시 함.
        case quizReplay
        /// 장면 완료(C2).
        case scene(scene: String, hadWrong: Bool, isLastScene: Bool)
    }

    static func completion(_ c: Completion) -> String {
        switch c {
        case .stepA(let step, let next): L.giriDoneStepA(step: step, next: next)
        case .stepB: L.giriDoneStepB
        case .stepReplay: L.giriDoneStepReplay
        case .quizReplay: L.giriDoneQuizReplay
        case .scene(let scene, let wrong, let last):
            if last { L.giriDoneAll } else if wrong { L.giriDoneSceneWrong } else { L.giriDoneScene(scene) }
        }
    }
}
