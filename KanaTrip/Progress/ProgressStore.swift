import Foundation
import Observation

// 진도 저장 계층. 화면 코드는 `ProgressStore`와 `SessionRun`의 메서드만 부르고,
// 실제 저장은 `ProgressStorage`가 맡는다. 나중에 동기화를 붙일 때는 `ProgressStorage` 구현을 바꾼다.

/// 세션 안의 구간. 단계 세션은 배우기 → 단어 읽기, 종합 퀴즈 세션은 퀴즈 하나다.
enum SessionPart: Int, Codable, CaseIterable {
    case learn
    case quiz
    case words
}

/// 세션 하나의 진행. 항목 단위로 저장한다 (scene-flow.md 2.5, 16번).
struct SessionProgress: Codable, Equatable {
    var completed = false
    /// 배우기에서 끝낸 글자 (단계 세션).
    var learnDone: [String] = []
    /// 단어 읽기에서 끝낸 단어 (단계 세션).
    var wordsDone: [String] = []
    /// 종합 퀴즈 진행. 퀴즈 안내(QI)에서 문항 목록을 만들어 저장한다 (quiz-rules.md 5.2).
    var quiz: QuizProgress?
    /// 이 퀴즈에서 틀린 글자(quiz-rules.md 5.3). 항목마다 저장하고, 통과할 때 장면별 틀린 글자와 복습 대기 목록에 반영한다.
    var quizWrong: [String] = []

    /// 끝내지 않은 세션을 하다가 나갔는지.
    var isStarted: Bool { !completed && (!learnDone.isEmpty || quiz?.touched == true || !wordsDone.isEmpty) }

    /// 배우기에서 끝낸 글자. 끝낸 규칙 카드 키(`rule:…`)는 뺀다.
    var learnedChars: [String] { learnDone.filter { !$0.hasPrefix(RuleCard.itemKeyPrefix) } }
}

struct ProgressState: Codable, Equatable {
    /// 저장 형식 버전. 장면 id나 글자 배정, 진도 단위가 바뀌어 예전 진도가 맞지 않게 되면 올린다.
    /// 1: 장면 1이 공항(よ う こ そ く)이던 때. 2: 장면 1이 밥집 간판(す し と ん か つ).
    /// 3: 장면 2~8 재배정, 옛 밥집(eatery) 장면을 빼고 이자카야(izakaya) 추가.
    /// 4: 흐름 개편안 B. 장면 8개 × 세션 3개(단계 a, 단계 b, 종합 퀴즈), 진도를 세션 id(`sushi-a`, `sushi-quiz`) 단위로 저장.
    /// 5: 종합 퀴즈 3부(문항 목록 저장)와 복습 대기 목록(quiz-rules.md 5.4).
    static let currentVersion = 5

    var version = ProgressState.currentVersion
    /// 기본값은 켜짐. 저장된 값이 있으면 그 값을 따른다.
    var soundOn = true
    /// 세션 id → 진행.
    var sessions: [String: SessionProgress] = [:]
    /// 장면 id → 그 장면 종합 퀴즈에서 틀린 글자. 퀴즈를 처음 통과할 때 확정한다.
    var wrongKana: [String: [String]] = [:]
    /// 복습 대기 목록: 글자 → 들어온 장면 번호 (quiz-rules.md 5.4). 히라가나만 있다.
    var reviewQueue: [String: Int] = [:]
    /// 본 읽기 규칙 카드 id (quiz-rules.md 14.6). 규칙 글자를 배운 글자로 셀지와 밀린 카드(12.2)에 쓴다.
    /// 카드가 생기기 전의 진도(버전 5)를 그대로 읽어야 하므로 버전을 올리지 않고 없으면 빈 목록으로 읽는다.
    var seenRuleCards: [String] = []
    /// 엔과 아이템 (docs/content/reward-system.md 7번). 버전이 바뀌어 진도를 비워도 남긴다.
    var rewards = RewardState()
    /// 연습 모드의 기록과 총정리 이어 하기 (practice-modes.md 9.2). 없던 진도는 빈 값으로 읽는다(버전을 올리지 않는다).
    var practice = PracticeState()

    init() {}

    private enum CodingKeys: String, CodingKey {
        case version, soundOn, sessions, wrongKana, reviewQueue, seenRuleCards, rewards, practice
    }

    /// 키마다 따로 읽는다. 예전 형식(버전 3 이하, `scenes` 키)도 소리 설정과 엔·아이템은 읽고 진도만 비운다.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decodeIfPresent(Int.self, forKey: .version)) ?? 0
        soundOn = (try? c.decodeIfPresent(Bool.self, forKey: .soundOn)) ?? true
        rewards = (try? c.decodeIfPresent(RewardState.self, forKey: .rewards)) ?? RewardState()
        wrongKana = (try? c.decodeIfPresent([String: [String]].self, forKey: .wrongKana)) ?? [:]
        reviewQueue = (try? c.decodeIfPresent([String: Int].self, forKey: .reviewQueue)) ?? [:]
        seenRuleCards = (try? c.decodeIfPresent([String].self, forKey: .seenRuleCards)) ?? []
        practice = (try? c.decodeIfPresent(PracticeState.self, forKey: .practice)) ?? PracticeState()
        if let sessions = try? c.decodeIfPresent([String: SessionProgress].self, forKey: .sessions) {
            self.sessions = sessions
        } else {
            sessions = [:]
            version = 0
        }
    }

    var completedSessionIDs: Set<String> {
        Set(sessions.filter(\.value.completed).keys)
    }
}

/// 연습 모드의 저장 상태 (practice-modes.md 9.2). 엔과 이어지지 않는다.
struct PracticeState: Codable, Equatable {
    /// 쌍 키(쌍 표 순서로 두 글자를 이은 것) → 마지막으로 끝낸 시각. (가)의 2.2 세 번째 키.
    var pairLastPracticed: [String: Date] = [:]
    /// 글자 → 마지막으로 끝낸 시각. (나)의 3.2 세 번째 키.
    var kanaLastPracticed: [String: Date] = [:]
    /// (다) 총정리의 이어 하기: 문자(`hiragana`, `katakana`) → 진행. 통과하면 지운다.
    var review: [String: SessionProgress] = [:]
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
        let sceneSessions = { (script: KanaScript) in
            library.scenes(script).map { scene in (sceneID: scene.id, sessionIDs: library.sessions(in: scene).map(\.id)) }
        }
        let catalog = rewardCatalog ?? .bundled(hiraganaScenes: sceneSessions(.hiragana), katakanaScenes: sceneSessions(.katakana))
        self.rewardCatalog = catalog
        let loaded = storage.load()
        var state = Self.migrated(loaded)
        // 옛 색 저장(equipped["background"] = 아이템 id)을 `skin`(색 id)으로 옮긴다. sanitized 전에 (app-skin.md 개정 2).
        skins.migrateSkin(&state.rewards)
        // 완료했는데 지급하지 않은 지점에 지급하고, 목록에 없는 아이템과 옛 슬롯 키를 버린다 (reward-system.md 6.2, 6.4).
        _ = RewardRules.settle(completedSessions: state.completedSessionIDs, state: &state.rewards, catalog: catalog)
        state.rewards = RewardRules.sanitized(state.rewards, catalog: catalog)
        self.state = state
        if loaded != state { storage.save(state) }
    }

    /// 버전이 다른 진도는 비우고 새로 시작한다. 공개 전이라 옮겨 담지 않는다.
    /// 소리 설정과 엔·아이템은 남긴다 (reward-system.md 6.3). 비운 결과는 바로 저장해 예전 장면 id가 남지 않게 한다.
    private static func migrated(_ loaded: ProgressState?) -> ProgressState {
        guard let loaded else { return ProgressState() }
        guard loaded.version != ProgressState.currentVersion else { return loaded }
        var fresh = ProgressState()
        fresh.soundOn = loaded.soundOn
        fresh.seenRuleCards = loaded.seenRuleCards
        fresh.rewards = loaded.rewards
        return fresh
    }

    // MARK: - 설정

    var soundOn: Bool {
        get { state.soundOn }
        set {
            state.soundOn = newValue
            storage.save(state)
        }
    }

    // MARK: - 조회

    func progress(for sessionID: String) -> SessionProgress {
        state.sessions[sessionID] ?? SessionProgress()
    }

    func isCompleted(_ session: TripSession) -> Bool {
        progress(for: session.id).completed
    }

    func isCompleted(_ step: TripStep) -> Bool {
        progress(for: step.id).completed
    }

    func isInProgress(_ session: TripSession) -> Bool {
        progress(for: session.id).isStarted
    }

    func completedSessionCount(_ scene: TripScene) -> Int {
        library.sessions(in: scene).count { isCompleted($0) }
    }

    /// 장면 완료 = 종합 퀴즈까지 세션 3개를 모두 끝냄.
    func isSceneCompleted(_ scene: TripScene) -> Bool {
        let sessions = library.sessions(in: scene)
        return !sessions.isEmpty && sessions.allSatisfy(isCompleted)
    }

    /// 세션은 1a → 1b → 1퀴즈 → 2a … 순서로 하나씩 열린다.
    func isUnlocked(_ session: TripSession) -> Bool {
        guard let previous = library.sessions.last(where: { $0.globalIndex < session.globalIndex }) else { return true }
        return isCompleted(previous)
    }

    func isSceneUnlocked(_ scene: TripScene) -> Bool {
        guard let first = library.sessions(in: scene).first else { return false }
        return isUnlocked(first)
    }

    /// 장면에서 다음에 할 세션. 모두 끝냈거나 잠겨 있으면 nil.
    func nextSession(in scene: TripScene) -> TripSession? {
        guard let session = library.sessions(in: scene).first(where: { !isCompleted($0) }), isUnlocked(session) else { return nil }
        return session
    }

    func wrongKana(sceneID: String) -> [String] {
        state.wrongKana[sceneID] ?? []
    }

    /// 배운 글자 (scene-flow.md 4.4): 앞 장면들의 새 글자 전부 + 이 장면에서 배우기를 끝낸 단계의 글자 전부
    /// + 배우기 도중인 단계의 끝낸 글자. 끝낸 세션을 다시 하는 동안에도 줄지 않는다(다시 하는 진행은 저장하지 않으므로).
    func learnedKana(in scene: TripScene) -> Set<String> {
        var learned = library.kana(before: scene)
        for step in scene.steps {
            let p = progress(for: step.id)
            if p.completed || Set(step.kana).isSubset(of: p.learnDone) {
                learned.formUnion(step.kana)
            } else {
                learned.formUnion(p.learnedChars)
            }
        }
        // 규칙 글자: 같은 문자에서 이 장면까지의 카드 가운데 본 카드와 바탕 글자로 읽히는 칸 (quiz-rules.md 12.4).
        guard let last = scene.steps.last else { return learned }
        let cards = library.ruleCards(through: last).filter(hasSeen)
        return library.readable(basic: learned, cards: cards)
    }

    // MARK: - 읽기 규칙 카드

    func hasSeen(_ card: RuleCard) -> Bool {
        state.seenRuleCards.contains(card.id)
    }

    /// 밀린 카드 (quiz-rules.md 12.2, hiragana-allocation.md 11.9): 끝낸 단계에 들어 있지만 아직 보지 않은 카드. 단계 순서.
    /// 그 단계를 지금 하는 세션이면(다시 하기) 카드는 제자리에 나오므로 뺀다.
    func pendingRuleCards(for session: TripSession) -> [RuleCard] {
        library.ruleCards.filter { card in
            card.stepID != session.id && !hasSeen(card) && progress(for: card.stepID).completed
        }
    }

    /// 카드를 본 것으로 저장한다. 다시 하기에서 본 카드도 저장한다(본 사실은 진행과 따로 남는다).
    fileprivate func markSeen(_ card: RuleCard) {
        guard !hasSeen(card) else { return }
        var next = state
        next.seenRuleCards.append(card.id)
        commit(next)
    }

    /// 종합 퀴즈에 섞을 복습 글자(R): 복습 대기 목록에서 앞 장면에서 들어온 글자를 오래 기다린 순서로 최대 2자 (quiz-rules.md 5.4, 13.5).
    /// 대기 목록은 하나의 사전이지만 문자별로 따로 본다(quiz-rules.md 5.4): 이 장면 문자의 글자만 고른다.
    func reviewKana(for scene: TripScene) -> [String] {
        let sameScript = state.reviewQueue.filter { KanaScript.of($0.key) == scene.script }
        return ReviewQueue.pick(from: sameScript, sceneOrder: scene.order, learnOrder: library.learnOrder(of:))
    }

    /// 장면 진입의 퀴즈 행에 쓰는 문항 정보: 단어 문항 수와 복습 글자 수. 통과한 퀴즈는 다시 할 때처럼 복습 없이 센다.
    func quizSummary(for scene: TripScene) -> (words: Int, review: Int) {
        let quizID = TripSession.quizID(sceneID: scene.id)
        if let quiz = progress(for: quizID).quiz, !progress(for: quizID).completed {
            return (quiz.parts.first { $0.kind == .wordReading }?.items.count ?? 0, quiz.review.count)
        }
        let review = progress(for: quizID).completed ? [] : reviewKana(for: scene)
        return (QuizBuilder(library: library, scene: scene, review: review).selectedWords().count, review.count)
    }

    // MARK: - 리워드

    var rewards: RewardState { state.rewards }

    /// 기리를 그릴 차림 (머리·속재료·밥·배경). 말풍선 줄, 완료 화면이 쓴다.
    var giriOutfit: GiriOutfit { GiriOutfit(state: state.rewards, catalog: rewardCatalog) }

    /// 지금 살 수 있는 아이템이 있는지. 홈의 기리 행과 장면 완료의 "기리 꾸미기"에 쓴다.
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

    // MARK: - 쓰기 (SessionRun이 부른다)

    fileprivate func save(_ progress: SessionProgress, sessionID: String) {
        guard state.sessions[sessionID] != progress else { return }
        var next = state
        next.sessions[sessionID] = progress
        commit(next)
    }

    /// 세션 완료를 저장하고, 같은 저장에서 엔을 주고 아이템을 연다 (reward-system.md 6.2).
    /// 재화 지급 키는 세션 id(`sushi-a`, `sushi-b`, `sushi-quiz`)다. 항목 진행은 비우고 틀린 글자만 남긴다.
    /// 종합 퀴즈면 장면별 틀린 글자를 확정하고 복습 대기 목록을 고친다 (quiz-rules.md 5.4).
    /// - Returns: 이번 지급 결과. 처음 끝낸 세션이 아니면 받은 엔이 0이다.
    fileprivate func complete(_ session: TripSession, progress: SessionProgress) -> RewardGrant {
        var next = state
        var done = SessionProgress()
        done.completed = true
        done.quizWrong = progress.quizWrong
        next.sessions[session.id] = done
        // 단계를 끝냈으면 그 단계의 카드도 봤다(카드는 배우기 안에 있다).
        if let step = session.step {
            for card in library.ruleCards(in: step) where !next.seenRuleCards.contains(card.id) {
                next.seenRuleCards.append(card.id)
            }
        }
        if session.isQuiz, let scene = library.scene(of: session) {
            next.wrongKana[scene.id] = progress.quizWrong
            ReviewQueue.update(&next.reviewQueue, review: progress.quiz?.review ?? [],
                               wrong: progress.quizWrong, sceneOrder: scene.order)
        }
        let grant = RewardRules.settle(completedSessions: next.completedSessionIDs, state: &next.rewards, catalog: rewardCatalog)
        commit(next)
        return grant
    }

    private func commit(_ next: ProgressState) {
        guard next != state else { return }
        state = next
        storage.save(state)
    }
}

/// 세션 하나를 진행하는 동안의 상태.
/// 처음 하는 세션은 항목마다 `ProgressStore`에 저장하고, 끝낸 세션을 다시 할 때는 메모리에만 두고 버린다 (scene-flow.md 2.5, 17번 결정 6).
@Observable
final class SessionRun {
    let session: TripSession
    let scene: TripScene
    /// 이미 끝낸 세션을 다시 하는 중인지. 진행, 완료 상태, 틀린 글자 기록, 엔을 바꾸지 않는다.
    let isReplay: Bool
    private(set) var progress: SessionProgress
    /// 밀린 규칙 카드 (quiz-rules.md 12.2). 세션을 시작할 때 정해 진행 표시의 분모가 바뀌지 않게 한다.
    let pendingCards: [RuleCard]
    /// 본 카드. 저장된 값을 화면이 관찰할 수 있게 여기에도 둔다.
    private(set) var seenCards: Set<String>
    @ObservationIgnored private let store: ProgressStore
    @ObservationIgnored private let library: ContentLibrary

    init(session: TripSession, store: ProgressStore, library: ContentLibrary = .shared) {
        self.session = session
        self.scene = library.scene(of: session)!
        self.store = store
        self.library = library
        isReplay = store.isCompleted(session)
        progress = isReplay ? SessionProgress() : store.progress(for: session.id)
        pendingCards = store.pendingRuleCards(for: session)
        seenCards = Set(store.state.seenRuleCards)
    }

    var step: TripStep? { session.step }

    // MARK: 배우기 항목

    /// 배우기 구간의 항목 하나: 글자(L1 → L2 ×2) 또는 읽기 규칙 카드.
    enum LearnItem: Hashable {
        case kana(String)
        /// `pending`이면 밀린 카드(끝낸 단계의 카드를 세션 맨 앞에서 한 번).
        case card(RuleCard, pending: Bool)

        var card: RuleCard? {
            if case .card(let card, _) = self { return card }
            return nil
        }
    }

    /// 배우기 항목 순서: 밀린 카드 → 새 글자 → 이 단계의 카드 (quiz-rules.md 12.2).
    /// 종합 퀴즈 세션은 밀린 카드만 있다.
    var learnItems: [LearnItem] {
        let pending = pendingCards.map { LearnItem.card($0, pending: true) }
        guard let step else { return pending }
        return pending + step.kana.map(LearnItem.kana) + library.ruleCards(in: step).map { .card($0, pending: false) }
    }

    func isDone(_ item: LearnItem) -> Bool {
        switch item {
        case .kana(let char): progress.learnDone.contains(char)
        case .card(let card, let pending): pending ? seenCards.contains(card.id) : progress.learnDone.contains(card.itemKey)
        }
    }

    /// 아직 끝내지 않은 첫 배우기 항목.
    var currentLearnItem: LearnItem? {
        learnItems.first { !isDone($0) }
    }

    /// 카드를 끝냈다. 이 단계의 카드는 세션 진행에, 본 사실은 진도 전체에 저장한다.
    func markCardDone(_ item: LearnItem) {
        guard case .card(let card, let pending) = item else { return }
        if !pending {
            mutate { p in
                if !p.learnDone.contains(card.itemKey) { p.learnDone.append(card.itemKey) }
            }
        }
        seenCards.insert(card.id)
        store.markSeen(card)
    }

    /// 단어 읽기(W)의 발음 표기 기준: 이 단계까지의 글자와 본 카드로 읽히는 칸.
    var readableKana: Set<String> {
        guard let step else { return library.readableKana(through: scene) }
        return library.readable(basic: library.kana(through: step),
                                cards: library.ruleCards(through: step).filter { seenCards.contains($0.id) })
    }

    // MARK: 다시 들어갈 자리 (scene-flow.md 2.5 표)

    enum Entry {
        case learn, words, quizIntro, quiz
    }

    var entry: Entry {
        guard step != nil else {
            return progress.quiz?.touched == true ? .quiz : .quizIntro
        }
        return currentLearnItem == nil ? .words : .learn
    }

    /// 복습 글자(R).
    var reviewKana: [String] { progress.quiz?.review ?? [] }

    /// 단계 b 단어 읽기 맨 앞에 다시 읽는 단계 a의 단어: 단계 a 단어의 데이터 순서 첫 단어 (quiz-rules.md 9.2).
    var rereadWord: TripWord? {
        guard let step, step.index > 0 else { return nil }
        return scene.steps.first?.words.first
    }

    /// 단어 읽기 순서: (단계 b는 앞 단계 다시 읽기 단어) → 목표 단어(데이터 순서) → 못 읽는 단어(데이터 순서) (scene-flow.md 10번).
    var orderedWords: [TripWord] {
        guard let step else { return [] }
        let groups = library.wordGroups(for: step)
        return (rereadWord.map { [$0] } ?? []) + groups.goal + groups.rest
    }

    // MARK: 배우기

    func markLearnDone(_ char: String) {
        mutate { p in
            if !p.learnDone.contains(char) { p.learnDone.append(char) }
        }
    }

    // MARK: 종합 퀴즈

    /// 퀴즈 문항 목록을 만들어 저장한다. 복습 글자는 이때 고른다. 끝낸 퀴즈를 다시 하면 복습 글자 없이 만든다 (quiz-rules.md 5.2).
    func prepareQuiz() {
        guard step == nil, progress.quiz == nil else { return }
        let review = isReplay ? [] : store.reviewKana(for: scene)
        // 발음 소리가 꺼져 있으면 듣기 문항을 만들지 않는다 (quiz-rules.md 13.6).
        let quiz = library.makeQuiz(for: scene, review: review, soundOn: store.soundOn)
        mutate { $0.quiz = quiz }
    }

    /// "지금 들을 수 없어요": 지금 문항과 남은 듣기 문항을 모두 소리 없는 꼴로 바꿔 저장한다.
    /// 틀린 것으로 기록하지 않고, 지금 문항은 바뀐 꼴로 그대로 이어서 푼다 (quiz-rules.md 13.6).
    func dropListening() {
        mutate { p in
            p.quiz?.dropListening()
            p.quiz?.touched = true
        }
    }

    /// 지금 문항의 결과. 틀렸으면 기록할 글자(quiz-rules.md 5.3)를 틀린 글자에 넣고 그 부의 줄 끝으로 보낸다.
    func answerCurrent(correct: Bool, wrongKana: String?) {
        mutate { p in
            if !correct, let char = wrongKana, !p.quizWrong.contains(char) { p.quizWrong.append(char) }
            p.quiz?.answerCurrent(correct: correct)
        }
    }

    /// 기억으로 쓰기에서 가이드를 본 시점에 부른다. 글자를 완성하기 전에 나가도 기록이 남는다.
    func markGuideUsed(_ char: String) {
        mutate { p in
            if !p.quizWrong.contains(char) { p.quizWrong.append(char) }
            p.quiz?.touched = true
        }
    }

    // MARK: 단어 읽기

    func markWordDone(_ text: String) {
        mutate { p in
            if !p.wordsDone.contains(text) { p.wordsDone.append(text) }
        }
    }

    /// 세션 완료. 처음 끝낸 세션만 저장하고 엔을 받는다.
    func complete() -> RewardGrant {
        progress.completed = true
        guard !isReplay else {
            var none = RewardGrant()
            none.balance = store.rewards.coins
            return none
        }
        return store.complete(session, progress: progress)
    }

    // MARK: 저장

    private func mutate(_ body: (inout SessionProgress) -> Void) {
        body(&progress)
        persist()
    }

    private func persist() {
        guard !isReplay else { return }
        store.save(progress, sessionID: session.id)
    }
}

// MARK: - 연습 모드 (docs/content/practice-modes.md)

extension ProgressStore {
    /// 끝낸 단계의 기본 글자와, 본 규칙 카드까지 더한 배운 글자(L) (practice-modes.md 1번, quiz-rules.md 12.4).
    func practiceLearned(_ script: KanaScript, library: ContentLibrary = .shared) -> (basic: Set<String>, readable: Set<String>) {
        let basic = Set(library.steps(script).filter { progress(for: $0.id).completed }.flatMap(\.kana))
        let cards = library.ruleCards(script).filter(hasSeen)
        return (basic, library.readable(basic: basic, cards: cards))
    }

    /// 연습 문항을 만들 값.
    func practiceInput(_ script: KanaScript, library: ContentLibrary = .shared) -> PracticeInput {
        let learned = practiceLearned(script, library: library)
        var wrong: [Int: [String]] = [:]
        var used: Set<String> = []
        for scene in library.scenes(script) {
            if let kana = state.wrongKana[scene.id] { wrong[scene.order] = kana }
            // 종합 퀴즈 2부에 나온 단어: 통과한 퀴즈의 문항 목록은 남지 않으므로 복습 없이 만든 단어로 센다.
            if progress(for: TripSession.quizID(sceneID: scene.id)).completed {
                used.formUnion(QuizBuilder(library: library, scene: scene, review: []).selectedWords().map(\.text))
            }
        }
        return PracticeInput(
            script: script, basic: learned.basic, readable: learned.readable,
            reviewQueue: state.reviewQueue.filter { KanaScript.of($0.key) == script },
            sceneWrong: wrong,
            pairLastPracticed: state.practice.pairLastPracticed,
            kanaLastPracticed: state.practice.kanaLastPracticed,
            quizWordsUsed: used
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

    /// 이 문자의 복습 대기 목록 크기 ("다시 볼 글자 n개").
    func waitingCount(_ script: KanaScript) -> Int {
        state.reviewQueue.keys.count { KanaScript.of($0) == script }
    }

    /// 총정리 이어 하기 진행.
    func practiceReviewProgress(_ script: KanaScript) -> SessionProgress? {
        state.practice.review[script.rawValue]
    }

    fileprivate func savePracticeReview(_ progress: SessionProgress?, script: KanaScript) {
        var next = state
        next.practice.review[script.rawValue] = progress
        commit(next)
    }

    /// 연습을 끝냈다. 엔·아이템·세션 완료는 바꾸지 않는다 (practice-modes.md 6번).
    /// (가) 쌍, (나) 글자의 마지막 연습 시각을 남기고, (다)는 복습 대기 목록을 고치고 이어 하기를 지운다 (4.3).
    fileprivate func completePractice(_ mode: PracticeMode, script: KanaScript, quiz: QuizProgress, wrong: [String], now: Date) {
        var next = state
        switch mode {
        case .pairs:
            for i in stride(from: 0, to: quiz.kana.count - 1, by: 2) {
                next.practice.pairLastPracticed[quiz.kana[i] + quiz.kana[i + 1]] = now
            }
        case .pick:
            for char in quiz.kana { next.practice.kanaLastPracticed[char] = now }
        case .review:
            PracticeBuilder.updateQueue(&next.reviewQueue, review: quiz.review, wrong: wrong)
            next.practice.review[script.rawValue] = nil
        }
        commit(next)
    }
}

/// 퀴즈 화면(`QuizSessionView`)이 쓰는 진행. 종합 퀴즈(`SessionRun`)와 연습(`PracticeRun`)이 같은 화면을 쓴다.
protocol QuizRunning: AnyObject {
    var quiz: QuizProgress? { get }
    /// 단어 문항의 발음 표기 기준(배운 글자).
    var wordReadable: Set<String> { get }
    func dropListening()
    func answerCurrent(correct: Bool, wrongKana: String?)
    func markGuideUsed(_ char: String)
}

extension SessionRun: QuizRunning {
    var quiz: QuizProgress? { progress.quiz }
    var wordReadable: Set<String> { QuizBuilder.readable(through: scene, library: .shared) }
}

/// 연습 세션 하나의 진행. (가)(나)는 메모리에만 두고 나가면 버린다. (다)는 항목마다 저장해 이어 한다 (practice-modes.md 9.2).
@Observable
final class PracticeRun: QuizRunning {
    let mode: PracticeMode
    let script: KanaScript
    private(set) var progress: SessionProgress
    /// 시작할 때의 복습 대기 목록 크기 (완료 화면의 "다시 볼 글자").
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
        var p = SessionProgress()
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

    func answerCurrent(correct: Bool, wrongKana: String?) {
        let before = progress.quiz?.currentPartIndex
        mutate { p in
            if !correct, let char = wrongKana, !p.quizWrong.contains(char) { p.quizWrong.append(char) }
            p.quiz?.answerCurrent(correct: correct)
            // (다) 1부를 끝내면 3부의 쓰기 글자를 1부에서 틀린 글자로 다시 고른다 (4.2 3부 ②).
            if mode == .review, before == 0, p.quiz?.currentPartIndex != 0, var quiz = p.quiz {
                var rng = SystemRandomNumberGenerator()
                builder.refreshReviewWriting(&quiz, wrong: Set(p.quizWrong), using: &rng)
                p.quiz = quiz
            }
        }
    }

    func markGuideUsed(_ char: String) {
        mutate { p in
            if !p.quizWrong.contains(char) { p.quizWrong.append(char) }
            p.quiz?.touched = true
        }
    }

    /// 다 맞혀 끝냈다. 엔은 주지 않는다.
    func complete(now: Date = Date()) {
        guard let quiz = progress.quiz, quiz.isFinished, !progress.completed else { return }
        progress.completed = true
        store.completePractice(mode, script: script, quiz: quiz, wrong: progress.quizWrong, now: now)
    }

    private func mutate(_ body: (inout SessionProgress) -> Void) {
        body(&progress)
        persist()
    }

    private func persist() {
        guard mode == .review, !progress.completed else { return }
        store.savePracticeReview(progress, script: script)
    }
}
