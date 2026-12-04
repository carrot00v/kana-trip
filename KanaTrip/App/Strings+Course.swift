import Foundation

/// 코스와 챕터의 문구 (docs/design/scene-flow.md 4번, 15번).
extension L {
    // MARK: 코스 이름 (5.2)

    /// "{단계 이름} 읽기" / "쓰기".
    static func courseName(_ course: TripCourse) -> String {
        course.step.map { readingCourseName($0.name) } ?? writingCourseName
    }

    static func readingCourseName(_ step: String) -> String { "\(step) 읽기" }
    static let writingCourseName = "쓰기"

    /// 기리 대사에 넣는 코스 이름(단계의 대사용 이름).
    static func giriCourseName(_ course: TripCourse) -> String {
        course.step.map { readingCourseName($0.speechName) } ?? writingCourseName
    }

    // MARK: 챕터 이름 (15번)

    static func chapterName(_ kind: ChapterKind) -> String {
        switch kind {
        case .review: "복습"
        case .newKana: "새 글자"
        case .rules: "읽기 규칙"
        case .kanaQuiz: "글자 퀴즈"
        case .words: "단어 읽기"
        case .trace: "따라 쓰기"
        case .recall: "안 보고 쓰기"
        }
    }

    /// 연습 (가)의 챕터 이름 (practice-modes.md 0번).
    static let pairsChapterName = "닮은 글자"

    /// 상단 바 VoiceOver: "{챕터 이름}, {N}개 중 {i}번째, {진행 퍼센트}" (4.1).
    static func chapterBarLabel(_ status: ChapterStatus) -> String {
        let percent = Int((status.fill * 100).rounded())
        return "\(status.name), \(status.count)개 중 \(status.index)번째, \(percent)퍼센트" + (status.isRetry ? ", 다시 푸는 문제" : "")
    }

    // MARK: 챕터 시작 화면 (4.2)

    static func chapterNumber(_ index: Int, of count: Int) -> String { "\(index) / \(count)" }
    static func reviewReadTask(_ r: Int) -> String { "지난번 글자 \(r)개를 다시 골라요" }
    static func reviewWriteTask(_ r: Int) -> String { "지난번 글자 \(r)개를 안 보고 써요" }
    static func newKanaTask(_ n: Int) -> String { "새 글자 \(n)개를 보고 들어요" }
    static func rulesTask(rule: String) -> String { "\(rule)\(hasFinalConsonant(rule) ? "을" : "를") 읽는 법을 봐요" }
    static func rulesTask(count c: Int) -> String { "읽는 법 \(c)가지를 봐요" }
    static let kanaQuizTask = "방금 본 글자를 골라요"
    static func wordsTask(step: String) -> String { "\(step)에 있는 단어를 읽어요" }
    static func traceTask(_ m: Int) -> String { "가이드를 따라 \(m)자를 써요" }
    static func recallTask(_ m: Int) -> String { "소리만 듣고 \(m)자를 써요" }
    static let chapterStart = "시작"
    static let chapterResume = "이어서 하기"
    static func chapterIntroLabel(course: String, index: Int, count: Int, name: String, task: String) -> String {
        "\(course), \(count)개 중 \(index)번째, \(name). \(task)"
    }

    // MARK: 새 글자, 닮은 글자 (7.1, 7.2)

    static func kanaSoundLabel(_ romaji: String) -> String { "\(romaji), 소리 듣기" }
    static func pairFallback(_ partner: String) -> String { "\(partner)\(kanaHasFinalConsonant(partner) ? "과" : "와") 모양이 닮았어요" }
    static func pairLabel(_ a: String, _ ar: String, _ b: String, _ br: String, line: String) -> String {
        "\(a), \(ar) 와 \(b), \(br). \(line)"
    }
    static func soundOf(_ kana: String) -> String { "\(kana) 소리 듣기" }

    // MARK: 짝 카드 (rule-cards.md 1.8)

    /// "キ에 ゛를 붙이면 ギ(gi)예요". 결과가 둘이면(ヒ → ビ, ピ) 두 꼴을 이어 쓴다.
    static func pairCardLine(base: String, parts: [(mark: String, result: String, romaji: String)]) -> String {
        let body = parts.map { "\($0.mark)를 붙이면 \($0.result)(\($0.romaji))" }.joined(separator: ", ")
        return "\(base)에 \(body)예요"
    }

    // MARK: 단어 읽기 (9)

    static func wordCorrect(_ reading: String) -> String { "맞아요 · \(reading)" }
    static func wordCorrectLabel(reading: String, meaning: String, line: String) -> String { "맞아요, \(reading), \(meaning). \(line)" }
    /// 칸 빼기 오답을 골랐을 때 짚는 말 (learning-steps.md 3.5).
    static func giriDroppedSokuon(_ small: String) -> String { "작은 \(small)에서 한 박 쉬고 읽어요" }
    static let giriDroppedLong = "ー에서 소리를 한 박 늘려 읽어요"

    // MARK: 따라 쓰기, 안 보고 쓰기 (11)

    static let traceDone = "완성"

    // MARK: 완료 (12)

    static func courseDone(scene: String, course: String) -> String { "\(scene) \(course) 완료" }
    static func readingSummary(kana: Int, rules: Int, words: Int) -> String {
        rules > 0 ? "새 글자 \(kana)자와 읽기 규칙 \(rules)개를 보고 단어 \(words)개를 읽었어요"
            : "새 글자 \(kana)자를 보고 단어 \(words)개를 읽었어요"
    }
    static func writingSummary(_ m: Int) -> String { "글자 \(m)자를 안 보고 썼어요" }
    static func confusedReturns(_ kana: [String]) -> String {
        "\(kana.joined(separator: ", "))\(kanaHasFinalConsonant(kana.last ?? "") ? "은" : "는") 다음에 다시 나와요"
    }
    static func confusedReturnsNextScene(_ kana: [String]) -> String {
        "\(kana.joined(separator: ", "))\(kanaHasFinalConsonant(kana.last ?? "") ? "은" : "는") 다음 여행지에서 다시 나와요"
    }
    static func confusedInPractice(_ kana: [String]) -> String {
        "헷갈린 글자 \(kana.joined(separator: ", "))\(kanaHasFinalConsonant(kana.last ?? "") ? "은" : "는") 연습에서 다시 볼 수 있어요"
    }
    static func courseOrderLabel(_ names: [String], doneCount: Int) -> String {
        names.enumerated().map { $0.offset < doneCount ? "\($0.element) 완료" : $0.element }.joined(separator: ", ")
    }

    // MARK: 장면 카드 (home-map.md 3.3)

    static func sceneCardOrder(a: String, b: String) -> String {
        "\(a)\(hasFinalConsonant(a) ? "과" : "와") \(b)\(hasFinalConsonant(b) ? "을" : "를") 읽으며 글자를 익힌 뒤, 마지막에 손으로 써요"
    }
    static func sceneCardWords(_ scene: String) -> String { "\(scene)에서 읽게 될 단어" }
    static func ruleBadge(_ marks: String) -> String { "읽기 규칙 \(marks)" }
    static func reviewBadge(_ r: Int) -> String { "복습 \(r)자" }
    static let courseResumeShort = "이어서"
    static let courseDoneShort = "완료"
    static func courseStartTitle(_ course: String) -> String { "\(course) 시작" }
    static func courseResumeTitle(_ course: String) -> String { "\(course) 이어서 하기" }
    static func courseRedoTitle(_ course: String) -> String { "\(course) 다시 하기" }
    static func courseLocked(previous: String) -> String { "\(previous)\(hasFinalConsonant(previous) ? "을" : "를") 끝내면 열려요" }
    static func sceneCardTitleLabel(_ scene: String) -> String { "\(scene), 여행지 카드" }
    static func courseRowLabel(number: Int, course: String, kana: [String], status: String) -> AttributedString {
        var japanese = AttributedString(kana.joined(separator: " "))
        japanese.languageIdentifier = "ja"
        return AttributedString("\(number)번째 \(course), 새 글자 ") + japanese + AttributedString(", \(status)")
    }
    static let courseStatusTurn = "할 차례"
    static let courseStatusResume = "하던 중"
    static let courseStatusDone = "완료"
    static func wordsLabel(scene: String, words: [(text: String, readable: Bool)]) -> AttributedString {
        words.reduce(AttributedString("\(sceneCardWords(scene))")) { label, word in
            var japanese = AttributedString(word.text)
            japanese.languageIdentifier = "ja"
            return label + AttributedString(", ") + japanese + AttributedString(word.readable ? " 읽을 수 있어요" : "")
        }
    }
}
