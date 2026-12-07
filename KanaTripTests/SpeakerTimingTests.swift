#if DEBUG
import Foundation
import Testing
@testable import KanaTrip

// 보기를 누른 뒤 정답 소리가 나기까지 (docs/review/sound-check/README.md 2번).
// `SoundTrace`(디버그 빌드 전용)로 Speaker가 재생을 시작한 때와 끊긴 때를 받는다. 실제로 소리가 난다.
// Speaker.shared 하나를 같이 쓰므로 차례로 돈다.

@MainActor
@Suite("발음 소리 시각", .serialized)
final class SpeakerTimingTests {
    private var records: [SoundTrace.Record] = []

    init() {
        Speaker.shared.stop()
        SoundTrace.observer = { [weak self] record in self?.records.append(record) }
    }

    deinit {
        SoundTrace.observer = nil
    }

    /// `until`이 참이 되거나 `timeout`이 지날 때까지 메인 큐를 돌리며 기다린다.
    private func wait(timeout: TimeInterval, until: () -> Bool) async {
        let end = Date().addingTimeInterval(timeout)
        while !until(), Date() < end {
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private func started(_ file: String) -> SoundTrace.Record? {
        records.first {
            if case .playStarted(let name, _) = $0.event { name == file } else { false }
        }
    }

    /// 미리 연 파일은 앞 여백(leadIn)이 지나자마자 재생을 시작한다. 파일을 여는 시간이 더해지지 않는다.
    @Test func preparedAnswerStartsRightAfterLeadIn() async throws {
        Speaker.shared.prepare(.bundled("す", as: .kana))
        records.removeAll()
        SoundTrace.answerTap(item: "test す")
        Speaker.shared.speak(.bundled("す", as: .kana))
        await wait(timeout: 2) { started("kana_su.m4a") != nil }
        let play = try #require(started("kana_su.m4a"), "재생 시작 기록이 없음")
        #expect(records.contains { $0.event == .mark("preloaded") }, "미리 연 파일을 쓰지 않음")
        let leadIn = SpeechStyle.leadIn * 1000
        #expect(play.elapsed >= leadIn - 5)
        #expect(play.elapsed < leadIn + 120, "누른 뒤 재생 시작까지 \(play.elapsed)ms")
        await wait(timeout: 2) { records.contains { $0.event == .finished(success: true) } }
        #expect(records.contains { $0.event == .finished(success: true) }, "끝까지 재생되지 않음")
    }

    /// 미리 열지 않은 파일도 앞 여백 안에서 열고 준비한다.
    @Test func unpreparedFileStillStartsNearLeadIn() async throws {
        records.removeAll()
        Speaker.shared.speak(.bundled("か", as: .kana))
        await wait(timeout: 2) { started("kana_ka.m4a") != nil }
        let play = try #require(started("kana_ka.m4a"))
        #expect(play.elapsed < SpeechStyle.leadIn * 1000 + 150, "\(play.elapsed)ms")
        Speaker.shared.stop()
    }

    /// ぱ·パ는 녹음 파일(kana_pa)로, 다른 글자와 같은 지연으로 재생된다(2026-12-07 신고 "파 소리가 이상하다", 최종 적용 8).
    @Test func paPlaysRecordingNearLeadIn() async throws {
        for char in ["ぱ", "パ"] {
            Speaker.shared.stop()
            records.removeAll()
            Speaker.shared.speak(.bundled(char, as: .kana))
            #expect(!records.contains { if case .speak(_, let plan) = $0.event { plan.hasPrefix("tts") } else { false } }, "\(char)")
            await wait(timeout: 2) { started("kana_pa.m4a") != nil }
            let play = try #require(started("kana_pa.m4a"), "\(char): 녹음 파일 재생 기록이 없음")
            print("SoundTrace test: \(char) 녹음 시작 \(play.elapsed)ms")
            #expect(play.elapsed < SpeechStyle.leadIn * 1000 + 150, "\(char): \(play.elapsed)ms")
            #expect(records.allSatisfy { $0.event != .synthStarted }, "\(char)")
        }
        Speaker.shared.stop()
    }

    /// 빠르게 두 번 누르면 앞 소리는 재생 전에 끊기고 뒤 소리만 난다.
    @Test func rapidTapsPlayOnlyTheLast() async throws {
        records.removeAll()
        Speaker.shared.speak(.bundled("あ", as: .kana))
        try await Task.sleep(for: .milliseconds(50))
        Speaker.shared.speak(.bundled("い", as: .kana))
        await wait(timeout: 2) { started("kana_i.m4a") != nil }
        #expect(started("kana_i.m4a") != nil)
        #expect(started("kana_a.m4a") == nil, "끊긴 앞 소리가 재생됨")
        #expect(records.contains { if case .halted(by: "speak", wasPlaying: false, _) = $0.event { true } else { false } })
        Speaker.shared.stop()
    }

    /// 재생 중에 다른 소리를 내면(다음 문항의 자동 재생 등) 하던 소리는 그 자리에서 끊긴다.
    @Test func newSoundCutsThePlayingOne() async throws {
        records.removeAll()
        Speaker.shared.speak(.bundled("すし", as: .word))
        await wait(timeout: 2) { started("word_sushi.m4a") != nil }
        try await Task.sleep(for: .milliseconds(100))
        Speaker.shared.speak(.bundled("こ", as: .kana))
        #expect(records.contains { if case .halted(by: "speak", wasPlaying: true, _) = $0.event { true } else { false } })
        await wait(timeout: 2) { started("kana_ko.m4a") != nil }
        #expect(started("kana_ko.m4a") != nil)
        Speaker.shared.stop()
    }

    /// 녹음이 없는 글자(ぶ·うぉ, missingKana)는 내장 음성으로 읽는다. 처음 읽을 때는 음성을 불러오느라 파일보다 늦다.
    @Test func synthesizedKanaStarts() async throws {
        records.removeAll()
        Speaker.shared.speak(.bundled("ぶ", as: .kana))
        #expect(records.contains { if case .speak(_, let plan) = $0.event { plan.hasPrefix("tts") } else { false } })
        await wait(timeout: 5) { records.contains { $0.event == .synthStarted } }
        let first = records.first { $0.event == .synthStarted }
        try #require(first != nil, "내장 음성이 5초 안에 시작하지 않음")
        print("SoundTrace test: 내장 음성 첫 시작 \(first!.elapsed)ms")
        await wait(timeout: 3) { records.contains { $0.event == .finished(success: true) } }
        records.removeAll()
        Speaker.shared.speak(.bundled("うぉ", as: .kana))
        await wait(timeout: 5) { records.contains { $0.event == .synthStarted } }
        let second = try #require(records.first { $0.event == .synthStarted })
        print("SoundTrace test: 내장 음성 두 번째 시작 \(second.elapsed)ms")
        #expect(second.elapsed < 3000)
        Speaker.shared.stop()
    }

    /// 다른 화면(owner)이 멈춰도 답 소리(owner 없음)는 끊기지 않는다.
    @Test func otherOwnerDoesNotStopAnswerSound() async throws {
        records.removeAll()
        Speaker.shared.speak(.bundled("に", as: .kana))
        Speaker.shared.stop(owner: UUID())
        await wait(timeout: 2) { started("kana_ni.m4a") != nil }
        #expect(started("kana_ni.m4a") != nil)
        #expect(!records.contains { if case .halted = $0.event { true } else { false } })
        Speaker.shared.stop()
    }
}
#endif
