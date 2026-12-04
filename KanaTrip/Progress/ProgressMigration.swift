import Foundation

// 저장 형식 옮기기 (docs/content/learning-steps.md 10번, 11.4). SwiftUI에 의존하지 않는다.

enum ProgressMigration {
    /// 2026-11-30 배정 개정으로 끝낸 자리에 새로 들어온 글자 (learning-steps.md 3.8): 이 자리를 끝내고 다음 자리를 아직 안 끝냈으면
    /// 다음 읽기 코스의 새 글자 챕터 맨 앞에서 한 번 본다.
    static let movedIntoCompletedStep: [String: [String]] = ["sushi-a": ["こ"], "station-a": ["ち"]]

    /// 읽은 진도를 지금 버전으로 맞춘다. 버전 5는 옮겨 담고, 그보다 예전은 진도만 비운다(소리 설정, 엔·아이템, 본 카드는 남긴다).
    static func migrated(_ loaded: ProgressState?, library: ContentLibrary) -> ProgressState {
        guard let loaded else { return ProgressState() }
        if loaded.version == ProgressState.currentVersion { return loaded }
        if loaded.version == 5 { return fromVersion5(loaded, library: library) }
        var fresh = ProgressState()
        fresh.soundOn = loaded.soundOn
        fresh.seenRuleCards = loaded.seenRuleCards
        fresh.rewards = loaded.rewards
        return fresh
    }

    /// 버전 5 → 6 (learning-steps.md 10번 표).
    static func fromVersion5(_ old: ProgressState, library: ContentLibrary) -> ProgressState {
        var state = ProgressState()
        state.soundOn = old.soundOn
        state.rewards = old.rewards
        state.wrongKana = old.wrongKana
        state.seenRuleCards = old.seenRuleCards
        state.practice = old.practice

        // 코스 완료: 읽기 a·b는 id가 같다. `-quiz` 완료 = 쓰기 코스 완료. 진행 중이던 코스는 항목 진행을 버린다.
        for course in library.courses {
            let legacyID = course.isWriting ? TripCourse.legacyQuizID(sceneID: course.sceneID) : course.id
            if old.legacySessions[legacyID]?.completed == true {
                var done = CourseProgress()
                done.completed = true
                state.courses[course.id] = done
            }
        }
        // 같은 코스에 100엔을 두 번 주지 않는다: `-quiz` 지급 키가 있으면 `-write`도 받은 것으로 본다.
        for scene in library.scenes {
            let quizKey = RewardRules.sessionKey(TripCourse.legacyQuizID(sceneID: scene.id))
            let writeKey = RewardRules.sessionKey(TripCourse.writeID(sceneID: scene.id))
            if state.rewards.paid.contains(quizKey), !state.rewards.paid.contains(writeKey) {
                state.rewards.paid.append(writeKey)
            }
        }
        let isDone = { (id: String) in state.courses[id]?.completed == true }

        for script in library.scripts {
            let courses = library.courses(script)
            let scenes = library.scenes(script)
            let nextCourse = courses.first { !isDone($0.id) }?.courseNumber ?? courses.count + 1
            let nextReading = courses.first { !isDone($0.id) && !$0.isWriting }?.courseNumber ?? courses.count + 1
            // 완료한 장면의 글자: 가장 최근 장면 = 상자 2, 그 앞 장면 = 상자 3, 기한 = 다음에 시작하는 읽기 코스. 더 앞은 졸업.
            let completed = scenes.filter { scene in library.courses(in: scene).allSatisfy { isDone($0.id) } }
            for (offset, scene) in completed.suffix(2).reversed().enumerated() {
                for char in scene.kana {
                    state.boxSeq += 1
                    state.boxes[char] = KanaBox(box: offset == 0 ? 2 : 3, due: nextReading, seq: state.boxSeq)
                }
            }
            // 진행 중인 장면: a만 완료 → a 글자 상자 1. b까지 완료 → a 글자 상자 2(기한 다음 장면), b 글자 상자 1.
            if let scene = scenes.first(where: { !completed.map(\.id).contains($0.id) }), let a = scene.steps.first,
               isDone(a.id) {
                let bDone = scene.steps.dropFirst().allSatisfy { isDone($0.id) }
                for char in a.kana {
                    state.boxSeq += 1
                    state.boxes[char] = bDone
                        ? KanaBox(box: 2, due: BoxRules.firstCourse(ofScene: scene.order + 1), seq: state.boxSeq)
                        : KanaBox(box: 1, due: nextCourse, seq: state.boxSeq)
                }
                if bDone {
                    for step in scene.steps.dropFirst() {
                        for char in step.kana {
                            state.boxSeq += 1
                            state.boxes[char] = KanaBox(box: 1, due: nextCourse, seq: state.boxSeq)
                        }
                    }
                }
            }
            // 복습 대기 목록: 모두 상자 1, 기한 = 다음에 시작하는 코스. 틀렸던 글자라 먼저 본다.
            for (char, _) in old.legacyReviewQueue.sorted(by: { $0.value < $1.value }) where KanaScript.of(char) == script {
                guard !BoxRules.notBoxed.contains(char) else { continue }
                state.boxSeq += 1
                var entry = state.boxes[char] ?? KanaBox(box: 1, due: nextCourse)
                entry.box = 1
                entry.due = nextCourse
                entry.wasWrong = true
                entry.seq = state.boxSeq
                state.boxes[char] = entry
            }
        }
        // 진행 중이던 쓰기 자리(종합 퀴즈)의 틀린 글자: 상자 1 (10번 표).
        for course in library.courses where course.isWriting && !isDone(course.id) {
            let wrong = old.legacySessions[TripCourse.legacyQuizID(sceneID: course.sceneID)]?.quizWrong ?? []
            for char in wrong where !BoxRules.notBoxed.contains(char) {
                state.boxSeq += 1
                var entry = state.boxes[char] ?? KanaBox(box: 1, due: course.courseNumber)
                entry.box = 1
                entry.due = min(entry.due, course.courseNumber)
                entry.wasWrong = true
                entry.seq = state.boxSeq
                state.boxes[char] = entry
            }
        }
        // 끝낸 자리로 옮겨 온 글자 (3.8).
        for (stepID, kana) in movedIntoCompletedStep {
            guard isDone(stepID), let step = library.step(id: stepID), let next = library.step(after: step), !isDone(next.id) else {
                continue
            }
            state.carriedKana += kana.filter { !state.carriedKana.contains($0) }
        }
        // 단어 읽기에 나온 단어의 시작값: 끝낸 읽기 코스의 단어 읽기 단어 (practice-modes.md 9.2).
        let builder = CourseBuilder(library: library)
        for step in library.steps where isDone(step.id) {
            for word in builder.readingWords(step: step) where !state.shownWords.contains(word.text) {
                state.shownWords.append(word.text)
            }
        }
        return state
    }
}
