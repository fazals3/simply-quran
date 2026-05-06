import SwiftUI
import CoreGraphics

struct QuranPageView: View, Equatable {
    let page: Int
    let size: CGSize          // supplied by parent
    /// when true adds a small horizontal inset; pass false in landscape
    let applyHorizontalMargin: Bool
    let juzInRightCorner: Bool
    @Binding var pageNumberOpacity: Double

    /// Default initializer exposes `applyHorizontalMargin` with a default of `true` and `juzInRightCorner` with a default of `true`
    init(page: Int, size: CGSize, applyHorizontalMargin: Bool = true, juzInRightCorner: Bool = true, pageNumberOpacity: Binding<Double>) {
        self.page = page
        self.size = size
        self.applyHorizontalMargin = applyHorizontalMargin
        self.juzInRightCorner = juzInRightCorner
        self._pageNumberOpacity = pageNumberOpacity
    }

    private var lines: [Line] { QuranStore.shared.lines(for: page) }
    private var fontSize: CGFloat { FontScaler.fontSize(for: size, colorScheme: colorScheme) }
    private var rowH: CGFloat { size.height / FontScaler.calculateOptimalRows(for: size) }

    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var appSettings = AppSettings.shared

    static func == (lhs: QuranPageView, rhs: QuranPageView) -> Bool {
        return lhs.page == rhs.page &&
               abs(lhs.size.width - rhs.size.width) < 1 &&
               abs(lhs.size.height - rhs.size.height) < 1 &&
               lhs.juzInRightCorner == rhs.juzInRightCorner &&
               abs(lhs.pageNumberOpacity - rhs.pageNumberOpacity) < 0.01
    }

    var body: some View {
        // horizontal inset when enabled
        let isIPadPortrait = CrossPlatformHelper.isIPad && !OrientationHelper.getCurrentLandscapeState()
        let horizontalMargin: CGFloat = isIPadPortrait ? 60 : (applyHorizontalMargin ? 12 : 24)
        let effectiveWidth = size.width - horizontalMargin * 2

        ZStack {
            VStack(spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.element.id) { idx, line in
                    let topPad = idx == 0 ? rowH * 0.15 : 0
                    let bottomPad = idx == lines.count - 1 ? rowH * 0.35 : 0

                    LineView(
                        line: line,
                        fontSize: fontSize,
                        rowHeight: rowH,
                        colorScheme: colorScheme,
                        page: page,
                        maxWidth: effectiveWidth,
                        textStyle: appSettings.textStyle
                    )
                    .frame(height: rowH)
                    .padding(.top, topPad)
                    .padding(.bottom, bottomPad)
                }
            }
            .frame(width: effectiveWidth, height: size.height)
            .padding(.horizontal, horizontalMargin)
            .environment(\.layoutDirection, .rightToLeft)

            if appSettings.showPageNumberOverlay {
                InteractivePageNumberOverlay(
                    pageNumber: page,
                    isLandscape: false,
                    pagePosition: nil,
                    sharedOpacity: $pageNumberOpacity
                )
            }
            
            if appSettings.showJuzNumberOverlay {
                JuzNumberOverlay(
                    page: page,
                    alignRight: juzInRightCorner,
                    sharedOpacity: $pageNumberOpacity
                )
            }
        }
        .id("\(page)-\(colorScheme)-\(Int(size.width))-\(Int(size.height))")
    }
}

private struct LineView: View, Equatable {
    let line: Line
    let fontSize: CGFloat
    let rowHeight: CGFloat
    let colorScheme: ColorScheme
    let page: Int
    let maxWidth: CGFloat
    let textStyle: AppSettings.TextStyle
    @StateObject private var appSettings = AppSettings.shared

    static func == (lhs: LineView, rhs: LineView) -> Bool {
        return lhs.line == rhs.line &&
               abs(lhs.fontSize - rhs.fontSize) < 0.1 &&
               abs(lhs.rowHeight - rhs.rowHeight) < 0.1 &&
               lhs.colorScheme == rhs.colorScheme &&
               lhs.page == rhs.page &&
               abs(lhs.maxWidth - rhs.maxWidth) < 1 &&
               lhs.textStyle == rhs.textStyle
    }

    var body: some View {
        Group {
            if line.lineType == .surah_name {
                SurahNameBorderView(
                    surahName: line.text,
                    fontName: PageFontLoader.shared.surahFont,
                    fontSize: fontSize * 1.35
                )
                .frame(width: maxWidth, height: rowHeight)

            } else if line.lineType == .basmallah {
                Text(line.text)
                    .font(.custom(PageFontLoader.shared.bismillahFont, size: fontSize * 1.4))
                    .frame(width: maxWidth, alignment: .center)

            } else {
                // Ayah text
                // Center everything on pages 1 & 2 or lines marked centered
                if line.isCentered || page <= 2 {
                    // Center this ayah
                    if textStyle.usesNPageFonts {
                        Text(line.text)
                            .font(.custom(NPageFontLoader.shared.fontName(forPage: page), size: fontSize))
                            .frame(width: maxWidth, height: rowHeight, alignment: .center)

                    } else if textStyle.usesPageFonts {
                        Text(line.text)
                            .font(.custom(PageFontLoader.shared.fontName(forPage: page, darkMode: colorScheme == .dark), size: fontSize))
                            .frame(width: maxWidth, height: rowHeight, alignment: .center)

                    } else {
                        Text(line.text)
                            .font(.system(size: fontSize, design: .default))
                            .frame(width: maxWidth, height: rowHeight, alignment: .center)
                    }
                    
                } else if textStyle.usesNPageFonts {
                     JustifiedLineView(
                         text: line.text,
                         fontName: NPageFontLoader.shared.fontName(forPage: page),
                         fontSize: fontSize,
                         maxWidth: maxWidth,
                         textColor: appSettings.fontColorMode == .bidahDalalah
                            ? (appSettings.customFontColor(for: colorScheme) ?? (colorScheme == .dark ? .white : .black))
                            : (colorScheme == .dark ? .white : .black)
                     )

                } else if textStyle.usesPageFonts {
                     JustifiedLineView(
                         text: line.text,
                         fontName: PageFontLoader.shared.fontName(forPage: page, darkMode: colorScheme == .dark),
                         fontSize: fontSize,
                         maxWidth: maxWidth,
                         textColor: colorScheme == .dark ? .white : .black
                     )

                } else {
                     Text(line.text)
                         .font(.system(size: fontSize, design: .default))
                         .frame(width: maxWidth, height: rowHeight, alignment: .center)
                 }
             }
         }
         .allowsHitTesting(false)
     }
}
