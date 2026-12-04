import Foundation

// 진도에서 홈(H)의 기리 대사 상태를 고른다 (home-map.md 2.5, giri-companion.md 3.11).
// 주 버튼이 시작하는 코스와 같은 기준을 쓴다. 장면·단계 이름은 대사용 이름(`speechName`, giri-lines.md 12.1)을 쓴다.

extension ProgressStore {
    /// 홈 주 버튼이 시작할 장면과 코스: 열린(끝내지 않은) 첫 장면의 다음 코스.
    func homeTarget(in library: ContentLibrary = .shared) -> (scene: TripScene, course: TripCourse)? {
        guard let scene = library.scenes.first(where: { !isSceneCompleted($0) && isSceneUnlocked($0) }),
              scene.hasContent,
              let course = nextCourse(in: scene)
        else { return nil }
        return (scene, course)
    }

    /// 지도의 지금 칸(기리가 선 칸, home-map.md 2.1, 4.1): 홈 주 버튼이 시작할 코스의 칸.
    /// 모든 장면을 끝냈으면 지역 끝 표지. 다음 장면 내용이 없는 개발 빌드에서는 그 장면의 a 칸(2.4).
    func mapCurrentNodeID(route: MapRoute, in library: ContentLibrary = .shared) -> String? {
        if let target = homeTarget(in: library) { return target.course.id }
        return route.currentNodeID(completed: state.completedCourseIDs)
    }

    /// 한 줄 대사 상태 (home-map.md 2.5 표, 위 줄부터 먼저 맞는 것 하나).
    func giriHomeTurn(in library: ContentLibrary = .shared) -> GiriSpeech.HomeTurn {
        if !library.scenes.isEmpty, library.scenes.allSatisfy(isSceneCompleted) { return .allDone }
        guard let (scene, course) = homeTarget(in: library) else { return .comingSoon }
        if isInProgress(course) { return .resume(scene: scene.speechName, course: L.giriCourseName(course)) }
        guard let step = course.step else { return .writing(scene: scene.speechName) }
        if step.index > 0 { return .stepB(scene: scene.speechName, step: step.speechName) }
        // 여행지의 첫 코스가 할 차례: 장면 소개 대사가 있으면 그것 (2026-12-02 PM 결정).
        if let intro = scene.giriIntro, !intro.isEmpty { return .sceneIntro(intro) }
        if scene.id == library.scenes.first?.id { return .first(scene: scene.speechName) }
        // 가타카나 첫 장면 읽기 a 처음: "가타카나 여행을 시작해요" (home-map.md 12.4).
        if scene.script == .katakana, scene.order == 1 { return .katakanaStart(scene: scene.speechName) }
        return .newScene(scene: scene.speechName, step: step.speechName)
    }
}
