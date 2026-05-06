import SwiftUI

struct AudioDownloadSettingsView: View {
    @StateObject private var downloadManager = ReciterAudioDownloadManager.shared
    @StateObject private var reciterManager = ReciterManager.shared
    @State private var showingDeleteConfirmation = false
    @State private var showingDownloadConfirmation = false
    @State private var selectedDownloadReciter: Reciter?
    @State private var showingReciterSelection = false
    @State private var storageUsage: Int64 = 0
    @State private var cachedDownloadedCount: Int = 0
    @Environment(\.colorScheme) private var colorScheme
    
    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    private var currentDownloadReciter: Reciter {
        guard let reciter = selectedDownloadReciter ?? reciterManager.currentReciter ?? reciterManager.availableReciters.first else {
            // Fallback to a default reciter if none available
            return Reciter(id: "default", name: "Default", description: "Default Reciter", timestampType: .perAyah, isActive: true)
        }
        return reciter
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: isIPad ? 20 : 16) {
                    // Hero Section
                    heroSection
                    
                    // Storage Usage Card
                    storageUsageCard
                    
                    // Download Controls
                    downloadControlsSection
                    
                    // Individual Surah Downloads
                    individualDownloadsSection
                    
                    Spacer(minLength: 30)
                }
                .padding(.horizontal, isIPad ? 32 : 20)
                .padding(.top, 20)
            }
            .navigationTitle("Download Settings")
            .navigationBarTitleDisplayMode(.large)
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
        }
        .onAppear {
            // Initialize selectedDownloadReciter if not already set
            if selectedDownloadReciter == nil {
                selectedDownloadReciter = reciterManager.currentReciter
            }
            // Update storage usage and cached values for the current reciter
            updateStorageUsage(for: currentDownloadReciter)
            updateDownloadedCount()
            
            // Setup notification observers
            setupNotificationObservers()
        }
        .onDisappear {
            // Remove notification observers
            NotificationCenter.default.removeObserver(self)
        }
        .onChange(of: selectedDownloadReciter) { _, newReciter in
            // Clean up state when switching reciters
            if let reciter = newReciter {
                // Initialize reciter data if needed
                downloadManager.initializeReciterData(for: reciter)
                // Update storage usage and cached values for the new reciter
                updateStorageUsage(for: reciter)
                updateDownloadedCount()
            }
        }
        .onReceive(downloadManager.$downloadStatus) { _ in
            // Update cached values when download status changes
            updateDownloadedCount()
        }
        .confirmationDialog("Download All Surahs", isPresented: $showingDownloadConfirmation) {
            Button("Download All (\(114 - downloadedCount) Surahs)", role: .destructive) {
                downloadManager.downloadAllSurahs(for: currentDownloadReciter)
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will download all \(114 - downloadedCount) remaining Surahs by \(currentDownloadReciter.name). This may use significant storage and cellular data.")
        }
        .confirmationDialog(
            "Delete All Downloads",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete All", role: .destructive) {
                downloadManager.deleteAllDownloads(for: currentDownloadReciter)
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will delete all \(downloadedCount) downloaded Surahs by \(currentDownloadReciter.name). You can re-download them later.")
        }
    }
    
    private var heroSection: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                (colorScheme == .dark ? Color.blue.opacity(0.3) : Color(hex: "#33065c").opacity(0.2)),
                                (colorScheme == .dark ? Color.blue.opacity(0.15) : Color(hex: "#33065c").opacity(0.1))
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: isIPad ? 120 : 100, height: isIPad ? 120 : 100)
                    .blur(radius: 10)
                
                Image(systemName: "icloud.and.arrow.down")
                    .font(.system(size: isIPad ? 48 : 40, weight: .light))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [colorScheme == .dark ? Color.blue : Color(hex: "#33065c"), (colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8))],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color(hex: "#33065c").opacity(0.3), radius: 10, x: 0, y: 5)
            }
            
            VStack(spacing: 8) {
                Text("Offline Downloads")
                    .font(.system(size: isIPad ? 28 : 24, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [colorScheme == .dark ? Color.blue : Color(hex: "#33065c"), (colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8))],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                
                VStack(spacing: 8) {
                    Text("Currently managing downloads for:")
                        .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 4)
                    
                    Button(action: {
                        showingReciterSelection = true
                    }) {
                        HStack(spacing: 8) {
                            Image(currentDownloadReciter.imageName)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 20, height: 20)
                                .clipShape(Circle())
                            
                            Text(currentDownloadReciter.name)
                                .font(.system(size: isIPad ? 16 : 14, weight: .semibold))
                                .foregroundStyle(.primary)
                            
                            Image(systemName: "chevron.down")
                                .font(.system(size: isIPad ? 12 : 10, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                .sheet(isPresented: $showingReciterSelection) {
                    ReciterSelectionSheet(
                        selectedReciter: $selectedDownloadReciter,
                        availableReciters: reciterManager.availableReciters,
                        title: "Download Manager",
                        subtitle: "Select reciter to manage downloads"
                    )
                }
            }
        }
        .padding(.vertical, 20)
    }
    
    private var storageUsageCard: some View {
        VStack(spacing: isIPad ? 20 : 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Storage Usage")
                            .font(.system(size: isIPad ? 20 : 18, weight: .semibold))
                            .foregroundStyle(.primary)
                        
                        Image(currentDownloadReciter.imageName)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 16, height: 16)
                            .clipShape(Circle())
                    }
                    
                    if downloadManager.isReciterDownloading(currentDownloadReciter.id) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: isIPad ? 14 : 12))
                                .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                            
                            Text("Downloading \(currentDownloadReciter.name) in background...")
                                .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            
                            if accurateEstimatedTimeRemaining > 0 {
                                Text("ETA: ~\(accurateEstimatedTimeRemaining) min")
                                    .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else if downloadManager.isDownloading {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: isIPad ? 14 : 12))
                                .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                            
                            Text("Downloading other reciters in background...")
                                .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            
                            if accurateEstimatedTimeRemaining > 0 {
                                Text("ETA: ~\(accurateEstimatedTimeRemaining) min")
                                    .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Text("Space used by \(currentDownloadReciter.name)")
                            .font(.system(size: isIPad ? 14 : 12))
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text(formatBytes(storageUsage))
                        .font(.system(size: isIPad ? 18 : 16, weight: .bold, design: .rounded))
                        .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                    
                    Text("\(downloadedCount)/114 Surahs")
                        .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .onAppear {
                updateStorageUsage(for: currentDownloadReciter)
            }
            .onChange(of: currentDownloadReciter) { oldValue, newValue in
                updateStorageUsage(for: newValue)
            }
            
            if downloadedCount > 0 || downloadManager.isDownloading {
                VStack(spacing: 8) {
                    HStack {
                        Text(downloadManager.isReciterDownloading(currentDownloadReciter.id) ? 
                             "\(currentDownloadReciter.name) Progress" : 
                             (downloadManager.isDownloading ? "Overall Progress" : "\(currentDownloadReciter.name) Progress"))
                            .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        
                        Spacer()
                        
                        Text("\(Int(progressToShow * 100))%")
                            .font(.system(size: isIPad ? 14 : 12, weight: .bold))
                            .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
                            .contentTransition(.numericText())
                            .animation(.easeInOut(duration: 0.2), value: Int(progressToShow * 100))
                    }
                    
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill((colorScheme == .dark ? Color.blue.opacity(0.2) : Color(hex: "#33065c").opacity(0.1)))
                                .frame(height: 8)
                            
                            RoundedRectangle(cornerRadius: 8)
                                .fill(
                                    LinearGradient(
                                        colors: [colorScheme == .dark ? Color.blue : Color(hex: "#33065c"), (colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8))],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geometry.size.width * progressToShow, height: 8)
                                .animation(.easeInOut(duration: 0.3), value: progressToShow)
                        }
                    }
                    .frame(height: 8)
                }
            }
        }
        .padding(isIPad ? 24 : 20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: (colorScheme == .dark ? Color.blue.opacity(0.15) : Color(hex: "#33065c").opacity(0.1)), radius: 10, x: 0, y: 5)
    }
    
    private var downloadControlsSection: some View {
        VStack(spacing: isIPad ? 16 : 12) {
            if downloadManager.isReciterDownloading(currentDownloadReciter.id) {
                // Cancel Button (when downloading current reciter)
                Button(action: {
                    downloadManager.cancelDownloadsForReciter(currentDownloadReciter.id)
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: isIPad ? 18 : 16, weight: .medium))
                        
                        Text("Cancel \(currentDownloadReciter.name) Downloads")
                            .font(.system(size: isIPad ? 18 : 16, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isIPad ? 16 : 14)
                    .background(
                        LinearGradient(
                            colors: [.red, .red.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                    .shadow(color: .red.opacity(0.3), radius: 8, x: 0, y: 4)
                }
            } else if hasCurrentReciterDownloads {
                // Show cancel button for current reciter if they have downloads (even if other reciters are also downloading)
                Button(action: {
                    downloadManager.cancelDownloadsForReciter(currentDownloadReciter.id)
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: isIPad ? 18 : 16, weight: .medium))
                        
                        Text("Cancel \(currentDownloadReciter.name) Downloads")
                            .font(.system(size: isIPad ? 18 : 16, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isIPad ? 16 : 14)
                    .background(
                        LinearGradient(
                            colors: [.red, .red.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                    .shadow(color: .red.opacity(0.3), radius: 8, x: 0, y: 4)
                }
            } else {
                // Download All Button
                Button(action: {
                    if downloadedCount < 114 {
                        showingDownloadConfirmation = true
                    }
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: "icloud.and.arrow.down.fill")
                            .font(.system(size: isIPad ? 18 : 16, weight: .medium))
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(downloadedCount == 114 ? "All Downloaded" : "Download All")
                                .font(.system(size: isIPad ? 18 : 16, weight: .semibold))
                            
                            if downloadedCount < 114 {
                                Text("\(114 - downloadedCount) Surahs remaining for \(currentDownloadReciter.name)")
                                    .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                                    .opacity(0.8)
                            } else {
                                Text("All \(currentDownloadReciter.name) Surahs downloaded")
                                    .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                                    .opacity(0.8)
                            }
                        }
                        
                        Spacer()
                        
                        if downloadedCount == 114 {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: isIPad ? 20 : 18, weight: .medium))
                                .foregroundStyle(.white)
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, isIPad ? 16 : 14)
                    .padding(.horizontal, isIPad ? 20 : 16)
                    .background(
                        LinearGradient(
                            colors: downloadedCount == 114 ? 
                                [.green, .green.opacity(0.8)] : 
                                [colorScheme == .dark ? Color.blue : Color(hex: "#33065c"), (colorScheme == .dark ? Color.blue.opacity(0.8) : Color(hex: "#33065c").opacity(0.8))],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                    .shadow(color: (colorScheme == .dark ? Color.blue.opacity(0.4) : Color(hex: "#33065c").opacity(0.3)), radius: 8, x: 0, y: 4)
                }
                .disabled(downloadedCount == 114)
                
                // Delete All Button
                if downloadedCount > 0 {
                    Button(action: {
                        showingDeleteConfirmation = true
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: isIPad ? 16 : 14, weight: .medium))
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Delete All Downloads")
                                    .font(.system(size: isIPad ? 16 : 14, weight: .semibold))
                                
                                Text("Remove all \(currentDownloadReciter.name) downloads")
                                    .font(.system(size: isIPad ? 12 : 10, weight: .medium))
                                    .opacity(0.8)
                            }
                            
                            Spacer()
                        }
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, isIPad ? 14 : 12)
                        .padding(.horizontal, isIPad ? 20 : 16)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.red.opacity(0.1))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(.red.opacity(0.3), lineWidth: 1)
                                )
                        )
                    }
                }
                
                // Cancel All Downloads Button (secondary option when other reciters are downloading)
                if downloadManager.isDownloading && !downloadManager.isReciterDownloading(currentDownloadReciter.id) {
                    Button(action: {
                        downloadManager.cancelAllDownloads()
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "stop.circle")
                                .font(.system(size: isIPad ? 16 : 14, weight: .medium))
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Cancel All Downloads")
                                    .font(.system(size: isIPad ? 16 : 14, weight: .semibold))
                                
                                Text("Stop all reciter downloads")
                                    .font(.system(size: isIPad ? 12 : 10, weight: .medium))
                                    .opacity(0.8)
                            }
                            
                            Spacer()
                        }
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, isIPad ? 14 : 12)
                        .padding(.horizontal, isIPad ? 20 : 16)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.red.opacity(0.1))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(.red.opacity(0.3), lineWidth: 1)
                                )
                        )
                    }
                }
            }
        }
    }
    
    private var individualDownloadsSection: some View {
        VStack(alignment: .leading, spacing: isIPad ? 16 : 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Individual Downloads")
                        .font(.system(size: isIPad ? 20 : 18, weight: .semibold))
                        .foregroundStyle(.primary)
                    
                    Text("Download specific Surahs for offline listening")
                        .font(.system(size: isIPad ? 14 : 12))
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Text("All 114 Surahs")
                    .font(.system(size: isIPad ? 14 : 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(1...114, id: \.self) { surahNumber in
                        SurahDownloadRowView(
                            surahNumber: surahNumber,
                            downloadManager: downloadManager,
                            downloadReciter: currentDownloadReciter,
                            isIPad: isIPad,
                            colorScheme: colorScheme
                        )
                    }
                }
                .padding(.vertical, 8)
                .id(currentDownloadReciter.id) // Force refresh when reciter changes
            }
            .frame(maxHeight: isIPad ? 400 : 300)
        }
        .padding(isIPad ? 24 : 20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: (colorScheme == .dark ? Color.blue.opacity(0.15) : Color(hex: "#33065c").opacity(0.1)), radius: 10, x: 0, y: 5)
    }
    
    private var downloadedCount: Int {
        // Use cached value to reduce computation
        return cachedDownloadedCount
    }
    
    private func updateDownloadedCount() {
        guard let reciterStatus = downloadManager.downloadStatus[currentDownloadReciter.id] else {
            cachedDownloadedCount = 0
            return
        }
        
        cachedDownloadedCount = reciterStatus.values.filter { status in
            if case .downloaded = status {
                return true
            }
            return false
        }.count
    }
    
    private var currentDownloadProgress: Double {
        // Use the per-reciter progress from the download manager
        return downloadManager.getReciterProgress(currentDownloadReciter.id)
    }
    
    private var progressToShow: Double {
        // Show current reciter progress if they are downloading, otherwise show overall progress if anything is downloading
        if downloadManager.isReciterDownloading(currentDownloadReciter.id) {
            return currentDownloadProgress
        } else if downloadManager.isDownloading {
            return overallDownloadProgress
        } else {
            return currentDownloadProgress
        }
    }
    
    private var hasCurrentReciterDownloads: Bool {
        // Check if current reciter has any downloads in progress (including queued)
        guard let reciterStatus = downloadManager.downloadStatus[currentDownloadReciter.id] else { return false }
        
        return reciterStatus.values.contains { status in
            switch status {
            case .downloading, .retrying(_), .queued:
                return true
            default:
                return false
            }
        } || downloadManager.hasQueuedDownloads(currentDownloadReciter.id)
    }
    
    private var accurateEstimatedTimeRemaining: Int {
        // Show ETA based on the progress being displayed
        let progressValue = progressToShow
        
        guard progressValue > 0.01 else { return 0 }
        
        let remainingProgress = 1.0 - progressValue
        
        if downloadManager.isReciterDownloading(currentDownloadReciter.id) {
            // Calculate ETA for current reciter
            let averageTimePerPercent = 0.5 // Assume ~30 seconds per percent
            let estimatedMinutes = Int(remainingProgress * 100 * averageTimePerPercent)
            return max(1, min(estimatedMinutes, 60)) // Cap at 60 minutes
        } else if downloadManager.isDownloading {
            // Calculate ETA for overall downloads
            let averageTimePerPercent = 0.3 // Faster with multiple concurrent downloads
            let estimatedMinutes = Int(remainingProgress * 100 * averageTimePerPercent)
            return max(1, min(estimatedMinutes, 90)) // Cap at 90 minutes for multiple reciters
        } else {
            return 0
        }
    }
    
    private var overallDownloadProgress: Double {
        // Show overall progress when multiple reciters are downloading
        guard downloadManager.isDownloading else { return 0.0 }
        
        var totalDownloaded = 0
        var totalReciters = 0
        
        for reciterID in downloadManager.downloadStatus.keys {
            if let reciterStatus = downloadManager.downloadStatus[reciterID] {
                totalReciters += 1
                totalDownloaded += reciterStatus.values.filter { status in
                    if case .downloaded = status {
                        return true
                    }
                    return false
                }.count
            }
        }
        
        guard totalReciters > 0 else { return 0.0 }
        return Double(totalDownloaded) / Double(totalReciters * 114)
    }
    
    private func getSurahName(_ surahNumber: Int) -> String {
        return SurahNames.englishNames[surahNumber] ?? "Surah \(surahNumber)"
    }
    
    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private func updateStorageUsage(for reciter: Reciter) {
        Task {
            let size = await downloadManager.getTotalStorageUsedAsync(for: reciter)
            
            await MainActor.run {
                storageUsage = size
            }
        }
    }
    
    private func setupNotificationObservers() {
        // Listen for download completion notifications
        NotificationCenter.default.addObserver(
            forName: ReciterAudioDownloadManager.downloadCompletedNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let userInfo = notification.userInfo,
                  let reciterID = userInfo["reciterID"] as? String,
                  reciterID == currentDownloadReciter.id else {
                return
            }
            
            print("📱 UI: Received download completion notification for \(reciterID)")
            
            // Update download count immediately
            updateDownloadedCount()
            
            // Update storage usage
            updateStorageUsage(for: currentDownloadReciter)
        }
        
        // Listen for storage usage change notifications
        NotificationCenter.default.addObserver(
            forName: ReciterAudioDownloadManager.storageUsageChangedNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let userInfo = notification.userInfo,
                  let reciterID = userInfo["reciterID"] as? String,
                  reciterID == currentDownloadReciter.id else {
                return
            }
            
            print("📱 UI: Received storage usage change notification for \(reciterID)")
            
            // Update storage usage immediately
            updateStorageUsage(for: currentDownloadReciter)
        }
        
        // Listen for download status change notifications (like all downloads completing)
        NotificationCenter.default.addObserver(
            forName: ReciterAudioDownloadManager.downloadStatusChangedNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard
                  let userInfo = notification.userInfo,
                  let reciterID = userInfo["reciterID"] as? String,
                  let status = userInfo["status"] as? String,
                  reciterID == currentDownloadReciter.id else {
                return
            }
            
            if status == "completed" {
                if let downloadedCount = userInfo["downloadedCount"] as? Int {
                    print("📱 UI: All downloads completed for \(reciterID) (\(downloadedCount)/114)")
                }
                
                // Force update all UI elements
                updateDownloadedCount()
                updateStorageUsage(for: currentDownloadReciter)
            }
        }
    }
}

// MARK: - Optimized Row View for Performance
struct SurahDownloadRowView: View {
    let surahNumber: Int
    @ObservedObject var downloadManager: ReciterAudioDownloadManager
    let downloadReciter: Reciter
    let isIPad: Bool
    let colorScheme: ColorScheme
    
    // Cache the status to reduce lookups
    private var status: ReciterAudioDownloadManager.AudioDownloadStatus {
        return downloadManager.getDownloadStatus(for: surahNumber, reciter: downloadReciter)
    }
    
    private var progress: Double {
        return downloadManager.getDownloadProgress(for: surahNumber, reciter: downloadReciter)
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Text("\(surahNumber).")
                .font(.system(size: isIPad ? 16 : 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 32, alignment: .leading)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(getSurahName(surahNumber))
                    .font(.system(size: isIPad ? 16 : 14, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                
                if case .downloading = status, progress > 0 {
                    Text("\(Int(progress * 100))% downloaded")
                        .font(.system(size: isIPad ? 12 : 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .animation(nil, value: progress) // Disable animation to reduce lag
                        .id("progress-\(Int(progress * 10))") // Only update UI when progress changes by 10%
                } else if case .retrying(let retryCount) = status {
                    Text("Retrying... (attempt \(retryCount))")
                        .font(.system(size: isIPad ? 12 : 10, weight: .medium))
                        .foregroundStyle(.orange)
                } else if case .queued = status {
                    Text("Queued for download")
                        .font(.system(size: isIPad ? 12 : 10, weight: .medium))
                        .foregroundStyle(.blue)
                }
            }
            
            Spacer()
            
            downloadStatusButton
        }
        .padding(.vertical, isIPad ? 12 : 10)
        .padding(.horizontal, isIPad ? 16 : 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .id("\(surahNumber)-\(status)") // Only redraw when status actually changes
    }
    
    @ViewBuilder
    private var downloadStatusButton: some View {
        switch status {
        case .downloaded:
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: isIPad ? 16 : 14))
                    .foregroundStyle(.green)
                
                Button(action: {
                    downloadManager.deleteDownload(surahNumber, for: downloadReciter)
                }) {
                    Image(systemName: "trash.circle.fill")
                        .font(.system(size: isIPad ? 16 : 14))
                        .foregroundStyle(.red.opacity(0.7))
                }
            }
        case .downloading:
            HStack(spacing: 8) {
                ProgressView()
                    .scaleEffect(0.7)
                    .progressViewStyle(CircularProgressViewStyle(tint: colorScheme == .dark ? Color.blue : Color(hex: "#33065c")))
                
                Button(action: {
                    downloadManager.cancelDownload(surahNumber, for: downloadReciter)
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: isIPad ? 16 : 14))
                        .foregroundStyle(.red.opacity(0.7))
                }
            }
        case .queued:
            HStack(spacing: 8) {
                Image(systemName: "clock.fill")
                    .font(.system(size: isIPad ? 14 : 12))
                    .foregroundStyle(.blue)
                
                Button(action: {
                    downloadManager.cancelDownload(surahNumber, for: downloadReciter)
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: isIPad ? 16 : 14))
                        .foregroundStyle(.red.opacity(0.7))
                }
            }
        case .retrying(let retryCount):
            HStack(spacing: 8) {
                ProgressView()
                    .scaleEffect(0.7)
                    .progressViewStyle(CircularProgressViewStyle(tint: .orange))
                
                Text("Retry \(retryCount)")
                    .font(.system(size: isIPad ? 10 : 8, weight: .medium))
                    .foregroundStyle(.orange)
                
                Button(action: {
                    downloadManager.cancelDownload(surahNumber, for: downloadReciter)
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: isIPad ? 16 : 14))
                        .foregroundStyle(.red.opacity(0.7))
                }
            }
        case .failed(_):
            Button(action: {
                downloadManager.downloadSurah(surahNumber, for: downloadReciter)
            }) {
                Image(systemName: "arrow.clockwise.circle")
                    .font(.system(size: isIPad ? 18 : 16))
                    .foregroundStyle(.orange)
            }
        default: // .notDownloaded
            Button(action: {
                downloadManager.downloadSurah(surahNumber, for: downloadReciter)
            }) {
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: isIPad ? 18 : 16))
                    .foregroundStyle(colorScheme == .dark ? Color.blue : Color(hex: "#33065c"))
            }
        }
    }
    
    private func getSurahName(_ surahNumber: Int) -> String {
        return SurahNames.englishNames[surahNumber] ?? "Surah \(surahNumber)"
    }
}
