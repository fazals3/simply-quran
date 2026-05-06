import SwiftUI

struct ReciterSelectionCard: View {
    let reciter: Reciter
    let isSelected: Bool
    let onTap: () -> Void
    
    @Environment(\.colorScheme) private var colorScheme
    
    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    private var imageSize: CGFloat {
        isIPad ? 85 : 70
    }
    
    private var cardWidth: CGFloat {
        isIPad ? 140 : 110
    }
    
    private var cardHeight: CGFloat {
        isIPad ? 140 : 115
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: isIPad ? 10 : 8) {
                // Reciter image
                Image(reciter.imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: imageSize, height: imageSize)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(
                                isSelected ? Color.accentColor : Color.clear,
                                lineWidth: isSelected ? 3 : 0
                            )
                    )
                    .shadow(
                        color: isSelected ? Color.accentColor.opacity(0.3) : Color.black.opacity(0.1),
                        radius: isSelected ? 6 : 3,
                        x: 0,
                        y: isSelected ? 2 : 1
                    )
                
                // Reciter name
                Text(reciter.name)
                    .font(.system(size: isIPad ? 14 : 12, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : .primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: cardWidth - 16, alignment: .center)
            }
            .frame(width: cardWidth, height: cardHeight)
            .padding(.vertical, isIPad ? 12 : 10)
            .padding(.horizontal, isIPad ? 8 : 6)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        isSelected ? 
                        Color.accentColor.opacity(colorScheme == .dark ? 0.15 : 0.1) : 
                        Color.clear
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        isSelected ? Color.accentColor.opacity(0.3) : Color.clear,
                        lineWidth: 1
                    )
            )
            .scaleEffect(isSelected ? 1.02 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: isSelected)
        }
        .buttonStyle(PlainButtonStyle())
        .padding(.all, isIPad ? 8 : 6)
    }
}

#Preview {
    HStack {
        ReciterSelectionCard(
            reciter: Reciter(
                id: "shaykh_ismael",
                name: "Shaykh Ismael Essa",
                description: "Simply Qur'an",
                timestampType: .perAyah,
                isActive: true
            ),
            isSelected: true,
            onTap: {}
        )
        
        ReciterSelectionCard(
            reciter: Reciter(
                id: "yasser_dossary",
                name: "Yasser Ad-Dussary",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            ),
            isSelected: false,
            onTap: {}
        )
    }
    .padding()
}