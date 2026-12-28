import Foundation
import WebKit
import UIKit

enum WebSecurity {
    static let contentBlockerJSON = """
    [
      {"trigger":{"url-filter":"googletagmanager\\.com"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"google-analytics\\.com"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"googlesyndication\\.com"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"doubleclick\\.net"},"action":{"type":"block"}}
    ]
    """

    static let userScriptSource = """
    (function() {
      var css = 'a[href*="#/subscribe"],a[href*="#/pay"],a[href*="/pricing"],a[href*="/checkout"],' +
                'a[href*="/download"],a[href*="/install"],a[href*="paypal.com"],a[href*="play.google.com"]' +
                '{display:none!important;}';
      function injectStyle() {
        if (!document.getElementById('ns-reader-style')) {
          var s = document.createElement('style');
          s.id = 'ns-reader-style';
          s.textContent = css;
          (document.head || document.documentElement).appendChild(s);
        }
      }
      injectStyle();
      if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', injectStyle);
      }

      function guardHash() {
        var h = location.hash || '';
        if (/^#\\/(subscribe|pay)([\\/?#]|$)/i.test(h)) {
          try { history.replaceState(null, '', location.pathname + location.search + '#/rank'); } catch(e) {}
        }
      }

      function textMatchHide() {
        var buyWords = [
          'view membership plans', 'membership plans', 'view plans', 'upgrade to unlock',
          'upgrade to pro', 'upgrade to member', 'subscribe now', 'buy now', 'checkout now',
          '查看会员方案', '会员方案', '升级解锁', '立即订阅', '立即购买', '查看套餐',
          '멤버십 플랜', '구독하기', '업그레이드'
        ];
        var els = document.querySelectorAll('a, button, [role="button"]');
        for (var i = 0; i < els.length; i++) {
          var el = els[i];
          var t = (el.innerText || '').trim().toLowerCase();
          if (!t || t.length > 80) continue;
          for (var w = 0; w < buyWords.length; w++) {
            if (t.indexOf(buyWords[w]) >= 0) { el.style.display = 'none'; break; }
          }
          // 隐藏「14-day free trial」外部试用引导链接（保留内部说明文字）
          var href = (el.getAttribute('href') || '').toLowerCase();
          if (href && (href.indexOf('/pricing') >= 0 || href.indexOf('#/subscribe') >= 0)) {
            el.style.display = 'none';
          }
        }
        // 隐藏 Google 第三方登录 Tab（仅 App 内，规避 Guideline 4.8 强制 Sign in with Apple）
        var tabs = document.querySelectorAll('button, [role="tab"], a');
        for (var k = 0; k < tabs.length; k++) {
          var tt = (tabs[k].innerText || '').trim();
          if (tt === 'Google') { tabs[k].style.display = 'none'; }
        }
        // 登录面板默认落在 Email（每次进入新的 login 文档均触发一次）
        if (location.hash.indexOf('#/login') === 0 && !document.body.getAttribute('data-ns-email-init')) {
          for (var m = 0; m < tabs.length; m++) {
            var et = (tabs[m].innerText || '').trim();
            if (et === 'Email' && tabs[m].offsetParent !== null) {
              document.body.setAttribute('data-ns-email-init', '1');
              try { tabs[m].click(); } catch(e) {}
              break;
            }
          }
        }
        // 隐藏「添加到手机主屏幕」网页横幅
        var ds = document.querySelectorAll('div, aside');
        for (var d = 0; d < ds.length; d++) {
          var dt = (ds[d].innerText || '').trim().toLowerCase();
          if (dt.indexOf('add to home screen') >= 0 && dt.length < 140) {
            ds[d].style.display = 'none';
          }
        }
      }

      function tick() { guardHash(); textMatchHide(); }
      window.addEventListener('hashchange', function() {
        guardHash();
        document.body.removeAttribute('data-ns-email-init');
        tick();
      });
      if (document.body) {
        var obs = new MutationObserver(function() { textMatchHide(); });
        obs.observe(document.body, { childList: true, subtree: true });
      } else {
        document.addEventListener('DOMContentLoaded', function() {
          var obs = new MutationObserver(function() { textMatchHide(); });
          obs.observe(document.body, { childList: true, subtree: true });
        });
      }
      tick();
      setInterval(tick, 1500);
    })();
    """

    static func makeBaseConfiguration() -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.websiteDataStore = .default()
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs
        let script = WKUserScript(source: userScriptSource, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        config.userContentController.addUserScript(script)
        return config
    }

    static func installContentBlocker(on webView: WKWebView, completion: (() -> Void)? = nil) {
        WKContentRuleListStore.default()?.compileContentRuleList(
            forIdentifier: "NorthStarNoTrackingV2",
            encodedContentRuleList: contentBlockerJSON
        ) { ruleList, _ in
            DispatchQueue.main.async {
                if let ruleList = ruleList {
                    webView.configuration.userContentController.add(ruleList)
                }
                completion?()
            }
        }
    }
}

final class BaseWebNavDelegate: NSObject, WKNavigationDelegate {
    override init() { super.init() }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        let scheme = (url.scheme ?? "").lowercased()
        if scheme == "tel" || scheme == "mailto" {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
            decisionHandler(.cancel)
            return
        }
        if scheme != "http" && scheme != "https" {
            decisionHandler(.cancel)
            return
        }
        let host = (url.host ?? "").lowercased()
        let isOurs = host == "xuanduzhixuan.com" || host.hasSuffix(".xuanduzhixuan.com")
        let path = (url.path ?? "").lowercased()
        let frag = (url.fragment ?? "").lowercased()

        // 原生层拦截购买、定价、下载页路径与订阅 hash（不依赖 JS 加载时机）
        let isBlockedPath = path.contains("/pricing") || path.contains("/checkout") ||
                            path.hasPrefix("/pay") || path.contains("/download") || path.contains("/install")
        let isBlockedHash = frag.hasPrefix("/subscribe") || frag.hasPrefix("#/subscribe") || frag.hasPrefix("#/pay") || frag.hasPrefix("/pay")
        if isOurs && navigationAction.targetFrame?.isMainFrame == true && (isBlockedPath || isBlockedHash) {
            decisionHandler(.cancel)
            return
        }
        if isOurs {
            decisionHandler(.allow)
            return
        }
        if host.contains("paypal.") || host.contains("play.google.com") {
            decisionHandler(.cancel)
            return
        }
        if navigationAction.navigationType == .linkActivated {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
        }
        decisionHandler(.cancel)
    }
}
