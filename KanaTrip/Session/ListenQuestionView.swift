import AVFoundation
import SwiftUI

/// QL 듣기 문제 (rule-cards.md 3번, quiz-rules.md 13번). 소리를 듣고 글자(QL1) 또는 단어(QL2)를 고른다.
/// 보기는 가나이고, 답한 뒤 보기 아래에 읽기 로마자를 보인다. 진행과 기록은 QA·QD와 같다.
struct ListenQuestionView: View {
    let giriQuestion: String
    let item: QuizItem
    let status: ChapterStatus
    let nextTitle: String
    /// 재생할 글자나 단어.
    let sound: String
    let soundKind: SpeechKind
    /// 정답 보기의 읽기 로마자.
    let answerReading: String
    let onClose: () -> Void
    let wrongLine: (String) -> String?
    let onAnswered: (String) -> Void
    let onNext: () -> Void
    /// "지금 들을 수 없어요": 남은 듣기 문항을 소리 없는 꼴로 바꾼다.
    let onCannotListen: () -> Void

    /// 문항이 나타나고 자동 재생까지 기다리는 시간 (3.4).
    static let autoPlayDelay: Duration = .milliseconds(400)
    /// 재생 원 지름과 아이콘 크기 (3.2). 한 줄 목록일 때는 작게 (3.3).
    static let circle: (regular: CGFloat, compact: CGFloat) = (96, 64)

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var picked: String?
    @State private var options: [String] = []
    @State private var playedOnce = false
    @State private var isPlaying = false
    @State private var playSerial = 0
    @State private var owner = UUID()
    @State private var volume = VolumeWatcher()
    @State private var correctTick = 0
    @State private var wrongTick = 0

    private var answered: Bool { picked != nil }
    private var isWord: Bool { item.kind == .listenWord }
    /// 단어 보기 하나라도 2열 칸(28pt × 4자리)에 안 들어가면 한 줄 목록 (3.3).
    private var singleColumn: Bool { isWord && ([item.answer] + item.wrongs.map(\.romaji)).contains { $0.count > 4 } }
    /// 첫 재생이 시작된 뒤부터 고를 수 있다. VoiceOver가 켜져 있으면 처음부터 (3.4).
    private var choicesEnabled: Bool { playedOnce || voiceOver }

    private var giriPose: GiriPose {
        guard let picked else { return .think }
        return picked == item.answer ? .happy : .sorry
    }

    private var giriText: String? {
        guard let picked else { return giriQuestion }
        return picked == item.answer ? nil : (wrongLine(picked) ?? giriQuestion)
    }

    var body: some View {
        SessionScaffold(status: status, onClose: onClose) {
            VStack(spacing: 0) {
                let lines = typeSize >= .xxLarge ? 4 : 3
                GiriSpeechRow(pose: giriPose, text: giriText, size: 96, maxLines: lines, reservedLines: lines,
                              breathes: false, focusOnAppear: !voiceOver)
                    .padding(.top, 8)
                Spacer(minLength: 8)
                playCircle
                // "지금 들을 수 없어요"는 재생 원 바로 아래 (scene-flow.md 8.2).
                cannotListenButton
                Spacer(minLength: 8)
                verdict
                    .padding(.bottom, 12)
                let columns = typeSize.isAccessibilitySize || singleColumn ? 1 : 2
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
                    ForEach(Array(options.enumerated()), id: \.element) { index, option in
                        choice(option, number: index + 1)
                    }
                }
                .padding(.horizontal, 16)
            }
        } bottom: {
            SecondaryButton(title: L.listenReplay, action: play)
                .accessibilityLabel(L.listenReplay)
            PrimaryButton(title: nextTitle, enabled: answered, action: onNext)
        }
        .sensoryFeedback(.success, trigger: correctTick)
        .sensoryFeedback(.error, trigger: wrongTick)
        .onAppear {
            if options.isEmpty { options = ([item.answer] + item.wrongs.map(\.romaji)).shuffled() }
        }
        .task {
            // 0.4초 뒤 한 번 자동 재생. VoiceOver가 켜져 있거나 음량이 0이면 미룬다 (3.4, 3.5).
            try? await Task.sleep(for: Self.autoPlayDelay)
            if !voiceOver, !volume.isZero { play() }
        }
        .onChange(of: volume.isZero) { _, zero in
            if zero {
                AccessibilityNotification.Announcement(L.volumeZero).post()
            } else if !playedOnce, !voiceOver {
                play()
            }
        }
        .onDisappear { Speaker.shared.stop(owner: owner) }
        #if DEBUG
        .debugAutoAnswer(answer: item.answer, options: { options }, pick: pick, next: onNext)
        #endif
    }

    private var cannotListenButton: some View {
        Button(action: onCannotListen) {
            Text(L.cannotListen)
                .font(.footnote.bold())
                .foregroundStyle(SkinColor.accentText)
                .padding(.horizontal, 8)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.cannotListenLabel)
    }

    /// 재생 원: 누르면 처음부터 다시 재생. 재생 중에는 아이콘이 물결친다(동작 줄이기면 모양만 바뀜).
    private var playCircle: some View {
        let side = singleColumn ? Self.circle.compact : Self.circle.regular
        let icon = reduceMotion && isPlaying ? "speaker.wave.3.fill" : "speaker.wave.2.fill"
        return Button(action: play) {
            Image(systemName: icon)
                .font(.system(size: singleColumn ? 24 : 36))
                .foregroundStyle(SkinColor.accentText)
                .symbolEffect(.variableColor.iterative, isActive: isPlaying && !reduceMotion)
                .frame(width: side, height: side)
                .background(Circle().fill(SkinColor.accentText).opacity(0.12))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.listenPlay)
    }

    @ViewBuilder
    private var verdict: some View {
        if let picked {
            if picked == item.answer {
                VerdictLine(kind: .good, text: L.choiceCorrect)
            } else {
                VerdictLine(kind: .bad, text: L.choiceAnswer(item.answer))
            }
        } else if volume.isZero {
            VerdictLine(kind: .soundOff, text: L.volumeZero)
        } else {
            Color.clear.frame(height: VerdictLine.height)
        }
    }

    private func reading(of option: String) -> String {
        option == item.answer ? answerReading : (item.wrongs.first { $0.romaji == option }?.reading ?? "")
    }

    private func choice(_ option: String, number: Int) -> some View {
        let isAnswer = option == item.answer
        let isPicked = option == picked
        let mark: (icon: String, color: Color)? = !answered ? nil
            : isAnswer ? ("checkmark.circle.fill", .correct)
            : isPicked ? ("xmark.circle.fill", .wrong)
            : nil
        let height: CGFloat = singleColumn ? 52 : (isWord ? 88 : 88)
        let label = Group {
            if singleColumn {
                HStack(spacing: 12) {
                    KanaText(text: option, size: 28, weight: .bold).foregroundStyle(Color.ink)
                    Text(reading(of: option)).font(.footnote).foregroundStyle(Color.inkSecondary).opacity(answered ? 1 : 0)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 16)
            } else {
                VStack(spacing: 2) {
                    KanaText(text: option, size: isWord ? 28 : 44, weight: .bold)
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(reading(of: option)).font(.footnote).foregroundStyle(Color.inkSecondary).opacity(answered ? 1 : 0)
                }
                .padding(.horizontal, 8)
            }
        }
        return Button {
            pick(option)
        } label: {
            label
                .frame(maxWidth: .infinity, minHeight: height)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                .cardOutline(
                    cornerRadius: 16,
                    color: mark?.color ?? .outline,
                    lineWidth: mark == nil ? AppStyle.outlineWidth : AppStyle.verdictOutlineWidth
                )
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
        // 첫 재생 전에는 누를 수 없지만 모양은 그대로 둔다 (3.4).
        .disabled(!choicesEnabled)
        .opacity(answered && mark == nil ? AppStyle.dimmedOpacity : 1)
        .animation(.easeInOut(duration: 0.15), value: picked)
        .allowsHitTesting(!answered)
        .accessibilityLabel(
            Text("\(L.choiceNumber(number)), ") + Text(KanaText.japanese(option))
                + Text(!answered ? "" : isAnswer ? ", \(L.correctAnswer)" : isPicked ? ", \(L.myWrongAnswer)" : "")
        )
    }

    private func play() {
        playedOnce = true
        Speaker.shared.speak(sound, as: soundKind, owner: owner)
        // Speaker는 끝난 때를 알리지 않으므로 대략의 길이 동안만 재생 중으로 본다(앞 여백 0.3초 포함).
        playSerial += 1
        let serial = playSerial
        isPlaying = true
        let length: Duration = soundKind == .word ? .milliseconds(1800) : .milliseconds(1100)
        Task {
            try? await Task.sleep(for: length)
            if serial == playSerial { isPlaying = false }
        }
    }

    private func pick(_ option: String) {
        guard picked == nil, choicesEnabled else { return }
        picked = option
        let correct = option == item.answer
        if correct { correctTick += 1 } else { wrongTick += 1 }
        let announcement = correct ? L.choiceCorrect
            : [L.choiceAnswer(item.answer), wrongLine(option)].compactMap { $0 }.joined(separator: ". ")
        AccessibilityNotification.Announcement(announcement).post()
        onAnswered(option)
    }
}

/// 기기 음량이 0인지 본다 (`AVAudioSession.outputVolume`, rule-cards.md 3.5).
@Observable
final class VolumeWatcher {
    private(set) var isZero: Bool
    @ObservationIgnored private var observation: NSKeyValueObservation?

    init() {
        let session = AVAudioSession.sharedInstance()
        isZero = session.outputVolume <= 0
        observation = session.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let value = change.newValue else { return }
            DispatchQueue.main.async { self?.isZero = value <= 0 }
        }
    }
}
