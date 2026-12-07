import SwiftUI

// 연습 모드 화면 (docs/content/practice-modes.md, docs/design/home-map.md 13.4).
// 문항 화면은 코스의 챕터 화면(`ChapterIntroView`, `ChapterQuizView`)을 그대로 쓴다. 부 하나가 챕터 하나다(practice-modes.md 1번).

/// 연습 덮개에 띄울 값.
struct PracticeRoute: Identifiable, Hashable {
    let mode: PracticeMode
    let script: KanaScript

    var id: String { "\(mode.rawValue)-\(script.rawValue)" }
}

/// 연습 고르기 시트 (home-map.md 13.4). 제목 → (두 문자가 열렸을 때) 문자 고르기 → 모드 행 3개.
/// 잠긴 모드는 자물쇠와 열리는 조건을 보이고 누를 수 없다.
struct PracticeSheet: View {
    let initialScript: KanaScript
    let onChoose: (PracticeRoute) -> Void

    @Environment(ProgressStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var script: KanaScript?

    private var library: ContentLibrary { .shared }

    var body: some View {
        let selected = script ?? initialScript
        let openScripts = library.scripts.filter(store.isPracticeOpen)
        VStack(spacing: 12) {
            Text(L.practiceRegion(library.title(of: selected)))
                .font(.headline)
                .foregroundStyle(Color.ink)
                .padding(.top, 20)
            if openScripts.count > 1 {
                Picker(L.practiceMenu, selection: Binding(get: { selected }, set: { script = $0 })) {
                    ForEach(openScripts, id: \.self) { s in Text(library.title(of: s)).tag(s) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
            }
            List {
                ForEach(PracticeMode.allCases) { mode in
                    row(mode, script: selected)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
        .background(Color.appBackground)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    /// 모드 행의 설명 한 줄 (practice-modes.md 11.1, 11.2).
    private func line(_ mode: PracticeMode, script: KanaScript, lock: TripScene?) -> String {
        if let lock {
            // 가타카나를 골랐는데 가타카나 조건 장면 전이면 "가타카나 쌍은 …", "가타카나 총정리는 …" (11.2).
            if script == .katakana, lock.script == .katakana {
                return L.practiceUnlock(mode: mode, script: library.title(of: script), scene: lock.name)
            }
            return L.practiceUnlock(scene: lock.name)
        }
        switch mode {
        case .pairs:
            let pairs = PracticeBuilder(library: library, input: store.practiceInput(script)).learnedPairs().count
            return L.practicePairsLine(min(pairs, PracticeBuilder.pairCount))
        case .pick:
            return L.practicePickLine
        case .review:
            if store.practiceReviewProgress(script) != nil { return L.practiceResume }
            return L.practiceReviewLine(waiting: store.waitingCount(script), limit: PracticeBuilder.reviewReadingCount)
        }
    }

    private func row(_ mode: PracticeMode, script: KanaScript) -> some View {
        let lock = store.practiceLock(mode, script)
        let line = line(mode, script: script, lock: lock)
        return Button {
            guard lock == nil else { return }
            onChoose(PracticeRoute(mode: mode, script: script))
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: lock == nil ? L.practiceModeIcon(mode) : "lock.fill")
                    .font(.system(size: 22))
                    .frame(width: 28)
                    .foregroundStyle(lock == nil ? Color.ink : Color.inkSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.practiceModeName(mode))
                        .font(.headline)
                        .foregroundStyle(lock == nil ? Color.ink : Color.inkSecondary)
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                }
                Spacer(minLength: 0)
                if lock == nil {
                    Image(systemName: "chevron.right").foregroundStyle(Color.inkSecondary)
                }
            }
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.cardBackground)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(lock == nil ? .isButton : [])
    }
}

/// 연습 세션 덮개: (나)는 행 고르기 → 문항, 나머지는 바로 문항 → 완료.
struct PracticeSessionView: View {
    let route: PracticeRoute
    let onClose: () -> Void

    @Environment(ProgressStore.self) private var store
    @State private var run: PracticeRun?
    @State private var done = false

    var body: some View {
        Group {
            if done, let run {
                PracticeDoneView(run: run, waitingAfter: store.waitingCount(route.script), onAgain: again, onClose: onClose)
            } else if let run {
                PracticeChaptersView(run: run, onClose: onClose) {
                    run.complete()
                    done = true
                }
            } else if route.mode == .pick {
                PickRowsView(script: route.script, onClose: onClose) { kana in
                    run = PracticeRun(mode: .pick, script: route.script, store: store, kana: kana)
                }
            } else {
                Color.clear.skinBackground(SkinPolicy.learningLevel)
            }
        }
        .fadeOnChange(of: "\(run != nil)-\(done)")
        .onAppear {
            if run == nil, route.mode != .pick { run = PracticeRun(mode: route.mode, script: route.script, store: store) }
            #if DEBUG
            if DebugPractice.finishImmediately, let run, !done { DebugPractice.finish(run); done = true }
            #endif
        }
    }

    /// 완료 화면의 "한 번 더": 같은 모드를 새로 만든다((나)는 행 고르기부터).
    private func again() {
        done = false
        run = route.mode == .pick ? nil : PracticeRun(mode: route.mode, script: route.script, store: store)
    }
}

/// 연습의 챕터 흐름: 부마다 챕터 시작 화면 → 문항 (practice-modes.md 1번 "챕터").
struct PracticeChaptersView: View {
    let run: PracticeRun
    let onClose: () -> Void
    let onFinished: () -> Void

    @State private var part: Int?
    @State private var showsIntro = true

    var body: some View {
        Group {
            if let quiz = run.quiz, let index = part ?? quiz.currentPartIndex, quiz.parts.indices.contains(index) {
                let current = quiz.parts[index]
                let kind = Self.chapterKind(current.kind)
                let name = run.mode == .pairs ? L.pairsChapterName : L.chapterName(kind)
                let status = ChapterStatus(name: name, index: index + 1, count: quiz.parts.count,
                                           done: current.done.count, total: current.items.count)
                if showsIntro {
                    ChapterIntroView(courseName: L.practiceModeName(run.mode), status: status,
                                     task: task(current, kind: kind), isResume: !current.done.isEmpty || !current.missed.isEmpty,
                                     onClose: onClose) { showsIntro = false }
                } else {
                    ChapterQuizView(
                        kind: kind, chapterName: name, chapterIndex: index + 1, chapterCount: quiz.parts.count,
                        part: current, isLastChapter: index == quiz.parts.count - 1, wordReadable: run.wordReadable,
                        onAnswer: { _, correct, wrong in run.answer(part: index, correct: correct, wrongKana: wrong) },
                        onGuideUsed: run.markGuideUsed,
                        // 연습은 엔을 얻지 못하는 곳이라 힌트가 무료다 (docs/content/write-hint.md 3.6).
                        writeHints: .free,
                        onDropListening: run.dropListening,
                        onClose: onClose, onFinished: advance
                    )
                    .id(index)
                }
            } else {
                Color.clear.skinBackground(SkinPolicy.learningLevel)
            }
        }
        .fadeOnChange(of: "\(part ?? -1)-\(showsIntro)")
    }

    static func chapterKind(_ kind: QuizKind) -> ChapterKind {
        switch kind {
        case .wordReading, .listenWord: .words
        case .recallWrite: .recall
        default: .kanaQuiz
        }
    }

    private func task(_ part: QuizProgress.Part, kind: ChapterKind) -> String {
        if run.mode == .pairs { return L.practicePairsLine(part.items.count / 3) }
        switch kind {
        case .words: return L.practiceWordsTask(part.items.count)
        case .recall: return L.recallTask(part.items.count)
        default: return L.practiceKanaTask(part.items.count)
        }
    }

    private func advance() {
        guard let next = run.quiz?.currentPartIndex else {
            onFinished()
            return
        }
        part = next
        showsIntro = true
    }
}

/// (나) 행 고르기 (practice-modes.md 3.1). 행마다 배운 글자 수 / 전체, 배운 글자가 없는 행은 고를 수 없다.
/// 안 배운 글자는 흐리게 보인다. 여러 행을 고를 수 있고 "배운 글자 전체"로 한 번에 고른다.
struct PickRowsView: View {
    let script: KanaScript
    let onClose: () -> Void
    let onStart: ([String]) -> Void

    @Environment(ProgressStore.self) private var store
    @State private var chosen: Set<String> = []

    var body: some View {
        let builder = PracticeBuilder(library: .shared, input: store.practiceInput(script))
        let rows = builder.rows
        let usable = rows.filter { !builder.learnedKana(in: $0).isEmpty }
        let count = rows.filter { chosen.contains($0.id) }.flatMap(builder.learnedKana(in:)).count
        let waiting = builder.input.boxes
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 20, weight: .semibold)).frame(width: 44, height: 44)
                }
                .foregroundStyle(Color.ink)
                .accessibilityLabel(L.close)
                Spacer()
            }
            .padding(.horizontal, 8)
            Text(L.pickTitle)
                .font(.title3.bold())
                .foregroundStyle(Color.ink)
            List {
                Section {
                    Button {
                        chosen = chosen.count == usable.count ? [] : Set(usable.map(\.id))
                    } label: {
                        HStack {
                            Text(L.pickAll).font(.headline).foregroundStyle(Color.ink)
                            Spacer()
                            check(chosen.count == usable.count && !usable.isEmpty)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.cardBackground)
                }
                Section {
                    ForEach(rows) { row in
                        let learned = builder.learnedKana(in: row)
                        rowView(row, learned: learned, waiting: learned.filter { waiting[$0] != nil })
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            // 시작 버튼 위 안내 (practice-modes.md 11.2): 아무 행도 안 고름 / 8자를 넘음.
            if count == 0 || count > PracticeBuilder.pickLimit {
                Text(count == 0 ? L.pickNone : L.pickOver(count, limit: PracticeBuilder.pickLimit))
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
            BottomBar {
                PrimaryButton(title: L.pickStart(min(count, PracticeBuilder.pickLimit)), enabled: count > 0) {
                    var rng = SystemRandomNumberGenerator()
                    onStart(builder.choosePickKana(rows: rows.filter { chosen.contains($0.id) }, using: &rng))
                }
            }
        }
        .skinBackground(SkinPolicy.learningLevel)
    }

    private func check(_ on: Bool) -> some View {
        Image(systemName: on ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 22))
            .foregroundStyle(on ? AnyShapeStyle(SkinColor.accentText) : AnyShapeStyle(Color.inkSecondary))
    }

    /// 행: "{행 이름} · {배운 수}/{전체}"와 글자들. 둘째 줄은 배운 글자가 없으면 "아직 배운 글자가 없어요",
    /// 대기 목록 글자가 있으면 "다시 볼 글자 {k}" (practice-modes.md 11.2, 11.3).
    private func rowView(_ row: KanaRowGroup, learned: [String], waiting: [String]) -> some View {
        let usable = !learned.isEmpty
        let on = chosen.contains(row.id)
        let second: String? = usable ? (waiting.isEmpty ? nil : L.pickRowWaiting(waiting)) : L.pickRowEmpty
        return Button {
            guard usable else { return }
            if on { chosen.remove(row.id) } else { chosen.insert(row.id) }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 12) {
                        Text(row.label)
                            .font(.headline)
                            .foregroundStyle(usable ? Color.ink : Color.inkSecondary)
                            .frame(width: 56, alignment: .leading)
                        HStack(spacing: 6) {
                            ForEach(row.kana, id: \.self) { char in
                                KanaText(text: char, size: 24)
                                    .foregroundStyle(learned.contains(char) ? Color.ink : Color.inkSecondary.opacity(0.45))
                            }
                        }
                    }
                    if let second {
                        Text(second)
                            .font(.footnote)
                            .foregroundStyle(Color.inkSecondary)
                    }
                }
                Spacer(minLength: 0)
                Text(L.pickCount(learned: learned.count, total: row.kana.count))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.inkSecondary)
                if usable { check(on) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.cardBackground)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(row.label) + Text(", ") + Text(L.pickCount(learned: learned.count, total: row.kana.count))
                            + Text(second.map { ", \($0)" } ?? ""))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// 연습 완료 화면. 엔 줄이 없다 (practice-modes.md 6번). 총정리는 다시 볼 글자 수의 변화를 보인다.
struct PracticeDoneView: View {
    let run: PracticeRun
    let waitingAfter: Int
    let onAgain: () -> Void
    let onClose: () -> Void

    @State private var appearTick = 0

    var body: some View {
        let quiz = run.quiz
        let giriLine = L.giriPracticeDone(run.mode, waitingBefore: run.waitingBefore, waitingAfter: waitingAfter)
        CompletionLayout(giriLine: giriLine, level: .medium) {
            Text(L.practiceDone(run.mode)).font(.title2.bold())
            Text(L.practiceDoneSummary(quiz?.totalCount ?? 0)).font(.body).foregroundStyle(Color.inkSecondary)
        } detail: {
            VStack(spacing: 16) {
                // 총정리는 10자라 한 줄에 다 들어가지 않는다(탁점이 잘림). 5자씩 줄을 나눈다.
                let kana = quiz?.kana ?? []
                VStack(spacing: 12) {
                    ForEach(Array(stride(from: 0, to: kana.count, by: 5)), id: \.self) { start in
                        KanaRow(kana: Array(kana[start..<min(start + 5, kana.count)]), marked: Set(run.progress.wrong + run.progress.guided))
                    }
                }
                let wrong = run.progress.wrong + run.progress.guided.filter { !run.progress.wrong.contains($0) }
                if !wrong.isEmpty {
                    Text(L.confusedThisTime(wrong))
                        .font(.subheadline)
                        .foregroundStyle(Color.ink)
                }
                if run.mode == .review {
                    Text(L.practiceWaitingChange(before: run.waitingBefore, after: waitingAfter))
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.ink)
                }
            }
        } buttons: {
            // 주 버튼 "한 번 더", 보조 버튼 "지도로" (practice-modes.md 11.5).
            PrimaryButton(title: L.practiceAgain, action: onAgain)
            Button(action: onClose) {
                Text(L.practiceToMap)
                    .font(.headline)
                    .foregroundStyle(SkinColor.accentText)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .sensoryFeedback(.success, trigger: appearTick)
        .onAppear { appearTick += 1 }
    }
}

#if DEBUG
/// `-debugPractice pairs|pick|review [-debugPracticeScript katakana]`: 연습 세션을 바로 띄운다(디버그 빌드 전용).
/// 진도는 `-mapDebugCompleted N`과 함께 써서 메모리에만 만든다. 예: 히라가나를 모두 끝낸 진도는 24.
///   xcrun simctl launch <기기> com.carrotlab.kanatrip -mapDebugCompleted 24 -debugPractice review
enum DebugPractice {
    static var route: PracticeRoute? {
        let args = ProcessInfo.processInfo.arguments
        guard let at = args.firstIndex(of: "-debugPractice"), at + 1 < args.count,
              let mode = PracticeMode(rawValue: args[at + 1]) else { return nil }
        var script = KanaScript.hiragana
        if let s = args.firstIndex(of: "-debugPracticeScript"), s + 1 < args.count, let value = KanaScript(rawValue: args[s + 1]) {
            script = value
        }
        return PracticeRoute(mode: mode, script: script)
    }

    /// `-debugPracticeDone`: 문항을 바로 다 풀고 완료 화면을 띄운다. 앞 두 문항은 한 번 틀린 것으로 둔다(틀린 글자 표시 확인용).
    static var finishImmediately: Bool { ProcessInfo.processInfo.arguments.contains("-debugPracticeDone") }

    static func finish(_ run: PracticeRun) {
        var missed = 0
        while let quiz = run.quiz, let index = quiz.currentPartIndex, let item = quiz.currentItem {
            let wrong = missed < 2 && item.kind != .recallWrite
            if wrong { missed += 1 }
            run.answer(part: index, correct: !wrong, wrongKana: wrong ? item.wrongKana(picked: item.wrongs.first?.romaji ?? "") : nil)
        }
        run.complete()
    }
}
#endif
