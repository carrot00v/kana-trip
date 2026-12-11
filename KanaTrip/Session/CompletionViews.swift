import SwiftUI

// 보상 연동: 재화 지급 키는 코스 id(`sushi-a`, `sushi-b`, `sushi-write`)이고, 코스를 처음 끝낼 때마다 100엔이다.
// 장면의 아이템은 쓰기 코스를 처음 끝낼 때 열린다. 지급 자리는 `CourseRun.complete()` → `ProgressStore.complete(_:progress:)`.

/// C1 코스 완료 (scene-flow.md 12.1). 읽기 코스를 처음 끝냈을 때와 끝낸 코스를 다시 했을 때 나온다.
struct CourseDoneView: View {
    let run: CourseRun
    /// 이번 지급. 다시 한 코스면 받은 엔이 0이라 받은 엔 줄을 그리지 않는다.
    let grant: RewardGrant
    /// 같은 덮개 안에서 다음 코스를 시작한다.
    let onContinue: (TripCourse) -> Void
    let onClose: () -> Void

    @Environment(ProgressStore.self) private var store
    @State private var appearTick = 0

    var body: some View {
        let library = ContentLibrary.shared
        let next = run.isReplay ? nil : library.course(after: run.course)
        let confused = run.isReplay ? [] : (run.progress.wrong + run.progress.guided).filter { !BoxRules.notBoxed.contains($0) }
        CompletionLayout(giriLine: giriLine, level: .medium) {
            Text(L.courseDone(scene: run.scene.name, course: L.courseName(run.course))).font(.title2.bold())
            Text(summary).font(.body).foregroundStyle(Color.inkSecondary)
        } detail: {
            VStack(spacing: 16) {
                CourseOrderLine(scene: run.scene, next: next)
                if !confused.isEmpty {
                    Text(L.confusedReturns(confused))
                        .font(.subheadline)
                        .foregroundStyle(Color.ink)
                }
                if grant.coins > 0 {
                    CoinsReceivedLine(received: grant.coins, balance: grant.balance)
                        .padding(.top, 8)
                }
            }
        } buttons: {
            if let next {
                PrimaryButton(title: L.courseStartTitle(L.courseName(next))) {
                    onContinue(next)
                }
                Button(action: onClose) {
                    Text(L.stopHere)
                        .font(.headline)
                        .foregroundStyle(SkinColor.accentText)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                // 코스를 닫으면 늘 지도로 돌아간다 (home-map.md 3.4).
                PrimaryButton(title: L.backToSceneList, action: onClose)
            }
        }
        .sensoryFeedback(.success, trigger: appearTick)
        .onAppear { appearTick += 1 }
    }

    /// 같이 다녀온 느낌만 더한다. 제목·요약과 같은 말을 되풀이하지 않는다 (giri-companion.md 3.9, 3.11).
    private var giriLine: String {
        let completion: GiriSpeech.Completion
        if run.isReplay {
            completion = run.course.isWriting ? .writingReplay : .stepReplay
        } else if let step = run.step, step.index == 0, let next = ContentLibrary.shared.step(after: step) {
            completion = .stepA(step: step.speechName, next: next.speechName)
        } else {
            completion = .stepB
        }
        return GiriSpeech.completion(completion)
    }

    private var summary: String {
        guard run.step != nil else { return L.writingSummary(run.progress.newKana.count) }
        let chapters = run.chapters
        let kana = chapters.first { $0.kind == .newKana }?.items.count { if case .kana = $0 { true } else { false } } ?? 0
        let rules = chapters.first { $0.kind == .rules }?.items.count ?? 0
        let words = chapters.first { $0.kind == .words }?.total ?? 0
        return L.readingSummary(kana: kana, rules: rules, words: words)
    }
}

/// 코스 순서 줄 "✓ 간판 읽기 › 메뉴 읽기 › 쓰기" (scene-flow.md 12.1 4번). 끝낸 코스는 체크, 다음 코스는 굵게 + 노랑 캡슐.
private struct CourseOrderLine: View {
    let scene: TripScene
    let next: TripCourse?

    @Environment(ProgressStore.self) private var store

    var body: some View {
        let courses = ContentLibrary.shared.courses(in: scene)
        HStack(spacing: 4) {
            ForEach(Array(courses.enumerated()), id: \.element.id) { offset, course in
                if offset > 0 {
                    Text("›").foregroundStyle(Color.inkSecondary)
                }
                let done = store.isCompleted(course)
                let isNext = course.id == next?.id
                HStack(spacing: 2) {
                    if done { Image(systemName: "checkmark").font(.footnote.bold()) }
                    Text(L.courseName(course)).fontWeight(isNext ? .bold : .regular)
                }
                .foregroundStyle(isNext ? Color.ink : Color.inkSecondary)
                .padding(.horizontal, isNext ? 8 : 0)
                .frame(height: 22)
                .background {
                    if isNext { Capsule().fill(Color.highlight.opacity(0.45)) }
                }
            }
        }
        .font(.subheadline)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.courseOrderLabel(courses.map(L.courseName), doneCount: courses.count { store.isCompleted($0) }))
    }
}

// C2 장면 완료는 SceneDoneViews.swift (scene-done-split.md).

/// 완료 화면의 배치. 캐릭터 아래 끝이 내용 영역 높이의 위에서 3분의 1에 오고 버튼은 아래에 고정된다.
struct CompletionLayout<Texts: View, Detail: View, Buttons: View>: View {
    /// 기리 말풍선 (3.11의 C1, C2).
    let giriLine: String
    /// 스킨 강도: C1 중, C2 강 (app-skin.md 4.1).
    let level: SkinLevel
    @ViewBuilder let texts: Texts
    @ViewBuilder let detail: Detail
    @ViewBuilder let buttons: Buttons

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        // 접근성 글자 크기에서는 캐릭터를 줄여 글자 자리를 먼저 지킨다 (visual-rules.md 8.1).
        let characterSide: CGFloat = typeSize.isAccessibilitySize ? 80 : 120
        VStack(spacing: 0) {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 24) {
                        giri(side: characterSide)
                        VStack(spacing: 24) {
                            VStack(spacing: 8) { texts }
                                .multilineTextAlignment(.center)
                            detail
                        }
                        .padding(.horizontal, 20)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                    // 캐릭터 아래 끝을 위에서 3분의 1에 두되, 모자라면 위 여백부터 줄인다. 최소 24pt (reward-flow.md 6.2).
                    // 내용 영역은 아래 버튼 영역(버튼 사이 4pt 포함)을 뺀 실제 높이다.
                    .padding(.top, max(min(geo.size.height / 3 - characterSide, geo.size.height - contentHeight), 24))
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            VStack(spacing: 4) { buttons }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)
        }
        .skinBackground(level)
    }

    /// 기리는 왼쪽(여백 16pt), 말풍선은 오른쪽. 말풍선은 등장 0.15초 뒤 뜬다 (giri-companion.md 3.9, 5.2).
    /// 큰 글자 크기에서는 기리 80pt를 가운데 두고 말풍선을 그 아래 8pt에 전체 폭으로 둔다 (6.2).
    @ViewBuilder
    private func giri(side: CGFloat) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 8) {
                CelebrationCharacter(side: side)
                GiriSpeechRow(pose: .happy, text: giriLine, size: side, maxLines: 3, breathes: false)
            }
        } else {
            GiriSpeechRow(pose: .happy, text: giriLine, size: side, maxLines: 3, breathes: false, bubbleDelay: 0.15,
                          customFigure: AnyView(CelebrationCharacter(side: side)))
        }
    }
}

/// 완료 화면의 웃는 캐릭터와 체크 배지. 장식이라 VoiceOver에서 읽지 않는다.
/// 나타날 때 한 번 나온다: 크기와 팔은 Lottie `appear` 마커, 불투명도는 SwiftUI 0 → 1(0.2초 easeOut) (giri-companion.md 5.2.7).
/// "동작 줄이기"가 켜져 있으면 처음부터 제 모습이다 (visual-rules.md 6.2, 7.2).
/// C2 1장은 체크 배지가 없다 (scene-done-split.md 4.2, giri-companion.md 3.9).
struct CelebrationCharacter: View {
    let side: CGFloat
    var showsBadge = true

    @Environment(ProgressStore.self) private var store

    /// 배지 지름과, 캐릭터 사각형의 오른쪽 아래 꼭짓점에서 배지 중심까지의 거리.
    private static let badgeSize: CGFloat = 32
    private static let badgeInset: CGFloat = 16
    private static let badgeRing: CGFloat = 3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        let shown = appeared || reduceMotion
        GiriView(pose: .happy, outfit: store.giriOutfit, side: side, entrance: true)
            .overlay {
                if showsBadge { badge }
            }
            .opacity(shown ? 1 : 0)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.2)) { appeared = true }
            }
    }

    private var badge: some View {
                Image(systemName: "checkmark.circle.fill")
                    .resizable()
                    .frame(width: Self.badgeSize, height: Self.badgeSize)
                    .foregroundStyle(Color.correct)
                    .padding(Self.badgeRing)
                    .background(SkinColor.background, in: Circle())
                    .position(x: side - Self.badgeInset, y: side - Self.badgeInset)
    }
}

/// 글자 줄(34pt). 표시할 글자 아래에는 `HighlightStrong` 점을 붙인다.
struct KanaRow: View {
    let kana: [String]
    let marked: Set<String>

    var body: some View {
        HStack(spacing: 16) {
            ForEach(kana, id: \.self) { char in
                VStack(spacing: 4) {
                    KanaText(text: char, size: 34)
                    Circle()
                        .fill(Color.highlightStrong)
                        .frame(width: 6, height: 6)
                        .opacity(marked.contains(char) ? 1 : 0)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}
