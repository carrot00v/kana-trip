import CoreGraphics
import Foundation
import Testing
@testable import KanaTrip

// 탁음·반탁음 획 데이터(build_kana_strokes.py의 "voiced")와 탁점·반탁점 획 판정.

private let tolerance = JudgeTolerance()

/// 탁음 글자의 바탕 글자(が → か, パ → ハ).
private func base(of char: String) -> String {
    String(char.decomposedStringWithCanonicalMapping.unicodeScalars.first!)
}

private func dense(_ points: [CGPoint]) -> [CGPoint] { StrokeShaper.densify(points, step: 0.7) }

private func shifted(_ points: [CGPoint], _ dx: CGFloat, _ dy: CGFloat) -> [CGPoint] {
    points.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
}

/// 닫힌 획의 시작점을 `fraction` 바퀴 돌린다(위에서 시작하는 ゜ 등).
private func rotatedStart(_ points: [CGPoint], _ fraction: Double) -> [CGPoint] {
    let ring = StrokeJudge.resample(points, count: 64)
    let k = Int(Double(ring.count) * fraction)
    return Array(ring[k...]) + Array(ring[..<k])
}

@Suite("탁음·반탁음 획 데이터")
struct VoicedStrokeDataTests {
    private let groups: [(basic: [Kana], voiced: [Kana], expected: String)] = [
        (KanaStrokeStore.loadHiragana(), KanaStrokeStore.loadHiraganaVoiced(), "がぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽ"),
        (KanaStrokeStore.loadKatakana(), KanaStrokeStore.loadKatakanaVoiced(), "ガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポ"),
    ]

    /// 25자씩, 순서대로. 획 수는 바탕 글자 + 탁점 2획(゛) 또는 반탁점 1획(゜). 기본 46자 목록에는 섞이지 않는다.
    @Test func twentyFiveEachWithMarkStrokes() throws {
        for group in groups {
            #expect(group.voiced.map(\.char).joined() == group.expected)
            #expect(group.basic.count == 46)
            #expect(Set(group.basic.map(\.char)).isDisjoint(with: group.voiced.map(\.char)))
            let basic = Dictionary(uniqueKeysWithValues: group.basic.map { ($0.char, $0) })
            for kana in group.voiced {
                let b = try #require(basic[base(of: kana.char)], "\(kana.char)")
                let isHandakuten = "ぱぴぷぺぽパピプペポ".contains(kana.char)
                #expect(kana.strokes.count == b.strokes.count + (isHandakuten ? 1 : 2), "\(kana.char)")
                for stroke in kana.strokes {
                    #expect(stroke.allSatisfy { (0...KanaStrokeStore.viewBox).contains($0.x) && (0...KanaStrokeStore.viewBox).contains($0.y) })
                }
                // 점·동그라미는 글자 오른쪽 위에 있다.
                let mark = kana.strokes.dropFirst(b.strokes.count).flatMap { $0 }
                #expect(mark.allSatisfy { $0.x > 60 && $0.y < 55 }, "\(kana.char)")
                // 반탁점만 닫힌 획이다.
                #expect(kana.strokes.contains(where: StrokeJudge.isClosedMark) == isHandakuten, "\(kana.char)")
            }
            // 기본 글자에는 닫힌 작은 획이 없다(반탁점 판정이 기본 글자에 끼어들지 않는다).
            #expect(!group.basic.contains { $0.strokes.contains(where: StrokeJudge.isClosedMark) })
        }
    }

    /// 앱이 쓰는 찾기: `strokeKana`는 탁음까지, `kana`는 기본 글자만.
    @Test func libraryLookup() {
        let library = ContentLibrary.shared
        #expect(library.strokeKana("ど")?.strokes.count == 4)
        #expect(library.strokeKana("パ")?.strokes.count == 3)
        #expect(library.kana("ど") == nil && library.kana("と") != nil)
        #expect(library.strokeKana("っ") == nil && library.strokeKana("シャ") == nil)
        // 규칙 카드 패널은 ー ッ도 획으로 그린다.
        #expect(library.glyphKana("ー") != nil && library.glyphKana("ッ") != nil && library.strokeKana("ッ") == nil)
    }
}

@Suite("탁점·반탁점 판정")
struct VoicedJudgeTests {
    private let all = KanaStrokeStore.loadHiraganaVoiced() + KanaStrokeStore.loadKatakanaVoiced()
    private let basicCount: [String: Int] = Dictionary(uniqueKeysWithValues:
        (KanaStrokeStore.loadHiragana() + KanaStrokeStore.loadKatakana()).map { ($0.char, $0.strokes.count) })

    private func judge(_ kana: Kana, _ index: Int, _ drawn: [CGPoint]) -> StrokeVerdict {
        StrokeJudge.judge(drawn: drawn, strokes: kana.strokes, index: index, tolerance: tolerance,
                          previous: Array(kana.strokes.prefix(index)), rivals: KanaStrokeStore.rivals(of: kana))
    }

    /// 정답 획은 모두 통과하고, 거꾸로 그은 탁점은 역방향, 자리를 크게 벗어나면 틀림.
    @Test func referenceReversedAndOffTarget() {
        var failures: [String] = []
        for kana in all {
            var attempt = WritingAttempt()
            for (n, stroke) in kana.strokes.enumerated() {
                let verdict = attempt.submit(dense(stroke), strokes: kana.strokes, tolerance: tolerance, rivals: KanaStrokeStore.rivals(of: kana))
                if verdict != .correct { failures.append("\(kana.char) 획\(n + 1) 정답: \(String(describing: verdict))") }
            }
            let first = basicCount[base(of: kana.char)] ?? 0
            for n in first..<kana.strokes.count {
                let mark = kana.strokes[n]
                let closed = StrokeJudge.isClosedMark(mark)
                // 탁점 획을 거꾸로 그으면 역방향. 반탁점은 도는 방향을 보지 않는다.
                let reversed = judge(kana, n, dense(mark.reversed()))
                if reversed != (closed ? .correct : .reversed) { failures.append("\(kana.char) 획\(n + 1) 역방향: \(reversed)") }
                // 조금 옮긴 것(10, 8)은 통과, 20 넘게 옮기거나 글자 몸통 쪽에 그으면 틀림.
                if judge(kana, n, dense(shifted(mark, -10, 8))) != .correct { failures.append("\(kana.char) 획\(n + 1) 조금 옮김") }
                let far = judge(kana, n, dense(shifted(mark, -20, 12)))
                if far != .offTarget { failures.append("\(kana.char) 획\(n + 1) 멀리: \(far)") }
                let body = judge(kana, n, dense(shifted(mark, -30, 25)))
                if body != .offTarget { failures.append("\(kana.char) 획\(n + 1) 몸통: \(body)") }
                // 바탕 글자의 첫 획을 점 자리에 그으면 틀림.
                if judge(kana, n, dense(kana.strokes[0])) == .correct { failures.append("\(kana.char) 획\(n + 1) 다른 획이 통과") }
            }
        }
        #expect(failures.isEmpty, "\(failures)")
    }

    /// 탁점은 짧게 찍어도(기준 길이의 절반) 통과하고, 너무 짧으면(30%) 짧음.
    @Test func dakutenLength() throws {
        let kana = try #require(all.first { $0.char == "ど" })
        let mark = kana.strokes[2]
        let center = StrokeJudge.centroid(mark)
        func scaled(_ k: CGFloat) -> [CGPoint] { mark.map { CGPoint(x: center.x + ($0.x - center.x) * k, y: center.y + ($0.y - center.y) * k) } }
        #expect(judge(kana, 2, dense(scaled(0.5))) == .correct)
        #expect(judge(kana, 2, dense(scaled(1.5))) == .correct)
        #expect(judge(kana, 2, dense(scaled(0.3))) == .tooShort)
    }

    /// 반탁점: 어디서 시작하든, 어느 쪽으로 돌든 한 바퀴 가까이 돌면 통과. 반원이나 짧은 선은 틀림.
    @Test func handakutenRing() throws {
        var failures: [String] = []
        for kana in all where "ぱぴぷぺぽパピプペポ".contains(kana.char) {
            let n = kana.strokes.count - 1
            let ring = kana.strokes[n]
            for (name, drawn, expected) in [
                ("위에서 시작", rotatedStart(ring, 0.5), StrokeVerdict.correct),
                ("옆에서 시작", rotatedStart(ring, 0.25), .correct),
                ("반대로 돌기", Array(rotatedStart(ring, 0.5).reversed()), .correct),
                ("반원", Array(StrokeJudge.resample(ring, count: 64).prefix(32)), .offTarget),
                ("짧은 선", [StrokeJudge.centroid(ring), CGPoint(x: StrokeJudge.centroid(ring).x + 3, y: StrokeJudge.centroid(ring).y)], .tooShort),
            ] {
                let verdict = judge(kana, n, dense(drawn))
                if verdict != expected { failures.append("\(kana.char) \(name): \(verdict)") }
            }
        }
        #expect(failures.isEmpty, "\(failures)")
    }

    /// 허용 오차 배율이 반탁점 값에도 걸린다.
    @Test func toleranceScalesMarkValues() {
        let loose = tolerance.scaled(by: 1.5)
        #expect(loose.markCenter == tolerance.markCenter * 1.5)
        #expect(loose.markSweep == tolerance.markSweep / 1.5)
    }
}

@Suite("규칙 카드 패널 글자")
struct RulePanelGlyphTests {
    /// 탁점·반탁점 카드는 바탕·결과를 획 데이터로 그리고, 형광펜 원은 점 획 둘레(오른쪽 위)에 둔다.
    /// 획 데이터가 없는 글자가 든 타일(っ, シャ)은 글꼴로 그린다.
    @Test func panelUsesStrokeData() throws {
        let library = ContentLibrary.shared
        for card in library.ruleCards {
            let drawsResult = RulePanel.strokeGlyphs(card.pair.to) != nil
            switch card.rule {
            case .dakuten, .handakuten:
                #expect(RulePanel.strokeGlyphs(card.pair.from) != nil && drawsResult, "\(card.id)")
                let box = try #require(RulePanel.markBox(card: card), "\(card.id)")
                #expect(box.midX > 70 && box.midY < 40, "\(card.id) \(box)")
            case .sokuon:
                #expect(drawsResult == (card.pair.to == "ッ"), "\(card.id)")
            case .chouon:
                #expect(drawsResult, "\(card.id)")
            case .yoon, .smallVowel:
                #expect(!drawsResult, "\(card.id)")
            }
        }
    }
}
