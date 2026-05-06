import SwiftUI

struct SurahWhitelistView: View {
    @StateObject private var appSettings = AppSettings.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    
    private var filteredSurahs: [(number: Int, name: String)] {
        let surahs = (1...114).map { ($0, SurahNames.englishNames[$0] ?? "Surah \($0)") }
        
        if searchText.isEmpty {
            return surahs
        }
        
        return surahs.filter { surah in
            surah.1.localizedCaseInsensitiveContains(searchText) ||
            String(surah.0).contains(searchText)
        }
    }
    
    var body: some View {
        List {
            Section {
                Toggle("Use All Surahs", isOn: Binding(
                    get: { appSettings.randomSurahWhitelist.isEmpty },
                    set: { useAll in
                        if useAll {
                            appSettings.randomSurahWhitelist.removeAll()
                        } else {
                            // Select all surahs initially
                            appSettings.randomSurahWhitelist = Set(1...114)
                        }
                    }
                ))
                .tint(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
            }
            
            if !appSettings.randomSurahWhitelist.isEmpty {
                Section("Selected Surahs") {
                    ForEach(filteredSurahs, id: \.number) { surah in
                        HStack {
                            Text("\(surah.number)")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(.secondary)
                                .frame(minWidth: 30, alignment: .trailing)
                            
                            Text(surah.name)
                                .font(.subheadline)
                            
                            Spacer()
                            
                            if appSettings.randomSurahWhitelist.contains(surah.number) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if appSettings.randomSurahWhitelist.contains(surah.number) {
                                appSettings.randomSurahWhitelist.remove(surah.number)
                            } else {
                                appSettings.randomSurahWhitelist.insert(surah.number)
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Search surahs")
        .navigationTitle("Select Surahs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Done") {
                    dismiss()
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        SurahWhitelistView()
    }
}