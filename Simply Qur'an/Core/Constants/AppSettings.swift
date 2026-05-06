import SwiftUI
import Foundation

// MARK: - Search History Item
struct SearchHistoryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    let title: String
    let subtitle: String
    let page: Int
    let timestamp: Date
    
    static func == (lhs: SearchHistoryItem, rhs: SearchHistoryItem) -> Bool {
        return lhs.page == rhs.page
    }
}

// MARK: - Recent Surah Item
struct RecentSurahItem: Codable, Identifiable, Equatable {
    var id = UUID()
    let surahNumber: Int
    let surahName: String
    let timestamp: Date
    let source: String // "search" or "manual_play"
    
    static func == (lhs: RecentSurahItem, rhs: RecentSurahItem) -> Bool {
        return lhs.surahNumber == rhs.surahNumber
    }
}

// MARK: - App Settings Data Model
class AppSettings: ObservableObject {
    static let shared = AppSettings()
    
    @Published var appearanceMode: AppearanceMode {
        didSet {
            UserDefaults.standard.set(appearanceMode.rawValue, forKey: AppConstants.UserDefaultsKeys.appearanceMode)
        }
    }
    
    
    @Published var pageBackground: PageBackground {
        didSet {
            UserDefaults.standard.set(pageBackground.rawValue, forKey: AppConstants.UserDefaultsKeys.pageBackground)
        }
    }
    
    @Published var pencilAction: PencilAction {
        didSet {
            UserDefaults.standard.set(pencilAction.rawValue, forKey: AppConstants.UserDefaultsKeys.pencilAction)
        }
    }
    
    
    @Published var textStyle: TextStyle {
        didSet {
            UserDefaults.standard.set(textStyle.rawValue, forKey: AppConstants.UserDefaultsKeys.textStyle)
            
            // Clear font cache when switching text styles to force reloading
            DispatchQueue.main.async {
                QuranStore.shared.clearFontCacheForTextStyleChange()
            }
        }
    }
    
    @Published var customLightBackground: Color {
        didSet {
            UserDefaults.standard.set(customLightBackground.toHexString(), forKey: AppConstants.UserDefaultsKeys.customLightBackground)
        }
    }
    
    @Published var customDarkBackground: Color {
        didSet {
            UserDefaults.standard.set(customDarkBackground.toHexString(), forKey: AppConstants.UserDefaultsKeys.customDarkBackground)
        }
    }
    
    @Published var fontColorMode: FontColorMode {
        didSet {
            UserDefaults.standard.set(fontColorMode.rawValue, forKey: AppConstants.UserDefaultsKeys.fontColorMode)
            
            // Clear font cache when font color mode changes (only in traditional mode)
            if textStyle == .traditional {
                DispatchQueue.main.async {
                    QuranStore.shared.clearFontCacheForTextStyleChange()
                }
            }
        }
    }
    
    @Published var customLightFontColor: Color {
        didSet {
            UserDefaults.standard.set(customLightFontColor.toHexString(), forKey: AppConstants.UserDefaultsKeys.customLightFontColor)
            
            // Clear font cache when font color changes to force reloading (only in traditional mode)
            if textStyle == .traditional && fontColorMode == .bidahDalalah {
                DispatchQueue.main.async {
                    QuranStore.shared.clearFontCacheForTextStyleChange()
                }
            }
        }
    }
    
    @Published var customDarkFontColor: Color {
        didSet {
            UserDefaults.standard.set(customDarkFontColor.toHexString(), forKey: AppConstants.UserDefaultsKeys.customDarkFontColor)
            
            // Clear font cache when font color changes to force reloading (only in traditional mode)
            if textStyle == .traditional && fontColorMode == .bidahDalalah {
                DispatchQueue.main.async {
                    QuranStore.shared.clearFontCacheForTextStyleChange()
                }
            }
        }
    }
    
    @Published var searchHistory: [SearchHistoryItem] {
        didSet {
            saveSearchHistory()
        }
    }
    
    @Published var recentSurahs: [RecentSurahItem] {
        didSet {
            saveRecentSurahs()
        }
    }
    
    @Published var keepDisplayAwake: Bool {
        didSet {
            UserDefaults.standard.set(keepDisplayAwake, forKey: AppConstants.UserDefaultsKeys.keepDisplayAwake)
        }
    }
    
    @Published var autoFlipPages: Bool {
        didSet {
            UserDefaults.standard.set(autoFlipPages, forKey: AppConstants.UserDefaultsKeys.autoFlipPages)
        }
    }
    
    @Published var hapticFeedbackEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hapticFeedbackEnabled, forKey: AppConstants.UserDefaultsKeys.hapticFeedbackEnabled)
        }
    }
    
    @Published var randomReciterEnabled: Bool {
        didSet {
            UserDefaults.standard.set(randomReciterEnabled, forKey: AppConstants.UserDefaultsKeys.randomReciterEnabled)
        }
    }
    
    @Published var randomReciterFrequency: Int {
        didSet {
            UserDefaults.standard.set(randomReciterFrequency, forKey: AppConstants.UserDefaultsKeys.randomReciterFrequency)
        }
    }
    
    @Published var randomReciterWhitelist: Set<String> {
        didSet {
            UserDefaults.standard.set(Array(randomReciterWhitelist), forKey: AppConstants.UserDefaultsKeys.randomReciterWhitelist)
        }
    }
    
    @Published var randomSurahEnabled: Bool {
        didSet {
            UserDefaults.standard.set(randomSurahEnabled, forKey: AppConstants.UserDefaultsKeys.randomSurahEnabled)
        }
    }
    
    @Published var randomSurahWhitelist: Set<Int> {
        didSet {
            UserDefaults.standard.set(Array(randomSurahWhitelist), forKey: AppConstants.UserDefaultsKeys.randomSurahWhitelist)
        }
    }
    
    @Published var randomReciterHistorySize: Int {
        didSet {
            UserDefaults.standard.set(randomReciterHistorySize, forKey: AppConstants.UserDefaultsKeys.randomReciterHistorySize)
        }
    }
    
    @Published var randomSurahHistorySize: Int {
        didSet {
            UserDefaults.standard.set(randomSurahHistorySize, forKey: AppConstants.UserDefaultsKeys.randomSurahHistorySize)
        }
    }
    
    @Published var showPageNumberOverlay: Bool {
        didSet {
            UserDefaults.standard.set(showPageNumberOverlay, forKey: AppConstants.UserDefaultsKeys.showPageNumberOverlay)
        }
    }
    
    @Published var showJuzNumberOverlay: Bool {
        didSet {
            UserDefaults.standard.set(showJuzNumberOverlay, forKey: AppConstants.UserDefaultsKeys.showJuzNumberOverlay)
        }
    }

    @Published var readerMode: ReaderMode {
        didSet {
            UserDefaults.standard.set(readerMode.rawValue, forKey: AppConstants.UserDefaultsKeys.readerMode)
        }
    }

    @Published var tajweedColoringEnabled: Bool {
        didSet {
            UserDefaults.standard.set(tajweedColoringEnabled, forKey: AppConstants.UserDefaultsKeys.tajweedColoringEnabled)
        }
    }

    @Published var mutashabihatEnabled: Bool {
        didSet {
            UserDefaults.standard.set(mutashabihatEnabled, forKey: AppConstants.UserDefaultsKeys.mutashabihatEnabled)
        }
    }
    
    // MARK: - Audio Normalization Settings
    @Published var audioNormalizationEnabled: Bool {
        didSet {
            UserDefaults.standard.set(audioNormalizationEnabled, forKey: AppConstants.UserDefaultsKeys.audioNormalizationEnabled)
        }
    }
    
    @Published var targetLUFS: Float {
        didSet {
            UserDefaults.standard.set(targetLUFS, forKey: AppConstants.UserDefaultsKeys.targetLUFS)
        }
    }
    
    @Published var maxGainAdjustment: Float {
        didSet {
            UserDefaults.standard.set(maxGainAdjustment, forKey: AppConstants.UserDefaultsKeys.maxGainAdjustment)
        }
    }
    
    enum PlaybackMode: String, CaseIterable {
        case continuous = "continuous"
        case range = "range"
        
        var displayName: String {
            switch self {
            case .continuous: return "Continuous"
            case .range: return "Range"
            }
        }
    }

    enum ReaderMode: String, CaseIterable, Identifiable {
        case book
        case flow

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .book: return "Book"
            case .flow: return "Flow"
            }
        }
    }
    
    enum FontColorMode: String, CaseIterable {
        case normal = "normal"
        case bidahDalalah = "bidahDalalah"
        
        var displayName: String {
            switch self {
            case .normal:
                return "Normal"
            case .bidahDalalah:
                return "Custom"
            }
        }
        
        var description: String {
            switch self {
            case .normal:
                return "Standard black/white text colors"
            case .bidahDalalah:
                return "Custom font colors of your choice"
            }
        }
    }
    
    enum AppearanceMode: String, CaseIterable {
        case automatic = "automatic"
        case light = "light"
        case dark = "dark"
        
        var displayName: String {
            switch self {
            case .automatic:
                return "Automatic"
            case .light:
                return "Light"
            case .dark:
                return "Dark"
            }
        }
        
        var colorScheme: ColorScheme? {
            switch self {
            case .automatic:
                return nil
            case .light:
                return .light
            case .dark:
                return .dark
            }
        }
    }
    
    
    enum PageBackground: String, CaseIterable {
        case whiteBlack = "whiteBlack"
        case creamGray = "creamGray"
        case custom = "custom"
        
        var displayName: String {
            switch self {
            case .whiteBlack:
                return "White / Black"
            case .creamGray:
                return "Cream / Gray"
            case .custom:
                return "Custom Colors"
            }
        }
        
        var description: String {
            switch self {
            case .whiteBlack:
                return "Pure white (light) • Pure black (dark)"
            case .creamGray:
                return "Warm cream (light) • Soft gray (dark)"
            case .custom:
                return "Choose your own colors"
            }
        }
        
        func backgroundColor(for colorScheme: ColorScheme) -> Color {
            switch self {
            case .whiteBlack:
                return colorScheme == .dark ? Color.black : Color.white
            case .creamGray:
                return colorScheme == .dark ? Color(hex: "1a1a1c") : Color.clear // Will use image background
            case .custom:
                return AppSettings.shared.customBackgroundColor(for: colorScheme)
            }
        }
        
        var usesCreamImage: Bool {
            return self == .creamGray
        }
    }
    
    enum PencilAction: String, CaseIterable {
        case nextPrevious = "nextPrevious"
        case previousNext = "previousNext"
        
        var displayName: String {
            switch self {
            case .nextPrevious:
                return "Next / Previous"
            case .previousNext:
                return "Previous / Next"
            }
        }
        
        var description: String {
            switch self {
            case .nextPrevious:
                return "Double-Tap: Next page • Squeeze: Previous page"
            case .previousNext:
                return "Double-Tap: Previous page • Squeeze: Next page"
            }
        }
        
        var doubleTapIsNext: Bool {
            return self == .nextPrevious
        }
    }
    
    enum TextStyle: String, CaseIterable {
        case traditional = "traditional"
        case tajweed = "tajweed"
        
        var displayName: String {
            switch self {
            case .traditional:
                return "Traditional"
            case .tajweed:
                return "Tajweed"
            }
        }
        
        var description: String {
            switch self {
            case .traditional:
                return "Clean text with standard fonts"
            case .tajweed:
                return "Colorized text with Tajweed rules and special glyphs"
            }
        }
        
        var usesNPageFonts: Bool {
            return self == .traditional
        }
        
        var usesPageFonts: Bool {
            return self == .tajweed
        }
    }
    
    private init() {
        // Load saved settings or use defaults
        let savedAppearance = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.appearanceMode) ?? AppearanceMode.automatic.rawValue
        self.appearanceMode = AppearanceMode(rawValue: savedAppearance) ?? .automatic
        
        
        let savedPageBackground = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.pageBackground) ?? PageBackground.whiteBlack.rawValue
        self.pageBackground = PageBackground(rawValue: savedPageBackground) ?? .whiteBlack
        
        let savedPencilAction = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.pencilAction) ?? PencilAction.nextPrevious.rawValue
        self.pencilAction = PencilAction(rawValue: savedPencilAction) ?? .nextPrevious
        
        
        let savedTextStyle = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.textStyle) ?? TextStyle.traditional.rawValue
        self.textStyle = TextStyle(rawValue: savedTextStyle) ?? .traditional
        
        let savedCustomLightBg = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.customLightBackground) ?? AppConstants.Colors.defaultLightBackground
        self.customLightBackground = Color(hex: savedCustomLightBg)
        
        let savedCustomDarkBg = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.customDarkBackground) ?? AppConstants.Colors.defaultDarkBackground
        self.customDarkBackground = Color(hex: savedCustomDarkBg)
        
        let savedCustomLightFont = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.customLightFontColor) ?? AppConstants.Colors.defaultLightFont
        self.customLightFontColor = Color(hex: savedCustomLightFont)
        
        let savedCustomDarkFont = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.customDarkFontColor) ?? AppConstants.Colors.defaultDarkFont
        self.customDarkFontColor = Color(hex: savedCustomDarkFont)
        
        let savedFontColorMode = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.fontColorMode) ?? FontColorMode.normal.rawValue
        self.fontColorMode = FontColorMode(rawValue: savedFontColorMode) ?? .normal
        
        // Load search history
        self.searchHistory = Self.loadSearchHistory()
        
        // Load recent surahs
        self.recentSurahs = Self.loadRecentSurahs()
        
        // Load keep display awake setting (default to true)
        self.keepDisplayAwake = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.keepDisplayAwake) as? Bool ?? true
        
        // Load auto flip pages setting (default to true)
        self.autoFlipPages = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.autoFlipPages) as? Bool ?? true
        
        // Load haptic feedback setting (default to true)
        self.hapticFeedbackEnabled = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.hapticFeedbackEnabled) as? Bool ?? true
        
        // Load audio normalization settings
        self.audioNormalizationEnabled = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.audioNormalizationEnabled) as? Bool ?? true
        self.targetLUFS = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.targetLUFS) as? Float ?? -16.0
        self.maxGainAdjustment = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.maxGainAdjustment) as? Float ?? 12.0
        
        // Load random reciter settings
        self.randomReciterEnabled = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.randomReciterEnabled) as? Bool ?? false
        self.randomReciterFrequency = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.randomReciterFrequency) as? Int ?? 1
        let savedWhitelist = UserDefaults.standard.array(forKey: AppConstants.UserDefaultsKeys.randomReciterWhitelist) as? [String] ?? []
        self.randomReciterWhitelist = Set(savedWhitelist)
        
        // Load random surah settings
        self.randomSurahEnabled = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.randomSurahEnabled) as? Bool ?? false
        let savedSurahWhitelist = UserDefaults.standard.array(forKey: AppConstants.UserDefaultsKeys.randomSurahWhitelist) as? [Int] ?? []
        self.randomSurahWhitelist = Set(savedSurahWhitelist)
        
        // Load random history settings (with sensible defaults)
        self.randomReciterHistorySize = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.randomReciterHistorySize) as? Int ?? 4
        self.randomSurahHistorySize = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.randomSurahHistorySize) as? Int ?? 7
        
        // Load overlay settings (default to true for both)
        self.showPageNumberOverlay = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.showPageNumberOverlay) as? Bool ?? true
        self.showJuzNumberOverlay = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.showJuzNumberOverlay) as? Bool ?? true

        let savedReaderMode = UserDefaults.standard.string(forKey: AppConstants.UserDefaultsKeys.readerMode) ?? ReaderMode.book.rawValue
        self.readerMode = ReaderMode(rawValue: savedReaderMode) ?? .book
        self.tajweedColoringEnabled = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.tajweedColoringEnabled) as? Bool ?? true
        self.mutashabihatEnabled = UserDefaults.standard.object(forKey: AppConstants.UserDefaultsKeys.mutashabihatEnabled) as? Bool ?? false
    }
    
    
    // MARK: - Custom Color Management
    func customBackgroundColor(for colorScheme: ColorScheme) -> Color {
        return colorScheme == .dark ? customDarkBackground : customLightBackground
    }
    
    func customFontColor(for colorScheme: ColorScheme) -> Color? {
        // Only return custom font colors if user has enabled them AND is in traditional mode
        guard fontColorMode == .bidahDalalah && textStyle == .traditional else { return nil }
        return colorScheme == .dark ? customDarkFontColor : customLightFontColor
    }
    
    var canUseCustomFontColors: Bool {
        return textStyle == .traditional
    }
    
    // MARK: - Search History Management
    func addToSearchHistory(title: String, subtitle: String, page: Int) {
        let newItem = SearchHistoryItem(title: title, subtitle: subtitle, page: page, timestamp: Date())
        
        // Remove if already exists (to avoid duplicates)
        searchHistory.removeAll { $0.page == newItem.page }
        
        // Add to beginning
        searchHistory.insert(newItem, at: 0)
        
        // Keep only 5 most recent
        if searchHistory.count > 5 {
            searchHistory = Array(searchHistory.prefix(5))
        }
    }
    
    func moveToTopOfHistory(page: Int) {
        guard let index = searchHistory.firstIndex(where: { $0.page == page }) else { return }
        let item = searchHistory.remove(at: index)
        let updatedItem = SearchHistoryItem(title: item.title, subtitle: item.subtitle, page: item.page, timestamp: Date())
        searchHistory.insert(updatedItem, at: 0)
    }
    
    private func saveSearchHistory() {
        do {
            let data = try JSONEncoder().encode(searchHistory)
            UserDefaults.standard.set(data, forKey: AppConstants.UserDefaultsKeys.searchHistory)
        } catch {
            print("Failed to save search history: \(error)")
        }
    }
    
    private static func loadSearchHistory() -> [SearchHistoryItem] {
        guard let data = UserDefaults.standard.data(forKey: AppConstants.UserDefaultsKeys.searchHistory) else {
            return []
        }
        
        do {
            return try JSONDecoder().decode([SearchHistoryItem].self, from: data)
        } catch {
            print("Failed to load search history: \(error)")
            return []
        }
    }
    
    // MARK: - Recent Surahs Management
    func addToRecentSurahs(surahNumber: Int, source: String) {
        guard let surahName = SurahNames.englishNames[surahNumber] else { return }
        
        let newItem = RecentSurahItem(surahNumber: surahNumber, surahName: surahName, timestamp: Date(), source: source)
        
        // Remove if already exists (to avoid duplicates)
        recentSurahs.removeAll { $0.surahNumber == newItem.surahNumber }
        
        // Add to beginning
        recentSurahs.insert(newItem, at: 0)
        
        // Keep only 10 most recent
        if recentSurahs.count > 10 {
            recentSurahs = Array(recentSurahs.prefix(10))
        }
    }
    
    private func saveRecentSurahs() {
        do {
            let data = try JSONEncoder().encode(recentSurahs)
            UserDefaults.standard.set(data, forKey: AppConstants.UserDefaultsKeys.recentSurahs)
        } catch {
            print("Failed to save recent surahs: \(error)")
        }
    }
    
    private static func loadRecentSurahs() -> [RecentSurahItem] {
        guard let data = UserDefaults.standard.data(forKey: AppConstants.UserDefaultsKeys.recentSurahs) else {
            return []
        }
        
        do {
            return try JSONDecoder().decode([RecentSurahItem].self, from: data)
        } catch {
            print("Failed to load recent surahs: \(error)")
            return []
        }
    }
    
    // === RANGE/RANGE-MODE API STUBS (to keep player compiling) ===
    var playbackMode: PlaybackMode { .continuous }
    var rangeStartSurah: Int { 1 }
    var rangeStartVerse: Int { 1 }
    var rangeEndSurah: Int { 114 }
    var rangeEndVerse: Int { 7 }
    // === END STUBS ===
}
