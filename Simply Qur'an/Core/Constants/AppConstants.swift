import Foundation
import CoreGraphics
import UIKit

/// Centralized constants for the Simply Qur'an application
/// Eliminates magic numbers and provides single source of truth for configuration values
enum AppConstants {
    
    // MARK: - Quran Structure
    enum Quran {
        static let totalPages = 604
        static let totalSurahs = 114
        static let totalJuz = 30
        static let pageRange = 1...totalPages
        static let surahRange = 1...totalSurahs
        static let juzRange = 1...totalJuz
    }
    
    // MARK: - Font Configuration
    enum Fonts {
        static let minFontSize: CGFloat = 8
        static let maxFontSize: CGFloat = 120
        static let binarySearchPrecision: CGFloat = 0.1
        static let safetyMargin: CGFloat = 0.5
        static let surahNameFontScale: CGFloat = 1.35
        
        // Font loading constants
        static let preloadRadius = 3
        static let defaultPreloadRadius = 3
    }
    
    // MARK: - Font Scaling Thresholds
    enum FontScaling {
        static let widthUsageThreshold: CGFloat = 0.995
        static let heightUsageThreshold: CGFloat = 1.5
        static let landscapeViewScale: CGFloat = 0.96
    }
    
    // MARK: - Device Breakpoints
    enum DeviceBreakpoints {
        static let iPadMinWidth: CGFloat = 700
        static let twoPageViewMinWidth: CGFloat = 900
        static let landscapeThreshold: CGFloat = 1.2
    }
    
    // MARK: - Animation Timing
    enum Animation {
        static let fastDuration: Double = 0.2
        static let standardDuration: Double = 0.3
        static let slowDuration: Double = 0.5
        static let overlayFadeDuration: Double = 2.0
        static let staggerDelay: Double = 0.05
        
        // Deep link timeout
        static let deepLinkTimeout: TimeInterval = 10.0
    }
    
    // MARK: - Layout Constants
    enum Layout {
        static let defaultPadding: CGFloat = 10
        static let smallPadding: CGFloat = 5
        static let largePadding: CGFloat = 20
        static let cornerRadius: CGFloat = 12
        static let shadowRadius: CGFloat = 4
        static let borderWidth: CGFloat = 1
        
        // Grid layout
        static let heatmapGridRows = 20
        static let heatmapGridSpacing: CGFloat = 2
        static let heatmapCellSize: CGFloat = 20
    }
    
    
    // MARK: - Performance Configuration
    enum Performance {
        static let cacheCleanupThreshold = 50
        static let maxConcurrentFontLoads = 3  // Reduced from 10 to prevent thread exhaustion
        static let backgroundQueueQoS: DispatchQoS.QoSClass = .utility
        static let preloadingQueueQoS: DispatchQoS.QoSClass = .background
    }
    
    // MARK: - Color Constants
    enum Colors {
        static let defaultLightBackground = "#FFFFFF"
        static let defaultDarkBackground = "#000000"
        static let defaultLightFont = "#000000"
        static let defaultDarkFont = "#FFFFFF"
        static let creamBackground = "CreamPage"
        static let darkGrayBackground = "#1a1a1c"
    }
    
    // MARK: - URL Schemes
    enum URLSchemes {
        static let simplyQuran = "simplyquran"
        static let pagePattern = "page"
        static let surahPattern = "surah"
        static let juzPattern = "juz"
    }
    
    // MARK: - User Defaults Keys
    enum UserDefaultsKeys {
        static let appearanceMode = "appearanceMode"
        static let pageBackground = "pageBackground"
        static let pencilAction = "pencilAction"
        static let textStyle = "textStyle"
        static let customLightBackground = "customLightBackground"
        static let customDarkBackground = "customDarkBackground"
        static let customLightFontColor = "customLightFontColor"
        static let customDarkFontColor = "customDarkFontColor"
        static let fontColorMode = "fontColorMode"
        static let fontScalerPersistentCache = "FontScalerPersistentCache"
        static let fontScalerCacheTimestamps = "FontScalerCacheTimestamps"
        static let fontScalerUnifiedCache = "FontScalerUnifiedCache"
        static let searchHistory = "searchHistory"
        static let recentSurahs = "recentSurahs"
        static let keepDisplayAwake = "keepDisplayAwake"
        static let autoFlipPages = "autoFlipPages"
        static let hapticFeedbackEnabled = "hapticFeedbackEnabled"
        static let randomReciterEnabled = "randomReciterEnabled"
        static let randomReciterFrequency = "randomReciterFrequency"
        static let randomReciterWhitelist = "randomReciterWhitelist"
        static let randomSurahEnabled = "randomSurahEnabled"
        static let randomSurahWhitelist = "randomSurahWhitelist"
        static let randomReciterHistorySize = "randomReciterHistorySize"
        static let randomSurahHistorySize = "randomSurahHistorySize"
        static let showPageNumberOverlay = "showPageNumberOverlay"
        static let showJuzNumberOverlay = "showJuzNumberOverlay"
        static let readerMode = "readerMode"
        static let tajweedColoringEnabled = "tajweedColoringEnabled"
        static let mutashabihatEnabled = "mutashabihatEnabled"
        static let audioNormalizationEnabled = "audioNormalizationEnabled"
        static let targetLUFS = "targetLUFS"
        static let maxGainAdjustment = "maxGainAdjustment"
    }
    
    // MARK: - File Names
    enum FileNames {
        static let bismillahFont = "bismillah"
        static let surahNamesFont = "surah_names"
        static let creamBackgroundImage = "CreamPage"
    }
    
    // MARK: - Accessibility
    enum Accessibility {
        static let minimumTapTargetSize: CGFloat = 44
        static let defaultAnimationReducedMotion: Double = 0.1
    }
    
    // MARK: - Device Performance
    enum DevicePerformance {
        static var isHighPerformanceDevice: Bool {
            return true
        }
        
        static var isOlderDevice: Bool {
            return !isHighPerformanceDevice
        }
        
        // Performance-based configuration
        static var fontPreloadRadius: Int {
            return 3 // Reduced to prevent lag during scrolling
        }
        
        static var shouldUseDrawingGroup: Bool {
            return false
        }
        
        
        static var optimizedAnimationDuration: Double {
            return isHighPerformanceDevice ? Animation.standardDuration : Animation.fastDuration
        }
    }
}
