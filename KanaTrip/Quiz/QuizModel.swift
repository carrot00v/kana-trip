import Foundation

// 고르기·쓰기 문항의 저장 모델과 진행 규칙 (docs/content/quiz-rules.md 2, 5번, learning-steps.md 3.4~3.7).
// SwiftUI에 의존하지 않는다. 코스의 채점 챕터 하나가 `QuizProgress.Part` 하나다. 연습 모드는 부 여러 개를 쓴다.

/// 문항 유형 (quiz-rules.md 2번). 유형을 더하려면 case를 두고 `CourseBuilder`와 `ChapterQuizView`에 잇는다.
enum QuizKind: String, Codable, CaseIterable {
    /// (가) 글자 보고 소리 고르기 (QA). 글자 퀴즈, 읽기 코스 복습.
    case readingChoice
    /// (라) 단어 보고 읽기 고르기 (WQ). 단어 읽기.
    case wordReading
    /// (다) 소리와 로마자만 보고 안 보고 쓰기 (QC). 안 보고 쓰기, 쓰기 코스 복습.
    case recallWrite
    /// (바) 소리 듣고 글자 고르기 (QL). 글자 퀴즈, 읽기 코스 복습.
    case listenKana
    /// (사) 소리 듣고 단어 고르기. 연습 모드 총정리에만.
    case listenWord
    /// (나) 로마자 보고 글자 고르기 (QB). 소리를 못 들을 때 (바) 대신, 연습 (가) 닮은 글자.
    case romajiChoice

    /// 소리를 듣고 푸는 문항인지.
    var isListening: Bool { self == .listenKana || self == .listenWord }
}

/// 문항 하나. 처음 시작할 때 만들어 저장하고 이어 할 때 그대로 쓴다 (quiz-rules.md 5.2).
struct QuizItem: Codable, Equatable, Identifiable {
    /// 오답 보기 하나.
    struct Wrong: Codable, Equatable {
        /// 보기에 보이는 문자열. (가)·(라): 로마자. (바)·(사): 가나(글자 또는 단어).
        let romaji: String
        /// (라): 바꾼 칸의 자리와 원래 글자. 이 오답을 고르면 원래 글자를 틀린 글자로 기록한다 (5.3).
        let changedIndex: Int?
        let original: String?
        /// 이 오답의 글자. (가): 고른 로마자에 해당하는 글자 k. (라): 바꿔 넣은 글자 s.
        /// 기리가 헷갈리는 쌍을 짚을 때 쓴다 (giri-companion.md 3.8, 7번). 이 필드 전에 저장한 문항에는 없다.
        var replacement: String? = nil
        /// (바)·(사): 답한 뒤 보기 아래에 보이는 읽기 로마자.
        var reading: String? = nil
    }

    /// 듣기 문항을 소리 없이 낼 때 쓰는 (가)/(라)의 정답과 오답 (quiz-rules.md 13.6). 문항을 만들 때 함께 만든다.
    struct Fallback: Codable, Equatable {
        let answer: String
        let wrongs: [Wrong]
    }

    let id: Int
    let kind: QuizKind
    /// (가)·(다): 묻는 글자. (라): nil.
    let kana: String?
    /// (라): 묻는 단어의 표기. (가)·(다): nil.
    let word: String?
    /// 정답 보기. (가)·(라)·(다): 로마자. (바): 글자. (사): 단어 표기.
    let answer: String
    /// 오답 보기 3개. (다)는 비어 있다.
    let wrongs: [Wrong]
    /// 복습 글자 문항인지.
    let isReview: Bool
    /// 듣기 문항의 소리 없는 꼴. 듣기 문항에만 있다.
    var fallback: Fallback? = nil

    /// 이 오답을 골랐을 때 틀린 글자로 기록할 글자 (5.3, 13.4).
    /// (바)는 소리로 낸 정답 글자, (사)는 고른 오답이 바꾼 칸의 원래 글자다.
    func wrongKana(picked romaji: String) -> String? {
        switch kind {
        case .readingChoice, .recallWrite, .listenKana, .romajiChoice: return kana
        case .wordReading, .listenWord: return wrongs.first { $0.romaji == romaji }?.original
        }
    }

    /// 소리 없이 내는 꼴: (바) → (나)(learning-steps.md 3.4, 같은 방향을 지킨다), (사) → (라). 듣기 문항이 아니면 그대로.
    func withoutSound() -> QuizItem {
        guard kind.isListening, let fallback else { return self }
        return QuizItem(id: id, kind: kind == .listenKana ? .romajiChoice : .wordReading, kana: kana, word: word,
                        answer: fallback.answer, wrongs: fallback.wrongs, isReview: isReview)
    }

    func wrong(picked romaji: String) -> Wrong? {
        wrongs.first { $0.romaji == romaji }
    }
}

// 문항의 소리. 문항은 저장되는 진도라 표기 문자열만 든다. 소리 타입(`SpeakTarget`)으로는 읽기 직전에 여기서만 바꾼다.
extension QuizItem {
    /// 묻는 단어(`.word`) 또는 글자(`.kana`)의 소리. 듣기 문항이 재생한다.
    func sound(as kind: SpeechKind) -> SpeakTarget {
        .bundled((kind == .word ? word : kana) ?? "", as: kind)
    }

    /// 보기를 누르면 들려주는 정답 소리: 단어가 있으면 단어, 없으면 글자. 둘 다 없으면 nil.
    var answerSound: SpeakTarget? {
        if word != nil { return sound(as: .word) }
        if kana != nil { return sound(as: .kana) }
        return nil
    }
}

/// 연습 모드의 진행. 부(챕터)마다 큐의 맨 앞이 다음에 낼 문항이고, 틀린 문항은 그 부의 줄 끝에 다시 붙는다 (5.1).
struct QuizProgress: Codable, Equatable {
    struct Part: Codable, Equatable {
        var kind: QuizKind
        /// 처음 정한 순서의 문항.
        var items: [QuizItem]
        /// 남은 문항 id. 처음 차례가 앞, 다시 낼 문항이 뒤.
        var queue: [Int]
        /// 맞힌 문항 id.
        var done: [Int] = []
        /// 한 번이라도 틀린 문항 id. 다시 내는 차례인지 가린다.
        var missed: [Int] = []

        init(kind: QuizKind, items: [QuizItem]) {
            self.kind = kind
            self.items = items
            queue = items.map(\.id)
        }

        func item(id: Int) -> QuizItem? { items.first { $0.id == id } }

        /// 지금 낼 문항이 다시 내는 차례인지.
        var isRetrying: Bool { queue.first.map(missed.contains) ?? false }
        var currentItem: QuizItem? { queue.first.flatMap(item(id:)) }
        var isFinished: Bool { queue.isEmpty }

        /// 지금 문항의 결과. 맞으면 끝낸 문항으로, 틀리면 줄 끝으로 보낸다 (챕터 끝에 다시 내기).
        mutating func answerCurrent(correct: Bool) {
            guard let id = queue.first else { return }
            queue.removeFirst()
            if correct {
                if !done.contains(id) { done.append(id) }
            } else {
                queue.append(id)
                if !missed.contains(id) { missed.append(id) }
            }
        }

        /// 듣기 문항을 모두 소리 없는 꼴로 바꾼다. 진행은 그대로다.
        mutating func dropListening() {
            items = items.map { $0.withoutSound() }
        }
    }

    /// 이번 연습의 글자(Q).
    var kana: [String]
    /// 총정리에 낸 상자 글자. 통과할 때 상자를 고친다 (practice-modes.md 4.3).
    var review: [String]
    var parts: [Part]
    /// 한 번이라도 답했는지.
    var touched = false

    var doneCount: Int { parts.reduce(0) { $0 + $1.done.count } }
    /// 처음 문항 수. 다시 내는 문항은 세지 않는다.
    var totalCount: Int { parts.reduce(0) { $0 + $1.items.count } }
    var isFinished: Bool { parts.allSatisfy(\.queue.isEmpty) }
    /// 지금 풀 부의 자리. 다 끝났으면 nil.
    var currentPartIndex: Int? { parts.firstIndex { !$0.queue.isEmpty } }

    var currentItem: QuizItem? {
        guard let index = currentPartIndex, let id = parts[index].queue.first else { return nil }
        return parts[index].item(id: id)
    }

    /// 듣기 문항이 남아 있는지 (지금 문항 포함).
    var hasListening: Bool { parts.contains { $0.items.contains { $0.kind.isListening } } }

    /// 이 퀴즈의 듣기 문항을 모두 소리 없는 꼴로 바꾼다 ("지금 들을 수 없어요", quiz-rules.md 13.6).
    /// 진행(차례, 맞힌 문항, 틀린 문항)은 그대로다. 바꾼 결과는 저장해 이어 하기 때도 듣기로 돌아가지 않는다.
    mutating func dropListening() {
        for index in parts.indices { parts[index].dropListening() }
    }

    /// 지금 문항의 결과. 맞으면 끝낸 문항으로, 틀리면 그 부의 줄 끝으로 보낸다.
    mutating func answerCurrent(correct: Bool) {
        guard let index = currentPartIndex else { return }
        touched = true
        parts[index].answerCurrent(correct: correct)
    }
}

/// 시드를 줄 수 있는 난수. 테스트에서 문항 예시를 재현할 때 쓴다 (quiz-rules.md 11번의 8).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// SplitMix64.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
