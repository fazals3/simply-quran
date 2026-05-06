import SwiftUI

struct SurahAyahSelectionView: View {
    @Binding var selectedSurah: Int
    @Binding var selectedAyah: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var tempSurah: Int = 1
    @State private var searchText = ""
    @State private var filteredSurahs: [Int] = Array(1...114)
    @StateObject private var quranSearch = QuranSearch.shared
    @StateObject private var reciterManager = ReciterManager.shared

    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    var body: some View {
        NavigationStack {
            surahSelectionView
            .background(
                LinearGradient(
                    stops: [
                        .init(color: (colorScheme == .dark ? Color.blue.opacity(0.1) : Color(hex: "#33065c").opacity(0.05)), location: 0.0),
                        .init(color: Color.clear, location: 0.3),
                        .init(color: (colorScheme == .dark ? Color.blue.opacity(0.05) : Color(hex: "#33065c").opacity(0.02)), location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("Select Surah")
            .navigationBarTitleDisplayMode(.large)
        }
        .onAppear {
            tempSurah = selectedSurah
        }
    }
    
    private var surahSelectionView: some View {
        VStack(spacing: 0) {
            // Search Bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 16))
                
                TextField("Search surahs...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .onChange(of: searchText) { _, newValue in
                        performSearch(newValue)
                    }
                
                if !searchText.isEmpty {
                    Button(action: {
                        searchText = ""
                        filteredSurahs = Array(1...114)
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .font(.system(size: 16))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            
            // Surah List
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredSurahs, id: \.self) { surahNumber in
                            surahRow(surahNumber: surahNumber)
                                .id(surahNumber)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .onAppear {
                    // Auto-scroll to currently selected surah with a small delay for LazyVStack
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        if filteredSurahs.contains(selectedSurah) {
                            withAnimation(.easeInOut(duration: 0.5)) {
                                proxy.scrollTo(selectedSurah, anchor: .center)
                            }
                        }
                    }
                }
                .onChange(of: filteredSurahs) { _, newFilteredSurahs in
                    // Re-scroll when filter changes and selected surah is still in the filtered list
                    if newFilteredSurahs.contains(selectedSurah) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            withAnimation(.easeInOut(duration: 0.5)) {
                                proxy.scrollTo(selectedSurah, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
    }
    
    
    private func surahRow(surahNumber: Int) -> some View {
        Button(action: {
            selectedSurah = surahNumber
            selectedAyah = 1 // Reset to first ayah
            dismiss()
        }) {
            HStack(spacing: 16) {
                // Surah Number / Checkmark
                Group {
                    if selectedSurah == surahNumber {
                        Image(systemName: "checkmark")
                            .font(.system(size: isIPad ? 18 : 16, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(surahNumber)")
                            .font(.system(size: isIPad ? 18 : 16, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: isIPad ? 40 : 36, height: isIPad ? 40 : 36)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [colorScheme == .dark ? Color.blue : Color(hex: "#33065c"), (colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8))],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                
                // Surah Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(getSurahName(surahNumber))
                        .font(.system(size: isIPad ? 18 : 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    
                    Text("\(getAyahCount(for: surahNumber)) Ayahs")
                        .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                // Download Status
                if let currentReciter = reciterManager.currentReciter, ReciterAudioDownloadManager.shared.isDownloaded(surahNumber, for: currentReciter) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.green)
                        Text("Downloaded")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.green)
                    }
                }
                
                // Navigation Indicator
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    
    private func getSurahName(_ surahNumber: Int) -> String {
        return SurahNames.englishNames[surahNumber] ?? "Surah \(surahNumber)"
    }
    
    private func getAyahCount(for surahNumber: Int) -> Int {
        // This is a simplified ayah count - you should replace with actual data
        let ayahCounts = [
            1: 7, 2: 286, 3: 200, 4: 176, 5: 120, 6: 165, 7: 206, 8: 75, 9: 129, 10: 109,
            11: 123, 12: 111, 13: 43, 14: 52, 15: 99, 16: 128, 17: 111, 18: 110, 19: 98, 20: 135,
            21: 112, 22: 78, 23: 118, 24: 64, 25: 77, 26: 227, 27: 93, 28: 88, 29: 69, 30: 60,
            31: 34, 32: 30, 33: 73, 34: 54, 35: 45, 36: 83, 37: 182, 38: 88, 39: 75, 40: 85,
            41: 54, 42: 53, 43: 89, 44: 59, 45: 37, 46: 35, 47: 38, 48: 29, 49: 18, 50: 45,
            51: 60, 52: 49, 53: 62, 54: 55, 55: 78, 56: 96, 57: 29, 58: 22, 59: 24, 60: 13,
            61: 14, 62: 11, 63: 11, 64: 18, 65: 12, 66: 12, 67: 30, 68: 52, 69: 52, 70: 44,
            71: 28, 72: 28, 73: 20, 74: 56, 75: 40, 76: 31, 77: 50, 78: 40, 79: 46, 80: 42,
            81: 29, 82: 19, 83: 36, 84: 25, 85: 22, 86: 17, 87: 19, 88: 26, 89: 30, 90: 20,
            91: 15, 92: 21, 93: 11, 94: 8, 95: 8, 96: 19, 97: 5, 98: 8, 99: 8, 100: 11,
            101: 11, 102: 8, 103: 3, 104: 9, 105: 5, 106: 4, 107: 7, 108: 3, 109: 6, 110: 3,
            111: 5, 112: 4, 113: 5, 114: 6
        ]
        return ayahCounts[surahNumber] ?? 1
    }

    private func performSearch(_ query: String) {
        if query.isEmpty {
            filteredSurahs = Array(1...114)
            return
        }

        Task {
            let searchResults = await quranSearch.search(query)
            let surahNumbers = searchResults.compactMap { result -> Int? in
                guard result.matchType == .surahName || result.matchType == .surahNumber else { return nil }
                // The surah number can be derived from the page number, but it's better to have it directly.
                // For now, we will extract it from the surah name.
                if let surahName = result.surahName,
                   let surahNumber = SurahNames.englishNames.first(where: { $0.value == surahName })?.key {
                    return surahNumber
                }
                return nil
            }

            await MainActor.run {
                if surahNumbers.isEmpty {
                    // Fallback to basic text matching if Spotlight yields no results
                    filteredSurahs = Array(1...114).filter {
                        let surahName = getSurahName($0)
                        return surahName.localizedCaseInsensitiveContains(query) || String($0).contains(query)
                    }
                } else {
                    filteredSurahs = Array(Set(surahNumbers)).sorted()
                }
            }
        }
    }
}