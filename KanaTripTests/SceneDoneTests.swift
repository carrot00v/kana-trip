import Foundation
import Testing
@testable import KanaTrip

/// C2 장면 완료 두 장의 값 (docs/design/scene-done-split.md 4.2, 5.3, 7.2).
@Suite("장면 완료 두 장")
struct SceneDoneTests {
    let library = ContentLibrary.shared

    // MARK: 1장 진행 줄

    /// completion-polish.md 3.3의 장면별 값. 분모는 데이터에서 센다.
    @Test func progressPerScene() {
        let expected: [KanaScript: [Int]] = [
            .hiragana: [6, 12, 18, 23, 29, 35, 40, 46],
            .katakana: [6, 12, 18, 24, 29, 35, 41, 46],
        ]
        for (script, counts) in expected {
            let scenes = library.scenes(script)
            #expect(scenes.count == counts.count)
            var previous = 0
            for (scene, count) in zip(scenes, counts) {
                let progress = library.sceneProgress(for: scene)
                #expect(progress.total == Set(scenes.flatMap(\.kana)).count)
                #expect(progress.total == 46)
                #expect(progress.count == count, "\(scene.id)")
                #expect(progress.before == previous, "\(scene.id)")
                #expect(progress.isComplete == (count == 46))
                #expect(progress.fillBefore < progress.fill)
                previous = count
            }
        }
    }

    @Test func progressText() throws {
        let sushi = try #require(library.scene(id: "sushi"))
        #expect(library.sceneProgress(for: sushi).text == "히라가나 46자 중 6자")
        let lastHiragana = try #require(library.scenes(.hiragana).last)
        #expect(library.sceneProgress(for: lastHiragana).text == "히라가나 46자 모두")
        #expect(library.sceneProgress(for: lastHiragana).fill == 1)
        let lastKatakana = try #require(library.scenes(.katakana).last)
        #expect(library.sceneProgress(for: lastKatakana).text == "가타카나 46자 모두")
        let firstKatakana = try #require(library.scenes(.katakana).first)
        // 가타카나 첫 장면은 히라가나를 세지 않는다.
        #expect(library.sceneProgress(for: firstKatakana).before == 0)
    }

    @Test func emptyProgressDoesNotDivideByZero() {
        let progress = SceneProgress(script: "히라가나", total: 0, before: 0, count: 0)
        #expect(progress.fill == 0 && progress.fillBefore == 0 && !progress.isComplete)
    }

    // MARK: 1장 말풍선

    @Test func lastSceneOfScript() throws {
        let hiragana = library.scenes(.hiragana), katakana = library.scenes(.katakana)
        #expect(!library.isLastScene(ofScript: try #require(hiragana.first)))
        #expect(library.isLastScene(ofScript: try #require(hiragana.last)))
        #expect(library.isLastScene(ofScript: try #require(katakana.last)))
    }

    /// 상자에 넣지 않는 글자를 빼고, 글자를 새로 배우는 순서로, 한 번씩.
    @Test func confusedKanaOrder() throws {
        let sushi = try #require(library.scene(id: "sushi"))
        let reversed = Array(sushi.kana.reversed())
        #expect(library.sceneConfused(reversed + ["っ", reversed[0]]) == sushi.kana)
        // 데이터에 없는 글자(탁음)는 원래 순서대로 뒤에.
        #expect(library.sceneConfused(["ぱ", sushi.kana[1], "ご", sushi.kana[0]]) == [sushi.kana[0], sushi.kana[1], "ぱ", "ご"])
        #expect(library.sceneConfused(["っ", "ー"]).isEmpty)
    }

    // MARK: 2장과 건너뛰기

    @Test func emptyGrantSkipsRewardsPage() {
        let summary = SceneRewardsSummary(grant: RewardGrant(balance: 300), sceneID: "sushi",
                                          sceneItemIDs: ["noren", "tamago"], sceneBackdropID: "sushi")
        #expect(summary.isEmpty)
        #expect(summary.header == nil && summary.coinsLabel == nil)
    }

    @Test func coinsOnly() {
        let summary = SceneRewardsSummary(grant: RewardGrant(coins: 100, balance: 100), sceneID: "x",
                                          sceneItemIDs: [], sceneBackdropID: nil)
        #expect(!summary.isEmpty)
        #expect(!summary.hasUnlocks && summary.header == nil)
        #expect(summary.coinsLabel == "100엔을 받았어요")
    }

    @Test func headers() {
        var grant = RewardGrant(coins: 100, unlockedItemIDs: ["noren", "tamago"], balance: 100)
        grant.unlockedSceneIDs = ["sushi"]
        let items = SceneRewardsSummary(grant: grant, sceneID: "sushi", sceneItemIDs: ["noren", "tamago"], sceneBackdropID: nil)
        #expect(items.header == "새 아이템 2개가 열렸어요")
        let withBackdrop = SceneRewardsSummary(grant: grant, sceneID: "sushi", sceneItemIDs: ["noren", "tamago"],
                                               sceneBackdropID: "sushi")
        #expect(withBackdrop.header == "새 아이템 2개와 홈 바탕이 열렸어요")
        let backdropOnly = SceneRewardsSummary(grant: grant, sceneID: "sushi", sceneItemIDs: [], sceneBackdropID: "sushi")
        #expect(backdropOnly.header == "홈 바탕이 열렸어요")
        grant.grantedItemIDs = Array(repeating: "x", count: 9)
        let granted = SceneRewardsSummary(grant: grant, sceneID: "sushi", sceneItemIDs: ["noren", "tamago"], sceneBackdropID: nil)
        #expect(granted.header == "남은 아이템 9개를 모두 받았어요")
        #expect(granted.itemIDs == ["noren", "tamago"])
    }

    /// 장면이 이번에 처음 끝나지 않았으면(진도 이전으로 이미 받은 기록) 홈 바탕·아이템을 다시 알리지 않는다.
    @Test func backdropOnlyWhenSceneUnlockedNow() {
        let grant = RewardGrant(coins: 0, unlockedItemIDs: [], balance: 500)
        let summary = SceneRewardsSummary(grant: grant, sceneID: "sushi", sceneItemIDs: ["noren"], sceneBackdropID: "sushi")
        #expect(summary.backdropID == nil && summary.itemIDs.isEmpty)
        #expect(summary.isEmpty)
    }

    @Test func milestoneLabel() {
        let summary = SceneRewardsSummary(coins: 700, milestoneCoins: 600, itemIDs: [], grantedCount: 0, backdropID: nil)
        #expect(summary.coinsLabel == "700엔을 받았어요, 히라가나를 모두 끝내서 600엔을 더 받았어요")
    }

    /// 실제 진도: 스시집 쓰기 코스를 처음 끝내면 2장이 있고, 히라가나 마지막 장면에서 마일스톤, 다시 정산하면 받은 것이 없다.
    @Test func realProgress() throws {
        let store = ProgressStore(storage: DebugMemoryStorage())
        let sushi = try #require(library.scene(id: "sushi"))
        var grant = RewardGrant()
        for course in library.courses(in: sushi) { grant = DebugCourse.complete(course, store: store) }
        #expect(grant.unlockedSceneIDs == ["sushi"])
        let sceneItems = store.rewardCatalog.items(forScene: "sushi").map(\.id)
        let summary = SceneRewardsSummary(grant: grant, sceneID: "sushi", sceneItemIDs: sceneItems, sceneBackdropID: "sushi")
        #expect(summary.coins == 100 && summary.milestoneCoins == 0)
        #expect(summary.itemIDs == sceneItems)
        #expect(summary.backdropID == "sushi")
        #expect(!summary.isEmpty)

        let lastHiragana = try #require(library.scenes(.hiragana).last)
        for course in library.courses where course.globalIndex <= library.courses(in: lastHiragana).last!.globalIndex
            && !store.isCompleted(course) {
            grant = DebugCourse.complete(course, store: store)
        }
        #expect(grant.milestoneCoins == RewardRules.hiraganaMilestoneCoins)
        #expect(grant.coins == 100 + RewardRules.hiraganaMilestoneCoins)
    }
}
