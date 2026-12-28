import Foundation
import WebKit
import Combine

@MainActor
final class WebViewModel: ObservableObject {
    static let home = URL(string: "https://app.xuanduzhixuan.com/chan/s/aapl/")!
    static let loginPage = URL(string: "https://app.xuanduzhixuan.com/m/")!
    @Published var isLoading = true
    @Published var progress: Double = 0
    @Published var failed = false
    let webView: WKWebView
    var target = WebViewModel.home
    var pending: URL? = WebViewModel.home
    private var contentRulesCompiled = false

    init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.websiteDataStore = .default()
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs

        // Reader mode user script: hide subscription purchase entry points inside App.
        // Does NOT touch the live website for normal browsers.
        let js = """
        (function() {
          function hidePurchaseEntries() {
            var links = document.querySelectorAll('a');
            for (var i = 0; i < links.length; i++) {
              var a = links[i];
              var href = (a.getAttribute('href') || '').toLowerCase();
              var txt = (a.innerText || '').trim().toLowerCase();
              if (href.indexOf('paypal.com') >= 0 || href.indexOf('/checkout') >= 0 || href.indexOf('/pricing') >= 0 || href.indexOf('/pay') >= 0 ||
                  txt.indexOf('view membership plans') >= 0 || txt.indexOf('upgrade to pro') >= 0 ||
                  txt.indexOf('buy now') >= 0 || txt.indexOf('subscribe now') >= 0) {
                a.style.display = 'none';
              }
            }
            var btns = document.querySelectorAll('button');
            for (var j = 0; j < btns.length; j++) {
              var b = btns[j];
              var bt = (b.innerText || '').trim().toLowerCase();
              if (bt.indexOf('view membership plans') >= 0 || bt.indexOf('upgrade to pro') >= 0 ||
                  bt.indexOf('buy now') >= 0 || bt.indexOf('subscribe now') >= 0) {
                b.style.display = 'none';
              }
            }
          }
          if (document.readyState === 'loading') {
            document.addEventListener('DOMContentLoaded', hidePurchaseEntries);
          } else {
            hidePurchaseEntries();
          }
          function ensureEmailLoginOnly() {
            var els = document.querySelectorAll('button, [role="tab"], a');
            for (var k = 0; k < els.length; k++) {
              var t = (els[k].innerText || '').trim();
              if (t === 'Google') {
                els[k].style.display = 'none';
              }
            }
            // 隐藏后若存在可见的 Email 切换按钮且 Google 已被隐藏，则自动激活一次 Email 表单
            if (!document.body.getAttribute('data-ns-email-auto')) {
              for (var m = 0; m < els.length; m++) {
                var et = (els[m].innerText || '').trim();
                if (et === 'Email' && els[m].offsetParent !== null) {
                  var gVisible = false;
                  for (var n = 0; n < els.length; n++) {
                    if ((els[n].innerText || '').trim() === 'Google' && els[n].offsetParent !== null) gVisible = true;
                  }
                  if (!gVisible) {
                    document.body.setAttribute('data-ns-email-auto', '1');
                    try { els[m].click(); } catch(e) {}
                  }
                  break;
                }
              }
            }
          }
          function runHide() { hidePurchaseEntries(); ensureEmailLoginOnly(); }
          runHide();
          setInterval(runHide, 1200);
        })();
        """
        let script = WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        config.userContentController.addUserScript(script)

        webView = WKWebView(frame: .zero, configuration: config)
        let baseUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1 NorthStarLab/2.1.0"
        webView.customUserAgent = baseUA
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.alwaysBounceVertical = true
        setupContentBlocker()
    }

    private func setupContentBlocker() {
        let rules = """
        [
          {"trigger":{"url-filter":"googletagmanager\\\\.com"},"action":{"type":"block"}},
          {"trigger":{"url-filter":"google-analytics\\\\.com"},"action":{"type":"block"}},
          {"trigger":{"url-filter":"googlesyndication\\\\.com"},"action":{"type":"block"}},
          {"trigger":{"url-filter":"doubleclick\\\\.net"},"action":{"type":"block"}}
        ]
        """
        WKContentRuleListStore.default()?.compileContentRuleList(
            forIdentifier: "NorthStarNoTracking",
            encodedContentRuleList: rules
        ) { [weak self] ruleList, error in
            guard let ruleList = ruleList, error == nil else { return }
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.webView.configuration.userContentController.add(ruleList)
                self.contentRulesCompiled = true
            }
        }
    }

    func load(_ url: URL) {
        target = url
        if webView.navigationDelegate == nil {
            pending = url
            return
        }
        pending = nil
        webView.load(URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData))
    }
}
