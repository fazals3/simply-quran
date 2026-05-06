import SwiftUI

struct JuzNumberOverlay: View {
    let page: Int
    let alignRight: Bool
    @Binding var sharedOpacity: Double
    @State private var temporaryShow = false
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        VStack {
            HStack {
                if alignRight {
                    Spacer()
                    juzNumberView()
                } else {
                    juzNumberView()
                    Spacer()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 35) // Add top padding to avoid status bar/notch
            
            Spacer()
        }
        .allowsHitTesting(false) // Don't interfere with page interactions
        .onChange(of: page) { _, _ in
            // Show briefly when page changes
            temporaryShow = true
            withAnimation(.easeIn(duration: 0.2)) {
                // Animation will use finalOpacity which returns 1.0 when temporaryShow is true
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(.easeOut(duration: 0.8)) {
                    temporaryShow = false
                    // Animation will use finalOpacity which returns sharedOpacity when temporaryShow is false
                }
            }
        }
    }
    
    private func juzNumberView() -> some View {
        Text("Juz \(juzNumber(forPage: page))")
            .font(.system(size: 16, weight: .medium, design: .rounded))
            .foregroundColor(textColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
            .background(
                colorScheme == .dark ? 
                Color.black.opacity(temporaryShow ? 0.8 : 0.7) : 
                Color.clear, 
                in: Capsule()
            )
            .opacity(finalOpacity)
            .shadow(
                color: shadowColor,
                radius: temporaryShow ? 4 : 2,
                x: 0,
                y: temporaryShow ? 2 : 1
            )
            .scaleEffect(temporaryShow ? 1.05 : 1.0)
    }
    
    private var finalOpacity: Double {
        temporaryShow ? 1.0 : sharedOpacity
    }
    
    private var textColor: Color {
        switch colorScheme {
        case .dark:
            return .white.opacity(temporaryShow ? 1.0 : 0.9)
        default:
            return .black.opacity(temporaryShow ? 0.85 : 0.6)
        }
    }
    
    private var shadowColor: Color {
        colorScheme == .dark ? 
        Color.white.opacity(temporaryShow ? 0.2 : 0.1) :
        Color.black.opacity(temporaryShow ? 0.2 : 0.1)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        JuzNumberOverlay(page: 42, alignRight: true, sharedOpacity: .constant(1.0))
    }
}
