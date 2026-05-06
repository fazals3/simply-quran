import Foundation

final class InMemorySearchProvider {
    static let shared = InMemorySearchProvider()
    
    private struct SearchableItem {
        let id: String
        let title: String
        let keywords: Set<String>
        let page: Int
        let type: ItemType
        let surahNumber: Int?
        let juzNumber: Int?
        let originalKeywords: [String]
    }
    
    enum ItemType {
        case surah
        case juz
    }
    
    private var searchableItems: [SearchableItem] = []
    private var prefixIndex: [String: Set<Int>] = [:]
    private let queue = DispatchQueue(label: "inmemory.search", attributes: .concurrent)
    
    private init() {
        buildSearchIndex()
    }
    
    private func buildSearchIndex() {
        var items: [SearchableItem] = []
        var tempPrefixIndex: [String: Set<Int>] = [:]
        
        // Build surah index - optimize by caching page lookups
        var surahToPageMap: [Int: Int] = [:]
        for pageNum in 1...604 {
            let lines = QuranStore.shared.lines(for: pageNum)
            for line in lines {
                if line.lineType == .surah_name, let surahNum = line.surahNumber {
                    surahToPageMap[surahNum] = pageNum
                }
            }
        }
        
        // Create surah items
        for (number, englishName) in SurahNames.englishNames {
            guard let page = surahToPageMap[number] else { continue }
            
            var keywords: [String] = []
            
            // Add normalized name
            let normalizedName = SearchNormalizer.normalize(englishName)
            keywords.append(normalizedName)
            
            // Add surah number variations
            keywords.append("surah\(number)") // No space for exact number matching
            keywords.append("chapter\(number)")
            keywords.append("\(number)")
            
            // Add English meaning if available
            if let meaning = SurahNames.englishMeanings[number] {
                let normalizedMeaning = SearchNormalizer.normalize(meaning)
                if !normalizedMeaning.isEmpty {
                    keywords.append(normalizedMeaning)
                }
            }
            
            // Add alternative names
            if let altNames = SurahNames.alternativeNames[number] {
                for name in altNames {
                    let normalizedAlt = SearchNormalizer.normalize(name)
                    if !normalizedAlt.isEmpty {
                        keywords.append(normalizedAlt)
                    }
                }
            }
            
            let item = SearchableItem(
                id: "surah.\(number)",
                title: englishName,
                keywords: Set(keywords),
                page: page,
                type: .surah,
                surahNumber: number,
                juzNumber: nil,
                originalKeywords: keywords
            )
            
            let itemIndex = items.count
            items.append(item)
            
            // Build prefix index
            for keyword in keywords {
                for i in 1...min(keyword.count, 5) { // Index up to 5 character prefixes
                    let prefix = String(keyword.prefix(i))
                    tempPrefixIndex[prefix, default: []].insert(itemIndex)
                }
            }
        }
        
        // Create juz items
        for juzInfo in allJuzInfo {
            var keywords: [String] = []
            keywords.append("juz\(juzInfo.juz)")
            keywords.append("part\(juzInfo.juz)")
            keywords.append("\(juzInfo.juz)")
            
            let normalizedSurahName = SearchNormalizer.normalize(juzInfo.startSurahName)
            if !normalizedSurahName.isEmpty {
                keywords.append(normalizedSurahName)
            }
            
            let item = SearchableItem(
                id: "juz.\(juzInfo.juz)",
                title: "Juz \(juzInfo.juz)",
                keywords: Set(keywords),
                page: juzInfo.page,
                type: .juz,
                surahNumber: nil,
                juzNumber: juzInfo.juz,
                originalKeywords: keywords
            )
            
            let itemIndex = items.count
            items.append(item)
            
            // Build prefix index
            for keyword in keywords {
                for i in 1...min(keyword.count, 5) {
                    let prefix = String(keyword.prefix(i))
                    tempPrefixIndex[prefix, default: []].insert(itemIndex)
                }
            }
        }
        
        queue.async(flags: .barrier) {
            self.searchableItems = items
            self.prefixIndex = tempPrefixIndex
        }
    }
    
    func search(query: String) -> [QuranSearch.SearchResult] {
        let normalizedQuery = SearchNormalizer.normalize(query)
        guard !normalizedQuery.isEmpty else { return [] }
        
        return queue.sync {
            var results: [QuranSearch.SearchResult] = []
            var processedItems = Set<Int>() // Avoid duplicates
            
            // First, try exact prefix match using index
            let searchPrefix = String(normalizedQuery.prefix(min(normalizedQuery.count, 5)))
            if let itemIndices = prefixIndex[searchPrefix] {
                for index in itemIndices {
                    guard index < searchableItems.count else { continue }
                    let item = searchableItems[index]
                    
                    // Verify actual match
                    let matches = item.keywords.contains { keyword in
                        keyword.hasPrefix(normalizedQuery) || 
                        (normalizedQuery.count > 2 && keyword.contains(normalizedQuery))
                    }
                    
                    if matches && !processedItems.contains(index) {
                        processedItems.insert(index)
                        results.append(createSearchResult(from: item, query: query))
                    }
                }
            }
            
            // If no results from prefix index, do a full scan for contains matches
            if results.isEmpty && normalizedQuery.count > 2 {
                for (index, item) in searchableItems.enumerated() {
                    guard !processedItems.contains(index) else { continue }
                    
                    let matches = item.keywords.contains { keyword in
                        keyword.contains(normalizedQuery)
                    }
                    
                    if matches {
                        processedItems.insert(index)
                        results.append(createSearchResult(from: item, query: query))
                    }
                }
            }
            
            // Rank results
            return SearchResultRanker.rank(results, query: query)
        }
    }
    
    private func createSearchResult(from item: SearchableItem, query: String) -> QuranSearch.SearchResult {
        let matchType: QuranSearch.SearchResult.MatchType
        let surahName: String?
        
        switch item.type {
        case .surah:
            matchType = .surahName
            surahName = item.title
        case .juz:
            matchType = .juzNumber
            if let juzNum = item.juzNumber,
               let juzInfo = allJuzInfo.first(where: { $0.juz == juzNum }) {
                surahName = "Juz \(juzNum) - Starts: \(juzInfo.startSurahName)"
            } else {
                surahName = item.title
            }
        }
        
        return QuranSearch.SearchResult(
            page: item.page,
            matchType: matchType,
            query: query,
            surahName: surahName
        )
    }
}
