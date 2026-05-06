import Foundation
import Combine
import SwiftUI

@MainActor
class AudioPageNavigationManager: ObservableObject {
    static let shared = AudioPageNavigationManager()
    
    @Published var shouldNavigateToPage: Int? = nil
    @Published var shouldNavigateToSurah: Int? = nil
    
    private var audioPlayer = QuranAudioPlayer.shared
    private var appSettings = AppSettings.shared
    private var cancellables: Set<AnyCancellable> = []
    
    // Cache for storing surah page mappings
    private var surahToPageCache: [Int: Int] = [:]
    
    // Cache for storing ayah to page mappings
    private var ayahToPageCache: [String: Int] = [:] // Key format: "surah:ayah"
    
    // Cache file paths
    private static let surahCacheKey = "AudioPageNavigation_SurahToPageCache"
    private static let ayahCacheKey = "AudioPageNavigation_AyahToPageCache"
    private static let cacheVersionKey = "AudioPageNavigation_CacheVersion"
    private static let currentCacheVersion = "1.0"
    
    private init() {
        // Don't do anything heavy in init - make it truly lazy
        print("📖 AudioPageNavigationManager: Initialized (lazy)")
    }
    
    private func setupAudioPlayerObservations() {
        // Observe current surah changes
        audioPlayer.$currentSurah
            .dropFirst() // Skip initial value
            .sink { [weak self] newSurah in
                self?.handleSurahChange(newSurah)
            }
            .store(in: &cancellables)
        
        // Observe current ayah changes for page flipping within long surahs
        audioPlayer.$currentAyah
            .dropFirst() // Skip initial value
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main) // Debounce rapid changes
            .sink { [weak self] newAyah in
                guard let self = self else { return }
                self.handleAyahChange(self.audioPlayer.currentSurah, ayah: newAyah)
            }
            .store(in: &cancellables)
    }
    
    private var isInitialized = false
    
    private func initializeIfNeeded() {
        guard !isInitialized else { return }
        isInitialized = true
        setupAudioPlayerObservations()
        loadOrBuildCachesAsync()
    }
    
    private func loadOrBuildCachesAsync() {
        // Check if we have valid cached data
        if let cachedVersion = UserDefaults.standard.string(forKey: Self.cacheVersionKey),
           cachedVersion == Self.currentCacheVersion,
           let surahCacheData = UserDefaults.standard.object(forKey: Self.surahCacheKey) as? [String: Int],
           let ayahCacheData = UserDefaults.standard.object(forKey: Self.ayahCacheKey) as? [String: Int] {
            
            // Load from cache synchronously (this is fast)
            self.surahToPageCache = Dictionary(uniqueKeysWithValues: surahCacheData.compactMap { key, value in
                guard let intKey = Int(key) else { return nil }
                return (intKey, value)
            })
            self.ayahToPageCache = ayahCacheData
            
            print("📖 AudioPageNavigationManager: Loaded cached data - \(surahToPageCache.count) surah mappings, \(ayahToPageCache.count) ayah mappings")
            
        } else {
            // Build cache asynchronously in background to avoid blocking app launch
            print("📖 AudioPageNavigationManager: Building cache asynchronously...")
            buildAndSaveCachesAsync()
        }
    }
    
    private func buildAndSaveCachesAsync() {
        Task {
            await self.buildCacheInBackground()
        }
    }
    
    private func buildCacheInBackground() async {
        // Create local variables to avoid concurrent access to instance variables
        var localSurahCache: [Int: Int] = [:]
        var localAyahCache: [String: Int] = [:]
        
        // Build cache in background with lower priority to avoid blocking app launch
        // Process in chunks to avoid blocking for too long
        let chunkSize = 50
        for chunk in stride(from: 1, through: 604, by: chunkSize) {
            let endPage = min(chunk + chunkSize - 1, 604)
            
            for pageNum in chunk...endPage {
                let lines = QuranStore.shared.lines(for: pageNum)
                for line in lines {
                    // Build surah cache
                    if line.lineType == .surah_name, let surahNum = line.surahNumber {
                        localSurahCache[surahNum] = pageNum
                    }
                    
                    // Build ayah cache
                    if line.lineType == .ayah, let words = line.words {
                        for word in words {
                            let components = word.location.split(separator: ":")
                            if components.count >= 2,
                               let surah = Int(components[0]),
                               let ayah = Int(components[1]) {
                                let key = "\(surah):\(ayah)"
                                // Store the first occurrence (earliest page for this ayah)
                                if localAyahCache[key] == nil {
                                    localAyahCache[key] = pageNum
                                }
                            }
                        }
                    }
                }
            }
            
            // Yield control periodically to prevent blocking
            if chunk % 100 == 1 {
                await Task.yield()
            }
        }
        
        // Update instance variables on main actor
        await MainActor.run {
            self.surahToPageCache = localSurahCache
            self.ayahToPageCache = localAyahCache
            self.saveCachesToUserDefaults(surahCache: localSurahCache, ayahCache: localAyahCache)
            
            print("📖 AudioPageNavigationManager: Built and cached \(localSurahCache.count) surah mappings, \(localAyahCache.count) ayah mappings")
        }
    }
    
    private func saveCachesToUserDefaults(surahCache: [Int: Int], ayahCache: [String: Int]) {
        // Convert Int keys to String keys for UserDefaults
        let surahCacheStringKeys = Dictionary(uniqueKeysWithValues: surahCache.map { (String($0.key), $0.value) })
        
        UserDefaults.standard.set(surahCacheStringKeys, forKey: Self.surahCacheKey)
        UserDefaults.standard.set(ayahCache, forKey: Self.ayahCacheKey)
        UserDefaults.standard.set(Self.currentCacheVersion, forKey: Self.cacheVersionKey)
        
        print("📖 AudioPageNavigationManager: Saved cache to UserDefaults")
    }
    
    // MARK: - Public Methods for Cache Management
    
    func clearCache() {
        // Clear memory cache
        surahToPageCache.removeAll()
        ayahToPageCache.removeAll()
        
        // Clear persistent cache
        UserDefaults.standard.removeObject(forKey: Self.surahCacheKey)
        UserDefaults.standard.removeObject(forKey: Self.ayahCacheKey)
        UserDefaults.standard.removeObject(forKey: Self.cacheVersionKey)
        
        print("📖 AudioPageNavigationManager: Cache cleared")
    }
    
    func rebuildCache() {
        clearCache()
        buildAndSaveCachesAsync()
        print("📖 AudioPageNavigationManager: Cache rebuild initiated")
    }
    
    private func handleSurahChange(_ surahNumber: Int) {
        guard appSettings.autoFlipPages else { return }
        guard audioPlayer.isPlaying else { return } // Only flip pages when audio is playing
        
        // Initialize if needed
        initializeIfNeeded()
        
        // Get the page for this surah
        if let page = getPageForSurah(surahNumber) {
            DispatchQueue.main.async { [weak self] in
                self?.shouldNavigateToPage = page
            }
        }
    }
    
    private func handleAyahChange(_ surahNumber: Int, ayah: Int) {
        guard appSettings.autoFlipPages else { return }
        guard audioPlayer.isPlaying else { return } // Only flip pages when audio is playing
        
        // Initialize if needed
        initializeIfNeeded()
        
        // For long surahs like Al-Baqarah, calculate if we need to flip pages
        // This is approximate - we'll check if we've moved enough verses to warrant a page flip
        let pageForAyah = estimatePageForAyah(surah: surahNumber, ayah: ayah)
        
        if let page = pageForAyah {
            DispatchQueue.main.async { [weak self] in
                self?.shouldNavigateToPage = page
            }
        }
    }
    
    private func estimatePageForAyah(surah: Int, ayah: Int) -> Int? {
        // Use precise ayah-to-page mapping from cache
        let key = "\(surah):\(ayah)"
        if let cachedPage = ayahToPageCache[key] {
            return cachedPage
        }
        
        // Fallback to searching through pages if not in cache
        return findPageForAyah(surah: surah, ayah: ayah)
    }
    
    func navigateToSurahPage(_ surahNumber: Int) {
        // This will always navigate regardless of auto-flip setting
        // Used when user starts new playback
        initializeIfNeeded()
        if let page = getPageForSurah(surahNumber) {
            DispatchQueue.main.async { [weak self] in
                self?.shouldNavigateToSurah = surahNumber
                self?.shouldNavigateToPage = page
            }
        }
    }
    
    func clearNavigationRequest() {
        shouldNavigateToPage = nil
        shouldNavigateToSurah = nil
    }
    
    private func getPageForSurah(_ surahNumber: Int) -> Int? {
        // Use cached value if available
        if let cachedPage = surahToPageCache[surahNumber] {
            return cachedPage
        }
        
        // Fallback to direct lookup if cache is not ready
        for pageNum in 1...604 {
            let lines = QuranStore.shared.lines(for: pageNum)
            for line in lines {
                if line.lineType == .surah_name, let surahNum = line.surahNumber, surahNum == surahNumber {
                    // Cache the result for future use
                    surahToPageCache[surahNumber] = pageNum
                    return pageNum
                }
            }
        }
        return nil
    }
    
    
    private func findPageForAyah(surah: Int, ayah: Int) -> Int? {
        // Direct search for ayah if not in cache
        for pageNum in 1...604 {
            let lines = QuranStore.shared.lines(for: pageNum)
            for line in lines {
                if line.lineType == .ayah, let words = line.words {
                    for word in words {
                        let components = word.location.split(separator: ":")
                        if components.count >= 2,
                           let wordSurah = Int(components[0]),
                           let wordAyah = Int(components[1]),
                           wordSurah == surah && wordAyah == ayah {
                            // Cache the result for future use
                            let key = "\(surah):\(ayah)"
                            ayahToPageCache[key] = pageNum
                            return pageNum
                        }
                    }
                }
            }
        }
        return nil
    }
}