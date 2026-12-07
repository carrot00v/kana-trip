import Foundation

// 코스와 챕터의 저장 모델, 복습 상자 규칙 (docs/content/learning-steps.md 0~3번, docs/design/scene-flow.md 2.5, 16번).
// SwiftUI에 의존하지 않는다. 문항과 챕터 목록 만들기는 CourseBuilder.swift.

/// 챕터 종류 (learning-steps.md 0번). 화면 이름은 `L.chapterName`.
enum ChapterKind: String, Codable, CaseIterable {
    /// 복습. 읽기 코스는 고르는 문항, 쓰기 코스는 안 보고 쓰기만.
    case review
    /// 새 글자 (N1, N2).
    case newKana
    /// 읽기 규칙 (R, R′).
    case rules
    /// 글자 퀴즈 (QA, QL, QB).
    case kanaQuiz
    /// 단어 읽기 (WQ).
    case words
    /// 따라 쓰기 (L2).
    case trace
    /// 안 보고 쓰기 (QC).
    case recall
}

/// 보기만 하는 챕터의 항목 하나 (scene-flow.md 7번, 11.1). 채점 챕터의 항목은 `QuizItem`이다.
enum CourseItem: Codable, Hashable {
    /// N1 새 글자.
    case kana(String)
    /// N2 닮은 글자: 방금 본 글자와 이미 배운 짝.
    case pair(String, String)
    /// R 읽기 규칙 카드. `deferred`면 끝낸 자리에서 밀린 카드 (learning-steps.md 3.8).
    case card(String, deferred: Bool)
    /// R′ 짝 카드: 바탕 글자와 그 탁음·반탁음 꼴 (rule-cards.md 1.8).
    case pairCard(String, results: [String])
    /// L2 따라 쓰기.
    case trace(String)
}

/// 챕터 하나. 보기만 하는 챕터는 `items`를 차례로 보고, 채점 챕터는 `quiz`의 줄을 다 맞힐 때까지 푼다.
struct CourseChapter: Codable, Equatable {
    var kind: ChapterKind
    var items: [CourseItem] = []
    /// 보기만 하는 챕터에서 끝낸 항목 수(앞에서부터).
    var doneCount = 0
    /// 채점 챕터의 문항과 진행.
    var quiz: QuizProgress.Part?

    var isScored: Bool { quiz != nil }
    /// 항목 수. 다시 내는 문항은 세지 않는다 (scene-flow.md 4.1 막대의 분모).
    var total: Int { quiz?.items.count ?? items.count }
    var done: Int { quiz?.done.count ?? doneCount }
    var isFinished: Bool { quiz.map(\.isFinished) ?? (doneCount >= items.count) }
    var isTouched: Bool { done > 0 || !(quiz?.missed.isEmpty ?? true) }
    var currentItem: CourseItem? { quiz == nil && doneCount < items.count ? items[doneCount] : nil }
}

/// 코스 하나의 진행. 항목 단위로 저장한다 (scene-flow.md 2.5). 챕터 목록과 문항은 처음 시작할 때 만들어 저장한다.
struct CourseProgress: Codable, Equatable {
    var completed = false
    /// 처음 시작할 때 정한 챕터 목록. 아직 시작하지 않았으면 nil.
    var chapters: [CourseChapter]?
    /// 이번 코스에서 틀린 글자 (learning-steps.md 3.9). 칸 빼기 오답으로 고른 っ·ッ·ー도 들어간다(상자에는 넣지 않음).
    var wrong: [String] = []
    /// 안 보고 쓰기에서 가이드를 본 글자 (쓰기 표시).
    var guided: [String] = []
    /// 복습 챕터에 낸 글자. 코스를 끝낼 때 상자를 고친다.
    var reviewKana: [String] = []
    /// 글자 퀴즈에서 처음 확인하는 이번 묶음 글자 (상자 1로 들어간다).
    var newKana: [String] = []
    /// 단어 읽기에 낸 단어 (총정리 단어 고르기, practice-modes.md 9.2).
    var words: [String] = []
    /// 이 코스에서 본 밀린 카드와 옮겨 온 글자 (learning-steps.md 3.8). 끝내면 진도의 대기 목록에서 뺀다.
    var deferredCards: [String] = []
    var carriedKana: [String] = []
    /// 글자 퀴즈의 규칙 글자 d.
    var ruleKana: String?
    /// 안 보고 쓰기에서 엔을 내고 힌트를 연 글자 (docs/content/write-hint.md 4번). 이 코스 안에서 다시 나오면 무료.
    /// 옵셔널로 둔다: 자동 `Codable`이라 기본값 배열로 더하면 이 키가 없는 예전 저장을 읽지 못해 코스 진도가 모두 비워진다.
    var hintedKana: [String]?

    init() {}

    var currentChapterIndex: Int? { chapters?.firstIndex { !$0.isFinished } }
    var isFinished: Bool { chapters.map { $0.allSatisfy(\.isFinished) } ?? false }
    /// 끝내지 않았고 한 항목이라도 했는지 (지도·장면 카드의 "이어서 하기").
    var isStarted: Bool { !completed && (chapters?.contains { $0.isTouched } ?? false) }
}

/// 복습 상자 하나 (learning-steps.md 3.7). 졸업하면 진도에서 뺀다.
struct KanaBox: Codable, Equatable {
    /// 1, 2, 3.
    var box: Int
    /// 기한: 문자 안의 코스 번호. 이 번호 이하의 코스에서 복습 후보가 된다.
    var due: Int
    /// 틀렸거나 가이드를 봐서 상자 1에 들어왔는지 (읽기 복습 고르는 순서 1번).
    var wasWrong = false
    /// 들어온 순서. 같은 등급 안에서 먼저 들어온 것을 먼저 낸다.
    var seq = 0
    /// 쓰기 표시: 안 보고 쓰기에서 가이드를 봤다. 쓰기 코스 복습에서 가이드 없이 쓰면 지운다.
    var writeMark = false
    var markSeq = 0
}

/// 상자 규칙 (learning-steps.md 3.7). 날짜가 아니라 코스 번호로 센다.
enum BoxRules {
    /// 상자에 넣지 않는 칸: 혼자서는 소리가 없거나 앞 소리에 붙는 っ ッ ー (3.7). 장면 틀린 글자 기록에는 남는다.
    static let notBoxed: Set<String> = ["っ", "ッ", "ー"]

    /// 장면 k(1부터)의 첫 코스 번호.
    static func firstCourse(ofScene k: Int) -> Int { 3 * k - 2 }

    /// 통과: 상자 1 → 2(다음 장면 첫 코스), 2 → 3(두 장면 뒤 첫 코스), 3 → 졸업. k는 통과한 코스의 장면 순서.
    static func pass(_ char: String, sceneOrder k: Int, boxes: inout [String: KanaBox]) {
        guard var entry = boxes[char] else { return }
        switch entry.box {
        case 1:
            entry.box = 2
            entry.due = firstCourse(ofScene: k + 1)
        case 2:
            entry.box = 3
            entry.due = firstCourse(ofScene: k + 2)
        default:
            if entry.writeMark {
                // 쓰기 표시는 쓰기 확인이 끝날 때까지 남긴다. 고르는 간격은 졸업한 셈이라 먼 기한으로 둔다.
                entry.due = .max
                boxes[char] = entry
            } else {
                boxes[char] = nil
            }
            return
        }
        entry.wasWrong = false
        boxes[char] = entry
    }

    /// 틀렸거나 가이드를 봄: 상자 1, 기한 다음 코스. 쓰기 표시는 남긴다.
    static func miss(_ char: String, course n: Int, seq: inout Int, boxes: inout [String: KanaBox]) {
        guard !notBoxed.contains(char) else { return }
        seq += 1
        var entry = boxes[char] ?? KanaBox(box: 1, due: n + 1)
        entry.box = 1
        entry.due = n + 1
        entry.wasWrong = true
        entry.seq = seq
        boxes[char] = entry
    }

    /// 새 기본 글자를 글자 퀴즈에서 처음 확인함: 상자 1, 기한 다음 코스. 이미 상자에 있으면 그대로.
    static func enter(_ char: String, course n: Int, seq: inout Int, boxes: inout [String: KanaBox]) {
        guard boxes[char] == nil, !notBoxed.contains(char) else { return }
        seq += 1
        boxes[char] = KanaBox(box: 1, due: n + 1, seq: seq)
    }

    static func mark(_ char: String, seq: inout Int, boxes: inout [String: KanaBox]) {
        guard var entry = boxes[char] else { return }
        seq += 1
        entry.writeMark = true
        entry.markSeq = seq
        boxes[char] = entry
    }

    /// 읽기 코스를 처음 끝냈을 때 한 번에 고친다 (3.7 "상자는 코스를 끝낼 때 한 번에 고친다").
    /// - reviewed: 복습 챕터에 낸 글자. 틀리지 않았으면 통과.
    /// - newKana: 글자 퀴즈에서 처음 확인한 이번 묶음 글자. 틀리지 않았으면 상자 1.
    /// - wrong: 이번 코스에서 틀린 글자. 상자 1.
    static func finishReading(course n: Int, sceneOrder k: Int, reviewed: [String], newKana: [String], wrong: [String],
                              seq: inout Int, boxes: inout [String: KanaBox]) {
        let wrongSet = Set(wrong)
        for char in reviewed where !wrongSet.contains(char) {
            pass(char, sceneOrder: k, boxes: &boxes)
        }
        for char in newKana where !wrongSet.contains(char) {
            enter(char, course: n, seq: &seq, boxes: &boxes)
        }
        for char in wrong {
            miss(char, course: n, seq: &seq, boxes: &boxes)
        }
    }

    /// 쓰기 코스를 처음 끝냈을 때 (3.7).
    /// - reviewed: 쓰기 코스 복습에 낸 글자. 가이드 없이 쓰면 쓰기 표시를 지우고, 기한이 됐으면 통과.
    /// - written: 안 보고 쓰기에 낸 그 장면 글자. 가이드 없이 쓰면 상자 1(첫 확인)일 때만 통과, 기한 전 상자는 그대로.
    /// - guided: 가이드를 본 글자. 상자 1 + 쓰기 표시.
    static func finishWriting(course n: Int, sceneOrder k: Int, reviewed: [String], written: [String], guided: [String],
                              seq: inout Int, boxes: inout [String: KanaBox]) {
        let guidedSet = Set(guided)
        for char in reviewed where !guidedSet.contains(char) {
            guard var entry = boxes[char] else { continue }
            let wasDue = entry.due <= n
            if entry.writeMark {
                entry.writeMark = false
                if entry.due == .max {
                    boxes[char] = nil
                    continue
                }
                boxes[char] = entry
            }
            if wasDue { pass(char, sceneOrder: k, boxes: &boxes) }
        }
        for char in written where !guidedSet.contains(char) {
            if let entry = boxes[char], entry.box == 1, entry.due <= n {
                pass(char, sceneOrder: k, boxes: &boxes)
            }
        }
        for char in guided {
            miss(char, course: n, seq: &seq, boxes: &boxes)
            mark(char, seq: &seq, boxes: &boxes)
        }
    }

    /// 읽기 코스 복습 후보와 고르는 순서 (3.7 표 왼쪽).
    /// 1. 상자 1, 틀렸거나 가이드를 본 글자(먼저 들어온 것 먼저) 2. 상자 1 새 글자 3. 상자 2·3(기한 이른 것 → 상자 2 → 배운 순서).
    static func pickReading(boxes: [String: KanaBox], course n: Int, limit: Int, isEligible: (String) -> Bool,
                            learnOrder: (String) -> Int) -> [String] {
        let due = boxes.filter { $0.value.due <= n && isEligible($0.key) }
        let first = due.filter { $0.value.box == 1 && $0.value.wasWrong }.sorted { $0.value.seq < $1.value.seq }
        let second = due.filter { $0.value.box == 1 && !$0.value.wasWrong }.sorted { $0.value.seq < $1.value.seq }
        let third = due.filter { $0.value.box > 1 }.sorted {
            ($0.value.due, $0.value.box, learnOrder($0.key)) < ($1.value.due, $1.value.box, learnOrder($1.key))
        }
        return Array((first + second + third).map(\.key).prefix(max(0, limit)))
    }

    /// 쓰기 코스 복습 후보와 고르는 순서 (3.7 표 오른쪽). 그 장면 글자는 뺀다. 파생 글자는 1자까지.
    /// 1. 쓰기 표시(먼저 붙은 것 먼저) 2. 기한이 된 상자 1 3. 기한이 된 상자 2·3.
    static func pickWriting(boxes: [String: KanaBox], course n: Int, limit: Int, excluding: Set<String>,
                            isWritable: (String) -> Bool, isDerived: (String) -> Bool,
                            learnOrder: (String) -> Int) -> [String] {
        let usable = boxes.filter { !excluding.contains($0.key) && isWritable($0.key) }
        let marked = usable.filter(\.value.writeMark).sorted { $0.value.markSeq < $1.value.markSeq }
        let due = usable.filter { !$0.value.writeMark && $0.value.due <= n }
        let box1 = due.filter { $0.value.box == 1 }.sorted { $0.value.seq < $1.value.seq }
        let rest = due.filter { $0.value.box > 1 }.sorted {
            ($0.value.due, $0.value.box, learnOrder($0.key)) < ($1.value.due, $1.value.box, learnOrder($1.key))
        }
        var result: [String] = []
        var derivedUsed = false
        for char in (marked + box1 + rest).map(\.key) where result.count < limit {
            if isDerived(char) {
                if derivedUsed { continue }
                derivedUsed = true
            }
            result.append(char)
        }
        return result
    }
}
