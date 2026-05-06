import Foundation
import CarPlay
import UIKit

@MainActor
class CarPlayNavigationHelper: ObservableObject {
    
    // MARK: - Singleton
    static let shared = CarPlayNavigationHelper()
    
    // MARK: - Navigation State
    @Published var currentState: CarPlayNavigationState = .categories
    private var navigationStack: [CarPlayNavigationState] = [.categories]
    
    // MARK: - Recent Surahs Management
    private let maxRecentSurahs = 8
    private let recentSurahsKey = "CarPlayRecentSurahs"
    @Published private(set) var recentSurahs: [Int] = []
    
    // MARK: - Dependencies
    private let audioPlayer = QuranAudioPlayer.shared
    
    private init() {
        loadRecentSurahs()
        
        // Listen for surah changes to update recents
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(surahChanged),
            name: NSNotification.Name("SurahChanged"),
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Navigation Methods
    
    func navigateTo(_ state: CarPlayNavigationState) {
        navigationStack.append(state)
        currentState = state
    }
    
    func goBack() -> Bool {
        guard navigationStack.count > 1 else { return false }
        
        navigationStack.removeLast()
        currentState = navigationStack.last ?? .categories
        return true
    }
    
    func resetToRoot() {
        navigationStack = [.categories]
        currentState = .categories
    }
    
    var canGoBack: Bool {
        return navigationStack.count > 1
    }
    
    // MARK: - Template Creation Methods
    
    func createTemplate(for state: CarPlayNavigationState) -> CPListTemplate {
        print(" CarPlay Navigation: Creating template for state: \(state.title)")
        
        switch state {
        case .categories:
            return createCategoriesTemplate()
        case .category(let category):
            return createCategoryTemplate(category)
        case .juzList:
            return createJuzListTemplate()
        case .juzDetail(let juz):
            return createJuzDetailTemplate(juz)
        case .surahList(let surahs, let title):
            return createSurahListTemplate(surahs: surahs, title: title)
        }
    }
    
    // MARK: - Categories Template
    
    private func createCategoriesTemplate() -> CPListTemplate {
        var items: [CPListItem] = []
        
        // Quick Access (only if we have recent surahs)
        if !recentSurahs.isEmpty {
            let quickAccessItem = CPListItem(
                text: SurahCategory.quickAccess.rawValue,
                detailText: SurahCategory.quickAccess.description
            )
            quickAccessItem.setImage(UIImage(systemName: SurahCategory.quickAccess.systemImageName))
            quickAccessItem.handler = { [weak self] _, completion in
                self?.handleQuickAccess()
                completion()
            }
            items.append(quickAccessItem)
        }
        
        // By Juz (Primary method)
        let juzItem = CPListItem(
            text: SurahCategory.byJuz.rawValue,
            detailText: SurahCategory.byJuz.description
        )
        juzItem.setImage(UIImage(systemName: SurahCategory.byJuz.systemImageName))
        juzItem.handler = { [weak self] _, completion in
            self?.navigateTo(.juzList)
            completion()
        }
        items.append(juzItem)
        
        // All Surahs (fallback)
        let allSurahsItem = CPListItem(
            text: SurahCategory.allSurahs.rawValue,
            detailText: SurahCategory.allSurahs.description
        )
        allSurahsItem.setImage(UIImage(systemName: SurahCategory.allSurahs.systemImageName))
        allSurahsItem.handler = { [weak self] _, completion in
            self?.navigateTo(.category(.allSurahs))
            completion()
        }
        items.append(allSurahsItem)
        
        let template = CPListTemplate(title: "Browse Surahs", sections: [CPListSection(items: items)])
        template.tabImage = UIImage(systemName: "list.number")
        
        return template
    }
    
    // MARK: - Category Template
    
    private func createCategoryTemplate(_ category: SurahCategory) -> CPListTemplate {
        switch category {
        case .quickAccess:
            // This should not be called directly since quickAccess is handled in handleQuickAccess()
            // But provide a fallback template just in case
            return createSurahListTemplate(surahs: recentSurahs, title: "Quick Access")
        case .allSurahs:
            // Direct surah list
            let surahs = SurahCategoryData.getSurahsForCategory(category)
            return createSurahListTemplate(surahs: surahs, title: category.rawValue)
        case .byJuz:
            // This should not be called directly since byJuz uses juzList navigation
            // But provide a fallback template just in case
            let surahs = Array(1...114)
            return createSurahListTemplate(surahs: surahs, title: category.rawValue)
        }
    }
    
    // MARK: - Recent Surahs Method
    
    private func getRecentSurahsFromActivity() -> [Int] {
        // Get recent surahs from the new tracking system
        let appSettings = AppSettings.shared
        
        // Use the tracked recent surahs, ordered by most recent first
        let recentSurahNumbers = appSettings.recentSurahs.map { $0.surahNumber }
        
        // If we don't have any recent surahs yet, fall back to extracting from search history
        if recentSurahNumbers.isEmpty {
            var recentFromSearch: Set<Int> = Set()
            for searchItem in appSettings.searchHistory {
                if let surahNumber = extractSurahNumberFromSearchTitle(searchItem.title) {
                    recentFromSearch.insert(surahNumber)
                }
            }
            return Array(recentFromSearch).sorted().prefix(8).map { $0 }
        }
        
        // Return the most recent surahs (already sorted by recency)
        return Array(recentSurahNumbers.prefix(8))
    }
    
    private func extractSurahNumberFromSearchTitle(_ title: String) -> Int? {
        // Handle titles like "Surah 1", "Al-Fatiha", etc.
        if title.hasPrefix("Surah ") {
            let numberString = String(title.dropFirst(6))
            return Int(numberString)
        }
        
        // Try to find surah by name
        for (number, name) in SurahNames.englishNames {
            if title.contains(name) {
                return number
            }
        }
        
        return nil
    }
    
    // MARK: - Juz Templates
    
    private func createJuzListTemplate() -> CPListTemplate {
        let items = (1...30).map { juzNumber in
            createJuzItem(juzNumber)
        }
        
        let template = CPListTemplate(
            title: "By Juz",
            sections: [CPListSection(items: items)]
        )
        
        return template
    }
    
    private func createJuzItem(_ juzNumber: Int) -> CPListItem {
        let title = SurahCategoryData.getJuzTitle(juzNumber)
        let surahs = SurahCategoryData.getSurahsForJuz(juzNumber)
        let surahCount = surahs.count
        let detailText = "\(surahCount) surah\(surahCount == 1 ? "" : "s")"
        
        let item = CPListItem(text: title, detailText: detailText)
        
        item.handler = { [weak self] _, completion in
            self?.navigateTo(.juzDetail(juzNumber))
            completion()
        }
        
        return item
    }
    
    private func createJuzDetailTemplate(_ juzNumber: Int) -> CPListTemplate {
        print(" CarPlay Navigation: Creating Juz detail template for Juz \(juzNumber)")
        let surahs = SurahCategoryData.getSurahsForJuz(juzNumber)
        let title = SurahCategoryData.getJuzTitle(juzNumber)
        
        // Validate that we have surahs to display
        guard !surahs.isEmpty else {
            print(" CarPlay Navigation: Warning - No surahs found for Juz \(juzNumber)")
            return CPListTemplate(title: title, sections: [CPListSection(items: [])])
        }
        
        return createJuzSurahListTemplate(surahs: surahs, title: title, juzNumber: juzNumber)
    }
    
    // MARK: - Surah List Template
    
    private func createSurahListTemplate(surahs: [Int], title: String) -> CPListTemplate {
        let items = surahs.map { surahNumber in
            createSurahItem(surahNumber)
        }
        
        let template = CPListTemplate(title: title, sections: [CPListSection(items: items)])
        
        return template
    }
    
    private func createJuzSurahListTemplate(surahs: [Int], title: String, juzNumber: Int) -> CPListTemplate {
        let items = surahs.map { surahNumber in
            createJuzSurahItem(surahNumber, juzNumber: juzNumber)
        }
        
        let template = CPListTemplate(title: title, sections: [CPListSection(items: items)])
        
        return template
    }
    
    private func createSurahItem(_ surahNumber: Int) -> CPListItem {
        let surahName = SurahNames.englishNames[surahNumber] ?? "Surah \(surahNumber)"
        let meaning = SurahNames.englishMeanings[surahNumber] ?? ""
        
        let item = CPListItem(
            text: "\(surahNumber). \(surahName)",
            detailText: meaning
        )
        
        // Set playing indicator if this is the current surah
        if surahNumber == audioPlayer.currentSurah && audioPlayer.currentItem != nil {
            let shouldSkip = audioPlayer.isReciterChanging && audioPlayer.pendingReciterChange != nil
            if !shouldSkip {
                item.isPlaying = audioPlayer.isPlaying
            }
        }
        
        // Add visual indicator for current surah (in addition to playing indicator)
        if surahNumber == audioPlayer.currentSurah {
            item.setAccessoryImage(UIImage(systemName: audioPlayer.currentItem != nil ? "speaker.wave.3.fill" : "bookmark.circle.fill"))
        }
        
        item.handler = { [weak self] _, completion in
            self?.playSurah(surahNumber)
            completion()
        }
        
        return item
    }
    
    private func createJuzSurahItem(_ surahNumber: Int, juzNumber: Int) -> CPListItem {
        let surahName = SurahNames.englishNames[surahNumber] ?? "Surah \(surahNumber)"
        let meaning = SurahNames.englishMeanings[surahNumber] ?? ""
        
        // Add starting ayah info if this surah starts the Juz
        var detailText = meaning
        if let juzInfo = allJuzInfo.first(where: { $0.juz == juzNumber }),
           juzInfo.startSurahNumber == surahNumber && juzInfo.startAyah > 1 {
            detailText = detailText.isEmpty ? "From ayah \(juzInfo.startAyah)" : "\(meaning) • From ayah \(juzInfo.startAyah)"
        }
        
        let item = CPListItem(
            text: "\(surahNumber). \(surahName)",
            detailText: detailText
        )
        
        // Set playing indicator if this is the current surah
        if surahNumber == audioPlayer.currentSurah && audioPlayer.currentItem != nil {
            let shouldSkip = audioPlayer.isReciterChanging && audioPlayer.pendingReciterChange != nil
            if !shouldSkip {
                item.isPlaying = audioPlayer.isPlaying
            }
        }
        
        // Add visual indicator for current surah (in addition to playing indicator)
        if surahNumber == audioPlayer.currentSurah {
            item.setAccessoryImage(UIImage(systemName: audioPlayer.currentItem != nil ? "speaker.wave.3.fill" : "bookmark.circle.fill"))
        }
        
        item.handler = { [weak self] _, completion in
            self?.playFromJuz(juzNumber, surahNumber: surahNumber)
            completion()
        }
        
        return item
    }
    
    // MARK: - Quick Access Handling
    
    private func handleQuickAccess() {
        navigateTo(.surahList(recentSurahs, "Recent Surahs"))
    }
    
    // MARK: - Playback Methods
    
    private func playSurah(_ surahNumber: Int) {
        print(" CarPlay Navigation: Playing Surah \(surahNumber)")
        audioPlayer.loadSurah(surahNumber, startingAt: 1, reciter: ReciterManager.shared.currentReciter, autoPlay: true)
        
        // Add to recent surahs
        addToRecentSurahs(surahNumber)
        
        // Post notification for other components
        NotificationCenter.default.post(
            name: NSNotification.Name("SurahChanged"),
            object: surahNumber
        )
    }
    
    private func playFromJuz(_ juzNumber: Int, surahNumber: Int) {
        print(" CarPlay Navigation: Playing from Juz \(juzNumber), Surah \(surahNumber)")
        
        // Get the Juz info to determine the correct starting ayah
        if let juzInfo = allJuzInfo.first(where: { $0.juz == juzNumber }),
           juzInfo.startSurahNumber == surahNumber {
            // This surah starts the Juz, so start from the Juz's starting ayah
            audioPlayer.loadSurah(surahNumber, startingAt: juzInfo.startAyah, reciter: ReciterManager.shared.currentReciter, autoPlay: true)
        } else {
            // This surah appears later in the Juz, so start from the beginning of the surah
            audioPlayer.loadSurah(surahNumber, startingAt: 1, reciter: ReciterManager.shared.currentReciter, autoPlay: true)
        }
        
        // Add to recent surahs
        addToRecentSurahs(surahNumber)
        
        // Post notification for other components
        NotificationCenter.default.post(
            name: NSNotification.Name("SurahChanged"),
            object: surahNumber
        )
    }

    
    // MARK: - Recent Surahs Management
    
    @objc private func surahChanged(_ notification: Notification) {
        guard let surahNumber = notification.object as? Int else { return }
        addToRecentSurahs(surahNumber)
    }
    
    private func addToRecentSurahs(_ surahNumber: Int) {
        // Remove if already exists
        recentSurahs.removeAll { $0 == surahNumber }
        
        // Add to front
        recentSurahs.insert(surahNumber, at: 0)
        
        // Limit to max count
        if recentSurahs.count > maxRecentSurahs {
            recentSurahs = Array(recentSurahs.prefix(maxRecentSurahs))
        }
        
        saveRecentSurahs()
    }
    
    private func loadRecentSurahs() {
        if let saved = UserDefaults.standard.array(forKey: recentSurahsKey) as? [Int] {
            recentSurahs = saved
        }
    }
    
    private func saveRecentSurahs() {
        UserDefaults.standard.set(recentSurahs, forKey: recentSurahsKey)
    }
    
    // MARK: - Update Playing Indicators
    
    func updatePlayingIndicators(in template: CPListTemplate) {
        guard let section = template.sections.first else { return }
        
        for item in section.items {
            if let listItem = item as? CPListItem {
                listItem.isPlaying = false
                
                // Check if this item represents the current surah
                if let itemText = listItem.text,
                   let surahNumber = extractSurahNumber(from: itemText) {
                    if surahNumber == audioPlayer.currentSurah && audioPlayer.currentItem != nil {
                        let shouldSkip = audioPlayer.isReciterChanging && audioPlayer.pendingReciterChange != nil
                        if !shouldSkip {
                            listItem.isPlaying = audioPlayer.isPlaying
                        }
                    }
                }
            }
        }
        
        template.updateSections(template.sections)
    }
    
    private func extractSurahNumber(from text: String) -> Int? {
        // Extract number from format "1. Al-Fatiha" or "Juz 1: Al-Fatiha"
        let components = text.components(separatedBy: ".")
        if let firstComponent = components.first?.trimmingCharacters(in: .whitespaces),
           let number = Int(firstComponent) {
            return number
        }
        return nil
    }
}