// 시험용 메뉴(실기기에서만 확인할 수 있는 화면 모음)를 켜고 끄는 곳.
//
// 끄는 법(프로덕션 출시 전에 꼭): KanaTrip.xcodeproj/project.pbxproj에서 KanaTrip 타깃 Release 설정의
//     SWIFT_ACTIVE_COMPILATION_CONDITIONS = "$(inherited) TESTFLIGHT_MENU";
// 한 줄을 지운다. 그러면 `#if DEBUG || TESTFLIGHT_MENU`로 감싼 코드(이 파일, KanaTrip/TestMenu/, 말하기 시험 KanaTrip/Speech/,
// 메모리 진도 App/DebugWordPreview.swift 앞부분, 홈 ⋯ 메뉴의 "시험용 메뉴" 줄)가 Release 바이너리에서 통째로 빠진다.
// Debug 빌드는 출시하지 않으므로 늘 켜 둔다.
//
// 안전장치(Release 빌드에서 실행 중 판단, `TestMenuGate.shows`):
//   1. AppTransaction이 검증된 환경을 답하면 그대로 따른다. `.production`(App Store)이면 숨기고, 그 밖(TestFlight `.sandbox`, `.xcode`)이면 보인다.
//   2. AppTransaction이 `.production`이라고 답하면(검증 실패여도) 영수증과 상관없이 숨긴다.
//   3. 그 밖의 실패(오류, 검증 실패)일 때만 앱 영수증 파일 이름을 본다. TestFlight는 `sandboxReceipt`, App Store는 `receipt`.
//      `sandboxReceipt`이면 보이고, 그 밖(영수증 없음 포함)이면 숨긴다. TestFlight 실기기가 오프라인이어도 메뉴가 보이게 하려고 둔다.
//
// 항목은 KanaTrip/TestMenu/TestMenuView.swift의 `TestMenuItem.all` 한 배열에 더한다(docs/dev/structure.md 4번).
#if DEBUG || TESTFLIGHT_MENU
import Foundation
import Observation
import StoreKit

/// 시험용 메뉴를 보일지 정하는 순수 판단. StoreKit 값 대신 단순한 값을 받아 단위 테스트한다(TestMenuTests).
enum TestMenuGate {
    /// AppTransaction 확인 결과.
    enum Transaction: Equatable {
        /// 검증됨. `production`은 환경이 `.production`인지.
        case verified(production: Bool)
        /// 검증 실패. 그래도 담긴 환경이 `.production`인지.
        case unverified(production: Bool)
        /// 오류로 결과를 받지 못함.
        case failed
    }

    /// TestFlight 앱의 영수증 파일 이름.
    static let sandboxReceiptName = "sandboxReceipt"

    /// - Parameter receiptName: `Bundle.main.appStoreReceiptURL?.lastPathComponent`(없으면 nil).
    static func shows(_ transaction: Transaction, receiptName: String?) -> Bool {
        switch transaction {
        case .verified(let production):
            return !production
        case .unverified(production: true):
            return false
        case .unverified(production: false), .failed:
            return receiptName == sandboxReceiptName
        }
    }
}

@MainActor
@Observable
final class TestBuild {
    static let shared = TestBuild()

    /// 홈 ⋯ 메뉴에 "시험용 메뉴"를 보일지. Release(TestFlight) 빌드에서는 판단이 끝나기 전까지 false.
    private(set) var isEnabled: Bool

    @ObservationIgnored private var checked = false

    private init() {
        #if DEBUG
        isEnabled = true
        #else
        isEnabled = false
        #endif
    }

    /// 환경을 확인해 `isEnabled`를 정한다. 검증된 답을 받은 뒤에는 다시 묻지 않는다(실패면 다음 실행 때 다시 묻는다).
    func refresh() async {
        #if !DEBUG
        guard !checked else { return }
        let transaction: TestMenuGate.Transaction
        do {
            switch try await AppTransaction.shared {
            case .verified(let t):
                transaction = .verified(production: t.environment == .production)
                checked = true
            case .unverified(let t, _):
                transaction = .unverified(production: t.environment == .production)
            }
        } catch {
            transaction = .failed
        }
        isEnabled = TestMenuGate.shows(transaction, receiptName: Self.receiptName)
        #endif
    }

    /// 앱 영수증 파일 이름. `appStoreReceiptURL`은 iOS 18에서 사용 중단 예고지만 파일 이름 판단에는 아직 쓸 수 있다.
    private static var receiptName: String? {
        Bundle.main.appStoreReceiptURL?.lastPathComponent
    }
}
#endif
