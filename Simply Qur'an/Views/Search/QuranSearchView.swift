import SwiftUI

struct QuranSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var currentPage: Int
    @StateObject private var searchEngine = QuranSearch.shared
    @StateObject private var appSettings = AppSettings.shared
    @State private var searchText = ""
    @State private var searchResults: [QuranSearch.SearchResult] = []
    @State private var showingError = false
    @State private var selectedCategory: SearchCategory = .suggestions
    @FocusState private var isSearchFocused: Bool
    @State private var searchTask: Task<Void, Never>?
    let isLandscape: Bool // This will now represent isTwoPageView
    
    enum SearchCategory: String, CaseIterable {
        case suggestions = "For You"
        case surahs = "Surahs"
        case juz = "Juz"
    }
    
    // Computed property for available categories based on search history
    private var availableCategories: [SearchCategory] {
        var categories: [SearchCategory] = []
        
        // Only show "For You" if there's search history
        if !appSettings.searchHistory.isEmpty {
            categories.append(.suggestions)
        }
        
        categories.append(.surahs)
        categories.append(.juz)
        
        return categories
    }
    
    var body: some View {
        NavigationStack {
            /*VStack(spacing: 0) {
             // Search bar
             searchBar
             
             // Results or selection view
             if searchText.isEmpty {
             selectionView
             } else {
             searchResultsView
             }
             
             Spacer()
             }
             .navigationTitle("Search")
             .navigationBarTitleDisplayMode(.inline)
             .toolbar {
             ToolbarItem(placement: .navigationBarLeading) {
             Button {
             dismiss()
             } label: {
             Image(systemName: "checkmark")
             }
             }
             }*/
            Text("Hi")
                .searchable(text: $searchText)
                .toolbar {
                    ToolbarItem(placement: .bottomBar) {
                        Button {} label: { Label("Recent Items", systemImage: "square.and.pencil") }
                    }
                    ToolbarSpacer(placement: .bottomBar)
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                }
        }
    }
    
    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)
                .font(.system(size: 18, weight: .medium))
            
            TextField("Search by page, juz, or names", text: $searchText)
                .textFieldStyle(PlainTextFieldStyle())
                .font(.system(size: 16))
                .focused($isSearchFocused)
#if os(iOS)
                .autocapitalization(.none)
                .disableAutocorrection(true)
#endif
                .onChange(of: searchText) { _, newValue in
                    searchTask?.cancel()
                    
                    let currentTask = Task {
                        do {
                            // Debounce search by 0.3 seconds
                            try await Task.sleep(nanoseconds: 300_000_000)
                            
                            // Check if task is still valid before proceeding
                            try Task.checkCancellation()
                            
                            let results = await searchEngine.search(newValue)
                            
                            try Task.checkCancellation()
                            
                            await MainActor.run {
                                self.searchResults = results
                            }
                        } catch is CancellationError {
                            // Expected when cancelling - do nothing
                        } catch {
                            // Handle other errors
                            print("Search error: \(error)")
                        }
                    }
                    searchTask = currentTask
                }
            
            if !searchText.isEmpty {
                Button(action: {
                    searchText = ""
                    searchResults = []
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                        .font(.system(size: 18, weight: .medium))
                }
                .buttonStyle(PlainButtonStyle())
                .contentShape(Circle())
                .frame(width: 32, height: 32)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .contentShape(Capsule())
        .onTapGesture {
            isSearchFocused = true
        }
    }
    
    private var selectionView: some View {
        VStack(spacing: 0) {
            // Category Picker - only show if there are multiple categories
            if availableCategories.count > 1 {
                Picker("Category", selection: $selectedCategory) {
                    ForEach(availableCategories, id: \.self) { category in
                        Text(category.rawValue).tag(category)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .onChange(of: availableCategories) { _, newCategories in
                    // Update selectedCategory if current selection is not available
                    if !newCategories.contains(selectedCategory) {
                        selectedCategory = newCategories.first ?? .surahs
                    }
                }
            }
            
            // Content based on selected category
            ScrollView {
                LazyVStack(spacing: 8) {
                    // If no categories are available (no search history), default to surahs
                    let categoryToShow = availableCategories.contains(selectedCategory) ? selectedCategory : (availableCategories.first ?? .surahs)
                    
                    if categoryToShow == .suggestions {
                        smartSuggestionsView
                    } else if categoryToShow == .surahs {
                        surahListView
                    } else if categoryToShow == .juz {
                        juzListView
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }
    
    private var searchResultsView: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(searchResults, id: \.self) { result in
                    searchResultView(result)
                }
            }
            .padding(.vertical, 8)
        }
    }
    
    private var surahListView: some View {
        ForEach(1...114, id: \.self) { surahNumber in
            if let surahName = SurahNames.englishNames[surahNumber],
               let page = searchEngine.getPageForSurah(number: surahNumber) {
                surahRowView(number: surahNumber, name: surahName, page: page)
            }
        }
    }
    
    private var juzListView: some View {
        ForEach(allJuzInfo, id: \.juz) { juzInfo in
            juzRowView(juzInfo: juzInfo)
        }
    }
    
    
    
    private func surahRowView(number: Int, name: String, page: Int) -> some View {
        HStack {
            // Number circle
            Text("\(number)")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 32, height: 32)
                .background(Color.accentColor, in: Circle())
            
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline)
                    .foregroundColor(.primary)
                Text("Page \(page)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "arrow.right.circle.fill")
                .font(.title2)
                .foregroundColor(.accentColor)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .onTapGesture {
            // Add to search history
            appSettings.addToSearchHistory(title: name, subtitle: "Surah \(number)", page: page)
            // Track surah in recent activity
            appSettings.addToRecentSurahs(surahNumber: number, source: "search")
            navigateToPage(page)
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: false)
    }
    
    private func juzRowView(juzInfo: JuzInfo) -> some View {
        HStack {
            // Juz number with special styling
            VStack {
                Text("JUZ")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                Text("\(juzInfo.juz)")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            .frame(width: 44, height: 44)
            .background(
                LinearGradient(
                    colors: [Color.purple, Color.blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 8)
            )
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Juz \(juzInfo.juz)")
                    .font(.headline)
                    .foregroundColor(.primary)
                Text("Starts: \(juzInfo.startSurahName) \(juzInfo.startAyah)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text("Page \(juzInfo.page)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "arrow.right.circle.fill")
                .font(.title2)
                .foregroundColor(.accentColor)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .onTapGesture {
            // Add to search history
            appSettings.addToSearchHistory(title: "Juz \(juzInfo.juz)", subtitle: "Starts: \(juzInfo.startSurahName)", page: juzInfo.page)
            navigateToPage(juzInfo.page)
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: false)
    }
    
    
    
    private func searchResultView(_ result: QuranSearch.SearchResult) -> some View {
        HStack {
            Image(systemName: searchResultIcon(for: result.matchType))
                .font(.title2)
                .foregroundColor(.accentColor)
            
            VStack(alignment: .leading) {
                Text(searchResultTitle(for: result))
                    .font(.headline)
                Text("Page \(result.page)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button(action: {
                // Add to search history
                let title = searchResultTitle(for: result)
                let subtitle = "Search result"
                appSettings.addToSearchHistory(title: title, subtitle: subtitle, page: result.page)
                
                // Track surah if search result is surah-related
                if let surahNumber = extractSurahNumberFromSearchResult(result) {
                    appSettings.addToRecentSurahs(surahNumber: surahNumber, source: "search")
                }
                
                navigateToPage(result.page)
            }) {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.title2)
                    .scaleEffect(1.0)
                    .animation(.spring(response: 0.2, dampingFraction: 0.6), value: currentPage)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
    }
    
    private func navigateToPage(_ page: Int) {
        var targetPage = page
        if isLandscape && page % 2 == 0 {
            targetPage -= 1
        }
        
        withAnimation(.spring(
            response: 0.5,
            dampingFraction: 0.8,
            blendDuration: 0.3
        )) {
            currentPage = targetPage
        }
        
        // Dismiss search view after navigation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            dismiss()
        }
    }
    
    private func searchResultIcon(for matchType: QuranSearch.SearchResult.MatchType) -> String {
        switch matchType {
        case .surahName:
            return "text.book.closed"
        case .surahNumber:
            return "number"
        case .pageNumber:
            return "book"
        case .juzNumber:
            return "rectangle.stack"
        case .ayahText:
            return "quote.bubble"
        }
    }
    
    private func searchResultTitle(for result: QuranSearch.SearchResult) -> String {
        switch result.matchType {
        case .surahName:
            return result.surahName ?? result.query
        case .surahNumber:
            if let surahName = result.surahName {
                return "\(surahName) (Surah \(result.query))"
            }
            return "Surah \(result.query)"
        case .pageNumber:
            return "Page \(result.query)"
        case .juzNumber:
            return result.surahName ?? "Juz \(result.query)"
        case .ayahText:
            return result.surahName.map { "\($0) \(result.query)" } ?? result.query
        }
    }
    
    private var smartSuggestionsView: some View {
        VStack(spacing: 16) {
            // Suggested Section (Search History)
            if !appSettings.searchHistory.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundColor(.pink)
                        Text("Suggested")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    
                    ForEach(appSettings.searchHistory.prefix(5), id: \.id) { historyItem in
                        suggestedHistoryRow(
                            title: historyItem.title,
                            subtitle: historyItem.subtitle,
                            page: historyItem.page
                        )
                    }
                }
            }
            
        }
    }
    
    
    private func suggestedHistoryRow(title: String, subtitle: String, page: Int) -> some View {
        Button(action: {
            // Move to top of history when clicked
            appSettings.moveToTopOfHistory(page: page)
            navigateToPage(page)
        }) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.pink)
                    .frame(width: 24, height: 24)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    colors: [Color.pink.opacity(0.1), Color.pink.opacity(0.05)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.pink.opacity(0.2), lineWidth: 1)
            )
            .padding(.horizontal, 16)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func smartSuggestionRow(title: String, subtitle: String, page: Int, icon: String, color: Color) -> some View {
        Button(action: {
            navigateToPage(page)
        }) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(color)
                    .frame(width: 24, height: 24)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 16)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func extractSurahNumberFromSearchResult(_ result: QuranSearch.SearchResult) -> Int? {
        switch result.matchType {
        case .surahName:
            // Find surah number by name
            if let surahName = result.surahName {
                for (number, name) in SurahNames.englishNames {
                    if name == surahName {
                        return number
                    }
                }
            }
            return nil
            
        case .surahNumber:
            // Extract surah number from query
            return Int(result.query)
            
        case .pageNumber:
            // Get surah for this page
            return searchEngine.getSurahForPage(page: result.page)
            
        case .juzNumber:
            // For juz results, we can't determine a specific surah
            return nil
        case .ayahText:
            return Int(result.query.split(separator: ":").first ?? "")
        }
    }
}
