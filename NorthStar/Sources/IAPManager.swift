import Foundation
import StoreKit

@MainActor
final class IAPManager: ObservableObject {
    static let monthlyID = "com.alphapulse.northstar.pro.monthly"
    static let yearlyID = "com.alphapulse.northstar.pro.yearly"
    static let baseURL = "https://app.xuanduzhixuan.com"

    @Published var products: [Product] = []
    @Published var isLoadingProducts = false
    @Published var isPurchasing = false
    @Published var isAuthenticating = false
    @Published var isLoggedIn = false
    @Published var isPro = false
    @Published var entitlementLabel = "Free plan"
    @Published var expiryText = ""
    @Published var userEmail = ""
    @Published var statusMessage = ""
    @Published var lastError = ""

    private let tokenKey = "ns_iap_user_token_v1"
    private var userToken: String {
        get { UserDefaults.standard.string(forKey: tokenKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: tokenKey) }
    }
    private var updatesTask: Task<Void, Never>?

    var monthlyProduct: Product? { products.first { $0.id == Self.monthlyID } }
    var yearlyProduct: Product? { products.first { $0.id == Self.yearlyID } }

    deinit {
        updatesTask?.cancel()
    }

    func start() {
        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                for await result in Transaction.updates {
                    guard let self = self else { return }
                    await self.handleTransactionUpdate(result)
                }
            }
        }
        Task {
            await loadProducts()
            await refreshAccountState()
        }
    }

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let list = try await Product.products(for: [Self.monthlyID, Self.yearlyID])
            products = list.sorted { $0.id < $1.id }
            if list.isEmpty {
                lastError = "Subscription products are temporarily unavailable. Please try again later."
            }
        } catch {
            lastError = "Could not load subscription plans: \(error.localizedDescription)"
        }
    }

    private func makeRequest(path: String, method: String = "GET", body: [String: Any]? = nil, token: String? = nil) -> URLRequest? {
        guard let url = URL(string: Self.baseURL + path) else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(Self.baseURL, forHTTPHeaderField: "Origin")
        req.setValue(Self.baseURL + "/m/", forHTTPHeaderField: "Referer")
        let tk = token ?? userToken
        if !tk.isEmpty {
            req.setValue("Bearer \(tk)", forHTTPHeaderField: "Authorization")
        }
        if let b = body {
            req.httpBody = try? JSONSerialization.data(withJSONObject: b)
        }
        return req
    }

    @discardableResult
    func login(email: String, password: String) async -> Bool {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            lastError = "Please enter your account email and password."
            return false
        }
        isAuthenticating = true
        lastError = ""
        statusMessage = ""
        defer { isAuthenticating = false }

        guard let req = makeRequest(path: "/app/auth/login", method: "POST", body: ["email": cleanEmail, "password": password], token: "") else { return false }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200, let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let detail = json["detail"] as? String {
                    lastError = detail
                } else {
                    lastError = "Sign-in failed (HTTP \(code)). Please check your email and password."
                }
                return false
            }
            guard let token = json["token"] as? String, !token.isEmpty else {
                lastError = "Sign-in response did not include a token."
                return false
            }
            userToken = token
            let userDict = json["user"] as? [String: Any]
            userEmail = (userDict?["email"] as? String) ?? cleanEmail
            isLoggedIn = true
            statusMessage = "Signed in as \(userEmail)"
            await refreshAccountState()
            // 自动把当前 Apple ID 下已有的有效订阅尝试同步到本账号（换机/重装无感恢复）
            await syncEntitlementsSilently()
            return true
        } catch {
            lastError = "Network error during sign-in: \(error.localizedDescription)"
            return false
        }
    }

    func switchAccount() {
        userToken = ""
        isLoggedIn = false
        isPro = false
        userEmail = ""
        entitlementLabel = "Free plan"
        expiryText = ""
        statusMessage = ""
        lastError = ""
    }

    func refreshAccountState() async {
        let tok = userToken
        guard !tok.isEmpty else {
            isLoggedIn = false
            return
        }
        guard let req = makeRequest(path: "/app/iap/me", method: "GET", token: tok) else { return }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401 || code == 403 {
                userToken = ""
                isLoggedIn = false
                return
            }
            guard code == 200, let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            isLoggedIn = true
            if let em = json["email"] as? String, !em.isEmpty {
                userEmail = em
            }
            let ent = (json["entitlement"] as? String) ?? "free"
            if ent == "pro" {
                isPro = true
                entitlementLabel = "Pro Member"
                if let exp = json["expires_at"] as? TimeInterval, exp > 0 {
                    expiryText = "Active until \(formatDate(exp))"
                } else {
                    expiryText = ""
                }
            } else {
                isPro = false
                entitlementLabel = "Free plan"
                let trialLeft = (json["trial_days_left"] as? Int) ?? 0
                if ent == "trial" && trialLeft > 0 {
                    expiryText = "Trial: \(trialLeft) days left"
                } else {
                    expiryText = ""
                }
            }
        } catch {
            // 保留本地缓存状态，网络抖动不闪退
        }
    }

    func purchase(_ product: Product) async {
        guard isLoggedIn, !userToken.isEmpty else {
            lastError = "Please sign in with your NorthStar email account before subscribing."
            return
        }
        isPurchasing = true
        lastError = ""
        statusMessage = "Connecting to App Store..."
        defer { isPurchasing = false }

        var options: Set<Product.PurchaseOption> = []
        if let tokenUUID = await fetchAppAccountTokenUUID() {
            options.insert(.appAccountToken(tokenUUID))
        }

        do {
            let result = try await product.purchase(options: options)
            switch result {
            case .success(let verification):
                await handlePurchaseResult(verification)
            case .userCancelled:
                statusMessage = ""
            case .pending:
                statusMessage = "Your purchase is pending approval. Pro access will activate automatically once approved."
            @unknown default:
                statusMessage = ""
            }
        } catch {
            lastError = "Purchase could not be completed: \(error.localizedDescription)"
            statusMessage = ""
        }
    }

    private func fetchAppAccountTokenUUID() async -> UUID? {
        guard let req = makeRequest(path: "/app/iap/me", method: "GET") else { return nil }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let s = json["app_account_token"] as? String,
              let uuid = UUID(uuidString: s) else {
            return nil
        }
        return uuid
    }

    private func handlePurchaseResult(_ result: VerificationResult<Transaction>) async {
        switch result {
        case .unverified(_, let err):
            lastError = "Apple could not verify the transaction (\(err.localizedDescription)). Please try Restore Purchases."
        case .verified(let tx):
            guard tx.productID == Self.monthlyID || tx.productID == Self.yearlyID else {
                await tx.finish()
                return
            }
            let jws = result.jwsRepresentation
            let synced = await verifyOnServer(jws: jws)
            if synced {
                await tx.finish()
                statusMessage = "Subscription activated! NorthStar Pro is now unlocked on your account."
                await refreshAccountState()
            }
        }
    }

    private func verifyOnServer(jws: String) async -> Bool {
        guard let req = makeRequest(path: "/app/iap/verify", method: "POST", body: ["signed_transaction_info": jws]) else { return false }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200, let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], json["ok"] as? Bool == true {
                return true
            }
            if code == 409 {
                lastError = "This Apple subscription is already linked to a different NorthStar account. Please sign in with that account, or contact support@xuanduzhixuan.com."
            } else if code == 401 {
                lastError = "Your sign-in session expired. Please sign in again."
                userToken = ""
                isLoggedIn = false
            } else {
                lastError = "Could not activate subscription on server (HTTP \(code)). Please tap Restore Purchases."
            }
            return false
        } catch {
            lastError = "Network error while activating subscription. Please tap Restore Purchases."
            return false
        }
    }

    func restorePurchases() async {
        guard isLoggedIn, !userToken.isEmpty else {
            lastError = "Please sign in to your NorthStar account before restoring purchases."
            return
        }
        isPurchasing = true
        lastError = ""
        statusMessage = "Checking your App Store purchases..."
        defer { isPurchasing = false }

        var jwss: [String] = []
        var verifiedTx: [Transaction] = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result {
                if tx.productID == Self.monthlyID || tx.productID == Self.yearlyID, tx.revocationDate == nil {
                    jwss.append(result.jwsRepresentation)
                    verifiedTx.append(tx)
                }
            }
        }
        guard !jwss.isEmpty else {
            statusMessage = ""
            lastError = "No active subscription was found under the Apple ID currently signed in on this iPhone. If you purchased with a different Apple ID, switch that Apple ID in iOS Settings."
            return
        }

        guard let req = makeRequest(path: "/app/iap/restore", method: "POST", body: ["transactions": jwss]) else { return }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200, let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], json["ok"] as? Bool == true {
                for tx in verifiedTx { await tx.finish() }
                await refreshAccountState()
                if isPro {
                    statusMessage = "Purchases restored. NorthStar Pro is active on your account."
                } else {
                    statusMessage = "Checked purchases, but the linked subscription has already expired."
                }
            } else {
                lastError = "Restore failed (HTTP \(code)). Please try again later."
            }
        } catch {
            lastError = "Network error during restore. Please try again."
        }
    }

    private func syncEntitlementsSilently() async {
        guard isLoggedIn, !userToken.isEmpty, !isPro else { return }
        var jwss: [String] = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result {
                if (tx.productID == Self.monthlyID || tx.productID == Self.yearlyID) && tx.revocationDate == nil {
                    jwss.append(result.jwsRepresentation)
                }
            }
        }
        guard !jwss.isEmpty, let req = makeRequest(path: "/app/iap/restore", method: "POST", body: ["transactions": jwss]) else { return }
        if let (data, resp) = try? await URLSession.shared.data(for: req),
           (resp as? HTTPURLResponse)?.statusCode == 200 {
            _ = data
            await refreshAccountState()
        }
    }

    private func handleTransactionUpdate(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let tx) = result else { return }
        guard tx.productID == Self.monthlyID || tx.productID == Self.yearlyID else { return }
        // 仅在用户已登录时自动交付并 finish，避免未绑账号时丢失交付
        if !userToken.isEmpty {
            if await verifyOnServer(jws: result.jwsRepresentation) {
                await tx.finish()
            }
        }
        await refreshAccountState()
    }

    private func formatDate(_ ts: TimeInterval) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date(timeIntervalSince1970: ts))
    }
}
