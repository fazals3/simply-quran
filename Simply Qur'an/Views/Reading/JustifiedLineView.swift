import SwiftUI
import UIKit

/// Splits an Arabic line by thin spaces, measures each word, and
/// inserts fixed‐width spacers so the text exactly fills maxWidth.
struct JustifiedLineView: View {
    let text: String
    let fontName: String
    let fontSize: CGFloat
    let maxWidth: CGFloat
    let textColor: Color

    var body: some View {
        // Separator used in the plist to join words
        let separator = "\u{2009}\u{2009}"
        let words = text.components(separatedBy: separator)
        
        // Use UIFont to measure each word’s width
        let uiFont = UIFont(name: fontName, size: fontSize) ?? UIFont.systemFont(ofSize: fontSize)
        let wordWidths = words.map { word in
            // boundingRect can be more accurate but size(withAttributes:) is fine here
            (word as NSString).size(withAttributes: [.font: uiFont]).width
        }
        
        let totalWordsWidth = wordWidths.reduce(0, +)
        // Number of gaps = words.count - 1 (minimum 1 to avoid division by zero)
        let gaps = max(words.count - 1, 1)
        // Compute exact gap width to fill the line
        let gapWidth = max(0, (maxWidth - totalWordsWidth) / CGFloat(gaps))
        
        HStack(spacing: 0) {
            ForEach(Array(zip(words.indices, words)), id: \.0) { idx, word in
                Text(word)
                    .font(.custom(fontName, size: fontSize))
                    .foregroundColor(textColor)
                    .fixedSize()
                
                // Add a fixed-width spacer after each word except the last
                if idx < words.count - 1 {
                    Spacer()
                        .frame(width: gapWidth)
                }
            }
        }
        .frame(width: maxWidth, alignment: .center)
        .environment(\.layoutDirection, .rightToLeft)
    }
}