#if DEBUG
import UIKit
import os

/// 접근성 요소 트리 기록(디버그 빌드 전용). VoiceOver를 귀로 듣기 어려운 시뮬레이터에서 읽는 순서와 레이블을 확인하려고 둔다.
/// 1초마다 화면의 접근성 요소를 앱이 내주는 순서대로 모아, 바뀌었을 때만 로그에 남긴다.
/// 모달(`accessibilityViewIsModal`) 화면이 떠 있으면 VoiceOver처럼 그 아래는 뺀다.
///   -debugAXDump    켜기
///   xcrun simctl spawn <기기> log stream --level info --predicate 'subsystem == "com.carrotlab.kanatrip" AND category == "AXDump"'
enum DebugAXDump {
    static var enabled: Bool { ProcessInfo.processInfo.arguments.contains("-debugAXDump") }

    private static let log = Logger(subsystem: "com.carrotlab.kanatrip", category: "AXDump")
    private static var timer: Timer?
    private static var last = ""

    static func startIfEnabled() {
        guard enabled, timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { dump() }
        }
    }

    @MainActor
    private static func dump() {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .filter { !$0.isHidden }
        var lines: [String] = []
        for window in windows {
            var roots: [NSObject] = [window]
            if let modal = modalView(in: window) { roots = [modal] }
            for root in roots { collect(root, into: &lines, depth: 0) }
        }
        let text = lines.joined(separator: "\n")
        guard text != last else { return }
        last = text
        log.info("AX tree (\(lines.count, privacy: .public) elements)\n\(text, privacy: .public)")
    }

    /// 가장 위에 있는 모달 뷰(덮개). 없으면 nil.
    @MainActor
    private static func modalView(in view: UIView) -> UIView? {
        var found: UIView?
        func walk(_ v: UIView) {
            guard !v.isHidden, v.alpha > 0.01 else { return }
            if v.accessibilityViewIsModal { found = v }
            v.subviews.forEach(walk)
        }
        walk(view)
        return found
    }

    @MainActor
    private static func collect(_ node: NSObject, into lines: inout [String], depth: Int) {
        guard depth < 60 else { return }
        if let view = node as? UIView, view.isHidden || view.alpha < 0.01 { return }
        if node.accessibilityElementsHidden { return }
        if node.isAccessibilityElement {
            lines.append(describe(node))
            return
        }
        if let elements = node.accessibilityElements as? [NSObject], !elements.isEmpty {
            elements.forEach { collect($0, into: &lines, depth: depth + 1) }
            return
        }
        let count = node.accessibilityElementCount()
        if count > 0, count != NSNotFound {
            for i in 0..<count {
                if let child = node.accessibilityElement(at: i) as? NSObject { collect(child, into: &lines, depth: depth + 1) }
            }
            return
        }
        if let view = node as? UIView {
            view.subviews.forEach { collect($0, into: &lines, depth: depth + 1) }
        }
    }

    @MainActor
    private static func describe(_ node: NSObject) -> String {
        var parts = ["\"\(node.accessibilityLabel ?? "")\""]
        if let value = node.accessibilityValue, !value.isEmpty { parts.append("value=\"\(value)\"") }
        if let hint = node.accessibilityHint, !hint.isEmpty { parts.append("hint=\"\(hint)\"") }
        let traits = node.accessibilityTraits
        var names: [String] = []
        if traits.contains(.button) { names.append("button") }
        if traits.contains(.header) { names.append("header") }
        if traits.contains(.image) { names.append("image") }
        if traits.contains(.staticText) { names.append("text") }
        if traits.contains(.notEnabled) { names.append("disabled") }
        if !names.isEmpty { parts.append("[\(names.joined(separator: ","))]") }
        let f = node.accessibilityFrame
        parts.append(String(format: "@(%.0f,%.0f %.0fx%.0f)", f.minX, f.minY, f.width, f.height))
        return "  - " + parts.joined(separator: " ")
    }
}
#endif
