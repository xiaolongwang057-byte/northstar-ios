import Foundation

enum L10n {
    static var lang: String {
        let pref = (Locale.preferredLanguages.first ?? "en").lowercased()
        if pref.hasPrefix("zh") { return "zh" }
        if pref.hasPrefix("ko") { return "ko" }
        return "en"
    }

    static func t(_ key: String) -> String {
        let dict = strings[key]
        return dict?[lang] ?? dict?["en"] ?? key
    }

    private static let strings: [String: [String: String]] = [
        "tab_research": ["en": "Research", "zh": "研究", "ko": "리서치"],
        "tab_watchlist": ["en": "Watchlist", "zh": "自选股", "ko": "관심종목"],
        "tab_profile": ["en": "Profile", "zh": "我的", "ko": "프로필"],
        "home": ["en": "Home", "zh": "首页", "ko": "홈"],
        "share": ["en": "Share", "zh": "分享", "ko": "공유"],
        "load_failed": ["en": "Unable to load page", "zh": "页面加载失败", "ko": "페이지를 불러올 수 없습니다"],
        "check_network": ["en": "Please check your internet connection and try again. Your watchlist works offline.", "zh": "请检查网络连接后重试，离线时仍可查看自选股。", "ko": "인터넷 연결을 확인해 주세요. 오프라인에서도 관심종목을 볼 수 있습니다."],
        "retry": ["en": "Retry", "zh": "重试", "ko": "다시 시도"],
        "add_symbol": ["en": "Add Symbol", "zh": "添加自选股", "ko": "종목 추가"],
        "add_first": ["en": "Add your first stock", "zh": "添加第一只自选股", "ko": "첫 종목 추가"],
        "symbol_hint": ["en": "Symbol (e.g. AAPL)", "zh": "股票代码（如 AAPL）", "ko": "티커 (예: AAPL)"],
        "cancel": ["en": "Cancel", "zh": "取消", "ko": "취소"],
        "add": ["en": "Add", "zh": "添加", "ko": "추가"],
        "already_added": ["en": "Already in watchlist.", "zh": "该代码已在自选股中。", "ko": "이미 추가된 종목입니다."],
        "invalid_symbol": ["en": "1-10 letters, digits, dots or hyphens.", "zh": "以字母开头，可含数字、点和短横线，最多 10 位。", "ko": "영문자로 시작하는 1~10자 코드를 입력하세요."],
        "delete": ["en": "Delete", "zh": "删除", "ko": "삭제"],
        "pin_top": ["en": "Pin", "zh": "置顶", "ko": "상단 고정"],
        "refresh": ["en": "Refresh Quotes", "zh": "刷新行情", "ko": "시세 새로고침"],
        "offline_note": ["en": "Offline mode: showing last saved prices.", "zh": "离线模式：显示上次保存的行情。", "ko": "오프라인 모드: 마지막 저장 시세를 표시합니다."],
        "watchlist_footer": ["en": "Quotes refresh automatically when online and are cached on device for offline viewing. Tap a stock to open full structure research. Not investment advice.", "zh": "联网自动刷新行情并缓存到本机供离线查看，点击股票可查看完整结构研究。不构成投资建议。", "ko": "온라인에서 자동 시세 갱신 및 오프라인 캐시를 지원합니다. 종목을 누륵면 상세 리서치로 이동합니다."],
        "notifications": ["en": "Notifications", "zh": "通知", "ko": "알림"],
        "daily_reminder": ["en": "Daily Research Reminder", "zh": "每日研究提醒", "ko": "일일 리서치 알림"],
        "clear_cache": ["en": "Clear Web Cache", "zh": "清空网页缓存", "ko": "웹 캐시 비우기"],
        "clearing": ["en": "Clearing...", "zh": "正在清理…", "ko": "비우는 중..."],
        "cache_cleared": ["en": "Web cache cleared. Your sign-in and watchlist were kept.", "zh": "网页缓存已清理，登录状态和自选股已保留。", "ko": "웹 캐시가 비워졌습니다. 로그인과 관심종목은 유지됩니다."],
        "account": ["en": "Account & Data", "zh": "账号与数据", "ko": "계정 및 데이터"],
        "delete_account": ["en": "Delete Account", "zh": "删除账号", "ko": "계정 삭제"],
        "delete_confirm_title": ["en": "Delete your account?", "zh": "确认删除账号？", "ko": "계정을 삭제하시겠습니까?"],
        "delete_confirm_msg": ["en": "This permanently deletes your account and personal data on our servers. This action cannot be undone. You will verify your identity and confirm on the next page.", "zh": "此操作将永久删除服务器上的账号与个人数据且不可恢复。接下来请验证身份并在下一页确认。", "ko": "이 작업은 서버의 계정과 개인 데이터를 영구적으로 삭제하며 되돌릴 수 없습니다."],
        "continue": ["en": "Continue", "zh": "继续", "ko": "계속"],
        "about": ["en": "About", "zh": "关于", "ko": "정보"],
        "version": ["en": "Version", "zh": "版本", "ko": "버전"],
        "privacy_policy": ["en": "Privacy Policy", "zh": "隐私政策", "ko": "개인정보 처리방침"],
        "terms": ["en": "Terms of Service", "zh": "服务条款", "ko": "이용약관"],
        "support": ["en": "Support", "zh": "联系客服", "ko": "고객 지원"],
        "faceid_reason": ["en": "Confirm your identity to delete account data.", "zh": "请验证身份以删除账号数据。", "ko": "계정 데이터 삭제를 위해 본인 인증을 진행해 주세요."],
        "bio_failed": ["en": "Identity check failed or was cancelled.", "zh": "身份验证未通过或已取消。", "ko": "본인 인증이 실패하거나 취소되었습니다."],
        "bio_continue_web": ["en": "You can still continue on the secure account deletion page.", "zh": "你仍可前往安全账号删除页面继续操作。", "ko": "안전한 계정 삭제 페이지에서 계속 진행할 수 있습니다."],
        "reader_notice": ["en": "Subscriptions are managed on the web or through the provider where you signed up. This app is for research viewing only.", "zh": "订阅与续费请在网页端或原订阅渠道管理，本应用仅用于研究查看。", "ko": "구독 관리는 웹사이트 또는 가입한 채널에서 진행해 주세요. 이 앱은 리서치 조회용입니다."]
    ]
}
