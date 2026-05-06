import Foundation

final class QuranSearch: ObservableObject {
    static let shared = QuranSearch()

    @Published private(set) var cacheStatus: CacheStatus = .loadedFromCache

    enum CacheStatus {
        case unknown
        case loadedFromCache
        case buildingIndices
    }

    struct SearchResult: Hashable {
        let page: Int
        let matchType: MatchType
        let query: String
        let surahName: String?

        enum MatchType: Hashable {
            case surahName
            case surahNumber
            case pageNumber
            case juzNumber
            case ayahText
        }
    }

    typealias SearchResults = [SearchResult]

    private let recentSearchCache = NSCache<NSString, NSArray>()

    private init() {
        recentSearchCache.countLimit = 100
    }

    func search(_ query: String) async -> SearchResults {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if let cached = recentSearchCache.object(forKey: trimmed as NSString) as? SearchResults {
            return cached
        }

        do {
            let results = try await MushafDatabase.shared.search(trimmed)
            recentSearchCache.setObject(results as NSArray, forKey: trimmed as NSString)
            return results
        } catch {
            return []
        }
    }

    func clearCache() {
        recentSearchCache.removeAllObjects()
    }

    func getPageForSurah(number: Int) -> Int? {
        if let cached = UserDefaults.standard.object(forKey: "surah-page-\(number)") as? Int {
            return cached
        }

        var value: Int?
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            value = try? await MushafDatabase.shared.pageForSurah(number)
            if let value {
                UserDefaults.standard.set(value, forKey: "surah-page-\(number)")
            }
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 1)
        return value
    }

    func getSurahForPage(page: Int) -> Int? {
        var value: Int?
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            value = try? await MushafDatabase.shared.surahForPage(page)?.id
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 1)
        return value
    }

    func getPageInfo(page: Int) -> String? {
        var value: String?
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            value = try? await MushafDatabase.shared.pageLabel(page)
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 1)
        return value ?? "Page \(page)"
    }
}
