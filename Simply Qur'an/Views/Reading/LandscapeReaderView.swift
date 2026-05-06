import SwiftUI

/// Displays a *pair* of pages in landscape (next page on the left, current page on the right).
struct LandscapeReaderView: View {
    /// The *right-hand* page of the pair (odd-numbered page in a mushaf).
    let firstPage: Int
    let size: CGSize
    @Binding var pageNumberOpacity: Double
    
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var appSettings = AppSettings.shared
    

    // MARK: – Body
    var body: some View {
        ZStack {
            // Page background - now transparent to show ContentView background
            Color.clear
            
            HStack(spacing: 0) {
            // Show the *even* page on the left
            QuranPageView(
                page: firstPage + 1,
                size: half(size),
                applyHorizontalMargin: true,
                juzInRightCorner: false,
                pageNumberOpacity: $pageNumberOpacity
            )
            .frame(width: size.width / 2, height: size.height)
            .compositingGroup()
            .drawingGroup()
                
            // Show the *odd* (current) page on the right
            QuranPageView(
                page: firstPage,
                size: half(size),
                applyHorizontalMargin: true,
                juzInRightCorner: true,
                pageNumberOpacity: $pageNumberOpacity
            )
            .frame(width: size.width / 2, height: size.height)
            .compositingGroup()
            .drawingGroup()
            }
            .padding(.top, 20)
        }
        .clipped()
    }

    // MARK: – Helpers
    private func half(_ full: CGSize) -> CGSize {
        .init(width: (full.width * 0.96) / 2, height: full.height)
    }
}