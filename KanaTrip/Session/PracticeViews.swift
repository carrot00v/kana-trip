import SwiftUI

// 연습 모드 화면 (docs/content/practice-modes.md, docs/design/home-map.md 13.4).
// 문항 화면은 종합 퀴즈의 `QuizSessionView`를 그대로 쓴다. 새로 만든 것은 고르기 시트, 행 고르기, 완료 화면뿐이다.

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

    private func row(_ mode: PracticeMode, script: KanaScript) -> some View {
        let lock = store.practiceLock(mode, script)
        var line = L.practiceModeLine(mode)
        if let lock {
            line = L.practiceUnlock(scene: lock.name)
        } else if mode == .review {
            line = store.practiceReviewProgress(script) != nil ? L.practiceResume : L.practiceWaiting(store.waitingCount(script))
        }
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
                QuizSessionView(run: run, onClose: onClose) {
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
        }
    }

    /// 완료 화면의 "한 번 더": 같은 모드를 새로 만든다((나)는 행 고르기부터).
    private func again() {
        done = false
        run = route.mode == .pick ? nil : PracticeRun(mode: route.mode, script: route.script, store: store)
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
                } footer: {
                    Text(L.pickMore)
                }
                Section {
                    ForEach(rows) { row in
                        rowView(row, learned: builder.learnedKana(in: row))
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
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

    private func rowView(_ row: KanaRowGroup, learned: [String]) -> some View {
        let usable = !learned.isEmpty
        let on = chosen.contains(row.id)
        return Button {
            guard usable else { return }
            if on { chosen.remove(row.id) } else { chosen.insert(row.id) }
        } label: {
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
        .accessibilityLabel(Text(row.label) + Text(", ") + Text(L.pickCount(learned: learned.count, total: row.kana.count)))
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
        CompletionLayout(giriLine: L.practiceDoneGiri, level: .medium) {
            Text(L.practiceDone(run.mode)).font(.title2.bold())
            Text(L.practiceDoneSummary(quiz?.totalCount ?? 0)).font(.body).foregroundStyle(Color.inkSecondary)
        } detail: {
            VStack(spacing: 16) {
                // 총정리는 10자라 한 줄에 다 들어가지 않는다(탁점이 잘림). 5자씩 줄을 나눈다.
                let kana = quiz?.kana ?? []
                VStack(spacing: 12) {
                    ForEach(Array(stride(from: 0, to: kana.count, by: 5)), id: \.self) { start in
                        KanaRow(kana: Array(kana[start..<min(start + 5, kana.count)]), marked: Set(run.progress.quizWrong))
                    }
                }
                if !run.progress.quizWrong.isEmpty {
                    Text(L.confusedThisTime(run.progress.quizWrong))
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
            PrimaryButton(title: L.backToSceneList, action: onClose)
            Button(action: onAgain) {
                Text(L.practiceAgain)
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
}
#endif
