//
//  PaywallView.swift
//  HopeCore
//
//  View - Premium Paywall
//  Created for LLM-first development
//
//  AGENT NOTES:
//  - Opened from Settings ("Upgrade to Premium"). Replaces the old stub sheet.
//  - Plans, prices and periods come from StoreKit (SubscriptionManager.availableProducts).
//    Never hardcode a price.
//  - App Review guideline 3.1.2 needs, on this screen: price, billing period,
//    auto-renewal terms, how to cancel, Restore Purchases, and links to the
//    Terms of Use and Privacy Policy. Keep all of them when you change this view.
//  - Features list: only things that exist in the app. Do not add audio, sync,
//    offline downloads or "early access" until they are built.
//  - No free trial is configured. If one is added in App Store Connect, add the
//    trial wording to `disclosure(for:)` (see Moodlet PremiumFeatureGate for a model).
//

import SwiftUI
import StoreKit

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss

    private var subscriptionManager = SubscriptionManager.shared

    @State private var selectedProductID: String?
    @State private var showError = false
    @State private var errorMessage = ""

    private var products: [Product] {
        subscriptionManager.availableProducts
    }

    private var selectedProduct: Product? {
        products.first { $0.id == selectedProductID }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundColors.primary
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: Spacing.xl) {
                        header
                        features
                        purchaseSection
                    }
                    .padding(.horizontal, ScreenLayout.horizontalMargin)
                    .padding(.bottom, ScreenLayout.bottomMargin)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .task(id: products.map(\.id)) {
            if products.isEmpty && !subscriptionManager.isLoadingProducts {
                await subscriptionManager.loadProducts()
            }
            if selectedProductID == nil {
                selectedProductID = (subscriptionManager.yearlyProduct ?? products.first)?.id
            }
        }
        .alert("Purchase did not go through", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: "star.circle.fill")
                .font(.system(size: 72))
                .foregroundColor(AccentColors.warmth)
                .padding(.top, Spacing.xl)

            Text("HopeCore Premium")
                .font(AppFonts.display)
                .foregroundColor(TextColors.primary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Features

    private var features: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            featureRow(icon: "envelope.fill", text: "Up to 20 messages a day (free: 5)")
            featureRow(icon: "xmark.circle.fill", text: "Turn off the demotivation messages")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(AccentColors.primary)
                .frame(width: 32)

            Text(text)
                .font(AppFonts.regularBody)
                .foregroundColor(TextColors.primary)

            Spacer()
        }
    }

    // MARK: - Purchase Section

    private var purchaseSection: some View {
        VStack(spacing: Spacing.md) {
            if products.isEmpty {
                productsUnavailable
            } else {
                VStack(spacing: Spacing.sm) {
                    ForEach(products, id: \.id) { product in
                        planOption(product)
                    }
                }

                Button(action: purchase) {
                    Group {
                        if subscriptionManager.isPurchasing {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text(buttonTitle)
                        }
                    }
                    .primaryButtonStyle()
                }
                .disabled(selectedProduct == nil || subscriptionManager.isPurchasing)

                if let product = selectedProduct {
                    Text(PaywallText.disclosure(for: product))
                        .font(AppFonts.caption)
                        .foregroundColor(TextColors.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button("Restore Purchases", action: restore)
                .font(AppFonts.buttonSecondary)
                .foregroundColor(TextColors.secondary)
                .disabled(subscriptionManager.isPurchasing)

            HStack(spacing: Spacing.md) {
                Link("Terms of Use", destination: Constants.Links.termsOfUse)
                Text("·")
                    .foregroundColor(TextColors.tertiary)
                Link("Privacy Policy", destination: Constants.Links.privacyPolicy)
            }
            .font(AppFonts.caption)
            .foregroundColor(TextColors.secondary)
        }
    }

    private var productsUnavailable: some View {
        VStack(spacing: Spacing.sm) {
            if subscriptionManager.isLoadingProducts {
                ProgressView()
            } else {
                Text("Prices could not be loaded. Check your connection and try again.")
                    .font(AppFonts.smallBody)
                    .foregroundColor(TextColors.secondary)
                    .multilineTextAlignment(.center)

                Button("Try Again") {
                    Task { await subscriptionManager.loadProducts() }
                }
                .font(AppFonts.buttonSecondary)
                .foregroundColor(AccentColors.primary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.lg)
    }

    // MARK: - Plan Option

    private func planOption(_ product: Product) -> some View {
        let isSelected = product.id == selectedProductID

        return Button {
            HapticFeedback.selection()
            selectedProductID = product.id
        } label: {
            HStack(spacing: Spacing.md) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(isSelected ? AccentColors.primary : TextColors.tertiary)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: Spacing.xs) {
                        Text(PaywallText.planName(for: product))
                            .font(AppFonts.subtitle)
                            .foregroundColor(TextColors.primary)

                        if let badge = badge(for: product) {
                            Text(badge)
                                .font(AppFonts.caption)
                                .foregroundColor(.white)
                                .padding(.horizontal, Spacing.xs)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(AccentColors.warmth))
                        }
                    }

                    Text(PaywallText.priceLine(for: product))
                        .font(AppFonts.smallBody)
                        .foregroundColor(TextColors.secondary)
                }

                Spacer()
            }
            .padding(Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: ComponentSpacing.smallCornerRadius)
                    .fill(BackgroundColors.elevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: ComponentSpacing.smallCornerRadius)
                    .stroke(isSelected ? AccentColors.primary : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    private func badge(for product: Product) -> String? {
        guard product.id == IAPProductID.premiumYearly.rawValue,
              let percent = subscriptionManager.yearlySavingsPercent() else { return nil }
        return "Save \(percent)%"
    }

    private var buttonTitle: String {
        guard let product = selectedProduct else { return "Continue" }
        return product.subscription == nil ? "Buy Once" : "Subscribe"
    }

    // MARK: - Actions

    private func purchase() {
        guard let product = selectedProduct else { return }
        HapticFeedback.buttonPress()
        Task {
            do {
                let unlocked = try await subscriptionManager.purchase(product)
                if unlocked {
                    HapticFeedback.success()
                    dismiss()
                } else if let message = subscriptionManager.purchaseError {
                    errorMessage = message
                    showError = true
                }
            } catch {
                errorMessage = subscriptionManager.purchaseError ?? error.localizedDescription
                showError = true
            }
        }
    }

    private func restore() {
        HapticFeedback.buttonPress()
        Task {
            try? await subscriptionManager.restorePurchases()
            if subscriptionManager.subscriptionStatus.isPremium {
                HapticFeedback.success()
                dismiss()
            } else if let message = subscriptionManager.purchaseError {
                errorMessage = message
                showError = true
            }
        }
    }
}

// MARK: - Paywall Text

/// Plan names, price lines and the 3.1.2 disclosure, built from StoreKit data
enum PaywallText {
    static func planName(for product: Product) -> String {
        IAPProductID(rawValue: product.id)?.displayName ?? product.displayName
    }

    /// e.g. "$4.99 per month" or "$59.99, one-time purchase"
    static func priceLine(for product: Product) -> String {
        guard let subscription = product.subscription else {
            return "\(product.displayPrice), one-time purchase"
        }
        return "\(product.displayPrice) per \(periodText(subscription.subscriptionPeriod))"
    }

    /// Full disclosure text shown under the purchase button
    static func disclosure(for product: Product) -> String {
        guard let subscription = product.subscription else {
            return "One-time payment of \(product.displayPrice), charged to your Apple Account. This is not a subscription and does not renew."
        }
        let period = periodText(subscription.subscriptionPeriod)
        return "\(product.displayPrice) per \(period). Payment is charged to your Apple Account when you confirm the purchase. The subscription renews automatically at the same price for each \(period) unless you cancel at least 24 hours before the end of the current period. You can manage or cancel it at any time in your Apple Account settings."
    }

    /// "month", "year", "3 months", ...
    static func periodText(_ period: Product.SubscriptionPeriod) -> String {
        let unit: String
        switch period.unit {
        case .day: unit = "day"
        case .week: unit = "week"
        case .month: unit = "month"
        case .year: unit = "year"
        @unknown default: unit = "period"
        }
        return period.value == 1 ? unit : "\(period.value) \(unit)s"
    }
}

// MARK: - Preview

#Preview {
    PaywallView()
}
