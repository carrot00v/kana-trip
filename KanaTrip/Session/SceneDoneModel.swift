import Foundation

// C2 장면 완료 두 장의 값 (docs/design/scene-done-split.md). SwiftUI에 의존하지 않아 단위 테스트로 확인한다.

/// 1장 진행 줄 "히라가나 46자 중 12자" (4.2, completion-polish.md 3.3).
/// 총 = 같은 문자 장면들의 새 글자 합(46을 박지 않고 데이터에서 센다), 누적 = 앞 장면들 + 이 장면의 새 글자, 지난 값 = 앞 장면들.
struct SceneProgress: Equatable {
    /// 문자 이름("히라가나", "가타카나").
    let script: String
    let total: Int
    /// 이 장면 전까지의 누적. 막대가 이 값에서 시작한다.
    let before: Int
    /// 이 장면까지의 누적.
    let count: Int

    /// 문자의 마지막 장면(누적 = 총): "… 모두".
    var isComplete: Bool { total > 0 && count >= total }

    var text: String {
        isComplete ? L.sceneProgressAll(script: script, total: total) : L.sceneProgress(script: script, total: total, count: count)
    }

    var fillBefore: Double { total > 0 ? min(1, Double(before) / Double(total)) : 0 }
    var fill: Double { total > 0 ? min(1, Double(count) / Double(total)) : 0 }
}

extension ContentLibrary {
    func sceneProgress(for scene: TripScene) -> SceneProgress {
        let total = Set(scenes(scene.script).flatMap(\.kana)).count
        let before = kana(before: scene)
        return SceneProgress(script: title(of: scene.script), total: total, before: before.count,
                             count: before.union(scene.kana).count)
    }

    /// 문자의 마지막 장면인지(다음 장면이 없거나 다른 문자). 말풍선이 "연습에서 또 봐요"가 된다 (4.2).
    func isLastScene(ofScript scene: TripScene) -> Bool {
        self.scene(after: scene)?.script != scene.script
    }

    /// 말풍선에 넣을 헷갈린 글자: 상자에 넣지 않는 글자(っ ッ ー)를 빼고 데이터 순서(글자를 새로 배우는 순서)로 (4.2).
    /// 데이터에 없는 글자(탁음 등)는 원래 순서대로 뒤에 둔다. 같은 글자는 한 번만.
    func sceneConfused(_ wrong: [String]) -> [String] {
        let order = Dictionary(steps.flatMap(\.kana).enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        return wrong.enumerated()
            .filter { !BoxRules.notBoxed.contains($0.element) && seen.insert($0.element).inserted }
            .sorted { (order[$0.element] ?? Int.max, $0.offset) < (order[$1.element] ?? Int.max, $1.offset) }
            .map(\.element)
    }
}

/// 2장 "받은 것"에 보일 것 (5.2, 5.3, 7.2).
struct SceneRewardsSummary: Equatable {
    /// 받은 엔(마일스톤 포함). 0이면 동전·받은 엔 문구·마일스톤 줄이 없다.
    let coins: Int
    let milestoneCoins: Int
    /// 이번에 열린 이 장면의 아이템. 데이터 순서.
    let itemIDs: [String]
    /// 16장면 완료로 받은 아이템 수. 0보다 크면 머리 문구가 "남은 아이템 {n}개를 모두 받았어요"다.
    let grantedCount: Int
    /// 이번에 열린 홈 바탕.
    let backdropID: String?

    init(coins: Int, milestoneCoins: Int, itemIDs: [String], grantedCount: Int, backdropID: String?) {
        self.coins = coins
        self.milestoneCoins = milestoneCoins
        self.itemIDs = itemIDs
        self.grantedCount = grantedCount
        self.backdropID = backdropID
    }

    /// - Parameters:
    ///   - sceneItemIDs: 그 장면의 아이템(팔지 않는 슬롯을 뺀 것). 이번에 열린 것만 남긴다.
    ///   - sceneBackdropID: 그 장면을 끝내면 열리는 홈 바탕. 이번에 장면이 처음 끝났을 때만 보인다.
    init(grant: RewardGrant, sceneID: String, sceneItemIDs: [String], sceneBackdropID: String?) {
        let unlocked = Set(grant.unlockedItemIDs)
        self.init(coins: grant.coins, milestoneCoins: grant.milestoneCoins,
                  itemIDs: sceneItemIDs.filter(unlocked.contains), grantedCount: grant.grantedItemIDs.count,
                  backdropID: grant.unlockedSceneIDs.contains(sceneID) ? sceneBackdropID : nil)
    }

    /// 열린 것 묶음(머리 + 썸네일)이 있는지.
    var hasUnlocks: Bool { !itemIDs.isEmpty || backdropID != nil || grantedCount > 0 }

    /// 받은 것이 없어 2장을 건너뛴다 (7.2). 1장 주 버튼이 "지도로 돌아가기"가 된다.
    var isEmpty: Bool { coins == 0 && !hasUnlocks }

    /// 아이템 머리 (5.2의 4번). 열린 것이 없으면 nil.
    var header: String? {
        guard hasUnlocks else { return nil }
        if grantedCount > 0 { return L.itemsGranted(grantedCount) }
        guard backdropID != nil else { return L.itemsUnlocked(itemIDs.count) }
        return itemIDs.isEmpty ? L.backdropUnlocked : L.itemsAndBackdropUnlocked(itemIDs.count)
    }

    /// 받은 엔 묶음의 VoiceOver 레이블 (5.4): "100엔을 받았어요" / ", 히라가나를 모두 끝내서 600엔을 더 받았어요".
    var coinsLabel: String? {
        guard coins > 0 else { return nil }
        let received = L.coinsReceived(coins)
        return milestoneCoins > 0 ? "\(received), \(L.hiraganaMilestone(milestoneCoins))" : received
    }
}
