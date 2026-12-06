import SwiftUI

// 챕터 시작(CS), 새 글자(N1), 닮은 글자(N2) 화면 (docs/design/scene-flow.md 4.2, 7.1, 7.2).

/// CS 챕터 시작 화면. 코스 이름(작게), 번호 "i / N", 챕터 이름(크게), 할 일 한 줄, 주 버튼. 기리는 두지 않는다.
struct ChapterIntroView: View {
    let courseName: String
    let status: ChapterStatus
    let task: String
    /// 챕터 중간에서 이어 들어왔으면 "이어서 하기".
    let isResume: Bool
    let onClose: () -> Void
    let onStart: () -> Void

    var body: some View {
        SessionScaffold(status: ChapterStatus(name: status.name, index: status.index, count: status.count, done: 0, total: status.total),
                        onClose: onClose) {
            GeometryReader { proxy in
                VStack(spacing: 0) {
                    Text(courseName)
                        .font(.footnote)
                        .foregroundStyle(Color.inkSecondary)
                        .frame(minHeight: 20)
                    Text(L.chapterNumber(status.index, of: status.count))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Color.inkSecondary)
                        .frame(minHeight: 22)
                        .padding(.top, 8)
                    Text(status.name)
                        .font(.largeTitle.bold())
                        .foregroundStyle(Color.ink)
                        .padding(.top, 8)
                    Text(task)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                // 묶음의 가운데를 내용 영역 높이의 42% 지점에 둔다 (4.2).
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.42)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L.chapterIntroLabel(course: courseName, index: status.index, count: status.count,
                                                    name: status.name, task: task))
        } bottom: {
            PrimaryButton(title: isResume ? L.chapterResume : L.chapterStart, action: onStart)
        }
        #if DEBUG
        .task {
            guard DebugAutoAnswer.enabled else { return }
            try? await Task.sleep(for: .milliseconds(1000))
            if !Task.isCancelled { onStart() }
        }
        #endif
        .onAppear {
            AccessibilityNotification.Announcement(
                L.chapterIntroLabel(course: courseName, index: status.index, count: status.count, name: status.name, task: task)
            ).post()
        }
    }
}

/// N1 새 글자: 글자(번호·고리 없음), 로마자, 외우는 힌트 한 줄(기리). 판정 없음 (7.1).
struct NewKanaView: View {
    let kana: Kana
    let hint: String?
    let status: ChapterStatus
    let nextTitle: String
    let onClose: () -> Void
    let onNext: () -> Void

    @Environment(ProgressStore.self) private var store
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var owner = UUID()

    var body: some View {
        SessionScaffold(status: status, onClose: onClose) {
            GeometryReader { proxy in
                let side = min(240, proxy.size.width - 135)
                ScrollView {
                    VStack(spacing: 0) {
                        Button(action: play) {
                            KanaGlyphView(kana: kana, side: side)
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(store.soundOn)
                        HStack(spacing: 4) {
                            Text(kana.romaji).font(.system(.title, design: .rounded))
                            if store.soundOn { SpeakerBadge() }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                        .onTapGesture { play() }
                        .padding(.top, 8)
                        .accessibilityHidden(true)
                        GiriSpeechRow(pose: .point, text: hint, size: 96, maxLines: 2, reservedLines: 2,
                                      expandsAtLargeType: true)
                            .padding(.top, 16)
                    }
                    .frame(width: proxy.size.width)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .accessibilityElement(children: .contain)
        } bottom: {
            if store.soundOn {
                SecondaryButton(title: L.listenReplay, action: play)
            }
            PrimaryButton(title: nextTitle, action: onNext)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            if store.soundOn, !voiceOver { play() }
        }
        .onDisappear { Speaker.shared.stop(owner: owner) }
    }

    private func play() {
        guard store.soundOn else { return }
        Speaker.shared.speak(kana.char, as: .kana, owner: owner)
    }
}

/// N2 닮은 글자: 두 글자를 나란히, 각각 소리, 다른 점 한 줄 (7.2). 자동 재생 없음.
struct PairCompareView: View {
    let kana: Kana
    let partner: Kana
    let line: String?
    let status: ChapterStatus
    let nextTitle: String
    let onClose: () -> Void
    let onNext: () -> Void

    @Environment(ProgressStore.self) private var store
    @State private var owner = UUID()

    var body: some View {
        SessionScaffold(status: status, onClose: onClose) {
            GeometryReader { proxy in
                let tile = min(160, (proxy.size.width - 32 - 16) / 2)
                ScrollView {
                    VStack(spacing: 16) {
                        HStack(spacing: max(16, proxy.size.width - 32 - 2 * tile)) {
                            column(kana, side: tile)
                            column(partner, side: tile)
                        }
                        GiriSpeechRow(pose: .point, text: line ?? L.pairFallback(partner.char), size: 96, maxLines: 3,
                                      reservedLines: 3, expandsAtLargeType: true)
                    }
                    .frame(width: proxy.size.width)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        } bottom: {
            PrimaryButton(title: nextTitle, action: onNext)
        }
        .onDisappear { Speaker.shared.stop(owner: owner) }
    }

    private func column(_ kana: Kana, side: CGFloat) -> some View {
        Button {
            if store.soundOn { Speaker.shared.speak(kana.char, as: .kana, owner: owner) }
        } label: {
            VStack(spacing: 8) {
                KanaGlyphView(kana: kana, side: side)
                HStack(spacing: 4) {
                    Text(kana.romaji).font(.system(.title2, design: .rounded))
                    if store.soundOn { SpeakerBadge() }
                }
                .frame(height: 34)
                .foregroundStyle(Color.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(store.soundOn)
        .accessibilityLabel(Text(KanaText.japanese(kana.char)) + Text(", \(kana.romaji)"))
        .accessibilityHint(store.soundOn ? L.soundOf(kana.char) : "")
    }
}
