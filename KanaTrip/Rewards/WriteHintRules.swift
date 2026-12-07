import Foundation

// 안 보고 쓰기의 힌트 보기: 값 모드, 버튼 상태, 열기 (docs/content/write-hint.md 3.1, 3.3, 3.6, 4번).
// 저장과 화면에 의존하지 않는 순수 계산이다. 저장은 ProgressStore가 한 번에 한다.

/// 값 모드. 코스(또는 연습)를 열 때 한 번 정하고 그 동안 바꾸지 않는다 (3.6).
enum WriteHintPricing: Equatable {
    /// 처음 하는 코스: 글자당 `RewardRules.writeHintPrice`엔.
    case coins
    /// 엔을 얻지 못하는 곳(연습, 다시 하는 코스): 무료, 저장하지 않음.
    case free
}

/// 누르기 전에 버튼이 보일 상태 (3.1 표, 설계 문서 4.1의 5~7번).
enum WriteHintOffer: Equatable {
    /// 살 수 있음 ("힌트 ⓨ30").
    case price(Int)
    /// 엔 부족 ("힌트 ◯30"). 누를 수 있지만 열리지 않는다.
    case short(price: Int, by: Int)
    /// 이 코스에서 이미 산 글자 ("힌트 무료").
    case owned
    /// 값 모드가 무료 ("힌트 무료").
    case free

    /// 엔이 들지 않고 열리는지 (버튼 문구 "힌트 무료").
    var isFree: Bool { self == .owned || self == .free }

    var isShort: Bool {
        if case .short = self { return true }
        return false
    }
}

/// 눌렀을 때의 결과 (4번 "열림 / 이미 산 글자 / 무료 / 엔 모자람").
enum WriteHintOpen: Equatable {
    /// 엔을 쓰고 열었다. `balance`는 뺀 뒤의 가진 엔.
    case spent(price: Int, balance: Int)
    /// 이미 산 글자라 엔을 쓰지 않고 열었다.
    case owned
    /// 무료로 열었다.
    case free
    /// 엔이 모자라 열지 않았다. 아무것도 바꾸지 않았다.
    case notEnoughCoins(short: Int)

    var opened: Bool {
        if case .notEnoughCoins = self { return false }
        return true
    }
}

enum WriteHintRules {
    static var price: Int { RewardRules.writeHintPrice }

    /// 코스의 값 모드 (3.6): 다시 하는 코스(① `isReplay`, ② 지급 키가 이미 있음)면 무료.
    static func pricing(isReplay: Bool, courseID: String, paid: [String]) -> WriteHintPricing {
        isReplay || paid.contains(RewardRules.sessionKey(courseID)) ? .free : .coins
    }

    /// 지금 버튼 상태. `hinted`는 이 코스에서 산 글자, `coins`는 가진 엔.
    static func offer(_ char: String, pricing: WriteHintPricing, hinted: [String], coins: Int) -> WriteHintOffer {
        guard pricing == .coins else { return .free }
        if hinted.contains(char) { return .owned }
        return coins >= price ? .price(price) : .short(price: price, by: price - coins)
    }

    /// 힌트를 연다. 엔을 쓸 때만 `rewards.coins`를 빼고 `progress.hintedKana`에 글자를 더한다.
    /// 무료·이미 산 글자·엔 모자람이면 아무것도 바꾸지 않는다. 엔은 음수가 되지 않고 `paid`에는 넣지 않는다.
    static func open(_ char: String, pricing: WriteHintPricing,
                     progress: inout CourseProgress, rewards: inout RewardState) -> WriteHintOpen {
        switch offer(char, pricing: pricing, hinted: progress.hintedKana ?? [], coins: rewards.coins) {
        case .free:
            return .free
        case .owned:
            return .owned
        case .short(_, let by):
            return .notEnoughCoins(short: by)
        case .price(let price):
            rewards.coins -= price
            progress.hintedKana = (progress.hintedKana ?? []) + [char]
            return .spent(price: price, balance: rewards.coins)
        }
    }
}
