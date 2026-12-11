import SwiftUI

// 코스 화면이 함께 쓰는 뼈대와 작은 부품.

/// 상단 바에 보여 줄 챕터 (scene-flow.md 4.1): "{챕터 이름} {i}/{N}"과 챕터 안의 진행 막대.
struct ChapterStatus: Equatable {
    let name: String
    /// 코스 안에서 이 챕터의 번호(1부터)와 챕터 수.
    let index: Int
    let count: Int
    /// 챕터 안에서 끝낸 항목 수와 항목 수. 틀린 문항은 맞힐 때까지 끝낸 것으로 세지 않는다.
    var done: Int
    var total: Int
    /// 다시 내는 문항이면 이름 옆에 되돌림 아이콘.
    var isRetry = false

    var fill: Double { total > 0 ? min(Double(done) / Double(total), 1) : 0 }
}

/// 상단 바: 닫기 + "{챕터 이름} {i}/{N}" (+ 되돌림 아이콘) + 칸 없는 막대 하나 (scene-flow.md 4.1).
struct SessionTopBar: View {
    let status: ChapterStatus
    let onClose: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L.close)
            .accessibilityHint(L.closeHint)

            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Text(status.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.ink)
                    // 큰 글자 크기에서 막대가 80pt보다 좁아지면 "i/N"을 뺀다(VoiceOver에는 남김).
                    if typeSize < .xxxLarge {
                        Text("\(status.index)/\(status.count)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Color.inkSecondary)
                    }
                    if status.isRetry {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.footnote.bold())
                            .foregroundStyle(Color.inkSecondary)
                    }
                }
                .lineLimit(1)
                .fixedSize()
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                ChapterBar(fill: status.fill)
                    .frame(minWidth: 80)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L.chapterBarLabel(status))
        }
        .padding(.leading, 4)
        .padding(.trailing, 16)
        .frame(height: 44)
    }
}

/// 진행 막대 하나. 높이 4pt, 모서리 2pt.
/// 진행 막대. 빈 곳 `InkSecondary` 0.2, 찬 곳 `AccentText`, 캡슐 모양.
/// 상단 바는 높이 4, C2 1장 진행 줄은 높이 8 (scene-done-split.md 4.2). 폭은 바깥 프레임이 정한다.
struct ChapterBar: View {
    let fill: Double
    var height: CGFloat = 4
    /// 값이 바뀔 때의 움직임. nil이면 바깥 트랜잭션(`withAnimation`)을 따른다.
    var animation: Animation? = .easeInOut(duration: 0.2)

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.inkSecondary.opacity(0.2))
                Capsule().fill(SkinColor.accentText)
                    .frame(width: geo.size.width * fill)
            }
        }
        .frame(height: height)
        .modifier(BarAnimation(animation: animation, fill: fill))
    }

    private struct BarAnimation: ViewModifier {
        let animation: Animation?
        let fill: Double

        func body(content: Content) -> some View {
            if let animation {
                content.animation(animation, value: fill)
            } else {
                content
            }
        }
    }
}

/// 코스 화면의 공통 배치: 상단 바, 내용, 아래 버튼 영역 (scene-flow.md 2.2).
struct SessionScaffold<Content: View, Bottom: View>: View {
    let status: ChapterStatus
    /// 스킨 강도 (app-skin.md 4.1). 학습·퀴즈 화면은 권장안 값.
    var level: SkinLevel = SkinPolicy.learningLevel
    let onClose: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let bottom: Bottom

    var body: some View {
        VStack(spacing: 0) {
            SessionTopBar(status: status, onClose: onClose)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            BottomBar { bottom }
        }
        .skinBackground(level)
    }
}

/// 아래 버튼 영역. 모든 코스 화면에서 같은 자리에 둔다.
struct BottomBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 12) { content }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
    }
}

struct PrimaryButton: View {
    let title: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: ButtonMetrics.labelHeight)
                // `.borderedProminent`는 다크에서도 글자를 흰색으로 그려 크림색 강조색 위에서 보이지 않는다.
                .foregroundStyle(SkinColor.accentForeground)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: ButtonMetrics.cornerRadius))
        .tint(SkinColor.accent)
        .controlSize(.large)
        .disabled(!enabled)
    }
}

struct SecondaryButton: View {
    let title: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: ButtonMetrics.secondaryLabelWidth)
                .frame(minHeight: ButtonMetrics.labelHeight)
                // 앱 루트의 `.foregroundStyle(Ink, …)`가 `.bordered`의 tint 글자색을 덮으므로 글자색을 직접 준다 (app-skin.md 1.1).
                .foregroundStyle(SkinColor.accentText)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: ButtonMetrics.cornerRadius))
        .tint(SkinColor.accentText)
        .controlSize(.large)
        .disabled(!enabled)
    }
}

enum ButtonMetrics {
    /// `.controlSize(.large)`의 위아래 여백과 합쳐 버튼 높이가 56pt가 되게 하는 글자 영역 높이.
    static let labelHeight: CGFloat = 28
    /// 보조 버튼의 폭 112pt에서 좌우 여백을 뺀 글자 영역 폭.
    static let secondaryLabelWidth: CGFloat = 72
    /// 주 버튼과 보조 버튼의 모서리 반지름.
    static let cornerRadius: CGFloat = 16
}

/// 시스템 글꼴로 쓰는 가나. 한국어 기기에서도 일본어 글꼴로 그리고 VoiceOver가 일본어로 읽게 한다.
struct KanaText: View {
    let text: String
    let size: CGFloat
    var weight: Font.Weight = .regular

    var body: some View {
        Text(Self.japanese(text))
            .font(.system(size: size, weight: weight))
            .environment(\.locale, Locale(identifier: "ja"))
    }

    static func japanese(_ text: String) -> AttributedString {
        var string = AttributedString(text)
        string.languageIdentifier = "ja"
        return string
    }
}

/// 발음 소리가 켜져 있을 때 글자 옆에 붙는 아이콘.
struct SpeakerBadge: View {
    var body: some View {
        Image(systemName: "speaker.wave.2.fill")
            .font(.subheadline)
            .foregroundStyle(Color.inkSecondary)
            .accessibilityHidden(true)
    }
}

extension View {
    /// 코스 안에서 항목이 바뀔 때 내용만 0.2초 페이드로 바꾼다. "동작 줄이기"가 켜져 있으면 바로 바꾼다.
    func fadeOnChange<Key: Hashable>(of key: Key) -> some View {
        modifier(FadeOnChange(key: key))
    }

    /// 발음 소리가 켜져 있고 `enabled`일 때만 눌러서 글자 하나(`.kana`) 또는 단어 전체(`.word`)를 들을 수 있게 한다.
    func speaks(_ sound: SpeakTarget, enabled: Bool) -> some View {
        modifier(SpeakOnTap(sound: sound, enabled: enabled))
    }
}

private struct FadeOnChange<Key: Hashable>: ViewModifier {
    let key: Key
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        ZStack {
            content
                .id(key)
                .transition(.opacity)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: key)
    }
}

/// 누르면 처음부터 다시 읽고, 이 화면이 사라지면(다음 항목, 닫기) 이 화면이 시작한 소리를 멈춘다.
private struct SpeakOnTap: ViewModifier {
    let sound: SpeakTarget
    let enabled: Bool
    @State private var owner = UUID()

    func body(content: Content) -> some View {
        Group {
            if enabled {
                content
                    .contentShape(Rectangle())
                    .onTapGesture { Speaker.shared.speak(sound, owner: owner) }
            } else {
                content
            }
        }
        .onDisappear { Speaker.shared.stop(owner: owner) }
    }
}
