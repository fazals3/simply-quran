import SwiftUI

struct AudioPlayerView: View {
    @StateObject private var audioPlayer = QuranAudioPlayer.shared
    @StateObject private var memoryManager = AudioMemoryManager.shared
    @StateObject private var appSettings = AppSettings.shared
    @StateObject private var audioPageNavigationManager = AudioPageNavigationManager.shared
    @StateObject private var reciterManager = ReciterManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedSurah = 1
    @State private var selectedAyah = 1
    @State private var recitationMode: RecitationMode = .continuous
    @State private var showingSurahSelection = false
    @State private var showingAyahSelection = false
    @State private var hasInitialized = false
    @State private var dragOffset: CGSize = .zero
    @State private var sliderValue: Double = 0
    
    enum RecitationMode: String, CaseIterable {
        case continuous = "Continuous"
        
        var displayName: String {
            rawValue
        }
    }
    
    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    private var isLandscape: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .compact
    }
    
    private var shouldUseTwoColumnLayout: Bool {
        isIPad && isLandscape
    }
    
    // MARK: - Adaptive Sizing Properties
    
    private var deviceScale: CGFloat {
        if isIPad {
            return isLandscape ? 0.75 : 0.85
        } else {
            return 1.0
        }
    }
    
    private var adaptiveSpacing: CGFloat {
        if isIPad {
            return isLandscape ? 36 : 28
        } else {
            return 24
        }
    }
    
    private var adaptivePadding: CGFloat {
        if isIPad {
            return isLandscape ? 64 : 48
        } else {
            return 24
        }
    }
    
    private var adaptiveTitleSize: CGFloat {
        let baseSize: CGFloat = isIPad ? 32 : 28
        return baseSize * deviceScale
    }
    
    private var adaptiveHeadlineSize: CGFloat {
        let baseSize: CGFloat = isIPad ? 20 : 18
        return baseSize * deviceScale
    }
    
    private var adaptiveBodySize: CGFloat {
        let baseSize: CGFloat = isIPad ? 16 : 14
        return baseSize * deviceScale
    }
    
    private var adaptiveCaptionSize: CGFloat {
        let baseSize: CGFloat = isIPad ? 13 : 12
        return baseSize * deviceScale
    }
    
    private var adaptiveControlSpacing: CGFloat {
        if isIPad {
            return isLandscape ? 50 : 55
        } else {
            return 45
        }
    }
    
    private var adaptiveControlSize: CGFloat {
        let baseSize: CGFloat = 58
        return baseSize * deviceScale
    }
    
    private var adaptivePlayButtonSize: CGFloat {
        let baseSize: CGFloat = 82
        return baseSize * deviceScale
    }
    
    private var adaptiveIconSize: CGFloat {
        let baseSize: CGFloat = 22
        return baseSize * deviceScale
    }
    
    private var adaptivePlayIconSize: CGFloat {
        let baseSize: CGFloat = 32
        return baseSize * deviceScale
    }
    
    private var adaptiveProgressScale: CGFloat {
        return deviceScale
    }
    
    private var cornerRadiusScale: CGFloat {
        isIPad ? 28 : 20
    }
    
    private var cardCornerRadius: CGFloat {
        isIPad ? 20 : 16
    }
    
    private var buttonCornerRadius: CGFloat {
        isIPad ? 16 : 12
    }
    
    private var shadowScale: CGFloat {
        isIPad ? 0.8 : 1.0
    }
    
    private var canSkipToPrevious: Bool {
        audioPlayer.hasPrevious
    }
    
    private var canSkipToNext: Bool {
        audioPlayer.hasNext
    }
    
    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ZStack {
                    RadialGradient(
                        gradient: Gradient(colors: [
                            (colorScheme == .dark ? Color.blue.opacity(0.15) : Color(hex: "#33065c").opacity(0.15)),
                            Color.clear
                        ]),
                        center: .top,
                        startRadius: 0,
                        endRadius: geometry.size.width
                    )
                    .ignoresSafeArea()
                    
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .opacity(0.3)
                        .ignoresSafeArea()
                    
                    if shouldUseTwoColumnLayout {
                        modernTwoColumnLayout(geometry: geometry)
                    } else {
                        modernSingleColumnLayout(geometry: geometry)
                    }
                }
                .ignoresSafeArea()
            }
            .frame(maxWidth: isIPad ? 700 : .infinity, maxHeight: .infinity)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    NavigationLink(destination: AudioSettingsView()) {
                        Image(systemName: "gearshape.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(colorScheme == .dark ? Color.blue : .secondary)
                            .font(.system(size: adaptiveBodySize, weight: .medium))
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        if appSettings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone {
                            let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                            impactFeedback.impactOccurred()
                        }
                        dismiss()
                    }) {
                        Image(systemName: "checkmark")
                            .font(.system(size: adaptiveBodySize, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
        .onAppear {
            if !hasInitialized {
                selectedSurah = audioPlayer.currentSurah
                selectedAyah = audioPlayer.currentAyah
                hasInitialized = true
                if memoryManager.hasMemoryState && !audioPlayer.isPlaying && audioPlayer.currentItem == nil {
                    if audioPlayer.resumeFromMemory() {
                        if let memoryState = memoryManager.loadMemoryState() {
                            selectedSurah = memoryState.surahNumber
                            selectedAyah = memoryState.ayahNumber
                        }
                    } else {
                        audioPlayer.clearMemory()
                    }
                }
            }
        }
        .onChange(of: audioPlayer.currentSurah) { _, newSurah in
            if audioPlayer.isPlaying {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                    selectedSurah = newSurah
                    selectedAyah = 1
                }
            }
        }
    }
    
    private func modernSingleColumnLayout(geometry: GeometryProxy) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: adaptiveSpacing) {
                Spacer(minLength: 10)
                
                modernAlbumArtwork(geometry: geometry)
                
                modernTrackInfo
                
                modernProgressSection
                
                modernControlsSection
                
                modernSurahPicker
                
//                if appSettings.playbackMode == .range {
//                    rangeControls
//                }
                
                Spacer(minLength: 30)
            }
            .padding(.horizontal, adaptivePadding)
            .padding(.top, isIPad ? 20 : 10)
        }
    }
    
    private func modernTwoColumnLayout(geometry: GeometryProxy) -> some View {
        ScrollView(showsIndicators: false) {
            HStack(alignment: .top, spacing: isLandscape ? 48 : 40) {
                VStack(spacing: isLandscape ? 28 : 24) {
                    modernAlbumArtwork(geometry: geometry)
                    modernTrackInfo
                }
                .frame(maxWidth: geometry.size.width * (isLandscape ? 0.42 : 0.4))
                
                VStack(spacing: isLandscape ? 36 : 32) {
                    Spacer(minLength: isLandscape ? 20 : 10)
                    modernProgressSection
                    modernControlsSection
                    modernSurahPicker
                    
//                    if appSettings.playbackMode == .range {
//                        rangeControls
//                    }
                    
                    Spacer(minLength: 10)
                }
                .frame(maxWidth: geometry.size.width * 0.5)
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 30)
        }
    }
    
    private func modernAlbumArtwork(geometry: GeometryProxy) -> some View {
        let optimalSize = calculateOptimalArtworkSize(geometry: geometry)
        return modernAlbumArtworkView(size: optimalSize)
    }
    
    private func calculateOptimalArtworkSize(geometry: GeometryProxy) -> CGFloat {
        let screenWidth = geometry.size.width
        let screenHeight = geometry.size.height
        
        if isIPad {
            if shouldUseTwoColumnLayout {
                return min(screenWidth * 0.2, screenHeight * 0.35, 220)
            } else {
                let maxSize = min(screenWidth * 0.45, screenHeight * 0.3, 280)
                return max(maxSize, 200)
            }
        } else {
            return min(screenWidth * 0.65, screenHeight * 0.35, 260)
        }
    }
    
    private func modernAlbumArtworkView(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [
                            (colorScheme == .dark ? Color.blue.opacity(0.5) : Color(hex: "#33065c").opacity(0.5)),
                            (colorScheme == .dark ? Color.blue.opacity(0.1) : Color(hex: "#4a0e7a").opacity(0.1))
                        ]),
                        center: .center,
                        startRadius: size * 0.3,
                        endRadius: size * 0.8
                    )
                )
                .frame(width: size + 40, height: size + 40)
                .blur(radius: 25)
            
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: size + 8, height: size + 8)
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
            
            Image((audioPlayer.currentReciter ?? reciterManager.currentReciter)?.imageName ?? "ShaykhIsmael<3")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size, height: size)
                .clipShape(Circle())
                .opacity(audioPlayer.isReciterChanging ? 0.3 : 1.0)
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8),
                                    colorScheme == .dark ? Color.blue.opacity(0.4) : Color(hex: "#4a0e7a").opacity(0.4)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 4
                        )
                        .id((audioPlayer.currentReciter ?? reciterManager.currentReciter)?.id ?? "shaykh_ismael")
                )
                .overlay(
                    // Loading indicator during reciter change
                    Group {
                        if audioPlayer.isReciterChanging {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .frame(width: size, height: size)
                                .overlay(
                                    ProgressView()
                                        .scaleEffect(0.8)
                                        .tint(.primary)
                                )
                        }
                    }
                )
                .scaleEffect(audioPlayer.isPlaying ? 1.08 : 1.0)
                .shadow(
                    color: (colorScheme == .dark ? Color.blue.opacity(0.3) : Color(hex: "#33065c").opacity(0.3)),
                    radius: audioPlayer.isPlaying ? 30 : 25,
                    x: 0,
                    y: audioPlayer.isPlaying ? 18 : 15
                )
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: audioPlayer.isPlaying)
        }
    }
    
    private var modernTrackInfo: some View {
        VStack(spacing: 16) {
            Text(getSurahName(audioPlayer.currentSurah))
                .font(.system(size: adaptiveTitleSize, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            
            if let currentReciter = audioPlayer.currentReciter ?? reciterManager.currentReciter {
                Text(currentReciter.name)
                    .font(.system(size: adaptiveBodySize, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                    .opacity(audioPlayer.isReciterChanging ? 0.5 : 1.0)
            }
            
            if audioPlayer.isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Loading...")
                        .font(.system(size: adaptiveBodySize, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }
        }
    }
    
    @State private var isDraggingSlider = false
    
    private var modernProgressSection: some View {
        VStack(spacing: adaptiveSpacing * 0.5) {
            VStack(spacing: adaptiveSpacing * 0.35) {
                GeometryReader { geometry in
                    let progress = audioPlayer.duration > 1 ? (isDraggingSlider ? sliderValue : audioPlayer.currentTime) / audioPlayer.duration : 0
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: isIPad ? 8 : 6)
                            .fill(Color.secondary.opacity(0.15))
                            .frame(height: isIPad ? 12 : 10)
                        
                        RoundedRectangle(cornerRadius: isIPad ? 8 : 6)
                            .fill(.secondary.opacity(0.25))
                            .frame(width: max(0, CGFloat(audioPlayer.bufferProgress) * geometry.size.width), height: isIPad ? 12 : 10)
                        
                        RoundedRectangle(cornerRadius: isIPad ? 8 : 6)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        colorScheme == .dark ? Color.blue : Color(hex: "#33065c"),
                                        colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#4a0e7a")
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(
                                width: progress * geometry.size.width,
                                height: isIPad ? 12 : 10
                            )
                            .animation(.easeInOut(duration: 0.1), value: audioPlayer.currentTime)
                        
                        Circle()
                            .fill(.white)
                            .frame(width: isIPad ? 22 : 18, height: isIPad ? 22 : 18)
                            .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: 2)
                            .overlay(
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            gradient: Gradient(colors: [
                                                (colorScheme == .dark ? Color.blue.opacity(0.5) : Color(hex: "#33065c").opacity(0.5)),
                                                (colorScheme == .dark ? Color.blue.opacity(0.1) : Color(hex: "#4a0e7a").opacity(0.1))
                                            ]),
                                            center: .center,
                                            startRadius: (isIPad ? 22 : 18) * 0.3,
                                            endRadius: (isIPad ? 22 : 18) * 0.8
                                        )
                                    )
                                    .frame(width: isIPad ? 10 : 8, height: isIPad ? 10 : 8)
                            )
                            .offset(x: progress * geometry.size.width - (isIPad ? 11 : 9))
                            .animation(.easeInOut(duration: 0.1), value: audioPlayer.currentTime)
                    }
                    .frame(height: isIPad ? 12 : 10)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if !isDraggingSlider {
                                    if appSettings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone {
                                        let impact = UIImpactFeedbackGenerator(style: .light)
                                        impact.impactOccurred()
                                    }
                                    isDraggingSlider = true
                                }
                                let progress = max(0, min(1, value.location.x / geometry.size.width))
                                sliderValue = progress * audioPlayer.duration
                            }
                            .onEnded { _ in
                                if appSettings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone {
                                    let impact = UIImpactFeedbackGenerator(style: .medium)
                                    impact.impactOccurred()
                                }
                                audioPlayer.seek(to: sliderValue)
                                isDraggingSlider = false
                            }
                    )
                }
                .frame(height: 18)
                
                HStack {
                    Text(formatTime(isDraggingSlider ? sliderValue : audioPlayer.currentTime))
                        .font(.system(size: adaptiveBodySize, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                    
                    Spacer()
                    
                    if audioPlayer.isLoading {
                        HStack(spacing: 4) {
                            ProgressView()
                                .scaleEffect(0.7)
                            Text("Loading")
                                .font(.system(size: adaptiveCaptionSize, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text(formatTime(audioPlayer.duration))
                            .font(.system(size: adaptiveBodySize, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText())
                    }
                }
            }
        }
    }
    
    private var modernControlsSection: some View {
        HStack(spacing: adaptiveControlSpacing) {
            Button(action: {
                if appSettings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone {
                    let impact = UIImpactFeedbackGenerator(style: .light)
                    impact.impactOccurred()
                }
                audioPlayer.skipToPrevious()
            }) {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: adaptiveControlSize, height: adaptiveControlSize)
                        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
                    
                    Image(systemName: "backward.end.fill")
                        .symbolRenderingMode(.hierarchical)
                        .font(.system(size: adaptiveIconSize, weight: .semibold))
                        .foregroundStyle(canSkipToPrevious ? (colorScheme == .dark ? Color.blue : .primary) : .secondary)
                }
                .scaleEffect(canSkipToPrevious ? 1.0 : 0.9)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: canSkipToPrevious)
            }
            .disabled(!canSkipToPrevious)
            .opacity(canSkipToPrevious ? 1.0 : 0.6)
            
            Button(action: { togglePlayPause() }) {
                ZStack {
                    Circle()
                        .fill(colorScheme == .dark ? Color.blue.opacity(0.9) : Color(hex: "#33065c"))
                        .frame(width: adaptivePlayButtonSize, height: adaptivePlayButtonSize)
                        .shadow(color: (colorScheme == .dark ? Color.blue.opacity(0.3) : Color(hex: "#33065c").opacity(0.35)), radius: 16, x: 0, y: 8)
                    
                    if audioPlayer.isLoading {
                        ProgressView()
                            .scaleEffect(adaptiveProgressScale)
                            .tint(.white)
                    } else {
                        Image(systemName: audioPlayer.isPlaying ? "pause.fill" : "play.fill")
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: adaptivePlayIconSize, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: audioPlayer.isPlaying ? 0 : 2)
                    }
                }
                .scaleEffect(audioPlayer.isLoading ? 0.95 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: audioPlayer.isLoading)
            }
            .disabled(audioPlayer.isLoading)
            
            Button(action: {
                if appSettings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone {
                    let impact = UIImpactFeedbackGenerator(style: .light)
                    impact.impactOccurred()
                }
                audioPlayer.skipToNext()
            }) {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: adaptiveControlSize, height: adaptiveControlSize)
                        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
                    
                    Image(systemName: "forward.end.fill")
                        .symbolRenderingMode(.hierarchical)
                        .font(.system(size: adaptiveIconSize, weight: .semibold))
                        .foregroundStyle(canSkipToNext ? (colorScheme == .dark ? Color.blue : .primary) : .secondary)
                }
                .scaleEffect(canSkipToNext ? 1.0 : 0.9)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: canSkipToNext)
            }
            .disabled(!canSkipToNext)
            .opacity(canSkipToNext ? 1.0 : 0.6)
        }
        .padding(.vertical, adaptiveSpacing * 0.4)
    }
    
    private var modernSurahPicker: some View {
        VStack(spacing: adaptiveSpacing * 0.8) {
            VStack(spacing: adaptiveSpacing * 0.45) {
                HStack {
                    Text("Select Surah")
                        .font(.system(size: adaptiveHeadlineSize, weight: .semibold))
                        .foregroundStyle(.primary)
                    
                    Spacer()
                    
                    Button(action: { loadSelectedSurah(autoPlay: true) }) {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 12, weight: .bold))
                            Text("Play")
                                .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            LinearGradient(
                                colors: [
                                    colorScheme == .dark ? Color.blue : Color(hex: "#33065c"),
                                    colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 20)
                        )
                    }
                    .disabled(audioPlayer.isLoading)
                    .opacity(audioPlayer.isLoading ? 0.6 : 1.0)
                }
            }
            
            VStack(spacing: adaptiveSpacing * 0.3) {
                HStack {
                    Text("Surah \(selectedSurah)")
                        .font(.system(size: adaptiveBodySize, weight: .medium))
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    if let currentReciter = audioPlayer.currentReciter ?? reciterManager.currentReciter, ReciterAudioDownloadManager.shared.isDownloaded(selectedSurah, for: currentReciter) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down.circle.fill")
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 12))
                                .foregroundStyle(.green)
                            Text("Downloaded")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.green)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.green.opacity(0.1), in: Capsule())
                    }
                }
                
                NavigationLink(destination:
                                SurahAyahSelectionView(selectedSurah: $selectedSurah, selectedAyah: $selectedAyah)
                    .frame(maxWidth: isIPad ? 680 : .infinity)
                ) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(getSurahName(selectedSurah))
                                .font(.system(size: adaptiveHeadlineSize, weight: .semibold))
                                .foregroundStyle(colorScheme == .dark ? Color.blue : .primary)
                                .multilineTextAlignment(.leading)
                            
                            Text("\(getAyahCount(for: selectedSurah)) ayahs")
                                .font(.system(size: adaptiveCaptionSize, weight: .medium))
                                .foregroundStyle(colorScheme == .dark ? Color.blue.opacity(0.8) : .secondary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                
            }
            .padding(isIPad ? adaptiveSpacing * 0.6 : 16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadiusScale))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadiusScale)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color(uiColor: .quaternaryLabel).opacity(0.5),
                                Color(uiColor: .quaternaryLabel).opacity(0.2)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .scaleEffect(isIPad ? 0.95 : 1.0)
            
            VStack(spacing: adaptiveSpacing * 0.3) {
                HStack {
                    Text("Starting Ayah")
                        .font(.system(size: adaptiveBodySize, weight: .medium))
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    Text("Ayah \(selectedAyah)")
                        .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.tertiary.opacity(0.5), in: Capsule())
                }
                
                NavigationLink(destination:
                                AyahSelectionView(selectedSurah: selectedSurah, selectedAyah: $selectedAyah)
                    .frame(maxWidth: isIPad ? 680 : .infinity)
                ) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Start from Ayah \(selectedAyah)")
                                .font(.system(size: adaptiveHeadlineSize, weight: .semibold))
                                .foregroundStyle(colorScheme == .dark ? Color.blue : .primary)
                                .multilineTextAlignment(.leading)
                            
                            Text("Choose starting position")
                                .font(.system(size: adaptiveCaptionSize, weight: .medium))
                                .foregroundStyle(colorScheme == .dark ? Color.blue.opacity(0.8) : .secondary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(isIPad ? adaptiveSpacing * 0.6 : 16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadiusScale))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadiusScale)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color(uiColor: .quaternaryLabel).opacity(0.5),
                                Color(uiColor: .quaternaryLabel).opacity(0.2)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .scaleEffect(isIPad ? 0.95 : 1.0)
        }
    }
    
    private func loadSelectedSurah(initial: Bool = false, autoPlay: Bool = true) {
        if appSettings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone {
            let impact = UIImpactFeedbackGenerator(style: .medium)
            impact.impactOccurred()
        }
        
        audioPageNavigationManager.navigateToSurahPage(selectedSurah)
        
        // Track manual surah selection (not initial app load)
        if !initial && autoPlay {
            appSettings.addToRecentSurahs(surahNumber: selectedSurah, source: "manual_play")
        }
        
        switch recitationMode {
        case .continuous:
            audioPlayer.loadContinuousPlayback(startingSurah: selectedSurah, startingAyah: selectedAyah, initial: initial, autoPlay: autoPlay)
        }
    }
    
    private func togglePlayPause() {
        if appSettings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone {
            let impact = UIImpactFeedbackGenerator(style: .medium)
            impact.impactOccurred()
        }
        
        if audioPlayer.isPlaying {
            audioPlayer.pause()
        } else {
            if audioPlayer.currentItem == nil || audioPlayer.currentSurah != selectedSurah {
                loadSelectedSurah(autoPlay: false)
            } else {
                audioPlayer.play()
            }
        }
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        guard time.isFinite && !time.isNaN else { return "0:00" }
        
        let totalSeconds = Int(time)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        
        if minutes >= 60 {
            let hours = minutes / 60
            let remainingMinutes = minutes % 60
            return String(format: "%d:%02d:%02d", hours, remainingMinutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
    
    private func getSurahName(_ surahNumber: Int) -> String {
        return SurahNames.englishNames[surahNumber] ?? "Surah \(surahNumber)"
    }
    
    private func getAyahCount(for surahNumber: Int) -> Int {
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
    
}