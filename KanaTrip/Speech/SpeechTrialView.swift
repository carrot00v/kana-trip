// 말하기 시험은 시험용 메뉴의 한 항목이라 같은 플래그 뒤에 둔다(App/TestBuild.swift). 프로덕션 바이너리에는 들어가지 않는다.
#if DEBUG || TESTFLIGHT_MENU
import SwiftUI
import UIKit

/// 말하기 시험 화면(개발용 스파이크). iPhone 내장 일본어 인식기가 우리 단어를 그 단어로 알아듣는지 잰다.
/// 학습 흐름과 이어지지 않는다. 들어가는 길: 홈 ⋯ 메뉴 → 시험용 메뉴 → 말하기 시험(TestFlight 빌드에도 있음), 실행 인자 `-debugSpeech`.
struct SpeechTrialView: View {
    var onClose: (() -> Void)?

    @State private var recognizer = SpeechTrialRecognizer()
    @State private var words = SpeechTrialWords.load()
    @State private var index = 0
    @State private var attempts: [SpeechTrialAttempt] = []
    /// contextualStrings에 목표 단어를 넣는다(기본 끔).
    @State private var useContext = false
    /// 기기 내 인식을 지원하지 않을 때 서버 인식으로 넘어갈지(기본 끔).
    @State private var allowServer = false
    @State private var showsSummary = false
    @Environment(\.openURL) private var openURL

    private var word: SpeechTrialWord? { words.indices.contains(index) ? words[index] : nil }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            if case .denied(let which) = recognizer.permission {
                deniedView(which)
            } else if let word {
                ScrollView { content(word).padding(16) }
            } else {
                Spacer()
                Text("시험할 단어를 콘텐츠에서 찾지 못했어요").foregroundStyle(Color.inkSecondary)
                Spacer()
            }
        }
        .background(Color.appBackground)
        .sheet(isPresented: $showsSummary) {
            SpeechTrialSummary(attempts: attempts, words: words, device: deviceLine)
        }
        .onDisappear { recognizer.cancel() }
    }

    private var topBar: some View {
        HStack {
            if let onClose {
                Button(L.close) { recognizer.cancel(); onClose() }
            }
            Spacer()
            Text("말하기 시험").font(.headline)
            Spacer()
            Button("결과 \(attempts.count)") { showsSummary = true }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }

    // MARK: 권한 거절

    private func deniedView(_ which: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "mic.slash").font(.system(size: 44)).foregroundStyle(Color.inkSecondary)
            Text("\(which) 권한이 꺼져 있어요").font(.title3.bold())
            Text("설정 > 니혼go에서 마이크와 음성 인식을 켜 주세요.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.inkSecondary)
            Button("설정 열기") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding(24)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            recognizer.refreshPermission()
        }
    }

    // MARK: 본문

    @ViewBuilder
    private func content(_ word: SpeechTrialWord) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            conditions

            VStack(spacing: 8) {
                Text("\(index + 1) / \(words.count) · \(word.group)")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
                Text(word.text).font(.system(size: 48, weight: .bold, design: .rounded)).foregroundStyle(Color.ink)
                Text(word.meaning).foregroundStyle(Color.inkSecondary)
                Text("목표 읽기: \(word.target) → \(SpeechJudge.normalize(word.target))")
                    .font(.caption).foregroundStyle(Color.inkSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 16))

            HStack(spacing: 16) {
                Button {
                    Speaker.shared.speak(.bundled(word.text, as: .word))
                } label: {
                    Label("들어 보기", systemImage: "speaker.wave.2.fill")
                }
                .buttonStyle(.bordered)
                .disabled(recognizer.state != .idle || !WordVoice.bundled(word.text).isAvailable)
                Spacer()
                micButton(word)
            }

            if recognizer.state != .idle {
                Text(recognizer.state == .listening ? "듣는 중… \(recognizer.partial)" : "결과 기다리는 중… \(recognizer.partial)")
                    .foregroundStyle(Color.inkSecondary)
            } else if recognizer.permission == .unknown {
                Text("마이크 버튼을 누르면 마이크·음성 인식 권한을 물어요.")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
            }

            if let last = attempts.last(where: { $0.wordText == word.text }) {
                lastResult(last)
            }

            wordTally(word)

            HStack {
                Button("이전") { move(-1) }.disabled(index == 0)
                Spacer()
                Button("다음") { move(1) }.disabled(index >= words.count - 1)
            }
            .buttonStyle(.bordered)
            .disabled(recognizer.state != .idle)
        }
    }

    private var conditions: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !recognizer.recognizerAvailable {
                Text("ja-JP 인식기를 만들 수 없음").foregroundStyle(Color.wrong)
            }
            Text("기기 내 인식 지원: \(recognizer.supportsOnDevice ? "예 (기기 안에서만 처리)" : "아니오")")
                .foregroundStyle(recognizer.supportsOnDevice ? Color.ink : Color.wrong)
            if !recognizer.supportsOnDevice {
                Toggle("서버 인식 허용 (Apple 서버로 소리를 보냄)", isOn: $allowServer)
            }
            Toggle("목표 단어를 문맥 단어로 넣기 (contextualStrings)", isOn: $useContext)
        }
        .font(.footnote)
        .disabled(recognizer.state != .idle)
    }

    private func micButton(_ word: SpeechTrialWord) -> some View {
        let listening = recognizer.state == .listening
        return Button {
            if listening { recognizer.stop() } else { listen(word) }
        } label: {
            Image(systemName: listening ? "stop.fill" : "mic.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Color.accentForeground)
                .frame(width: 72, height: 72)
                .background(listening ? Color.wrong : Color.accent, in: Circle())
        }
        .disabled(recognizer.state == .finishing)
        .accessibilityLabel(listening ? "듣기 끝내기" : "말하기")
    }

    private func lastResult(_ a: SpeechTrialAttempt) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("마지막 시도 (문맥 \(a.usedContext ? "켬" : "끔"), 기기 내 \(a.onDevice ? "예" : "아니오"))")
                .font(.footnote.bold())
            if let error = a.error {
                Text("오류: \(error)").foregroundStyle(Color.wrong)
            }
            if a.rawCandidates.isEmpty && a.error == nil {
                Text("인식된 말 없음").foregroundStyle(Color.inkSecondary)
            }
            ForEach(Array(zip(a.rawCandidates, a.verdict.candidates).enumerated()), id: \.offset) { i, pair in
                Text("\(i == 0 ? "최상위" : "후보 \(i)"): \(pair.0) → \(pair.1)\(i == a.verdict.matchIndex ? "  ✓" : "")")
                    .font(i == 0 ? .body : .footnote)
            }
            HStack(spacing: 16) {
                verdictLabel("최상위", a.verdict.topMatch)
                verdictLabel("후보 포함", a.verdict.anyMatch)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
    }

    private func verdictLabel(_ title: String, _ ok: Bool) -> some View {
        Text("\(title) \(ok ? "맞음" : "틀림")")
            .font(.headline)
            .foregroundStyle(ok ? Color.correct : Color.wrong)
    }

    private func wordTally(_ word: SpeechTrialWord) -> some View {
        let rows = [false, true].map { SpeechTrialReport.rows(attempts, words: [word], context: $0)[0] }
        return VStack(alignment: .leading, spacing: 2) {
            Text("문맥 끔: 시도 \(rows[0].attempts), 최상위 \(rows[0].top), 후보 \(rows[0].any)")
            Text("문맥 켬: 시도 \(rows[1].attempts), 최상위 \(rows[1].top), 후보 \(rows[1].any)")
        }
        .font(.footnote)
        .foregroundStyle(Color.inkSecondary)
    }

    // MARK: 동작

    private func move(_ step: Int) {
        Speaker.shared.stop()
        index = min(max(0, index + step), words.count - 1)
    }

    private func listen(_ word: SpeechTrialWord) {
        Task {
            if recognizer.permission != .granted {
                await recognizer.requestPermissions()
                guard recognizer.permission == .granted else { return }
            }
            let context = useContext
            // 문맥 단어: 화면 표기와 목표 읽기(가나)를 함께 넣는다.
            let strings = context ? Array(Set([word.text, word.target])) : nil
            recognizer.start(contextualStrings: strings, allowServer: allowServer) { outcome in
                let verdict = SpeechJudge.judge(candidates: outcome.candidates, target: word.target)
                attempts.append(SpeechTrialAttempt(wordText: word.text, usedContext: context,
                                                   onDevice: outcome.onDevice, rawCandidates: outcome.candidates,
                                                   verdict: verdict, error: outcome.error))
            }
        }
    }

    private var deviceLine: String {
        #if targetEnvironment(simulator)
        let kind = "시뮬레이터"
        #else
        let kind = "실기기"
        #endif
        return "\(kind) \(UIDevice.current.model), iOS \(UIDevice.current.systemVersion), 기기 내 인식 지원: \(recognizer.supportsOnDevice ? "예" : "아니오")"
    }
}

/// 결과 요약: 단어별 시도 수와 맞은 수, 전체 인식률. 글로 복사한다.
private struct SpeechTrialSummary: View {
    let attempts: [SpeechTrialAttempt]
    let words: [SpeechTrialWord]
    let device: String
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private var report: String { SpeechTrialReport.text(attempts, words: words, device: device) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach([false, true], id: \.self) { context in
                        table(context: context)
                    }
                    Text(report)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .background(Color.appBackground)
            .navigationTitle("결과 요약")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button(L.close) { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(copied ? "복사함" : "글로 복사") {
                        UIPasteboard.general.string = report
                        copied = true
                    }
                }
            }
        }
    }

    private func table(context: Bool) -> some View {
        let rows = SpeechTrialReport.rows(attempts, words: words, context: context)
        let total = rows.map(\.attempts).reduce(0, +)
        let top = rows.map(\.top).reduce(0, +)
        let any = rows.map(\.any).reduce(0, +)
        return VStack(alignment: .leading, spacing: 4) {
            Text("문맥 단어 \(context ? "켬" : "끔")").font(.headline)
            Text("시도 \(total) · 최상위 \(SpeechTrialReport.percent(top, total)) · 후보 포함 \(SpeechTrialReport.percent(any, total))")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
            ForEach(rows.filter { $0.attempts > 0 }, id: \.word) { row in
                HStack {
                    Text(row.word)
                    Spacer()
                    Text("\(row.attempts)회 · 최상위 \(row.top) · 후보 \(row.any)").font(.footnote)
                }
            }
        }
        .padding(12)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
    }
}
#endif
