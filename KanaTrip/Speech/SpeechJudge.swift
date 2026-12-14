// 말하기 시험은 시험용 메뉴의 한 항목이라 같은 플래그 뒤에 둔다(App/TestBuild.swift). 프로덕션 바이너리에는 들어가지 않는다.
#if DEBUG || TESTFLIGHT_MENU
import Foundation

/// 말하기 시험(개발용 스파이크)의 판정: 음성 인식 결과가 목표 단어로 들렸는지.
/// 화면·인식기와 떼어 둔 순수 함수다(Foundation만 쓴다). 학습 흐름에는 아직 쓰지 않는다.
///
/// 비교는 "읽기"로 한다. 인식 결과는 寿司처럼 한자가 섞여 오므로 둘 다 같은 규칙으로 히라가나 읽기로 바꾼 뒤 같은지 본다.
///
/// 정규화 규칙 (`normalize`)
/// 1. 한자가 든 낱말은 `CFStringTokenizer`(ja)의 로마자 읽기를 히라가나로 바꾼다(寿司 → sushi → すし).
///    가나만 있는 낱말은 그대로 쓴다(로마자를 거치면 ン 뒤 모음 같은 곳이 흔들릴 수 있어서).
///    로마자·숫자만 있는 낱말(Coffee, 2)은 버린다. 가나로 바꾼 것을 맞힌 것으로 치지 않는다.
/// 2. 가타카나 → 히라가나(ァ~ヶ, ヴ 포함).
/// 3. 히라가나와 ー 밖의 글자(공백, 구두점, 기호)는 지운다.
/// 4. 장음 기호 ー는 앞 글자의 모음으로 바꾼다(コーヒー → こおひい, ラーメン → らあめん). 맨 앞의 ー는 지운다.
/// 5. 소리는 같고 표기만 다른 것을 맞춘다.
///    - お단 + う → お단 + お (ほうじ → ほおじ: ホージ茶로 받아 적어도 ほうじ茶와 같다)
///    - え단 + い → え단 + え (きれい → きれえ)
///    - を → お, ぢ → じ, づ → ず
/// 모음 길이 자체(おばさん/おばあさん, すし/すうし)는 지우지 않는다. 다른 단어가 되는 차이라서다.
/// 촉음(っ)과 요음 작은 글자(ゃゅょ, ぁぃぅぇぉ)도 그대로 둔다.
enum SpeechJudge {

    /// 시도 하나의 판정.
    struct Verdict: Equatable {
        /// 목표 단어의 정규화된 읽기.
        let target: String
        /// 후보마다 정규화한 읽기(인식기가 준 순서 그대로, 첫째가 최상위).
        let candidates: [String]
        /// 최상위 후보만으로 맞았는지.
        let topMatch: Bool
        /// 후보 중 하나라도 맞았는지.
        let anyMatch: Bool
        /// 맞은 후보의 순번(0부터). 없으면 nil.
        let matchIndex: Int?
    }

    /// `candidates`: 인식기의 대안 전사(최상위가 처음). `target`: 목표 단어의 읽기(가나, 한자 섞여도 됨).
    static func judge(candidates: [String], target: String) -> Verdict {
        let goal = normalize(target)
        let readings = candidates.map(normalize)
        let index = goal.isEmpty ? nil : readings.firstIndex(of: goal)
        return Verdict(target: goal, candidates: readings,
                       topMatch: index == 0, anyMatch: index != nil, matchIndex: index)
    }

    /// 문자열을 비교용 히라가나 읽기로 바꾼다. 규칙은 이 파일 맨 위 주석.
    static func normalize(_ text: String) -> String {
        let kana = reading(of: text)
        let hira = String(String.UnicodeScalarView(kana.unicodeScalars.map(toHiragana)))
        let kept = hira.filter { $0 == longMark || isHiragana($0) }
        return foldSpelling(expandLongMarks(kept))
    }

    // MARK: 1. 읽기

    /// 한자가 든 낱말만 토크나이저의 로마자 읽기를 히라가나로 바꾸고, 나머지 낱말은 그대로 이어 붙인다.
    /// 토크나이저가 건너뛴 부분(공백 등)은 버린다.
    static func reading(of text: String) -> String {
        guard !text.isEmpty else { return "" }
        let ns = text as NSString
        let cf = text as CFString
        let tokenizer = CFStringTokenizerCreate(nil, cf, CFRange(location: 0, length: ns.length),
                                                kCFStringTokenizerUnitWordBoundary,
                                                Locale(identifier: "ja") as CFLocale)
        var out = ""
        while CFStringTokenizerAdvanceToNextToken(tokenizer).rawValue != 0 {
            let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            let token = ns.substring(with: NSRange(location: range.location, length: range.length))
            if token.unicodeScalars.contains(where: isKanji) {
                guard let latin = CFStringTokenizerCopyCurrentTokenAttribute(
                    tokenizer, kCFStringTokenizerAttributeLatinTranscription) as? String else { continue }
                out += latinToHiragana(latin)
            } else if token.unicodeScalars.contains(where: isKanaScalar) {
                out += token
            }
            // 로마자·숫자·기호만 있는 낱말은 버린다.
        }
        return out
    }

    /// 로마자를 히라가나로 (kutsu → くつ, chekku → ちぇっく).
    static func latinToHiragana(_ latin: String) -> String {
        let m = NSMutableString(string: latin.lowercased())
        CFStringTransform(m, nil, kCFStringTransformLatinHiragana, false)
        return m as String
    }

    // MARK: 2~3. 글자 종류

    static let longMark: Character = "ー"

    private static func isKanji(_ s: Unicode.Scalar) -> Bool {
        (0x4E00...0x9FFF).contains(s.value) || (0x3400...0x4DBF).contains(s.value)
            || (0xF900...0xFAFF).contains(s.value) || s == "々"
    }

    private static func isKanaScalar(_ s: Unicode.Scalar) -> Bool {
        (0x3041...0x3096).contains(s.value) || (0x30A1...0x30FA).contains(s.value) || s == "ー"
    }

    private static func isHiragana(_ c: Character) -> Bool {
        c.unicodeScalars.allSatisfy { (0x3041...0x3096).contains($0.value) }
    }

    /// 가타카나 한 글자를 히라가나로(ァ~ヶ → ぁ~ゖ). ー와 다른 글자는 그대로.
    private static func toHiragana(_ s: Unicode.Scalar) -> Unicode.Scalar {
        if (0x30A1...0x30F6).contains(s.value), let h = Unicode.Scalar(s.value - 0x60) { return h }
        return s
    }

    // MARK: 4. 장음

    /// 히라가나 한 글자의 모음(あ단~お단). ん·っ 등은 nil.
    static func vowel(of c: Character) -> Character? {
        for (vowel, row) in vowelRows where row.contains(c) { return vowel }
        return nil
    }

    private static let vowelRows: [(Character, String)] = [
        ("あ", "あぁかがさざただなはばぱまやゃらわゎゕ"),
        ("い", "いぃきぎしじちぢにひびぴみりゐ"),
        ("う", "うぅくぐすずつづぬふぶぷむゆゅるゔ"),
        ("え", "えぇけげせぜてでねへべぺめれゑゖ"),
        ("お", "おぉこごそぞとどのほぼぽもよょろを"),
    ]

    /// ー를 앞 글자의 모음으로. 앞 글자에 모음이 없으면(ん, っ, 맨 앞) 지운다.
    static func expandLongMarks(_ text: String) -> String {
        var out = ""
        for c in text {
            if c == longMark {
                if let last = out.last, let v = vowel(of: last) { out.append(v) }
            } else {
                out.append(c)
            }
        }
        return out
    }

    // MARK: 5. 같은 소리 표기

    private static let sameSound: [Character: Character] = ["を": "お", "ぢ": "じ", "づ": "ず"]

    static func foldSpelling(_ text: String) -> String {
        var out = ""
        for c in text {
            let c = sameSound[c] ?? c
            if let last = out.last, let v = vowel(of: last) {
                if v == "お", c == "う" { out.append("お"); continue }
                if v == "え", c == "い" { out.append("え"); continue }
            }
            out.append(c)
        }
        return out
    }
}
#endif
