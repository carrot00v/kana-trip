import SwiftUI

/// 단어 속 글자 하나의 진하기 (docs/design/visual-rules.md 2.5).
enum WordGlyphStyle {
    /// 본문 색, 굵게.
    case learned
    /// 보조 색, 보통 굵기.
    case unlearned
    /// 강조색, 굵게, 형광펜 바탕과 밑줄. 글자 소개의 지금 글자.
    case current
}

/// 단어를 글자마다 다른 진하기로 그린다. 크기는 Dynamic Type을 따르지 않는다.
struct WordGlyphs: View {
    let word: TripWord
    let size: CGFloat
    var spacing: CGFloat = 2
    let style: (String) -> WordGlyphStyle

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: spacing) {
            ForEach(Array(word.units.enumerated()), id: \.offset) { _, unit in
                glyph(unit.kana, style: style(unit.kana))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(KanaText.japanese(word.text)))
    }

    @ViewBuilder
    private func glyph(_ kana: String, style: WordGlyphStyle) -> some View {
        switch style {
        case .learned:
            KanaText(text: kana, size: size, weight: .bold)
                .foregroundStyle(Color.ink)
        case .unlearned:
            KanaText(text: kana, size: size)
                .foregroundStyle(Color.inkSecondary)
        case .current:
            KanaText(text: kana, size: size, weight: .bold)
                .foregroundStyle(Color.ink)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.highlight.opacity(AppStyle.currentGlyphHighlightOpacity))
                )
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color.ink)
                        .frame(height: 2)
                        .offset(y: 2)
                }
        }
    }
}

/// 글자 소개의 단어 카드. 지금 글자가 나오는 단계 단어 하나를 보여 준다. 누를 수 없다.
struct SceneWordCard: View {
    let scene: TripScene
    let char: String
    let intro: IntroWord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                if let icon = scene.icon {
                    Image(systemName: icon)
                }
                Text(title)
            }
            .font(.footnote)
            .foregroundStyle(Color.inkSecondary)

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                WordGlyphs(word: intro.word, size: 28) { kana in
                    if kana == char { .current } else if intro.known.contains(kana) { .learned } else { .unlearned }
                }
                Spacer(minLength: 0)
                Text(intro.word.meaning)
                    .font(.subheadline)
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .cardOutline(cornerRadius: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
    }

    /// "스시집 메뉴 단어". 단어가 실린 단계의 이름을 쓴다.
    private var title: String { L.stepWords(scene: scene.name, step: intro.step.name) }

    /// "스시집 메뉴 단어, いか의 か, 오징어". 가나는 일본어로 읽게 한다.
    private var label: AttributedString {
        AttributedString("\(title), ")
            + KanaText.japanese(intro.word.text)
            + AttributedString(L.possessive)
            + KanaText.japanese(char)
            + AttributedString(", \(intro.word.meaning)")
    }
}

/// 넓이가 모자라면 줄을 바꾸고 줄마다 가운데로(또는 왼쪽으로) 모으는 배치.
struct CenteredFlow: Layout {
    var spacing: CGFloat = 16
    var lineSpacing: CGFloat = 8
    var alignment: HorizontalAlignment = .center

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = alignment == .leading ? bounds.minX : bounds.midX - row.width / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let widened = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if !row.indices.isEmpty, widened > width {
                rows.append(row)
                row = Row(indices: [index], width: size.width, height: size.height)
            } else {
                row.indices.append(index)
                row.width = widened
                row.height = max(row.height, size.height)
            }
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

/// 단어 읽기(W)와 퀴즈 읽기 고르기(QD)의 단어 블록 (scene-flow.md 10번 3).
/// 글자마다 위에 발음 표기 칸, 아래에 글자 칸을 쌓는다. `learned`(읽히는 칸: 배운 글자와 규칙으로 읽히는 파생 글자)에 든 칸은
/// 위 칸을 비워 두고, 그 밖의 칸과 한자에는 표기를 붙인다 (rule-cards.md 2.2).
struct WordBlock: View {
    let word: TripWord
    let learned: Set<String>
    let soundOn: Bool

    /// 글자 크기와 자리 폭 (rule-cards.md 2.4). 기준은 글자 자리 수(シャ는 2자리): 5자리까지 56/64, 6자리 48/52,
    /// 7자리 40/44(カップヌードル 등이 한 줄에). 8자리 이상(くつをぬいでください)은 지금처럼 48/52로 두 줄이다
    /// (히라가나 화면을 바꾸지 않으려고 2.4의 "8 이상 40pt"는 넣지 않았다).
    static func cellSize(places: Int) -> (font: CGFloat, width: CGFloat) {
        switch places {
        case ..<6: (56, 64)
        case 7: (40, 44)
        default: (48, 52)
        }
    }

    static func places(_ word: TripWord) -> Int {
        word.units.reduce(0) { $0 + $1.kana.count }
    }

    var body: some View {
        let size = Self.cellSize(places: Self.places(word))
        // 넘치는 단어(くつをぬいでください 등)는 두 줄로 나눈다. 줄은 낱말 사이(읽기의 띄어쓰기)에서만 바꾼다.
        // 글자마다 바꾸면 "くつをぬいでく / ださい"처럼 낱말 가운데서 끊겼다.
        CenteredFlow(spacing: 4, lineSpacing: 8) {
            ForEach(Array(Self.groups(word).enumerated()), id: \.offset) { _, group in
                HStack(spacing: 4) {
                    ForEach(group, id: \.self) { index in
                        cell(word.units[index], size: size)
                    }
                }
            }
        }
    }

    private func cell(_ unit: TripWord.Unit, size: (font: CGFloat, width: CGFloat)) -> some View {
        let ruby = Self.ruby(for: unit, learned: learned)
        // 요음·외래어 조합(シャ)은 두 자리 한 칸: 자리 폭 두 개 + 사이 4pt, 표기는 가운데에 한 번 (2.3).
        let places = CGFloat(max(unit.kana.count, 1))
        return VStack(spacing: 0) {
            Text(ruby ?? " ")
                .font(.system(size: 15))
                .foregroundStyle(Color.inkSecondary)
                .frame(height: 20)
            KanaText(text: unit.kana, size: size.font)
                .tracking(unit.kana.count > 1 ? 4 + size.width - size.font : 0)
                .foregroundStyle(Color.ink)
        }
        .frame(width: size.width * places + 4 * (places - 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(KanaText.japanese(unit.kana)) + Text(ruby.map { ", \($0)" } ?? ""))
        .speaks(kana: unit.kana, enabled: soundOn && !unit.isKanji)
    }

    /// 칸 위의 발음 표기. 읽히는 칸이면 nil.
    static func ruby(for unit: TripWord.Unit, learned: Set<String>) -> String? {
        !unit.isKanji && learned.contains(unit.kana) ? nil : unit.romaji
    }

    /// 글자 번호를 낱말별로 묶는다. 읽기(`kutsu o nuide kudasai`)의 띄어 쓴 낱말과 글자 로마자를 앞에서부터 맞춘다.
    /// 맞지 않으면 글자 하나씩 묶는다(예전처럼 어느 글자 사이에서도 줄을 바꾼다).
    static func groups(_ word: TripWord) -> [[Int]] {
        let tokens = word.reading.lowercased().split(separator: " ").map(String.init)
        var groups: [[Int]] = []
        var index = 0
        for token in tokens {
            var spelled = ""
            var group: [Int] = []
            while index < word.units.count, spelled.count < token.count {
                spelled += word.units[index].romaji.lowercased()
                group.append(index)
                index += 1
            }
            guard spelled == token else { return word.units.indices.map { [$0] } }
            groups.append(group)
        }
        guard index == word.units.count else { return word.units.indices.map { [$0] } }
        return groups
    }
}
