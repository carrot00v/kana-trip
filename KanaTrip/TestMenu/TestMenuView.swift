// 시험용 메뉴: 실기기에서만 확인할 수 있는 화면을 모아 바로 띄운다(이슈 #14, 2026-12-13).
// 켜고 끄는 곳은 App/TestBuild.swift 하나다. 항목은 아래 `TestMenuItem.all`에 더한다(docs/dev/structure.md 4번).
#if DEBUG || TESTFLIGHT_MENU
import SwiftUI

enum TestMenuText {
    static let title = "시험용 메뉴"
    static let note = "실기기에서 확인할 화면이에요. 여기서 받은 엔·아이템·진도는 저장되지 않아요."
    static let endTest = "시험 끝내기"
}

/// 시험용 메뉴의 항목 하나. `screen`은 닫는 동작을 받아 띄울 화면을 만든다.
/// 화면은 기기의 진도·설정을 바꾸면 안 된다: 진도는 `DebugMemoryStorage`, 지도 연출 상태는 `MapShownStore(override:)`를 쓴다.
struct TestMenuItem: Identifiable {
    let id: String
    let title: String
    /// 무엇을 확인하는지 한두 줄.
    let checks: String
    let screen: @MainActor (_ close: @escaping () -> Void) -> AnyView
}

extension TestMenuItem {
    /// 메뉴에 나오는 순서 그대로. 실기기 확인이 필요한 화면이 생기면 여기에 한 항목을 더한다.
    @MainActor static let all: [TestMenuItem] = [
        TestMenuItem(
            id: "scene-done-sushi",
            title: "장면 완료 두 장: 스시집",
            checks: "1장 → 2장. 동전이 도는 0.5초가 길지 않은지, 뿅 소리 크기, 무음 스위치를 켜면 소리가 안 나는지, 진갈색 동전이 동전으로 보이는지."
        ) { close in AnyView(SceneDoneTestScreen(sceneID: "sushi", onClose: close)) },
        TestMenuItem(
            id: "scene-done-ryokan",
            title: "장면 완료 두 장: 료칸(히라가나 마지막)",
            checks: "1장 진행 줄이 \"히라가나 46자 모두\"로, 2장에 히라가나를 모두 끝낸 엔 줄이 나오는지."
        ) { close in AnyView(SceneDoneTestScreen(sceneID: "ryokan", onClose: close)) },
        TestMenuItem(
            id: "scene-done-voiceover",
            title: "장면 완료 VoiceOver 순서: 스시집",
            checks: "VoiceOver를 켜고 연다. 1장: 제목 → 진행 줄 → 다음. 2장이 뜨면 초점이 받은 엔에 가고, 받은 엔 → 아이템 줄 → 지도로 돌아가기."
        ) { close in AnyView(SceneDoneTestScreen(sceneID: "sushi", onClose: close)) },
        TestMenuItem(
            id: "scene-done-flow",
            title: "장면 완료 실제 흐름: 스시집 쓰기 코스",
            checks: "시작을 눌러 마지막 안 보고 쓰기 한 글자를 쓰면 장면 완료 두 장을 지나 지도 복귀 연출까지 이어지는지. 왼쪽 위 \"시험 끝내기\"로 나온다."
        ) { close in AnyView(SceneDoneFlowTestScreen(onClose: close)) },
        TestMenuItem(
            id: "giri-head-wear",
            title: "머리 아이템 착용",
            checks: "머리 아이템을 하나씩 입혀 본다. 내려앉는 움직임이 자연스러운지, 머리가 눌린 느낌(아이템 끝에서 밥이 밀려 나옴)과 아래 그늘이 보이는지, 요리사 모자가 어색하지 않은지. 실제 소유·착용은 바뀌지 않는다."
        ) { close in AnyView(GiriHeadWearTestScreen(onClose: close)) },
        TestMenuItem(
            id: "speech-trial",
            title: "말하기 시험",
            checks: "iPhone 내장 일본어 인식기가 우리 단어를 그 단어로 알아듣는지. 마이크·음성 인식 권한을 묻는다."
        ) { close in AnyView(SpeechTrialView(onClose: close)) },
    ]
}

/// 시험용 메뉴 화면: 항목 목록. 누르면 그 화면이 덮개로 바로 뜬다.
struct TestMenuView: View {
    let onClose: () -> Void

    @Environment(ProgressStore.self) private var store
    @State private var opened: TestMenuItem?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(TestMenuItem.all) { item in
                        Button { opened = item } label: { row(item) }
                            .listRowBackground(Color.clear)
                    }
                } header: {
                    Text(TestMenuText.note)
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                        .textCase(nil)
                        .padding(.bottom, 8)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.appBackground)
            .navigationTitle(TestMenuText.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L.close, action: onClose)
                }
            }
        }
        .fullScreenCover(item: $opened, onDismiss: restoreRealProgress) { item in
            item.screen { opened = nil }
                .appStyle()
        }
    }

    private func row(_ item: TestMenuItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.title)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.ink)
            Text(item.checks)
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    /// 시험 화면이 메모리 진도로 바꿔 둔 스킨 기준을 기기의 진도로 되돌린다.
    private func restoreRealProgress() {
        SkinStore.shared.progress = store
    }
}
#endif
