import UIKit

/// 단어 그림 하나 (docs/design/word-art.md). 장면 데이터의 `art` 값(`tools/word_art.json`의 name, 예: `tonkatsu`)이다.
/// 데이터에는 이름 문자열로 들어 있고(JSON 형식은 그대로), 읽을 때 이 타입이 된다.
///
/// 그림 에셋 이름 규칙은 여기에만 둔다 (docs/dev/structure.md).
/// - 정지 그림: 이미지 에셋 `WordArt-{name}`
/// - 움직이는 그림: 번들 파일 `word_{name}.lottie.json` (읽기는 `WordLottie`, Session/WordArtView.swift)
///
/// 화면의 판정 순서(word-art.md 4.2)는 Lottie → 정지 그림 → 아무것도 그리지 않음이다.
/// 다른 단어의 그림을 같이 쓰는 단어도 있다(ひのき → ofuro).
struct WordArt: Hashable, Decodable {
    let name: String

    init(name: String) {
        self.name = name
    }

    init(from decoder: Decoder) throws {
        name = try decoder.singleValueContainer().decode(String.self)
    }

    /// 정지 그림의 이미지 에셋 이름.
    var imageName: String { "WordArt-\(name)" }

    /// 움직이는 그림의 번들 리소스 이름(확장자 `.json` 제외).
    var lottieResource: String { "word_\(name).lottie" }

    /// 정지 그림. 에셋이 없으면 nil.
    var image: UIImage? { UIImage(named: imageName) }

    /// 움직이는 그림 파일 위치. 파일이 없으면 nil. 파일이 있어도 읽을 수 있는지는 `WordLottie`가 판단한다.
    func lottieURL(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: lottieResource, withExtension: "json")
    }
}
