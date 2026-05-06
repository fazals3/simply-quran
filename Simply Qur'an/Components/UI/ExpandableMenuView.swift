import SwiftUI

struct ExpandableMenuView: View {
    @State private var isExpanded = false
    let currentPage: Int
    let onSearchTapped: () -> Void
    let onSettingsTapped: () -> Void
    let onAudioTapped: () -> Void
    let onMenuInteraction: () -> Void
    let onMenuClosed: (() -> Void)? 
    let menuOpacity: Double
    @StateObject private var appSettings = AppSettings.shared
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var glassEffectNamespace

    init(currentPage: Int, onSearchTapped: @escaping () -> Void, onSettingsTapped: @escaping () -> Void, onAudioTapped: @escaping () -> Void, onMenuInteraction: @escaping () -> Void, onMenuClosed: (() -> Void)? = nil, menuOpacity: Double) {
        self.currentPage = currentPage
        self.onSearchTapped = onSearchTapped
        self.onSettingsTapped = onSettingsTapped
        self.onAudioTapped = onAudioTapped
        self.onMenuInteraction = onMenuInteraction
        self.onMenuClosed = onMenuClosed
        self.menuOpacity = menuOpacity
    }

    private var backgroundLuminance: Double {
        let backgroundColor = appSettings.pageBackground.backgroundColor(for: colorScheme)
        return backgroundColor.luminance
    }

    private var isDarkBackground: Bool {
        // For cream/gray backgrounds, use the same logic as white/black (based on color scheme)
        if appSettings.pageBackground == .creamGray {
            return colorScheme == .dark
        }
        // For other backgrounds, use luminance-based detection
        return backgroundLuminance < 0.5
    }

    private var dynamicForegroundColor: Color {
        isDarkBackground ? .white : .black
    }

    private var dynamicButtonBackground: Color {
        if isDarkBackground {
            return Color.black.opacity(0.8)
        } else {
            return Color.white.opacity(0.8)
        }
    }

    private var dynamicShadowColor: Color {
        if isDarkBackground {
            return Color.white.opacity(0.15)
        } else {
            return Color.black.opacity(0.2)
        }
    }

    private var dynamicStrokeColor: Color {
        if isDarkBackground {
            return Color.white.opacity(0.2)
        } else {
            return Color.black.opacity(0.1)
        }
    }

    @available(iOS 26.0, *)
    private var liquidGlassEffect: Glass {
        if isDarkBackground {
            return .regular.tint(.clear).interactive(true)
        } else {
            return .regular.tint(.clear).interactive(true)
        }
    }

    @available(iOS 26.0, *)
    private var liquidGlassIconColor: Color {
        if isDarkBackground {
            return Color.white.opacity(0.95)
        } else {
            return Color.black.opacity(0.85)
        }
    }

    private var elegantButtonGradient: LinearGradient {
        if isDarkBackground {
            return LinearGradient(
                colors: [Color.white.opacity(0.15), Color.white.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [Color.black.opacity(0.08), Color.black.opacity(0.02)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var elegantMainButtonGradient: LinearGradient {
        if isDarkBackground {
            return LinearGradient(
                colors: [Color.white.opacity(0.2), Color.white.opacity(0.1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [Color.black.opacity(0.12), Color.black.opacity(0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var elegantIconColor: Color {
        if isDarkBackground {
            return Color.white.opacity(0.9)
        } else {
            return Color.black.opacity(0.8)
        }
    }

    private var elegantShadow: (color: Color, radius: CGFloat) {
        if isDarkBackground {
            return (Color.white.opacity(0.1), 6)
        } else {
            return (Color.black.opacity(0.15), 8)
        }
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            liquidGlassBody
        } else {
            elegantBody
        }
    }

    @available(iOS 26.0, *)
    private var liquidGlassBody: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                // Expanded menu items
                if isExpanded {
                    VStack(spacing: 8) {
                        liquidGlassSettingsButton
                        liquidGlassAudioButton
                        liquidGlassSearchButton
                    }
                    .transition(.asymmetric(
                        insertion: .scale.combined(with: .opacity),
                        removal: .scale.combined(with: .opacity)
                    ))
                }
                
                // Main menu button - use glass when expanded, elegant when collapsed
                if isExpanded {
                    liquidGlassMainMenuButton
                        .transition(.asymmetric(
                            insertion: .scale.combined(with: .opacity),
                            removal: .scale.combined(with: .opacity)
                        ))
                } else {
                    mainMenuButton
                        .transition(.asymmetric(
                            insertion: .scale.combined(with: .opacity),
                            removal: .scale.combined(with: .opacity)
                        ))
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isExpanded)
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: isExpanded)
        .onChange(of: currentPage) { _, _ in
            if isExpanded {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    isExpanded = false
                }
            }
        }
        .onChange(of: isExpanded) { _, newValue in
            if !newValue {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    onMenuClosed?()
                }
            }
        }
    }

    @available(iOS 26.0, *)
    private var liquidGlassSettingsButton: some View {
        Button(action: {
            onMenuInteraction()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.1)) {
                isExpanded = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                onSettingsTapped()
            }
        }) {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(liquidGlassIconColor)
                .frame(width: 50, height: 50)
        }
        .glassEffect(liquidGlassEffect, in: Circle())
        .glassEffectID("settings", in: glassEffectNamespace)
        .scaleEffect(isExpanded ? 1.0 : 0.1)
        .opacity(isExpanded ? 1.0 : 0.0)
        .animation(
            .spring(response: 0.5, dampingFraction: 0.8)
            .delay(0.1),
            value: isExpanded
        )
    }

    @available(iOS 26.0, *)
    private var liquidGlassAudioButton: some View {
        Button(action: {
            onMenuInteraction()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.1)) {
                isExpanded = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                onAudioTapped()
            }
        }) {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(liquidGlassIconColor)
                .frame(width: 50, height: 50)
        }
        .glassEffect(liquidGlassEffect, in: Circle())
        .glassEffectID("audio", in: glassEffectNamespace)
        .scaleEffect(isExpanded ? 1.0 : 0.1)
        .opacity(isExpanded ? 1.0 : 0.0)
        .animation(
            .spring(response: 0.5, dampingFraction: 0.8)
            .delay(0.0625),
            value: isExpanded
        )
    }

    @available(iOS 26.0, *)
    private var liquidGlassSearchButton: some View {
        Button(action: {
            onMenuInteraction()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.1)) {
                isExpanded = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                onSearchTapped()
            }
        }) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(liquidGlassIconColor)
                .frame(width: 50, height: 50)
        }
        .glassEffect(liquidGlassEffect, in: Circle())
        .glassEffectID("search", in: glassEffectNamespace)
        .scaleEffect(isExpanded ? 1.0 : 0.1)
        .opacity(isExpanded ? 1.0 : 0.0)
        .animation(
            .spring(response: 0.5, dampingFraction: 0.8)
            .delay(0.05),
            value: isExpanded
        )
    }

    @available(iOS 26.0, *)
    private var liquidGlassMainMenuButton: some View {
        Button(action: {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
            
            onMenuInteraction()
            if !isExpanded {
                onMenuClosed?()
            }
        }) {
            ZStack {
                VStack(spacing: 4) {
                    Rectangle()
                        .frame(width: 20, height: 2)
                        .rotationEffect(.degrees(isExpanded ? 45 : 0))
                        .offset(y: isExpanded ? 3 : 0)
                    
                    Rectangle()
                        .frame(width: 20, height: 2)
                        .opacity(isExpanded ? 0 : 1)
                        .scaleEffect(isExpanded ? 0.1 : 1)
                    
                    Rectangle()
                        .frame(width: 20, height: 2)
                        .rotationEffect(.degrees(isExpanded ? -45 : 0))
                        .offset(y: isExpanded ? -3 : 0)
                }
                .foregroundColor(liquidGlassIconColor)
            }
            .frame(width: 56, height: 56)
        }
        .glassEffect(liquidGlassEffect, in: Circle())
        .glassEffectID("mainMenuExpanded", in: glassEffectNamespace)
        .scaleEffect(isExpanded ? 1.1 : 1.0)
        .contentShape(Circle())
        .allowsHitTesting(true)
    }

    private var elegantBody: some View {
        VStack(spacing: 12) {
            if isExpanded {
                VStack(spacing: 8) {
                    settingsButton
                    audioButton
                    searchButton
                }
                .transition(.asymmetric(
                    insertion: .scale.combined(with: .opacity),
                    removal: .scale.combined(with: .opacity)
                ))
            }
            
            mainMenuButton
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isExpanded)
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: isExpanded)
        .onChange(of: currentPage) { _, _ in
            if isExpanded {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    isExpanded = false
                }
            }
        }
        .onChange(of: isExpanded) { _, newValue in
            if !newValue {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    onMenuClosed?()
                }
            }
        }
    }

    private var settingsButton: some View {
        Button(action: {
            onMenuInteraction() 
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.1)) {
                isExpanded = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                onSettingsTapped()
            }
        }) {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(elegantIconColor)
                .frame(width: 50, height: 50)
                .background(.ultraThinMaterial, in: Circle())
                .background(elegantButtonGradient, in: Circle())
                .overlay(Circle().stroke(.linearGradient(
                    colors: [dynamicStrokeColor, dynamicStrokeColor.opacity(0.3)], 
                    startPoint: .topLeading, 
                    endPoint: .bottomTrailing
                ), lineWidth: 0.5))
                .shadow(color: elegantShadow.color, radius: elegantShadow.radius, x: 0, y: 3)
        }
        .scaleEffect(isExpanded ? 1.0 : 0.1)
        .opacity(isExpanded ? 1.0 : 0.0)
        .animation(
            .spring(response: 0.5, dampingFraction: 0.8)
            .delay(0.1),
            value: isExpanded
        )
    }

    private var audioButton: some View {
        Button(action: {
            onMenuInteraction() 
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.1)) {
                isExpanded = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                onAudioTapped()
            }
        }) {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(elegantIconColor)
                .frame(width: 50, height: 50)
                .background(.ultraThinMaterial, in: Circle())
                .background(elegantButtonGradient, in: Circle())
                .overlay(Circle().stroke(.linearGradient(
                    colors: [dynamicStrokeColor, dynamicStrokeColor.opacity(0.3)], 
                    startPoint: .topLeading, 
                    endPoint: .bottomTrailing
                ), lineWidth: 0.5))
                .shadow(color: elegantShadow.color, radius: elegantShadow.radius, x: 0, y: 3)
        }
        .scaleEffect(isExpanded ? 1.0 : 0.1)
        .opacity(isExpanded ? 1.0 : 0.0)
        .animation(
            .spring(response: 0.5, dampingFraction: 0.8)
            .delay(0.0625),
            value: isExpanded
        )
    }

    private var searchButton: some View {
        Button(action: {
            onMenuInteraction() 
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.1)) {
                isExpanded = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                onSearchTapped()
            }
        }) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(elegantIconColor)
                .frame(width: 50, height: 50)
                .background(.ultraThinMaterial, in: Circle())
                .background(elegantButtonGradient, in: Circle())
                .overlay(Circle().stroke(.linearGradient(
                    colors: [dynamicStrokeColor, dynamicStrokeColor.opacity(0.3)], 
                    startPoint: .topLeading, 
                    endPoint: .bottomTrailing
                ), lineWidth: 0.5))
                .shadow(color: elegantShadow.color, radius: elegantShadow.radius, x: 0, y: 3)
        }
        .scaleEffect(isExpanded ? 1.0 : 0.1)
        .opacity(isExpanded ? 1.0 : 0.0)
        .animation(
            .spring(response: 0.5, dampingFraction: 0.8)
            .delay(0.05),
            value: isExpanded
        )
    }

    private var mainMenuButton: some View {
        Button(action: {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
            
            onMenuInteraction()
            if !isExpanded {
                onMenuClosed?()
            }
        }) {
            ZStack {
                VStack(spacing: 4) {
                    Rectangle()
                        .frame(width: 20, height: 2)
                        .rotationEffect(.degrees(isExpanded ? 45 : 0))
                        .offset(y: isExpanded ? 3 : 0)
                    
                    Rectangle()
                        .frame(width: 20, height: 2)
                        .opacity(isExpanded ? 0 : 1)
                        .scaleEffect(isExpanded ? 0.1 : 1)
                    
                    Rectangle()
                        .frame(width: 20, height: 2)
                        .rotationEffect(.degrees(isExpanded ? -45 : 0))
                        .offset(y: isExpanded ? -3 : 0)
                }
                .foregroundColor(elegantIconColor)
            }
            .frame(width: 56, height: 56)
            .background(.ultraThinMaterial, in: Circle())
            .background(elegantMainButtonGradient, in: Circle())
            .overlay(Circle().stroke(.linearGradient(
                colors: [dynamicStrokeColor, dynamicStrokeColor.opacity(0.3)], 
                startPoint: .topLeading, 
                endPoint: .bottomTrailing
            ), lineWidth: 0.5))
            .shadow(color: elegantShadow.color, radius: elegantShadow.radius + 2, x: 0, y: 4)
            .scaleEffect(isExpanded ? 1.1 : 1.0)
            .opacity(isExpanded ? 1.0 : menuOpacity)
        }
        .contentShape(Circle())
        .allowsHitTesting(true)
    }
}