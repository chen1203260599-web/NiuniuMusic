import UIKit
import WebKit
import AVFoundation

final class WebViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private let homeURL = URL(string: "https://www.douyin.com/")!
    private var webView: WKWebView!
    private let spinner = UIActivityIndicatorView(style: .large)
    private let menuButton = UIButton(type: .system)
    private var fitMode: String {
        get { UserDefaults.standard.string(forKey: "niuFitMode") ?? "cover" }
        set { UserDefaults.standard.set(newValue, forKey: "niuFitMode") }
    }
    private var lastErrorAt = Date.distantPast

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        overrideUserInterfaceStyle = .dark

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsPictureInPictureMediaPlayback = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.websiteDataStore = .default()
        if #available(iOS 14.0, *) {
            config.limitsNavigationsToAppBoundDomains = false
        }

        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.scrollView.backgroundColor = .black
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }
        view.addSubview(webView)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = .white
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuButton.setTitle("⋯", for: .normal)
        menuButton.titleLabel?.font = .systemFont(ofSize: 22, weight: .bold)
        menuButton.setTitleColor(.white, for: .normal)
        menuButton.backgroundColor = UIColor(white: 0, alpha: 0.32)
        menuButton.layer.cornerRadius = 17
        menuButton.addTarget(self, action: #selector(showMenu), for: .touchUpInside)
        view.addSubview(menuButton)

        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            menuButton.widthAnchor.constraint(equalToConstant: 34),
            menuButton.heightAnchor.constraint(equalToConstant: 34),
            menuButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
            menuButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6)
        ])

        loadHome()
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var shouldAutorotate: Bool { true }

    private func loadHome() {
        spinner.startAnimating()
        webView.load(URLRequest(url: homeURL, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30))
    }

    // MARK: - JS injection

    private func injectCarLayout() {
        let mode = fitMode == "contain" ? "contain" : "cover"
        let js = """
        (function(){
          var old = document.getElementById('niu-car-style');
          if (old) old.remove();
          var st = document.createElement('style');
          st.id = 'niu-car-style';
          st.textContent = 'html,body{background:#000!important;overscroll-behavior:none;}' +
            'video{object-fit:\(mode)!important;}' +
            '::-webkit-scrollbar{display:none!important;}' +
            '*{-webkit-tap-highlight-color:transparent;}';
          document.documentElement.appendChild(st);
          var vp = document.querySelector('meta[name="viewport"]');
          if (!vp) { vp = document.createElement('meta'); vp.name = 'viewport'; document.head.appendChild(vp); }
          vp.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover';
          var labels = ['打开APP','下载APP','打开抖音','下载抖音','立即下载','APP内打开','打开客户端','下载客户端'];
          var nodes = document.querySelectorAll('button,a,div,span');
          for (var i = 0; i < nodes.length; i++) {
            var el = nodes[i];
            var t = (el.innerText || '').trim();
            if (t && t.length <= 10 && labels.indexOf(t) >= 0 && el.children.length <= 1) {
              el.style.setProperty('display','none','important');
            }
          }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        spinner.startAnimating()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        injectCarLayout()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        spinner.stopAnimating()
        injectCarLayout()
        // 部分抖音网页版本需要再延迟一次，等异步渲染出的播放器挂上样式。
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.injectCarLayout()
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
        showLoadErrorIfNeeded(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
        showLoadErrorIfNeeded(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" || scheme == "about" || scheme == "data" {
            decisionHandler(.allow)
            return
        }
        // 拦截抖音 App 私有 scheme / App Store 跳转，回到网页版继续。
        decisionHandler(.cancel)
        if scheme.contains("douyin") || scheme.contains("snssdk") {
            if let web = URL(string: "https://www.douyin.com/") {
                webView.load(URLRequest(url: web))
            }
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    private func showLoadErrorIfNeeded(_ error: Error) {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        if Date().timeIntervalSince(lastErrorAt) < 3 { return }
        lastErrorAt = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, self.presentedViewController == nil else { return }
            let alert = UIAlertController(title: "网页加载失败", message: error.localizedDescription, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "重试", style: .default) { _ in self.webView.reload() })
            alert.addAction(UIAlertAction(title: "回首页", style: .default) { _ in self.loadHome() })
            self.present(alert, animated: true)
        }
    }

    // MARK: - Menu

    @objc private func showMenu() {
        let modeTitle = fitMode == "cover" ? "画面模式：当前铺满（点击切换完整）" : "画面模式：当前完整（点击切换铺满）"
        let sheet = UIAlertController(title: "牛牛音乐", message: "抖音网页版", preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "刷新页面", style: .default) { [weak self] _ in self?.webView.reload() })
        sheet.addAction(UIAlertAction(title: "回到抖音首页", style: .default) { [weak self] _ in self?.loadHome() })
        sheet.addAction(UIAlertAction(title: modeTitle, style: .default) { [weak self] _ in
            guard let self else { return }
            self.fitMode = self.fitMode == "cover" ? "contain" : "cover"
            self.injectCarLayout()
        })
        sheet.addAction(UIAlertAction(title: "返回上一页", style: .default) { [weak self] _ in
            if self?.webView.canGoBack == true { self?.webView.goBack() }
        })
        sheet.addAction(UIAlertAction(title: "清除网页数据（重新登录）", style: .destructive) { [weak self] _ in
            guard let self else { return }
            let types = WKWebsiteDataStore.allWebsiteDataTypes()
            WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {
                DispatchQueue.main.async { self.loadHome() }
            }
        })
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = menuButton
            pop.sourceRect = menuButton.bounds
        }
        present(sheet, animated: true)
    }

    // MARK: - Remote / background helpers

    func evaluatePlay() { webView.evaluateJavaScript("document.querySelector('video') && document.querySelector('video').play()", completionHandler: nil) }
    func evaluatePause() { webView.evaluateJavaScript("document.querySelector('video') && document.querySelector('video').pause()", completionHandler: nil) }
    func evaluateTogglePlay() {
        webView.evaluateJavaScript("(function(){var v=document.querySelector('video'); if(v){ if(v.paused){v.play()}else{v.pause()} }})()", completionHandler: nil)
    }
    func resumePlaybackForBackground() {
        evaluatePlay()
    }
}
