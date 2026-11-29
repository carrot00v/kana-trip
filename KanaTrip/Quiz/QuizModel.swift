import Foundation

// 종합 퀴즈의 저장 모델과 진행 규칙 (docs/content/quiz-rules.md 3, 5번).
// SwiftUI에 의존하지 않는다. 문항 만들기는 QuizBuilder.swift.

/// 문항 유형. 퀴즈는 유형별 부(part)를 이 순서로 푼다 (quiz-rules.md 3.1).
/// 유형을 더하려면 case를 두고 `QuizBuilder`와 `QuizSessionView`에 잇는다.
enum QuizKind: String, Codable, CaseIterable {
    /// 1부 (가) 글자 보고 발음 고르기.
    case readingChoice
    /// 2부 (라) 단어 보고 읽기 고르기.
    case wordReading
    /// 3부 (다) 발음 보고 가이드 없이 기억으로 쓰기.
    case recallWrite
    /// 1부 안의 (바) 소리 듣고 글자 고르기 (quiz-rules.md 13.2). 부의 유형은 `readingChoice` 그대로다.
    case listenKana
    /// 2부 안의 (사) 소리 듣고 단어 고르기. 부의 유형은 `wordReading` 그대로다.
    case listenWord
    /// (나) 발음(로마자) 보고 글자 고르기. 연습 모드 (가) 헷갈리는 쌍에만 쓴다 (practice-modes.md 2.3).
    /// 보기는 글자 4개. 부의 유형은 `readingChoice` 그대로다.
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

    /// 소리 없이 내는 꼴: (바) → (가), (사) → (라). 듣기 문항이 아니면 그대로.
    func withoutSound() -> QuizItem {
        guard kind.isListening, let fallback else { return self }
        return QuizItem(id: id, kind: kind == .listenKana ? .readingChoice : .wordReading, kana: kana, word: word,
                        answer: fallback.answer, wrongs: fallback.wrongs, isReview: isReview)
    }

    func wrong(picked romaji: String) -> Wrong? {
        wrongs.first { $0.romaji == romaji }
    }
}

/// 종합 퀴즈의 진행. 부마다 큐의 맨 앞이 다음에 낼 문항이고, 틀린 문항은 그 부의 줄 끝에 다시 붙는다 (5.1).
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
    }

    /// 이 장면의 새 글자(N).
    var kana: [String]
    /// 복습 글자(R). 끝낸 퀴즈를 다시 하면 비어 있다.
    var review: [String]
    var parts: [Part]
    /// 한 번이라도 답했는지. 다시 들어갈 때 QI를 건너뛸지 정한다 (scene-flow.md 2.5).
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
        for index in parts.indices {
            parts[index].items = parts[index].items.map { $0.withoutSound() }
        }
    }

    /// 지금 문항의 결과. 맞으면 끝낸 문항으로, 틀리면 그 부의 줄 끝으로 보낸다.
    mutating func answerCurrent(correct: Bool) {
        guard let index = currentPartIndex, let id = parts[index].queue.first else { return }
        touched = true
        parts[index].queue.removeFirst()
        if correct {
            if !parts[index].done.contains(id) { parts[index].done.append(id) }
        } else {
            parts[index].queue.append(id)
            if !parts[index].missed.contains(id) { parts[index].missed.append(id) }
        }
    }
}

/// 복습 대기 목록: 글자 → 들어온 장면 번호 (quiz-rules.md 5.4).
enum ReviewQueue {
    /// 종합 퀴즈에 섞는 복습 글자 수의 상한. 파생 글자를 포함한 전체 수 (quiz-rules.md 12.5, 15번 선택 4: 3자 → 2자).
    static let limit = 2
    /// 대기 목록에 넣지 않는 칸: 혼자서는 소리가 없거나 앞 소리에 붙는 っ ッ ー (12.5). 장면의 틀린 글자 기록에는 남는다.
    static let notQueued: Set<String> = ["っ", "ッ", "ー"]

    /// 장면 `sceneOrder`의 복습 글자: 들어온 장면이 이 장면보다 앞인 글자를
    /// 오래 기다린 것 → 배우는 순서가 빠른 것 순으로 최대 `limit`자.
    static func pick(from queue: [String: Int], sceneOrder: Int, learnOrder: (String) -> Int) -> [String] {
        queue.filter { $0.value < sceneOrder }
            .sorted { ($0.value, learnOrder($0.key)) < ($1.value, learnOrder($1.key)) }
            .prefix(limit)
            .map(\.key)
    }

    /// 종합 퀴즈를 통과할 때 한 번에 고친다. 이번 복습 글자 가운데 틀리지 않은 것은 빼고,
    /// 이번에 틀린 글자는 모두 넣어 들어온 장면을 이 장면으로 바꾼다.
    static func update(_ queue: inout [String: Int], review: [String], wrong: [String], sceneOrder: Int) {
        for char in review where !wrong.contains(char) {
            queue[char] = nil
        }
        for char in wrong where !notQueued.contains(char) {
            queue[char] = sceneOrder
        }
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
