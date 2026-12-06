#if DEBUG
import AVFoundation
import QuartzCore
import os

/// 발음 소리 계측(디버그 빌드 전용, docs/review/sound-check/README.md).
/// `Speaker.speak`를 부른 때를 0으로 두고, 파일 열기·세션 켜기·재생 시작·끝·끊김까지의 시각(ms)을 남긴다.
/// 시뮬레이터에서는 귀로 들을 수 없으므로 로그로 읽는다:
///   xcrun simctl spawn <기기> log stream --level info --predicate 'subsystem == "com.carrotlab.kanatrip" AND category == "SoundTrace"'
/// 단위 테스트는 `observer`로 같은 기록을 받는다.
enum SoundTrace {
    enum Event: Equatable {
        /// 보기를 눌러 답 소리를 내려 함(ChapterQuizView). 소리를 내지 않으면 `skipped`.
        case answerTap(item: String)
        case skipped(reason: String)
        case speak(text: String, plan: String)
        /// AVAudioPlayer를 만든 직후(파일 열기).
        case playerCreated
        case playerFailed
        case sessionActive
        /// prepareToPlay 직후(디코드 준비).
        case prepared
        /// play()가 true를 돌려준 때.
        case playStarted(file: String, duration: TimeInterval)
        case playFailed
        /// 재생 0.1초 뒤 재생 위치가 나아가고 있음.
        case advancing(TimeInterval)
        case notAdvancing
        /// 내장 음성이 말하기 시작함(didStart).
        case synthStarted
        case finished(success: Bool)
        case decodeError
        /// 하던 소리를 끊음. `by`는 끊은 쪽(speak = 새 소리, stop(owner) = 화면이 사라짐).
        case halted(by: String, wasPlaying: Bool, at: TimeInterval)
        case interruption(began: Bool)
        case routeChange(reason: UInt)
        /// 그 밖의 기준점(답 저장이 끝난 때 등).
        case mark(String)
    }

    struct Record {
        /// speak 한 번마다 올리는 번호. answerTap/skipped는 다음 speak의 번호를 미리 쓴다.
        let id: Int
        let event: Event
        /// 마지막 speak(또는 answerTap)부터 지난 시간(ms).
        let elapsed: Double
        let time: CFTimeInterval
    }

    static var observer: ((Record) -> Void)?
    private static let log = Logger(subsystem: "com.carrotlab.kanatrip", category: "SoundTrace")
    private static var id = 0
    private static var start: CFTimeInterval = CACurrentMediaTime()
    private static var tapTime: CFTimeInterval?
    private static var observing = false

    /// 보기를 누른 때. 바로 이어지는 speak의 기준 시각으로도 쓴다.
    static func answerTap(item: String) {
        tapTime = CACurrentMediaTime()
        start = tapTime!
        emit(.answerTap(item: item), id: id + 1)
    }

    static func skipped(_ reason: String) {
        emit(.skipped(reason: reason), id: id + 1)
        tapTime = nil
    }

    static func begin(text: String, kind: SpeechKind, plan: SpeechPlan, owner: UUID?) {
        id += 1
        let now = CACurrentMediaTime()
        // 보기를 누른 직후의 speak면 누른 때를 기준으로 둔다(사이에 한 일까지 잰다).
        if let tapTime, now - tapTime < 0.05 { start = tapTime } else { start = now }
        tapTime = nil
        let planText: String
        switch plan {
        case .silent: planText = "silent"
        case .file(let name, _): planText = "file:\(name)"
        case .synthesized: planText = "tts"
        }
        let who = owner.map { String($0.uuidString.prefix(4)) } ?? "nil"
        emit(.speak(text: text, plan: "\(planText) kind=\(kind == .kana ? "kana" : "word") owner=\(who)"))
    }

    static func emit(_ event: Event, id: Int? = nil) {
        let now = CACurrentMediaTime()
        let record = Record(id: id ?? self.id, event: event, elapsed: (now - start) * 1000, time: now)
        log.info("#\(record.id, privacy: .public) +\(record.elapsed, format: .fixed(precision: 1), privacy: .public)ms \(String(describing: event), privacy: .public)")
        observer?(record)
    }

    /// 세션 끊김(전화, 다른 앱)과 출력 경로 바뀜(이어폰)을 남긴다.
    static func observeSession() {
        guard !observing else { return }
        observing = true
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            emit(.interruption(began: type == .began))
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { note in
            emit(.routeChange(reason: note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0))
        }
    }
}
#endif
