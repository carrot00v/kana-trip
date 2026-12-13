import AudioToolbox
import Lottie
import SwiftUI

/// C2 2장의 동전: 돌다가 뿅 (docs/design/scene-done-split.md 6번). 파일은 `tools/build_coin_lottie.py`가 만든다.
///
/// - 2장이 나타나고 페이드(0.2초)가 끝난 때 프레임 0에서 시작한다. 그 전에는 프레임 0(불투명도 0)이라 자리만 비어 있다 (6.3).
/// - 뿅 소리는 프레임 20(시작 0.333초 뒤, 나타나고 0.533초)에 한 번 (6.4). `soundOn`이 꺼져 있으면 내지 않는다 (6.5).
/// - `active`가 false가 되면(주 버튼을 누름) 그 자리에서 멈추고 아직 안 난 소리는 내지 않는다.
/// - 동작 줄이기: 처음부터 `still`(앞면, 크기 100)에 멈춰 있고 소리만 0.2초에 낸다 (6.5, 6.6).
/// - 색은 스킨 강조색(면 `AccentColor`, 무늬 `AccentForeground`, 뿅 선 `AccentText`)과 `Outline`. 스킨·라이트·다크를 따른다.
/// - 장식이라 VoiceOver에서 읽지 않는다.
struct CoinPopView: View {
    var active = true
    let soundOn: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.skin) private var skin
    @Environment(\.colorScheme) private var colorScheme
    @State private var playing = false

    /// 화면 크기 (6.1: 캔버스 192의 1/3).
    static let side: CGFloat = 64
    /// 페이드가 끝나고 시작한다 (6.3).
    static let startDelay: Duration = .milliseconds(200)
    /// 시작에서 뿅까지: 프레임 20 / 60fps (6.2, 6.4).
    static let popDelay: Duration = .milliseconds(333)

    var body: some View {
        Group {
            if let animation = CoinPopAsset.animation {
                let mode = SkinMode(colorScheme)
                LottieView(animation: animation)
                    .playbackMode(playbackMode)
                    .valueProvider(ColorValueProvider(lottieColor(skin.rgb(.accentColor, mode: mode))),
                                   for: AnimationKeypath(keypath: "accent.**.Color"))
                    .valueProvider(ColorValueProvider(lottieColor(skin.rgb(.accentForeground, mode: mode))),
                                   for: AnimationKeypath(keypath: "accentFg.**.Color"))
                    .valueProvider(ColorValueProvider(lottieColor(skin.rgb(.accentText, mode: mode))),
                                   for: AnimationKeypath(keypath: "accentText.**.Color"))
                    .valueProvider(ColorValueProvider(outlineColor(mode)), for: AnimationKeypath(keypath: "outline.**.Color"))
                    .resizable()
            } else {
                Color.clear
            }
        }
        .frame(width: Self.side, height: Self.side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: active) {
            guard active else {
                playing = false
                return
            }
            #if DEBUG
            SoundTrace.emit(.mark("coinPop appear reduceMotion=\(reduceMotion) soundOn=\(soundOn)"))
            #endif
            try? await Task.sleep(for: Self.startDelay)
            guard !Task.isCancelled else { return }
            if reduceMotion {
                Self.trace(soundOn ? "coinPop play (reduceMotion)" : "coinPop skipped soundOff (reduceMotion)")
                if soundOn { CoinPopSound.play() }
                return
            }
            playing = true
            Self.trace("coinPop start")
            try? await Task.sleep(for: Self.popDelay)
            guard !Task.isCancelled else {
                Self.trace("coinPop cancelled before pop")
                return
            }
            guard soundOn else {
                Self.trace("coinPop skipped soundOff")
                return
            }
            Self.trace("coinPop play")
            CoinPopSound.play()
        }
    }

    private var playbackMode: LottiePlaybackMode {
        if reduceMotion { return .paused(at: .marker(CoinPopAsset.stillMarker)) }
        if playing && active { return .playing(.fromProgress(0, toProgress: 1, loopMode: .playOnce)) }
        // 재생 전: 프레임 0(보이지 않음). 주 버튼을 눌러 멈춘 뒤에는 끝 모습으로 둔다(덮개가 닫히는 동안 빈칸이 되지 않게).
        return .paused(at: playing ? .marker(CoinPopAsset.stillMarker) : .progress(0))
    }

    /// 뿅 소리 경로 계측(디버그 빌드 전용). SoundTrace 로그로 읽는다(docs/review/sound-check/README.md).
    private static func trace(_ text: String) {
        #if DEBUG
        SoundTrace.emit(.mark(text))
        #endif
    }

    private func lottieColor(_ rgb: SkinRGB) -> LottieColor {
        LottieColor(r: rgb.red, g: rgb.green, b: rgb.blue, a: 1)
    }

    private func outlineColor(_ mode: SkinMode) -> LottieColor {
        let style: UIUserInterfaceStyle = mode == .dark ? .dark : .light
        let color = (UIColor(named: "Outline") ?? .separator).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return LottieColor(r: Double(r), g: Double(g), b: Double(b), a: Double(a))
    }
}

/// 번들의 `coin_pop.lottie.json`. 읽지 못하면 nil이라 동전 자리가 빈칸으로 남는다(받은 엔 문구는 그대로).
enum CoinPopAsset {
    static let resourceName = "coin_pop.lottie"
    static let stillMarker = "still"

    static let animation: LottieAnimation? = {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let animation = try? LottieAnimation.from(data: data),
              animation.progressTime(forMarker: stillMarker) != nil
        else { return nil }
        return animation
    }()
}

/// 뿅 소리 (6.4, 6.5). `tools/gen_coin_pop.py`가 만든 `coin_pop.caf`.
/// 시스템 소리(`AudioServicesPlaySystemSound`)로 낸다: 무음 스위치를 따르고, 다른 앱 소리를 끊지 않고 섞이며,
/// 발음 소리(`Speaker`)의 오디오 세션을 건드리지 않는다. 켜짐 여부(`ProgressStore.soundOn`)는 부르는 쪽에서 확인한다.
enum CoinPopSound {
    static let resourceName = "coin_pop"
    static let fileExtension = "caf"

    private static let soundID: SystemSoundID? = {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: fileExtension)
                ?? Bundle.main.url(forResource: resourceName, withExtension: fileExtension, subdirectory: "Sound")
        else { return nil }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return nil }
        return id
    }()

    static var isAvailable: Bool { soundID != nil }

    static func play() {
        guard let soundID else {
            #if DEBUG
            SoundTrace.emit(.mark("coinPop sound file missing"))
            #endif
            return
        }
        #if DEBUG
        SoundTrace.emit(.mark("coinPop AudioServicesPlaySystemSound id=\(soundID)"))
        #endif
        AudioServicesPlaySystemSound(soundID)
    }
}
