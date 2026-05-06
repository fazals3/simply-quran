
import Foundation

struct SearchNormalizer {
    
    /// A list of common prefixes to be removed from search queries and indexed text.
    private static let prefixesToRemove = ["al-", "as-", "ar-", "an-", "at-", "ad-", "az-", "ash-"]
    
    /**
     Normalizes a string for searching by converting it to lowercase, removing specific prefixes,
     and stripping all non-alphanumeric characters.

     - Parameter text: The string to normalize.
     - Returns: A normalized string suitable for search comparison.
     */
    static func normalize(_ text: String) -> String {
        var normalizedText = text.lowercased()
        
        // Remove common prefixes
        for prefix in prefixesToRemove {
            if normalizedText.hasPrefix(prefix) {
                normalizedText = String(normalizedText.dropFirst(prefix.count))
                break // Assume only one prefix will match
            }
        }
        
        // Remove all non-alphanumeric characters
        // This includes spaces, hyphens, apostrophes, etc.
        normalizedText = normalizedText.components(separatedBy: .alphanumerics.inverted).joined()
        
        return normalizedText
    }
}
