//
//  SubscriptionTier.swift
//  HopeCore
//
//  Data Model - Subscription Information
//  Created for LLM-first development
//
//  AGENT NOTES:
//  - Free: max 5 messages/day, demotivation mandatory (1 per 5)
//  - Premium: up to 20 messages/day, no demotivation (optional toggle)
//  - Premium also gets widget updates matching notification schedule
//  - Subscription managed via StoreKit 2 in SubscriptionManager
//

import Foundation

/// Subscription tier information and features
/// Used for display in settings and onboarding
struct SubscriptionInfo {
    let tier: SubscriptionTier
    let features: [FeatureInfo]
    let priceMonthly: String? // e.g., "$4.99"
    let priceYearly: String? // e.g., "$39.99"
}

/// Individual feature with availability by tier
struct FeatureInfo {
    let name: String
    let description: String
    let availableInFree: Bool
    let availableInPremium: Bool
    let iconName: String
}

// MARK: - Subscription Features
extension SubscriptionInfo {
    /// Free tier features
    static let freeTier = SubscriptionInfo(
        tier: .free,
        features: [
            FeatureInfo(
                name: "Daily Messages",
                description: "Up to 5 hopecore messages per day",
                availableInFree: true,
                availableInPremium: true,
                iconName: "message.fill"
            ),
            FeatureInfo(
                name: "Message Categories",
                description: "All resilience, agency, rebuilding, possibility content",
                availableInFree: true,
                availableInPremium: true,
                iconName: "folder.fill"
            ),
            FeatureInfo(
                name: "Demotivation Messages",
                description: "1 challenging message per 5 messages (mandatory)",
                availableInFree: true,
                availableInPremium: false,
                iconName: "exclamationmark.triangle.fill"
            ),
            FeatureInfo(
                name: "Save Messages",
                description: "Bookmark favorite messages",
                availableInFree: true,
                availableInPremium: true,
                iconName: "heart.fill"
            ),
            FeatureInfo(
                name: "Lock Screen Widget",
                description: "Daily message on lock screen (updates once daily)",
                availableInFree: true,
                availableInPremium: true,
                iconName: "lock.fill"
            )
        ],
        priceMonthly: nil,
        priceYearly: nil
    )

    /// Premium tier features
    /// AGENT NOTE: List only features that exist in the app. Audio, sync, offline
    /// downloads and early access were removed because they are not built (App Review 2.3.1).
    static let premiumTier = SubscriptionInfo(
        tier: .premium,
        features: [
            FeatureInfo(
                name: "More Messages",
                description: "Up to 20 hopecore messages per day",
                availableInFree: false,
                availableInPremium: true,
                iconName: "message.badge.fill"
            ),
            FeatureInfo(
                name: "No Demotivation (Default)",
                description: "Challenging messages disabled by default (can enable)",
                availableInFree: false,
                availableInPremium: true,
                iconName: "checkmark.shield.fill"
            )
        ],
        // AGENT NOTE: Prices come from StoreKit (Product.displayPrice) on the paywall.
        // Never hardcode prices here.
        priceMonthly: nil,
        priceYearly: nil
    )

    /// Get subscription info for a specific tier
    static func info(for tier: SubscriptionTier) -> SubscriptionInfo {
        switch tier {
        case .free:
            return freeTier
        case .premium:
            return premiumTier
        }
    }

    /// Compare features between tiers
    static func premiumOnlyFeatures() -> [FeatureInfo] {
        return premiumTier.features.filter { !$0.availableInFree }
    }
}

// MARK: - In-App Purchase Product IDs
/// StoreKit product identifiers
/// AGENT NOTE: Configure these in App Store Connect
enum IAPProductID: String {
    case premiumMonthly = "com.hopecore.premium.monthly"
    case premiumYearly = "com.hopecore.premium.yearly"
    case premiumLifetime = "com.hopecore.premium.lifetime"

    var displayName: String {
        switch self {
        case .premiumMonthly:
            return "Premium Monthly"
        case .premiumYearly:
            return "Premium Yearly"
        case .premiumLifetime:
            return "Premium Lifetime"
        }
    }

    var description: String {
        switch self {
        case .premiumMonthly:
            return "Full access, billed monthly"
        case .premiumYearly:
            return "Full access, billed yearly"
        case .premiumLifetime:
            return "One-time purchase, lifetime access"
        }
    }
}
