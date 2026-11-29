import Foundation

// 지도의 칸 상태, 지금 칸, 돌아왔을 때의 깡충 계획 (docs/design/home-map.md 2.1, 4.1~4.4, "2026-11-21 재구성안" R2.3·R2.4).
// SwiftUI와 ProgressStore에 의존하지 않는다. 입력은 끝낸 세션 id 집합뿐이라 테스트에서 바로 만든다.

/// 세션 칸의 상태 (2.1). 하던 중은 모양을 바꾸지 않으므로 따로 두지 않는다.
enum MapNodeState: Equatable {
    case locked, current, completed
}

/// 장면 띠의 상태 (R2.3).
enum MapBandState: Equatable {
    case locked, open, completed
}

/// 기리가 밟는 자리: 세션 칸·지역 끝 표지, 또는 장면을 넘을 때 거치는 장면 띠 (R2.4).
enum MapWaypoint: Equatable, Hashable {
    case node(String)
    case front(String)
}

/// 깡충 한 번.
struct MapHop: Equatable {
    enum Kind: Equatable {
        /// 같은 장면 안의 칸 이동, 지역 끝 표지로. 0.35초.
        case step
        /// 장면을 넘는 두 번 가운데 하나. 0.3초 (4.4).
        case scene
    }

    let to: MapWaypoint
    let kind: Kind
}

/// 보여 준 칸과 지금 칸을 비교한 결과 (4.1).
enum MapTransition: Equatable {
    /// 같음. 연출 없음.
    case none
    /// 너무 멀거나 뒤로 갔거나 보여 준 칸이 없음. 연출 없이 결과 상태.
    case jump
    /// 1~maxChainSessions칸 앞. 깡충들.
    case hops([MapHop])
}

/// 화면에 그리는 진행 정도. 평소에는 네 값이 모두 지금 칸의 순서와 같고, 연출 동안 따로 움직인다 (4.2~4.4, R2.4).
/// 값은 세션 칸의 순서(0부터, 지역 끝 표지 = 세션 수).
struct MapDisplay: Equatable {
    /// 이보다 앞 칸은 완료로 그린다.
    var markIndex: Int
    /// 지금 모양(노랑 캡슐)으로 그릴 칸.
    var currentIndex: Int
    /// a 칸의 순서가 이 값 이하인 장면의 띠는 열림으로 그린다.
    var bandOpenIndex: Int
    /// 마지막 칸(종합 퀴즈)의 순서가 이 값보다 작은 장면의 띠는 완료(체크 + 스티커)로 그린다.
    /// 장면 완료 연출에서 기리가 띠에 내려앉을 때 올라간다.
    var bandDoneIndex: Int

    init(index: Int) {
        markIndex = index
        currentIndex = index
        bandOpenIndex = index
        bandDoneIndex = index
    }
}

/// 지도 길 순서. map.json의 지역들(히라가나 → 가타카나)을 아래에서 위로 이어 한 길로 본다 (home-map.md 12.1).
struct MapRoute {
    let regions: [MapRegion]
    /// 모든 지역의 구간을 아래(출발)에서 위(마지막 지역 끝) 순서로 이은 것.
    let sections: [MapSection]
    /// 세션 칸을 구간 순서 → 구간 안 배열 순서로 이은 것.
    let sessionNodes: [MapNode]
    private let sessionOrdinal: [String: Int]
    /// 세션 칸 id → 그 장면의 띠 id.
    private let bandOfSession: [String: String]
    /// 띠 id → 그 장면 a 칸의 순서.
    private let firstOrdinalOfBand: [String: Int]
    private let lastOrdinalOfBand: [String: Int]
    /// 마지막 지역 끝 표지 id. 모든 세션을 끝내면 기리가 선다.
    let gateID: String?
    /// 지역 사이 경계 표지(히라가나 끝 = 가타카나 출발) → 그 표지 바로 다음 세션 칸의 순서.
    private let boundaryNext: [String: Int]
    /// 경계 표지 바로 앞 세션 칸의 순서 → 표지 id. 지역을 넘는 깡충이 표지를 거친다 (12.4).
    private let boundaryAfter: [Int: String]

    init(region: MapRegion) {
        self.init(regions: [region])
    }

    init(regions: [MapRegion]) {
        self.regions = regions
        sections = regions.flatMap(\.sections)
        var sessions: [MapNode] = []
        var ordinal: [String: Int] = [:]
        var band: [String: String] = [:]
        var first: [String: Int] = [:]
        var last: [String: Int] = [:]
        var gates: [(id: String, next: Int)] = []
        for section in sections {
            let bandID = section.nodes.first { $0.kind == .band }?.id
            for node in section.nodes {
                if node.isSession {
                    ordinal[node.id] = sessions.count
                    if let bandID {
                        band[node.id] = bandID
                        if first[bandID] == nil { first[bandID] = sessions.count }
                        last[bandID] = sessions.count
                    }
                    sessions.append(node)
                }
                if node.kind == .gate { gates.append((node.id, sessions.count)) }
            }
        }
        sessionNodes = sessions
        sessionOrdinal = ordinal
        bandOfSession = band
        firstOrdinalOfBand = first
        lastOrdinalOfBand = last
        gateID = gates.last?.id
        let boundaries = gates.dropLast().filter { $0.next < sessions.count }
        boundaryNext = Dictionary(boundaries.map { ($0.id, $0.next) }, uniquingKeysWith: { first, _ in first })
        boundaryAfter = Dictionary(boundaries.map { ($0.next - 1, $0.id) }, uniquingKeysWith: { first, _ in first })
    }

    /// 세션 칸 수. 지역 끝 표지의 순서이기도 하다.
    var count: Int { sessionNodes.count }

    /// 세션 칸 또는 지역 끝 표지의 순서. 경계 표지는 바로 다음 칸의 순서로 본다(앞 칸은 모두 끝냈다).
    func ordinal(of nodeID: String) -> Int? {
        if let i = sessionOrdinal[nodeID] { return i }
        if nodeID == gateID { return count }
        return boundaryNext[nodeID]
    }

    /// 지역 사이 경계 표지인지.
    func isBoundary(_ nodeID: String) -> Bool {
        boundaryNext[nodeID] != nil
    }

    /// 순서에 있는 칸 id. 세션 수면 지역 끝 표지.
    func nodeID(at ordinal: Int) -> String? {
        if sessionNodes.indices.contains(ordinal) { return sessionNodes[ordinal].id }
        return ordinal == count ? gateID : nil
    }

    func band(ofSession nodeID: String) -> String? {
        bandOfSession[nodeID]
    }

    // MARK: 지금 칸

    /// 지금 칸: 처음으로 끝내지 않은 세션 칸. 모두 끝냈으면 지역 끝 표지 (4.1).
    /// 세션은 한 줄로 열리므로 `ProgressStore.homeTarget`의 세션과 같다.
    func currentNodeID(completed: Set<String>) -> String? {
        sessionNodes.first { !completed.contains($0.session ?? $0.id) }?.id ?? gateID
    }

    // MARK: 상태

    func state(ofSession nodeID: String, display: MapDisplay) -> MapNodeState {
        guard let i = sessionOrdinal[nodeID] else { return .locked }
        if i < display.markIndex { return .completed }
        if i == display.currentIndex { return .current }
        return .locked
    }

    /// 장면 띠: 열림·완료 모두 연출이 정한다. 완료는 진도로도 끝났어야 한다(되돌린 진도에서 체크가 남지 않게).
    /// 장면 완료 체크와 스티커는 기리가 띠에 내려앉을 때 붙는다(R2.4). 그 전(연출을 기다리는 동안)은 열림.
    func state(ofBand bandID: String, display: MapDisplay, completed: Set<String>) -> MapBandState {
        guard let first = firstOrdinalOfBand[bandID], let last = lastOrdinalOfBand[bandID] else { return .locked }
        let sessions = sessionNodes[first...last].map { $0.session ?? $0.id }
        if last < display.bandDoneIndex, sessions.allSatisfy(completed.contains) { return .completed }
        return first <= display.bandOpenIndex ? .open : .locked
    }

    // MARK: 연출 계획

    /// 보여 준 칸에서 지금 칸까지의 깡충 (4.1, 4.3, R2.4).
    /// 장면을 넘을 때(종합 퀴즈 → 다음 장면 a 칸, 마지막 퀴즈 → 지역 끝 표지)는 끝낸 장면의 띠를 거쳐 두 번 뛴다.
    /// 지역을 넘을 때(히라가나 마지막 퀴즈 → 가타카나 첫 a 칸)는 띠 → 경계 표지 → a 칸으로 세 번 뛴다 (12.4).
    /// 경계 표지에 서 있던 기리(가타카나가 준비 중이던 때 본 칸)는 다음 a 칸으로 한 번만 뛴다.
    func transition(from shownID: String?, to currentID: String, maxChain: Int) -> MapTransition {
        guard let to = ordinal(of: currentID) else { return .jump }
        guard let shownID, let from = ordinal(of: shownID) else { return .jump }
        if isBoundary(shownID), !isBoundary(currentID) {
            return to == from ? .hops([MapHop(to: .node(currentID), kind: .scene)]) : .jump
        }
        let distance = to - from
        if distance == 0 { return .none }
        guard (1...maxChain).contains(distance) else { return .jump }
        var hops: [MapHop] = []
        for i in from..<to {
            let next = i + 1
            guard let nextID = nodeID(at: next), let fromID = nodeID(at: i) else { return .jump }
            if let doneBand = bandOfSession[fromID], doneBand != bandOfSession[nextID] {
                hops.append(MapHop(to: .front(doneBand), kind: .scene))
                if let boundary = boundaryAfter[i] {
                    hops.append(MapHop(to: .node(boundary), kind: .scene))
                }
                hops.append(MapHop(to: .node(nextID), kind: .scene))
            } else {
                hops.append(MapHop(to: .node(nextID), kind: .step))
            }
        }
        return .hops(hops)
    }
}
