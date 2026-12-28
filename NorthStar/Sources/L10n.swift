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
        "done": ["en": "Done", "zh": "完成", "ko": "완료"],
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
        "watchlist_footer": ["en": "Stock quotes may be delayed and are shown with their quote timestamp. Cached on device for offline viewing. Tap a symbol to open its structure chart. For informational purposes only, not investment advice.", "zh": "股价行情可能存在延迟并标注行情时间，支持本机缓存离线查看；点击股票打开结构大图。仅供参考，不构成投资建议。", "ko": "주식 시세는 지연될 수 있으며 시세 시각과 함께 표시됩니다. 종목을 누륨면 구조 차트로 이동합니다. 투자 조언이 아닙니다."],
        "offline_note": ["en": "Offline mode: showing last saved prices.", "zh": "离线模式：显示上次保存的行情。", "ko": "오프라인 모드: 마지막 저장 시세를 표시합니다."],
        "notifications": ["en": "Notifications", "zh": "通知", "ko": "알림"],
        "daily_reminder": ["en": "Daily Research Reminder", "zh": "每日研究提醒", "ko": "일일 리서치 알림"],
        "notify_denied": ["en": "Notifications are disabled in iOS Settings. Enable them in iOS Settings -> Notifications -> NorthStar to receive reminders.", "zh": "通知权限已在系统设置中关闭，请在 iOS 设置中允许通知以接收提醒。", "ko": "iOS 설정에서 알림이 꺼져 있습니다. 설정에서 알림을 허용해 주세요."],
        "clear_cache": ["en": "Clear Web Cache", "zh": "清空网页缓存", "ko": "웹 캐시 비우기"],
        "cache_cleared": ["en": "Web cache cleared. Your sign-in and watchlist were kept.", "zh": "网页缓存已清理，登录状态和自选股已保留。", "ko": "웹 캐시가 비워졌습니다. 로그인과 관심종목은 유지됩니다."],
        "account": ["en": "Account & Data", "zh": "账号与数据", "ko": "계정 및 데이터"],
        "sign_in": ["en": "Sign in to NorthStar", "zh": "登录 NorthStar 账号", "ko": "NorthStar 로그인"],
        "delete_account": ["en": "Delete Account", "zh": "删除账号", "ko": "계정 삭제"],
        "delete_confirm_title": ["en": "Delete your account?", "zh": "确认删除账号？", "ko": "계정을 삭제하시겠습니까?"],
        "delete_confirm_msg": ["en": "This permanently deletes your account and personal data on our servers. This action cannot be undone. You will verify your identity and confirm on the next page.", "zh": "此操作将永久删除服务器上的账号与个人数据且不可恢复。接下来请验证身份并在下一页确认。", "ko": "이 작업은 서버의 계정과 개인 데이터를 영구적으로 삭제하며 되돌릴 수 없습니다."],
        "continue": ["en": "Continue", "zh": "继续", "ko": "계속"],
        "about": ["en": "About", "zh": "关于", "ko": "정보"],
        "version": ["en": "Version", "zh": "版本", "ko": "버전"],
        "privacy_policy": ["en": "Privacy Policy", "zh": "隐私政策", "ko": "개인정보 처리방침"],
        "terms": ["en": "Terms of Service", "zh": "服务条款", "ko": "이용약관"],
        "support": ["en": "Support", "zh": "联系客服", "ko": "고객 지원"],
        "research_disclaimer": ["en": "Research data and quotes are for informational purposes only and are not investment advice.", "zh": "研究数据与行情仅供参考，不构成投资建议。", "ko": "리서치 데이터와 시세는 참고용이며 투자 조언이 아닙니다."],
        "faceid_reason": ["en": "Confirm your identity to delete account data.", "zh": "请验证身份以删除账号数据。", "ko": "계정 데이터 삭제를 위해 본인 인증을 진행해 주세요."],
        "bio_failed": ["en": "Identity check failed or was cancelled.", "zh": "身份验证未通过或已取消。", "ko": "본인 인증이 실패하거나 취소되었습니다."],
        "bio_continue_web": ["en": "You can still continue on the secure account deletion page.", "zh": "你仍可前往安全账号删除页面继续操作。", "ko": "안전한 계정 삭제 페이지에서 계속 진행할 수 있습니다."]
    ]
}
