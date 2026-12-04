import SwiftUI

/// 지도와 장면 카드에서 코스를 띄울 때 넘기는 값.
struct CourseRoute: Identifiable, Hashable {
    let courseID: String

    var id: String { courseID }
}

/// fullScreenCover 하나 안에서 코스 하나를 챕터 순서대로 보여 준다 (scene-flow.md 1번, 2.1).
/// 챕터마다 챕터 시작 화면(CS) → 항목들. 끝나면 C1(코스 완료) 또는 C2(장면 완료).
/// C1에서 다음 코스로 넘어갈 때도 같은 덮개 안에서 내용만 바꾼다.
struct CourseView: View {
    let initialCourse: TripCourse
    /// 덮개를 닫고 지도로 돌아간다. 어디서 열었든 지도다 (home-map.md 3.4).
    let onClose: () -> Void
    /// 덮개를 닫고 지도 위에 기리 꾸미기를 띄운다 (reward-flow.md 2.2, home-map.md 3.4).
    let onCustomize: () -> Void

    @Environment(ProgressStore.self) private var store
    @State private var run: CourseRun?
    /// 지금 보여 주는 챕터. 채점 챕터는 마지막 문항의 결과를 본 뒤 "다음"을 눌러야 넘어가므로 진도의 지금 챕터와 따로 둔다.
    @State private var chapter = 0
    @State private var showsIntro = true
    @State private var stage = Stage.chapters

    private enum Stage: Hashable {
        case chapters
        case courseDone(RewardGrant)
        case sceneDone(RewardGrant)
    }

    private var library: ContentLibrary { .shared }

    var body: some View {
        Group {
            if let run {
                content(run)
            } else {
                Color.clear.skinBackground(SkinPolicy.learningLevel)
            }
        }
        .fadeOnChange(of: "\(run?.course.id ?? "")-\(chapter)-\(showsIntro)-\(String(describing: stage))")
        .onAppear {
            if run == nil { start(initialCourse) }
        }
    }

    @ViewBuilder
    private func content(_ run: CourseRun) -> some View {
        switch stage {
        case .chapters:
            if run.chapters.indices.contains(chapter) {
                let current = run.chapters[chapter]
                if showsIntro {
                    ChapterIntroView(
                        courseName: L.courseName(run.course),
                        status: status(run, chapter: chapter),
                        task: task(run, chapter: current),
                        isResume: current.isTouched,
                        onClose: onClose
                    ) { showsIntro = false }
                } else {
                    chapterContent(run, index: chapter, chapter: current)
                }
            } else {
                Color.clear.skinBackground(SkinPolicy.learningLevel)
            }
        case .courseDone(let grant):
            CourseDoneView(run: run, grant: grant, onContinue: start, onClose: onClose)
        case .sceneDone(let grant):
            SceneDoneView(scene: run.scene, wrong: store.wrongKana(sceneID: run.scene.id), grant: grant,
                          onBackToList: onClose, onCustomize: onCustomize)
        }
    }

    // MARK: - 챕터

    private func status(_ run: CourseRun, chapter index: Int) -> ChapterStatus {
        let c = run.chapters[index]
        if c.kind == .rules {
            // 읽기 규칙 챕터의 막대는 화면 수로 찬다 (rule-cards.md 1.9). 저장은 카드 단위라 끝낸 카드의 화면 수까지 채우고,
            // 지금 카드 안의 화면은 RuleCardView가 더한다.
            let counts = c.items.map(rulePageCount)
            return ChapterStatus(name: L.chapterName(c.kind), index: index + 1, count: run.chapters.count,
                                 done: counts.prefix(c.doneCount).reduce(0, +), total: counts.reduce(0, +))
        }
        return ChapterStatus(name: L.chapterName(c.kind), index: index + 1, count: run.chapters.count, done: c.done, total: c.total)
    }

    /// 읽기 규칙 챕터 항목 하나의 화면 수: 규칙 카드 1~3, 짝 카드 1.
    private func rulePageCount(_ item: CourseItem) -> Int {
        guard case .card(let id, _) = item, let card = library.ruleCards.first(where: { $0.id == id }) else { return 1 }
        return RuleCardPage.pages(for: card, isPairCard: false, library: library).count
    }

    /// 챕터 시작 화면의 할 일 한 줄 (scene-flow.md 4.2 표).
    private func task(_ run: CourseRun, chapter: CourseChapter) -> String {
        switch chapter.kind {
        case .review: return run.course.isWriting ? L.reviewWriteTask(chapter.total) : L.reviewReadTask(chapter.total)
        case .newKana: return L.newKanaTask(chapter.items.count { if case .kana = $0 { true } else { false } })
        case .rules:
            if chapter.items.count > 1 { return L.rulesTask(count: chapter.items.count) }
            switch chapter.items.first {
            case .card(let id, _)?: return L.rulesTask(rule: library.ruleCards.first { $0.id == id }?.name ?? "")
            case .pairCard(_, let results)?:
                let rule = results.first.flatMap { library.derivedKana[$0]?.rule }
                return L.rulesTask(rule: library.ruleCards(run.course.script).first { $0.rule == rule }?.name ?? "")
            default: return L.rulesTask(count: 1)
            }
        case .kanaQuiz: return L.kanaQuizTask
        case .words: return L.wordsTask(step: run.step?.name ?? "")
        case .trace: return L.traceTask(chapter.items.count)
        case .recall: return L.recallTask(chapter.total)
        }
    }

    @ViewBuilder
    private func chapterContent(_ run: CourseRun, index: Int, chapter: CourseChapter) -> some View {
        let isLastChapter = index == run.chapters.count - 1
        if let part = chapter.quiz {
            ChapterQuizView(
                kind: chapter.kind, chapterName: L.chapterName(chapter.kind), chapterIndex: index + 1,
                chapterCount: run.chapters.count, part: part, isLastChapter: isLastChapter,
                wordReadable: run.readableKana,
                wordIntro: { word, isFirst in wordIntro(run, word: word, chapter: chapter) },
                wordExplanation: { word in explanation(run, word: word) },
                onAnswer: { _, correct, wrong in run.answer(chapter: index, correct: correct, wrongKana: wrong) },
                onGuideUsed: run.markGuideUsed,
                onDropListening: run.dropListening,
                onClose: onClose,
                onFinished: { advance(run) }
            )
            .id(index)
        } else if let item = chapter.currentItem {
            let isLastItem = chapter.doneCount == chapter.items.count - 1
            let nextTitle = isLastItem && isLastChapter ? L.done : L.next
            itemView(run, item: item, status: status(run, chapter: index), nextTitle: nextTitle) {
                run.finishItem(chapter: index)
                if run.chapters[index].isFinished { advance(run) }
            }
            .id("\(index)-\(chapter.doneCount)")
            .fadeOnChange(of: chapter.doneCount)
        }
    }

    @ViewBuilder
    private func itemView(_ run: CourseRun, item: CourseItem, status: ChapterStatus, nextTitle: String,
                          onNext: @escaping () -> Void) -> some View {
        switch item {
        case .kana(let char):
            if let kana = library.kana(char) {
                NewKanaView(kana: kana, hint: library.readHint(char), status: status, nextTitle: nextTitle,
                            onClose: onClose, onNext: onNext)
            }
        case .pair(let char, let partner):
            if let kana = library.kana(char), let other = library.kana(partner) {
                PairCompareView(kana: kana, partner: other, line: library.pairLine(char, partner), status: status,
                                nextTitle: nextTitle, onClose: onClose, onNext: onNext)
            }
        case .card(let id, _):
            if let card = library.ruleCards.first(where: { $0.id == id }), let step = library.step(of: card) {
                RuleCardView(card: card, readable: library.readableKana(through: step), status: status, nextTitle: nextTitle,
                             onClose: onClose, onDone: onNext)
            }
        case .pairCard(let base, let results):
            if let step = run.step, let card = library.pairCard(base: base, results: results, step: step) {
                RuleCardView(card: card, readable: run.readableKana, isPairCard: true, status: status, nextTitle: nextTitle,
                             onClose: onClose, onDone: onNext)
            }
        case .trace(let char):
            if let kana = library.strokeKana(char) {
                TraceView(kana: kana, tip: writingTip(char, kana: kana), status: status, nextTitle: nextTitle,
                          onClose: onClose, onNext: onNext)
            }
        }
    }

    /// 쓰기 포인트. 탁음·반탁음 글자(W)는 그 규칙 카드의 탁점 찍는 순서 대사 (rule-cards.md 1.6).
    private func writingTip(_ char: String, kana: Kana) -> String? {
        if let tip = kana.tip, !tip.isEmpty { return tip }
        guard let rule = library.derivedKana[char]?.rule, let script = KanaScript.of(char) else { return nil }
        return library.ruleCards(script).first { $0.rule == rule }?.giri
    }

    // MARK: - 단어 읽기의 기리

    /// 답하기 전 안내 (giri-lines.md 4.2): 같은 장면 a 자리 단어 → 규칙 첫 단어 → 발음 표기 첫 단어 → 한자 → 질문.
    private func wordIntro(_ run: CourseRun, word: TripWord, chapter: CourseChapter) -> String? {
        guard let step = run.step else { return nil }
        let first = run.scene.steps.first
        let isReread = step.index > 0 && first?.words.contains { $0.text == word.text } == true
        let readable = run.readableKana
        let words = chapter.quiz?.items.compactMap(\.word) ?? []
        let firstRuby = words.first { text in
            library.word(text: text)?.units.contains { $0.isKanji || !readable.contains($0.kana) } == true
        } == word.text
        let ruleCard = library.ruleFirstCard(for: word, in: step)
        let context = GiriSpeech.readingContext(
            isReread: isReread, previousStep: first?.speechName,
            isRuleFirst: ruleCard != nil, ruleLine: ruleCard?.giriWord,
            isFirstRuby: firstRuby, hasKanji: word.units.contains(where: \.isKanji)
        )
        return context == .plain ? nil : GiriSpeech.beforeReading(context)
    }

    private func explanation(_ run: CourseRun, word: TripWord) -> String {
        let step = library.steps.first { $0.words.contains { $0.text == word.text } }
        let scene = step.flatMap { library.scene(of: $0) } ?? run.scene
        return GiriSpeech.afterReading(word.giri, scene: scene.speechName, step: step?.speechName ?? "")
    }

    // MARK: - 진행

    private func start(_ course: TripCourse) {
        let next = CourseRun(course: course, store: store)
        next.prepare()
        run = next
        stage = .chapters
        chapter = next.currentChapterIndex ?? 0
        showsIntro = true
        if next.currentChapterIndex == nil { finish(next) }
    }

    /// 챕터를 끝냈다. 다음 챕터 시작 화면, 또는 코스 완료.
    private func advance(_ run: CourseRun) {
        guard let next = run.currentChapterIndex else {
            finish(run)
            return
        }
        chapter = next
        showsIntro = true
    }

    /// 완료와 지급을 저장하고 완료 화면을 고른다. 쓰기 코스를 처음 끝내면 장면 완료(C2), 그 밖에는 코스 완료(C1).
    private func finish(_ run: CourseRun) {
        let grant = run.complete()
        stage = run.course.isWriting && !run.isReplay ? .sceneDone(grant) : .courseDone(grant)
    }
}
