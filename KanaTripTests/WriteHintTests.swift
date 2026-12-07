import Foundation
import Testing
import UIKit
@testable import KanaTrip

// 안 보고 쓰기의 힌트 보기 (docs/content/write-hint.md, docs/design/write-hint.md).

private final class CountingStorage: ProgressStorage {
    var saved: ProgressState?
    var raw: Data?
    var saveCount = 0

    func load() -> ProgressState? {
        if let raw { return try? JSONDecoder().decode(ProgressState.self, from: raw) }
        return saved
    }

    func save(_ state: ProgressState) {
        saved = state
        saveCount += 1
    }
}

/// 힌트 보기 전 코드(2026-12-07, 0f870f1)가 실제로 저장한 진도 파일(버전 6). sushi-a·sushi-b를 끝내고
/// sushi-write의 안 보고 쓰기 3번째 문항(た)에서 가이드를 본 채 나간 상태다. `hintedKana` 키가 없다.
private let preHintSave = #"""
{"boxSeq":6,"boxes":{"い":{"box":1,"due":3,"markSeq":0,"seq":4,"wasWrong":false,"writeMark":false},"か":{"box":1,"due":3,"markSeq":0,"seq":5,"wasWrong":false,"writeMark":false},"こ":{"box":2,"due":4,"markSeq":0,"seq":3,"wasWrong":false,"writeMark":false},"し":{"box":2,"due":4,"markSeq":0,"seq":2,"wasWrong":false,"writeMark":false},"す":{"box":2,"due":4,"markSeq":0,"seq":1,"wasWrong":false,"writeMark":false},"た":{"box":1,"due":3,"markSeq":0,"seq":6,"wasWrong":false,"writeMark":false}},"carriedKana":[],"courses":{"sushi-a":{"carriedKana":[],"completed":true,"deferredCards":[],"guided":[],"newKana":[],"reviewKana":[],"words":[],"wrong":[]},"sushi-b":{"carriedKana":[],"completed":true,"deferredCards":[],"guided":[],"newKana":[],"reviewKana":[],"words":[],"wrong":[]},"sushi-write":{"carriedKana":[],"chapters":[{"doneCount":6,"items":[{"trace":{"_0":"す"}},{"trace":{"_0":"し"}},{"trace":{"_0":"こ"}},{"trace":{"_0":"い"}},{"trace":{"_0":"か"}},{"trace":{"_0":"た"}}],"kind":"trace"},{"doneCount":0,"items":[],"kind":"recall","quiz":{"done":[0,1],"items":[{"answer":"ko","id":0,"isReview":false,"kana":"こ","kind":"recallWrite","wrongs":[]},{"answer":"shi","id":1,"isReview":false,"kana":"し","kind":"recallWrite","wrongs":[]},{"answer":"ta","id":2,"isReview":false,"kana":"た","kind":"recallWrite","wrongs":[]},{"answer":"ka","id":3,"isReview":false,"kana":"か","kind":"recallWrite","wrongs":[]},{"answer":"i","id":4,"isReview":false,"kana":"い","kind":"recallWrite","wrongs":[]},{"answer":"su","id":5,"isReview":false,"kana":"す","kind":"recallWrite","wrongs":[]}],"kind":"recallWrite","missed":[2],"queue":[3,4,5,2]}}],"completed":false,"deferredCards":[],"guided":["た"],"newKana":["す","し","こ","い","か","た"],"reviewKana":[],"words":[],"wrong":["た"]}},"practice":{"kanaLastPracticed":{},"pairLastPracticed":{},"review":{}},"rewards":{"coins":200,"equipped":{"rice":"plain_rice","top":"chef_hat"},"owned":[],"paid":["sushi-a","sushi-b"],"version":2},"seenRuleCards":[],"shownWords":["すし","いか","たこ"],"soundOn":true,"version":6,"wrongKana":{}}
"""#

@Suite("힌트 보기: 저장 호환")
struct WriteHintStorageTests {
    private var library: ContentLibrary { .shared }

    /// 가장 중요: `hintedKana`가 없는 예전 파일을 읽어도 코스 진도가 그대로다 (기획 4번 "기존 저장 호환").
    @Test func preHintSaveKeepsAllProgress() throws {
        let storage = CountingStorage()
        storage.raw = Data(preHintSave.utf8)
        let store = ProgressStore(storage: storage)

        #expect(store.state.courses.count == 3)
        #expect(store.progress(for: "sushi-a").completed)
        #expect(store.progress(for: "sushi-b").completed)
        let write = store.progress(for: "sushi-write")
        #expect(!write.completed)
        #expect(write.hintedKana == nil)
        #expect(write.guided == ["た"])
        #expect(write.wrong == ["た"])
        #expect(write.newKana == ["す", "し", "こ", "い", "か", "た"])
        let chapters = try #require(write.chapters)
        #expect(chapters.map(\.kind) == [.trace, .recall])
        let recall = try #require(chapters[1].quiz)
        #expect(recall.done == [0, 1])
        #expect(recall.missed == [2])
        #expect(recall.items.compactMap(\.kana) == ["こ", "し", "た", "か", "い", "す"])
        #expect(store.isInProgress(library.course(id: "sushi-write")!))
        #expect(store.state.boxes.count == 6)
        #expect(store.state.boxes["こ"]?.box == 2)
        #expect(store.state.shownWords == ["すし", "いか", "たこ"])
        #expect(store.rewards.coins == 200)
        #expect(store.rewards.paid == ["sushi-a", "sushi-b"])

        // 이어 하면 지금 문항(か)부터다.
        let run = CourseRun(course: library.course(id: "sushi-write")!, store: store)
        #expect(!run.isReplay)
        #expect(run.chapters[1].quiz?.currentItem?.kana == "か")
    }

    /// 예전 파일의 코스 하나만 디코딩해도 된다(키가 없으면 nil).
    @Test func courseProgressWithoutHintedKanaDecodes() throws {
        let json = #"{"carriedKana":[],"completed":true,"deferredCards":[],"guided":[],"newKana":[],"reviewKana":[],"words":[],"wrong":[]}"#
        let progress = try JSONDecoder().decode(CourseProgress.self, from: Data(json.utf8))
        #expect(progress.completed)
        #expect(progress.hintedKana == nil)
    }

    /// 힌트를 산 뒤의 파일도 다시 읽힌다.
    @Test func hintedKanaRoundTrips() throws {
        var progress = CourseProgress()
        progress.hintedKana = ["ど", "こ"]
        let data = try JSONEncoder().encode(progress)
        let back = try JSONDecoder().decode(CourseProgress.self, from: data)
        #expect(back == progress)
    }
}

@Suite("힌트 보기: 값과 무료")
struct WriteHintPriceTests {
    private var library: ContentLibrary { .shared }

    @Test func priceIs30() {
        #expect(RewardRules.writeHintPrice == 30)
        #expect(WriteHintRules.price == 30)
    }

    /// 처음 하는 쓰기 코스: 30엔을 빼고 `hintedKana`에 기록, 같은 글자는 다시 무료. 엔 차감과 기록은 저장 한 번.
    @Test func paidHintSpendsOnceAndRemembersTheKana() throws {
        let storage = CountingStorage()
        storage.raw = Data(preHintSave.utf8)
        let store = ProgressStore(storage: storage)
        storage.raw = nil
        storage.saved = store.state
        let course = try #require(library.course(id: "sushi-write"))
        let run = CourseRun(course: course, store: store)
        #expect(run.hintPricing == .coins)
        #expect(run.hintOffer("か") == .price(30))

        let before = storage.saveCount
        #expect(run.openHint("か") == .spent(price: 30, balance: 170))
        #expect(storage.saveCount == before + 1)
        #expect(store.rewards.coins == 170)
        #expect(storage.saved?.rewards.coins == 170)
        #expect(storage.saved?.courses["sushi-write"]?.hintedKana == ["か"])
        #expect(run.progress.hintedKana == ["か"])
        // 지급 키에는 넣지 않는다.
        #expect(store.rewards.paid == ["sushi-a", "sushi-b"])
        // 다른 진도는 그대로.
        #expect(storage.saved?.courses["sushi-write"]?.guided == ["た"])

        // 같은 글자는 다시 무료, 저장하지 않는다.
        #expect(run.hintOffer("か") == .owned)
        #expect(run.openHint("か") == .owned)
        #expect(store.rewards.coins == 170)
        #expect(storage.saveCount == before + 1)

        // 다른 글자는 다시 30엔.
        #expect(run.hintOffer("い") == .price(30))

        // 나갔다 이어 해도 산 글자는 무료다.
        let resumed = CourseRun(course: course, store: ProgressStore(storage: storage))
        #expect(resumed.hintOffer("か") == .owned)
        #expect(resumed.hintOffer("い") == .price(30))
    }

    /// 엔 29: 열리지 않고 엔도 기록도 그대로, 저장하지 않는다.
    @Test func shortOfCoinsDoesNotOpen() throws {
        let storage = CountingStorage()
        storage.raw = Data(preHintSave.utf8)
        let store = ProgressStore(storage: storage)
        storage.raw = nil
        store.debugSetCoins(29)
        let run = CourseRun(course: try #require(library.course(id: "sushi-write")), store: store)
        #expect(run.hintOffer("か") == .short(price: 30, by: 1))
        let before = storage.saveCount
        #expect(run.openHint("か") == .notEnoughCoins(short: 1))
        #expect(store.rewards.coins == 29)
        #expect(run.progress.hintedKana == nil)
        #expect(storage.saveCount == before)

        // 순수 규칙으로도: 30이면 0이 되고, 0이면 모자람 30.
        var progress = CourseProgress()
        var rewards = RewardState()
        rewards.coins = 30
        #expect(WriteHintRules.open("ど", pricing: .coins, progress: &progress, rewards: &rewards) == .spent(price: 30, balance: 0))
        #expect(WriteHintRules.open("で", pricing: .coins, progress: &progress, rewards: &rewards) == .notEnoughCoins(short: 30))
        #expect(rewards.coins == 0)
        #expect(progress.hintedKana == ["ど"])
        // 산 글자는 엔이 0이어도 무료로 열린다.
        #expect(WriteHintRules.open("ど", pricing: .coins, progress: &progress, rewards: &rewards) == .owned)
    }

    /// 무료 판별 (기획 3.6): 연습, 다시 하는 코스(isReplay), 지급 키가 이미 있는 코스.
    @Test func freeWhereNoCoinsAreEarned() throws {
        // 연습: 늘 무료.
        #expect(WriteHintAccess.free.offer("あ") == .free)
        #expect(WriteHintAccess.free.open("あ") == .free)

        // ① 다시 하는 코스.
        let storage = CountingStorage()
        storage.raw = Data(preHintSave.utf8)
        let store = ProgressStore(storage: storage)
        storage.raw = nil
        storage.saved = store.state
        let replay = CourseRun(course: try #require(library.course(id: "sushi-a")), store: store)
        #expect(replay.isReplay)
        #expect(replay.hintPricing == .free)
        #expect(replay.hintOffer("す") == .free)
        let before = storage.saveCount
        #expect(replay.openHint("す") == .free)
        #expect(store.rewards.coins == 200)
        #expect(storage.saveCount == before)

        // ② 진도는 비었지만 지급 키가 남은 코스(진도 버전이 바뀐 경우).
        let reset = CountingStorage()
        reset.raw = Data("""
        {"version": \(ProgressState.currentVersion), "courses": {},
         "rewards": {"version": 2, "coins": 500, "paid": ["sushi-a", "sushi-b", "sushi-write"], "owned": [], "equipped": {}}}
        """.utf8)
        let resetStore = ProgressStore(storage: reset)
        reset.raw = nil
        let again = CourseRun(course: try #require(library.course(id: "sushi-write")), store: resetStore)
        #expect(!again.isReplay)
        #expect(again.hintPricing == .free)
        let count = reset.saveCount
        #expect(again.openHint("か") == .free)
        #expect(resetStore.rewards.coins == 500)
        #expect(reset.saveCount == count)
        #expect(again.progress.hintedKana == nil)

        // 판별 함수.
        #expect(WriteHintRules.pricing(isReplay: false, courseID: "sushi-write", paid: []) == .coins)
        #expect(WriteHintRules.pricing(isReplay: true, courseID: "sushi-write", paid: []) == .free)
        #expect(WriteHintRules.pricing(isReplay: false, courseID: "sushi-write", paid: ["sushi-write"]) == .free)
        #expect(WriteHintRules.pricing(isReplay: false, courseID: "sushi-write", paid: ["sushi-a"]) == .coins)
        // 무료 모드에서는 엔이 0이어도 무료.
        #expect(WriteHintRules.offer("あ", pricing: .free, hinted: [], coins: 0) == .free)
    }
}

@Suite("힌트 보기: 문구")
struct WriteHintTextTests {
    private var library: ContentLibrary { .shared }

    private var basicKana: [String] {
        (KanaStrokeStore.loadHiragana() + KanaStrokeStore.loadKatakana()).map(\.char)
    }

    private var markedKana: [(String, DerivedKana)] {
        library.derivedKana.filter { [.dakuten, .handakuten].contains($0.value.rule) }
            .sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    /// 기본 92자: 모두 힌트가 있고 새 글자 화면 문구 그대로다.
    @Test func everyBasicKanaHasItsReadHint() throws {
        #expect(basicKana.count == 92)
        for char in basicKana {
            let hint = try #require(library.recallHint(char), "\(char)")
            #expect(hint.base == library.readHint(char))
            #expect(hint.addendum == nil)
            #expect(hint.text == hint.base)
            #expect(hint.spoken == hint.base)
        }
    }

    /// 탁음·반탁음 50자: 모두 틀대로 만들어진다 (기획 3.4).
    @Test func everyMarkedKanaFollowsTheTemplate() throws {
        #expect(markedKana.count == 50)
        for (char, entry) in markedKana {
            let hint = try #require(library.recallHint(char), "\(char)")
            let base = try #require(entry.base)
            let baseRomaji = try #require(library.romaji(of: base))
            let romaji = try #require(entry.romaji)
            let mark = entry.rule == .handakuten ? "반탁점(゜)" : "탁점(゛)"
            #expect(hint.base == library.readHint(base))
            #expect(hint.addendum == "\(baseRomaji)에 \(mark)을 찍으면 \(romaji)")
            #expect(hint.text == "\(hint.base)\n\(hint.addendum!)")
            #expect(hint.spoken == "\(hint.base). \(baseRomaji)에 \(entry.rule == .handakuten ? "반탁점" : "탁점")을 찍으면 \(romaji)")
            // 단독형 기호만 쓴다.
            #expect(!hint.text.unicodeScalars.contains { $0.value == 0x3099 || $0.value == 0x309A })
        }
    }

    /// 기획 3.4의 예 그대로.
    @Test func documentedExamples() {
        #expect(library.recallHint("ど")?.text == "쫑긋 선 토(to)끼 귀와 얼굴\nto에 탁점(゛)을 찍으면 do")
        #expect(library.recallHint("ぴ")?.text == "히죽 웃는 입 모양, 히(hi)\nhi에 반탁점(゜)을 찍으면 pi")
        #expect(library.recallHint("ビ")?.text == "의자에 앉아 히히(hi) 웃는 사람\nhi에 탁점(゛)을 찍으면 bi")
        #expect(library.recallHint("ポ")?.text == "木처럼 생긴 호(ho)두나무\nho에 반탁점(゜)을 찍으면 po")
        #expect(library.recallHint("ど")?.spoken == "쫑긋 선 토(to)끼 귀와 얼굴. to에 탁점을 찍으면 do")
    }

    /// 답을 알려 주지 않는다: 142자 모두 힌트에 그 글자 자신이 없다 (설계 6.1).
    @Test func hintNeverContainsTheAnswer() throws {
        let all = basicKana + markedKana.map(\.0)
        #expect(all.count == 142)
        for char in all {
            let hint = try #require(library.recallHint(char))
            #expect(!hint.text.contains(char), "\(char): \(hint.text)")
        }
    }

    /// 쓰기에 나오는 글자(`isWritable`)는 모두 힌트가 있다. 요음 등은 만들지 않는다.
    @Test func writableKanaAlwaysHaveAHint() {
        for char in basicKana + markedKana.map(\.0) where library.isWritable(char) {
            #expect(library.recallHint(char) != nil, "\(char)")
        }
        #expect(library.recallHint("しゃ") == nil)
        #expect(library.recallHint("っ") == nil)
    }

    /// 말풍선 줄 나누기는 `\n`을 강제 줄바꿈으로 다룬다 (설계 4.5.1).
    @Test func wrapHonorsForcedBreak() {
        let font = UIFont.systemFont(ofSize: 15)
        #expect(WordWrapLabel.wrap("가 나\n다 라", width: 1000, font: font) == ["가 나", "다 라"])
        #expect(WordWrapLabel.wrap("가 나", width: 1000, font: font) == ["가 나"])
    }
}
