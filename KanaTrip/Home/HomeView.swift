import SwiftUI

/// 홈의 NavigationStack에 쌓는 화면.
enum HomeRoute: Hashable {
    case scene(String)
    /// K 기리 꾸미기 (docs/design/reward-flow.md 2.2).
    case customize
    /// 앱 정보(크레딧). "더 보기" 메뉴에서 연다.
    case about
    /// 앱 정보 안의 라이선스 전문.
    case license(LicenseText)
}

/// 연습 고르기 시트에 띄울 문자.
private struct PracticeSheetRoute: Identifiable {
    let script: KanaScript
    var id: String { script.rawValue }
}

/// 칸 카드 시트에 띄울 칸.
private struct NodeCardRoute: Identifiable {
    let sessionID: String
    let state: MapNodeState

    var id: String { sessionID }
}

/// H 홈 = 지도 (docs/design/home-map.md). 위: 인라인 바(가운데 진행률, 오른쪽 메뉴). 가운데: 지도.
/// 아래 고정 72pt: [꾸미기 입구][시작 버튼]. 세션을 닫으면 어디서 열었든 지도로 돌아와 연출한다 (3.4, 4번).
struct HomeView: View {
    @Environment(ProgressStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var path: [HomeRoute] = []
    @State private var route: SessionRoute?
    /// 세션 덮개가 떠 있는 동안(닫히는 애니메이션이 끝날 때까지) true.
    @State private var coverActive = false
    @State private var card: NodeCardRoute?
    @State private var pendingChoice: NodeCardSheet.Choice?
    @State private var showsComingSoon = false
    @State private var visibleTick = 0
    @State private var prepareTick = 0
    @State private var model: MapScreenModel? = HomeView.makeModel()
    /// 연습 고르기 시트를 띄운 문자 (home-map.md 13.4).
    @State private var practiceSheet: PracticeSheetRoute?
    @State private var pendingPractice: PracticeRoute?
    @State private var practiceRoute: PracticeRoute?
    /// 잠긴 연습 칸을 눌렀을 때의 안내.
    @State private var practiceLockText: String?
    #if DEBUG
    @State private var showsSpike = false
    #endif

    private let library = ContentLibrary.shared

    private static func makeModel() -> MapScreenModel? {
        guard let definition = MapDefinition.bundled, !definition.regions.isEmpty else { return nil }
        #if DEBUG
        if let shown = MapDebug.shown {
            return MapScreenModel(definition: definition, shownStore: MapShownStore(override: .some(shown)))
        }
        #endif
        return MapScreenModel(definition: definition, shownStore: MapShownStore())
    }

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $path) {
            Group {
                if let model, let current = store.mapCurrentNodeID(route: model.route) {
                    MapView(
                        model: model,
                        currentNodeID: current,
                        liveBubble: giriLine,
                        visibleTick: visibleTick,
                        prepareTick: prepareTick,
                        onTapSession: openCard,
                        onTapScene: openScene,
                        onTapPractice: openPractice,
                        announce: announce
                    )
                    .safeAreaInset(edge: .bottom, spacing: 0) { dock(model: model, current: current) }
                } else {
                    Color.clear
                }
            }
            .skinBackground(.strong)
            .navigationTitle(L.mapTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(MapPalette.ground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) { barTitle }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Toggle(L.soundToggle, isOn: $store.soundOn)
                        // 열린 연습이 있을 때만 (home-map.md 13.1 메뉴).
                        if let script = latestPracticeScript {
                            Button(L.practiceMenu, systemImage: "arrow.triangle.2.circlepath") {
                                practiceSheet = PracticeSheetRoute(script: script)
                            }
                        }
                        Button(L.about, systemImage: "info.circle") { path.append(.about) }
                        #if DEBUG
                        Button(L.devSpike) { showsSpike = true }
                        Button("개발용: 지금 칸 끝내기") { debugCompleteCurrent() }
                        #endif
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            // 툴바 안에서는 사용자 ShapeStyle이 다르게 합성되어 Color로 준다(홈은 늘 저장된 스킨).
                            .foregroundStyle(SkinStore.shared.current.dynamicColor(.accentText))
                    }
                    .accessibilityLabel(L.more)
                }
            }
            .navigationDestination(for: HomeRoute.self) { destination in
                switch destination {
                case .scene(let sceneID):
                    if let scene = library.scene(id: sceneID) {
                        SceneDetailView(
                            scene: scene,
                            onStart: startSession,
                            onBackToList: { path = [] }
                        )
                    }
                case .customize:
                    CustomizeView()
                case .about:
                    AboutView()
                case .license(let license):
                    LicenseTextView(license: license)
                }
            }
            .alert(L.comingSoon, isPresented: $showsComingSoon) {
                Button(L.ok, role: .cancel) {}
            }
            .alert(practiceLockText ?? "", isPresented: Binding(get: { practiceLockText != nil }, set: { if !$0 { practiceLockText = nil } })) {
                Button(L.ok, role: .cancel) {}
            }
            .sheet(item: $practiceSheet, onDismiss: practiceSheetDismissed) { route in
                PracticeSheet(initialScript: route.script) { pendingPractice = $0 }
                    .appStyle()
                    .environment(store)
            }
            .fullScreenCover(item: $practiceRoute, onDismiss: coverDismissed) { route in
                PracticeSessionView(route: route, onClose: closePractice)
                    .appStyle()
                    .environment(store)
            }
            .sheet(item: $card, onDismiss: cardDismissed) { card in
                if let session = library.session(id: card.sessionID) {
                    NodeCardSheet(session: session, state: card.state) { pendingChoice = $0 }
                        .appStyle()
                }
            }
        }
        .fullScreenCover(item: $route, onDismiss: coverDismissed) { route in
            if let session = library.session(id: route.sessionID) {
                SessionView(
                    initialSession: session,
                    onClose: closeToMap,
                    onBackToList: closeToMap,
                    onCustomize: {
                        // 덮개를 닫고 지도 위에 꾸미기를 띄운다. K에서 뒤로 가면 지도가 보이고 그때 연출한다 (3.4).
                        prepareTick += 1
                        self.route = nil
                        path = [.customize]
                    }
                )
                .appStyle()
            }
        }
        .onChange(of: path) { _, newPath in
            // K·S에서 뒤로 와 지도가 보이게 됨. 덮개가 닫히는 중이면 onDismiss가 맡는다.
            if newPath.isEmpty, !coverActive { visibleTick += 1 }
        }
        .onChange(of: scenePhase) { _, phase in
            // 연출 도중 백그라운드로 가면 끝 상태로 저장 (4.5).
            if phase == .background { model?.skip() }
        }
        #if DEBUG
        .onAppear {
            if let id = MapDebug.card, let session = library.session(id: id), let model {
                let current = store.mapCurrentNodeID(route: model.route) ?? ""
                openCard(session, model.route.state(ofSession: id, display: model.display(current: current)))
            }
        }
        .fullScreenCover(isPresented: $showsSpike) {
            VStack(spacing: 0) {
                HStack {
                    Button(L.close) { showsSpike = false }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(height: 44)
                WritingSpikeView()
            }
            .background(Color.appBackground)
            .appStyle()
        }
        #endif
    }

    // MARK: 문구

    /// 기리가 권하는 한 줄 (home-map.md "2026-11-21 재구성안" R2.5, giri-companion.md 3.11 H를 대신).
    private var giriLine: String {
        GiriSpeech.homeLine(store.giriHomeTurn(in: library))
    }

    /// 바 가운데 두 줄 (R2.3, home-map.md 12.2): 1줄 "{순서} {지금 장면}"(스크롤과 상관없이 늘 지금 장면),
    /// 2줄 지금 장면이 속한 지역의 "히라가나 {k}/8" 또는 "가타카나 {k}/8".
    /// 모두 끝내면 1줄 "여행 완료", 2줄 "히라가나 8/8 · 가타카나 8/8"(지역이 하나뿐이면 예전처럼 "히라가나 여행 완료").
    private var barTitle: some View {
        let progress = { (script: KanaScript) in
            (script: library.title(of: script),
             done: library.scenes(script).count { store.isSceneCompleted($0) },
             total: library.scenes(script).count)
        }
        let scene = library.scenes.first { !store.isSceneCompleted($0) }
        let title: String
        let line: String
        let label: String
        if let scene {
            let p = progress(scene.script)
            title = L.mapSceneTitle(order: scene.order, name: scene.name)
            line = L.regionProgress(script: p.script, done: p.done, total: p.total)
            label = L.regionProgressLabel(script: p.script, done: p.done, total: p.total)
        } else if library.scripts.count > 1 {
            let parts = library.scripts.map(progress)
            title = L.journeyDone
            line = L.allRegionsProgress(parts)
            label = parts.map { L.regionProgressLabel(script: $0.script, done: $0.done, total: $0.total) }.joined(separator: ", ")
        } else {
            let p = progress(.hiragana)
            title = L.regionDone(p.script)
            line = L.regionProgress(script: p.script, done: p.done, total: p.total)
            label = L.regionProgressLabel(script: p.script, done: p.done, total: p.total)
        }
        return VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.ink)
            Text(line)
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.inkSecondary)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(label)")
        .accessibilityAddTraits(.isHeader)
    }

    private var target: (scene: TripScene, session: TripSession)? {
        store.homeTarget(in: library)
    }

    private func longTitle(_ target: (scene: TripScene, session: TripSession)) -> String {
        L.homeStart(scene: target.scene.name, step: L.sessionName(target.session), resume: store.isInProgress(target.session))
    }

    private var liveLabels: MapLabels {
        MapLabels(bubble: giriLine, buttonTitle: target.map(longTitle))
    }

    // MARK: 아래 고정 영역 (5.1)

    private func dock(model: MapScreenModel, current: String) -> some View {
        let live = target
        let long = model.buttonTitle(live: live.map(longTitle) ?? dockPractice?.title)
        let short = live.map { L.stepAction(L.sessionName($0.session), resume: store.isInProgress($0.session)) }
        // 큰 글자 크기: 말풍선을 아래 고정 영역 카드로. 연출을 기다리는 동안은 붙잡은 문구.
        let card = model.bubbleText(current: current, live: giriLine) ?? model.frozenLabels?.bubble ?? giriLine
        return MapDock(
            metrics: model.metrics,
            longTitle: long,
            shortTitle: model.frozenLabels == nil ? short : nil,
            bubbleCard: card,
            coins: store.rewards.coins,
            canBuy: store.canBuyAnyItem,
            onCustomize: {
                model.skip()
                path.append(.customize)
            },
            onStart: {
                // 연출 도중 첫 탭은 연출을 끝 상태로 만들기만 한다 (4.5).
                if model.skip() { return }
                guard let live else {
                    // 학습할 다음 세션이 없으면 연습으로 (13.1 시작 버튼).
                    if let practice = dockPractice { practiceSheet = PracticeSheetRoute(script: practice.script) }
                    return
                }
                startSession(live.session)
            }
        )
    }

    // MARK: 연습 (home-map.md 13번)

    /// 다음 세션이 없을 때 시작 버튼이 여는 연습: 끝낸 지역(둘 다 끝냈으면 "연습 시작").
    private var dockPractice: (script: KanaScript, title: String)? {
        let done = library.scripts.filter { script in
            let scenes = library.scenes(script)
            return !scenes.isEmpty && scenes.allSatisfy(store.isSceneCompleted) && store.isPracticeOpen(script)
        }
        guard let last = done.last else { return nil }
        return (last, done.count > 1 ? L.practiceStartAll : L.practiceStart(library.title(of: last)))
    }

    /// 열린 연습 가운데 마지막 지역 (메뉴와 시트의 기본 문자).
    private var latestPracticeScript: KanaScript? {
        library.scripts.last(where: store.isPracticeOpen)
    }

    private func openPractice(_ script: KanaScript) {
        if store.isPracticeOpen(script) {
            practiceSheet = PracticeSheetRoute(script: script)
        } else if let scene = store.practiceUnlockScene(script) {
            practiceLockText = L.practiceUnlock(scene: scene.name)
        }
    }

    private func practiceSheetDismissed() {
        guard let route = pendingPractice else { return }
        pendingPractice = nil
        coverActive = true
        practiceRoute = route
    }

    private func closePractice() {
        prepareTick += 1
        practiceRoute = nil
    }

    // MARK: 세션 열고 닫기 (3.1, 3.4)

    private func startSession(_ session: TripSession) {
        model?.freeze(liveLabels)
        coverActive = true
        route = SessionRoute(sessionID: session.id)
    }

    /// 세션을 닫으면 지도로. 덮개가 내려가기 전에 보여 준 칸을 쉼 자리에 두고 스택을 비운다 (4.2).
    private func closeToMap() {
        prepareTick += 1
        path = []
        route = nil
    }

    private func coverDismissed() {
        coverActive = false
        if path.isEmpty { visibleTick += 1 }
    }

    // MARK: 칸과 건물 (3.3)

    private func openCard(_ session: TripSession, _ state: MapNodeState) {
        guard library.scene(of: session)?.hasContent == true else {
            showsComingSoon = true
            return
        }
        card = NodeCardRoute(sessionID: session.id, state: state)
    }

    private func cardDismissed() {
        guard let choice = pendingChoice else { return }
        pendingChoice = nil
        switch choice {
        case .session(let session): startSession(session)
        case .sceneWords(let sceneID): path.append(.scene(sceneID))
        }
    }

    private func openScene(_ scene: TripScene) {
        guard scene.hasContent else {
            showsComingSoon = true
            return
        }
        path.append(.scene(scene.id))
    }

    // MARK: VoiceOver 알림 (4.5)

    private func announce(_ current: String) {
        let text: String
        if let session = library.session(id: current), let scene = library.scene(of: session) {
            if let step = session.step, step.index == 0, scene.order > 1 {
                text = L.newSceneAnnouncement(scene: scene.name, step: step.name)
            } else {
                text = L.turnAnnouncement(scene: scene.name, session: L.sessionName(session))
            }
        } else {
            text = L.giriAllDone
        }
        AccessibilityNotification.Announcement(text).post()
    }

    #if DEBUG
    /// 개발용: 지금 칸의 세션을 끝낸 것으로 저장하고 돌아온 연출을 본다.
    private func debugCompleteCurrent() {
        guard let target else { return }
        model?.freeze(liveLabels)
        _ = SessionRun(session: target.session, store: store).complete()
        visibleTick += 1
    }
    #endif
}
