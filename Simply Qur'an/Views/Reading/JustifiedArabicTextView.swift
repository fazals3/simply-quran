import SwiftUI
import UIKit

/// A view that displays a single line of Arabic text, justified to fill the full width.
/// It uses a UILabel underneath to leverage UIKit's superior text justification capabilities,
/// especially for right-to-left languages.
struct JustifiedArabicTextView: UIViewRepresentable {
    let text: String
    let fontName: String
    let fontSize: CGFloat
    let textColor: Color

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.textAlignment = .justified
        label.numberOfLines = 1
        label.lineBreakMode = .byClipping // Avoid truncating text
        label.backgroundColor = .clear
        return label
    }

    func updateUIView(_ uiView: UILabel, context: Context) {
        guard let font = UIFont(name: fontName, size: fontSize) else {
            // Fallback if font isn't found
            uiView.font = .systemFont(ofSize: fontSize)
            uiView.text = text
            return
        }

        // The text from the plist uses a custom separator. We replace it with a standard
        // space to allow UIKit's justification engine to work correctly.
        let textForJustification = text.replacingOccurrences(of: "\u{2009}\u{2009}", with: " ")

        let paragraphStyle = NSMutableParagraphStyle()
        // This is the key for correct justification of RTL text.
        paragraphStyle.alignment = .justified
        paragraphStyle.baseWritingDirection = .rightToLeft

        let attributedString = NSAttributedString(
            string: textForJustification,
            attributes: [
                .font: font,
                .foregroundColor: UIColor(textColor),
                .paragraphStyle: paragraphStyle
            ]
        )

        uiView.attributedText = attributedString
    }
}