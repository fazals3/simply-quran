import Foundation
import SwiftUI

@MainActor
class DeepLinkManager: ObservableObject {
    static let shared = DeepLinkManager()
    
    @Published var pendingNavigation: NavigationRequest?
    
    struct NavigationRequest {
        let page: Int
        let timestamp: Date
        
        var isValid: Bool {
            Date().timeIntervalSince(timestamp) < AppConstants.Animation.deepLinkTimeout
        }
    }
    
    private init() {}
    
    func handleURL(_ url: URL) -> Bool {
        guard url.scheme == AppConstants.URLSchemes.simplyQuran else { return false }
        
        let host = url.host?.lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }
        
        Task {
            switch host {
            case "verse", "ayah":
                await handleVerseURL(url, pathComponents: pathComponents)
            case "page":
                handlePageURL(url, pathComponents: pathComponents)
            case "surah", "chapter":
                await handleSurahURL(url, pathComponents: pathComponents)
            default:
                break
            }
        }
        return true // Assume handling is initiated
    }
    
    private func handleVerseURL(_ url: URL, pathComponents: [String]) async {
        // This functionality is not supported by the current search system.
        // We can re-implement this later if needed.
    }
    
    private func handlePageURL(_ url: URL, pathComponents: [String]) {
        // Format: simplyquran://page/123
        guard pathComponents.count == 1,
              let page = Int(pathComponents[0]),
              AppConstants.Quran.pageRange.contains(page) else {
            return
        }
        
        navigateToPage(page)
    }
    
    private func handleSurahURL(_ url: URL, pathComponents: [String]) async {
        // Format: simplyquran://surah/1 or simplyquran://surah/Al-Fatiha
        guard pathComponents.count == 1 else { return }
        
        let identifier = pathComponents[0]
        
        // Try as surah number first
        if let surahNumber = Int(identifier),
           let page = QuranSearch.shared.getPageForSurah(number: surahNumber) {
            navigateToPage(page)
            return
        }
        
        // Try as surah name
        let searchResults = await QuranSearch.shared.search(identifier)
        if let firstResult = searchResults.first(where: { $0.matchType == .surahName }) {
            navigateToPage(firstResult.page)
        }
    }
    
    private func navigateToPage(_ page: Int) {
        pendingNavigation = NavigationRequest(page: page, timestamp: Date())
    }
}
