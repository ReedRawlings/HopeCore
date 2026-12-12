//
//  BottomControlsOverlay.swift
//  HopeCore
//
//  Component - Bottom Liquid Glass Controls Overlay
//  Created for LLM-first development
//
//  AGENT NOTES:
//  - Liquid Glass overlay positioned at bottom of screen (iOS 26+)
//  - Contains control buttons: Saved Messages, Share, Music, Settings
//  - Music button shows only when Constants.Features.audioLibraryEnabled is true
//  - Uses .glassEffect() for native Apple Liquid Glass with dynamic blur
//  - Respects safe area insets for proper positioning
//  - Button styling follows design system with 44pt tap targets
//

import SwiftUI

/// Bottom overlay with glass morphism effect containing app controls
struct BottomControlsOverlay: View {
    // MARK: - Bindings

    /// Show saved messages view
    @Binding var showSavedMessages: Bool

    /// Show audio player
    @Binding var showAudioPlayer: Bool

    /// Show settings
    @Binding var showSettings: Bool

    /// Callback when share button is tapped
    var onShare: () -> Void

    // MARK: - Body

    var body: some View {
        VStack {
            Spacer()

            // Glass morphism control bar
            HStack(spacing: Spacing.xxl) {
                // Favorites/Heart Button
                Button(action: {
                    showSavedMessages = true
                    HapticFeedback.buttonPress()
                }) {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 28))
                            .foregroundColor(AccentColors.primary)
                            .frame(width: ComponentSpacing.minTapTarget, height: ComponentSpacing.minTapTarget)
                    }
                }

                // Share Button
                Button(action: {
                    HapticFeedback.messageShared()
                    onShare()
                }) {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 28))
                            .foregroundColor(TextColors.primary)
                            .frame(width: ComponentSpacing.minTapTarget, height: ComponentSpacing.minTapTarget)
                    }
                }

                // Music Button (hidden until real audio is hosted)
                if Constants.Features.audioLibraryEnabled {
                    Button(action: {
                        withAnimation(.spring(response: 0.3)) {
                            showAudioPlayer.toggle()
                        }
                        HapticFeedback.buttonPress()
                    }) {
                        VStack(spacing: Spacing.xs) {
                            Image(systemName: "music.note")
                                .font(.system(size: 28))
                                .foregroundColor(TextColors.primary)
                                .frame(width: ComponentSpacing.minTapTarget, height: ComponentSpacing.minTapTarget)
                        }
                    }
                }

                // Settings Button
                Button(action: {
                    showSettings = true
                    HapticFeedback.buttonPress()
                }) {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 28))
                            .foregroundColor(TextColors.primary)
                            .frame(width: ComponentSpacing.minTapTarget, height: ComponentSpacing.minTapTarget)
                    }
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.sm)
            .glassEffect(in: .rect(cornerRadius: ComponentSpacing.cardCornerRadius))
            .padding(.horizontal, ScreenLayout.horizontalMargin)
            .padding(.bottom, Spacing.md)
        }
    }
}

// MARK: - Preview

#Preview("Bottom Controls Overlay") {
    ZStack {
        // Background to show glass effect
        BackgroundColors.primary
            .ignoresSafeArea()

        // Sample content behind overlay
        VStack {
            Text("Content behind overlay")
                .foregroundColor(TextColors.primary)
        }

        // Overlay
        BottomControlsOverlay(
            showSavedMessages: .constant(false),
            showAudioPlayer: .constant(false),
            showSettings: .constant(false),
            onShare: {}
        )
    }
}
