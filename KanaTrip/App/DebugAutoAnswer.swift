#if DEBUG
import SwiftUI

/// 소리 계측용 자동 답하기(디버그 빌드 전용, docs/review/sound-check/README.md).
/// 고르는 문항(글자 퀴즈·단어 읽기·듣기·복습·연습)에서 보기 버튼과 같은 `pick`을 불러 답하고, "다음"과 같은 `onNext`로 넘어간다.
/// 손가락 터치 전달만 빼고 버튼을 누른 것과 같은 코드 경로다.
///   -debugAutoAnswer            켜기
///   -debugAnswerAfter <ms>      문항이 나타나고 답하기까지 (기본 2500)
///   -debugNextAfter <ms>        답하고 "다음"까지 (기본 1500)
///   -debugWrongEvery <n>        n번째 답마다 오답을 고른다 (기본 0 = 늘 정답)
enum DebugAutoAnswer {
    static var enabled: Bool { ProcessInfo.processInfo.arguments.contains("-debugAutoAnswer") }
    static var answerAfter: Int { value("-debugAnswerAfter") ?? 2500 }
    static var nextAfter: Int { value("-debugNextAfter") ?? 1500 }
    static var wrongEvery: Int { value("-debugWrongEvery") ?? 0 }
    static var count = 0

    private static func value(_ name: String) -> Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let at = args.firstIndex(of: name), at + 1 < args.count else { return nil }
        return Int(args[at + 1])
    }

    static func choose(answer: String, options: [String]) -> String {
        count += 1
        if wrongEvery > 0, count % wrongEvery == 0, let wrong = options.first(where: { $0 != answer }) { return wrong }
        return answer
    }
}

extension View {
    func debugAutoAnswer(answer: String, options: @escaping () -> [String], pick: @escaping (String) -> Void,
                         next: @escaping () -> Void) -> some View {
        task {
            guard DebugAutoAnswer.enabled else { return }
            try? await Task.sleep(for: .milliseconds(DebugAutoAnswer.answerAfter))
            guard !Task.isCancelled else { return }
            pick(DebugAutoAnswer.choose(answer: answer, options: options()))
            try? await Task.sleep(for: .milliseconds(DebugAutoAnswer.nextAfter))
            guard !Task.isCancelled else { return }
            next()
        }
    }
}
#endif
