import SwiftUI

/// 채점 챕터 하나(복습, 글자 퀴즈, 단어 읽기, 안 보고 쓰기)의 문항을 차례로 낸다 (scene-flow.md 2.4, 8, 9, 11.2).
/// 틀린 문항은 챕터 끝에 다시 내고 모두 맞혀야 끝난다. 답한 결과는 바로 저장하지만 화면은 "다음"을 누를 때까지 그대로 둔다.
/// 코스(`CourseView`)와 연습(`PracticeSessionView`)이 같이 쓴다.
struct ChapterQuizView: View {
    let kind: ChapterKind
    let chapterName: String
    let chapterIndex: Int
    let chapterCount: Int
    /// 지금 챕터의 문항과 진행. 부모가 저장된 값을 그때마다 넘긴다.
    let part: QuizProgress.Part
    /// 코스의 마지막 챕터면 마지막 문항의 주 버튼이 "완료" (4.3).
    let isLastChapter: Bool
    /// 단어 블록의 발음 표기 기준.
    let wordReadable: Set<String>
    /// 단어 읽기 답하기 전의 기리 안내 (giri-lines.md 4.2). nil이면 질문.
    var wordIntro: ((TripWord, _ isChapterStart: Bool) -> String?)? = nil
    /// 단어 읽기 맞힌 뒤의 기리 설명.
    var wordExplanation: ((TripWord) -> String)? = nil
    let onAnswer: (_ item: QuizItem, _ correct: Bool, _ wrongKana: String?) -> Void
    let onGuideUsed: (String) -> Void
    /// 안 보고 쓰기의 힌트 보기 (docs/content/write-hint.md). 코스는 `CourseRun`이 값을 정하고, 연습은 무료.
    var writeHints: WriteHintAccess = .free
    let onDropListening: () -> Void
    let onClose: () -> Void
    let onFinished: () -> Void

    @State private var shown: (item: QuizItem, isRetry: Bool, isFirst: Bool)?
    @State private var itemSerial = 0
    /// "지금 들을 수 없어요"를 누른 뒤 판정 줄에 한 번 보이는 안내 (rule-cards.md 3.5). 다음 답에서 지운다.
    @State private var soundlessNotice = false
    /// "지금 들을 수 없어요"를 누른 뒤에는 이 챕터에서 답 소리도 내지 않는다.
    @State private var cannotListen = false
    @Environment(ProgressStore.self) private var answerSoundStore
    @Environment(\.accessibilityVoiceOverEnabled) private var answerVoiceOver

    var body: some View {
        Group {
            if let shown {
                content(shown.item, isRetry: shown.isRetry, isFirst: shown.isFirst)
                    .id(itemSerial)
            } else {
                Color.clear.skinBackground(SkinPolicy.learningLevel)
            }
        }
        .fadeOnChange(of: itemSerial)
        .onAppear {
            if shown == nil { loadNext() }
        }
    }

    private func status(isRetry: Bool) -> ChapterStatus {
        ChapterStatus(name: chapterName, index: chapterIndex, count: chapterCount,
                      done: part.done.count, total: part.items.count, isRetry: isRetry)
    }

    @ViewBuilder
    private func content(_ item: QuizItem, isRetry: Bool, isFirst: Bool) -> some View {
        let status = status(isRetry: isRetry)
        let nextTitle = part.isFinished ? (isLastChapter ? L.done : L.next) : L.next
        let library = ContentLibrary.shared
        let position = part.items.firstIndex { $0.id == item.id } ?? 0
        let isListenStart = item.kind.isListening && position > 0 && !part.items[position - 1].kind.isListening
        let giriQuestion = GiriSpeech.question(kind: item.kind, chapterStart: isFirst ? kind : nil, isRetry: isRetry,
                                               isListenStart: isListenStart)
        let notice = soundlessNotice ? L.soundlessQuiz : nil
        switch item.kind {
        case .readingChoice:
            if let char = item.kana {
                ChoiceQuestionView(
                    giriQuestion: giriQuestion, item: item, status: status,
                    nextTitle: nextTitle, singleColumn: false, onClose: onClose,
                    wrongLine: { picked in GiriSpeech.wrongAnswer(item: item, picked: picked, word: nil, lookup: library) },
                    onAnswered: { picked in answer(item, picked: picked) }, onNext: loadNext, idleNotice: notice
                ) { answered in
                    GlyphProblem(char: char, kana: library.strokeKana(char), answered: answered)
                }
            }
        case .romajiChoice:
            if let char = item.kana {
                ChoiceQuestionView(
                    giriQuestion: giriQuestion, item: item, status: status,
                    nextTitle: nextTitle, singleColumn: false, onClose: onClose,
                    wrongLine: { picked in GiriSpeech.wrongAnswer(item: item, picked: picked, word: nil, lookup: library) },
                    onAnswered: { picked in answer(item, picked: picked) }, onNext: loadNext, idleNotice: notice,
                    kanaOptions: true
                ) { answered in
                    RomajiProblem(char: char, romaji: library.romaji(of: char) ?? char, answered: answered)
                }
            }
        case .wordReading:
            if let text = item.word, let word = library.word(text: text) {
                WordQuestionView(
                    word: word, item: item, status: status, nextTitle: nextTitle, learned: wordReadable,
                    giriQuestion: wordIntro?(word, isFirst) ?? giriQuestion,
                    explanation: wordExplanation?(word) ?? word.giri ?? "",
                    onClose: onClose,
                    wrongLine: { picked in GiriSpeech.wrongAnswer(item: item, picked: picked, word: word, lookup: library) },
                    onAnswered: { picked in answer(item, picked: picked) }, onNext: loadNext
                )
            }
        case .listenKana, .listenWord:
            let word = item.word.flatMap(library.word(text:))
            let isWord = item.kind == .listenWord
            ListenQuestionView(
                giriQuestion: giriQuestion, item: item, status: status, nextTitle: nextTitle,
                sound: item.sound(as: isWord ? .word : .kana),
                answerReading: isWord ? (word?.spelledReading ?? "") : (item.kana.flatMap(library.romaji(of:)) ?? ""),
                onClose: onClose,
                wrongLine: { picked in GiriSpeech.wrongAnswer(item: item, picked: picked, word: word, lookup: library) },
                onAnswered: { picked in answer(item, picked: picked) }, onNext: loadNext,
                onCannotListen: {
                    // 이 문항과 남은 듣기 문항을 소리 없는 꼴로 바꾸고, 지금 문항을 바뀐 꼴로 다시 그린다.
                    onDropListening()
                    soundlessNotice = true
                    cannotListen = true
                    AccessibilityNotification.Announcement(L.soundlessQuiz).post()
                    reload()
                }
            )
        case .recallWrite:
            if let char = item.kana, let kana = library.strokeKana(char) {
                RecallWriteView(
                    kana: kana, giriQuestion: giriQuestion, status: status, nextTitle: nextTitle,
                    hint: library.recallHint(kana.char), hintOffer: writeHints.offer(kana.char),
                    onOpenHint: { writeHints.open(kana.char) },
                    onClose: onClose,
                    onGuideUsed: { onGuideUsed(kana.char) },
                    // 가이드를 본 글자는 챕터 끝에 다시 낸다. 가이드 없이 끝냈으면 도중의 획 실수는 맞힌 것으로 본다 (3.6).
                    onCompleted: { usedGuide in onAnswer(item, !usedGuide, usedGuide ? kana.char : nil) },
                    onNext: loadNext
                )
            }
        }
    }

    private func answer(_ item: QuizItem, picked: String) {
        soundlessNotice = false
        let correct = picked == item.answer
        playAnswerSound(item)
        onAnswer(item, correct, correct ? nil : item.wrongKana(picked: picked))
        #if DEBUG
        SoundTrace.emit(.mark("onAnswer done"))
        DispatchQueue.main.async { SoundTrace.emit(.mark("main runloop free")) }
        #endif
    }

    /// 보기를 누르면 그 문항의 정답(글자 또는 단어) 소리를 한 번 들려준다(2026-12-03 사용자 요청).
    /// 맞혔든 틀렸든 정답 소리다. 발음 소리가 꺼져 있거나, 녹음이 없는 단어이거나, VoiceOver가 판정을 읽는 중이면 내지 않는다.
    private func playAnswerSound(_ item: QuizItem) {
        #if DEBUG
        SoundTrace.answerTap(item: "\(item.kind) \(item.word ?? item.kana ?? "-")")
        if !answerSoundStore.soundOn || cannotListen || answerVoiceOver {
            SoundTrace.skipped(!answerSoundStore.soundOn ? "soundOff" : cannotListen ? "cannotListen" : "voiceOver")
        } else if case .word(let voice)? = item.answerSound?.voice, !voice.isAvailable {
            SoundTrace.skipped("noWordFile")
        }
        #endif
        guard answerSoundStore.soundOn, !cannotListen, !answerVoiceOver, let sound = item.answerSound else { return }
        if case .word(let voice) = sound.voice, !voice.isAvailable { return }
        Speaker.shared.speak(sound)
    }

    /// 다음 문항. 챕터를 다 맞혔으면 끝낸다.
    private func loadNext() {
        guard let item = part.currentItem else {
            shown = nil
            onFinished()
            return
        }
        itemSerial += 1
        let isFirst = part.done.isEmpty && part.missed.isEmpty && part.items.first?.id == item.id
        shown = (item, part.isRetrying, isFirst)
        prepareAnswerSound(item)
    }

    /// 보기를 누르자마자 정답 소리를 낼 수 있게 소리 파일을 미리 연다. 소리는 내지 않는다.
    private func prepareAnswerSound(_ item: QuizItem) {
        guard item.kind != .recallWrite, answerSoundStore.soundOn, !cannotListen, !answerVoiceOver else { return }
        if let sound = item.answerSound { Speaker.shared.prepare(sound) }
    }

    /// 지금 문항을 소리 없는 꼴로 바꿔 다시 그린다(저장 값도 같은 꼴로 바뀌었다).
    private func reload() {
        guard let current = shown else { return }
        itemSerial += 1
        shown = (current.item.withoutSound(), current.isRetry, current.isFirst)
    }
}

/// WQ 단어 보고 읽기 고르기 (scene-flow.md 9). 맞히면 판정 줄과 선택지 자리가 정답 줄과 단어 그림으로 바뀌고, 뜻과 기리 설명이 나온다.
struct WordQuestionView: View {
    let word: TripWord
    let item: QuizItem
    let status: ChapterStatus
    let nextTitle: String
    let learned: Set<String>
    let giriQuestion: String
    let explanation: String
    let onClose: () -> Void
    let wrongLine: (String) -> String?
    let onAnswered: (String) -> Void
    let onNext: () -> Void

    @Environment(ProgressStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picked: String?
    @State private var options: [String] = []
    @State private var correctTick = 0
    @State private var wrongTick = 0

    private var answered: Bool { picked != nil }
    private var isCorrect: Bool { picked == item.answer }

    /// 보기 가운데 하나라도 2열 칸에 안 들어가면 그 문항만 한 줄 목록 (9번 4).
    private var singleColumn: Bool {
        typeSize.isAccessibilitySize || ([item.answer] + item.wrongs.map(\.romaji)).contains { $0.count > 10 }
    }

    var body: some View {
        SessionScaffold(status: status, onClose: onClose) {
            VStack(spacing: 0) {
                // 기리 줄 높이 100 고정(reservedLines 4). 이 화면에서 기리는 숨쉬지 않는다 (9번 1).
                GiriSpeechRow(
                    pose: !answered ? .think : isCorrect ? .point : .sorry,
                    text: !answered ? giriQuestion : isCorrect ? explanation : (wrongLine(picked ?? "") ?? giriQuestion),
                    size: 96, maxLines: 4, reservedLines: typeSize >= .xLarge ? nil : 4,
                    expandsAtLargeType: true, breathes: false, focusOnAppear: true
                )
                .padding(.top, 8)

                WordBlock(word: word, learned: learned, soundOn: store.soundOn)
                    .padding(.top, 8)
                    .speaks(.word(word), enabled: isCorrect && store.soundOn && word.voice.isAvailable)
                Text(word.meaning)
                    .font(.body)
                    .foregroundStyle(Color.inkSecondary)
                    .frame(height: 26)
                    .padding(.top, 8)
                    .opacity(isCorrect ? 1 : 0)
                    .accessibilityHidden(!isCorrect)

                if isCorrect {
                    afterCorrect
                        .transition(.opacity)
                } else {
                    Spacer(minLength: 8)
                    verdict.padding(.bottom, 12)
                    choices
                        .transition(.opacity)
                }
            }
        } bottom: {
            PrimaryButton(title: nextTitle, enabled: answered, action: onNext)
        }
        .sensoryFeedback(.success, trigger: correctTick)
        .sensoryFeedback(.error, trigger: wrongTick)
        .onAppear {
            if options.isEmpty { options = ([item.answer] + item.wrongs.map(\.romaji)).shuffled() }
        }
        #if DEBUG
        .debugAutoAnswer(answer: item.answer, options: { options }, pick: pick, next: onNext)
        #endif
    }

    /// 맞힌 뒤의 자리: 정답 줄(44) + 그 아래 남는 높이 가운데에 단어 그림 (9번 5).
    private var afterCorrect: some View {
        let sound = store.soundOn && word.voice.isAvailable
        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.correct)
                Text(L.wordCorrect(word.spelledReading)).font(.title2.bold())
                if sound { SpeakerBadge() }
            }
            .frame(minHeight: 44)
            .speaks(.word(word), enabled: sound)
            .padding(.top, 8)
            GeometryReader { proxy in
                WordArtView(art: word.art, revealed: true, side: WordArtView.side(forArea: proxy.size.height))
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var verdict: some View {
        if let picked, picked != item.answer {
            VerdictLine(kind: .bad, text: L.choiceAnswer(item.answer))
        } else {
            Color.clear.frame(height: VerdictLine.height)
        }
    }

    private var choices: some View {
        let columns = singleColumn ? 1 : 2
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
            ForEach(options, id: \.self) { option in
                choice(option)
            }
        }
        .padding(.horizontal, 16)
    }

    private func choice(_ option: String) -> some View {
        let isAnswer = option == item.answer
        let isPicked = option == picked
        let mark: (icon: String, color: Color)? = !answered ? nil
            : isAnswer ? ("checkmark.circle.fill", .correct)
            : isPicked ? ("xmark.circle.fill", .wrong)
            : nil
        return Button {
            pick(option)
        } label: {
            Text(option)
                .font(.title2.bold())
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: singleColumn ? 52 : 72)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                .cardOutline(cornerRadius: 16, color: mark?.color ?? .outline,
                             lineWidth: mark == nil ? AppStyle.outlineWidth : AppStyle.verdictOutlineWidth)
                .overlay(alignment: singleColumn ? .trailing : .topTrailing) {
                    if let mark {
                        Image(systemName: mark.icon)
                            .font(.system(size: 20))
                            .foregroundStyle(mark.color)
                            .padding(singleColumn ? 16 : 8)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .opacity(answered && mark == nil ? AppStyle.dimmedOpacity : 1)
        .allowsHitTesting(!answered)
        .accessibilityLabel(!answered ? option : isAnswer ? "\(option), \(L.correctAnswer)" : isPicked ? "\(option), \(L.myWrongAnswer)" : option)
    }

    private func pick(_ option: String) {
        guard picked == nil else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { picked = option }
        let correct = option == item.answer
        if correct { correctTick += 1 } else { wrongTick += 1 }
        let announcement = correct
            ? L.wordCorrectLabel(reading: word.reading, meaning: word.meaning, line: explanation)
            : [L.choiceAnswer(item.answer), wrongLine(option)].compactMap { $0 }.joined(separator: ". ")
        AccessibilityNotification.Announcement(announcement).post()
        onAnswered(option)
    }
}
