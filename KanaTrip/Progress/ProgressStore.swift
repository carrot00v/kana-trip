import Foundation
import Observation

// 진도 저장 계층. 화면 코드는 `ProgressStore`와 `CourseRun`의 메서드만 부르고,
// 실제 저장은 `ProgressStorage`가 맡는다. 나중에 동기화를 붙일 때는 `ProgressStorage` 구현을 바꾼다.

struct ProgressState: Codable, Equatable {
    /// 저장 형식 버전. 장면 id나 글자 배정, 진도 단위가 바뀌어 예전 진도가 맞지 않게 되면 올린다.
    /// 1: 장면 1이 공항이던 때. 2: 장면 1이 밥집 간판. 3: 장면 2~8 재배정.
    /// 4: 장면 8개 × 세션 3개(단계 a, 단계 b, 종합 퀴즈). 5: 종합 퀴즈 3부와 복습 대기 목록.
    /// 6: 코스와 챕터(읽기 a, 읽기 b, 쓰기 `-write`), 복습 상자 (learning-steps.md 10번). 버전 5는 옮겨 담는다.
    static let currentVersion = 6

    var version = ProgressState.currentVersion
    /// 기본값은 켜짐. 저장된 값이 있으면 그 값을 따른다.
    var soundOn = true
    /// 코스 id → 진행.
    var courses: [String: CourseProgress] = [:]
    /// 장면 id → 그 장면 코스 3개에서 틀린 글자 (learning-steps.md 3.9).
    var wrongKana: [String: [String]] = [:]
    /// 복습 상자: 글자 → 상자 (learning-steps.md 3.7). 히라가나·가타카나가 한 사전에 있고 글자로 문자를 가린다.
    var boxes: [String: KanaBox] = [:]
    /// 상자에 들어온 순서를 매기는 값.
    var boxSeq = 0
    /// 본 읽기 규칙 카드 id. 밀린 카드(3.8)를 정한다.
    var seenRuleCards: [String] = []
    /// 끝낸 자리로 옮겨 와 아직 보지 못한 글자 (learning-steps.md 3.8. 버전 6으로 옮길 때 한 번만 생긴다).
    var carriedKana: [String] = []
    /// 단어 읽기 챕터에 나온 단어 (practice-modes.md 9.2). 코스를 끝낼 때 더한다.
    var shownWords: [String] = []
    /// 엔과 아이템 (docs/content/reward-system.md 7번). 버전이 바뀌어 진도를 비워도 남긴다.
    var rewards = RewardState()
    /// 연습 모드의 기록과 총정리 이어 하기 (practice-modes.md 9.2).
    var practice = PracticeState()

    init() {}

    private enum CodingKeys: String, CodingKey {
        case version, soundOn, courses, wrongKana, boxes, boxSeq, seenRuleCards, carriedKana, shownWords, rewards, practice
        // 버전 5까지의 키 (옮기기에만 읽는다).
        case sessions, reviewQueue
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(soundOn, forKey: .soundOn)
        try c.encode(courses, forKey: .courses)
        try c.encode(wrongKana, forKey: .wrongKana)
        try c.encode(boxes, forKey: .boxes)
        try c.encode(boxSeq, forKey: .boxSeq)
        try c.encode(seenRuleCards, forKey: .seenRuleCards)
        try c.encode(carriedKana, forKey: .carriedKana)
        try c.encode(shownWords, forKey: .shownWords)
        try c.encode(rewards, forKey: .rewards)
        try c.encode(practice, forKey: .practice)
    }

    /// 버전 5의 세션 진행에서 옮기기에 쓰는 값.
    struct LegacySession: Decodable, Equatable {
        var completed = false
        var quizWrong: [String]?
    }

    /// 버전 5 저장에서 읽은 옛 값. 버전 6이면 비어 있다.
    var legacySessions: [String: LegacySession] = [:]
    var legacyReviewQueue: [String: Int] = [:]

    /// 키마다 따로 읽는다. 예전 형식도 소리 설정과 엔·아이템은 읽는다.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decodeIfPresent(Int.self, forKey: .version)) ?? 0
        soundOn = (try? c.decodeIfPresent(Bool.self, forKey: .soundOn)) ?? true
        rewards = (try? c.decodeIfPresent(RewardState.self, forKey: .rewards)) ?? RewardState()
        wrongKana = (try? c.decodeIfPresent([String: [String]].self, forKey: .wrongKana)) ?? [:]
        seenRuleCards = (try? c.decodeIfPresent([String].self, forKey: .seenRuleCards)) ?? []
        practice = (try? c.decodeIfPresent(PracticeState.self, forKey: .practice)) ?? PracticeState()
        courses = (try? c.decodeIfPresent([String: CourseProgress].self, forKey: .courses)) ?? [:]
        boxes = (try? c.decodeIfPresent([String: KanaBox].self, forKey: .boxes)) ?? [:]
        boxSeq = (try? c.decodeIfPresent(Int.self, forKey: .boxSeq)) ?? 0
        carriedKana = (try? c.decodeIfPresent([String].self, forKey: .carriedKana)) ?? []
        shownWords = (try? c.decodeIfPresent([String].self, forKey: .shownWords)) ?? []
        if version < ProgressState.currentVersion {
            legacySessions = (try? c.decodeIfPresent([String: LegacySession].self, forKey: .sessions)) ?? [:]
            legacyReviewQueue = (try? c.decodeIfPresent([String: Int].self, forKey: .reviewQueue)) ?? [:]
        }
    }

    static func == (lhs: ProgressState, rhs: ProgressState) -> Bool {
        lhs.version == rhs.version && lhs.soundOn == rhs.soundOn && lhs.courses == rhs.courses
            && lhs.wrongKana == rhs.wrongKana && lhs.boxes == rhs.boxes && lhs.boxSeq == rhs.boxSeq
            && lhs.seenRuleCards == rhs.seenRuleCards && lhs.carriedKana == rhs.carriedKana
            && lhs.shownWords == rhs.shownWords && lhs.rewards == rhs.rewards && lhs.practice == rhs.practice
            && lhs.legacySessions == rhs.legacySessions && lhs.legacyReviewQueue == rhs.legacyReviewQueue
    }

    var completedCourseIDs: Set<String> {
        Set(courses.filter(\.value.completed).keys)
    }
}

/// 연습 모드의 저장 상태 (practice-modes.md 9.2). 엔과 이어지지 않는다.
struct PracticeState: Codable, Equatable {
    /// 쌍 키(쌍 표 순서로 두 글자를 이은 것) → 마지막으로 끝낸 시각. (가)의 2.2 세 번째 키.
    var pairLastPracticed: [String: Date] = [:]
    /// 글자 → 마지막으로 끝낸 시각. (나)의 3.2 세 번째 키.
    var kanaLastPracticed: [String: Date] = [:]
    /// (다) 총정리의 이어 하기: 문자(`hiragana`, `katakana`) → 진행. 통과하면 지운다.
    var review: [String: PracticeProgress] = [:]

    init() {}

    private enum CodingKeys: String, CodingKey { case pairLastPracticed, kanaLastPracticed, review }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pairLastPracticed = (try? c.decodeIfPresent([String: Date].self, forKey: .pairLastPracticed)) ?? [:]
        kanaLastPracticed = (try? c.decodeIfPresent([String: Date].self, forKey: .kanaLastPracticed)) ?? [:]
        // 버전 5의 총정리 이어 하기는 문항 모양이 달라 버린다.
        review = (try? c.decodeIfPresent([String: PracticeProgress].self, forKey: .review)) ?? [:]
    }
}

/// 연습 한 번의 진행.
struct PracticeProgress: Codable, Equatable {
    var completed = false
    var quiz: QuizProgress?
    /// 이번 연습에서 틀린 글자와 가이드를 본 글자.
    var wrong: [String] = []
    var guided: [String] = []
}

protocol ProgressStorage {
    func load() -> ProgressState?
    func save(_ state: ProgressState)
}

/// 앱의 Application Support 폴더에 JSON 파일 하나로 저장한다.
struct FileProgressStorage: ProgressStorage {
    private let url: URL

    init(fileName: String = "progress.json") {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent(fileName)
    }

    func load() -> ProgressState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ProgressState.self, from: data)
    }

    func save(_ state: ProgressState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

@Observable
final class ProgressStore {
    private(set) var state: ProgressState
    @ObservationIgnored private let storage: ProgressStorage
    @ObservationIgnored let rewardCatalog: RewardCatalog
    @ObservationIgnored private let library: ContentLibrary

    init(
        storage: ProgressStorage = FileProgressStorage(),
        library: ContentLibrary = .shared,
        rewardCatalog: RewardCatalog? = nil,
        skins: SkinCatalog = .shared
    ) {
        self.storage = storage
        self.library = library
        let sceneCourses = { (script: KanaScript) in
            library.scenes(script).map { scene in (sceneID: scene.id, sessionIDs: library.courses(in: scene).map(\.id)) }
        }
        let catalog = rewardCatalog ?? .bundled(hiraganaScenes: sceneCourses(.hiragana), katakanaScenes: sceneCourses(.katakana))
        self.rewardCatalog = catalog
        let loaded = storage.load()
        var state = ProgressMigration.migrated(loaded, library: library)
        // 옛 색 저장(equipped["background"] = 아이템 id)을 `skin`(색 id)으로 옮긴다. sanitized 전에 (app-skin.md 개정 2).
        skins.migrateSkin(&state.rewards)
        // 완료했는데 지급하지 않은 지점에 지급하고, 목록에 없는 아이템과 옛 슬롯 키를 버린다 (reward-system.md 6.2, 6.4).
        _ = RewardRules.settle(completedSessions: state.completedCourseIDs, state: &state.rewards, catalog: catalog)
        state.rewards = RewardRules.sanitized(state.rewards, catalog: catalog)
        self.state = state
        if loaded != state { storage.save(state) }
    }

    // MARK: - 설정

    var soundOn: Bool {
        get { state.soundOn }
        set {
            state.soundOn = newValue
            storage.save(state)
        }
    }

    // MARK: - 코스 조회

    func progress(for courseID: String) -> CourseProgress {
        state.courses[courseID] ?? CourseProgress()
    }

    func isCompleted(_ course: TripCourse) -> Bool {
        progress(for: course.id).completed
    }

    func isInProgress(_ course: TripCourse) -> Bool {
        progress(for: course.id).isStarted
    }

    func completedCourseCount(_ scene: TripScene) -> Int {
        library.courses(in: scene).count { isCompleted($0) }
    }

    /// 장면 완료 = 쓰기 코스까지 코스 3개를 모두 끝냄.
    func isSceneCompleted(_ scene: TripScene) -> Bool {
        let courses = library.courses(in: scene)
        return !courses.isEmpty && courses.allSatisfy(isCompleted)
    }

    /// 코스는 1a → 1b → 1쓰기 → 2a … 순서로 하나씩 열린다.
    func isUnlocked(_ course: TripCourse) -> Bool {
        guard let previous = library.courses.last(where: { $0.globalIndex < course.globalIndex }) else { return true }
        return isCompleted(previous)
    }

    func isSceneUnlocked(_ scene: TripScene) -> Bool {
        guard let first = library.courses(in: scene).first else { return false }
        return isUnlocked(first)
    }

    /// 장면에서 다음에 할 코스. 모두 끝냈거나 잠겨 있으면 nil.
    func nextCourse(in scene: TripScene) -> TripCourse? {
        guard let course = library.courses(in: scene).first(where: { !isCompleted($0) }), isUnlocked(course) else { return nil }
        return course
    }

    func wrongKana(sceneID: String) -> [String] {
        state.wrongKana[sceneID] ?? []
    }

    /// 장면 카드의 단어 묶음에서 굵게 쓸 글자 (home-map.md 3.3): 끝낸 코스까지 읽히는 칸.
    func readableKana(in scene: TripScene) -> Set<String> {
        let done = scene.steps.filter { progress(for: $0.id).completed }
        if let last = done.last { return library.readableKana(through: last) }
        guard let first = scene.steps.first else { return [] }
        return library.readableKana(before: first)
    }

    // MARK: - 읽기 규칙 카드

    func hasSeen(_ card: RuleCard) -> Bool {
        state.seenRuleCards.contains(card.id)
    }

    /// 밀린 카드 (learning-steps.md 3.8): 끝낸 자리에 속하지만 아직 보지 않은 카드. 다음 읽기 코스에 1장씩.
    func deferredCard(for course: TripCourse) -> RuleCard? {
        guard let step = course.step else { return nil }
        return library.ruleCards(step.script).first { card in
            card.stepID != step.id && !hasSeen(card) && progress(for: card.stepID).completed
        }
    }

    fileprivate func markSeen(_ card: RuleCard) {
        guard !hasSeen(card) else { return }
        var next = state
        next.seenRuleCards.append(card.id)
        commit(next)
    }

    // MARK: - 복습

    /// 이 코스를 만들 때의 진도 값.
    func context(for course: TripCourse, isReplay: Bool) -> CourseContext {
        CourseContext(
            boxes: state.boxes.filter { KanaScript.of($0.key) == course.script },
            deferredCard: isReplay ? nil : deferredCard(for: course),
            carriedKana: isReplay ? [] : state.carriedKana.filter { KanaScript.of($0) == course.script },
            isReplay: isReplay,
            listen: .bundled(enabled: soundOn)
        )
    }

    /// 장면 카드·지도의 "복습 {r}자": 이 코스를 지금 시작하면 나올 복습 문항 수 (home-map.md 1.2).
    func reviewCount(for course: TripCourse) -> Int {
        guard !isCompleted(course) else { return 0 }
        if let chapters = progress(for: course.id).chapters {
            return chapters.first { $0.kind == .review }?.total ?? 0
        }
        let context = context(for: course, isReplay: false)
        let builder = CourseBuilder(library: library)
        if let step = course.step {
            var limit = CourseBuilder.readingReviewLimit(courseID: course.id)
            if context.deferredCard != nil { limit -= CourseBuilder.deferredCardCost }
            limit -= CourseBuilder.carriedKanaCost * context.carriedKana.count
            return builder.reviewReading(course: course, step: step, boxes: context.boxes, limit: limit).count
        }
        guard let scene = library.scene(of: course) else { return 0 }
        return BoxRules.pickWriting(boxes: context.boxes, course: course.courseNumber, limit: CourseBuilder.writingReviewLimit,
                                    excluding: Set(scene.kana), isWritable: builder.isWritable,
                                    isDerived: { self.library.derivedKana[$0] != nil },
                                    learnOrder: library.learnOrder(of:)).count
    }

    /// 이 문자의 상자에 있는 글자 수 ("다시 볼 글자 n개").
    func waitingCount(_ script: KanaScript) -> Int {
        state.boxes.keys.count { KanaScript.of($0) == script }
    }

    // MARK: - 리워드

    var rewards: RewardState { state.rewards }

    /// 기리를 그릴 차림 (머리·속재료·밥·배경). 말풍선 줄, 완료 화면이 쓴다.
    var giriOutfit: GiriOutfit { GiriOutfit(state: state.rewards, catalog: rewardCatalog) }

    /// 지금 살 수 있는 아이템이 있는지.
    var canBuyAnyItem: Bool {
        !RewardRules.buyableItems(state: state.rewards, catalog: rewardCatalog).isEmpty
    }

    /// 사기: 잔액 차감, 아이템 추가, 착용을 한 번에 저장한다.
    func buy(_ item: RewardItem) -> RewardRules.PurchaseResult {
        var next = state
        let result = RewardRules.purchase(item, state: &next.rewards)
        if result == .bought { commit(next) }
        return result
    }

    func equip(_ item: RewardItem) {
        var next = state
        if RewardRules.equip(item, state: &next.rewards) { commit(next) }
    }

    func clearSlot(_ slot: RewardSlot) {
        var next = state
        RewardRules.clear(slot, state: &next.rewards)
        commit(next)
    }

    func resetOutfit() {
        var next = state
        RewardRules.resetOutfit(state: &next.rewards, catalog: rewardCatalog)
        commit(next)
    }

    /// 앱 색을 쓴다. 기본이면 nil (app-skin.md 5.3).
    func setSkin(_ skinID: String?) {
        var next = state
        RewardRules.setSkin(skinID, state: &next.rewards)
        commit(next)
    }

    /// 홈 바탕을 쓴다. nil이면 없음 (home-backdrop.md 4.3).
    func setBackdrop(_ backdropID: String?) {
        var next = state
        RewardRules.setBackdrop(backdropID, state: &next.rewards)
        commit(next)
    }

    /// 끝낸 장면 id (`paid`의 `scene/{id}`. 진도 초기화에도 남는다). 홈 바탕 열림 판단에 쓴다 (home-backdrop.md 3).
    var unlockedSceneIDs: Set<String> {
        Set(rewardCatalog.sceneSessions.map(\.sceneID).filter { state.rewards.paid.contains(RewardRules.sceneUnlockKey($0)) })
    }

    // MARK: - 쓰기 (CourseRun이 부른다)

    fileprivate func save(_ progress: CourseProgress, courseID: String) {
        guard state.courses[courseID] != progress else { return }
        var next = state
        next.courses[courseID] = progress
        commit(next)
    }

    /// 안 보고 쓰기의 힌트 열기 (docs/content/write-hint.md 4번). 엔을 쓸 때만 엔 차감과 `hintedKana` 추가를 한 번에 저장한다.
    /// 무료·이미 산 글자·엔 모자람은 저장하지 않는다.
    fileprivate func openWriteHint(_ char: String, courseID: String, pricing: WriteHintPricing,
                                   progress: inout CourseProgress) -> WriteHintOpen {
        var next = state
        var updated = progress
        let result = WriteHintRules.open(char, pricing: pricing, progress: &updated, rewards: &next.rewards)
        guard case .spent = result else { return result }
        next.courses[courseID] = updated
        progress = updated
        commit(next)
        return result
    }

    #if DEBUG
    /// 디버그 실행 인자 `-debugCoins`: 메모리 진도의 가진 엔을 정한다.
    func debugSetCoins(_ coins: Int) {
        var next = state
        next.rewards.coins = max(0, coins)
        commit(next)
    }
    #endif

    /// 코스 완료를 저장하고, 같은 저장에서 상자를 고치고 엔을 주고 아이템을 연다 (learning-steps.md 3.7, reward-system.md 6.2).
    /// 항목 진행은 비운다. - Returns: 이번 지급 결과.
    fileprivate func complete(_ course: TripCourse, progress: CourseProgress) -> RewardGrant {
        guard let scene = library.scene(of: course) else { return RewardGrant() }
        var next = state
        var done = CourseProgress()
        done.completed = true
        done.wrong = progress.wrong
        next.courses[course.id] = done
        // 장면별 틀린 글자: 코스 3개에서 채운다 (3.9).
        var wrong = next.wrongKana[scene.id] ?? []
        for char in progress.wrong + progress.guided where !wrong.contains(char) { wrong.append(char) }
        if !wrong.isEmpty || next.wrongKana[scene.id] != nil { next.wrongKana[scene.id] = wrong }
        // 카드: 이 코스의 카드와 밀린 카드를 본 것으로.
        if let step = course.step {
            for card in library.ruleCards(in: step) where !next.seenRuleCards.contains(card.id) {
                next.seenRuleCards.append(card.id)
            }
        }
        for id in progress.deferredCards where !next.seenRuleCards.contains(id) { next.seenRuleCards.append(id) }
        next.carriedKana.removeAll { progress.carriedKana.contains($0) }
        for word in progress.words where !next.shownWords.contains(word) { next.shownWords.append(word) }
        // 상자 (3.7).
        if course.isWriting {
            BoxRules.finishWriting(course: course.courseNumber, sceneOrder: scene.order, reviewed: progress.reviewKana,
                                   written: progress.newKana, guided: progress.guided, seq: &next.boxSeq, boxes: &next.boxes)
        } else {
            BoxRules.finishReading(course: course.courseNumber, sceneOrder: scene.order, reviewed: progress.reviewKana,
                                   newKana: progress.newKana.filter { library.kana($0) != nil }, wrong: progress.wrong,
                                   seq: &next.boxSeq, boxes: &next.boxes)
        }
        let grant = RewardRules.settle(completedSessions: next.completedCourseIDs, state: &next.rewards, catalog: rewardCatalog)
        commit(next)
        return grant
    }

    private func commit(_ next: ProgressState) {
        guard next != state else { return }
        state = next
        storage.save(state)
    }
}

/// 코스 하나를 진행하는 동안의 상태.
/// 처음 하는 코스는 항목마다 `ProgressStore`에 저장하고, 끝낸 코스를 다시 할 때는 메모리에만 두고 버린다 (scene-flow.md 2.5).
@Observable
final class CourseRun {
    let course: TripCourse
    let scene: TripScene
    /// 이미 끝낸 코스를 다시 하는 중인지. 진행, 완료 상태, 틀린 글자 기록, 상자, 엔을 바꾸지 않는다.
    let isReplay: Bool
    private(set) var progress: CourseProgress
    @ObservationIgnored private let store: ProgressStore
    @ObservationIgnored private let library: ContentLibrary

    init(course: TripCourse, store: ProgressStore, library: ContentLibrary = .shared) {
        self.course = course
        self.scene = library.scene(of: course)!
        self.store = store
        self.library = library
        isReplay = store.isCompleted(course)
        progress = isReplay ? CourseProgress() : store.progress(for: course.id)
        hintPricing = WriteHintRules.pricing(isReplay: isReplay, courseID: course.id, paid: store.rewards.paid)
    }

    /// 안 보고 쓰기 힌트의 값 모드. 코스를 열 때 한 번 정한다 (docs/content/write-hint.md 3.6).
    let hintPricing: WriteHintPricing

    // MARK: 힌트 보기

    /// 이 글자 힌트 버튼의 지금 상태.
    func hintOffer(_ char: String) -> WriteHintOffer {
        WriteHintRules.offer(char, pricing: hintPricing, hinted: progress.hintedKana ?? [], coins: store.rewards.coins)
    }

    /// 힌트를 연다. 엔을 쓰면 진도에 저장한다.
    func openHint(_ char: String) -> WriteHintOpen {
        store.openWriteHint(char, courseID: course.id, pricing: hintPricing, progress: &progress)
    }

    var step: TripStep? { course.step }

    /// 챕터 목록이 없으면 만들어 저장한다(처음 시작할 때 한 번, scene-flow.md 2.5).
    func prepare<R: RandomNumberGenerator>(using rng: inout R) {
        guard progress.chapters == nil else { return }
        var built = CourseBuilder(library: library).build(course, context: store.context(for: course, isReplay: isReplay), using: &rng)
        built.completed = false
        progress = built
        persist()
    }

    func prepare() {
        var rng = SystemRandomNumberGenerator()
        prepare(using: &rng)
    }

    var chapters: [CourseChapter] { progress.chapters ?? [] }
    var currentChapterIndex: Int? { progress.currentChapterIndex }

    /// 단어 읽기의 발음 표기 기준: 이 코스를 끝냈을 때 읽히는 칸.
    var readableKana: Set<String> {
        guard let step else { return library.readableKana(through: scene) }
        return library.readableKana(through: step)
    }

    // MARK: 보기만 하는 항목

    /// 지금 챕터의 지금 항목을 끝냈다. 카드면 본 것으로 진도 전체에도 저장한다.
    func finishItem(chapter index: Int) {
        guard progress.chapters?.indices.contains(index) == true else { return }
        let item = progress.chapters?[index].currentItem
        mutate { $0.chapters?[index].doneCount += 1 }
        if case .card(let id, _)? = item, let card = library.ruleCards.first(where: { $0.id == id }) {
            store.markSeen(card)
        }
    }

    // MARK: 채점 항목

    /// 지금 문항의 결과. 틀렸으면 기록할 글자를 넣고 그 챕터의 줄 끝으로 보낸다 (3.9).
    func answer(chapter index: Int, correct: Bool, wrongKana: String?) {
        mutate { p in
            if !correct, let char = wrongKana, !p.wrong.contains(char) { p.wrong.append(char) }
            p.chapters?[index].quiz?.answerCurrent(correct: correct)
        }
    }

    /// 안 보고 쓰기에서 가이드를 본 시점에 부른다. 글자를 완성하기 전에 나가도 기록이 남는다.
    func markGuideUsed(_ char: String) {
        mutate { p in
            if !p.guided.contains(char) { p.guided.append(char) }
        }
    }

    /// "지금 들을 수 없어요": 이 코스의 남은 듣기 문항을 모두 소리 없는 꼴로 바꾼다 (scene-flow.md 8.2).
    func dropListening() {
        mutate { p in
            guard let count = p.chapters?.count else { return }
            for i in 0..<count { p.chapters?[i].quiz?.dropListening() }
        }
    }

    /// 코스 완료. 처음 끝낸 코스만 저장하고 엔을 받는다.
    func complete() -> RewardGrant {
        progress.completed = true
        guard !isReplay else {
            var none = RewardGrant()
            none.balance = store.rewards.coins
            return none
        }
        return store.complete(course, progress: progress)
    }

    private func mutate(_ body: (inout CourseProgress) -> Void) {
        body(&progress)
        persist()
    }

    private func persist() {
        guard !isReplay else { return }
        store.save(progress, courseID: course.id)
    }
}

// MARK: - 연습 모드 (docs/content/practice-modes.md)

extension ProgressStore {
    /// 끝낸 읽기 코스의 기본 글자와, 본 규칙 카드까지 더한 배운 글자(L) (practice-modes.md 1번, quiz-rules.md 12.4).
    func practiceLearned(_ script: KanaScript, library: ContentLibrary = .shared) -> (basic: Set<String>, readable: Set<String>) {
        let basic = Set(library.steps(script).filter { progress(for: $0.id).completed }.flatMap(\.kana))
        let cards = library.ruleCards(script).filter(hasSeen)
        return (basic, library.readable(basic: basic, cards: cards))
    }

    /// 연습 문항을 만들 값.
    func practiceInput(_ script: KanaScript, library: ContentLibrary = .shared) -> PracticeInput {
        let learned = practiceLearned(script, library: library)
        var wrong: [Int: [String]] = [:]
        for scene in library.scenes(script) {
            if let kana = state.wrongKana[scene.id] { wrong[scene.order] = kana }
        }
        let next = library.courses(script).first { !isCompleted($0) }?.courseNumber ?? (library.courses(script).count + 1)
        return PracticeInput(
            script: script, basic: learned.basic, readable: learned.readable,
            boxes: state.boxes.filter { KanaScript.of($0.key) == script },
            courseNow: next,
            sceneWrong: wrong,
            pairLastPracticed: state.practice.pairLastPracticed,
            kanaLastPracticed: state.practice.kanaLastPracticed,
            shownWords: Set(state.shownWords)
        )
    }

    /// 연습이 열리려면 끝내야 하는 장면. 열렸으면 nil (practice-modes.md 5번).
    /// (가) 그 문자의 장면 3, (나) 히라가나 장면 3(가타카나는 가타카나 장면 하나 이상도), (다) 그 문자의 장면 8.
    func practiceLock(_ mode: PracticeMode, _ script: KanaScript, library: ContentLibrary = .shared) -> TripScene? {
        func need(_ s: KanaScript, _ order: Int) -> TripScene? {
            guard let scene = library.scenes(s).first(where: { $0.order == order }) ?? library.scenes(s).last else {
                return library.scenes.last
            }
            return isSceneCompleted(scene) ? nil : scene
        }
        switch mode {
        case .pairs: return need(script, 3)
        case .pick: return need(.hiragana, 3) ?? (script == .katakana ? need(.katakana, 1) : nil)
        case .review: return need(script, 8)
        }
    }

    func isPracticeOpen(_ mode: PracticeMode, _ script: KanaScript) -> Bool {
        practiceLock(mode, script) == nil
    }

    /// 지역 연습 칸이 열렸는지: 모드 하나라도 열림.
    func isPracticeOpen(_ script: KanaScript) -> Bool {
        PracticeMode.allCases.contains { isPracticeOpen($0, script) }
    }

    /// 지역 연습 칸이 열리려면 끝내야 하는 장면(모드 가운데 가장 먼저 열리는 것).
    func practiceUnlockScene(_ script: KanaScript, library: ContentLibrary = .shared) -> TripScene? {
        PracticeMode.allCases.compactMap { practiceLock($0, script, library: library) }
            .min { ($0.script == .hiragana ? 0 : 1, $0.order) < ($1.script == .hiragana ? 0 : 1, $1.order) }
    }

    /// 총정리 이어 하기 진행.
    func practiceReviewProgress(_ script: KanaScript) -> PracticeProgress? {
        state.practice.review[script.rawValue]
    }

    fileprivate func savePracticeReview(_ progress: PracticeProgress?, script: KanaScript) {
        var next = state
        next.practice.review[script.rawValue] = progress
        commit(next)
    }

    /// 연습을 끝냈다. 엔·아이템·코스 완료는 바꾸지 않는다 (practice-modes.md 6번).
    /// (가) 쌍, (나) 글자의 마지막 연습 시각을 남기고, (다)는 상자를 고치고 이어 하기를 지운다 (4.3).
    fileprivate func completePractice(_ mode: PracticeMode, script: KanaScript, quiz: QuizProgress, progress: PracticeProgress, now: Date) {
        var next = state
        switch mode {
        case .pairs:
            for i in stride(from: 0, to: quiz.kana.count - 1, by: 2) {
                next.practice.pairLastPracticed[quiz.kana[i] + quiz.kana[i + 1]] = now
            }
        case .pick:
            for char in quiz.kana { next.practice.kanaLastPracticed[char] = now }
        case .review:
            PracticeBuilder.updateBoxes(&next.boxes, seq: &next.boxSeq, review: quiz.review,
                                        wrong: progress.wrong, guided: progress.guided,
                                        course: library.courses(script).count + 1)
            next.practice.review[script.rawValue] = nil
        }
        commit(next)
    }
}

/// 연습 세션 하나의 진행. (가)(나)는 메모리에만 두고 나가면 버린다. (다)는 항목마다 저장해 이어 한다 (practice-modes.md 9.2).
@Observable
final class PracticeRun {
    let mode: PracticeMode
    let script: KanaScript
    private(set) var progress: PracticeProgress
    /// 시작할 때의 상자 글자 수 (완료 화면의 "다시 볼 글자").
    let waitingBefore: Int
    @ObservationIgnored private let store: ProgressStore
    @ObservationIgnored let builder: PracticeBuilder

    /// - Parameter kana: (나)에서 고른 글자. 다른 모드는 비워 둔다.
    init(mode: PracticeMode, script: KanaScript, store: ProgressStore, kana: [String] = [],
         library: ContentLibrary = .shared, listen: ListenOptions? = nil) {
        self.mode = mode
        self.script = script
        self.store = store
        waitingBefore = store.waitingCount(script)
        // 듣기는 총정리에만 (practice-modes.md 2.3, 3.3, 4.2).
        let options = listen ?? .bundled(enabled: store.soundOn && mode == .review)
        builder = PracticeBuilder(library: library, input: store.practiceInput(script, library: library), listen: options)
        if mode == .review, let saved = store.practiceReviewProgress(script), saved.quiz != nil {
            progress = saved
            return
        }
        var rng = SystemRandomNumberGenerator()
        var p = PracticeProgress()
        switch mode {
        case .pairs: p.quiz = builder.makePairs(using: &rng)
        case .pick: p.quiz = builder.makePick(kana: kana, using: &rng)
        case .review: p.quiz = builder.makeReview(using: &rng)
        }
        progress = p
        persist()
    }

    var quiz: QuizProgress? { progress.quiz }
    var wordReadable: Set<String> { builder.input.readable }
    var isFinished: Bool { progress.quiz?.isFinished ?? true }

    func dropListening() {
        mutate { p in
            p.quiz?.dropListening()
            p.quiz?.touched = true
        }
    }

    func answer(part index: Int, correct: Bool, wrongKana: String?) {
        mutate { p in
            if !correct, let char = wrongKana, !p.wrong.contains(char) { p.wrong.append(char) }
            p.quiz?.parts[index].answerCurrent(correct: correct)
            p.quiz?.touched = true
            // (다) 글자 퀴즈를 끝내면 안 보고 쓰기 글자를 글자 퀴즈에서 틀린 글자로 다시 고른다 (4.2 ③).
            if mode == .review, index == 0, p.quiz?.parts[0].isFinished == true, var quiz = p.quiz {
                var rng = SystemRandomNumberGenerator()
                builder.refreshReviewWriting(&quiz, wrong: Set(p.wrong), using: &rng)
                p.quiz = quiz
            }
        }
    }

    func markGuideUsed(_ char: String) {
        mutate { p in
            if !p.guided.contains(char) { p.guided.append(char) }
            p.quiz?.touched = true
        }
    }

    /// 다 맞혀 끝냈다. 엔은 주지 않는다.
    func complete(now: Date = Date()) {
        guard let quiz = progress.quiz, quiz.isFinished, !progress.completed else { return }
        progress.completed = true
        store.completePractice(mode, script: script, quiz: quiz, progress: progress, now: now)
    }

    private func mutate(_ body: (inout PracticeProgress) -> Void) {
        body(&progress)
        persist()
    }

    private func persist() {
        guard mode == .review, !progress.completed else { return }
        store.savePracticeReview(progress, script: script)
    }
}
