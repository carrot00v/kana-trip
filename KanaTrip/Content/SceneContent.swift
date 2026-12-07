import Foundation

/// 문자. 장면 데이터 파일 하나가 문자 하나다. 배운 글자·규칙 카드·복습 목록은 문자별로 따로 센다 (quiz-rules.md 12.4, 5.4).
enum KanaScript: String, Codable, CaseIterable, Hashable {
    case hiragana, katakana

    /// 장면 데이터 파일 이름.
    var scenesResource: String { "\(rawValue)_scenes" }

    /// 글자(칸)가 어느 문자인지. 첫 글자로 정한다. 가나가 아니면(한자 등) nil.
    static func of(_ text: String) -> KanaScript? {
        guard let scalar = text.unicodeScalars.first?.value else { return nil }
        switch scalar {
        case 0x3041...0x309F: return .hiragana
        case 0x30A0...0x30FF: return .katakana
        default: return nil
        }
    }

    /// 가타카나를 같은 소리의 히라가나로 바꾼다(ァ~ヶ → ぁ~ゖ). 가타카나가 없거나 바꿀 수 없는 글자(ー)가 있으면 nil.
    /// 소리 파일 찾기(`VoiceIndex`)와 소리 짝(`ChoiceMaker.soundPartners`)이 쓴다.
    static func hiraganaForm(of text: String) -> String? {
        var scalars = String.UnicodeScalarView()
        var changed = false
        for scalar in text.unicodeScalars {
            if (0x30A1...0x30F6).contains(scalar.value), let hira = Unicode.Scalar(scalar.value - 0x60) {
                scalars.append(hira)
                changed = true
            } else if (0x3041...0x3096).contains(scalar.value) {
                scalars.append(scalar)
            } else {
                return nil
            }
        }
        return changed ? String(scalars) : nil
    }

    /// 히라가나를 같은 소리의 가타카나로 바꾼다(ぁ~ゖ → ァ~ヶ). 다른 글자는 그대로 둔다.
    static func katakanaForm(of text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { scalar in
            (0x3041...0x3096).contains(scalar.value) ? Unicode.Scalar(scalar.value + 0x60)! : scalar
        }))
    }
}

/// 장면에 실리는 단어 하나.
struct TripWord: Decodable, Identifiable {
    struct Unit: Decodable {
        let kana: String
        let romaji: String
        /// 현지 표기대로 붙여 쓴 한자(かつ丼의 丼 등). 가르치지 않고, 배운 글자 계산에서 빠지며, 늘 발음을 위에 표기한다.
        let kanji: Bool?
        /// 장음 칸(ー). 칸 로마자는 앞 모음의 장음 기호(ō 등)이고, 읽기를 이을 때는 앞 모음을 장음 기호로 바꾼다 (quiz-rules.md 12.6 E3).
        let long: Bool?

        var isKanji: Bool { kanji == true }
        var isLong: Bool { long == true }
        /// 작은 っ·ッ 칸. 로마자는 다음 칸의 첫 자음이다.
        var isSokuon: Bool { kana == "っ" || kana == "ッ" }

        init(kana: String, romaji: String, kanji: Bool? = nil, long: Bool? = nil) {
            self.kana = kana
            self.romaji = romaji
            self.kanji = kanji
            self.long = long
        }
    }

    /// 칸 로마자를 이어 읽기를 만든다 (quiz-rules.md 12.6 E3). `long` 칸은 앞 모음을 장음 기호로 바꾸고,
    /// 작은 っ·ッ 칸은 다음 칸의 첫 글자를 쓴다(다음 칸을 바꿔 넣은 오답에서도 맞게). 히라가나 단어는 이어 붙인 것과 같다.
    static func spell(_ units: [Unit], romaji parts: [String]) -> String {
        var result = ""
        for (index, unit) in units.enumerated() {
            if unit.isLong, let last = result.last, let long = longVowel[last] {
                result.removeLast()
                result.append(long)
            } else if unit.isSokuon, index + 1 < parts.count, let next = parts[index + 1].first {
                result.append(next)
            } else {
                result += parts[index]
            }
        }
        return result
    }

    private static let longVowel: [Character: Character] = ["a": "ā", "i": "ī", "u": "ū", "e": "ē", "o": "ō"]

    let text: String
    /// 글자 하나씩의 발음. 아직 배우지 않은 글자 위에 표기할 때 쓴다.
    let units: [Unit]
    let reading: String
    let meaning: String
    /// 표기 정보 기록(寿司, 鮨로도 써요 등). 화면에는 쓰지 않는다. 그 내용은 `giri`가 맡는다 (giri-lines.md 9.3).
    let note: String?
    /// "읽기 확인" 뒤 기리가 하는 단어 설명. 40자, 2문장 이하 (giri-lines.md 3번).
    let giri: String?
    /// 단어 그림(`tools/word_art.json`의 name, 예: `tonkatsu`). 그림이 없는 단어는 nil (word-art.md 9.2).
    /// 다른 단어의 그림을 같이 쓰면 그 이름이다(ひのき → ofuro). 에셋 이름과 있는지는 `WordArt`가 정한다 (4.2).
    /// 소리는 `voice`(ContentVoice.swift).
    let art: WordArt?

    var id: String { text }

    /// 한자 칸을 뺀 가나 칸. 읽을 수 있는지와 채워진 정도는 이 칸들로만 계산한다.
    /// 탁음·반탁음 글자와 っ는 읽기 규칙 카드와 바탕 글자를 배워야 읽힌다 (`ReadingRules`).
    var kanaUnits: [Unit] { units.filter { !$0.isKanji } }

    /// 칸 로마자로 이은 읽기(장음 기호 포함). 읽기 고르기의 정답이다.
    var spelledReading: String { Self.spell(units, romaji: units.map(\.romaji)) }
}

/// 장면 안의 자리 하나(간판, 메뉴 등). 자리 하나가 읽기 코스 하나다 (PLAN.md 5번).
struct TripStep: Decodable, Identifiable, Hashable {
    /// `{장면 id}-a`, `{장면 id}-b`. 진도 저장 키이고, 보상 브랜치의 재화 지급 키도 이 값이다.
    let id: String
    let name: String
    /// 기리 대사의 {단계} 자리에 쓰는 짧은 이름 (giri-lines.md 12.1). 없으면 `name`.
    let giriName: String?
    /// 새 글자. 배우는 순서다.
    let kana: [String]
    /// 단어. 데이터 순서다.
    let words: [TripWord]
    /// 이 읽기 코스의 단어 읽기 챕터에 내는 단어의 표기(고른 순서, learning-steps.md 3.5 표). 없으면 고르기 규칙으로 계산한다.
    let readingWords: [String]?

    /// 장면 id. 데이터를 읽은 뒤 채운다.
    fileprivate(set) var sceneID = ""
    fileprivate(set) var script = KanaScript.hiragana
    /// 장면 안에서의 자리. 0이 단계 a.
    fileprivate(set) var index = 0
    /// 앱 전체에서의 순서(히라가나 1a = 0, 1b = 1, 2a = 2 … 히라가나 8b 다음이 가타카나 1a).
    /// 배운 글자를 누적할 때는 같은 문자 안에서만 비교한다.
    fileprivate(set) var globalIndex = 0

    var hasContent: Bool { !words.isEmpty }
    /// 기리 대사에 넣는 이름. 화면의 제목·버튼은 `name`을 쓴다 (giri-lines.md 12.1).
    var speechName: String { giriName ?? name }
    /// VoiceOver와 아이콘에 쓰는 단계 번호(1, 2).
    var number: Int { index + 1 }

    private enum CodingKeys: String, CodingKey {
        case id, name, giriName, kana, words, readingWords
    }

    static func == (lhs: TripStep, rhs: TripStep) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// 코스 하나 (learning-steps.md 2번). 장면마다 읽기 코스 a, 읽기 코스 b, 쓰기 코스의 3개다.
/// 진도 저장 키와 보상 지급 키가 `id`다: `{장면 id}-a`, `{장면 id}-b`, `{장면 id}-write`.
struct TripCourse: Identifiable, Hashable {
    enum Kind: Hashable {
        /// 읽기 코스: [복습] → 새 글자 → [읽기 규칙] → 글자 퀴즈 → 단어 읽기.
        case reading(TripStep)
        /// 쓰기 코스: [복습] → 따라 쓰기 → 안 보고 쓰기.
        case writing
    }

    let id: String
    let sceneID: String
    let kind: Kind
    /// 장면 안의 순서(1, 2, 3).
    let number: Int
    /// 앱 전체에서의 순서(히라가나 → 가타카나). 열리는 순서를 정한다. 히라가나 장면 8 쓰기 다음이 가타카나 장면 1 읽기 a.
    let globalIndex: Int
    let script: KanaScript
    /// 문자 안의 코스 번호 1~24 (learning-steps.md 1번). 장면 k의 읽기 a = 3k−2, 읽기 b = 3k−1, 쓰기 = 3k. 복습 기한을 이 값으로 센다.
    let courseNumber: Int

    var step: TripStep? {
        if case .reading(let step) = kind { return step }
        return nil
    }

    var isWriting: Bool { step == nil }

    static func writeID(sceneID: String) -> String { "\(sceneID)-write" }
    /// 버전 5까지 쓰기 코스 자리의 id(종합 퀴즈). 진도 옮기기에만 쓴다 (learning-steps.md 10번).
    static func legacyQuizID(sceneID: String) -> String { "\(sceneID)-quiz" }

    /// 장면 k(1부터)의 코스 번호.
    static func courseNumber(sceneOrder: Int, number: Int) -> Int { (sceneOrder - 1) * 3 + number }
}

/// 장면 하나. 단계 2개로 나뉜다.
struct TripScene: Decodable, Identifiable {
    let id: String
    /// 문자 안의 순서(1~8). 화면의 "{순서} {장면}"과 퀴즈 규칙(장면 1, 장면 5부터)이 이 값을 쓴다.
    let order: Int
    let name: String
    /// 기리 대사의 {장면} 자리에 쓰는 짧은 이름 (giri-lines.md 12.1). 없으면 `name`.
    let giriName: String?
    /// 장면 소개 한 줄 (giri-lines.md 4.1, 12.2, 20자). 지도 기리가 그 여행지의 첫 코스가 할 차례일 때 말한다 (home-map.md 2.5).
    let giriIntro: String?
    /// SF Symbols 이름. 글자 소개의 단어 카드와 큰 글자 크기의 홈에서 쓴다.
    let icon: String?
    /// 장면을 열지 (home-map.md 12.3 단계 2). false면 지도에 그리되 "준비 중". 없으면 연다(히라가나).
    let ready: Bool?
    fileprivate(set) var steps: [TripStep]
    fileprivate(set) var script = KanaScript.hiragana

    private enum CodingKeys: String, CodingKey {
        case id, order, name, giriName, giriIntro, icon, ready, steps
    }

    /// 기리 대사에 넣는 이름. 화면의 제목·버튼·장면 행·지도 띠는 `name`을 쓴다 (giri-lines.md 12.1).
    var speechName: String { giriName ?? name }

    /// 장면의 새 글자. 단계 글자를 순서대로 이은 것이다.
    var kana: [String] { steps.flatMap(\.kana) }
    var words: [TripWord] { steps.flatMap(\.words) }
    var hasContent: Bool { ready != false && steps.contains { $0.hasContent } }

    // 장면 그림(썸네일·지도 건물)은 `art` (SceneArt.swift).
}

/// 번들에 든 장면·글자 데이터. 앱이 켜질 때 한 번 읽는다.
final class ContentLibrary {
    static let shared = ContentLibrary()

    /// 히라가나 지역 이름("히라가나").
    var sectionTitle: String { title(of: .hiragana) }
    /// 모든 장면. 히라가나 1~8 → 가타카나 1~8 순서. 문자별로 보려면 `scenes(_:)`.
    let scenes: [TripScene]
    /// 모든 단계를 히라가나 1a → 1b → 2a → … → 가타카나 1a → … 순서로.
    let steps: [TripStep]
    /// 모든 코스를 1a → 1b → 1쓰기 → 2a → … 순서로(히라가나 다음 가타카나).
    let courses: [TripCourse]
    /// 장면 데이터가 있는 문자. 순서대로.
    let scripts: [KanaScript]
    private let titles: [KanaScript: String]
    /// 기본 글자(히라가나 46 + 가타카나 46)와 획. ー·ッ 같은 기호는 넣지 않는다(퀴즈의 바꿔 넣기 대상이 아니다).
    private let kanaByChar: [String: Kana]
    /// 탁음·반탁음(히라가나 25 + 가타카나 25)의 획. 기본 글자와 따로 둔다: `kana(_:)`는 기본 글자만 돌려주고,
    /// 퀴즈의 바꿔 넣기·2부 칸 고르기는 그 값을 "기본 글자인지"로 쓴다.
    private let voicedByChar: [String: Kana]
    /// 표기 기호(ー ッ)의 획. 규칙 카드 패널에서 그리기만 한다.
    private let markByChar: [String: Kana]
    /// 글자 → 그 글자를 새로 배우는 단계.
    private let stepByKana: [String: TripStep]
    /// 헷갈리는 글자 쌍 (quiz-rules.md 4.1, katakana-allocation.md 7.1). 글자 → 짝 글자들. 양방향.
    private let confusable: [String: Set<String>]
    /// 쌍마다 기리가 짚는 말 (giri-lines.md 6.2). 키는 파일 순서대로 붙인 두 글자.
    private let pairLines: [String: String]
    /// 쓰기에서 다른 글자를 쓴 것 같을 때의 말 (katakana-tips.md 5번). 키는 "써야 할 글자 + 쓴 것 같은 글자", 방향이 있다.
    private let writeHints: [String: String]
    /// 새 글자 화면의 외우는 힌트 한 줄 (`kana_read_hints.json`, kana-read-hints.md). 쓰기 포인트와 따로 둔다.
    private let readHints: [String: String]
    /// 읽기 규칙 카드. 단계 순서(히라가나 → 가타카나), 같은 단계 안에서는 `order` 순서.
    let ruleCards: [RuleCard]
    /// 파생 글자 표 (quiz-rules.md 14.2). 두 문자를 합친 것. 키가 겹치지 않는다.
    let derivedKana: [String: DerivedKana]
    private let derivedByScript: [KanaScript: [String: DerivedKana]]

    private struct PairsFile: Decodable {
        let hiragana: [[String]]
        let katakana: [[String]]?
        let giri: [String: String]?
        let writeHint: [String: String]?
    }

    private struct File: Decodable {
        let title: String
        let scenes: [TripScene]
    }

    private init() {
        let all = KanaStrokeStore.loadHiragana() + KanaStrokeStore.loadKatakana()
        kanaByChar = Dictionary(all.map { ($0.char, $0) }, uniquingKeysWith: { first, _ in first })
        let voiced = KanaStrokeStore.loadHiraganaVoiced() + KanaStrokeStore.loadKatakanaVoiced()
        voicedByChar = Dictionary(voiced.map { ($0.char, $0) }, uniquingKeysWith: { first, _ in first })
        markByChar = Dictionary(KanaStrokeStore.loadKatakanaExtras().map { ($0.char, $0) }, uniquingKeysWith: { first, _ in first })

        var scenes: [TripScene] = []
        var titles: [KanaScript: String] = [:]
        var scripts: [KanaScript] = []
        var global = 0
        for script in KanaScript.allCases {
            guard let url = Bundle.main.url(forResource: script.scenesResource, withExtension: "json") else {
                // 가타카나 데이터가 없는 빌드도 히라가나만으로 돈다.
                assert(script != .hiragana, "hiragana_scenes.json이 없음")
                continue
            }
            guard let data = try? Data(contentsOf: url), let file = try? JSONDecoder().decode(File.self, from: data) else {
                assertionFailure("\(script.scenesResource).json을 읽지 못함")
                continue
            }
            titles[script] = file.title
            scripts.append(script)
            var part = file.scenes.sorted { $0.order < $1.order }
            for s in part.indices {
                part[s].script = script
                for i in part[s].steps.indices {
                    part[s].steps[i].sceneID = part[s].id
                    part[s].steps[i].script = script
                    part[s].steps[i].index = i
                    part[s].steps[i].globalIndex = global
                    global += 1
                }
            }
            scenes += part
        }
        self.scenes = scenes
        self.titles = titles
        self.scripts = scripts
        steps = scenes.flatMap(\.steps)
        var courses: [TripCourse] = []
        for scene in scenes {
            for step in scene.steps {
                courses.append(TripCourse(id: step.id, sceneID: scene.id, kind: .reading(step), number: step.number,
                                          globalIndex: courses.count, script: scene.script,
                                          courseNumber: TripCourse.courseNumber(sceneOrder: scene.order, number: step.number)))
            }
            let number = scene.steps.count + 1
            courses.append(TripCourse(id: TripCourse.writeID(sceneID: scene.id), sceneID: scene.id, kind: .writing,
                                      number: number, globalIndex: courses.count, script: scene.script,
                                      courseNumber: TripCourse.courseNumber(sceneOrder: scene.order, number: number)))
        }
        self.courses = courses
        var byKana: [String: TripStep] = [:]
        for step in steps {
            for char in step.kana where byKana[char] == nil { byKana[char] = step }
        }
        stepByKana = byKana

        let stepIndex = Dictionary(steps.map { ($0.id, $0.globalIndex) }, uniquingKeysWith: { first, _ in first })
        let cards = ReadingRules.loadCards().filter { stepIndex[$0.stepID] != nil }
        ruleCards = cards.sorted { (stepIndex[$0.stepID]!, $0.order) < (stepIndex[$1.stepID]!, $1.order) }
        derivedByScript = ReadingRules.loadDerivedTables()
        derivedKana = derivedByScript.values.reduce(into: [:]) { merged, table in
            merged.merge(table) { first, _ in first }
        }
        assert(!derivedKana.isEmpty, "derived_kana.json을 읽지 못함")

        var pairs: [String: Set<String>] = [:]
        var lines: [String: String] = [:]
        var hints: [String: String] = [:]
        if let url = Bundle.main.url(forResource: "confusable_pairs", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let file = try? JSONDecoder().decode(PairsFile.self, from: data) {
            for pair in file.hiragana + (file.katakana ?? []) where pair.count == 2 {
                pairs[pair[0], default: []].insert(pair[1])
                pairs[pair[1], default: []].insert(pair[0])
            }
            lines = file.giri ?? [:]
            hints = file.writeHint ?? [:]
        } else {
            assertionFailure("confusable_pairs.json을 읽지 못함")
        }
        confusable = pairs
        pairLines = lines
        writeHints = hints

        struct HintsFile: Decodable { let hints: [String: String] }
        if let url = Bundle.main.url(forResource: "kana_read_hints", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let file = try? JSONDecoder().decode(HintsFile.self, from: data) {
            readHints = file.hints
        } else {
            assertionFailure("kana_read_hints.json을 읽지 못함")
            readHints = [:]
        }
    }

    /// 새 글자 화면(N1)의 외우는 힌트 한 줄. 없으면 nil.
    func readHint(_ char: String) -> String? {
        readHints[char]
    }

    /// 따라 쓰기(L2)의 쓰기 포인트. 획 데이터의 포인트(`Kana.tip`)가 있으면 그것이고,
    /// 탁음·반탁음 글자처럼 없으면 그 규칙 카드의 탁점 찍는 순서 대사다 (rule-cards.md 1.6).
    func writingTip(_ char: String) -> String? {
        if let tip = strokeKana(char)?.tip, !tip.isEmpty { return tip }
        guard let rule = derivedKana[char]?.rule, let script = KanaScript.of(char) else { return nil }
        return ruleCards(script).first { $0.rule == rule }?.giri
    }

    /// 다른 글자를 쓴 것 같을 때의 말 (`GiriSpeech.writingHint`).
    func writeHint(_ key: String) -> String? {
        writeHints[key]
    }

    /// 두 글자가 헷갈리는 쌍이면 기리가 짚는 말. 두 순서를 모두 찾는다.
    func pairLine(_ a: String, _ b: String) -> String? {
        pairLines[a + b] ?? pairLines[b + a]
    }

    /// 헷갈리는 짝 글자. 배웠는지는 보지 않는다.
    func confusablePartners(of char: String) -> Set<String> {
        confusable[char] ?? []
    }

    // MARK: - 문자

    /// 지역 이름("히라가나", "가타카나").
    func title(of script: KanaScript) -> String {
        titles[script] ?? ""
    }

    func scenes(_ script: KanaScript) -> [TripScene] {
        scenes.filter { $0.script == script }
    }

    func steps(_ script: KanaScript) -> [TripStep] {
        steps.filter { $0.script == script }
    }

    func courses(_ script: KanaScript) -> [TripCourse] {
        courses.filter { $0.script == script }
    }

    func ruleCards(_ script: KanaScript) -> [RuleCard] {
        ruleCards.filter { $0.script == script.rawValue }
    }

    /// 문자 하나의 파생 글자 표.
    func derivedKana(_ script: KanaScript) -> [String: DerivedKana] {
        derivedByScript[script] ?? [:]
    }

    // MARK: - 장면과 단계 찾기

    func scene(id: String) -> TripScene? {
        scenes.first { $0.id == id }
    }

    func scene(of step: TripStep) -> TripScene? {
        scene(id: step.sceneID)
    }

    /// 다음에 열리는 장면. 히라가나 장면 8 다음은 가타카나 장면 1이다.
    func scene(after scene: TripScene) -> TripScene? {
        guard let index = scenes.firstIndex(where: { $0.id == scene.id }), index + 1 < scenes.count else { return nil }
        return scenes[index + 1]
    }

    /// 같은 문자의 앞 장면 (종합 퀴즈 2부의 "직전 장면"). 가타카나 장면 1의 앞은 없다.
    func scene(before scene: TripScene) -> TripScene? {
        scenes.first { $0.script == scene.script && $0.order == scene.order - 1 }
    }

    func step(id: String) -> TripStep? {
        steps.first { $0.id == id }
    }

    /// 같은 장면의 다음 단계. 단계 b면 nil.
    func step(after step: TripStep) -> TripStep? {
        scene(of: step)?.steps.first { $0.index == step.index + 1 }
    }

    /// 표기로 단어를 찾는다. 두 단계에 겹치는 단어는 없다.
    func word(text: String) -> TripWord? {
        for step in steps {
            if let word = step.words.first(where: { $0.text == text }) { return word }
        }
        return nil
    }

    func course(id: String) -> TripCourse? {
        courses.first { $0.id == id }
    }

    func courses(in scene: TripScene) -> [TripCourse] {
        courses.filter { $0.sceneID == scene.id }
    }

    /// 같은 장면의 다음 코스. 쓰기 코스면 nil.
    func course(after course: TripCourse) -> TripCourse? {
        courses.first { $0.sceneID == course.sceneID && $0.number == course.number + 1 }
    }

    func scene(of course: TripCourse) -> TripScene? {
        scene(id: course.sceneID)
    }

    /// 글자를 새로 배우는 단계.
    func homeStep(of char: String) -> TripStep? {
        stepByKana[char]
    }

    // MARK: - 글자

    /// 기본 글자(46자씩)와 획. 탁음·반탁음은 nil이다(`strokeKana(_:)`).
    func kana(_ char: String) -> Kana? {
        kanaByChar[char]
    }

    /// 획 데이터가 있는 글자: 기본 글자 + 탁음·반탁음. 쓰기와 획으로 그리는 글자에 쓴다.
    func strokeKana(_ char: String) -> Kana? {
        kanaByChar[char] ?? voicedByChar[char]
    }

    /// 획으로 그릴 수 있는 글자: `strokeKana` + 표기 기호(ー ッ). 그리기 전용이다.
    func glyphKana(_ char: String) -> Kana? {
        strokeKana(char) ?? markByChar[char]
    }

    /// 단계의 새 글자를 획 데이터와 함께 돌려준다.
    func kana(for step: TripStep) -> [Kana] {
        step.kana.compactMap { kanaByChar[$0] }
    }

    /// 이 단계보다 앞 단계들(같은 문자의 앞 장면 전부 + 같은 장면의 앞 단계)의 새 글자.
    func kana(before step: TripStep) -> Set<String> {
        Set(steps.filter { $0.script == step.script && $0.globalIndex < step.globalIndex }.flatMap(\.kana))
    }

    /// 이 단계까지의 글자: 앞 단계들의 새 글자 + 이 단계의 새 글자 (scene-flow.md 4.4).
    /// 단어 읽기의 발음 표기와 목표 단어를 정할 때 쓴다. 탁음·한자는 들지 않는다.
    func kana(through step: TripStep) -> Set<String> {
        kana(before: step).union(step.kana)
    }

    /// 같은 문자에서 이 장면보다 앞 장면들의 새 글자.
    func kana(before scene: TripScene) -> Set<String> {
        Set(scenes.filter { $0.script == scene.script && $0.order < scene.order }.flatMap(\.kana))
    }

    // MARK: - 읽기 규칙 카드 (quiz-rules.md 12번)

    /// 단계에 들어가는 카드. 데이터 순서.
    func ruleCards(in step: TripStep) -> [RuleCard] {
        ruleCards.filter { $0.stepID == step.id }
    }

    /// 단어 읽기에서 이 단어가 그 단계 카드의 규칙이 처음 쓰인 단어면 그 카드 (giri-lines.md 13번, rule-cards.md 2.6).
    /// 첫 단어는 단계 단어의 데이터 순서에서 그 규칙 칸이 처음 나오는 단어다. 한 단어에 규칙 둘이 처음 나오면
    /// `order`가 앞인 카드(きっぷうりば의 っ·ぷ → っ). 단계 b 맨 앞의 다시 읽기 단어는 단계 a 단어라 들지 않는다.
    func ruleFirstCard(for word: TripWord, in step: TripStep) -> RuleCard? {
        ruleCards(in: step).sorted { $0.order < $1.order }.first { card in
            step.words.first { usesRule(card.rule, $0) }?.text == word.text
        }
    }

    /// 단어에 이 규칙으로 읽는 칸이 있는지.
    private func usesRule(_ rule: ReadingRule, _ word: TripWord) -> Bool {
        word.kanaUnits.contains { derivedKana[$0.kana]?.rule == rule }
    }

    /// 카드가 들어가는 단계.
    func step(of card: RuleCard) -> TripStep? {
        step(id: card.stepID)
    }

    /// 같은 문자에서 이 단계까지(이 단계 포함)의 카드.
    func ruleCards(through step: TripStep) -> [RuleCard] {
        ruleCards(step.script).filter { (self.step(of: $0)?.globalIndex ?? .max) <= step.globalIndex }
    }

    /// 기본 글자와 카드들로 읽히는 칸 (12.4). 카드의 문자 표로 센다(문자별로 따로).
    func readable(basic: Set<String>, cards: [RuleCard]) -> Set<String> {
        guard let script = cards.first.flatMap({ KanaScript(rawValue: $0.script) }) else { return basic }
        return ReadingRules.readable(basic: basic, rules: Set(cards.map(\.rule)), derived: derivedKana(script))
    }

    /// 이 단계를 끝냈을 때 읽히는 칸: 이 단계까지의 글자 + 이 단계까지의 카드로 읽히는 파생 글자.
    /// 진도를 보지 않는다(카드가 단계 안에 있으므로 단계를 끝낸 사용자는 카드도 봤다).
    func readableKana(through step: TripStep) -> Set<String> {
        readable(basic: kana(through: step), cards: ruleCards(through: step))
    }

    /// 이 단계를 시작할 때 읽히는 칸: 앞 단계들의 글자와 카드.
    func readableKana(before step: TripStep) -> Set<String> {
        readable(basic: kana(before: step), cards: ruleCards(step.script).filter { (self.step(of: $0)?.globalIndex ?? .max) < step.globalIndex })
    }

    /// 장면을 끝냈을 때 읽히는 칸 (종합 퀴즈의 L에 규칙 글자를 더한 것, 12.4).
    func readableKana(through scene: TripScene) -> Set<String> {
        guard let last = scene.steps.last else { return kana(before: scene) }
        return readableKana(through: last)
    }
}
