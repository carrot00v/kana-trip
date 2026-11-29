import SwiftUI

/// R 읽기 규칙 카드 (docs/design/rule-cards.md 1번, quiz-rules.md 12.1).
/// 카드 화면(바꿈 패널, 규칙 한 줄, 기리, 예시 카드) → 확인 문제 1개. 확인 문제는 채점·기록하지 않고 맞힐 때까지 다시 낸다.
/// 카드 하나가 배우기 항목 하나이고, 확인 문제를 맞히고 주 버튼을 누를 때 끝낸 것으로 저장한다.
struct RuleCardView: View {
    let card: RuleCard
    /// 이 카드를 볼 때 읽히는 칸(이 카드의 규칙 포함). 예시 카드의 글자 모양과 "이제 읽는 글자" 줄에 쓴다.
    let readable: Set<String>
    let progress: PartProgress
    /// 확인 문제를 맞힌 뒤 주 버튼 문구 ("다음", "단어 읽기 시작", "퀴즈 시작").
    let doneTitle: String
    let onClose: () -> Void
    let onDone: () -> Void

    @Environment(ProgressStore.self) private var store
    @Environment(\.isSmallScreen) private var isSmallScreen
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var checking = false
    /// 확인 문제를 다시 낼 때마다 올려서 보기를 새로 섞는다.
    @State private var checkSerial = 0
    @State private var lastCorrect: Bool?

    var body: some View {
        if checking {
            check.fadeOnChange(of: checkSerial)
        } else {
            SessionScaffold(progress: progress, onClose: onClose) {
                cardBody
            } bottom: {
                PrimaryButton(title: L.next) { checking = true }
            }
        }
    }

    // MARK: - 카드

    private var cardBody: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    RuleCardHeader(card: card)
                        .padding(.top, 8)
                        .padding(.horizontal, 20)

                    RulePanel(card: card, side: RulePanel.side(width: proxy.size.width, pair: card.pair, small: isSmallScreen),
                              soundOn: store.soundOn)
                        .padding(.top, 8)

                    Text(card.line)
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(typeSize >= .xLarge ? nil : 2)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                        .accessibilityLabel(card.lineLabel ?? card.line)

                    GiriSpeechRow(pose: .point, text: card.giri ?? L.ruleGiriFallback, size: isSmallScreen ? 80 : 96,
                                  maxLines: isSmallScreen ? 3 : 4, expandsAtLargeType: true)
                        .padding(.top, 8)

                    // 남는 높이는 기리 줄과 예시 카드 사이에 둔다. 예시 카드가 주 버튼 바로 위에 오게 (1.4).
                    Spacer(minLength: 12)

                    RuleExampleCard(card: card, readable: readable, soundOn: store.soundOn)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                }
                .frame(width: proxy.size.width)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    // MARK: - 확인 문제

    private var checkItem: QuizItem {
        let wrongs = card.check.choices.filter { $0 != card.check.answer }.map {
            QuizItem.Wrong(romaji: $0, changedIndex: nil, original: nil)
        }
        return QuizItem(id: checkSerial, kind: .readingChoice, kana: card.check.prompt, word: card.check.word,
                        answer: card.check.answer, wrongs: wrongs, isReview: false)
    }

    private var check: some View {
        // 틀리면 정답(판정 줄)과 규칙 한 줄(기리)을 보여 주고, "다시 풀기"로 같은 보기를 칸만 섞어 다시 낸다 (12.1).
        let header: QuizPartHeader = checkSerial == 0
            ? .position(name: L.ruleCheckName, index: 1, count: 1)
            : .retry(remaining: 1)
        return ChoiceQuestionView(
            header: header,
            giriQuestion: L.ruleCheckQuestion(card.check.prompt),
            item: checkItem,
            progress: progress,
            nextTitle: lastCorrect == false ? L.ruleCheckRetry : doneTitle,
            singleColumn: false,
            onClose: onClose,
            wrongLine: { _ in card.line },
            onAnswered: { picked in lastCorrect = picked == card.check.answer },
            onNext: {
                if lastCorrect == true {
                    onDone()
                } else {
                    lastCorrect = nil
                    checkSerial += 1
                }
            }
        ) { answered in
            RuleCheckProblem(card: card, readable: readable, answered: answered)
        }
        .id(checkSerial)
    }
}

/// 머리글 줄: "읽기 규칙 · 점 두 개 ゛" (1.4).
private struct RuleCardHeader: View {
    let card: RuleCard

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(L.ruleCardHeader).foregroundStyle(Color.inkSecondary)
            Text(" · ").foregroundStyle(Color.inkSecondary)
            Text(card.name).foregroundStyle(Color.ink)
            Text(" ")
            KanaText(text: card.mark, size: 17).foregroundStyle(Color.ink)
        }
        .font(.headline)
        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L.ruleCardHeader), \(card.name)")
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - 바꿈 패널

/// 바탕 → 결과 한 쌍 (1.3). 글자는 획 데이터로 그린다(탁음·반탁음, ー, ッ 포함).
/// 획 데이터가 없는 글자가 섞인 타일(っ, シャ의 ャ, チェ의 ェ)은 그 타일 전체를 시스템 일본어 글꼴로 그린다.
struct RulePanel: View {
    let card: RuleCard
    let side: CGFloat
    let soundOn: Bool

    /// 타일의 글자들을 모두 획으로 그릴 수 있으면 그 획 데이터. 하나라도 없으면 nil(글꼴로 그린다).
    static func strokeGlyphs(_ chars: String, library: ContentLibrary = .shared) -> [Kana]? {
        let glyphs = chars.map { library.glyphKana(String($0)) }
        guard !glyphs.isEmpty, glyphs.allSatisfy({ $0 != nil }) else { return nil }
        return glyphs.compactMap { $0 }
    }

    /// 탁점·반탁점 획(결과 글자의 획 가운데 바탕 글자에 없는 뒤쪽 획)의 중심과 크기. 109 좌표계. 획 데이터가 없으면 nil.
    static func markBox(card: RuleCard, library: ContentLibrary = .shared) -> CGRect? {
        guard [.dakuten, .handakuten].contains(card.rule),
              let base = library.glyphKana(card.pair.from), let result = library.glyphKana(card.pair.to),
              result.strokes.count > base.strokes.count else { return nil }
        let points = result.strokes.dropFirst(base.strokes.count).flatMap { $0 }
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// 글자 자리 한 칸의 변: min(T, floor((폭 − 96) ÷ n)). T는 작은 화면 104, 그 밖 128 (1.3).
    static func side(width: CGFloat, pair: RuleCard.Pair, small: Bool) -> CGFloat {
        let n = CGFloat(pair.from.count + pair.to.count)
        return min(small ? 104 : 128, floor((width - 96) / max(n, 1)))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            column(card.pair.from, romaji: Text(card.pair.fromRomaji).foregroundStyle(Color.inkSecondary), isResult: false)
            Image(systemName: "arrow.right")
                .font(.system(size: 22, weight: .bold))
                .dynamicTypeSize(.large)
                .foregroundStyle(Color.inkSecondary)
                .frame(width: 56, height: side)
                .accessibilityHidden(true)
            column(card.pair.to, romaji: resultRomaji, isResult: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    /// "と, ど로 바뀌어요". 작은 っ는 "つ, 작게 쓰면 っ, 한 박 쉼". 가나는 일본어로 읽는다 (1.10).
    private var label: Text {
        let from = Text(KanaText.japanese(card.pair.from))
        let to = Text(KanaText.japanese(card.pair.to))
        if let toLabel = card.pair.toLabel {
            return from + Text(", \(L.ruleSmallForm) ") + to + Text(", \(toLabel)")
        }
        return from + Text(", ") + to + Text(L.ruleChangesTo)
    }

    private var resultRomaji: Text {
        if let toLabel = card.pair.toLabel {
            return Text(toLabel).font(.system(size: 15, weight: .bold)).foregroundStyle(Color.ink)
        }
        let romaji = card.pair.toRomaji ?? ""
        guard let range = card.pair.emphasis, range.count == 2,
              range[0] >= 0, range[0] + range[1] <= romaji.count else {
            return Text(romaji).foregroundStyle(Color.ink)
        }
        let chars = Array(romaji)
        let head = String(chars[..<range[0]])
        let mid = String(chars[range[0]..<(range[0] + range[1])])
        let tail = String(chars[(range[0] + range[1])...])
        return (Text(head) + Text(mid).bold().underline() + Text(tail)).foregroundStyle(Color.ink)
    }

    private func column(_ chars: String, romaji: Text, isResult: Bool) -> some View {
        let silent = VoiceIndex.bundled?.isSilent(chars, as: .kana) == true
        // 두 자리 이상(しゃ)과 っ는 소리가 없다 (1.3 누르기).
        let speaks = soundOn && chars.count == 1 && !silent
        return VStack(spacing: 8) {
            tile(chars, isResult: isResult)
            HStack(spacing: 4) {
                // 로마자 줄은 글자 크기를 따르지 않는다(1.10, 22pt).
                romaji.font(.system(size: 22))
                if speaks { SpeakerBadge().dynamicTypeSize(.large) }
            }
            .frame(height: 28)
        }
        .speaks(kana: chars, enabled: speaks)
    }

    private func tile(_ chars: String, isResult: Bool) -> some View {
        let count = CGFloat(max(chars.count, 1))
        return ZStack {
            RoundedRectangle(cornerRadius: side * 0.16)
                .fill(Color.cardBackground)
            HStack(spacing: 0) {
                ForEach(Array(chars.enumerated()), id: \.offset) { _, _ in
                    CrossGuide().frame(width: side, height: side)
                }
            }
            if isResult { highlight(count: count) }
            HStack(spacing: 0) {
                if let glyphs = Self.strokeGlyphs(chars) {
                    ForEach(Array(glyphs.enumerated()), id: \.offset) { _, kana in
                        StrokeGlyph(kana: kana, side: side)
                    }
                } else {
                    ForEach(Array(chars.enumerated()), id: \.offset) { _, char in
                        KanaText(text: String(char), size: side * 0.72)
                            .foregroundStyle(Color.ink)
                            .frame(width: side, height: side)
                    }
                }
            }
        }
        .frame(width: side * count, height: side)
    }

    /// 규칙이 만든 부분 둘레의 형광펜 원 + 점선 원. 획 아래에 그린다 (1.3).
    /// 탁점·반탁점은 획 데이터의 점 획 둘레에 둔다. 그 밖(작은 글자, 장음, 획 데이터가 없는 글자)은 글자 안의 자리를 비율로 잡는다:
    /// 점·동그라미는 오른쪽 위, 작은 글자와 장음은 마지막 자리.
    private func highlight(count: CGFloat) -> some View {
        let box = Self.strokeGlyphs(card.pair.to) != nil ? Self.markBox(card: card) : nil
        let spot: (x: CGFloat, y: CGFloat, d: CGFloat) = if let box {
            (box.midX / KanaStrokeStore.viewBox, box.midY / KanaStrokeStore.viewBox,
             (max(box.width, box.height) + 14) / KanaStrokeStore.viewBox)
        } else {
            switch card.rule {
            case .dakuten, .handakuten: (0.80, 0.28, 0.34)
            case .sokuon, .yoon, .smallVowel: (count - 0.5, 0.58, 0.62)
            case .chouon: (count - 0.5, 0.5, 0.8)
            }
        }
        let diameter = max(28, side * spot.d)
        return ZStack {
            Circle().fill(Color.highlight.opacity(AppStyle.currentGlyphHighlightOpacity))
            Circle().strokeBorder(Color.highlightStrong, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
        }
        .frame(width: diameter, height: diameter)
        .position(x: side * spot.x, y: side * spot.y)
        .accessibilityHidden(true)
    }
}

/// 패널 타일 안의 획 데이터 글자. 바탕은 타일이 그리므로 획만 `Ink`로 그린다(시작점 번호·고리 표시 없음, 1.3).
private struct StrokeGlyph: View {
    let kana: Kana
    let side: CGFloat

    var body: some View {
        let scale = side / KanaStrokeStore.viewBox
        Canvas { context, _ in
            for stroke in kana.strokes {
                context.stroke(StrokeDrawing.path(stroke, scale: scale), with: .color(Color.ink),
                               style: StrokeDrawing.style(StrokeDrawing.strokeWidth * scale))
            }
        }
        .frame(width: side, height: side)
    }
}

/// 글자 자리의 십자 점선 (캔버스와 같은 모양).
private struct CrossGuide: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: size.width / 2, y: 0))
            path.addLine(to: CGPoint(x: size.width / 2, y: size.height))
            path.move(to: CGPoint(x: 0, y: size.height / 2))
            path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            context.stroke(path, with: .color(Color.inkSecondary.opacity(0.25)), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 예시 카드

/// 예시 카드 (1.5): "이제 읽는 글자" 줄 → 예 단어 행 → 덧붙임. 행을 누르면 소리.
struct RuleExampleCard: View {
    let card: RuleCard
    let readable: Set<String>
    let soundOn: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    /// "이제 읽는 글자": 예의 결과 글자 → 이 규칙으로 읽히는 나머지 파생 글자(오십음 순). 퀴즈에 내지 않는 글자(ぢ づ)와
    /// 두 자리 칸은 빼고 최대 5칸.
    static func nowReadable(card: RuleCard, readable: Set<String>, derived: [String: DerivedKana]) -> [String] {
        let usable = { (char: String) in
            char.count == 1 && readable.contains(char) && derived[char].map { $0.rule == card.rule && $0.inQuiz } == true
        }
        var result: [String] = []
        for char in card.examples.map(\.to) + derived.keys.sorted() where usable(char) && !result.contains(char) {
            result.append(char)
        }
        return Array(result.prefix(5))
    }

    /// 예 단어: 예에 적힌 그 단계 단어. 데이터 순서, 겹치면 하나. 글자 줄이 있으면 2개, 없으면 3개까지.
    static func words(card: RuleCard, library: ContentLibrary, hasGlyphRow: Bool) -> [TripWord] {
        var texts: [String] = []
        for text in card.examples.compactMap(\.word) where !texts.contains(text) { texts.append(text) }
        return Array(texts.compactMap(library.word(text:)).prefix(hasGlyphRow ? 2 : 3))
    }

    var body: some View {
        let library = ContentLibrary.shared
        let glyphs = Self.nowReadable(card: card, readable: readable, derived: library.derivedKana)
        let words = Self.words(card: card, library: library, hasGlyphRow: !glyphs.isEmpty)
        VStack(spacing: 0) {
            if !glyphs.isEmpty {
                glyphRow(glyphs)
            }
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                if index > 0 || !glyphs.isEmpty { divider }
                wordRow(word, library: library)
            }
            if let footnote = card.footnote {
                if !glyphs.isEmpty || !words.isEmpty { divider }
                Text(footnote)
                    .font(.footnote)
                    .foregroundStyle(Color.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .cardOutline(cornerRadius: 12)
    }

    private var divider: some View {
        Rectangle().fill(Color.inkSecondary.opacity(0.2)).frame(height: 1)
    }

    /// 좁으면(큰 글자 크기) 머리 글을 글자 칸 위로 올린다.
    private func glyphRow(_ glyphs: [String]) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                glyphLabel
                glyphCells(glyphs)
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 4) {
                glyphLabel
                glyphCells(glyphs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 52)
    }

    private var glyphLabel: some View {
        Text(L.nowReadableKana)
            .font(.footnote)
            .foregroundStyle(Color.inkSecondary)
            .lineLimit(1)
            .fixedSize()
    }

    private func glyphCells(_ glyphs: [String]) -> some View {
            HStack(spacing: 4) {
                ForEach(glyphs, id: \.self) { char in
                    KanaText(text: char, size: 24, weight: .bold)
                        .foregroundStyle(Color.ink)
                        .frame(width: 44, height: 44)
                        .speaks(kana: char, enabled: soundOn)
                        .accessibilityAddTraits(soundOn ? .isButton : [])
                }
            }
    }

    private func wordRow(_ word: TripWord, library: ContentLibrary) -> some View {
        // 단어 소리 파일이 없으면(missingWords) 소리 버튼을 두지 않는다.
        let soundOn = soundOn && VoiceIndex.wordSoundAvailable(word.text)
        let glyphs = WordGlyphs(word: word, size: 28) { kana in
            if library.derivedKana[kana]?.rule == card.rule { .current }
            else if readable.contains(kana) { .learned } else { .unlearned }
        }
        let detail = VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
            Text(word.meaning).font(.subheadline).foregroundStyle(Color.ink)
            Text(word.reading).font(.footnote).foregroundStyle(Color.inkSecondary)
        }
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    glyphs
                    HStack(spacing: 4) {
                        detail
                        if soundOn { SpeakerBadge() }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    glyphs
                    Spacer(minLength: 0)
                    detail
                    if soundOn { SpeakerBadge() }
                }
            }
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(KanaText.japanese(word.text)) + Text(", \(word.meaning)"))
        .accessibilityAddTraits(soundOn ? .isButton : [])
        .speaks(word: word.text, enabled: soundOn)
    }
}

// MARK: - 확인 문제의 문제

/// 확인 문제의 문제: 단어 안의 글자면 단어를 그리고 그 글자를 형광펜으로, 아니면 묻는 가나를 크게.
private struct RuleCheckProblem: View {
    let card: RuleCard
    let readable: Set<String>
    let answered: Bool

    @Environment(ProgressStore.self) private var store

    var body: some View {
        let prompt = card.check.prompt
        VStack(spacing: 8) {
            if let text = card.check.word, text != prompt, let word = ContentLibrary.shared.word(text: text) {
                WordGlyphs(word: word, size: 72) { kana in
                    kana == prompt ? .current : readable.contains(kana) ? .learned : .unlearned
                }
                .padding(.vertical, 8)
            } else {
                KanaText(text: prompt, size: prompt.count > 2 ? 72 : 96, weight: .bold)
                    .foregroundStyle(Color.ink)
            }
            // 답하기 전에는 소리가 답을 알려 주므로 아이콘도 재생도 없다(QA와 같다).
            SpeakerBadge().opacity(answered && store.soundOn ? 1 : 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(KanaText.japanese(prompt)))
        .speaks(kana: prompt, enabled: answered && store.soundOn && prompt.count == 1)
    }
}
