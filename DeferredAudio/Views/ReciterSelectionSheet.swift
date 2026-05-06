import SwiftUI

struct ReciterSelectionSheet: View {
    @Binding var selectedReciter: Reciter?
    let availableReciters: [Reciter]
    let title: String
    let subtitle: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Header
                VStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: isIPad ? 24 : 20, weight: .bold))
                        .foregroundStyle(.primary)
                    
                    Text(subtitle)
                        .font(.system(size: isIPad ? 16 : 14, weight: .medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 24)
                
                // Reciter List
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(availableReciters, id: \.id) { reciter in
                                ReciterSelectionRow(
                                    reciter: reciter,
                                    isSelected: selectedReciter?.id == reciter.id,
                                    onSelect: {
                                        selectedReciter = reciter
                                        dismiss()
                                    }
                                )
                                .id(reciter.id)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                    .onAppear {
                        // Auto-scroll to currently selected reciter with a small delay for LazyVStack
                        if let selectedReciter = selectedReciter {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                withAnimation(.easeInOut(duration: 0.5)) {
                                    proxy.scrollTo(selectedReciter.id, anchor: .center)
                                }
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                }
            }
        }
    }
}

struct ReciterSelectionRow: View {
    let reciter: Reciter
    let isSelected: Bool
    let onSelect: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    
    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 16) {
                // Reciter Image
                Image(reciter.imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: isIPad ? 60 : 50, height: isIPad ? 60 : 50)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(
                                isSelected ? 
                                    (colorScheme == .dark ? Color.blue : Color(hex: "#33065c")) :
                                    Color.clear,
                                lineWidth: 3
                            )
                    )
                
                // Reciter Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(reciter.name)
                        .font(.system(size: isIPad ? 18 : 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    
                    Text(reciter.id.replacingOccurrences(of: "_", with: " ").capitalized)
                        .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                // Selection Indicator
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: isIPad ? 24 : 20))
                        .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                } else {
                    Image(systemName: "circle")
                        .font(.system(size: isIPad ? 24 : 20))
                        .foregroundStyle(.secondary.opacity(0.5))
                }
            }
            .padding(.horizontal, isIPad ? 20 : 16)
            .padding(.vertical, isIPad ? 16 : 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(.regularMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                isSelected ? 
                                    (colorScheme == .dark ? Color.blue.opacity(0.3) : Color(hex: "#33065c").opacity(0.3)) :
                                    Color.clear,
                                lineWidth: 1
                            )
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    ReciterSelectionSheet(
        selectedReciter: .constant(nil),
        availableReciters: [
            Reciter(id: "shaykh_ismael", name: "Shaykh Ismael", description: "Renowned Qari", timestampType: .perAyah, isActive: true),
            Reciter(id: "yasser_dossary", name: "Yasser Dossary", description: "Renowned Qari", timestampType: .perAyah, isActive: true),
            Reciter(id: "maher_muaiqly", name: "Maher Muaiqly", description: "Imam of Masjid Al-Haram", timestampType: .perAyah, isActive: true)
        ],
        title: "Download Manager",
        subtitle: "Select reciter to manage downloads"
    )
}