// QuranStore.swift
import Foundation
import SwiftUI

final class QuranStore {
    static let shared = QuranStore()

    /// pageNumber → [Line]
    private var pageCache: NSCache<NSNumber, NSArray> = {
        let cache = NSCache<NSNumber, NSArray>()
        cache.countLimit = 2000  // Increased to cache more pages like old version
        cache.totalCostLimit = 100 * 1024 * 1024  // 100MB limit like old version
        // Remove memory pressure handling for smoother performance
        return cache
    }()

    /// Holds the raw data from plist
    private let quranData: QuranPlist


    
    // top-level wrapper matches what encoder wrote
    private struct QuranPlist: Codable { 
        let pages: [Page]
        
        enum CodingKeys: String, CodingKey {
            case pages
        }
    }
    
    init() {
        guard
            let url = Bundle.main.url(forResource: "quran", withExtension: "plist"),
            let data = try? Data(contentsOf: url),
            let root = try? PropertyListDecoder().decode(QuranPlist.self, from: data)
        else { 
            print("❌ QuranStore: Could not load quran.plist - using empty fallback")
            self.quranData = QuranPlist(pages: [])
            return
        }

        self.quranData = root

        // Preload first few pages on launch for smoother initial experience
        DispatchQueue.global(qos: .utility).async {
            self.preloadPages(around: 1, delta: 20)
        }
    }
    
    func lines(for page: Int) -> [Line] {
        // Check cache first
        if let cachedLines = pageCache.object(forKey: NSNumber(value: page)) as? [Line] {
            return cachedLines
        }
        
        // Load from quranData if not in cache
        guard let pageData = quranData.pages.first(where: { $0.pageNumber == page }) else {
            return []
        }
        
        let sortedLines = pageData.lines.sorted { $0.lineNumber < $1.lineNumber }
        
        // Cache the result with cost proportional to line count
        let cost = sortedLines.count * 100 // Rough estimate of memory cost
        pageCache.setObject(sortedLines as NSArray, forKey: NSNumber(value: page), cost: cost)
        
        // Trigger preloading of nearby pages in background (like old version)
        DispatchQueue.global(qos: .utility).async {
            self.preloadPages(around: page, delta: 5)
        }
        
        return sortedLines
    }
    
    // Preload pages into cache
    func preloadPages(around page: Int, delta: Int = 10) {
        let start = max(AppConstants.Quran.pageRange.lowerBound, page - delta)
        let end = min(AppConstants.Quran.pageRange.upperBound, page + delta)
        
        // Prioritize immediate next/previous pages
        let priorities = [
            (page + 1, DispatchQoS.QoSClass.userInitiated),
            (page - 1, DispatchQoS.QoSClass.userInitiated),
            (page + 2, DispatchQoS.QoSClass.utility),
            (page - 2, DispatchQoS.QoSClass.utility)
        ]
        
        // Load priority pages first
        for (p, qos) in priorities where (start...end).contains(p) {
            DispatchQueue.global(qos: qos).async {
                _ = self.lines(for: p)
            }
        }
        
        // Load remaining pages in background (like working version)
        DispatchQueue.global(qos: .background).async {
            for p in start...end where !priorities.map({ $0.0 }).contains(p) {
                _ = self.lines(for: p)
            }
        }
    }
    
    // Preload fonts for pages with text style awareness
    func preloadFonts(around page: Int, delta: Int = 10, colorScheme: ColorScheme) {
        let textStyle = AppSettings.shared.textStyle
        
        let start = max(1, page - delta)
        let end = min(604, page + delta)
        
        // Prioritize immediate next/previous pages
        let priorities = [
            (page + 1, DispatchQoS.QoSClass.userInitiated),
            (page - 1, DispatchQoS.QoSClass.userInitiated),
            (page + 2, DispatchQoS.QoSClass.utility),
            (page - 2, DispatchQoS.QoSClass.utility)
        ]
        
        if textStyle.usesNPageFonts {
            // Traditional mode: preload NPageFonts (clean text)
            for (p, qos) in priorities where (start...end).contains(p) {
                DispatchQueue.global(qos: qos).async {
                    _ = NPageFontLoader.shared.fontName(forPage: p)
                }
            }
            
            DispatchQueue.global(qos: .background).async {
                for p in start...end where !priorities.map({ $0.0 }).contains(p) {
                    _ = NPageFontLoader.shared.fontName(forPage: p)
                }
            }
        } else if textStyle.usesPageFonts {
            // Tajweed mode: preload PageFonts with same priority strategy as Traditional
            let isDarkMode = colorScheme == .dark
            for (p, qos) in priorities where (start...end).contains(p) {
                DispatchQueue.global(qos: qos).async {
                    _ = PageFontLoader.shared.fontName(forPage: p, darkMode: isDarkMode)
                }
            }
            
            DispatchQueue.global(qos: .background).async {
                for p in start...end where !priorities.map({ $0.0 }).contains(p) {
                    _ = PageFontLoader.shared.fontName(forPage: p, darkMode: isDarkMode)
                }
            }
        }
        // If neither uses fonts (fallback), no preloading needed
    }
    
    // Clear font cache when switching text styles
    func clearFontCacheForTextStyleChange() {
        PageFontLoader.clearFontCache()
        NPageFontLoader.clearFontCache()
    }
    
    // MARK: - Memory Management
    // Removed memory pressure handling for smoother scrolling performance
    // The old "perfect scroll" version didn't have this

    // Clear cache for memory management
    func clearCache() {
        pageCache.removeAllObjects()
    }
}
