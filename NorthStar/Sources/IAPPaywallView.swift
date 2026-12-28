import SwiftUI
import StoreKit

struct IAPPaywallView: View {
    @StateObject private var iap = IAPManager()
    @Environment(\.dismiss) private var dismiss

    @State private var emailInput: String = ""
    @State private var passwordInput: String = ""

    var onSyncWebLogin: ((String, String) -> Void)? = nil
    var onOpenLoginPage: (() -> Void)? = nil

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    headerSection

                    if !iap.isLoggedIn {
                        loginSection
                    } else {
                        accountStatusSection
                        plansSection
                    }

                    if !iap.statusMessage.isEmpty {
                        Text(iap.statusMessage)
                            .font(.footnote)
                            .foregroundColor(.green)
                            .padding(.horizontal, 4)
                    }
                    if !iap.lastError.isEmpty {
                        Text(iap.lastError)
                            .font(.footnote)
                            .foregroundColor(.red)
                            .padding(.horizontal, 4)
                    }

                    legalSection
                }
                .padding(20)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Membership")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                iap.start()
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundColor(.teal)
                Text("NorthStar Pro")
                    .font(.system(size: 28, weight: .bold))
            }
            Text("Professional market structure research tools for US equities.")
                .font(.subheadline)
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                benefitRow("Full market structure charts & multi-timeframe analysis")
                benefitRow("Daily structural scan across 2,600+ US stocks")
                benefitRow("Unlimited watchlist symbols & delayed quotes")
                benefitRow("Cross-device access with your NorthStar account")
            }
            .padding(.top, 6)
        }
    }

    private func benefitRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.teal)
                .font(.subheadline)
            Text(text)
                .font(.subheadline)
                .foregroundColor(.primary)
        }
    }

    private var loginSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Link to your NorthStar account")
                .font(.headline)
            Text("Sign in with your existing NorthStar email and password before subscribing so your Pro access is linked to your account across web and iOS.")
                .font(.caption)
                .foregroundColor(.secondary)

            TextField("Email address", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .padding(12)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .cornerRadius(10)

            SecureField("Password", text: $passwordInput)
                .padding(12)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .cornerRadius(10)

            Button {
                Task {
                    let ok = await iap.login(email: emailInput, password: passwordInput)
                    if ok {
                        passwordInput = ""
                        notifyWebSync()
                    }
                }
            } label: {
                HStack {
                    Spacer()
                    if iap.isAuthenticating {
                        ProgressView().tint(.white)
                    } else {
                        Text("Sign In to Continue").fontWeight(.semibold)
                    }
                    Spacer()
                }
                .padding(.vertical, 12)
                .background(Color.teal)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(iap.isAuthenticating)

            if let openLogin = onOpenLoginPage {
                Button("Don't have an account? Open Sign In / Register") {
                    openLogin()
                }
                .font(.caption)
                .foregroundColor(.teal)
            } else {
                Text("Don't have an account yet? Use the Sign in / Register page inside the app to create a free account first.")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground).opacity(0.5))
        .cornerRadius(14)
    }

    private var accountStatusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "person.circle.fill")
                    .foregroundColor(.teal)
                Text(iap.userEmail)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Spacer()
                Button("Switch") {
                    iap.switchAccount()
                }
                .font(.caption)
            }
            HStack {
                Text(iap.entitlementLabel)
                    .font(.headline)
                    .foregroundColor(iap.isPro ? .teal : .primary)
                Spacer()
                if !iap.expiryText.isEmpty {
                    Text(iap.expiryText)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground).opacity(0.5))
        .cornerRadius(12)
    }

    private var plansSection: some View {
        VStack(spacing: 14) {
            if iap.isLoadingProducts {
                HStack {
                    Spacer()
                    ProgressView("Loading plans...")
                    Spacer()
                }
                .padding(.vertical, 20)
            } else {
                if let monthly = iap.monthlyProduct {
                    planCard(
                        title: "Monthly",
                        subtitle: "Auto-renewable monthly subscription",
                        price: monthly.displayPrice + " / month",
                        badge: nil,
                        action: { Task { await purchaseAndSync(monthly) } }
                    )
                }
                if let yearly = iap.yearlyProduct {
                    planCard(
                        title: "Yearly",
                        subtitle: "Auto-renewable yearly subscription",
                        price: yearly.displayPrice + " / year",
                        badge: "Best Value",
                        action: { Task { await purchaseAndSync(yearly) } }
                    )
                }
                if iap.monthlyProduct == nil && iap.yearlyProduct == nil {
                    Button("Reload Plans") {
                        Task { await iap.loadProducts() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.vertical, 8)
                }
            }

            Button {
                Task {
                    await iap.restorePurchases()
                    if iap.isPro { notifyWebSync() }
                }
            } label: {
                Text("Restore Purchases")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.teal, lineWidth: 1.5)
                    )
            }
            .disabled(iap.isPurchasing)
        }
    }

    private func planCard(title: String, subtitle: String, price: String, badge: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.title3.weight(.bold))
                            .foregroundColor(.primary)
                        if let b = badge {
                            Text(b)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.teal.opacity(0.2))
                                .foregroundColor(.teal)
                                .cornerRadius(6)
                        }
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(price)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.teal)
                        .padding(.top, 2)
                }
                Spacer()
                if iap.isPurchasing {
                    ProgressView()
                } else {
                    Image(systemName: "chevron.right")
                        .foregroundColor(.secondary)
                }
            }
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(badge != nil ? Color.teal : Color.gray.opacity(0.25), lineWidth: badge != nil ? 2 : 1)
            )
        }
        .disabled(iap.isPurchasing || iap.isPro)
    }

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Payment will be charged to your Apple ID account at confirmation of purchase. Subscription automatically renews unless it is canceled at least 24 hours before the end of the current period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage and cancel your subscriptions by going to your App Store account settings after purchase.")
                .font(.caption2)
                .foregroundColor(.secondary)

            HStack(spacing: 20) {
                Link("Privacy Policy", destination: URL(string: "https://app.xuanduzhixuan.com/privacy")!)
                    .font(.caption2)
                Link("Terms of Use (EULA)", destination: URL(string: "https://app.xuanduzhixuan.com/terms")!)
                    .font(.caption2)
                Link("Manage Subscription", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                    .font(.caption2)
            }
        }
        .padding(.top, 6)
    }

    private func purchaseAndSync(_ product: Product) async {
        await iap.purchase(product)
        if iap.isPro {
            notifyWebSync()
        }
    }

    private func notifyWebSync() {
        if let token = UserDefaults.standard.string(forKey: "ns_iap_user_token_v1"), !token.isEmpty, !iap.userEmail.isEmpty {
            onSyncWebLogin?(token, iap.userEmail)
        }
    }
}
