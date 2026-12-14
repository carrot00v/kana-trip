import SwiftUI

/// 홈의 NavigationStack에 쌓는 화면.
enum HomeRoute: Hashable {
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

/// 장면 카드 시트에 띄울 여행지와 처음 골라져 있는 코스 (home-map.md 3.3).
private struct SceneCardRoute: Identifiable {
    let sceneID: String
    let courseID: String

    var id: String { sceneID }
}

/// H 홈 = 지도 (docs/design/home-map.md). 위: 인라인 바(가운데 진행률, 오른쪽 메뉴). 가운데: 지도.
/// 아래 고정 72pt: [꾸미기 입구][시작 버튼]. 코스를 닫으면 어디서 열었든 지도로 돌아와 연출한다 (3.4, 4번).
struct HomeView: View {
    @Environment(ProgressStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var path: [HomeRoute] = []
    @State private var route: CourseRoute?
    /// 코스 덮개가 떠 있는 동안(닫히는 애니메이션이 끝날 때까지) true.
    @State private var coverActive = false
    @State private var card: SceneCardRoute?
    @State private var pendingCourse: TripCourse?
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
    #if DEBUG || TESTFLIGHT_MENU
    /// 시험용 메뉴(실기기 확인 화면 모음, App/TestBuild.swift). TestFlight 빌드에서도 연다. 프로덕션에서는 빠진다.
    @State private var showsTestMenu = false
    /// 시험용 메뉴 안에서 메모리 진도로 띄운 홈이면 닫는 길(왼쪽 위 "시험 끝내기"). 실제 홈에서는 nil.
    var onTestClose: (() -> Void)? = nil
    #endif

    private let library = ContentLibrary.shared

    private static func makeModel(shownStore: MapShownStore? = nil) -> MapScreenModel? {
        guard let definition = MapDefinition.bundled, !definition.regions.isEmpty else { return nil }
        if let shownStore { return MapScreenModel(definition: definition, shownStore: shownStore) }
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
                        onTapCourse: openCard,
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
                #if DEBUG || TESTFLIGHT_MENU
                if let onTestClose {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(TestMenuText.endTest, action: onTestClose)
                            .foregroundStyle(SkinStore.shared.current.dynamicColor(.accentText))
                    }
                }
                #endif
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Toggle(L.soundToggle, isOn: $store.soundOn)
                        // 연습은 메뉴에 두지 않는다. 연습 칸과 시작 버튼 둘이 길이다 (home-map.md 13번, 2026-12-02 사용자 결정).
                        Button(L.about, systemImage: "info.circle") { path.append(.about) }
                        #if DEBUG
                        Button(L.devSpike) { showsSpike = true }
                        Button("개발용: 지금 칸 끝내기") { debugCompleteCurrent() }
                        Button("개발용: 모두 잠금 풀기") { debugUnlockAll() }
                        #endif
                        #if DEBUG || TESTFLIGHT_MENU
                        if TestBuild.shared.isEnabled && onTestClose == nil {
                            Button(TestMenuText.title, systemImage: "checklist") { showsTestMenu = true }
                        }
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
                if let scene = library.scene(id: card.sceneID) {
                    SceneCardSheet(scene: scene, initialCourseID: card.courseID) { pendingCourse = $0 }
                        .appStyle()
                        .environment(store)
                }
            }
        }
        .fullScreenCover(item: $route, onDismiss: coverDismissed) { route in
            if let course = library.course(id: route.courseID) {
                CourseView(
                    initialCourse: course,
                    onClose: closeToMap,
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
            if let id = MapDebug.card, let course = library.course(id: id) {
                openCard(course, .current)
            } else if let id = MapDebug.card, let scene = library.scene(id: id) {
                openScene(scene)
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
        #if DEBUG || TESTFLIGHT_MENU
        .fullScreenCover(isPresented: $showsTestMenu) {
            TestMenuView(onClose: { showsTestMenu = false })
                .environment(store)
                .appStyle()
        }
        .task { await TestBuild.shared.refresh() }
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
        // home-map.md 5.1·12.2 (2026-12-02): 1줄 지역, 2줄 "여행지 k/8 완료". 장면 이름은 띠에만.
        let scene = library.scenes.first { !store.isSceneCompleted($0) }
        let title: String
        let line: String
        let label: String
        if let scene {
            let p = progress(scene.script)
            title = p.script
            line = L.mapPlacesDone(done: p.done, total: p.total)
            label = L.mapPlacesDoneLabel(done: p.done, total: p.total)
        } else if library.scripts.count > 1 {
            let parts = library.scripts.map(progress)
            title = L.journeyDone
            line = L.allRegionsProgress(parts)
            label = parts.map { L.regionProgressLabel(script: $0.script, done: $0.done, total: $0.total) }.joined(separator: ", ")
        } else {
            let p = progress(.hiragana)
            title = p.script
            line = L.mapPlacesDone(done: p.done, total: p.total)
            label = L.mapPlacesDoneLabel(done: p.done, total: p.total)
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

    private var target: (scene: TripScene, course: TripCourse)? {
        store.homeTarget(in: library)
    }

    private func longTitle(_ target: (scene: TripScene, course: TripCourse)) -> String {
        L.homeStart(scene: target.scene.name, step: L.courseName(target.course), resume: store.isInProgress(target.course))
    }

    private var liveLabels: MapLabels {
        MapLabels(bubble: giriLine, buttonTitle: target.map(longTitle))
    }

    // MARK: 아래 고정 영역 (5.1)

    private func dock(model: MapScreenModel, current: String) -> some View {
        let live = target
        let long = model.buttonTitle(live: live.map(longTitle) ?? dockPractice?.title)
        let short = live.map { L.stepAction(L.courseName($0.course), resume: store.isInProgress($0.course)) }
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
                    // 학습할 다음 코스가 없으면 연습으로 (13.2 시작 버튼).
                    if let practice = dockPractice { practiceSheet = PracticeSheetRoute(script: practice.script) }
                    return
                }
                startCourse(live.course)
            }
        )
    }

    // MARK: 연습 (home-map.md 13번)

    /// 다음 코스가 없을 때 시작 버튼이 여는 연습: 끝낸 지역(둘 다 끝냈으면 "연습 시작").
    private var dockPractice: (script: KanaScript, title: String)? {
        let done = library.scripts.filter { script in
            let scenes = library.scenes(script)
            return !scenes.isEmpty && scenes.allSatisfy(store.isSceneCompleted) && store.isPracticeOpen(script)
        }
        guard let last = done.last else { return nil }
        return (last, done.count > 1 ? L.practiceStartAll : L.practiceStart(library.title(of: last)))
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

    // MARK: 코스 열고 닫기 (3.1, 3.4)

    private func startCourse(_ course: TripCourse) {
        model?.freeze(liveLabels)
        coverActive = true
        route = CourseRoute(courseID: course.id)
    }

    /// 코스를 닫으면 지도로. 덮개가 내려가기 전에 보여 준 칸을 쉼 자리에 두고 스택을 비운다 (4.2).
    private func closeToMap() {
        prepareTick += 1
        path = []
        route = nil
    }

    private func coverDismissed() {
        coverActive = false
        if path.isEmpty { visibleTick += 1 }
    }

    // MARK: 장면 카드 (3.3)

    /// 코스 칸: 그 코스를 고른 채 장면 카드.
    private func openCard(_ course: TripCourse, _ state: MapNodeState) {
        guard let scene = library.scene(of: course), scene.hasContent else {
            showsComingSoon = true
            return
        }
        card = SceneCardRoute(sceneID: scene.id, courseID: course.id)
    }

    /// 장면 띠: 지금 여행지면 지금 코스, 끝낸·잠긴 여행지면 첫 코스를 고른 채 장면 카드.
    private func openScene(_ scene: TripScene) {
        guard scene.hasContent, let first = library.courses(in: scene).first else {
            showsComingSoon = true
            return
        }
        let course = store.isSceneCompleted(scene) ? first : (store.nextCourse(in: scene) ?? first)
        card = SceneCardRoute(sceneID: scene.id, courseID: course.id)
    }

    /// 시트가 다 닫힌 뒤 덮개를 띄운다(시트와 덮개를 겹쳐 띄우지 않는다).
    private func cardDismissed() {
        guard let course = pendingCourse else { return }
        pendingCourse = nil
        startCourse(course)
    }

    // MARK: VoiceOver 알림 (4.5)

    private func announce(_ current: String) {
        let text: String
        if let course = library.course(id: current), let scene = library.scene(of: course) {
            if let step = course.step, step.index == 0, scene.order > 1 {
                text = L.newSceneAnnouncement(scene: scene.name, step: L.readingCourseName(step.name))
            } else {
                text = L.turnAnnouncement(scene: scene.name, session: L.courseName(course))
            }
        } else {
            text = L.giriAllDone
        }
        AccessibilityNotification.Announcement(text).post()
    }

    #if DEBUG
    /// 개발용: 지금 칸의 코스를 다 맞힌 것으로 끝내고 돌아온 연출을 본다(상자도 고친다).
    private func debugCompleteCurrent() {
        guard let target else { return }
        model?.freeze(liveLabels)
        DebugCourse.complete(target.course, store: store)
        visibleTick += 1
    }

    /// 개발용: 아직 안 끝낸 코스를 앞에서부터 모두 다 맞힌 것으로 끝낸다(히라가나·가타카나 전부, 연습도 열림).
    /// 실제로 끝낸 것과 같아서 엔과 아이템도 지급되고, 저장된 진도에 남는다.
    private func debugUnlockAll() {
        model?.freeze(liveLabels)
        for course in library.courses.sorted(by: { $0.globalIndex < $1.globalIndex }) where !store.isCompleted(course) {
            DebugCourse.complete(course, store: store)
        }
        visibleTick += 1
    }
    #endif
}

#if DEBUG || TESTFLIGHT_MENU
extension HomeView {
    /// 시험용 메뉴의 "장면 완료 실제 흐름": 메모리 진도(environment로 넘김)로 띄우는 홈.
    /// 지도가 마지막으로 보여 준 칸도 메모리에만 두어 기기의 `map.lastShownNodeID`를 건드리지 않는다.
    init(testShownNodeID: String?, onTestClose: @escaping () -> Void) {
        self.init()
        self.onTestClose = onTestClose
        _model = State(initialValue: HomeView.makeModel(shownStore: MapShownStore(override: .some(testShownNodeID))))
    }
}
#endif
