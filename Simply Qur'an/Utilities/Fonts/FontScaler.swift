//
//  FontScaler.swift
//  Simply Qur'an
//
//  Created by Fazal Shaikh on 6/7/25.
//

import SwiftUI

/// Computes and caches the single best font size for any given screen dimensions.
enum FontScaler {
    
    // MARK: - Cache Configuration
    private struct CacheEntry: Codable {
        let fontSize: CGFloat
        let timestamp: Date
        let version: Int
    }
    
    private static let cacheVersion = 1
    private static let cacheExpirationDays = 30
    private static let cacheKey = "io.fazal.simplyquran.fontscaler.cache"
    
    private static var memoryCache: [String : CGFloat] = [:]
    private static var diskCache: [String : CacheEntry] = loadDiskCache()
    
    // MARK: - Cache Management
    
    /// Load cache from UserDefaults
    private static func loadDiskCache() -> [String : CacheEntry] {
        guard let data = UserDefaults.standard.data(forKey: cacheKey),
              let cache = try? JSONDecoder().decode([String : CacheEntry].self, from: data) else {
            return [:]
        }
        
        // Filter out expired or outdated entries
        let now = Date()
        return cache.compactMapValues { entry in
            let isExpired = now.timeIntervalSince(entry.timestamp) > Double(cacheExpirationDays * 24 * 60 * 60)
            let isOutdated = entry.version != cacheVersion
            return (isExpired || isOutdated) ? nil : entry
        }
    }
    
    /// Save cache to UserDefaults
    private static func saveDiskCache() {
        if let data = try? JSONEncoder().encode(diskCache) {
            UserDefaults.standard.set(data, forKey: cacheKey)
        }
    }
    
    /// Generate comprehensive cache key including all relevant parameters
    private static func generateCacheKey(size: CGSize, colorScheme: ColorScheme, page: Int = 5) -> String {
        let fontName = PageFontLoader.shared.fontName(forPage: page, darkMode: colorScheme == .dark)
        let rows = calculateOptimalRows(for: size)
        let key = "\(Int(size.width.rounded()))x\(Int(size.height.rounded()))_\(colorScheme)_\(fontName)_\(rows)"
        return key
    }

    /// Clear the font size cache - useful when scaling logic changes
    static func clearCache() {
        memoryCache.removeAll()
        diskCache.removeAll()
        UserDefaults.standard.removeObject(forKey: cacheKey)
    }
    
    
    /// Get cache statistics
    static func cacheStatistics() -> (memoryEntries: Int, diskEntries: Int, totalSize: Int) {
        let encoder = JSONEncoder()
        let dataSize = (try? encoder.encode(diskCache))?.count ?? 0
        return (memoryCache.count, diskCache.count, dataSize)
    }
    
    /// Validate cache integrity and remove corrupted entries
    static func validateCache() {
        let now = Date()
        var entriesToRemove = [String]()
        
        for (key, entry) in diskCache {
            // Check if entry is expired
            let isExpired = now.timeIntervalSince(entry.timestamp) > Double(cacheExpirationDays * 24 * 60 * 60)
            
            // Check if version is outdated
            let isOutdated = entry.version != cacheVersion
            
            // Check if font size is in valid range
            let isInvalidSize = entry.fontSize < 8 || entry.fontSize > 120
            
            if isExpired || isOutdated || isInvalidSize {
                entriesToRemove.append(key)
            }
        }
        
        // Remove invalid entries
        for key in entriesToRemove {
            diskCache.removeValue(forKey: key)
            memoryCache.removeValue(forKey: key)
        }
        
        if !entriesToRemove.isEmpty {
            saveDiskCache()
        }
    }

    /// Call once per size; reuses cached value next time.
    static func fontSize(for size: CGSize, colorScheme: ColorScheme) -> CGFloat {
        let cacheKey = generateCacheKey(size: size, colorScheme: colorScheme)
        
        // 1️⃣ Check memory cache first (fastest)
        if let cached = memoryCache[cacheKey] {
            return cached 
        }
        
        // 2️⃣ Check disk cache
        if let entry = diskCache[cacheKey] {
            memoryCache[cacheKey] = entry.fontSize
            return entry.fontSize
        }
        // Grab page-5 lines once from JSON
        let sampleLines = QuranStore.shared.lines(for: 5)

        // Calculate optimal rows and font size
        let optimalRows = calculateOptimalRows(for: size)
        let maxWidth = size.width 
        let targetLineHeight = size.height / optimalRows
        
        let fontSize = binarySearchFont(lines: sampleLines,
                                      maxWidth: maxWidth,
                                      targetLineHeight: targetLineHeight,
                                      colorScheme: colorScheme)
        
        
        memoryCache[cacheKey] = fontSize
        diskCache[cacheKey] = CacheEntry(fontSize: fontSize, timestamp: Date(), version: cacheVersion)
        saveDiskCache()
        
        return fontSize
    }
    
    /// Calculate optimal number of rows based on screen dimensions
    static func calculateOptimalRows(for size: CGSize) -> CGFloat {
        let area = size.width * size.height
        
        // Determine device category and orientation
        let isTablet = min(size.width, size.height) > 700 || max(size.width, size.height) > 1000 // iPad detection - catch split view too
        
        // Manual testing shows exactly 16 rows looks best on iPads for optimal spacing
        if isTablet {
            return 16  // Back to 16 rows for proper line spacing on iPads
        } else {
            let baseRows = 16 + (area / 70000) * 2.5
            return max(16, min(18, baseRows))
        }
    }

    /// Binary search for optimal font size considering both width and height constraints
    private static func binarySearchFont(lines: [Line],
                                         maxWidth: CGFloat,
                                         targetLineHeight: CGFloat,
                                         min: CGFloat = 8,
                                         max: CGFloat = 120,  // Increased max for larger iPads
                                         colorScheme: ColorScheme) -> CGFloat {

        let ps = PageFontLoader.shared.fontName(forPage: 5, darkMode: colorScheme == .dark)

        func fits(_ pt: CGFloat) -> Bool {
            guard let font = UIFont(name: ps, size: pt) else { return false }
            let attrs: [NSAttributedString.Key:Any] = [.font: font]
            let unconstrained = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            
            var maxObservedWidth: CGFloat = 0
            var maxObservedHeight: CGFloat = 0
            
            // Check both width and height constraints - extremely aggressive for edge-to-edge rendering
            let result = lines.allSatisfy { l in
                let bounds = (l.text as NSString)
                        .boundingRect(with: unconstrained,
                                      options: [.usesLineFragmentOrigin, .usesFontLeading],
                                      attributes: attrs,
                                      context: nil)
                
                maxObservedWidth = Swift.max(maxObservedWidth, bounds.width)
                maxObservedHeight = Swift.max(maxObservedHeight, bounds.height)
                
                // Give a little breathing room for justification (99% of width)
                let widthFits = bounds.width <= maxWidth * 0.99
                // Ultra aggressive height check - Arabic fonts report larger bounds than visual space
                let heightFits = bounds.height <= targetLineHeight * 1.5  // Allow 150% of target height
                
                return widthFits && heightFits
            }
            
            if pt == 120 || pt == 8 || abs(pt - 32.6) < 1.0 || abs(pt - 34.0) < 1.0 || abs(pt - 36.0) < 1.0 || abs(pt - 38.0) < 1.0 { // Log details for key test points
                
                // Show which constraint is failing
                let widthOK = maxObservedWidth <= maxWidth * 0.99
                let heightOK = maxObservedHeight <= targetLineHeight * 1.5
                if !result {
                }
            }
            
            return result
        }

        var lo = min, hi = max
        
        while hi - lo > 0.1 { // Even finer precision for better fit
            let mid = (lo + hi) / 2
            let fitResult = fits(mid)
            fitResult ? (lo = mid) : (hi = mid)
        }
        
        // Final validation - ensure the chosen size definitely fits
        if !fits(lo) {
            lo = Swift.max(min, lo - 0.5) // Smaller safety margin
        }
        
        return lo
    }
}
