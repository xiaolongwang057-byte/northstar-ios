import Foundation
import WebKit
import UIKit

enum WebSecurity {
    // 使用 [.] 替代反斜杠转义，避免 Swift 字符串转义后产生非法 JSON 字符 \.
    static let contentBlockerJSON = """
    [
      {"trigger":{"url-filter":"googletagmanager[.]com"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"google-analytics[.]com"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"googlesyndication[.]com"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"doubleclick[.]net"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"ns-track[.]js"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"site_stats/ev"},"action":{"type":"block"}}
    ]
    """

    static let userScriptSource = """
    (function() {
      var css = 'a[href*="#/subscribe"],a[href*="#/pay"],a[href*="/pricing"],a[href*="/checkout"],' +
                'a[href*="/download"],a[href*="/install"],a[href*="paypal.com"],a[href*="play.google.com"]' +
                '{display:none!important;}';
      function injectStyle() {
        if (!document.documentElement) return;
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
        if (!document.body) return;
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
          var href = (el.getAttribute('href') || '').toLowerCase();
          if (el.tagName === 'A' && (t.indexOf('free trial') >= 0 || t.indexOf('14-day') >= 0)) { el.style.display = 'none'; continue; }
          if (href && (href.indexOf('/pricing') >= 0 || href.indexOf('#/subscribe') >= 0)) {
            el.style.display = 'none';
          }
        }
        var tabs = document.querySelectorAll('button, [role="tab"], a');
        for (var k = 0; k < tabs.length; k++) {
          var tt = (tabs[k].innerText || '').trim();
          var tl = tt.toLowerCase(); if (tt.length <= 40 && (tl === 'google' || tl.indexOf('google') === 0 || tl.indexOf('continue with google') >= 0 || tl.indexOf('sign in with google') >= 0 || tt.indexOf('谷歌') >= 0 || tl === 'phone' || tl === 'phone number' || tl === 'mobile' || tt === '手机号' || tt === '手机验证码')) { tabs[k].style.display = 'none'; }
        }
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
      }

      var debounceTimer = null;
      function scheduleDomScan() {
        if (debounceTimer) return;
        debounceTimer = setTimeout(function() {
          debounceTimer = null;
          textMatchHide();
        }, 200);
      }

      function tick() { guardHash(); textMatchHide(); }

      window.addEventListener('hashchange', function() {
        guardHash();
        if (document.body) { document.body.removeAttribute('data-ns-email-init'); }
        tick();
      });

      function startObserver() {
        if (!document.body) return;
        var obs = new MutationObserver(function() { scheduleDomScan(); });
        obs.observe(document.body, { childList: true, subtree: true });
      }
      if (document.body) {
        startObserver();
      } else {
        document.addEventListener('DOMContentLoaded', startObserver);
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
            forIdentifier: "NorthStarNoTrackingV3",
            encodedContentRuleList: contentBlockerJSON
        ) { ruleList, error in
            DispatchQueue.main.async {
                if let err = error {
                    print("[WebSecurity] ContentRuleList compile error: \(err.localizedDescription)")
                    assertionFailure("ContentRuleList compile failed: \(err.localizedDescription)")
                }
                if let ruleList = ruleList {
                    webView.configuration.userContentController.add(ruleList)
                }
                completion?()
            }
        }
    }
}

// 用组合/静态策略函数替代继承，避免 final 继承错误及协议方法分发差异
enum WebNavPolicy {
    static func decide(url: URL?, navigationType: WKNavigationType, isMainFrame: Bool) -> WKNavigationActionPolicy {
        guard let url = url else { return .cancel }
        let scheme = (url.scheme ?? "").lowercased()
        if scheme == "tel" || scheme == "mailto" {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
            return .cancel
        }
        if scheme != "http" && scheme != "https" {
            return .cancel
        }
        let host = url.host?.lowercased() ?? ""
        let isOurs = host == "xuanduzhixuan.com" || host.hasSuffix(".xuanduzhixuan.com")
        let path = url.path.lowercased()
        let frag = (url.fragment ?? "").lowercased()

        let isBlockedPath = path.contains("/pricing") || path.contains("/checkout") ||
                            path.hasPrefix("/pay") || path.contains("/download") || path.contains("/install")
        let isBlockedHash = frag.hasPrefix("/subscribe") || frag.hasPrefix("#/subscribe") ||
                            frag.hasPrefix("#/pay") || frag.hasPrefix("/pay")

        // Block Google OAuth hosts from kicking user into external Safari (blank page + lost session).
        if host == "accounts.google.com" || host == "oauth2.googleapis.com" {
            return .cancel
        }
        if isMainFrame && (isBlockedPath || isBlockedHash) {
            return .cancel
        }
        if isOurs {
            return .allow
        }
        if host.contains("paypal.") || host.contains("play.google.com") {
            return .cancel
        }
        if navigationType == .linkActivated {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
        }
        return .cancel
    }
}
