#if DEBUG || TESTFLIGHT_MENU
import SwiftUI

// 메모리 진도와 코스 건너뛰기. 디버그 실행 인자와 시험용 메뉴(App/TestBuild.swift)가 같이 쓴다.
// 진도는 메모리에만 두어 기기의 progress.json을 읽거나 쓰지 않는다.

final class DebugMemoryStorage: ProgressStorage {
    private var state: ProgressState?
    func load() -> ProgressState? { state }
    func save(_ state: ProgressState) { self.state = state }
}

/// 코스를 다 맞힌 것으로 끝낸다(지도의 "개발용: 지금 칸 끝내기", `-mapDebugCompleted`). 상자와 엔도 진짜 완료처럼 고친다.
enum DebugCourse {
    @discardableResult
    static func complete(_ course: TripCourse, store: ProgressStore, library: ContentLibrary = .shared) -> RewardGrant {
        let run = CourseRun(course: course, store: store, library: library)
        var rng = SeededGenerator(seed: UInt64(course.globalIndex + 1))
        run.prepare(using: &rng)
        advance(run, toChapter: nil, item: 0)
        return run.complete()
    }

    /// 챕터 `kind`의 `item`번째 항목 앞까지 다 맞힌 것으로 진행한다. `kind`가 nil이면 끝까지.
    static func advance(_ run: CourseRun, toChapter kind: ChapterKind?, item: Int) {
        while let index = run.currentChapterIndex {
            let chapter = run.chapters[index]
            let target = chapter.kind == kind
            if target && chapter.done >= item { return }
            if chapter.isScored {
                run.answer(chapter: index, correct: true, wrongKana: nil)
            } else {
                run.finishItem(chapter: index)
            }
        }
    }

    /// 코스의 마지막 챕터 마지막 항목 앞까지 다 맞힌 것으로 진행한다(시험용 메뉴의 "장면 완료 실제 흐름").
    static func advanceToLastItem(_ run: CourseRun) {
        while let index = run.currentChapterIndex {
            let chapter = run.chapters[index]
            if index == run.chapters.count - 1 && chapter.done >= chapter.total - 1 { return }
            if chapter.isScored {
                run.answer(chapter: index, correct: true, wrongKana: nil)
            } else {
                run.finishItem(chapter: index)
            }
        }
    }
}

/// 장면 완료(C2) 미리 보기의 재료: 그 장면까지의 코스를 메모리 진도로 모두 끝내고, 마지막 코스의 지급 결과를 돌려준다.
enum SceneDoneFixture {
    static func make(sceneID: String, library: ContentLibrary = .shared) -> (store: ProgressStore, scene: TripScene?, grant: RewardGrant) {
        let store = ProgressStore(storage: DebugMemoryStorage())
        let scene = library.scene(id: sceneID)
        var grant = RewardGrant()
        if let scene {
            let last = library.courses(in: scene).last?.globalIndex ?? -1
            for course in library.courses where course.globalIndex <= last {
                grant = DebugCourse.complete(course, store: store, library: library)
            }
        }
        return (store, scene, grant)
    }
}
#endif

#if DEBUG
// 디버그 빌드 전용 실행 인자. 화면 검수 스크린샷을 찍으려고 둔다(릴리스 빌드에는 들어가지 않는다).

extension DebugCourse {
    /// `-debugCourse <코스 id> [-debugChapter <챕터 종류> [-debugItem <번호>]]`: 그 코스 앞의 코스를 메모리 진도로 끝내고,
    /// 그 코스를 지정한 챕터의 항목 앞까지 진행한 뒤 띄운다.
    ///   xcrun simctl launch <기기> com.carrotlab.kanatrip -debugCourse soba-a -debugChapter rules
    static var courseID: String? { value("-debugCourse") }
    static var chapter: ChapterKind? { value("-debugChapter").flatMap(ChapterKind.init(rawValue:)) }
    static var item: Int { value("-debugItem").flatMap(Int.init) ?? 0 }
    /// `-debugCoins <엔>`: 앞 코스를 끝낸 뒤 가진 엔을 이 값으로 정한다(힌트 보기 확인용, write-hint.md).
    static var coins: Int? { value("-debugCoins").flatMap(Int.init) }
    /// `-debugSeed <n>`: 그 코스의 문항 순서를 고정한다. 정한 챕터의 문항 글자를 콘솔에 찍는다(`-debugItem` 고르기용).
    static var seed: UInt64? { value("-debugSeed").flatMap(UInt64.init) }

    private static func value(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let at = args.firstIndex(of: name), at + 1 < args.count else { return nil }
        return args[at + 1]
    }
}

struct DebugCoursePreview: View {
    @State private var store: ProgressStore
    private let course: TripCourse?
    @State private var closed = false

    init(courseID: String, library: ContentLibrary = .shared) {
        let store = ProgressStore(storage: DebugMemoryStorage())
        let course = library.course(id: courseID)
        if let course {
            for earlier in library.courses where earlier.globalIndex < course.globalIndex {
                DebugCourse.complete(earlier, store: store, library: library)
            }
            if let coins = DebugCourse.coins { store.debugSetCoins(coins) }
            if let kind = DebugCourse.chapter {
                let run = CourseRun(course: course, store: store, library: library)
                if let seed = DebugCourse.seed {
                    var rng = SeededGenerator(seed: seed)
                    run.prepare(using: &rng)
                } else {
                    run.prepare()
                }
                if let part = run.chapters.first(where: { $0.kind == kind })?.quiz {
                    print("debugCourse \(kind) items:", part.items.compactMap { $0.kana ?? $0.word }.joined(separator: " "))
                }
                DebugCourse.advance(run, toChapter: kind, item: DebugCourse.item)
            }
        }
        _store = State(initialValue: store)
        self.course = course
        SkinStore.shared.progress = store
    }

    var body: some View {
        if closed {
            // 닫기를 누르면 같은 메모리 진도로 홈을 보인다(실제 앱에서 지도로 돌아가는 것과 같게).
            HomeView().environment(store)
        } else if let course {
            CourseView(initialCourse: course, onClose: { closed = true }, onCustomize: { closed = true })
                .environment(store)
        } else {
            Text("코스 id가 없다")
        }
    }
}

/// `-debugSceneDone <장면 id>`: 그 장면의 쓰기 코스를 방금 처음 끝낸 C2 화면 (home-backdrop.md 6.6의 05 스크린샷용,
/// scene-done-split.md의 두 장 스크린샷용). 앞 코스는 메모리 진도로 모두 끝낸다.
///   -debugSceneDonePage 2          2장(받은 것)부터 띄운다. 받은 것이 없으면 1장.
///   -debugSceneDoneEmpty           받은 것이 없는 경우(7.2): 1장 주 버튼이 "지도로 돌아가기"
///   xcrun simctl launch <기기> com.carrotlab.kanatrip -debugSceneDone ryokan -debugSceneDoneEmpty
enum DebugSceneDone {
    static var sceneID: String? { value("-debugSceneDone") }
    static var startsWithRewards: Bool { value("-debugSceneDonePage") == "2" }
    static var empty: Bool { ProcessInfo.processInfo.arguments.contains("-debugSceneDoneEmpty") }

    private static func value(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let at = args.firstIndex(of: name), at + 1 < args.count else { return nil }
        return args[at + 1]
    }
}

struct DebugSceneDonePreview: View {
    @State private var store: ProgressStore
    private let scene: TripScene?
    private let grant: RewardGrant
    @State private var closed = false

    init(sceneID: String, library: ContentLibrary = .shared) {
        let (store, scene, grant) = SceneDoneFixture.make(sceneID: sceneID, library: library)
        _store = State(initialValue: store)
        self.scene = scene
        self.grant = DebugSceneDone.empty ? RewardGrant(balance: grant.balance) : grant
        SkinStore.shared.progress = store
    }

    var body: some View {
        if closed {
            // 닫으면 같은 메모리 진도로 홈을 보인다(실제 앱에서 지도로 돌아가는 것과 같게).
            HomeView().environment(store)
        } else if let scene {
            SceneDoneFlow(scene: scene, grant: grant, onClose: { closed = true },
                          startsWithRewards: DebugSceneDone.startsWithRewards)
                .environment(store)
        } else {
            Text("장면 id가 없다")
        }
    }
}
#endif
