import SwiftUI

// C2 장면 완료: 두 장 (docs/design/scene-done-split.md). 쓰기 코스를 처음 끝냈을 때만 나온다.
// 1장 "끝냄"(기리, 제목, 진행 줄, 이제 읽을 수 있는 단어) → 2장 "받은 것"(동전, 받은 엔, 열린 것) → 지도.
// 두 장에는 화면 설계 조건(PLAN.md 3번)을 적용한다: 포인트 색 = 스킨 강조색 하나 + 무채색, 글자 크기 22·17·15, 간격 8의 배수.

/// 두 장의 공통 치수 (3.4).
enum SceneDoneMetrics {
    /// 내용 좌우 글 여백.
    static let textMargin: CGFloat = 24
    /// 아래 버튼 영역: 위 16 + 주 버튼 56 + 아래 8 = 80.
    static let buttonTop: CGFloat = 16
    static let buttonBottom: CGFloat = 8
    static let buttonSide: CGFloat = 16
    /// 1장 기리.
    static let giriSide: CGFloat = 120
    static let giriSideLargeType: CGFloat = 80
    /// 1장 위 여백의 최소값.
    static let minTop: CGFloat = 24
    /// 2장 덩어리를 가운데 두는 자리(내용 영역 높이의 비율).
    static let rewardsCenter: CGFloat = 0.42
    /// 진행 막대.
    static let barWidth: CGFloat = 120
    static let barWidthWrapped: CGFloat = 240
    static let barHeight: CGFloat = 8
    /// 단어 칸(누르는 영역).
    static let wordCell: CGFloat = 44
    /// 2장 썸네일.
    static let thumb: CGFloat = 64
    static let thumbCorner: CGFloat = 16

    /// 1장 위 여백: 기리 아래 끝을 내용 영역 위에서 3분의 1에 두되, 모자라면 위 여백부터 줄인다. 8의 배수로 내림, 최소 24 (4.2, 4.5).
    static func pageOneTop(contentArea: CGFloat, content: CGFloat, giriSide: CGFloat) -> CGFloat {
        let raw = min(contentArea / 3 - giriSide, contentArea - content)
        return max((raw / 8).rounded(.down) * 8, minTop)
    }

    /// 2장 위 여백: 덩어리 가운데를 내용 영역의 42%에. 넘치면 위에서부터 (5.2의 6번).
    static func pageTwoTop(contentArea: CGFloat, block: CGFloat) -> CGFloat {
        max(min(contentArea * rewardsCenter - block / 2, contentArea - block), 0)
    }
}

/// 두 장을 같은 덮개 안에서 0.2초 페이드로 바꾼다 (7.1). 받은 것이 없으면 1장이 마지막 장이다 (7.2).
/// 2장에서 1장으로 돌아가는 길은 없다 (7.3).
struct SceneDoneFlow: View {
    let scene: TripScene
    /// 이 장면 코스 3개에서 틀린 글자.
    let wrong: [String]
    let grant: RewardGrant
    let onClose: () -> Void
    /// 개발용 미리 보기에서 2장부터 띄운다.
    var startsWithRewards = false

    @Environment(ProgressStore.self) private var store
    @State private var showsRewards = false

    var body: some View {
        let summary = rewardsSummary
        Group {
            if showsRewards || (startsWithRewards && !summary.isEmpty) {
                SceneRewardsView(scene: scene, summary: summary, onClose: onClose)
            } else {
                SceneDoneView(scene: scene, wrong: wrong, isLastPage: summary.isEmpty) {
                    if summary.isEmpty { onClose() } else { showsRewards = true }
                }
            }
        }
        .fadeOnChange(of: showsRewards)
    }

    private var rewardsSummary: SceneRewardsSummary {
        SceneRewardsSummary(grant: grant, sceneID: scene.id,
                            sceneItemIDs: store.rewardCatalog.items(forScene: scene.id).map(\.id),
                            sceneBackdropID: SkinStore.shared.backdrops.newlyUnlocked(bySceneCompletion: scene.id)?.id)
    }
}

// MARK: - 1장 끝냄

/// C2 1장 (4번). 핵심 행동: 이 여행지에서 읽게 된 단어를 확인하고(눌러 들어 보고) 넘어간다.
struct SceneDoneView: View {
    let scene: TripScene
    let wrong: [String]
    /// 받은 것이 없어 이 장이 마지막이다. 주 버튼이 "지도로 돌아가기"가 된다 (7.2).
    let isLastPage: Bool
    let onNext: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var appearTick = 0
    @State private var contentHeight: CGFloat = 0
    /// 단어 소리의 주인. 이 장이 사라지면 그 소리를 멈춘다.
    @State private var speechOwner = UUID()

    var body: some View {
        let library = ContentLibrary.shared
        let giriSide = typeSize.isAccessibilitySize ? SceneDoneMetrics.giriSideLargeType : SceneDoneMetrics.giriSide
        let line = GiriSpeech.sceneDoneLine(confused: library.sceneConfused(wrong), lastOfScript: library.isLastScene(ofScript: scene))
        let goalWords = library.goalWords(for: scene)
        VStack(spacing: 0) {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        giri(line: line, side: giriSide)
                        VStack(spacing: 0) {
                            Text(L.sceneDone(scene.name))
                                .font(.title2.bold())
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.center)
                            SceneProgressLine(progress: library.sceneProgress(for: scene))
                                .padding(.top, 8)
                            if !goalWords.isEmpty {
                                GoalWordsBlock(title: L.readableWords(scene.name), words: goalWords, owner: speechOwner)
                                    .padding(.top, 24)
                            }
                        }
                        .padding(.horizontal, SceneDoneMetrics.textMargin)
                        .padding(.top, 24)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                    .padding(.top, SceneDoneMetrics.pageOneTop(contentArea: geo.size.height, content: contentHeight, giriSide: giriSide))
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            PrimaryButton(title: isLastPage ? L.backToSceneList : L.next) {
                Speaker.shared.stop(owner: speechOwner)
                onNext()
            }
            .accessibilityHint(isLastPage ? "" : L.sceneRewardsHint)
            .padding(.horizontal, SceneDoneMetrics.buttonSide)
            .padding(.top, SceneDoneMetrics.buttonTop)
            .padding(.bottom, SceneDoneMetrics.buttonBottom)
        }
        .skinBackground(.strong)
        .sensoryFeedback(.success, trigger: appearTick)
        .onAppear { appearTick += 1 }
        .onDisappear { Speaker.shared.stop(owner: speechOwner) }
    }

    /// 말풍선이 없으면 기리만 가운데, 있으면 기리 왼쪽(여백 16) + 말풍선(최대 3줄, 0.15초 뒤) (4.2).
    /// 접근성 글자 크기에서는 기리 80을 가운데 두고 말풍선을 그 아래 8에 전체 폭으로 둔다 (4.4).
    @ViewBuilder
    private func giri(line: String?, side: CGFloat) -> some View {
        if let line {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    CelebrationCharacter(side: side, showsBadge: false)
                    GiriSpeechRow(pose: .happy, text: line, size: side, maxLines: 3, breathes: false)
                }
            } else {
                GiriSpeechRow(pose: .happy, text: line, size: side, maxLines: 3, breathes: false, bubbleDelay: 0.15,
                              customFigure: AnyView(CelebrationCharacter(side: side, showsBadge: false)))
            }
        } else {
            CelebrationCharacter(side: side, showsBadge: false)
                .frame(maxWidth: .infinity)
        }
    }
}

/// 진행 줄 "히라가나 46자 중 12자" + 막대 120×8 (4.2, completion-polish.md 3.3~3.5).
/// 글은 처음부터 지금 값, 막대는 지난 값에서 0.4초 뒤 0.35초 `easeOut`로 지금 값까지 한 번 찬다. 동작 줄이기면 처음부터 지금 값.
/// 한 줄 폭이 내용 폭을 넘으면 글 아래 8에 막대(폭 min(240, 내용 폭)).
struct SceneProgressLine: View {
    let progress: SceneProgress

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fill: Double?

    var body: some View {
        let shown = fill ?? (reduceMotion ? progress.fill : progress.fillBefore)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                label
                bar(shown).frame(width: SceneDoneMetrics.barWidth)
            }
            VStack(spacing: 8) {
                label.multilineTextAlignment(.center)
                bar(shown).frame(maxWidth: SceneDoneMetrics.barWidthWrapped)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(progress.text)
        .task {
            guard !reduceMotion else {
                fill = progress.fill
                return
            }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.35)) { fill = progress.fill }
        }
    }

    private var label: some View {
        Text(progress.text)
            .font(.body)
            .monospacedDigit()
            .foregroundStyle(Color.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func bar(_ value: Double) -> some View {
        ChapterBar(fill: value, height: SceneDoneMetrics.barHeight, animation: nil)
            .accessibilityHidden(true)
    }
}

/// "이제 읽을 수 있는 {장면} 단어" + 스피커 아이콘, 단어 칸 44 (4.2, completion-polish.md 2.3).
/// 칸을 누르면 그 단어 소리. 다른 단어를 누르면 앞 소리를 끊는다. 햅틱 없음, 자동 재생 없음.
/// 소리가 꺼져 있거나 소리 파일이 없는 단어는 모양 그대로 누를 수 없다. 아이콘은 들을 수 있는 단어가 하나라도 있을 때만.
private struct GoalWordsBlock: View {
    let title: String
    let words: [TripWord]
    let owner: UUID

    @Environment(ProgressStore.self) private var store

    var body: some View {
        let playable = Set(words.filter { store.soundOn && $0.voice.isAvailable }.map(\.text))
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSecondary)
                    .multilineTextAlignment(.center)
                if !playable.isEmpty { SpeakerBadge() }
            }
            .accessibilityElement(children: .combine)
            CenteredFlow(spacing: 16, lineSpacing: 8) {
                ForEach(words) { word in
                    cell(word, playable: playable.contains(word.text))
                }
            }
        }
        // 마지막 줄 칸의 아래 8(글자 아래 빈칸)을 다음 간격과 겹친다.
        .padding(.bottom, -8)
    }

    @ViewBuilder
    private func cell(_ word: TripWord, playable: Bool) -> some View {
        let label = KanaText(text: word.text, size: 22, weight: .bold)
            .foregroundStyle(Color.ink)
            .frame(minWidth: SceneDoneMetrics.wordCell, minHeight: SceneDoneMetrics.wordCell)
            .contentShape(Rectangle())
        if playable {
            Button {
                Speaker.shared.speak(.word(word), owner: owner)
            } label: {
                label
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(KanaText.japanese(word.text)))
            .accessibilityHint(L.listenPlay)
        } else {
            label
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(KanaText.japanese(word.text)))
        }
    }
}

// MARK: - 2장 받은 것

/// C2 2장 (5번). 핵심 행동: 받은 엔과 열린 것을 확인하고 지도로 돌아간다. 기리 없음, 움직임은 동전 하나.
struct SceneRewardsView: View {
    let scene: TripScene
    let summary: SceneRewardsSummary
    let onClose: () -> Void

    @Environment(ProgressStore.self) private var store
    @State private var blockHeight: CGFloat = 0
    /// 주 버튼을 눌렀다. 동전을 멈추고 아직 안 난 소리를 내지 않는다 (5.3, 6.5).
    @State private var closing = false
    @AccessibilityFocusState private var coinsFocused: Bool

    var body: some View {
        let items = store.rewardCatalog.items(forScene: scene.id).filter { summary.itemIDs.contains($0.id) }
        let backdrop = summary.backdropID.flatMap { SkinStore.shared.backdrops.backdrop(id: $0) }
        VStack(spacing: 0) {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        if summary.coins > 0 {
                            coins
                        }
                        if let header = summary.header {
                            unlocked(header: header, items: items, backdrop: backdrop)
                                .padding(.top, summary.coins > 0 ? 32 : 0)
                        }
                    }
                    .padding(.horizontal, SceneDoneMetrics.textMargin)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { blockHeight = $0 }
                    .padding(.top, SceneDoneMetrics.pageTwoTop(contentArea: geo.size.height, block: blockHeight))
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            PrimaryButton(title: L.backToSceneList) {
                closing = true
                onClose()
            }
            .padding(.horizontal, SceneDoneMetrics.buttonSide)
            .padding(.top, SceneDoneMetrics.buttonTop)
            .padding(.bottom, SceneDoneMetrics.buttonBottom)
        }
        .skinBackground(.strong)
        .onAppear {
            // 화면 전환 페이드(0.2초)가 끝난 뒤 받은 엔으로 초점을 옮긴다 (5.4).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { coinsFocused = true }
        }
    }

    /// 동전 64 / 16 / "{n}엔을 받았어요" / (8 / 마일스톤 줄). VoiceOver에서는 한 요소 (5.4).
    private var coins: some View {
        VStack(spacing: 0) {
            CoinPopView(active: !closing, soundOn: store.soundOn)
            Text(L.coinsReceived(summary.coins))
                .font(.title2.bold())
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 16)
            if summary.milestoneCoins > 0 {
                Text(L.hiraganaMilestone(summary.milestoneCoins))
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.coinsLabel ?? "")
        .accessibilityFocused($coinsFocused)
    }

    /// 머리 / 16 / 썸네일 줄(아이템 64, 홈 바탕 128×64, 사이 16, 넘치면 줄 사이 16). 이름·발음 없음, 누를 수 없음.
    private func unlocked(header: String, items: [RewardItem], backdrop: Backdrop?) -> some View {
        let corner = RoundedRectangle(cornerRadius: SceneDoneMetrics.thumbCorner)
        return VStack(spacing: 16) {
            Text(header)
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
                .multilineTextAlignment(.center)
            if !items.isEmpty || backdrop != nil {
                CenteredFlow(spacing: 16, lineSpacing: 16) {
                    ForEach(items) { item in
                        ItemThumbnail(item: item, size: SceneDoneMetrics.thumb)
                            .background(Color.cardBackground, in: corner)
                            .cardOutline(cornerRadius: SceneDoneMetrics.thumbCorner)
                    }
                    if let backdrop {
                        // 홈 바탕은 맨 끝, 2:1 칸 (home-backdrop.md 5.2). 그림은 테두리 안쪽 2pt.
                        Image(backdrop.thumbAssetName)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: SceneDoneMetrics.thumb * 2 - 4, height: SceneDoneMetrics.thumb - 2)
                            .frame(width: SceneDoneMetrics.thumb * 2, height: SceneDoneMetrics.thumb)
                            .background(Color.cardBackground, in: corner)
                            .clipShape(corner)
                            .cardOutline(cornerRadius: SceneDoneMetrics.thumbCorner)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(itemsLabel(header: header, items: items, backdrop: backdrop)))
    }

    /// "새 아이템 2개가 열렸어요, のれん 노렌이 걸린 가게 앞, たまご 달걀말이". 이름은 화면에 없지만 레이블에 남긴다 (5.4).
    private func itemsLabel(header: String, items: [RewardItem], backdrop: Backdrop?) -> AttributedString {
        let label = items.reduce(AttributedString(header)) { label, item in
            label + AttributedString(", ") + KanaText.japanese(item.kana ?? "") + AttributedString(" \(item.nameKo)")
        }
        guard backdrop != nil else { return label }
        return label + AttributedString(", " + L.backdropBundleLabel(scene.name))
    }
}
