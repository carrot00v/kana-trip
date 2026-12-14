// 말하기 시험은 시험용 메뉴의 한 항목이라 같은 플래그 뒤에 둔다(App/TestBuild.swift). 프로덕션 바이너리에는 들어가지 않는다.
#if DEBUG || TESTFLIGHT_MENU
import AVFoundation
import Observation
import os
import Speech

/// 말하기 시험용 인식기. `SFSpeechRecognizer(ja-JP)` + `AVAudioEngine`. 외부 패키지·서버 없음.
/// 기기 내 인식을 지원하면 늘 기기 안에서만 처리한다. 지원하지 않으면 `allowServer`일 때만 서버 인식을 쓴다.
@MainActor
@Observable
final class SpeechTrialRecognizer {
    enum Permission: Equatable {
        case unknown
        case granted
        /// 거절·제한. 어느 권한인지 적는다.
        case denied(String)
    }

    enum State: Equatable {
        case idle
        case listening
        /// 말이 끝나 최종 결과를 기다리는 중.
        case finishing
    }

    /// 한 번 듣고 끝난 결과.
    struct Outcome {
        let candidates: [String]
        let onDevice: Bool
        let error: String?
    }

    /// 말이 멈추고 이만큼 조용하면 끝낸다.
    static let silenceTimeout: TimeInterval = 2
    /// 듣기를 시작하고 아무 말도 잡히지 않으면 이만큼 뒤에 끝낸다.
    static let startTimeout: TimeInterval = 6
    /// endAudio 뒤 최종 결과를 이만큼만 기다린다.
    static let finalTimeout: TimeInterval = 3

    private(set) var permission: Permission = .unknown
    private(set) var state: State = .idle
    /// 듣는 동안의 중간 결과(최상위).
    private(set) var partial = ""
    let recognizerAvailable: Bool
    let supportsOnDevice: Bool

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ja-JP"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var lastCandidates: [String] = []
    private var lastError: String?
    private var onDevice = false
    private var timer: Task<Void, Never>?
    private var completion: ((Outcome) -> Void)?
    private static let log = Logger(subsystem: "com.carrotlab.kanatrip", category: "SpeechTrial")

    init() {
        recognizerAvailable = recognizer != nil
        supportsOnDevice = recognizer?.supportsOnDeviceRecognition ?? false
        refreshPermission()
    }

    /// 지금 권한 상태를 읽는다(묻지 않는다).
    func refreshPermission() {
        let speech = SFSpeechRecognizer.authorizationStatus()
        let mic = AVAudioApplication.shared.recordPermission
        if speech == .denied || speech == .restricted {
            permission = .denied("음성 인식")
        } else if mic == .denied {
            permission = .denied("마이크")
        } else if speech == .authorized && mic == .granted {
            permission = .granted
        } else {
            permission = .unknown
        }
    }

    /// 아직 묻지 않은 권한을 묻는다.
    func requestPermissions() async {
        if SFSpeechRecognizer.authorizationStatus() == .notDetermined {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                SFSpeechRecognizer.requestAuthorization { _ in done.resume() }
            }
        }
        if AVAudioApplication.shared.recordPermission == .undetermined {
            _ = await AVAudioApplication.requestRecordPermission()
        }
        refreshPermission()
    }

    /// 듣기 시작. 끝나면 `completion`을 한 번 부른다.
    /// 기기 내 인식을 지원하지 않고 `allowServer`도 꺼져 있으면 시작하지 않고 바로 오류로 끝낸다.
    func start(contextualStrings: [String]?, allowServer: Bool, completion: @escaping (Outcome) -> Void) {
        guard state == .idle else { return }
        guard let recognizer, recognizer.isAvailable else {
            completion(Outcome(candidates: [], onDevice: false, error: "인식기를 쓸 수 없음(isAvailable = false)"))
            return
        }
        guard supportsOnDevice || allowServer else {
            completion(Outcome(candidates: [], onDevice: false, error: "기기 내 인식 미지원, 서버 인식 꺼짐"))
            return
        }
        Speaker.shared.stop()
        self.completion = completion
        lastCandidates = []
        lastError = nil
        partial = ""
        onDevice = supportsOnDevice

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = supportsOnDevice
        request.addsPunctuation = false
        if let contextualStrings { request.contextualStrings = contextualStrings }
        self.request = request

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw NSError(domain: "SpeechTrial", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "마이크 입력 형식이 없음(\(format))"])
            }
            input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(request))
            engine.prepare()
            try engine.start()
        } catch {
            Self.log.error("듣기 시작 실패: \(error.localizedDescription, privacy: .public)")
            lastError = "듣기 시작 실패: \(error.localizedDescription)"
            teardownAudio()
            deliver()
            return
        }

        state = .listening
        task = recognizer.recognitionTask(with: request, resultHandler: Self.resultBlock { [weak self] candidates, isFinal, message in
            self?.handle(candidates: candidates, isFinal: isFinal, error: message)
        })
        armTimer(Self.startTimeout)
    }

    /// 마이크 버튼을 다시 누름: 소리 넣기를 멈추고 최종 결과를 기다린다.
    func stop() {
        guard state == .listening else { return }
        state = .finishing
        teardownAudio()
        request?.endAudio()
        armTimer(Self.finalTimeout)
    }

    /// 화면을 떠날 때. 결과를 버린다.
    func cancel() {
        completion = nil
        task?.cancel()
        teardownAudio()
        finishTask()
        state = .idle
    }

    // MARK: 내부

    // 오디오 스레드와 인식기 큐에서 불리는 블록은 메인 액터 밖에서 만든다(메인 액터 격리 검사에 걸리지 않게).
    nonisolated private static func tapBlock(_ request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
    }

    nonisolated private static func resultBlock(
        _ forward: @escaping @MainActor ([String]?, Bool, String?) -> Void
    ) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            let candidates = result?.transcriptions.map(\.formattedString)
            let isFinal = result?.isFinal ?? false
            let message = error.map { ($0 as NSError).localizedDescription }
            Task { @MainActor in forward(candidates, isFinal, message) }
        }
    }

    private func handle(candidates: [String]?, isFinal: Bool, error: String?) {
        guard state != .idle else { return }
        if let candidates, !candidates.isEmpty {
            lastCandidates = candidates
            partial = candidates[0]
            if state == .listening { armTimer(Self.silenceTimeout) }
        }
        if isFinal {
            deliver()
        } else if let error {
            // 최종 결과 없이 끝남(말이 없었거나 취소). 그때까지 받은 후보로 끝낸다.
            if lastCandidates.isEmpty { lastError = error }
            deliver()
        }
    }

    private func armTimer(_ seconds: TimeInterval) {
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            switch self.state {
            case .listening: self.stop()
            case .finishing: self.deliver()
            case .idle: break
            }
        }
    }

    private func deliver() {
        guard state != .idle || completion != nil else { return }
        timer?.cancel()
        timer = nil
        if state == .listening { teardownAudio() }
        task?.cancel()
        finishTask()
        state = .idle
        let outcome = Outcome(candidates: lastCandidates, onDevice: onDevice, error: lastError)
        let done = completion
        completion = nil
        done?(outcome)
    }

    private func finishTask() {
        task = nil
        request = nil
    }

    /// 마이크를 끄고 오디오 세션을 발음 재생용(.playback)으로 돌려놓는다. Speaker는 카테고리를 한 번만 정하므로 여기서 되돌린다.
    private func teardownAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
    }
}
#endif
