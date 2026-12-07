import UIKit

/// 장면 하나의 그림 (docs/design/scene-art/brief.md 7번, home-map.md R2.3·12.5). 장면 id로 에셋 이름을 정한다.
/// 이름 규칙은 여기에만 둔다 (docs/dev/structure.md).
/// - 장면 썸네일: `SceneThumb-{id}`, 그림이 아직 없는 장면의 대체 그림 `SceneThumb-placeholder`(여행 가방)
/// - 지도 건물: `map_building_{id}`
///
/// 홈 바탕 풍경은 꾸미기 아이템이라 따로 둔다: `Backdrop`(Skin/BackdropModel.swift)이 `sceneID`로 장면을 가리키고
/// 에셋 이름(`Backdrop-{id}`, `BackdropThumb-{id}`)도 그쪽이 정한다.
struct SceneArt: Hashable {
    let sceneID: String

    var thumbnailName: String { "SceneThumb-\(sceneID)" }
    var mapBuildingName: String { "map_building_\(sceneID)" }
    static let placeholderName = "SceneThumb-placeholder"

    /// 지도 장면 띠 그림: 건물 → 썸네일 → 대체 그림. 셋 다 없으면 nil이고, 화면은 장면 아이콘을 그린다.
    var mapBandImage: UIImage? {
        UIImage(named: mapBuildingName) ?? UIImage(named: thumbnailName) ?? UIImage(named: Self.placeholderName)
    }
}

extension TripScene {
    /// 이 장면의 그림.
    var art: SceneArt { SceneArt(sceneID: id) }
}
