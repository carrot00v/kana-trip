import CoreGraphics
import Foundation
import Testing
import UIKit
@testable import KanaTrip

@Suite("지도 데이터와 칸 상태")
struct MapTests {
    private let library = ContentLibrary.shared

    private func definition() throws -> MapDefinition {
        try #require(MapDefinition.bundled)
    }

    private func route() throws -> MapRoute {
        try MapRoute(regions: definition().regions)
    }

    /// 앞에서부터 n개 세션을 끝낸 진도.
    private func completed(_ n: Int) -> Set<String> {
        Set(library.courses.prefix(n).map(\.id))
    }

    // MARK: map.json 해석

    @Test func bundledMapDecodes() throws {
        let map = try definition()
        #expect(map.schema == 2)
        #expect(map.metrics.columns == ["a": 0.4, "b": 0.52, "quiz": 0.46])
        // 2026-12-02 코스 칸 폭 min(160, 0.41W), 연습 칸은 min(152, 0.38W) 그대로 (home-map.md 2.1).
        #expect(map.metrics.nodeWidth == 160 && map.metrics.nodeHeight == 52 && map.metrics.nodeWidthRatio == 0.41)
        #expect(map.metrics.practiceWidth == 152 && map.metrics.practiceWidthRatio == 0.38)
        #expect(map.metrics.band == 96 && map.metrics.bandArt == 72 && map.metrics.sticker == 48)
        #expect(map.metrics.giri == 72 && map.metrics.hopLift == 24 && map.metrics.bubbleHeight == 40)
        #expect(map.metrics.restAnchor == 0.7)
        #expect(map.motion.hop == 0.35)
        #expect(map.motion.maxChainSessions == 3)
        #expect(map.regions.map(\.id) == ["hiragana", "katakana"])
        let region = try #require(map.regions.first)
        #expect(region.id == "hiragana")
        // 출발 + 장면 8 + 경계, 아래에서 위 순서.
        #expect(region.sections.map(\.kind) == [.start] + Array(repeating: .scene, count: 8) + [.gate])
        #expect(region.sections.dropFirst().dropLast().compactMap(\.scene) == library.scenes(.hiragana).map(\.id))
        // 지역 높이: 출발 96 + 장면 514 × 8 + 경계 240 (R2.1, home-map.md 12.1 그림 없는 경계 구간).
        let total: CGFloat = region.sections.map(\.height).reduce(0, +)
        #expect(total == 4448)
        // 가타카나 지역: 출발 구간 없이 장면 8 + 끝 240 (12.1).
        let katakana = try #require(map.regions.last)
        #expect(katakana.sections.map(\.kind) == Array(repeating: .scene, count: 8) + [.gate])
        #expect(katakana.sections.dropLast().compactMap(\.scene) == library.scenes(.katakana).map(\.id))
        let katakanaHeight: CGFloat = katakana.sections.map(\.height).reduce(0, +)
        #expect(katakanaHeight == 4352)  // 514 × 8 + 240
        // 맨 위 여백 기준 = 끝 구간 240 + (514 − 312).
        #expect(map.metrics.topMarginBase == 442)
        // 경계 표지 위 끝 → 카페 a 칸 아래 변 (표지 y 72 + 글자 반 높이 11 + 6, 칸 y 48 − 26 − 6).
        let cafe = try #require(katakana.sections.first)
        let fromBoundary: [[CGFloat]] = [[0.5, -151], [0.4, 16]]  // y −151 = 72 + 11 + 6 − 240
        #expect(cafe.paths.first == MapPath(from: "hiragana-end", to: "cafe-a", d: fromBoundary))
    }

    @Test func stickerWithoutDxDecodesAsZero() throws {
        let json = #"{"slot": "b", "art": "b", "x": 1, "y": 10, "rotate": 6}"#
        let sticker = try JSONDecoder().decode(MapSticker.self, from: Data(json.utf8))
        #expect(sticker.dx == 0)
    }

    /// 375pt 폭에서 한 줄 H 대사가 모두 말풍선 한 줄(최대 폭 W − 32) 안에 들어가는지 (R2.3, R2.5).
    @Test @MainActor func homeLinesFitOneLineAt375() {
        var turns: [GiriSpeech.HomeTurn] = [.allDone, .comingSoon, .katakanaStart(scene: "카페")]
        for scene in library.scenes {
            turns.append(.first(scene: scene.name))
            turns.append(.writing(scene: scene.name))
            if let intro = scene.giriIntro { turns.append(.sceneIntro(intro)) }
            for step in scene.steps {
                turns.append(.newScene(scene: scene.name, step: step.name))
                turns.append(.stepB(scene: scene.name, step: step.name))
                turns.append(.resume(scene: scene.name, course: step.name))
            }
        }
        let available: CGFloat = 375 - 32 - MapShape.bubblePadding * 2
        let over = turns.map(GiriSpeech.homeLine).filter {
            ($0 as NSString).size(withAttributes: [.font: MapLineBubble.font]).width > available
        }
        #expect(over.isEmpty, "375pt(글 폭 \(available))에서 한 줄을 넘는 대사: \(over)")
    }

    @Test func homeLinesAreShort() {
        #expect(GiriSpeech.homeLine(.first(scene: "스시집")) == "첫 여행지는 스시집이에요")
        #expect(GiriSpeech.homeLine(.newScene(scene: "돈카츠집", step: "간판")) == "다음 여행지는 돈카츠집이에요")
        #expect(GiriSpeech.homeLine(.stepB(scene: "돈카츠집", step: "메뉴")) == "메뉴 읽으러 가요")
        #expect(GiriSpeech.homeLine(.writing(scene: "스시집")) == "이제 손으로 써 봐요")
        #expect(GiriSpeech.homeLine(.resume(scene: "스시집", course: "간판 읽기")) == "하던 데부터 이어서 해요")
        // 가타카나 지역 (home-map.md 12.4).
        #expect(GiriSpeech.homeLine(.katakanaStart(scene: "카페")) == "가타카나 여행을 시작해요")
        #expect(GiriSpeech.homeLine(.allDone) == "가타카나 여행도 다 마쳤어요")
    }

    @Test func unknownNodeKindDecodesAsUnknown() throws {
        let json = #"{"id": "x", "kind": "bridge", "x": 0.5, "y": 10}"#
        let node = try JSONDecoder().decode(MapNode.self, from: Data(json.utf8))
        #expect(node.kind == .unknown)
        #expect(!node.isSession)
    }

    @Test func sessionNodesFollowContentOrder() throws {
        let route = try route()
        #expect(route.sessionNodes.map(\.id) == library.courses.map(\.id))
        #expect(route.count == 48)
        #expect(route.gateID == "katakana-end")
        // 히라가나 끝 표지는 가타카나 출발을 겸하는 경계다. 순서는 바로 다음 칸(카페 a)과 같다.
        #expect(route.isBoundary("hiragana-end"))
        #expect(route.ordinal(of: "hiragana-end") == route.ordinal(of: "cafe-a"))
        #expect(!route.isBoundary("katakana-end"))
    }

    /// 칸은 거의 곧게: 모든 장면 같은 x, 좌우 뒤집기 없음. 띠는 세 칸 위 끝 (R2.1, R2.3).
    @Test func nodesStackNearlyStraight() throws {
        for section in try route().sections where section.kind == .scene {
            let byKind = Dictionary(grouping: section.nodes, by: \.kind)
            let a = try #require(byKind[.step]?.first)
            let b = try #require(byKind[.step]?.last)
            let quiz = try #require(byKind[.write]?.first)
            let band = try #require(byKind[.band]?.first)
            #expect([a.x, b.x, quiz.x] == [0.4, 0.52, 0.46], "\(section.id)")
            #expect([a.y, b.y, quiz.y] == [48, 180, 312])
            #expect(band.x == 0.5 && band.y == 466 && band.front == [0.5, 466])
            // 점선 네 조각: 앞 칸 → a → b → 퀴즈 → 띠. 띠 안으로는 지나지 않는다(띠 아래 끝 418 − 6).
            #expect(section.paths.map(\.to) == [a.id, b.id, quiz.id, band.id])
            #expect(section.paths.allSatisfy { $0.d.count == 2 })
            #expect(section.paths.last?.d.last == [0.46, 412])
        }
    }

    /// 가타카나 장면 띠 스티커 (home-map.md 12.6 C 후보, A·B 순). 단계 a·b에서 한 장씩이 기본이고,
    /// 후보 둘이 모두 단계 b인 드럭스토어·호텔은 map_layout.json의 stickerOverride로 붙인다. 장면 단위로 넣으며 늘린다.
    static let katakanaStickers: [String: [String]] = [
        "cafe": ["kokoa", "tomato"], "restaurant": ["raisu", "ramen"],
        "drinks": ["wain", "remonsawa"], "konbini": ["chikin", "sandoicchi"], "drugstore": ["masuku", "shanpu"],
        "hotel": ["taoru", "beddo"],
        "rentacar": ["taiya", "gasorin"],
        "airport": ["basu", "pasupoto"],
    ]

    @Test func stickersSitAtBandRightEnd() throws {
        let region = try #require(definition().regions.first)
        let arts = region.sections.flatMap(\.stickers).map(\.art)
        // 스시집은 장면 그림이 단어 그림 すし가 되어 스티커를 붙이지 않는다(2026-11-21 사용자 지시, 이슈 #8).
        // 신사 a의 첫 단어가 おまいり가 되어(2026-11-30 배정) 스티커도 omairi. 지도 스티커 에셋은 build_map_art.py로 다시 내보낸다.
        #expect(arts == ["tonkatsu", "hirekatsu", "udon", "kitsune", "eki", "norikae",
                         "omairi", "takoyaki", "yakitori", "sasami", "yu", "nuruyu", "youkoso", "ofuro"])
        // 가타카나 장면: 그림이 들어간 장면은 두 장(home-map.md 12.6 C), 아직 없는 장면은 자리를 비운다(12.5).
        let katakana = try #require(definition().regions.last)
        for section in katakana.sections where section.kind == .scene {
            #expect(section.stickers.map(\.art) == Self.katakanaStickers[section.id] ?? [], "\(section.id)")
            if !section.stickers.isEmpty {
                #expect(section.stickers.map { [$0.x, $0.dx, $0.y] } == [[1, -96, 466], [1, -40, 466]], "\(section.id)")
                #expect(section.stickers.map(\.rotate) == [-6, 6])
            }
        }
        for art in Self.katakanaStickers.values.flatMap({ $0 }) {
            #expect(UIImage(named: "map_sticker_\(art)") != nil, "map_sticker_\(art)")
        }
        let sushi = try #require(region.sections.first { $0.id == "sushi" })
        #expect(sushi.stickers.isEmpty)
        for section in region.sections where section.kind == .scene && section.id != "sushi" {
            // A x 1 − 96, B x 1 − 40 (B 오른쪽 변 = W − 16), 세로 가운데 = 띠 가운데.
            #expect(section.stickers.map { [$0.x, $0.dx, $0.y] } == [[1, -96, 466], [1, -40, 466]], "\(section.id)")
            #expect(section.stickers.map(\.rotate) == [-6, 6])
            #expect(section.stickers.map(\.slot) == ["a", "b"])
        }
    }

    @Test func layoutPlacesSectionsTopDown() throws {
        let map = try definition()
        let sections = try route().sections
        // 402×874: 지도 영역 662pt → 맨 위 여백 662 × 0.7 − 442 = 21.4, 맨 아래 여백 662 × 0.3 − 144 = 54.6.
        // 지도 높이: 히라가나 4448 + 가타카나 4352.
        let layout = MapLayout(sections: sections, metrics: map.metrics, width: 402, viewportHeight: 662)
        #expect(abs(layout.topMargin - 21.4) < 0.001)
        #expect(abs(layout.bottomMargin - 54.6) < 0.001)
        #expect(abs(layout.contentHeight - (21.4 + 4448 + 4352 + 54.6)) < 0.001)
        // 경계 표지는 료칸 띠 위, 카페 a 칸 아래.
        let boundary = try #require(layout.center(of: "hiragana-end"))
        #expect(boundary.y < (layout.front(of: "ryokan")?.y ?? 0) && boundary.y > (layout.center(of: "cafe-a")?.y ?? .infinity))
        let region = try #require(map.regions.first)
        #expect(layout.nodeWidth == 160)
        let start = try #require(layout.center(of: "hiragana-start"))
        #expect(abs(start.y - (layout.contentHeight - 54.6 - 48)) < 0.001)
        #expect(start.x == 201)
        let sushiA = try #require(layout.center(of: "sushi-a"))
        #expect(abs(sushiA.y - (layout.contentHeight - 54.6 - 96 - 48)) < 0.001)
        #expect(abs(sushiA.x - 402 * 0.4) < 0.001)
        // 기리: 칸 오른쪽 변 + 8, 아래 끝 = 칸 가운데 + 30. 402에서 a x 249~321 (2.4, 칸 폭 160).
        let giri = try #require(layout.giriCenter(atNode: "sushi-a"))
        #expect(abs((giri.x - 36) - 248.8) < 0.001)
        #expect(abs((giri.y + 36) - (sushiA.y + 30)) < 0.001)
        // 띠 가운데(장면을 넘는 깡충의 중간 자리).
        let band = try #require(layout.front(of: "sushi"))
        #expect(abs(band.y - (layout.contentHeight - 54.6 - 96 - 466)) < 0.001)
        // 360dp: 칸 폭 0.41 × 360 = 147.6 → 147(내림), 375: 153.
        #expect(MapLayout(region: region, metrics: map.metrics, width: 360, viewportHeight: 600).nodeWidth == 147)
        #expect(MapLayout(region: region, metrics: map.metrics, width: 375, viewportHeight: 600).nodeWidth == 153)
        #expect(map.metrics.practiceWidth(in: 360) == 136 && map.metrics.practiceWidth(in: 402) == 152)
        let small = MapLayout(region: region, metrics: map.metrics, width: 375, viewportHeight: 300)
        #expect(small.topMargin == 0)
    }

    @Test func restOffsetClampsToContent() throws {
        let map = try definition()
        let viewport: CGFloat = 662
        let layout = MapLayout(sections: try route().sections, metrics: map.metrics, width: 402, viewportHeight: viewport)
        // 첫 칸과 마지막 퀴즈 칸 모두 여백 덕분에 쉼 자리(위에서 70%)에 온다.
        for id in ["sushi-a", "ryokan-write", "tonkatsu-b", "cafe-a", "airport-write"] {
            let c = try #require(layout.center(of: id))
            let offset = layout.restOffset(forContentY: c.y, viewportHeight: viewport, restAnchor: 0.7)
            #expect(abs((c.y - offset) - viewport * 0.7) < 0.001, "\(id)")
        }
        // 출발 표지는 지도 맨 아래라 끝까지만 스크롤한다.
        let start = try #require(layout.center(of: "hiragana-start"))
        #expect(layout.restOffset(forContentY: start.y, viewportHeight: viewport, restAnchor: 0.7) == layout.contentHeight - viewport)
    }

    /// 칸·띠·기리·말풍선이 겹치지 않고 화면 폭(여백 16) 안에 든다 (R2.3 "기리 x 확인", "말풍선 세로 확인", 겹침 0).
    @Test @MainActor func layoutHasNoOverlapAndFitsWidth() throws {
        let map = try definition()
        let m = map.metrics
        let route = try route()
        let longest = "다음 여행지는 소바·우동집이에요"
        for width: CGFloat in [360, 375, 402, 440] {
            let layout = MapLayout(sections: route.sections, metrics: m, width: width, viewportHeight: 662)
            var boxes: [(id: String, rect: CGRect)] = []
            for node in route.sessionNodes {
                let f = try #require(layout.frame(of: node.id))
                #expect(f.minX >= 16 && f.maxX <= width - 16, "\(width) \(node.id) 칸 \(f)")
                boxes.append((node.id, f))
            }
            for section in route.sections where section.kind == .scene {
                let c = try #require(layout.front(of: section.id))
                boxes.append((section.id, CGRect(x: 16, y: c.y - m.band / 2, width: width - 32, height: m.band)))
            }
            for (i, a) in boxes.enumerated() {
                for b in boxes[(i + 1)...] {
                    #expect(!a.rect.intersects(b.rect), "\(width): \(a.id)와 \(b.id)가 겹침")
                }
            }
            // 기리와 가장 긴 한 줄 말풍선: 어느 칸에 서도 다른 칸·띠와 겹치지 않고 화면 안에 든다.
            for node in route.sessionNodes {
                let g = try #require(layout.giriCenter(atNode: node.id))
                let giri = CGRect(x: g.x - m.giri / 2, y: g.y - m.giri / 2, width: m.giri, height: m.giri)
                #expect(giri.maxX <= width - 16, "\(width) \(node.id) 기리 \(giri)")
                let bubble = MapLineBubble.layout(text: longest, giriCenter: g, width: width, metrics: m).frame
                #expect(bubble.minX >= 16 && bubble.maxX <= width - 16, "\(width) \(node.id) 말풍선 \(bubble)")
                #expect(bubble.maxY <= giri.minY, "\(width) \(node.id) 말풍선이 기리를 덮음")
                for box in boxes {
                    #expect(!giri.intersects(box.rect), "\(width): \(node.id) 기리가 \(box.id)와 겹침")
                    #expect(!bubble.intersects(box.rect), "\(width): \(node.id) 말풍선이 \(box.id)와 겹침")
                }
            }
            // 띠 글자 자리(그림 72 + 12 ~ 스티커 A 왼쪽 − 12)가 가장 긴 가나 줄(6자 약 126pt)보다 넓다.
            let textRoom = (width - 16 - m.sticker * 2 - m.stickerGap - 12) - (16 + m.bandArt + 12)
            #expect(textRoom >= 126, "\(width): 띠 글자 자리 \(textRoom)")
        }
    }

    /// 코스 칸 두 줄이 가장 좁은 360pt 칸(글 폭 = 칸 − 좌우 12)에 0.85배 안으로 들어간다 (home-map.md 2.1, 11번).
    /// 실패하면 이름을 줄이지 말고 planner에게 단계 이름을 줄여 달라고 한다.
    @Test @MainActor func courseLabelsFitNarrowestCapsule() throws {
        let map = try definition()
        let room = map.metrics.nodeWidth(in: 360) - MapShape.nodePadding * 2
        let nameFont = UIFont.systemFont(ofSize: MapShape.nodeNameSize, weight: .bold)
        let rounded = nameFont.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: MapShape.nodeNameSize) } ?? nameFont
        let kanaFont = UIFont.systemFont(ofSize: MapShape.nodeKanaSize)
        var widest: (String, CGFloat) = ("", 0)
        for course in library.courses {
            guard let scene = library.scene(of: course) else { continue }
            let name = L.courseName(course)
            let w = (name as NSString).size(withAttributes: [.font: rounded]).width
            if w > widest.1 { widest = (name, w) }
            #expect(w * MapShape.nodeMinScale <= room, "\(course.id) \(name): \(w)pt, 칸 글 폭 \(room)")
            let kana = (course.step?.kana ?? scene.kana).joined()
            let kanaWidth = (kana as NSString).size(withAttributes: [.font: kanaFont, .kern: MapShape.nodeKanaSpacing]).width
            let line = kanaWidth + MapShape.nodeIcon + MapShape.nodeIconGap
            #expect(line * MapShape.nodeMinScale <= room, "\(course.id) 글자 줄 \(line)pt")
        }
        print("가장 긴 코스 이름: \(widest.0) \(widest.1)pt, 360pt 칸 글 폭 \(room)")
    }

    @Test func dotsAreEvenlySpaced() {
        let dots = MapSectionView.dotCenters(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 68), spacing: 12)
        #expect(dots.count == 6)
        #expect(abs(dots[0].y - 4) < 0.001 && abs(dots[5].y - 64) < 0.001)
        // 짧은 조각은 가운데 한 점.
        let one = MapSectionView.dotCenters(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 10), spacing: 12)
        #expect(one.count == 1 && abs(one[0].y - 5) < 0.001)
    }

    // MARK: 지금 칸

    @Test func currentNodeFollowsCompletedSessions() throws {
        let route = try route()
        #expect(route.currentNodeID(completed: []) == "sushi-a")
        #expect(route.currentNodeID(completed: completed(1)) == "sushi-b")
        #expect(route.currentNodeID(completed: completed(3)) == "tonkatsu-a")
        #expect(route.currentNodeID(completed: completed(23)) == "ryokan-write")
        #expect(route.currentNodeID(completed: completed(24)) == "cafe-a")
        #expect(route.currentNodeID(completed: completed(47)) == "airport-write")
        #expect(route.currentNodeID(completed: completed(48)) == "katakana-end")
    }

    @Test func currentNodeMatchesHomeTarget() throws {
        let route = try route()
        for n in [0, 1, 2, 3, 7, 12, 23] {
            let store = ProgressStore(storage: MapMemoryStorage(completed: completed(n)))
            let target = try #require(store.homeTarget())
            #expect(route.currentNodeID(completed: store.state.completedCourseIDs) == target.course.id)
            #expect(store.mapCurrentNodeID(route: route) == target.course.id)
        }
        // 히라가나 장면 8을 끝내면 가타카나 장면 1 단계 a가 열린다.
        let hiraganaDone = ProgressStore(storage: MapMemoryStorage(completed: completed(24)))
        #expect(hiraganaDone.homeTarget()?.course.id == "cafe-a")
        #expect(hiraganaDone.mapCurrentNodeID(route: route) == "cafe-a")
        let done = ProgressStore(storage: MapMemoryStorage(completed: completed(48)))
        #expect(done.homeTarget() == nil)
        #expect(done.mapCurrentNodeID(route: route) == "katakana-end")
    }

    // MARK: 칸 상태

    @Test func steadyStatesFromProgress() throws {
        let route = try route()
        let done = completed(4)  // 스시집 끝, 돈카츠집 a 끝
        let display = MapDisplay(index: 4)
        #expect(route.state(ofSession: "sushi-a", display: display) == .completed)
        #expect(route.state(ofSession: "tonkatsu-a", display: display) == .completed)
        #expect(route.state(ofSession: "tonkatsu-b", display: display) == .current)
        #expect(route.state(ofSession: "tonkatsu-write", display: display) == .locked)
        #expect(route.state(ofSession: "soba-a", display: display) == .locked)
        #expect(route.state(ofBand: "sushi", display: display, completed: done) == .completed)
        #expect(route.state(ofBand: "tonkatsu", display: display, completed: done) == .open)
        #expect(route.state(ofBand: "soba", display: display, completed: done) == .locked)
    }

    @Test func displayStagesDuringHop() throws {
        let route = try route()
        var display = MapDisplay(index: 0)
        #expect(route.state(ofSession: "sushi-a", display: display) == .current)
        #expect(route.state(ofSession: "sushi-b", display: display) == .locked)
        display.markIndex = 1
        #expect(route.state(ofSession: "sushi-a", display: display) == .completed)
        #expect(route.state(ofSession: "sushi-b", display: display) == .locked)
        display.currentIndex = 1
        #expect(route.state(ofSession: "sushi-b", display: display) == .current)
    }

    /// 장면 완료: 띠의 체크·스티커는 기리가 띠에 내려앉을 때 붙고, 다음 띠도 그때 열린다 (R2.4).
    @Test func bandCompletesWhenGiriLands() throws {
        let route = try route()
        let done = completed(3)  // 스시집 퀴즈까지 끝
        var display = MapDisplay(index: 2)  // 보여 준 칸 = 스시집 퀴즈(연출 전)
        #expect(route.state(ofBand: "sushi", display: display, completed: done) == .open)
        #expect(route.state(ofBand: "tonkatsu", display: display, completed: done) == .locked)
        display.markIndex = 3
        #expect(route.state(ofBand: "sushi", display: display, completed: done) == .open)
        display.bandDoneIndex = 3
        display.bandOpenIndex = 3
        #expect(route.state(ofBand: "sushi", display: display, completed: done) == .completed)
        #expect(route.state(ofBand: "tonkatsu", display: display, completed: done) == .open)
        // 진도를 되돌렸으면(끝내지 않은 세션이 있으면) 띠는 완료가 아니다.
        #expect(route.state(ofBand: "sushi", display: MapDisplay(index: 3), completed: completed(2)) == .open)
    }

    // MARK: 다음 칸과 깡충 계획

    @Test func oneStepHop() throws {
        let route = try route()
        #expect(route.transition(from: "sushi-a", to: "sushi-b", maxChain: 3) == .hops([MapHop(to: .node("sushi-b"), kind: .step)]))
        #expect(route.transition(from: "sushi-b", to: "sushi-write", maxChain: 3) == .hops([MapHop(to: .node("sushi-write"), kind: .step)]))
    }

    @Test func sceneCrossingGoesThroughFinishedBand() throws {
        let route = try route()
        #expect(route.transition(from: "sushi-write", to: "tonkatsu-a", maxChain: 3) == .hops([
            MapHop(to: .front("sushi"), kind: .scene),
            MapHop(to: .node("tonkatsu-a"), kind: .scene),
        ]))
        // 지역을 넘을 때: 료칸 띠 → 경계 표지 → 카페 a (home-map.md 12.4).
        #expect(route.transition(from: "ryokan-write", to: "cafe-a", maxChain: 3) == .hops([
            MapHop(to: .front("ryokan"), kind: .scene),
            MapHop(to: .node("hiragana-end"), kind: .scene),
            MapHop(to: .node("cafe-a"), kind: .scene),
        ]))
        #expect(route.transition(from: "airport-write", to: "katakana-end", maxChain: 3) == .hops([
            MapHop(to: .front("airport"), kind: .scene),
            MapHop(to: .node("katakana-end"), kind: .scene),
        ]))
    }

    /// 히라가나를 다 끝내고 경계 표지에 서 있던 기리(가타카나가 없던 때 본 칸)는 카페 a로 한 번만 뛴다 (12.4).
    @Test func boundaryShownHopsOnceIntoKatakana() throws {
        let route = try route()
        #expect(route.transition(from: "hiragana-end", to: "cafe-a", maxChain: 3) == .hops([MapHop(to: .node("cafe-a"), kind: .scene)]))
        #expect(route.transition(from: "hiragana-end", to: "cafe-b", maxChain: 3) == .jump)
        #expect(route.transition(from: "hiragana-end", to: "hiragana-end", maxChain: 3) == .none)
    }

    @Test func chainedHops() throws {
        let route = try route()
        // a → b → 퀴즈 → 띠 → 다음 a (가장 긴 경우).
        #expect(route.transition(from: "sushi-a", to: "tonkatsu-a", maxChain: 3) == .hops([
            MapHop(to: .node("sushi-b"), kind: .step),
            MapHop(to: .node("sushi-write"), kind: .step),
            MapHop(to: .front("sushi"), kind: .scene),
            MapHop(to: .node("tonkatsu-a"), kind: .scene),
        ]))
    }

    @Test func noHopWhenSameFarBackOrUnknown() throws {
        let route = try route()
        #expect(route.transition(from: "sushi-b", to: "sushi-b", maxChain: 3) == .none)
        #expect(route.transition(from: "sushi-a", to: "tonkatsu-b", maxChain: 3) == .jump)  // 4칸 앞
        #expect(route.transition(from: "tonkatsu-a", to: "sushi-a", maxChain: 3) == .jump)  // 뒤로(진도 초기화)
        #expect(route.transition(from: nil, to: "sushi-a", maxChain: 3) == .jump)  // 첫 실행
        #expect(route.transition(from: "unknown-a", to: "sushi-a", maxChain: 3) == .jump)  // 데이터 교체
    }

    @Test func shownNodeStorageRoundTrips() {
        let defaults = UserDefaults(suiteName: "MapTests-\(UUID().uuidString)")!
        let store = MapShownStore(defaults: defaults)
        #expect(store.shownNodeID == nil)
        store.shownNodeID = "sushi-b"
        #expect(MapShownStore(defaults: defaults).shownNodeID == "sushi-b")
        #expect(defaults.string(forKey: "map.lastShownNodeID") == "sushi-b")
    }
}

/// 끝낸 세션만 든 진도.
private final class MapMemoryStorage: ProgressStorage {
    private var state: ProgressState?

    init(completed: Set<String>) {
        var state = ProgressState()
        for id in completed {
            var progress = CourseProgress()
            progress.completed = true
            state.courses[id] = progress
        }
        self.state = state
    }

    func load() -> ProgressState? { state }
    func save(_ state: ProgressState) { self.state = state }
}
