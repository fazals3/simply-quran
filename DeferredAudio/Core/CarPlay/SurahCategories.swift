import Foundation

// MARK: - Surah Categorization for CarPlay Navigation

enum SurahCategory: String, CaseIterable {
    case quickAccess = "Quick Access"
    case byJuz = "By Juz"
    case allSurahs = "All Surahs"
    
    var systemImageName: String {
        switch self {
        case .quickAccess: return "clock.arrow.circlepath"
        case .byJuz: return "books.vertical"
        case .allSurahs: return "list.number"
        }
    }
    
    var description: String {
        switch self {
        case .quickAccess: return "Recent & Favorites"
        case .byJuz: return "30 Sections"
        case .allSurahs: return "Complete List"
        }
    }
}

enum SurahLength: String, CaseIterable {
    case long = "Long Surahs"
    case medium = "Medium Surahs" 
    case short = "Short Surahs"
    
    var range: ClosedRange<Int> {
        switch self {
        case .long: return 1...17
        case .medium: return 18...77
        case .short: return 78...114
        }
    }
    
    var description: String {
        switch self {
        case .long: return "1-17 (Al-Fatiha to Al-Isra)"
        case .medium: return "18-77 (Al-Kahf to Al-Mursalat)"
        case .short: return "78-114 (An-Naba to An-Nas)"
        }
    }
}

struct SurahCategoryData {
    
    
    // MARK: - Makki vs Madani Classification
    
    static let makkiSurahs: Set<Int> = [
        1, 6, 7, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 23, 25, 26, 27, 28, 29, 30, 31, 32,
        34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 50, 51, 52, 53, 54, 55, 56, 67, 68, 69,
        70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92,
        93, 94, 95, 96, 97, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 111, 112, 113, 114
    ]
    
    static let madaniSurahs: Set<Int> = [
        2, 3, 4, 5, 8, 9, 22, 24, 33, 47, 48, 49, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 98, 99, 110
    ]
    
    // MARK: - Helper Methods
    
    static func getSurahsForCategory(_ category: SurahCategory) -> [Int] {
        switch category {
        case .quickAccess:
            return [] // Will be populated dynamically from recent/favorites
        case .byJuz:
            return [] // Handled separately by Juz navigation
        case .allSurahs:
            return Array(1...114)
        }
    }
    
    static func getSurahsForLength(_ length: SurahLength) -> [Int] {
        return Array(length.range)
    }
    
    static func getSurahsForJuz(_ juzNumber: Int) -> [Int] {
        // Get all surahs that appear in this Juz
        guard let juzInfo = allJuzInfo.first(where: { $0.juz == juzNumber }) else { return [] }
        
        var surahs: [Int] = []
        
        // Always add the starting surah of this Juz
        surahs.append(juzInfo.startSurahNumber)
        
        // Find all surahs that appear after the starting surah and before the next Juz
        let nextJuzInfo = allJuzInfo.first(where: { $0.juz == juzNumber + 1 })
        let endSurah = nextJuzInfo?.startSurahNumber ?? 115
        
        // Add all complete surahs that fall within this Juz
        let startRange = juzInfo.startSurahNumber + 1
        
        // Validate range before creating the loop to prevent crashes
        if startRange < endSurah {
            for surah in startRange..<endSurah {
                if surah <= 114 {
                    surahs.append(surah)
                }
            }
        }
        
        // Special handling for Juz 1: explicitly include Al-Baqarah since it starts in Juz 1
        if juzNumber == 1 && !surahs.contains(2) {
            surahs.append(2)
        }
        
        return surahs.filter { $0 <= 114 }.sorted()
    }
    
    static func getJuzTitle(_ juzNumber: Int) -> String {
        guard let juzInfo = allJuzInfo.first(where: { $0.juz == juzNumber }) else {
            return "Juz \(juzNumber)"
        }
        
        let startSurahName = SurahNames.englishNames[juzInfo.startSurahNumber] ?? "Surah \(juzInfo.startSurahNumber)"
        
        if juzInfo.startAyah == 1 {
            return "Juz \(juzNumber): \(startSurahName)"
        } else {
            return "Juz \(juzNumber): \(startSurahName) \(juzInfo.startAyah)+"
        }
    }
    
    static func isMakki(_ surahNumber: Int) -> Bool {
        return makkiSurahs.contains(surahNumber)
    }
    
    static func isMadani(_ surahNumber: Int) -> Bool {
        return madaniSurahs.contains(surahNumber)
    }
    
    static func getSurahLength(_ surahNumber: Int) -> SurahLength {
        switch surahNumber {
        case 1...17: return .long
        case 18...77: return .medium
        case 78...114: return .short
        default: return .medium
        }
    }
}

// MARK: - Navigation State

enum CarPlayNavigationState: Equatable {
    case categories
    case category(SurahCategory)
    case juzList
    case juzDetail(Int)
    case surahList([Int], String) // surahs, title
    
    var title: String {
        switch self {
        case .categories:
            return "Browse Surahs"
        case .category(let category):
            return category.rawValue
        case .juzList:
            return "By Juz"
        case .juzDetail(let juz):
            return SurahCategoryData.getJuzTitle(juz)
        case .surahList(_, let title):
            return title
        }
    }
    
    var canGoBack: Bool {
        switch self {
        case .categories:
            return false
        default:
            return true
        }
    }
}