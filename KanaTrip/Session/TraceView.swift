import SwiftUI

/// L2 따라 쓰기 (docs/design/scene-flow.md 11.1). 쓰기 코스에서 글자마다 1번. 획 번호·고리 표시·쓰기 포인트는 여기서 본다.
/// 판정을 통과할 때까지 다시 쓴다. 틀린 글자로 기록하지 않는다.
struct TraceView: View {
    let kana: Kana
    /// 쓰기 포인트. 탁음 글자(W)는 탁점 찍는 순서 (rule-cards.md 1.6).
    let tip: String?
    let status: ChapterStatus
    let nextTitle: String
    let onClose: () -> Void
    let onNext: () -> Void

    @Environment(ProgressStore.self) private var store
    @Environment(\.isSmallScreen) private var isSmallScreen
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var attempt = WritingAttempt()
    @State private var isDrawing = false

    var body: some View {
        SessionScaffold(status: status, onClose: onClose) {
            GeometryReader { proxy in
                traceBody(area: proxy.size)
            }
        } bottom: {
            let finished = attempt.isFinished(strokeCount: kana.strokes.count)
            Group {
                SecondaryButton(title: L.rewrite, enabled: attempt.doneCount > 0 || attempt.mistakes > 0) {
                    attempt = WritingAttempt()
                }
                PrimaryButton(title: nextTitle, enabled: finished, action: onNext)
            }
            .allowsHitTesting(!isDrawing)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// 따라 쓰기의 기리 크기와 말풍선 줄 수 (giri-companion.md 2.4.2, 3.5).
    /// 캔버스 한 변 = min(폭 − 32, 남는 높이)가 300pt 이상이 되게 줄 수 4 → 1, 그다음 기리 96 → 80 → 72pt 순서로 줄인다.
    /// 문구가 같은 글자 안에서 바뀌지 않으므로 글자 하나 안에서는 값이 바뀌지 않는다.
    static func traceGiri(tip: String, in area: CGSize, isSmallScreen: Bool, typeSize: DynamicTypeSize) -> (size: CGFloat, lines: Int) {
        // 글자 정보 줄 52 + 판정 줄 + VStack 간격 8 × 4
        let others = 52 + VerdictLine.height + 32
        let showsFigure = !typeSize.isAccessibilitySize
        let sizes: [CGFloat] = isSmallScreen ? [80, 72] : [96, 80, 72]
        for size in sizes {
            for lines in stride(from: 4, through: 1, by: -1) {
                let bubble = GiriSpeechRow.bubbleHeight(for: tip, maxLines: lines, screenWidth: area.width, size: size,
                                                        showsFigure: showsFigure, typeSize: typeSize)
                let row = showsFigure ? max(size, bubble) : bubble
                let canvas = min(area.width - 32, area.height - others - row)
                if canvas >= 300 { return (size, lines) }
            }
        }
        // 지금 기기와 글자 크기에서는 오지 않는다. 캔버스는 남는 높이만큼 작아진다 (2.4.2의 3단계).
        return (sizes.last ?? 72, 1)
    }

    private func traceBody(area: CGSize) -> some View {
        let tip = GiriSpeech.writingTip(tip)
        let library = ContentLibrary.shared
        // 다른 글자를 쓴 것 같으면 쓰기 포인트 대신 그 안내 (katakana-tips.md 5번). 다음 획을 그으면 돌아온다.
        let hint = GiriSpeech.writingHint(char: kana.char, strokeCount: kana.strokes.count, feedback: attempt.feedback,
                                          rival: KanaStrokeStore.rivalChar(of: kana, at: attempt.lookedLike), lookup: library)
        // 말풍선 크기는 글자 안에서 바뀌지 않게 쓰기 포인트와 나올 수 있는 안내 가운데 긴 것으로 잡는다.
        let rivals = KanaStrokeStore.rivals(of: kana).indices.compactMap { KanaStrokeStore.rivalChar(of: kana, at: $0) }
        let longest = ([tip] + GiriSpeech.possibleWritingHints(char: kana.char, lookup: library, rivals: rivals))
            .max { $0.count < $1.count } ?? tip
        // 쓰기 화면은 글자 크기가 accessibility1에서 멈춘다(아래 `.dynamicTypeSize`).
        let giri = Self.traceGiri(tip: longest, in: area, isSmallScreen: isSmallScreen, typeSize: min(typeSize, .accessibility1))
        return VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    KanaText(text: kana.char, size: 34)
                    Text(kana.romaji).font(.title2).foregroundStyle(Color.inkSecondary)
                    if store.soundOn { SpeakerBadge() }
                }
                .speaks(kana: kana.char, enabled: store.soundOn)
                Spacer()
            }
            .frame(height: 52)
            .padding(.horizontal, 20)

            // 쓰는 동안 옆에서 쓰기 포인트를 말한다. 획마다 반응하지 않고, 글자를 완성하면 웃으며 깡충 뛴다 (3.5).
            // 쓰기 화면이라 숨쉬지 않는다 (5.2).
            let finished = attempt.isFinished(strokeCount: kana.strokes.count)
            GiriSpeechRow(
                pose: finished ? .happy : .talk,
                text: hint ?? tip,
                size: giri.size,
                maxLines: giri.lines,
                breathes: false,
                limitsLinesAtLargeType: true
            )

            Spacer(minLength: 0)

            VerdictLine.forAttempt(attempt.feedback, idleText: L.traceHint)

            WritingPad(kana: kana, showGuide: true, attempt: $attempt, isDrawing: $isDrawing)
                .padding(.horizontal, 16)
        }
    }

}
