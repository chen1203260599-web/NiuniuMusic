import UIKit
import AVFoundation
import MediaPlayer

@objc(AppDelegate)
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var webController: WebViewController?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        configureAudioSession()
        configureRemoteCommands()
        let controller = WebViewController()
        webController = controller
        let win = UIWindow(frame: UIScreen.main.bounds)
        win.backgroundColor = .black
        win.rootViewController = controller
        win.makeKeyAndVisible()
        window = win
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return .landscape
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // 伪装音乐类 App：保持播放会话，尽量让网页音频在后台继续。
        try? AVAudioSession.sharedInstance().setActive(true)
        webController?.resumePlaybackForBackground()
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            NSLog("[NiuniuMusic] audio session error: %@", error.localizedDescription)
        }
        UIApplication.shared.beginReceivingRemoteControlEvents()
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "牛牛音乐",
            MPMediaItemPropertyArtist: "正在播放",
            MPMediaItemPropertyAlbumTitle: "车机音乐",
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0
        ]
        info[MPMediaItemPropertyPlaybackDuration] = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        if #available(iOS 13.0, *) {
            MPNowPlayingInfoCenter.default().playbackState = .playing
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = false
        center.previousTrackCommand.isEnabled = false

        center.playCommand.addTarget { [weak self] _ in
            self?.webController?.evaluatePlay()
            MPNowPlayingInfoCenter.default().playbackState = .playing
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.webController?.evaluatePause()
            MPNowPlayingInfoCenter.default().playbackState = .paused
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.webController?.evaluateTogglePlay()
            return .success
        }
    }
}
