import SwiftUI

struct AyahSelectionView: View {
    let selectedSurah: Int
    @Binding var selectedAyah: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    // Cache for loaded Quran data
    @State private var quranData: [Int: [String]] = [:]
    @State private var isLoadingQuranData = false
    
    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                // Ayah Picker
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(1...getAyahCount(for: selectedSurah), id: \.self) { ayahNumber in
                                ayahRow(ayahNumber: ayahNumber)
                                    .id(ayahNumber)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    .onAppear {
                        // Auto-scroll to currently selected ayah with a small delay for LazyVStack
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            withAnimation(.easeInOut(duration: 0.5)) {
                                proxy.scrollTo(selectedAyah, anchor: .center)
                            }
                        }
                    }
                }
            }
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
            .navigationTitle(getSurahName(selectedSurah))
            .navigationBarTitleDisplayMode(.large)
        }
        .onAppear {
            loadQuranData()
        }
    }
    
    private func ayahRow(ayahNumber: Int) -> some View {
        Button(action: {
            selectedAyah = ayahNumber
            dismiss()
        }) {
            HStack(spacing: 16) {
                // Ayah Number / Checkmark
                Group {
                    if selectedAyah == ayahNumber {
                        Image(systemName: "checkmark")
                            .font(.system(size: isIPad ? 16 : 14, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(ayahNumber)")
                            .font(.system(size: isIPad ? 16 : 14, weight: .bold))
                            .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                    }
                }
                .frame(width: isIPad ? 36 : 32, height: isIPad ? 36 : 32)
                .background(
                    Circle()
                        .fill(
                            selectedAyah == ayahNumber ?
                                LinearGradient(
                                    colors: [colorScheme == .dark ? Color.blue : Color(hex: "#33065c"), (colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8))],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ) :
                                LinearGradient(
                                    colors: [(colorScheme == .dark ? Color.blue.opacity(0.2) : Color(hex: "#33065c").opacity(0.1)), (colorScheme == .dark ? Color.blue.opacity(0.1) : Color(hex: "#33065c").opacity(0.05))],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                        )
                )
                
                // Ayah Info
                VStack(alignment: .trailing, spacing: 4) {
                    Group {
                        if isLoadingQuranData {
                            Text("Loading ayah text...")
                                .font(.system(size: isIPad ? 16 : 14, weight: .semibold))
                                .foregroundStyle(.primary)
                        } else {
                            Text(getAyahText(for: selectedSurah, ayah: ayahNumber))
                                .font(.system(size: isIPad ? 16 : 14, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                
                Spacer()
            }
            .padding(.horizontal, 16)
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
    
    private func getAyahText(for surahNumber: Int, ayah: Int) -> String {
        // Return cached data if available
        if let verses = quranData[surahNumber], ayah > 0 && ayah <= verses.count {
            return verses[ayah - 1]
        }
        
        return "Start playback from this ayah"
    }
    
    private func loadQuranData() {
        guard !isLoadingQuranData && quranData[selectedSurah] == nil else { return }
        
        isLoadingQuranData = true
        
        DispatchQueue.global(qos: .userInitiated).async {
            guard let path = Bundle.main.path(forResource: "quran", ofType: "json"),
                  let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
                  let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [[String: Any]] else {
                DispatchQueue.main.async {
                    self.isLoadingQuranData = false
                }
                return
            }
            
            // Extract verses for the selected surah
            if selectedSurah > 0 && selectedSurah <= json.count,
               let surahData = json[selectedSurah - 1]["verses"] as? [[String: Any]] {
                
                let verses = surahData.compactMap { verse in
                    verse["text"] as? String
                }
                
                DispatchQueue.main.async {
                    self.quranData[self.selectedSurah] = verses
                    self.isLoadingQuranData = false
                }
            } else {
                DispatchQueue.main.async {
                    self.isLoadingQuranData = false
                }
            }
        }
    }
}