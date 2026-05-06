import SwiftUI

struct PageNumberOverlay: View {
    let pageNumber: Int
    let isLandscape: Bool
    @State private var opacity: Double = 0.0
    @State private var showTemporarily = false
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        VStack {
            Spacer()
            
            HStack {
                if isLandscape {
                    // Show both page numbers for landscape mode
                    Spacer()
                    
                    pageNumberView(pageNumber)
                    
                    Spacer()
                    
                    if pageNumber < 604 {
                        pageNumberView(pageNumber + 1)
                    }
                    
                    Spacer()
                } else {
                    // Center single page number
                    Spacer()
                    pageNumberView(pageNumber)
                    Spacer()
                }
            }
        }
        .allowsHitTesting(false) // Don't interfere with page interactions
        .onAppear {
            // Fade in when page appears
            withAnimation(.easeIn(duration: 0.3)) {
                opacity = 1.0
            }
            
            // Auto-fade to subtle after 2 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation(.easeOut(duration: 1.0)) {
                    opacity = 0.15
                }
            }
        }
        .onChange(of: pageNumber) { _, _ in
            // Show briefly when page changes
            showTemporarily = true
            withAnimation(.easeIn(duration: 0.2)) {
                opacity = 1.0
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(.easeOut(duration: 0.8)) {
                    opacity = 0.15
                    showTemporarily = false
                }
            }
        }
    }
    
    private func pageNumberView(_ number: Int) -> some View {
        Text("\(number)")
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundColor(textColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: Capsule())
            .background(
                colorScheme == .dark ? 
                Color.black.opacity(0.7) : 
                Color.clear, 
                in: Capsule()
            )
            .opacity(opacity)
            .shadow(
                color: colorScheme == .dark ? Color.white.opacity(0.15) : Color.black.opacity(0.1),
                radius: colorScheme == .dark ? 3 : 2,
                x: 0,
                y: 1
            )
    }
    
    private var textColor: Color {
        switch colorScheme {
        case .dark:
            return .white.opacity(1.0)
        default:
            return .black.opacity(0.7)
        }
    }
    
}

// Page position for landscape mode alignment
enum PagePosition: Equatable {
    case left, right, center
}

// Enhanced Page Number Overlay with tap-to-show functionality
struct InteractivePageNumberOverlay: View {
    let pageNumber: Int
    let isLandscape: Bool
    let pagePosition: PagePosition?
    @Binding var sharedOpacity: Double
    @State private var temporaryShow = false
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var appSettings = AppSettings.shared
    
    var body: some View {
        ZStack {
            // Invisible tap area at bottom
            VStack {
                Spacer()
                Rectangle()
                    .fill(Color.clear)
                    .frame(height: 60)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        showTemporarily()
                    }
                    .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: temporaryShow)
            }
            
            // Page numbers - positioned based on pagePosition
            VStack {
                Spacer()
                
                HStack {
                    if pagePosition == .right {
                        Spacer()
                        pageNumberView(pageNumber)
                        Spacer()
                        Spacer() // Extra spacing to push toward right
                    } else if pagePosition == .left {
                        Spacer() // Extra spacing to push toward left
                        Spacer()
                        pageNumberView(pageNumber)
                        Spacer()
                    } else {
                        // Center position (default for portrait and single page)
                        Spacer()
                        pageNumberView(pageNumber)
                        Spacer()
                    }
                }
                .padding(.bottom, 45)
            }
        }
        .onChange(of: pageNumber) { _, _ in
        }
    }
    
    private func showTemporarily() {
        withAnimation(.easeIn(duration: 0.2)) {
            temporaryShow = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            withAnimation(.easeOut(duration: 1.0)) {
                temporaryShow = false
            }
        }
    }
    
    private func pageNumberView(_ number: Int) -> some View {
        Text("\(number)")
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
        InteractivePageNumberOverlay(pageNumber: 42, isLandscape: false, pagePosition: .center, sharedOpacity: .constant(1.0))
    }
}
