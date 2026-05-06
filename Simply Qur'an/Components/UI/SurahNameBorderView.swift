//
//  SurahNameBorderView.swift
//  Simply Qur'an
//
//  Created by Fazal Shaikh on 6/8/25.
//


import SwiftUI

struct SurahNameBorderView: View {
    let surahName: String
    let fontName: String
    let fontSize: CGFloat
    
    @StateObject private var appSettings = AppSettings.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            // Surah border background image
            Image("surah_border")
                .renderingMode(.original)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .accessibilityHidden(true) // Hide decorative element from VoiceOver

            // The Surah text, centered over the border
            Text(surahName)
                .font(.custom(fontName, size: fontSize))
                .foregroundColor(surahTextColor)
                .padding(.horizontal, AppConstants.Layout.defaultPadding + 6)
                .accessibilityLabel("Surah name: \(surahName)")
                .accessibilityAddTraits(.isHeader)
        }
        .clipped(antialiased: false) // Allow overflow for surah name glyphs
        .accessibilityElement(children: .combine)
    }
    
    private var surahTextColor: Color {
        // In traditional mode, handle colors properly
        if appSettings.textStyle == .traditional {
            if appSettings.fontColorMode == .bidahDalalah {
                // Use custom colors when in Bid'ah Dalalah mode
                return colorScheme == .dark ? appSettings.customDarkFontColor : appSettings.customLightFontColor
            } else {
                // In normal mode, adapt to color scheme
                return colorScheme == .dark ? .white : .black
            }
        } else {
            // For Tajweed mode, use the default SurahName color
            return Color("SurahName")
        }
    }
}
