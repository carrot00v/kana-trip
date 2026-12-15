// 시험용 메뉴가 띄우는 화면들. 모두 메모리 진도로 만들어 기기의 progress.json과 지도 연출 상태를 건드리지 않는다.
// 스킨은 `SkinStore.shared.progress`를 메모리 진도로 바꿔 그리고, 닫으면 TestMenuView가 기기 진도로 되돌린다.
#if DEBUG || TESTFLIGHT_MENU
import SwiftUI

/// 장면 완료 두 장(C2): 그 장면의 쓰기 코스를 방금 처음 끝낸 상태. 앞 코스는 메모리 진도로 모두 끝낸다(`-debugSceneDone`과 같음).
/// 2장의 "지도로 돌아가기"(받은 것이 없으면 1장 주 버튼)가 메뉴로 돌아간다.
struct SceneDoneTestScreen: View {
    let sceneID: String
    let onClose: () -> Void

    @State private var fixture: (store: ProgressStore, scene: TripScene?, grant: RewardGrant)?

    var body: some View {
        Group {
            if let fixture, let scene = fixture.scene {
                SceneDoneFlow(scene: scene, grant: fixture.grant, onClose: onClose)
                    .environment(fixture.store)
            } else if fixture != nil {
                TestScreenMissing(text: "장면 id \(sceneID)가 없어요", onClose: onClose)
            } else {
                Color.appBackground.ignoresSafeArea()
            }
        }
        .onAppear {
            guard fixture == nil else { return }
            let made = SceneDoneFixture.make(sceneID: sceneID)
            SkinStore.shared.progress = made.store
            fixture = made
        }
    }
}

/// 장면 완료 실제 흐름: 스시집 쓰기 코스를 마지막 문항 앞까지 진행한 메모리 진도로 홈을 띄운다(`-mapDebugAdvance`가 하던 일).
/// 시작 → 마지막 안 보고 쓰기 → 장면 완료 두 장 → 지도 복귀 연출을 실제 경로 그대로 지난다.
struct SceneDoneFlowTestScreen: View {
    var sceneID = "sushi"
    let onClose: () -> Void

    @State private var setup: (store: ProgressStore, shownNodeID: String)?

    var body: some View {
        Group {
            if let setup {
                HomeView(testShownNodeID: setup.shownNodeID, onTestClose: onClose)
                    .environment(setup.store)
            } else {
                Color.appBackground.ignoresSafeArea()
            }
        }
        .onAppear {
            guard setup == nil, let made = Self.make(sceneID: sceneID) else { return }
            SkinStore.shared.progress = made.store
            setup = made
        }
    }

    /// 그 장면의 마지막(쓰기) 코스 앞까지 끝내고, 마지막 코스를 마지막 항목 앞까지 진행한다.
    /// 지도가 마지막으로 보여 준 칸은 그 코스로 둔다(돌아올 때 다음 칸으로 가는 연출이 나온다).
    static func make(sceneID: String, library: ContentLibrary = .shared) -> (store: ProgressStore, shownNodeID: String)? {
        guard let scene = library.scene(id: sceneID), let last = library.courses(in: scene).last else { return nil }
        let store = ProgressStore(storage: DebugMemoryStorage())
        for course in library.courses where course.globalIndex < last.globalIndex {
            DebugCourse.complete(course, store: store, library: library)
        }
        let run = CourseRun(course: last, store: store, library: library)
        run.prepare()
        DebugCourse.advanceToLastItem(run)
        return (store, last.id)
    }
}

/// 머리 아이템 착용 (docs/design/item-wear.md A1·A2·A4): 머리 아이템을 하나씩 입혀 착용 움직임 `wear`와 눌림(밥 부풂)·접점 그늘을 크게 본다.
/// 차림은 이 화면 안에서만 만든다. 진도의 소유·착용은 읽지도 바꾸지도 않는다(아이템 목록만 읽는다).
struct GiriHeadWearTestScreen: View {
    let onClose: () -> Void

    @Environment(ProgressStore.self) private var store
    @State private var outfit = GiriOutfit(top: nil)
    @State private var pose: GiriPose = .normal
    @State private var slow = false
    @State private var cycling: Task<Void, Never>?

    private var topItems: [RewardItem] {
        store.rewardCatalog.items.filter { $0.slot == .top }
    }

    private var rices: [RewardItem] {
        store.rewardCatalog.items.filter { $0.slot == .rice }
    }

    var body: some View {
        VStack(spacing: 0) {
            TestScreenBar(title: "머리 아이템 착용", onClose: onClose)
            ScrollView {
                VStack(spacing: 16) {
                    GiriView(pose: pose, outfit: outfit, side: 280)
                        .padding(.top, 48)
                    HStack(alignment: .bottom, spacing: 24) {
                        GiriView(pose: pose, outfit: outfit, side: 120)
                        GiriView(pose: pose, outfit: outfit, side: 72)
                    }
                    .padding(.top, 24)
                    Text("오른쪽 작은 기리 72pt = 홈 지도 크기")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSecondary)
                    itemButtons
                    HStack(spacing: 16) {
                        Button(cycling == nil ? "차례로 입히기" : "멈추기", action: toggleCycle)
                            .buttonStyle(.bordered)
                        Toggle("4배 느리게", isOn: $slow)
                            .fixedSize()
                    }
                    Picker("표정", selection: $pose) {
                        Text("기본").tag(GiriPose.normal)
                        Text("웃음").tag(GiriPose.happy)
                        Text("말하기").tag(GiriPose.talk)
                        Text("생각").tag(GiriPose.think)
                        Text("아쉬움").tag(GiriPose.sorry)
                    }
                    .pickerStyle(.segmented)
                    Picker("밥", selection: $outfit.rice) {
                        ForEach(rices) { Text($0.nameKo).tag($0.id) }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
        }
        .skinBackground(.strong)
        .onChange(of: slow) { _, on in GiriRendering.slow = on ? 4 : 1 }
        .onDisappear {
            cycling?.cancel()
            GiriRendering.slow = 1
        }
    }

    private var itemButtons: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("없음", selected: outfit.top == nil) { wear(nil) }
                ForEach(topItems) { item in
                    chip(item.nameKo, selected: outfit.top == item.id) { wear(item.id) }
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .tint(selected ? Color.accentColor : Color.inkSecondary)
    }

    private func wear(_ id: String?) {
        cycling?.cancel()
        cycling = nil
        outfit.top = id
    }

    /// 없음 → 머리 아이템 하나씩 → 없음을 되풀이한다. 한 아이템 1.5초(느리게면 3초).
    private func toggleCycle() {
        if let task = cycling {
            task.cancel()
            cycling = nil
            return
        }
        let ids: [String?] = [nil] + topItems.map(\.id)
        cycling = Task { @MainActor in
            var index = (ids.firstIndex(of: outfit.top) ?? 0) + 1
            while !Task.isCancelled {
                outfit.top = ids[index % ids.count]
                index += 1
                try? await Task.sleep(for: .seconds(slow ? 3 : 1.5))
            }
        }
    }
}

/// 시험 화면 위 띠: 왼쪽 닫기, 가운데 제목.
struct TestScreenBar: View {
    let title: String
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Text(title).font(.headline).foregroundStyle(Color.ink)
            HStack {
                Button(L.close, action: onClose)
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }
}

private struct TestScreenMissing: View {
    let text: String
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            TestScreenBar(title: TestMenuText.title, onClose: onClose)
            Spacer()
            Text(text).foregroundStyle(Color.inkSecondary)
            Spacer()
        }
        .background(Color.appBackground)
    }
}
#endif
