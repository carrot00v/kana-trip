import Testing
@testable import KanaTrip

@Suite("시험용 메뉴")
@MainActor
struct TestMenuTests {
    @Test func itemIDsAreUnique() {
        let ids = TestMenuItem.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(TestMenuItem.all.allSatisfy { !$0.title.isEmpty && !$0.checks.isEmpty })
    }

    /// 실행 중 판단: AppTransaction 답이 먼저, 실패했을 때만 영수증 이름.
    @Test func gate() {
        // App Store 프로덕션은 영수증과 상관없이 숨김.
        #expect(!TestMenuGate.shows(.verified(production: true), receiptName: "sandboxReceipt"))
        #expect(!TestMenuGate.shows(.verified(production: true), receiptName: "receipt"))
        #expect(!TestMenuGate.shows(.unverified(production: true), receiptName: "sandboxReceipt"))
        // TestFlight(sandbox)·Xcode는 보임.
        #expect(TestMenuGate.shows(.verified(production: false), receiptName: nil))
        // 실패 + sandboxReceipt → 보임.
        #expect(TestMenuGate.shows(.failed, receiptName: "sandboxReceipt"))
        #expect(TestMenuGate.shows(.unverified(production: false), receiptName: "sandboxReceipt"))
        // 실패 + receipt → 숨김.
        #expect(!TestMenuGate.shows(.failed, receiptName: "receipt"))
        #expect(!TestMenuGate.shows(.unverified(production: false), receiptName: "receipt"))
        // 실패 + 영수증 없음 → 숨김.
        #expect(!TestMenuGate.shows(.failed, receiptName: nil))
        #expect(!TestMenuGate.shows(.unverified(production: false), receiptName: nil))
    }

    /// 장면 완료 실제 흐름: 스시집 쓰기 코스가 마지막 문항 하나만 남고, 그 문항을 맞히면 장면이 끝난다.
    @Test func sceneDoneFlowStopsBeforeLastItem() throws {
        let library = ContentLibrary.shared
        let (store, shown) = try #require(SceneDoneFlowTestScreen.make(sceneID: "sushi"))
        let sushi = try #require(library.scene(id: "sushi"))
        let last = try #require(library.courses(in: sushi).last)
        #expect(shown == last.id)
        #expect(store.isInProgress(last))
        #expect(!store.isSceneCompleted(sushi))

        let run = CourseRun(course: last, store: store)
        let index = try #require(run.currentChapterIndex)
        #expect(index == run.chapters.count - 1)
        #expect(run.chapters[index].total - run.chapters[index].done == 1)
        run.answer(chapter: index, correct: true, wrongKana: nil)
        #expect(run.currentChapterIndex == nil)
        let grant = run.complete()
        #expect(store.isSceneCompleted(sushi))
        #expect(grant.unlockedSceneIDs.contains("sushi"))
    }
}
