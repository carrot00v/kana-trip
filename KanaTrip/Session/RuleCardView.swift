import SwiftUI

/// 규칙 카드 한 장의 화면 (rule-cards.md 1.4, 2026-12-02): R1 규칙 → R2 예 → R3 알아 둘 점.
enum RuleCardPage: Equatable {
    case rule, examples, note

    /// 카드의 화면들. R2는 글자 줄이나 예 단어가 있을 때만, R3은 `footnote`가 있을 때만. 짝 카드(R′)는 R1 한 장 (1.8).
    static func pages(for card: RuleCard, isPairCard: Bool, library: ContentLibrary = .shared) -> [RuleCardPage] {
        guard !isPairCard else { return [.rule] }
        var pages: [RuleCardPage] = [.rule]
        if !RuleExamplePage.glyphs(card: card).isEmpty || !RuleExamplePage.words(card: card, library: library).isEmpty {
            pages.append(.examples)
        }
        if let footnote = card.footnote, !footnote.isEmpty { pages.append(.note) }
        return pages
    }
}

/// R 읽기 규칙 카드와 R′ 짝 카드 (docs/design/rule-cards.md 1번). 읽기 규칙 챕터의 항목 하나.
/// 카드 하나를 화면 1~3장으로 나눠 보이고(1.4), 마지막 화면에서 주 버튼을 누르면 카드를 끝낸 것으로 저장한다(1.9).
/// 확인 문제와 기리는 없다(1.1, 1.6).
struct RuleCardView: View {
    let card: RuleCard
    /// 이 카드를 볼 때 읽히는 칸(이 카드의 규칙 포함). 예 단어의 글자 모양에 쓴다.
    let readable: Set<String>
    /// 짝 카드면 true. R1과 같은 화면 한 장(1.8).
    var isPairCard = false
    /// 상단 바. `done`은 이 카드 앞까지 끝낸 화면 수, `total`은 챕터 화면 수(1.9). 이 카드 안의 화면은 여기서 더한다.
    let status: ChapterStatus
    let nextTitle: String
    let onClose: () -> Void
    let onDone: () -> Void

    @State private var page = 0
    @Environment(ProgressStore.self) private var store
    @Environment(\.isSmallScreen) private var isSmallScreen
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var pages: [RuleCardPage] { RuleCardPage.pages(for: card, isPairCard: isPairCard) }
    private var isLastPage: Bool { page >= pages.count - 1 }

    var body: some View {
        var shown = status
        shown.done += page
        return SessionScaffold(status: shown, onClose: onClose) {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        RuleCardHeader(card: card)
                            .padding(.top, 8)
                            .padding(.horizontal, 20)
                        pageContent(width: proxy.size.width)
                            .id(page)
                            .transition(.opacity)
                    }
                    .frame(width: proxy.size.width)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        } bottom: {
            PrimaryButton(title: isLastPage ? nextTitle : L.next) {
                if isLastPage {
                    onDone()
                } else {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { page += 1 }
                }
            }
        }
        #if DEBUG
        // 스크린샷용: -debugRulePage n으로 카드의 n번째 화면(R1 0, R2 1, R3 2)부터 보인다.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if let at = args.firstIndex(of: "-debugRulePage"), at + 1 < args.count, let n = Int(args[at + 1]) {
                page = min(n, pages.count - 1)
            }
        }
        #endif
    }

    @ViewBuilder
    private func pageContent(width: CGFloat) -> some View {
        switch pages.indices.contains(page) ? pages[page] : .rule {
        case .rule:
            // 패널 + 규칙 한 줄 묶음을 이름 줄과 아래 버튼 영역 사이 가운데에 (1.4 R1).
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                RulePanel(card: card, side: RulePanel.side(width: width, pair: card.pair, small: isSmallScreen),
                          soundOn: store.soundOn)
                RuleLine(text: card.line, label: card.lineLabel)
                    .padding(.top, 12)
                Spacer(minLength: 12)
            }
            .frame(maxHeight: .infinity)
        case .examples:
            // 남는 높이는 이름 줄과 글자 줄 사이에. 누르는 것이 주 버튼 바로 위에 모인다 (1.4 R2).
            VStack(spacing: 0) {
                Spacer(minLength: 24)
                RuleExamplePage(card: card, readable: readable, soundOn: store.soundOn, width: width)
                    .padding(.bottom, 12)
            }
            .frame(maxHeight: .infinity)
        case .note:
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                RuleNote(text: card.footnote ?? "")
                Spacer(minLength: 12)
            }
            .frame(maxHeight: .infinity)
        }
    }
}

/// 규칙 한 줄: `.headline`, 가운데, 2줄 높이 48 고정(큰 글자에서는 풀림) (1.4 R1).
private struct RuleLine: View {
    let text: String
    let label: String?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(text)
            .font(.headline)
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.center)
            .lineLimit(typeSize >= .xLarge ? nil : 2)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 20)
            .accessibilityLabel(label ?? text)
    }
}

/// R3 알아 둘 점: 머리 "알아 둘 점" + `footnote` 문구 (1.4 R3). 누르는 것이 없다.
private struct RuleNote: View {
    let text: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 8) {
            Text(L.ruleNoteTitle)
                .font(.footnote.bold())
                .foregroundStyle(Color.inkSecondary)
                .frame(minHeight: 18)
            Text(KanaText.japanese(text))
                .font(.headline)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .lineLimit(typeSize >= .xLarge ? nil : 3)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(L.ruleNoteTitle). ") + Text(KanaText.japanese(text)))
    }
}

/// 규칙 이름 줄: "{규칙 이름} {기호}" (1.4). 챕터 이름 "읽기 규칙"은 상단 바에 있다.
private struct RuleCardHeader: View {
    let card: RuleCard

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(card.name).font(.title3.bold()).foregroundStyle(Color.ink)
            Text(" ")
            KanaText(text: card.mark, size: 20).foregroundStyle(Color.ink)
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.name)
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
    static func markBox(card: RuleCard, to: String? = nil, library: ContentLibrary = .shared) -> CGRect? {
        let rule = library.derivedKana[to ?? card.pair.to]?.rule ?? card.rule
        guard [.dakuten, .handakuten].contains(rule),
              let base = library.glyphKana(card.pair.from), let result = library.glyphKana(to ?? card.pair.to),
              result.strokes.count > base.strokes.count else { return nil }
        let points = result.strokes.dropFirst(base.strokes.count).flatMap { $0 }
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// 글자 자리 한 칸의 변: min(T, floor((폭 − 96) ÷ n)). T는 작은 화면 104, 그 밖 128 (1.3).
    static func side(width: CGFloat, pair: RuleCard.Pair, small: Bool) -> CGFloat {
        let results = pair.to.split(separator: " ")
        let n = CGFloat(pair.from.count + results.reduce(0) { $0 + $1.count })
        let gaps = CGFloat(max(results.count - 1, 0)) * 8
        return min(small ? 104 : 128, floor((width - 96 - gaps) / max(n, 1)))
    }

    /// 결과 타일들. 짝 카드의 결과가 둘이면(ヒ → ビ ピ) 공백으로 나눈 타일 둘을 나란히 (1.8).
    private var results: [(chars: String, romaji: String)] {
        let chars = card.pair.to.split(separator: " ").map(String.init)
        let romaji = (card.pair.toRomaji ?? "").split(separator: " ").map(String.init)
        return chars.enumerated().map { ($0.element, romaji.indices.contains($0.offset) ? romaji[$0.offset] : "") }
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
            if results.count > 1 {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(results, id: \.chars) { result in
                        column(result.chars, romaji: Text(result.romaji).foregroundStyle(Color.ink), isResult: true)
                    }
                }
            } else {
                column(card.pair.to, romaji: resultRomaji, isResult: true)
            }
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
            if isResult { highlight(chars, count: count) }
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
    private func highlight(_ chars: String, count: CGFloat) -> some View {
        let box = Self.strokeGlyphs(chars) != nil ? Self.markBox(card: card, to: chars) : nil
        let spot: (x: CGFloat, y: CGFloat, d: CGFloat) = if let box {
            (box.midX / KanaStrokeStore.viewBox, box.midY / KanaStrokeStore.viewBox,
             (max(box.width, box.height) + 14) / KanaStrokeStore.viewBox)
        } else {
            switch ContentLibrary.shared.derivedKana[chars]?.rule ?? card.rule {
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

// MARK: - R2 예

/// R2 예 (1.5): "이제 읽는 글자" 줄 + 예 단어 카드(최대 2행).
struct RuleExamplePage: View {
    let card: RuleCard
    let readable: Set<String>
    let soundOn: Bool
    let width: CGFloat

    @Environment(\.dynamicTypeSize) private var typeSize

    /// 글자 줄: 예의 `to` 가운데 `romaji`가 비어 있지 않은 것, 데이터 순서. 빈 것(っ ゃ ョ)은 넣지 않는다 (1.5).
    static func glyphs(card: RuleCard) -> [(chars: String, romaji: String)] {
        var result: [(chars: String, romaji: String)] = []
        for example in card.examples where !example.romaji.isEmpty && !result.contains(where: { $0.chars == example.to }) {
            result.append((example.to, example.romaji))
        }
        return result
    }

    /// 예 단어: 예에 적힌 단어, 데이터 순서, 겹치면 하나, 최대 2개 (1.5).
    static func words(card: RuleCard, library: ContentLibrary) -> [TripWord] {
        var texts: [String] = []
        for text in card.examples.compactMap(\.word) where !texts.contains(text) { texts.append(text) }
        return Array(texts.compactMap(library.word(text:)).prefix(2))
    }

    /// 칸 크기: 56(두 자리 88), 넘치면 44(두 자리 64), 그래도 넘치면 들어가는 만큼 (1.5 폭).
    static func cellSizes(_ glyphs: [String], room: CGFloat) -> (cell: CGFloat, wide: CGFloat, font: CGFloat, count: Int) {
        func fit(_ cell: CGFloat, _ wide: CGFloat) -> Int {
            var used: CGFloat = 0
            var n = 0
            for g in glyphs {
                let w = (g.count > 1 ? wide : cell) + (n > 0 ? 8 : 0)
                guard used + w <= room else { break }
                used += w
                n += 1
            }
            return n
        }
        if fit(56, 88) == glyphs.count { return (56, 88, 32, glyphs.count) }
        return (44, 64, 24, fit(44, 64))
    }

    var body: some View {
        let library = ContentLibrary.shared
        let glyphs = Self.glyphs(card: card)
        let words = Self.words(card: card, library: library)
        VStack(spacing: 0) {
            if !glyphs.isEmpty {
                glyphRow(glyphs)
                    .padding(.horizontal, 20)
                    .padding(.bottom, words.isEmpty ? 0 : 24)
            }
            if !words.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                        if index > 0 { divider }
                        wordRow(word, library: library)
                    }
                }
                .padding(12)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                .cardOutline(cornerRadius: 12)
                .padding(.horizontal, 16)
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.inkSecondary.opacity(0.2)).frame(height: 1)
    }

    private func glyphRow(_ glyphs: [(chars: String, romaji: String)]) -> some View {
        let size = Self.cellSizes(glyphs.map(\.chars), room: width - 40)
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.nowReadableKana)
                .font(.footnote.bold())
                .foregroundStyle(Color.inkSecondary)
                .frame(minHeight: 18)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 8) {
                ForEach(glyphs.prefix(size.count), id: \.chars) { glyph in
                    glyphCell(glyph, cell: glyph.chars.count > 1 ? size.wide : size.cell, side: size.cell, font: size.font)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func glyphCell(_ glyph: (chars: String, romaji: String), cell: CGFloat, side: CGFloat, font: CGFloat) -> some View {
        // 두 자리 글자와 소리 없는 글자는 누를 수 없다 (1.3 누르기).
        let silent = VoiceIndex.bundled?.isSilent(glyph.chars, as: .kana) == true
        let speaks = soundOn && glyph.chars.count == 1 && !silent
        return VStack(spacing: 4) {
            KanaText(text: glyph.chars, size: font, weight: .bold)
                .foregroundStyle(Color.ink)
                .dynamicTypeSize(.large)
                .frame(width: cell, height: side)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
            Text(glyph.romaji)
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
                .frame(minHeight: 18)
                .accessibilityHidden(true)
        }
        .frame(width: cell)
        .speaks(kana: glyph.chars, enabled: speaks)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(KanaText.japanese(glyph.chars)))
        .accessibilityAddTraits(speaks ? .isButton : [])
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
                    HStack(spacing: 4) {
                        detail
                        if soundOn { SpeakerBadge() }
                    }
                }
            }
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(KanaText.japanese(word.text)) + Text(", \(word.meaning)"))
        .accessibilityAddTraits(soundOn ? .isButton : [])
        .speaks(word: word.text, enabled: soundOn)
    }
}
