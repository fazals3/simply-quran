
import Foundation

struct SearchResultRanker {
    
    /// Defines the quality of a search match for ranking purposes.
    enum MatchQuality: Int, Comparable {
        case noMatch = 0
        case containsMatch = 80
        case prefixMatch = 90
        case exactMatch = 100
        
        static func < (lhs: MatchQuality, rhs: MatchQuality) -> Bool {
            return lhs.rawValue < rhs.rawValue
        }
    }
    
    /**
     Ranks an array of `QuranSearch.SearchResult` based on how well they match the user's query.

     - Parameters:
       - results: The array of search results to be ranked.
       - query: The original user search query.
     - Returns: A sorted array of search results, with the best matches first.
     */
    static func rank(_ results: [QuranSearch.SearchResult], query: String) -> [QuranSearch.SearchResult] {
        let normalizedQuery = SearchNormalizer.normalize(query)
        
        // If the normalized query is empty, no ranking can be done.
        guard !normalizedQuery.isEmpty else {
            return results
        }
        
        // Create a temporary structure to hold results along with their match quality.
        let rankedItems = results.map { result -> (result: QuranSearch.SearchResult, quality: MatchQuality) in
            // Surah name is the primary text to match against.
            guard let surahName = result.surahName else {
                return (result, .noMatch)
            }
            
            let normalizedSurahName = SearchNormalizer.normalize(surahName)
            let quality = determineMatchQuality(normalizedQuery: normalizedQuery, normalizedText: normalizedSurahName)
            
            return (result, quality)
        }
        
        // Sort the items by match quality (descending) and then by page number (ascending) as a tie-breaker.
        let sortedItems = rankedItems.sorted { (item1, item2) -> Bool in
            if item1.quality != item2.quality {
                return item1.quality > item2.quality
            }
            return item1.result.page < item2.result.page
        }
        
        // Return only the sorted results.
        return sortedItems.map { $0.result }
    }
    
    /**
     Determines the match quality between a normalized query and normalized text.

     - Parameters:
       - normalizedQuery: The normalized search query.
       - normalizedText: The normalized text to compare against (e.g., a surah name).
     - Returns: The `MatchQuality` of the comparison.
     */
    private static func determineMatchQuality(normalizedQuery: String, normalizedText: String) -> MatchQuality {
        if normalizedText == normalizedQuery {
            return .exactMatch
        } else if normalizedText.hasPrefix(normalizedQuery) {
            return .prefixMatch
        } else if normalizedText.contains(normalizedQuery) {
            return .containsMatch
        } else {
            return .noMatch
        }
    }
}
