import Foundation

// 단어와 글자의 소리 (docs/dev/structure.md). 소리 목록(`voice_index.json`, `VoiceIndex`)과 번들 파일을 보고
// 녹음 파일 / 기기 내장 음성 / 소리 없음 가운데 무엇인지 한 곳에서 정한다.
// 화면(소리 버튼을 둘지), 듣기 문항(`ListenOptions`), `Speaker`(무엇을 재생할지)가 모두 이 판정을 쓴다.
// 파일 위치 규칙(확장자 m4a, `Voice` 폴더)은 `VoiceIndex.url(of:)` 한 곳이다.

/// 단어 하나의 소리.
enum WordVoice: Equatable {
    /// 녹음 파일이 번들에 있다. `file`은 확장자를 뺀 파일 이름.
    case recorded(file: String)
    /// 기기 내장 음성으로 읽는다. 소리 목록을 읽지 못했거나, 목록에 있는 파일이 번들에 없을 때다.
    case synthesized
    /// 녹음을 만들지 않은 단어(소리 목록에 없음, `missingWords`). 소리 버튼을 두지 않는다.
    case none

    /// 화면이 단어 소리 버튼을 둘지. 소리 목록을 읽지 못하면 예전처럼 둔다(내장 음성).
    var isAvailable: Bool { self != .none }

    /// 녹음 파일로 읽는지. 듣기 문항은 녹음이 있는 단어만 낸다 (quiz-rules.md 13.6).
    var hasRecording: Bool {
        if case .recorded = self { return true }
        return false
    }

    /// `index`가 nil이면 소리 목록을 읽지 못한 것이다. `fileExists`는 번들에 그 이름의 파일이 있는지 본다.
    static func resolve(_ text: String, index: VoiceIndex?, fileExists: (String) -> Bool) -> WordVoice {
        guard let index else { return .synthesized }
        guard let file = index.fileName(for: text, as: .word) else { return .none }
        return fileExists(file) ? .recorded(file: file) : .synthesized
    }

    /// 앱 번들의 소리 목록으로 판정한다.
    static func bundled(_ text: String) -> WordVoice {
        resolve(text, index: VoiceIndex.bundled, fileExists: VoiceIndex.bundledFileExists)
    }
}

/// 글자(칸) 하나의 소리. 가타카나는 같은 소리의 히라가나 파일을 같이 쓴다(`VoiceIndex.fileName`).
enum KanaVoice: Equatable {
    /// 소리가 없는 글자(っ·ッ, ー). 눌러도 읽지 않는다.
    case silent
    /// 녹음 파일이 번들에 있다. `file`은 확장자를 뺀 파일 이름.
    case recorded(file: String)
    /// 기기 내장 음성으로 읽는다. `spoken`은 내장 음성에 넘길 표기(へ → ヘ, `SpeechStyle.spokenText`).
    case synthesized(spoken: String)

    var isSilent: Bool { self == .silent }

    /// 녹음 파일로 읽는지. 듣기 문항은 녹음이 있는 글자만 낸다 (quiz-rules.md 13.7).
    var hasRecording: Bool {
        if case .recorded = self { return true }
        return false
    }

    static func resolve(_ text: String, index: VoiceIndex?, fileExists: (String) -> Bool) -> KanaVoice {
        if let index {
            if index.isSilent(text, as: .kana) { return .silent }
            if let file = index.fileName(for: text, as: .kana), fileExists(file) { return .recorded(file: file) }
        }
        return .synthesized(spoken: SpeechStyle.spokenText(text, as: .kana))
    }

    static func bundled(_ text: String) -> KanaVoice {
        resolve(text, index: VoiceIndex.bundled, fileExists: VoiceIndex.bundledFileExists)
    }
}

extension TripWord {
    /// 이 단어의 소리.
    var voice: WordVoice { .bundled(text) }
}

extension Kana {
    /// 이 글자의 소리.
    var voice: KanaVoice { .bundled(char) }
}
