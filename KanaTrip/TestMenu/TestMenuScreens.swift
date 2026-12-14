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

/// 착용 그림 크게 보기: 그 아이템만 바꾼 차림을 그린다. 진도의 소유·착용은 읽지도 바꾸지도 않는다.
struct GiriWornTestScreen: View {
    let itemID: String
    let onClose: () -> Void

    /// 아이템 목록만 읽는다(기기 진도의 착용 상태는 쓰지 않는다).
    @Environment(ProgressStore.self) private var store
    @State private var pose: GiriPose = .normal

    var body: some View {
        let item = store.rewardCatalog.item(id: itemID)
        let outfit = item.map(Self.outfit(wearing:)) ?? .standard
        VStack(spacing: 0) {
            TestScreenBar(title: item?.nameKo ?? itemID, onClose: onClose)
            ScrollView {
                VStack(spacing: 24) {
                    GiriView(pose: pose, outfit: outfit, side: 280)
                    GiriView(pose: pose, outfit: outfit, side: SceneDoneMetrics.giriSide)
                    Picker("표정", selection: $pose) {
                        Text("기본").tag(GiriPose.normal)
                        Text("웃음").tag(GiriPose.happy)
                        Text("생각").tag(GiriPose.think)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                }
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
        }
        .skinBackground(.strong)
    }
}

extension GiriWornTestScreen {
    /// 기본 차림에서 그 아이템의 슬롯만 바꾼다.
    static func outfit(wearing item: RewardItem) -> GiriOutfit {
        var outfit = GiriOutfit.standard
        switch item.slot {
        case .top: outfit.top = item.id
        case .filling:
            outfit.filling = item.id
            outfit.fillingLayer = item.layer ?? .back
        case .rice: outfit.rice = item.id
        case .background: outfit.background = item.id
        }
        outfit.labels[item.id] = item.placeholderLabel
        return outfit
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
