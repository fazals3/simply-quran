import Foundation

/// Represents the cached search data that can be serialized to disk
struct SearchCache: Codable {
    var version: Int
    let surahNameToPage: [String: Int]
    let normalizedNameToOriginal: [String: NamePagePair]
    let surahNumberToPage: [Int: Int]
    let chapterVerseRanges: [VerseRange]
    
    init(surahNameToPage: [String: Int],
         normalizedNameToOriginal: [String: NamePagePair],
         surahNumberToPage: [Int: Int],
         chapterVerseRanges: [VerseRange],
         version: Int = 1) {
        self.version = version
        self.surahNameToPage = surahNameToPage
        self.normalizedNameToOriginal = normalizedNameToOriginal
        self.surahNumberToPage = surahNumberToPage
        self.chapterVerseRanges = chapterVerseRanges
    }
    
    struct NamePagePair: Codable {
        let name: String
        let page: Int
    }
    
    struct VerseRange: Codable {
        let start: String
        let end: String
        let page: Int
    }
    
    /// Get the cache file URL in the app's support directory
    static func cacheFileURL() throws -> URL {
        let fileManager = FileManager.default
        guard let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw CacheError.applicationSupportNotFound
        }
        let cacheDir = appSupport.appendingPathComponent("io.fazal.simplyquran.cache", isDirectory: true)
        
        // Create cache directory if it doesn't exist
        try fileManager.createDirectory(at: cacheDir, withIntermediateDirectories: true, attributes: nil)
        
        return cacheDir.appendingPathComponent("search_cache.json")
    }
    
    enum CacheError: Error, LocalizedError {
        case applicationSupportNotFound
        case invalidCacheVersion
        case corruptedData
        
        var errorDescription: String? {
            switch self {
            case .applicationSupportNotFound:
                return "Could not locate application support directory"
            case .invalidCacheVersion:
                return "Cache version is incompatible"
            case .corruptedData:
                return "Cache data is corrupted"
            }
        }
    }
    
    /// Save the cache to disk
    func save() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let data = try encoder.encode(self)
        let url = try Self.cacheFileURL()
        try data.write(to: url)
    }
    
    /// Load the cache from disk
    static func load() throws -> SearchCache? {
        do {
            let url = try cacheFileURL()
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let cache = try decoder.decode(SearchCache.self, from: data)
            
            // Version validation
            guard cache.version <= 1 else {
                throw CacheError.invalidCacheVersion
            }
            
            return cache
        } catch CocoaError.fileReadNoSuchFile {
            // Cache doesn't exist yet - this is normal
            return nil
        } catch DecodingError.dataCorrupted {
            throw CacheError.corruptedData
        }
    }
} 
