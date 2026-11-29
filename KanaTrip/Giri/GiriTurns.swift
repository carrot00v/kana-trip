import Foundation

// 진도에서 홈(H)과 장면 진입(S)의 기리 대사 상태를 고른다 (giri-companion.md 3.2, 3.3, 3.11).
// 주 버튼이 시작하는 세션과 같은 기준을 쓴다. 장면·단계 이름은 대사용 이름(`speechName`, giri-lines.md 12.1)을 쓴다.

extension ProgressStore {
    /// 홈 주 버튼이 시작할 장면과 세션: 열린(끝내지 않은) 첫 장면의 다음 세션.
    func homeTarget(in library: ContentLibrary = .shared) -> (scene: TripScene, session: TripSession)? {
        guard let scene = library.scenes.first(where: { !isSceneCompleted($0) && isSceneUnlocked($0) }),
              scene.hasContent,
              let session = nextSession(in: scene)
        else { return nil }
        return (scene, session)
    }

    /// 지도의 지금 칸(기리가 선 칸, docs/design/home-map.md 2.1, 4.1): 홈 주 버튼이 시작할 세션의 칸.
    /// 모든 장면을 끝냈으면 지역 끝 표지. 다음 장면 내용이 없는 개발 빌드에서는 그 장면의 a 칸(2.4).
    func mapCurrentNodeID(route: MapRoute, in library: ContentLibrary = .shared) -> String? {
        if let target = homeTarget(in: library) { return target.session.id }
        return route.currentNodeID(completed: state.completedSessionIDs)
    }

    func giriHomeTurn(in library: ContentLibrary = .shared) -> GiriSpeech.HomeTurn {
        if !library.scenes.isEmpty, library.scenes.allSatisfy(isSceneCompleted) { return .allDone }
        guard let (scene, session) = homeTarget(in: library) else { return .comingSoon }
        if isInProgress(session) { return .resume(scene: scene.speechName, session: L.giriSessionName(session)) }
        guard let step = session.step else { return .quiz(scene: scene.speechName) }
        if step.index > 0 { return .stepB(scene: scene.speechName, step: step.speechName) }
        if scene.id == library.scenes.first?.id { return .first(scene: scene.speechName) }
        // 가타카나 첫 장면 단계 a 처음: "가타카나 여행을 시작해요" (home-map.md 12.4).
        if scene.script == .katakana, scene.order == 1 { return .katakanaStart(scene: scene.speechName) }
        return .newScene(scene: scene.speechName, step: step.speechName)
    }

    func giriSceneTurn(_ scene: TripScene) -> GiriSpeech.SceneTurn {
        if isSceneCompleted(scene) { return .done(scene: scene.speechName) }
        guard let session = nextSession(in: scene) else {
            return .stepA(scene: scene.speechName, step: scene.steps.first?.speechName ?? "", intro: scene.giriIntro)
        }
        if isInProgress(session) { return .resume(session: L.giriSessionName(session)) }
        guard let step = session.step else { return .quiz }
        if step.index > 0 { return .stepB(step: step.speechName) }
        return .stepA(scene: scene.speechName, step: step.speechName, intro: scene.giriIntro)
    }
}
