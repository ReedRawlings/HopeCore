//
//  SubscriptionManager.swift
//  HopeCore
//
//  Service - Subscription and In-App Purchase Management
//  Created for LLM-first development
//
//  AGENT NOTES:
//  - StoreKit 2: loads products, buys, restores, and listens for Transaction.updates
//  - Products: com.hopecore.premium.monthly / .yearly (auto-renewable) and
//    .lifetime (non-consumable). They must exist in App Store Connect; for local
//    testing select HopeCore.storekit (repo root) in the scheme's Run options.
//  - StoreKit is the source of truth. `syncPreferences(in:)` copies the result into
//    UserPreferences (subscriptionTier / subscriptionExpiryDate) because the rest of
//    the app and the widget read UserPreferences.isPremium.
//  - `statusCheckCount` goes up after each finished status check. AppRootView syncs
//    on it, so prefs are never downgraded before the first check has finished.
//  - Lifetime purchase = premium with expiryDate nil.
//

import Foundation
import StoreKit
import SwiftData
import WidgetKit

/// Manages subscription state and purchases
/// Singleton service for centralized subscription logic
@Observable
class SubscriptionManager {
    static let shared = SubscriptionManager()

    /// Current subscription status
    var subscriptionStatus: SubscriptionStatus = .free

    /// Increments each time a status check finishes (0 = not checked yet)
    var statusCheckCount = 0

    /// Available products for purchase, sorted by price (low to high)
    var availableProducts: [Product] = []

    /// Whether products are currently loading
    var isLoadingProducts = false

    /// Whether a purchase or restore is in progress
    var isPurchasing = false

    /// Error message if purchase fails
    var purchaseError: String?

    /// Active subscription tier
    var currentTier: SubscriptionTier {
        subscriptionStatus.isPremium ? .premium : .free
    }

    // Product IDs from App Store Connect
    private let productIDs = [
        IAPProductID.premiumMonthly.rawValue,
        IAPProductID.premiumYearly.rawValue,
        IAPProductID.premiumLifetime.rawValue
    ]

    /// Listens for transactions made outside the paywall (renewals, refunds,
    /// Ask to Buy approvals, purchases on another device)
    private var updatesTask: Task<Void, Never>?

    private init() {
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self.checkSubscriptionStatus()
            }
        }

        Task {
            await loadProducts()
            await checkSubscriptionStatus()
        }
    }

    // MARK: - Product Loading

    /// Load available products from App Store
    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }

        do {
            let products = try await Product.products(for: productIDs)
            availableProducts = products.sorted { $0.price < $1.price }
        } catch {
            print("Failed to load products: \(error)")
        }
    }

    // MARK: - Product Helpers

    var monthlyProduct: Product? {
        availableProducts.first { $0.id == IAPProductID.premiumMonthly.rawValue }
    }

    var yearlyProduct: Product? {
        availableProducts.first { $0.id == IAPProductID.premiumYearly.rawValue }
    }

    /// Percent saved by the yearly plan against 12 months of the monthly plan.
    /// Calculated from real store prices, never hardcoded.
    func yearlySavingsPercent() -> Int? {
        guard let monthly = monthlyProduct, let yearly = yearlyProduct else { return nil }
        let twelveMonths = monthly.price * 12
        guard twelveMonths > 0 else { return nil }
        let ratio = (twelveMonths - yearly.price) / twelveMonths
        let percent = NSDecimalNumber(decimal: ratio * 100).intValue
        return percent > 0 ? percent : nil
    }

    // MARK: - Subscription Status

    /// Check current entitlements and update `subscriptionStatus`
    func checkSubscriptionStatus() async {
        var hasLifetime = false
        var latestExpiry: Date?

        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else {
                continue
            }

            if let expirationDate = transaction.expirationDate {
                if expirationDate > Date(), expirationDate > (latestExpiry ?? .distantPast) {
                    latestExpiry = expirationDate
                }
            } else {
                // Non-consumable (lifetime) has no expiration date
                hasLifetime = true
            }
        }

        if hasLifetime {
            subscriptionStatus = .premium(expiryDate: nil)
        } else if let latestExpiry {
            subscriptionStatus = .premium(expiryDate: latestExpiry)
        } else {
            subscriptionStatus = .free
        }
        statusCheckCount += 1
    }

    /// Verify transaction signature
    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw SubscriptionError.failedVerification
        case .verified(let safe):
            return safe
        }
    }

    // MARK: - Purchase Flow

    /// Purchase a product
    /// - Returns: true if the purchase finished and premium is now active
    @discardableResult
    func purchase(_ product: Product) async throws -> Bool {
        isPurchasing = true
        purchaseError = nil
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()

            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await checkSubscriptionStatus()
                return subscriptionStatus.isPremium

            case .userCancelled:
                return false

            case .pending:
                purchaseError = "Your purchase is waiting for approval. Premium unlocks when it is approved."
                return false

            @unknown default:
                purchaseError = "The purchase did not finish. Please try again."
                return false
            }
        } catch {
            purchaseError = error.localizedDescription
            throw error
        }
    }

    /// Restore previous purchases
    func restorePurchases() async throws {
        isPurchasing = true
        purchaseError = nil
        defer { isPurchasing = false }

        do {
            try await AppStore.sync()
            await checkSubscriptionStatus()
            if !subscriptionStatus.isPremium {
                purchaseError = "No active purchase was found for this Apple Account."
            }
        } catch {
            purchaseError = "Purchases could not be restored. Check your connection and try again."
            throw error
        }
    }

    // MARK: - Subscription Features

    /// Check if a feature is available for current tier
    func isFeatureAvailable(_ feature: PremiumFeature) -> Bool {
        subscriptionStatus.isPremium || feature.availableInFree
    }

    /// Get maximum messages per day for current tier
    var maxMessagesPerDay: Int {
        currentTier.maxMessagesPerDay
    }

    /// Whether demotivation messages are mandatory
    var demotivationMandatory: Bool {
        !subscriptionStatus.isPremium
    }

    // MARK: - UserPreferences Integration

    /// Copy the StoreKit status into UserPreferences, then update the widget.
    /// AGENT NOTE: Called by AppRootView after every finished status check.
    func syncPreferences(in context: ModelContext) {
        guard statusCheckCount > 0 else { return }
        guard let preferences = try? context.fetch(FetchDescriptor<UserPreferences>()).first else { return }

        let wasPremium = preferences.isPremium
        updatePreferences(preferences)

        do {
            try context.save()
        } catch {
            print("Failed to save subscription status: \(error)")
        }

        if wasPremium != preferences.isPremium {
            WidgetDataStore.updatePremiumStatus(preferences.isPremium)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Update user preferences based on subscription
    /// AGENT NOTE: Changes demotivation and message count only when the tier
    /// changes, so a premium user's own choices are kept on every launch.
    func updatePreferences(_ preferences: UserPreferences) {
        let previousTier = preferences.subscriptionTier

        switch subscriptionStatus {
        case .free:
            preferences.subscriptionTier = SubscriptionTier.free.rawValue
            preferences.subscriptionExpiryDate = nil
            // Mandatory for free users
            preferences.demotivationEnabled = true
            if preferences.messagesPerDay > SubscriptionTier.free.maxMessagesPerDay {
                preferences.messagesPerDay = SubscriptionTier.free.maxMessagesPerDay
            }

        case .premium(let expiryDate):
            preferences.subscriptionTier = SubscriptionTier.premium.rawValue
            preferences.subscriptionExpiryDate = expiryDate
            if previousTier != SubscriptionTier.premium.rawValue {
                // New premium user: demotivation off by default (can turn back on)
                preferences.demotivationEnabled = false
            }
            if preferences.messagesPerDay > SubscriptionTier.premium.maxMessagesPerDay {
                preferences.messagesPerDay = SubscriptionTier.premium.maxMessagesPerDay
            }
        }
    }
}

// MARK: - Subscription Status Enum
enum SubscriptionStatus: Equatable {
    case free
    /// expiryDate is nil for the lifetime purchase
    case premium(expiryDate: Date?)

    var displayName: String {
        switch self {
        case .free:
            return "Free"
        case .premium:
            return "Premium"
        }
    }

    var isPremium: Bool {
        if case .premium = self {
            return true
        }
        return false
    }
}

// MARK: - Premium Features
enum PremiumFeature {
    case unlimitedMessages // Up to 20/day
    case categoryFiltering
    case noDemotivation
    case priorityWidgets
    case offlineAudio
    case premiumAudioContent
    case earlyAccess

    var availableInFree: Bool {
        return false // All features are premium-only
    }

    var displayName: String {
        switch self {
        case .unlimitedMessages:
            return "Unlimited Messages"
        case .categoryFiltering:
            return "Category Filtering"
        case .noDemotivation:
            return "No Demotivation Messages"
        case .priorityWidgets:
            return "Priority Widget Updates"
        case .offlineAudio:
            return "Offline Audio"
        case .premiumAudioContent:
            return "Premium Audio Content"
        case .earlyAccess:
            return "Early Access"
        }
    }
}

// MARK: - Subscription Errors
enum SubscriptionError: Error {
    case failedVerification
    case networkError
    case productNotFound
    case purchaseFailed

    var localizedDescription: String {
        switch self {
        case .failedVerification:
            return "Failed to verify purchase"
        case .networkError:
            return "Network error occurred"
        case .productNotFound:
            return "Product not found"
        case .purchaseFailed:
            return "Purchase failed"
        }
    }
}
