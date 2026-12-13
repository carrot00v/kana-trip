import SwiftUI

@main
struct KanaTripApp: App {
    @State private var store = KanaTripApp.makeStore()

    init() {
        AppStyle.configureNavigationBar()
        #if DEBUG
        DebugAXDump.startIfEnabled()
        #endif
    }

    private static func makeStore() -> ProgressStore {
        let store = makeProgressStore()
        // 스킨은 저장된 착용 상태에서 나온다 (app-skin.md 8.2).
        SkinStore.shared.progress = store
        return store
    }

    private static func makeProgressStore() -> ProgressStore {
        #if DEBUG
        if let n = MapDebug.completedCount {
            let store = MapDebugProgress.store(completed: n)
            // 메모리 진도에서는 그 색을 저장 상태에 쓴다. 꾸미기 화면에서 다른 칸을 눌러 볼 수 있다.
            if let id = SkinDebug.skinID, let skin = SkinCatalog.shared.skin(idOrItemID: id) {
                store.setSkin(skin.id)
            }
            // 메모리 진도에서는 풍경도 저장 상태에 쓴다(K에서 쓰는 중으로 보인다). 열림과 상관없이 홈에 깔리게 디버그 값도 둔다.
            if let id = BackdropDebug.backdropID {
                store.setBackdrop(id)
                SkinStore.shared.debugBackdropID = id
            }
            return store
        }
        if let id = SkinDebug.skinID { SkinStore.shared.debugSkinID = id }
        if let id = BackdropDebug.backdropID { SkinStore.shared.debugBackdropID = id }
        #endif
        return ProgressStore()
    }

    #if DEBUG
    /// 디버그 인자로 바로 띄운 화면에서 닫기를 누르면 홈으로 간다.
    @State private var debugClosed = false
    #endif

    var body: some Scene {
        WindowGroup {
            ScreenClassReader {
                #if DEBUG
                if DebugSpeech.enabled && !debugClosed {
                    SpeechTrialView(onClose: { debugClosed = true }).appStyle()
                } else if DebugGiri.enabled {
                    DebugGiriPreview().appStyle()
                } else if let route = DebugPractice.route, !debugClosed {
                    PracticeSessionView(route: route, onClose: { debugClosed = true })
                        .environment(store)
                        .appStyle()
                } else if let courseID = DebugCourse.courseID {
                    DebugCoursePreview(courseID: courseID).appStyle()
                } else if let sceneID = DebugSceneDone.sceneID {
                    DebugSceneDonePreview(sceneID: sceneID).appStyle()
                } else if let canvas = MapDebug.canvas {
                    // 작은 화면 확인: 상태 바 20pt를 흉내 낸 띠 아래에 W×H 틀로 그린다.
                    VStack(spacing: 0) {
                        Color.black.frame(height: 20)
                        HomeView()
                            .environment(store)
                            .appStyle()
                            .environment(\.isSmallScreen, canvas.height < ScreenClassReader<EmptyView>.smallScreenHeight)
                    }
                    .frame(width: canvas.width, height: canvas.height)
                    .clipped()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.gray.opacity(0.4))
                } else {
                    HomeView()
                        .environment(store)
                        .appStyle()
                }
                #else
                HomeView()
                    .environment(store)
                    .appStyle()
                #endif
            }
        }
    }
}

#if DEBUG
/// `-mapDebugCompleted N`: 앞에서부터 N개 코스를 다 맞힌 것으로 끝낸 진도를 메모리에만 만든다(저장 파일을 건드리지 않음).
///   -mapDebugAdvance <챕터 종류> [-debugItem <번호>] [-debugSeed <n>]
///       N+1번째 코스(다음 코스)를 그 챕터의 항목 앞까지 다 맞힌 것으로 진행해 둔다. 홈은 그대로 뜨고,
///       시작 버튼으로 코스를 열면 그 자리부터 이어 한다(장면 완료 C2 → 지도 연출을 실제 경로로 보려고 둔다).
///       예: -mapDebugCompleted 2 -mapDebugAdvance recall -debugItem 5   스시집 쓰기 코스의 마지막 안 보고 쓰기 앞
enum MapDebugProgress {
    static func store(completed n: Int) -> ProgressStore {
        let store = ProgressStore(storage: DebugMemoryStorage())
        let courses = ContentLibrary.shared.courses
        for course in courses.prefix(max(0, n)) {
            DebugCourse.complete(course, store: store)
        }
        if let kind = advanceChapter, courses.indices.contains(n) {
            let run = CourseRun(course: courses[n], store: store)
            if let seed = DebugCourse.seed {
                var rng = SeededGenerator(seed: seed)
                run.prepare(using: &rng)
            } else {
                run.prepare()
            }
            if let part = run.chapters.first(where: { $0.kind == kind })?.quiz {
                print("mapDebugAdvance \(courses[n].id) \(kind) items:", part.items.compactMap { $0.kana ?? $0.word }.joined(separator: " "))
            }
            DebugCourse.advance(run, toChapter: kind, item: DebugCourse.item)
        }
        return store
    }

    private static var advanceChapter: ChapterKind? {
        let args = ProcessInfo.processInfo.arguments
        guard let at = args.firstIndex(of: "-mapDebugAdvance"), at + 1 < args.count else { return nil }
        return ChapterKind(rawValue: args[at + 1])
    }
}
#endif
