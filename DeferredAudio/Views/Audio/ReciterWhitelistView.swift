import SwiftUI

struct ReciterWhitelistView: View {
    @StateObject private var reciterManager = ReciterManager.shared
    @StateObject private var appSettings = AppSettings.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        List {
            Section {
                Toggle("Use All Reciters", isOn: Binding(
                    get: { appSettings.randomReciterWhitelist.isEmpty },
                    set: { useAll in
                        if useAll {
                            appSettings.randomReciterWhitelist.removeAll()
                        } else {
                            // Select all reciters initially
                            appSettings.randomReciterWhitelist = Set(reciterManager.availableReciters.map { $0.id })
                        }
                    }
                ))
                .tint(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
            }
            
            if !appSettings.randomReciterWhitelist.isEmpty {
                Section("Selected Reciters") {
                    ForEach(reciterManager.availableReciters, id: \.id) { reciter in
                        HStack {
                            Image(reciter.imageName)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 40, height: 40)
                                .clipShape(Circle())
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(reciter.name)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                
                                Text(reciter.description)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            
                            Spacer()
                            
                            if appSettings.randomReciterWhitelist.contains(reciter.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if appSettings.randomReciterWhitelist.contains(reciter.id) {
                                appSettings.randomReciterWhitelist.remove(reciter.id)
                            } else {
                                appSettings.randomReciterWhitelist.insert(reciter.id)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Select Reciters")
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
        ReciterWhitelistView()
    }
}