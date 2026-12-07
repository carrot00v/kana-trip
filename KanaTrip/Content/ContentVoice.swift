import Foundation

// 단어와 글자의 소리 (docs/dev/structure.md). 소리 목록(`voice_index.json`, `VoiceIndex`)과 번들 파일을 보고
// 녹음 파일 / 기기 내장 음성 / 소리 없음 가운데 무엇인지 한 곳에서 정한다.
// 화면(소리 버튼을 둘지), 듣기 문항(`ListenOptions`), `Speaker`(무엇을 재생할지)가 모두 이 판정을 쓴다.
// `Speaker`는 판정이 끝난 값(`SpeakTarget`)을 받는다.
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

/// `Speaker`가 읽을 것 하나: 표기와 그 소리(`KanaVoice`/`WordVoice`).
/// 표기는 녹음 파일을 열지 못했을 때와 녹음이 없는 단어를 내장 음성으로 읽을 때 쓰고, 소리 추적 로그에도 남긴다.
struct SpeakTarget: Equatable {
    enum Voice: Equatable {
        case kana(KanaVoice)
        case word(WordVoice)
    }

    let text: String
    let voice: Voice

    /// 글자 하나인지 단어인지. 읽는 속도와 듣기 문항의 재생 길이가 다르다.
    var kind: SpeechKind {
        switch voice {
        case .kana: .kana
        case .word: .word
        }
    }

    /// 글자 객체가 있는 곳(새 글자, 닮은 글자, 따라 쓰기 등).
    static func kana(_ kana: Kana) -> SpeakTarget {
        SpeakTarget(text: kana.char, voice: .kana(kana.voice))
    }

    /// 단어 객체가 있는 곳(단어 읽기, 규칙 카드의 예 단어).
    static func word(_ word: TripWord) -> SpeakTarget {
        SpeakTarget(text: word.text, voice: .word(word.voice))
    }

    /// 표기만 있는 곳에서 소리 타입으로 바꾸는 한 곳. 퀴즈 문항(`QuizItem`은 저장 형식이라 표기만 든다),
    /// 규칙 카드의 칸, 단어 블록의 칸, 말하기 연습 단어가 쓴다. 판정은 `KanaVoice`/`WordVoice.resolve` 그대로다.
    static func resolve(_ text: String, as kind: SpeechKind, index: VoiceIndex?,
                        fileExists: (String) -> Bool) -> SpeakTarget {
        switch kind {
        case .kana: SpeakTarget(text: text, voice: .kana(KanaVoice.resolve(text, index: index, fileExists: fileExists)))
        case .word: SpeakTarget(text: text, voice: .word(WordVoice.resolve(text, index: index, fileExists: fileExists)))
        }
    }

    /// 앱 번들의 소리 목록으로 판정한다.
    static func bundled(_ text: String, as kind: SpeechKind) -> SpeakTarget {
        resolve(text, as: kind, index: VoiceIndex.bundled, fileExists: VoiceIndex.bundledFileExists)
    }
}
