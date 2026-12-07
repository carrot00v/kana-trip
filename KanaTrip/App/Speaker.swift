import AVFoundation
import os
import UIKit

/// 무엇을 읽는지. 글자 하나와 단어는 속도와 읽는 방식이 다르다.
enum SpeechKind {
    /// 글자 하나(す, へ 등). 한 번 읽는다.
    case kana
    /// 단어 전체(すし, かつ丼 등). 한 번 읽는다.
    case word
}

/// 앱에 넣은 발음 소리 목록 (`Resources/Voice/voice_index.json`). 미리 합성한 m4a 파일의 이름을 글자·단어 표기로 찾는다.
/// 글자(`tools/gen_voice_qwen.py final`)와 단어(`tools/gen_voice_qwen.py words`)는 Qwen3-TTS Serena로 만들었다.
/// たこ만 `words-extra`로 다시 만들었다. 2026-11-21부터 번들에 VOICEVOX로 만든 소리는 없다.
/// 탁음·반탁음·요음·외래어 조합 글자(`extra-kana`)와 가타카나 단어(`kata-words`)는 2026-11-30에 같은 화자·설정으로 더했다.
/// 요음·외래어 조합(キャ, ティ)도 히라가나 키(きゃ, てぃ)로 찾는다.
/// 목록에 없는 글자·단어는 기기 내장 음성으로 읽는다.
/// 예전에는 VOICEVOX 크레딧(`credit`)도 들어 있었으나 2026-11-21 사용자 결정으로 표기를 지우며 뺐다(정보 화면 문구는 `L`에 있다).
struct VoiceIndex: Decodable {
    /// 글자 → 파일 이름(확장자 제외).
    let kana: [String: String]
    /// 단어 표기(かつ丼처럼 한자가 붙은 그대로) → 파일 이름.
    let word: [String: String]
    /// 혼자서는 소리가 없는 글자(っ). 눌러도 아무것도 읽지 않는다.
    let silentKana: [String]
    /// 합성이 깨져 파일을 만들지 않은 글자·단어. 내장 음성으로 읽는다.
    let missingKana: [String]
    let missingWords: [String]

    static let resourceName = "voice_index"
    static let fileExtension = "m4a"

    static let bundled: VoiceIndex? = load(from: .main)

    static func load(from bundle: Bundle) -> VoiceIndex? {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json")
            ?? bundle.url(forResource: resourceName, withExtension: "json", subdirectory: "Voice"),
            let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(VoiceIndex.self, from: data)
    }

    /// 가타카나 글자는 같은 소리의 히라가나 파일을 같이 쓴다(ア → あ, ヲ → を. quiz-rules.md 13.7, 14.5).
    func fileName(for text: String, as kind: SpeechKind) -> String? {
        switch kind {
        case .kana: kana[text] ?? Self.hiraganaForm(of: text).flatMap { kana[$0] }
        case .word: word[text]
        }
    }

    /// 소리가 없는 글자: っ·ッ, 장음 ー (rule-cards.md 2.3).
    func isSilent(_ text: String, as kind: SpeechKind) -> Bool {
        guard kind == .kana else { return false }
        return text == Self.longMark || silentKana.contains(text) || Self.hiraganaForm(of: text).map(silentKana.contains) == true
    }

    /// 단어가 소리 목록에 있는지. 목록에 없는 단어(missingWords)는 소리 버튼을 숨긴다(내장 음성으로 읽지 않는다).
    /// 화면은 이 값 대신 `WordVoice`(`word.voice.isAvailable`)를 쓴다.
    /// 가타카나 단어 73개는 2026-11-30부터 파일이 있다(`gen_voice_qwen.py kata-words`).
    func hasWordSound(_ text: String) -> Bool {
        word[text] != nil
    }

    static let longMark = "ー"

    /// 가타카나를 같은 소리의 히라가나로 바꾼다(ァ~ヶ → ぁ~ゖ). 가타카나가 없거나 바꿀 수 없는 글자(ー)가 있으면 nil.
    static func hiraganaForm(of text: String) -> String? {
        var scalars = String.UnicodeScalarView()
        var changed = false
        for scalar in text.unicodeScalars {
            if (0x30A1...0x30F6).contains(scalar.value), let hira = Unicode.Scalar(scalar.value - 0x60) {
                scalars.append(hira)
                changed = true
            } else if (0x3041...0x3096).contains(scalar.value) {
                scalars.append(scalar)
            } else {
                return nil
            }
        }
        return changed ? String(scalars) : nil
    }

    /// 번들 안 파일 위치. Xcode가 폴더를 풀어 넣는 경우와 폴더째 넣는 경우를 모두 찾는다.
    static func url(of name: String, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: name, withExtension: fileExtension)
            ?? bundle.url(forResource: name, withExtension: fileExtension, subdirectory: "Voice")
    }

    /// 앱 번들에 실제로 있는 소리 파일 이름(목록에 적힌 것 가운데). 처음 쓸 때 한 번 찾는다.
    private static let bundledFiles: Set<String> = {
        guard let index = bundled else { return [] }
        return Set((Array(index.kana.values) + Array(index.word.values)).filter { url(of: $0) != nil })
    }()

    /// 앱 번들에 그 이름의 소리 파일이 있는지 (`url(of:) != nil`과 같다. 목록에 적힌 이름만 묻는다).
    static func bundledFileExists(_ name: String) -> Bool {
        bundledFiles.contains(name)
    }
}

/// 한 번 누를 때 무엇을 어떻게 읽을지.
enum SpeechPlan: Equatable {
    /// 소리를 내지 않는다(っ).
    case silent
    /// 번들의 음성 파일을 `repeats`번 재생한다.
    case file(name: String, repeats: Int)
    /// 기기 내장 음성으로 `repeats`번 읽는다.
    case synthesized(text: String, repeats: Int)
}

/// 발음 속도와 읽는 방식.
///
/// 번들 음성이 있으면 그것을 쓰고, 없으면 기기 내장 음성으로 읽는다.
/// 글자 하나는 0.3~0.6초짜리 소리를 넣었으므로(docs/design/voice/README.md "최종 적용 3") 한 번만 읽는다.
/// 짧은 말소리를 두 번 읽던 방식(2026-11-15)은 그만두었다.
///
/// 내장 음성의 속도 값은 iPhone 17 Pro 시뮬레이터(iOS 26.5, Kyoko super-compact)에서
/// `AVSpeechSynthesizer.write`로 합성 길이를 재서 정했다.
/// - 기본 속도(0.5)에서 す는 소리 0.18초, あ는 0.08초로 순식간에 끝난다.
/// - 이 음성은 속도를 낮춰도 길이가 조금만 늘어난다(0.35에서 す 0.22초, 0.0에서도 0.36초).
/// - 장음 기호(すー)로 늘이면 발음이 달라지므로 쓰지 않는다.
enum SpeechStyle {
    static let kanaRate: Float = 0.35
    static let wordRate: Float = 0.42
    /// 글자 하나를 읽는 횟수. 2 이상이면 내장 음성은 `kanaGap`만큼 쉬고, 파일은 이어서(파일 앞뒤 무음만큼 쉬고) 다시 읽는다.
    static let kanaRepeats = 1
    static let kanaGap: TimeInterval = 0.4
    /// 첫 음 앞에 두는 여백. 오디오 경로가 열리는 동안 앞이 잘리지 않게 한다.
    /// 실기기는 세션을 켠 뒤 출력이 열리기까지 시간이 걸려, 짧은 글자 소리의 앞이 묻힐 수 있다.
    /// 글자 파일은 앞 무음이 0.025초이고 본음(-30 dBFS)이 파일 0.02~0.10초(중앙 0.04초)에 시작해,
    /// 누른 뒤 들리기까지 약 0.34초다(2026-11-17, 노래 합성 때는 약 0.47초). 0.2 아래로는 내리지 않는다.
    static let leadIn: TimeInterval = 0.3
    /// 읽기가 끝난 뒤 세션을 닫기까지 기다리는 시간. 이어서 누르면 출력을 다시 열지 않는다.
    static let sessionLinger: TimeInterval = 3

    static func repeats(for kind: SpeechKind) -> Int {
        kind == .kana ? kanaRepeats : 1
    }

    /// 무엇으로 읽을지 정한다. `fileExists`는 번들에 그 이름의 파일이 있는지 확인한다.
    /// 녹음/내장 음성/소리 없음의 판정은 `KanaVoice`·`WordVoice`가 하고, 여기서는 읽는 횟수만 붙인다.
    static func plan(for text: String, as kind: SpeechKind, index: VoiceIndex?,
                     fileExists: (String) -> Bool) -> SpeechPlan {
        switch kind {
        case .kana: plan(KanaVoice.resolve(text, index: index, fileExists: fileExists))
        case .word: plan(WordVoice.resolve(text, index: index, fileExists: fileExists), text: text)
        }
    }

    static func plan(_ voice: KanaVoice) -> SpeechPlan {
        let count = repeats(for: .kana)
        switch voice {
        case .silent: return .silent
        case .recorded(let file): return .file(name: file, repeats: count)
        case .synthesized(let spoken): return .synthesized(text: spoken, repeats: count)
        }
    }

    /// 녹음이 없는 단어(`.none`)도 불리면 내장 음성으로 읽는다. 화면은 그런 단어에 소리 버튼을 두지 않는다.
    static func plan(_ voice: WordVoice, text: String) -> SpeechPlan {
        let count = repeats(for: .word)
        if case .recorded(let file) = voice { return .file(name: file, repeats: count) }
        return .synthesized(text: spokenText(text, as: .word), repeats: count)
    }

    /// 내장 음성에서 혼자 읽으면 다르게 읽히는 글자를 같은 소리의 다른 표기로 바꾼다.
    /// へ는 조사처럼 え(e)로 읽혀 ヘ로 읽는다. は는 ハ와 같은 소리(ha), を는 お(o)로 맞게 읽혀 그대로 둔다.
    static let kanaOverrides: [String: String] = ["へ": "ヘ"]

    static func spokenText(_ text: String, as kind: SpeechKind) -> String {
        switch kind {
        case .kana: kanaOverrides[text] ?? text
        case .word: text
        }
    }

    /// 쓸 수 있는 일본어 음성 하나. 고르는 규칙만 따로 떼어 시험한다.
    struct VoiceCandidate: Equatable {
        let identifier: String
        /// premium 3 > enhanced 2 > default 1 (`AVSpeechSynthesisVoiceQuality.rawValue`).
        let quality: Int
        /// 장난감 음성, 개인 음성, Eloquence(Grandpa 등)처럼 학습용으로 맞지 않는 음성.
        let excluded: Bool
    }

    /// 품질이 가장 높은 음성을 고른다. 같은 품질이면 시스템 기본 음성, 그다음 식별자 순서로 고른다.
    /// 고를 것이 없으면 nil이고, 그때는 시스템 기본 음성을 쓴다.
    static func pickVoice(_ candidates: [VoiceCandidate], systemDefault: String?) -> String? {
        let usable = candidates.filter { !$0.excluded }
        guard let top = usable.map(\.quality).max() else { return nil }
        let best = usable.filter { $0.quality == top }
        if let systemDefault, best.contains(where: { $0.identifier == systemDefault }) { return systemDefault }
        return best.map(\.identifier).sorted().first
    }
}

/// 글자나 단어를 읽는다. 켜짐 여부는 부르는 쪽(`ProgressStore.soundOn`)에서 확인한다.
/// 번들 음성 파일이 있으면 `AVAudioPlayer`로, 없으면 기기 내장 일본어 음성으로 읽는다.
/// 다시 누르면 하던 소리를 끊고 처음부터 읽는다. 읽기를 시작한 화면이 사라지면 멈춘다.
/// 음성 파일은 앱 안에서 재생만 한다. 앱 밖으로 내보내는 기능(공유, 저장)은 두지 않는다(VOICEVOX를 쓰던 때 약관에서 온 규칙이고, Qwen 소리도 같게 지킨다).
final class Speaker: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    static let shared = Speaker()

    private let synthesizer = AVSpeechSynthesizer()
    private lazy var voice: AVSpeechSynthesisVoice? = Self.preferredVoice()
    private let index = VoiceIndex.bundled
    /// 지금 읽는 소리를 시작한 화면. 그 화면이 사라질 때만 멈춘다.
    private var owner: UUID?
    private var lastUtterance: AVSpeechUtterance?
    /// 지금 재생 중인 음성 파일.
    private var player: AVAudioPlayer?
    /// `prepare`로 미리 연 다음 소리의 파일. 같은 파일을 읽으면 새로 열지 않고 이것을 쓴다.
    private var preparedPlayer: (name: String, player: AVAudioPlayer)?
    private var sessionConfigured = false
    /// 내장 음성을 한 번이라도 썼는지. 쓴 적이 없으면 끊을 것도 없다(처음 건드리면 수십 ms가 걸려 보기를 누른 뒤 소리가 늦어진다).
    private var synthesizerUsed = false
    /// 예약한 재생과 세션 닫기를 무효로 만드는 번호. 새로 읽거나 멈출 때마다 올린다.
    private var generation = 0
    private static let log = Logger(subsystem: "com.carrotlab.kanatrip", category: "Speaker")

    override init() {
        super.init()
        synthesizer.delegate = self
        #if DEBUG
        SoundTrace.observeSession()
        #endif
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.stop()
        }
    }

    func speak(_ text: String, as kind: SpeechKind, owner: UUID? = nil) {
        #if DEBUG
        traceHalt(reason: "speak")
        #endif
        haltAll()
        self.owner = owner

        let plan = SpeechStyle.plan(for: text, as: kind, index: index, fileExists: VoiceIndex.bundledFileExists)
        #if DEBUG
        SoundTrace.begin(text: text, kind: kind, plan: plan, owner: owner)
        #endif
        switch plan {
        case .silent:
            // 끊은 내장 음성의 didCancel이 늦게 와도 세션은 여기서 닫는다.
            lastUtterance = nil
            self.owner = nil
            deactivateSession(force: true)
        case .file(let name, let repeats):
            guard let player = takePreparedPlayer(name) ?? VoiceIndex.url(of: name).flatMap({ try? AVAudioPlayer(contentsOf: $0) }) else {
                #if DEBUG
                SoundTrace.emit(.playerFailed)
                #endif
                speakSynthesized(SpeechStyle.spokenText(text, as: kind), kind: kind,
                                 repeats: SpeechStyle.repeats(for: kind))
                return
            }
            // 끊은 내장 음성의 didCancel이 파일 재생 중에 세션을 닫지 않게 한다.
            lastUtterance = nil
            #if DEBUG
            SoundTrace.emit(.playerCreated)
            #endif
            activateSession()
            // 앞 여백은 세션을 켠 때부터 센다. 디코드 준비(prepareToPlay)는 여백 안에서 끝난다.
            let deadline = DispatchTime.now() + SpeechStyle.leadIn
            #if DEBUG
            SoundTrace.emit(.sessionActive)
            #endif
            player.delegate = self
            player.numberOfLoops = max(0, repeats - 1)
            player.prepareToPlay()
            #if DEBUG
            SoundTrace.emit(.prepared)
            #endif
            self.player = player
            play(player, at: deadline)
        case .synthesized(let spoken, let repeats):
            speakSynthesized(spoken, kind: kind, repeats: repeats)
        }
    }

    /// 곧 읽을 글자·단어의 소리 파일을 미리 연다(문항이 나타날 때. 보기를 누르면 바로 정답 소리를 낸다).
    /// 소리를 내지 않고 오디오 세션도 켜지 않는다(켜면 다른 앱 소리가 줄어든다). 세션 종류만 처음 한 번 정해 둔다.
    /// 디코드 준비(prepareToPlay)는 세션을 켜는 일이 될 수 있어 여기서 하지 않고 `speak`의 앞 여백 안에서 한다.
    func prepare(_ text: String, as kind: SpeechKind) {
        configureSession()
        let plan = SpeechStyle.plan(for: text, as: kind, index: index, fileExists: VoiceIndex.bundledFileExists)
        guard case .file(let name, _) = plan, preparedPlayer?.name != name,
              let url = VoiceIndex.url(of: name), let player = try? AVAudioPlayer(contentsOf: url) else { return }
        preparedPlayer = (name, player)
    }

    private func takePreparedPlayer(_ name: String) -> AVAudioPlayer? {
        guard let prepared = preparedPlayer, prepared.name == name else { return nil }
        preparedPlayer = nil
        #if DEBUG
        SoundTrace.emit(.mark("preloaded"))
        #endif
        return prepared.player
    }

    /// `owner`가 주어지면 그 화면이 시작한 소리일 때만 멈춘다.
    func stop(owner: UUID? = nil) {
        if let owner, owner != self.owner { return }
        #if DEBUG
        traceHalt(reason: owner == nil ? "stop" : "stop(owner)")
        #endif
        self.owner = nil
        let wasPlayingFile = player != nil
        haltAll()
        if wasPlayingFile { deactivateSession(force: true) }
    }

    /// 하던 소리를 모두 끊는다. 끊긴 내장 음성은 `didCancel`에서 세션을 정리한다.
    private func haltAll() {
        generation += 1
        player?.stop()
        player = nil
        if synthesizerUsed { synthesizer.stopSpeaking(at: .immediate) }
    }

    // MARK: 음성 파일

    /// `delay`만큼 기다렸다가 재생한다. 오디오 경로가 열리는 동안 앞이 잘리지 않게 한다.
    private func play(_ player: AVAudioPlayer, at deadline: DispatchTime) {
        let token = generation
        // play(atTime:)은 출력 장치 시계에 기대므로 쓰지 않고, 기다렸다가 바로 재생한다.
        DispatchQueue.main.asyncAfter(deadline: deadline) { [weak self] in
            guard let self, token == self.generation, player === self.player else { return }
            if !player.play() {
                #if DEBUG
                SoundTrace.emit(.playFailed)
                #endif
                Self.log.error("음성 파일 재생을 시작하지 못함")
                self.player = nil
                self.deactivateSession()
            } else {
                // 어떤 번들 파일을 재생했는지 확인용(시뮬레이터 로그로 재생 여부를 본다)
                Self.log.info("음성 파일 재생: \(player.url?.lastPathComponent ?? "-", privacy: .public) \(player.duration, format: .fixed(precision: 2))초")
                #if DEBUG
                SoundTrace.emit(.playStarted(file: player.url?.lastPathComponent ?? "-", duration: player.duration))
                // 재생 위치가 실제로 나아가는지 본다(출력이 막혀 있으면 0에 머문다).
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak player] in
                    guard let player else { return }
                    SoundTrace.emit(player.isPlaying && player.currentTime > 0 ? .advancing(player.currentTime) : .notAdvancing)
                }
                #endif
            }
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === self.player else { return }  // 다시 눌러 바뀐 뒤 늦게 온 알림
        #if DEBUG
        SoundTrace.emit(.finished(success: flag))
        #endif
        self.player = nil
        owner = nil
        deactivateSession()
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        guard player === self.player else { return }
        #if DEBUG
        SoundTrace.emit(.decodeError)
        #endif
        self.player = nil
        owner = nil
        deactivateSession()
    }

    // MARK: 내장 음성

    private func speakSynthesized(_ spoken: String, kind: SpeechKind, repeats: Int) {
        synthesizerUsed = true
        activateSession()
        #if DEBUG
        SoundTrace.emit(.sessionActive)
        #endif
        for index in 0..<repeats {
            let utterance = AVSpeechUtterance(string: spoken)
            utterance.voice = voice
            utterance.rate = kind == .kana ? SpeechStyle.kanaRate : SpeechStyle.wordRate
            if index == 0 { utterance.preUtteranceDelay = SpeechStyle.leadIn }
            if index < repeats - 1 { utterance.postUtteranceDelay = SpeechStyle.kanaGap }
            lastUtterance = utterance
            synthesizer.speak(utterance)
        }
    }

    private func finished(_ utterance: AVSpeechUtterance) {
        guard utterance === lastUtterance, !synthesizer.isSpeaking else { return }
        lastUtterance = nil
        owner = nil
        deactivateSession()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        #if DEBUG
        if utterance === lastUtterance { SoundTrace.emit(.finished(success: true)) }
        #endif
        finished(utterance)
    }

    #if DEBUG
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        // preUtteranceDelay(leadIn)가 끝나고 실제로 말하기 시작한 때.
        if utterance === lastUtterance { SoundTrace.emit(.synthStarted) }
    }

    /// 하던 소리가 있으면 무엇이 끊는지 남긴다(재생 중 / 재생 대기 중 / 내장 음성).
    private func traceHalt(reason: String) {
        if let player {
            SoundTrace.emit(.halted(by: reason, wasPlaying: player.isPlaying, at: player.currentTime))
        } else if synthesizerUsed, synthesizer.isSpeaking {
            SoundTrace.emit(.halted(by: reason, wasPlaying: true, at: 0))
        }
    }
    #endif

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finished(utterance)
    }

    // MARK: 오디오 세션

    /// 발음은 사용자가 소리를 켜고 직접 눌러야 나므로 무음 스위치와 상관없이 들리게 한다(.playback).
    /// 다른 앱의 음악은 읽는 동안만 줄인다.
    private func activateSession() {
        configureSession()
        do { try AVAudioSession.sharedInstance().setActive(true) } catch {
            Self.log.error("오디오 세션 켜기 실패: \(error.localizedDescription)")
        }
    }

    private var isSynthesizing: Bool { synthesizerUsed && synthesizer.isSpeaking }

    /// 세션 종류를 처음 한 번 정한다. 켜지는 않으므로 다른 앱 소리에 영향이 없다.
    private func configureSession() {
        guard !sessionConfigured else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
            sessionConfigured = true
        } catch {
            Self.log.error("오디오 세션 설정 실패: \(error.localizedDescription)")
        }
    }

    /// 읽는 것이 없을 때 세션을 닫아 줄였던 다른 앱 소리를 되돌린다.
    /// `force`는 방금 모두 끊은 직후에 쓴다(끊은 내장 음성이 아직 말하는 중으로 보일 수 있다).
    private func deactivateSession(force: Bool = false) {
        guard force || (player == nil && !isSynthesizing) else { return }
        if force {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            return
        }
        // 바로 닫지 않는다. 이어서 누를 때마다 출력을 다시 열면 짧은 소리의 앞이 잘린다.
        let token = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + SpeechStyle.sessionLinger) { [weak self] in
            guard let self, token == self.generation, self.player == nil, !self.isSynthesizing else { return }
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    // MARK: 음성 고르기

    private static func preferredVoice() -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "ja-JP" }
        let candidates = voices.map { voice in
            SpeechStyle.VoiceCandidate(
                identifier: voice.identifier,
                quality: voice.quality.rawValue,
                excluded: voice.voiceTraits.contains(.isNoveltyVoice)
                    || voice.voiceTraits.contains(.isPersonalVoice)
                    || voice.identifier.contains("eloquence"))
        }
        let fallback = AVSpeechSynthesisVoice(language: "ja-JP")
        guard let id = SpeechStyle.pickVoice(candidates, systemDefault: fallback?.identifier) else { return fallback }
        return AVSpeechSynthesisVoice(identifier: id) ?? fallback
    }
}
