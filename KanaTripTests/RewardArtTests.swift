import Testing
import UIKit
@testable import KanaTrip

/// 아이템 그림 두 가지(착용·소개)의 이름과 연결 (이슈 #14).
@Suite("아이템 그림")
@MainActor
struct RewardArtTests {
    private let catalog = RewardCatalog.bundled(hiraganaScenes: ContentLibrary.shared.scenes.map { ($0.id, []) })

    @Test func artNames() {
        let item = RewardItem(id: "tamago", slot: .top, kana: "たまご", nameKo: "달걀말이", sceneID: "sushi",
                              isDefault: false, price: 300)
        #expect(item.wornArtName == "Item-tamago")
        #expect(item.introArtName == "ItemThumb-tamago")
        #expect(RewardItem.wornArtName(id: "tamago") == item.wornArtName)
    }

    /// 데이터의 모든 아이템이 소개 그림을 찾는다. 밥이 아닌 아이템은 착용 그림도 찾는다(밥은 본체 색이라 없음).
    @Test func everyItemHasIntroArt() {
        #expect(!catalog.items.isEmpty)
        for item in catalog.items {
            #expect(UIImage(named: item.introArtName) != nil, "\(item.introArtName)")
            if item.slot != .rice {
                #expect(UIImage(named: item.wornArtName) != nil, "\(item.wornArtName)")
            }
        }
    }

    /// 가운데 맞춤은 투명한 가장자리를 잘라 낸 그림을 준다. 꾸미기 칸은 소개 그림을 그대로 쓴다.
    @Test func centeredIntroIsTrimmed() throws {
        let item = try #require(catalog.item(id: "tamago"))
        let slotView = try #require(RewardArt.introImage(for: item, framing: .slotView))
        let centered = try #require(RewardArt.introImage(for: item, framing: .centered))
        #expect(slotView.size == UIImage(named: item.introArtName)?.size)
        #expect(centered.size.width < slotView.size.width)
        #expect(centered.size.height < slotView.size.height)
    }
}
