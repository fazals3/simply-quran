import AVFoundation
import Foundation
import MediaPlayer
import Combine
import UIKit

// MARK: - Simple Track Navigation

enum QuranRemoteCommand {
    case pause, play, nextTrack, previousTrack
    case changePlaybackPosition(TimeInterval)
}

extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}

@MainActor
class QuranAudioPlayer: NSObject, ObservableObject {
    
    static let shared = QuranAudioPlayer()
    
    // MARK: - Published Properties
    @Published var isPlaying = false
    @Published var currentSurah: Int = 1
    @Published var currentAyah: Int = 1
    @Published var playbackRate: Float = 1.0
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var isLoading = false
    @Published var bufferProgress: Float = 0.0
    @Published var currentReciter: Reciter?
    @Published var isReciterChanging: Bool = false
    
    // MARK: - Navigation Properties
    @Published var hasNext: Bool = false
    @Published var hasPrevious: Bool = false
    
    // MARK: - Private Player Properties
    private var player: AVPlayer?
    private var playerItems: [AVPlayerItem] = []
    private var currentItemIndex: Int = 0
    
    private var randomReciterSurahCounter = 0
    private var lastRandomReciterID: String?
    private var playbackTrackingTimer: Timer?
    private(set) var pendingReciterChange: Reciter?
    private var lastPlayCommandTime: Date?

    private var recentReciterHistory: [String] = [] // Track last reciters
    private var recentSurahHistory: [Int] = [] // Track last surahs
    private let reciterManager = ReciterManager.shared
    
    // MARK: - Now Playing Optimization
    private var artworkCache: [String: MPMediaItemArtwork] = [:]
    private var lastNowPlayingInfo: [String: Any] = [:]
    private var nowPlayingUpdateTimer: Timer?
    private var hasPendingNowPlayingUpdate = false
    
    var currentItem: AVPlayerItem? {
        return player?.currentItem
    }
    
    var itemCount: Int {
        return playerItems.count
    }
    
    // MARK: - Private System Properties
    private var timeObserver: Any?
    private var observers: Set<NSKeyValueObservation> = []
    private var cancellables: Set<AnyCancellable> = []
    private let audioSession = AVAudioSession.sharedInstance()
    private let memoryManager = AudioMemoryManager.shared
    private let audioDownloadManager = ReciterAudioDownloadManager.shared
    private var memoryUpdateTimer: Timer?
    private let audioNormalizer = AudioNormalizer()

    override init() {
        super.init()
        
        // Do absolutely minimal setup synchronously
        setupNotifications()
        currentReciter = reciterManager.currentReciter
        updateNavigationState()
        
        // Don't do ANY heavy setup during init
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reciterChanged),
            name: .reciterChanged,
            object: nil
        )
    }
    
    private func setupAudioPlayerAsync() async {
        // Setup audio session and remote controls only when needed
        await MainActor.run {
            self.setupAudioSession()
            self.setupRemoteControls()
        }
    }
    
    deinit {
        MainActor.assumeIsolated {
            cleanupObservers()
            memoryUpdateTimer?.invalidate()
            playbackTrackingTimer?.invalidate()
            nowPlayingUpdateTimer?.invalidate()
        }
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Navigation Management
    
    private func updateNavigationState() {
        // Simple state based on current surah number
        hasNext = currentSurah < 114
        hasPrevious = currentSurah > 1
    }
    
    // MARK: - Core Playback Controls
    
    func play() {
        // Clear any stuck reciter changing state
        if pendingReciterChange == nil {
            isReciterChanging = false
        }
        
        // Track when play was called to handle race conditions
        lastPlayCommandTime = Date()
        
        player?.play()
        player?.rate = playbackRate
        isPlaying = true
        updateNowPlayingInfo()
        startMemoryUpdates()
        startPlaybackTracking()
    }
    
    func pause() {
        lastPlayCommandTime = nil  // Clear the play command time
        player?.pause()
        isPlaying = false
        updateNowPlayingInfo()
        saveMemoryState()
        stopMemoryUpdates()
        stopPlaybackTracking()
    }
    
    func stop() {
        lastPlayCommandTime = nil  // Clear the play command time
        player?.pause()
        seek(to: 0)
        isPlaying = false
        currentTime = 0
        updateNowPlayingInfo()
        stopMemoryUpdates()
        stopPlaybackTracking()
    }
    
    func skipToNext() {
        stopPlaybackTracking()
        let settings = AppSettings.shared
        
        // Determine new reciter if shuffling reciters
        let newReciter = getRandomReciter()
        
        var surahToLoad: Int?
        // Range mode: sequential within range
        if settings.playbackMode == .range {
            surahToLoad = min(currentSurah + 1, settings.rangeEndSurah)
        }
        // Continuous random surah if enabled
        else if settings.playbackMode == .continuous, settings.randomSurahEnabled,
                let randomSurah = getRandomNextSurah() {
            surahToLoad = randomSurah
        }
        // Normal next surah (simple increment)
        else {
            surahToLoad = min(currentSurah + 1, 114)
        }
        
        guard let nextSurah = surahToLoad, nextSurah <= 114 else { return }
        print(" QuranAudioPlayer: Skipping to next track (Surah \(nextSurah))")
        
        // Handle reciter change with proper synchronization
        if let newReciter = newReciter {
            isReciterChanging = true
            pendingReciterChange = newReciter
            // Don't update currentReciter here - wait for loadSurah to complete
            loadSurah(nextSurah, startingAt: 1, reciter: newReciter, autoPlay: true)
        } else {
            // Clear any stale reciter change state
            isReciterChanging = false
            pendingReciterChange = nil
            loadSurah(nextSurah, startingAt: 1, reciter: currentReciter, autoPlay: true)
        }
    }
    
    func skipToPrevious() {
        // Stop tracking playback for the outgoing reciter
        stopPlaybackTracking()
        
        // Check for random reciter change when manually skipping
        let randomReciter = getRandomReciter()
        
        // Simple previous surah logic
        let previousSurah = max(currentSurah - 1, 1)
        guard previousSurah >= 1 else { return }
        
        print(" QuranAudioPlayer: Skipping to previous track (Surah \(previousSurah))")
        
        // Handle reciter change with proper synchronization
        if let randomReciter = randomReciter {
            isReciterChanging = true
            pendingReciterChange = randomReciter
            // Don't update currentReciter here - wait for loadSurah to complete
            loadSurah(previousSurah, startingAt: 1, reciter: randomReciter, autoPlay: true)
        } else {
            // Clear any stale reciter changing state
            isReciterChanging = false
            pendingReciterChange = nil
            loadSurah(previousSurah, startingAt: 1, reciter: currentReciter, autoPlay: true)
        }
    }
    
    func skipToSurah(_ surahNumber: Int) {
        let targetSurah = max(1, min(surahNumber, 114))
        print(" QuranAudioPlayer: Skipping to surah \(targetSurah)")
        loadSurah(targetSurah, startingAt: 1, reciter: currentReciter, autoPlay: true)
    }
    
    func seek(to time: TimeInterval, andPlay: Bool = false) {
        let cmTime = CMTime(seconds: time, preferredTimescale: 600)
        
        // Cancel pending seeks to avoid conflicts
        player?.currentItem?.cancelPendingSeeks()
        
        player?.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if finished {
                    self.updateNowPlayingInfo()
                    if andPlay {
                        self.play()
                    }
                } else {
                    print(" QuranAudioPlayer: Seek operation was interrupted.")
                }
            }
        }
    }
    
    func setPlaybackRate(_ rate: Float) {
        playbackRate = rate
        if isPlaying {
            player?.rate = rate
        }
        updateNowPlayingInfo()
    }
    
    // MARK: - Loading & State Management
    
    
    func loadSurah(_ surahNumber: Int, startingAt ayahNumber: Int = 1, reciter: Reciter? = nil, autoPlay: Bool = true) {
        guard !isLoading else { return }
        
        guard let selectedReciter = reciter ?? currentReciter ?? reciterManager.availableReciters.first else {
            print(" QuranAudioPlayer: No reciters available")
            isLoading = false
            return
        }
        currentReciter = selectedReciter
        
        print(" QuranAudioPlayer: Loading surah \(surahNumber) by \(selectedReciter.name)")
        isLoading = true
        
        // Setup audio session on first use if not already done
        Task {
            await setupAudioPlayerAsync()
            await loadSurahAsync(surahNumber, startingAt: ayahNumber, reciter: selectedReciter, autoPlay: autoPlay)
        }
    }
    
    private func loadSurahAsync(_ surahNumber: Int, startingAt ayahNumber: Int, reciter: Reciter, autoPlay: Bool) async {
        do {
            // Perform database operations and file checks on background thread
            let (url, _): (URL, SurahInfo) = try await withCheckedThrowingContinuation { continuation in
                Task {
                    let databaseManager = self.reciterManager.getDatabaseManager(for: reciter)
                    guard let surahInfo = databaseManager.getSurahInfo(surahNumber: surahNumber) else {
                        continuation.resume(throwing: AudioLoadingError.surahInfoNotFound)
                        return
                    }
                    
                    let url: URL
                    if self.audioDownloadManager.isDownloaded(surahNumber, for: reciter) {
                        url = self.audioDownloadManager.getLocalURL(for: surahNumber, reciter: reciter)
                    } else {
                        guard let streamingURL = URL(string: surahInfo.audioUrl) else {
                            continuation.resume(throwing: AudioLoadingError.invalidURL)
                            return
                        }
                        url = streamingURL
                    }
                    
                    continuation.resume(returning: (url, surahInfo))
                }
            }
            
            // Create player item on background thread
            let playerItem = AVPlayerItem(url: url)
            
            // Apply audio normalization
            await audioNormalizer.applyNormalization(to: playerItem)
            
            // Switch to main thread for UI updates
            await MainActor.run {
                self.stop()
                self.cleanupObservers()
                
                self.playerItems = [playerItem]
                self.currentItemIndex = 0
                self.currentSurah = surahNumber
                self.currentAyah = ayahNumber
                
                // Update surah history when loading any surah (manual or automatic)
                // Only update if it's actually a different surah to avoid duplicate entries
                if surahNumber != self.recentSurahHistory.first {
                    self.updateSurahHistory(surahNumber)
                }
                
                // Handle pending reciter change - update both internal and UI state together
                if let pendingReciter = self.pendingReciterChange {
                    self.currentReciter = pendingReciter
                    self.reciterManager.selectReciter(pendingReciter)
                    
                    // Update reciter history when changing reciters
                    if pendingReciter.id != self.recentReciterHistory.first {
                        self.updateReciterHistory(pendingReciter.id)
                    }
                    
                    self.pendingReciterChange = nil
                    // Don't clear isReciterChanging here - wait for audio to be ready
                } else {
                    // Ensure consistency even when not changing reciters
                    self.currentReciter = reciter
                    
                    // Update reciter history for manual reciter changes too
                    if reciter.id != self.recentReciterHistory.first {
                        self.updateReciterHistory(reciter.id)
                    }
                    
                    // Clear the changing state only if there's no pending change
                    if self.pendingReciterChange == nil {
                        self.isReciterChanging = false
                    }
                }
                
                let settings = AppSettings.shared
                if settings.playbackMode == .range && surahNumber == settings.rangeStartSurah {
                    self.currentAyah = max(ayahNumber, settings.rangeStartVerse)
                }
                
                self.player = AVPlayer(playerItem: playerItem)
                self.currentTime = 0
                self.setupPlayerObservers()
                
                if ayahNumber > 1 {
                    let currentSurahNum = surahNumber
                    let currentAyahNum = ayahNumber
                    let selectedReciterId = reciter.id
                    let keyValueObservation = playerItem.observe(\.status, options: [.new]) { [weak self] item, _ in
                        Task { @MainActor in
                            if item.status == .readyToPlay {
                                // Re-obtain databaseManager on the MainActor
                                let databaseManager = self?.reciterManager.getDatabaseManager(for: self!.reciterManager.availableReciters.first(where: { $0.id == selectedReciterId })!)
                                if let startTime = databaseManager?.getVerseStartTime(surahNumber: currentSurahNum, ayahNumber: currentAyahNum) {
                                    self?.player?.seek(to: CMTime(seconds: startTime, preferredTimescale: 600))
                                }
                            }
                        }
                    }
                    self.observers.insert(keyValueObservation)
                }
                
                // Update navigation state
                self.updateNavigationState()
                
                self.isLoading = false
                
                if autoPlay {
                    self.play()
                }
            }
        } catch {
            await MainActor.run {
                print(" QuranAudioPlayer: Error loading surah \(surahNumber): \(error)")
                self.isLoading = false
            }
        }
    }
    
    private enum AudioLoadingError: Error {
        case surahInfoNotFound
        case invalidURL
    }
    
    func loadContinuousPlayback(startingSurah: Int, startingAyah: Int = 1, reciter: Reciter? = nil, initial: Bool = false, autoPlay: Bool = true) {
        loadSurah(startingSurah, startingAt: startingAyah, reciter: reciter, autoPlay: autoPlay && !initial)
    }
    
    func resumeFromMemory() -> Bool {
        guard let memoryState = memoryManager.loadMemoryState() else { return false }
        
        print(" QuranAudioPlayer: Resuming from memory - Surah \(memoryState.surahNumber) at \(memoryState.currentTime)s")
        
        loadSurah(memoryState.surahNumber, startingAt: memoryState.ayahNumber, autoPlay: false)
        
        // Enhanced memory restoration for CarPlay compatibility
        let performSeek = { [weak self] in
            guard let self = self, let player = self.player else { return }
            
            // Wait for player to be completely ready
            if let currentItem = player.currentItem {
                switch currentItem.status {
                case .readyToPlay:
                    // Player is ready, perform seek immediately
                    self.seek(to: memoryState.currentTime)
                    self.setPlaybackRate(memoryState.playbackRate)
                    
                    // Force Now Playing info update after restore
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                        self?.updateNowPlayingInfo()
                    }
                    
                case .failed:
                    print(" QuranAudioPlayer: Player item failed during memory restore")
                    
                case .unknown:
                    // Still loading, observe status changes
                    let statusObserver = currentItem.observe(\.status, options: [.new]) { [weak self] item, _ in
                        DispatchQueue.main.async {
                            if item.status == .readyToPlay {
                                self?.seek(to: memoryState.currentTime)
                                self?.setPlaybackRate(memoryState.playbackRate)
                                
                                // Force Now Playing info update after restore
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                                    self?.updateNowPlayingInfo()
                                }
                            }
                        }
                    }
                    self.observers.insert(statusObserver)
                    
                @unknown default:
                    break
                }
            }
        }
        
        // Check if player is already set up
        if player?.currentItem != nil {
            performSeek()
        } else {
            // Wait for loadSurah to complete
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                performSeek()
            }
        }
        
        return true
    }

    // MARK: - Private Observers & Notifications
    
    private func cleanupObservers() {
        if let observer = timeObserver, let player = player {
            player.removeTimeObserver(observer)
            timeObserver = nil
        }
        observers.forEach { $0.invalidate() }
        observers.removeAll()
        cancellables.forEach { $0.cancel() }
        cancellables.removeAll()
    }
    
    private func setupPlayerObservers() {
        guard let player = player else { return }
        
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self = self else { return }
                self.currentTime = time.seconds
                
                if let duration = self.player?.currentItem?.duration, duration.isNumeric {
                    self.duration = duration.seconds
                }
                
                if let selectedReciter = self.currentReciter {
                    let databaseManager = self.reciterManager.getDatabaseManager(for: selectedReciter)
                    if let newAyah = databaseManager.getCurrentAyah(surahNumber: self.currentSurah, currentTime: time.seconds), newAyah != self.currentAyah {
                        
                        // Update to new verse
                        self.currentAyah = newAyah
                        
                        // Check if we've passed the end verse in range mode
                        if AppSettings.shared.playbackMode == .range &&
                            self.currentSurah == AppSettings.shared.rangeEndSurah &&
                            self.currentAyah >= AppSettings.shared.rangeEndVerse {
                            // We've gone past the end verse, stop or move to next
                            self.handleRangeEnd()
                        }
                    }
                }
            }
        }
        
        let statusObserver = player.currentItem?.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if item.status == .readyToPlay {
                    if item.duration.isNumeric { self.duration = item.duration.seconds }
                    
                    print(" QuranAudioPlayer: Player item ready - reciter: \(self.currentReciter?.name ?? "none")")
                    
                    // Clear reciter changing state now that audio is ready
                    self.isReciterChanging = false
                    
                    // Now it's safe to update Now Playing info
                    self.updateNowPlayingInfo()
                } else if item.status == .failed {
                    print(" QuranAudioPlayer: Player item failed: \(item.error?.localizedDescription ?? "Unknown")")
                    self.isLoading = false
                    // Reset reciter changing state on error
                    self.isReciterChanging = false
                    self.pendingReciterChange = nil
                }
            }
        }
        
        if let statusObserver = statusObserver {
            self.observers.insert(statusObserver)
        }
        
        let rateObserver = player.observe(\.rate, options: [.new]) { [weak self] player, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                
                // Check if we just called play() within the last second
                let justCalledPlay = self.lastPlayCommandTime.map { Date().timeIntervalSince($0) < 1.0 } ?? false
                
                // Only update isPlaying if rate > 0 OR if we just called play()
                if player.rate > 0 {
                    self.isPlaying = true
                } else if !justCalledPlay {
                    // Only set to false if we didn't just call play()
                    self.isPlaying = false
                }
                
                // Clear stuck reciter changing state when playback starts
                if self.isPlaying && self.pendingReciterChange == nil {
                    self.isReciterChanging = false
                }
                
                self.updateNowPlayingInfo()
            }
        }
        
        self.observers.insert(rateObserver)
    }
    
    @objc private func playerItemDidReachEnd(_ notification: Notification) {
        guard let playerItem = notification.object as? AVPlayerItem, playerItem == player?.currentItem else { return }
        
        let settings = AppSettings.shared
        
        // Check if we're at the end of the range
        let isAtEndOfRange = settings.playbackMode == .range &&
        currentSurah == settings.rangeEndSurah &&
        currentAyah >= settings.rangeEndVerse
        
        // Handle range playback end - just stop
        if settings.playbackMode == .range && isAtEndOfRange {
            print(" QuranAudioPlayer: Range playback complete, stopping")
            stop()
            return
        }
        
        // Handle random surah shuffle (only in continuous mode)
        if settings.playbackMode == .continuous,
           let randomSurah = getRandomNextSurah() {
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self else { return }
                
                // 1) Check if we should shuffle reciter (if feature enabled)
                if let newReciter = self.getRandomReciter() {
                    // Set loading state to prevent UI from showing mismatched info
                    self.isReciterChanging = true
                    self.pendingReciterChange = newReciter
                    
                    // Don't update currentReciter here - wait for loadSurah to complete
                    self.loadSurah(randomSurah,
                                   startingAt: 1,
                                   reciter: newReciter,
                                   autoPlay: true)
                } else {
                    // No reciter change, clear any stale state
                    self.isReciterChanging = false
                    self.pendingReciterChange = nil
                    
                    self.loadSurah(randomSurah,
                                   startingAt: 1,
                                   reciter: self.currentReciter,
                                   autoPlay: true)
                }
            }
            return
        }
        
        // Normal flow - go to next if available
        if hasNext {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.skipToNext()
            }
        } else {
            print(" QuranAudioPlayer: Reached end of playlist, stopping")
            stop()
        }
    }
    
    func updateNowPlayingInfo() {
        // Debounce rapid updates - only allow one update per 0.5 seconds
        nowPlayingUpdateTimer?.invalidate()
        hasPendingNowPlayingUpdate = true
        
        nowPlayingUpdateTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.performNowPlayingUpdate()
            }
        }
    }
    
    private func performNowPlayingUpdate() {
        guard hasPendingNowPlayingUpdate else { return }
        hasPendingNowPlayingUpdate = false
        
        // Less aggressive filtering for CarPlay compatibility
        if isReciterChanging && pendingReciterChange != nil {
            print(" QuranAudioPlayer: Deferring Now Playing update - reciter changing")
            // Schedule a delayed update instead of skipping entirely
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.updateNowPlayingInfo()
            }
            return
        }
        
        // Ensure we have a valid reciter that matches what's actually playing
        guard let reciter = currentReciter else {
            print(" QuranAudioPlayer: No current reciter available for Now Playing update")
            return
        }
        
        // Allow updates even if player item isn't fully ready for CarPlay handoff scenarios
        guard let currentItem = currentItem else {
            print(" QuranAudioPlayer: No current item for Now Playing update")
            return
        }
        
        // Update even if not fully ready, but log the status
        if currentItem.status != .readyToPlay {
            print(" QuranAudioPlayer: Updating Now Playing info with non-ready player item (status: \(currentItem.status.rawValue))")
        }
        
        updateNowPlayingInfoWithReciter(reciter)
    }
    
    private func updateNowPlayingInfoWithReciter(_ reciter: Reciter) {
        let surahName = SurahNames.englishNames[currentSurah] ?? "Surah \(currentSurah)"
        let effectiveRate = isPlaying ? playbackRate : 0
        
        // Create the new info dictionary
        var newInfo: [String: Any] = [
            MPMediaItemPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPMediaItemPropertyTitle: surahName,
            MPMediaItemPropertyArtist: reciter.name,
            MPMediaItemPropertyAlbumTitle: "Simply Qur'an",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: effectiveRate,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: currentSurah - 1,
            MPNowPlayingInfoPropertyPlaybackQueueCount: 114
        ]
        
        // Get or create cached artwork
        if let artwork = getCachedCarPlayArtwork(for: reciter) {
            newInfo[MPMediaItemPropertyArtwork] = artwork
        } else {
            print(" QuranAudioPlayer: Failed to get artwork for \(reciter.name)")
            // Add default artwork as fallback
            if let defaultImage = UIImage(named: "app-icon") ?? UIImage(systemName: "music.note") {
                let defaultArtwork = MPMediaItemArtwork(boundsSize: CGSize(width: 512, height: 512)) { _ in defaultImage }
                newInfo[MPMediaItemPropertyArtwork] = defaultArtwork
            }
        }
        
        // Check if info has meaningfully changed before updating
        if hasNowPlayingInfoChanged(newInfo) {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = newInfo
            lastNowPlayingInfo = newInfo
            print(" QuranAudioPlayer: Updated Now Playing info - \(surahName) by \(reciter.name), Playing: \(isPlaying), Rate: \(effectiveRate), Time: \(String(format: "%.1f", currentTime))/\(String(format: "%.1f", duration))")
        }
    }
    
    private func getCachedCarPlayArtwork(for reciter: Reciter) -> MPMediaItemArtwork? {
        // Check cache first
        if let cachedArtwork = artworkCache[reciter.id] {
            return cachedArtwork
        }
        
        // Create new artwork and cache it
        if let artwork = createCarPlayCompatibleArtwork(for: reciter) {
            artworkCache[reciter.id] = artwork
            print(" QuranAudioPlayer: Created and cached CarPlay artwork for \(reciter.name)")
            return artwork
        }
        
        return nil
    }
    
    private func hasNowPlayingInfoChanged(_ newInfo: [String: Any]) -> Bool {
        // Quick check for empty previous info
        if lastNowPlayingInfo.isEmpty {
            return true
        }
        
        // Check key properties that matter for display
        let keyProperties: [String] = [
            MPMediaItemPropertyTitle,
            MPMediaItemPropertyArtist,
            MPNowPlayingInfoPropertyPlaybackRate,
            MPNowPlayingInfoPropertyPlaybackQueueIndex
        ]
        
        for key in keyProperties {
            let oldValue = lastNowPlayingInfo[key] as AnyObject?
            let newValue = newInfo[key] as AnyObject?
            
            // Use NSObject comparison for safety
            if let old = oldValue, let new = newValue {
                if !old.isEqual(new) {
                    return true
                }
            } else if oldValue != nil || newValue != nil {
                // One is nil, the other isn't
                return true
            }
        }
        
        // Check time-based properties with tolerance for minor changes
        if let oldTime = lastNowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? Double,
           let newTime = newInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? Double {
            // Only update if time difference is significant (>= 1 second)
            if abs(oldTime - newTime) >= 1.0 {
                return true
            }
        } else if (lastNowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] != nil) != (newInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] != nil) {
            return true
        }
        
        if let oldDuration = lastNowPlayingInfo[MPMediaItemPropertyPlaybackDuration] as? Double,
           let newDuration = newInfo[MPMediaItemPropertyPlaybackDuration] as? Double {
            // Only update if duration difference is significant
            if abs(oldDuration - newDuration) >= 1.0 {
                return true
            }
        } else if (lastNowPlayingInfo[MPMediaItemPropertyPlaybackDuration] != nil) != (newInfo[MPMediaItemPropertyPlaybackDuration] != nil) {
            return true
        }
        
        return false
    }
    
    private func createCarPlayCompatibleArtwork(for reciter: Reciter) -> MPMediaItemArtwork? {
        // Try multiple image loading approaches for better reliability
        let imageCandidates = [
            reciter.imageName,
            reciter.imageName + "@2x",
            reciter.imageName + "@3x",
            reciter.imageName.lowercased(),
            reciter.imageName.replacingOccurrences(of: " ", with: "_"),
            reciter.imageName.replacingOccurrences(of: " ", with: "-")
        ]
        
        for candidate in imageCandidates {
            if let image = UIImage(named: candidate) {
                // Ensure image meets CarPlay requirements (minimum 512x512)
                let targetSize = CGSize(width: max(512, image.size.width), height: max(512, image.size.height))
                
                // Create properly sized artwork
                return MPMediaItemArtwork(boundsSize: targetSize) { requestedSize in
                    // Return original image if it's already the right size
                    if image.size.width >= requestedSize.width && image.size.height >= requestedSize.height {
                        return image
                    }
                    
                    // Resize image if needed
                    UIGraphicsBeginImageContextWithOptions(requestedSize, false, 0.0)
                    image.draw(in: CGRect(origin: .zero, size: requestedSize))
                    let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
                    UIGraphicsEndImageContext()
                    
                    return resizedImage ?? image
                }
            }
        }
        
        return nil
    }

    // MARK: - System Integration (Audio Session, Notifications, Remote Controls)
    
    private func setupAudioSession() {
        do {
            // First, try a simple configuration for regular playback
            try audioSession.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetooth, .allowBluetoothA2DP])
            
            // Only add CarPlay-specific policy if we detect CarPlay is available
            let currentRoute = audioSession.currentRoute
            let hasCarPlayOutput = currentRoute.outputs.contains { output in
                output.portType == .carAudio
            }
            
            if hasCarPlayOutput {
                // We're connected to CarPlay, use long form audio policy
                print(" QuranAudioPlayer: CarPlay detected, using long form audio policy")
                try audioSession.setCategory(.playback, mode: .default, policy: .longFormAudio, options: [.allowAirPlay, .allowBluetooth, .allowBluetoothA2DP])
            } else {
                // Regular playback, use default policy
                print(" QuranAudioPlayer: Regular playback, using default audio policy")
                try audioSession.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetooth, .allowBluetoothA2DP])
            }
            
            try audioSession.setActive(true)
            
            // Add specific CarPlay route detection
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(audioRouteChanged),
                name: AVAudioSession.routeChangeNotification,
                object: nil
            )
            
            print(" QuranAudioPlayer: Audio session configured successfully")
        } catch {
            print(" QuranAudioPlayer: Failed to set audio session: \(error)")
            
            // Fallback to minimal configuration
            do {
                try audioSession.setCategory(.playback)
                try audioSession.setActive(true)
                print(" QuranAudioPlayer: Using fallback audio session configuration")
            } catch {
                print(" QuranAudioPlayer:  Even fallback audio session failed: \(error)")
            }
        }
    }
    
    @objc private func audioRouteChanged(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
            return
        }
        
        // Handle CarPlay connection/disconnection
        switch reason {
        case .newDeviceAvailable:
            print(" QuranAudioPlayer: New audio device available (possibly CarPlay)")
            
            // Check if the new device is CarPlay
            let currentRoute = audioSession.currentRoute
            let hasCarPlayOutput = currentRoute.outputs.contains { output in
                output.portType == .carAudio
            }
            
            if hasCarPlayOutput {
                // Reconfigure audio session for CarPlay
                do {
                    try audioSession.setCategory(.playback, mode: .default, policy: .longFormAudio, options: [.allowAirPlay, .allowBluetooth, .allowBluetoothA2DP])
                    print(" QuranAudioPlayer: Switched to CarPlay audio configuration")
                } catch {
                    print(" QuranAudioPlayer: Failed to switch to CarPlay configuration: \(error)")
                }
            }
            
            // Small delay to ensure the new route is ready
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.updateNowPlayingInfo()
            }
            
        case .oldDeviceUnavailable:
            print(" QuranAudioPlayer: Audio device disconnected")
            
            // Check if CarPlay was disconnected
            let currentRoute = audioSession.currentRoute
            let hasCarPlayOutput = currentRoute.outputs.contains { output in
                output.portType == .carAudio
            }
            
            if !hasCarPlayOutput {
                // CarPlay disconnected, switch back to regular configuration
                do {
                    try audioSession.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetooth, .allowBluetoothA2DP])
                    print(" QuranAudioPlayer: Switched back to regular audio configuration")
                } catch {
                    print(" QuranAudioPlayer: Failed to switch back to regular configuration: \(error)")
                }
            }
            
            // Save state when disconnecting from CarPlay
            saveMemoryState()
            
        case .categoryChange, .override:
            // Update Now Playing info when route changes
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.updateNowPlayingInfo()
            }
            
        default:
            break
        }
    }
    
    private func setupNotifications() {
        NotificationCenter.default.removeObserver(self)
        
        NotificationCenter.default.addObserver(self, selector: #selector(playerItemDidReachEnd), name: .AVPlayerItemDidPlayToEndTime, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleInterruption), name: AVAudioSession.interruptionNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(saveMemoryStateOnLifecycleEvent), name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(saveMemoryStateOnLifecycleEvent), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(saveMemoryStateOnLifecycleEvent), name: UIApplication.willTerminateNotification, object: nil)
    }
    
    @objc private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        
        if type == .began {
            pause()
        } else if type == .ended, let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
            if AVAudioSession.InterruptionOptions(rawValue: optionsValue).contains(.shouldResume) {
                play()
            }
        }
    }
    
    @objc private func reciterChanged(_ notification: Notification) {
        guard let reciter = notification.object as? Reciter else { return }
        
        // Don't handle notification if we're already in the middle of a programmatic reciter change
        if isReciterChanging && pendingReciterChange?.id == reciter.id {
            return
        }
        
        // Clear artwork cache when reciter changes to force refresh
        artworkCache.removeAll()
        lastNowPlayingInfo.removeAll()
        
        let wasPlaying = isPlaying
        let previousTime = currentTime
        let originalSurah = currentSurah
        
        pause()
        
        // Set the reciter changing state for manual reciter changes
        isReciterChanging = true
        
        let shouldAutoPlay = wasPlaying
        let shouldAttemptSeek = wasPlaying
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.loadSurah(self?.currentSurah ?? 1,
                            startingAt: self?.currentAyah ?? 1,
                            reciter: reciter,
                            autoPlay: shouldAutoPlay)
            
            if shouldAttemptSeek && previousTime > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self = self, let player = self.player, let playerItem = player.currentItem else { return }
                    
                    if playerItem.status == .readyToPlay {
                        if self.currentSurah == originalSurah {
                            self.seek(to: previousTime)
                        }
                        self.isReciterChanging = false
                    } else {
                        let statusObserver = playerItem.observe(\.status, options: [.new]) { [weak self] item, _ in
                            if item.status == .readyToPlay {
                                DispatchQueue.main.async {
                                    guard let self = self else { return }
                                    if self.currentSurah == originalSurah {
                                        self.seek(to: previousTime)
                                    }
                                    self.isReciterChanging = false
                                }
                            }
                        }
                        self.observers.insert(statusObserver)
                    }
                }
            } else {
                // No seek needed, mark change as complete
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    self?.isReciterChanging = false
                }
            }
        }
    }
    
    // MARK: - Remote Controls
    
    private func setupRemoteControls() {
        let commandCenter = MPRemoteCommandCenter.shared()
        
        // Enable commands
        commandCenter.playCommand.isEnabled = true
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.nextTrackCommand.isEnabled = true
        commandCenter.previousTrackCommand.isEnabled = true
        commandCenter.changePlaybackPositionCommand.isEnabled = true
        
        // Fix missing dot on playCommand
        commandCenter.playCommand.addTarget { [weak self] _ in
            self?.play()
            return .success
        }
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            self?.pause()
            return .success
        }
        
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if self.hasNext {
                self.skipToNext()
                return .success
            }
            return .noSuchContent
        }
        
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if self.hasPrevious {
                self.skipToPrevious()
                return .success
            }
            return .noSuchContent
        }
        
        commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let event = event as? MPChangePlaybackPositionCommandEvent {
                self?.seek(to: event.positionTime); return .success
            }
            return .commandFailed
        }
        
        commandCenter.bookmarkCommand.addTarget { [weak self] _ in
            self?.saveMemoryState(); return .success
        }
        
        // Disable unused commands
        commandCenter.skipForwardCommand.isEnabled = false
        commandCenter.skipBackwardCommand.isEnabled = false
    }
    
    // MARK: - Memory & Helpers
    
    @objc private func saveMemoryStateOnLifecycleEvent() {
        saveMemoryState()
    }
    
    func saveMemoryState() {
        guard currentSurah > 0 && currentTime >= 0 else { return }
        
        memoryManager.saveMemoryState(
            surahNumber: currentSurah,
            ayahNumber: currentAyah,
            currentTime: currentTime,
            duration: duration,
            playbackRate: playbackRate,
            isContinuousMode: true, // Always continuous now
            reciterID: currentReciter?.id ?? "shaykh_ismael"
        )
    }
    
    private func startMemoryUpdates() {
        stopMemoryUpdates()
        memoryUpdateTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.saveMemoryState()
            }
        }
    }
    
    private func stopMemoryUpdates() {
        memoryUpdateTimer?.invalidate()
        memoryUpdateTimer = nil
    }
    
    private func startPlaybackTracking() {
        stopPlaybackTracking() // Ensure no multiple timers are running
        playbackTrackingTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, self.isPlaying, let reciterId = self.currentReciter?.id else { return }
                ReciterPlaybackManager.shared.addPlaybackTime(5.0, for: reciterId)
            }
        }
    }
    
    private func stopPlaybackTracking() {
        playbackTrackingTimer?.invalidate()
        playbackTrackingTimer = nil
    }
    
    // MARK: - Random Reciter Management
    
    private func getRandomReciter() -> Reciter? {
        let settings = AppSettings.shared
        guard settings.randomReciterEnabled else { return nil }
        
        // Check if we should switch reciter based on frequency
        randomReciterSurahCounter += 1
        if randomReciterSurahCounter < settings.randomReciterFrequency {
            return nil // Keep current reciter
        }
        
        // Reset counter
        randomReciterSurahCounter = 0
        
        // Get available reciters for randomization
        let availableReciters: [Reciter]
        if settings.randomReciterWhitelist.isEmpty {
            // Use all reciters
            availableReciters = reciterManager.availableReciters
        } else {
            // Use only whitelisted reciters
            availableReciters = reciterManager.availableReciters.filter { settings.randomReciterWhitelist.contains($0.id) }
        }
        
        // Smart filtering based on pool size
        let maxHistorySize = AppSettings.shared.randomReciterHistorySize
        var filteredReciters: [Reciter]
        
        if availableReciters.count == 1 {
            // Only one reciter: no choice, use it
            filteredReciters = availableReciters
            print(" QuranAudioPlayer: Only 1 reciter available, no filtering needed")
            
        } else if availableReciters.count <= maxHistorySize {
            // Small pool (2-4 reciters): use minimal filtering (avoid current only)
            filteredReciters = availableReciters.filter { $0.id != currentReciter?.id }
            
            // If that filtered out everything (shouldn't happen), allow current
            if filteredReciters.isEmpty {
                filteredReciters = availableReciters
            }
            
            print(" QuranAudioPlayer: Small reciter pool (\(availableReciters.count)), using minimal filtering")
            
        } else {
            // Large pool: use full history filtering
            filteredReciters = availableReciters.filter { reciter in
                // Don't repeat current reciter
                guard reciter.id != currentReciter?.id else { return false }
                
                // Don't repeat recently played reciters
                guard !recentReciterHistory.contains(reciter.id) else { return false }
                
                return true
            }
            
            // If we've filtered out too many, gradually relax the constraints
            if filteredReciters.isEmpty {
                print(" QuranAudioPlayer: All reciters in recent history, relaxing constraints...")
                
                // Try excluding only the most recent reciter
                filteredReciters = availableReciters.filter { reciter in
                    reciter.id != currentReciter?.id && 
                    reciter.id != recentReciterHistory.first
                }
                
                // If still empty, exclude only current reciter
                if filteredReciters.isEmpty {
                    filteredReciters = availableReciters.filter { $0.id != currentReciter?.id }
                }
                
                // Last resort: use any available reciter
                if filteredReciters.isEmpty {
                    filteredReciters = availableReciters
                }
            }
            
            print(" QuranAudioPlayer: Large reciter pool (\(availableReciters.count)), using full history filtering")
        }
        
        // Select randomly from filtered list
        guard let selectedReciter = filteredReciters.randomElement() else { return nil }
        
        // Only update history if we have a large enough pool to make it meaningful
        if availableReciters.count > maxHistorySize {
            updateReciterHistory(selectedReciter.id)
            print(" QuranAudioPlayer: Selected random reciter: \(selectedReciter.name)")
            print(" QuranAudioPlayer: Recent reciter history: \(recentReciterHistory)")
        } else {
            print(" QuranAudioPlayer: Selected random reciter: \(selectedReciter.name) (history tracking disabled for small pool)")
        }
        
        return selectedReciter
    }
    
    private func updateReciterHistory(_ reciterID: String) {
        // Add to front of history
        recentReciterHistory.insert(reciterID, at: 0)
        
        // Maintain max history size (use configurable setting)
        let maxSize = AppSettings.shared.randomReciterHistorySize
        if recentReciterHistory.count > maxSize {
            recentReciterHistory.removeLast()
        }
        
        // Also update the legacy lastRandomReciterID for backward compatibility
        lastRandomReciterID = reciterID
    }
    
    // MARK: - Random Surah Management
    
    private func getRandomNextSurah() -> Int? {
        let settings = AppSettings.shared
        guard settings.randomSurahEnabled else { return nil }
        
        let availableSurahs: [Int]
        if settings.randomSurahWhitelist.isEmpty {
            // Use all surahs
            availableSurahs = Array(1...114)
        } else {
            // Use only whitelisted surahs
            availableSurahs = Array(settings.randomSurahWhitelist).sorted()
        }
        
        // Smart history handling: if pool is too small, bypass history filtering
        let maxHistorySize = AppSettings.shared.randomSurahHistorySize
        let shouldUseHistory = availableSurahs.count > maxHistorySize
        
        var filteredSurahs: [Int]
        
        if shouldUseHistory {
            // Enhanced filtering: exclude current surah AND recent history
            filteredSurahs = availableSurahs.filter { surah in
                // Don't repeat current surah
                guard surah != currentSurah else { return false }
                
                // Don't repeat recently played surahs
                guard !recentSurahHistory.contains(surah) else { return false }
                
                return true
            }
            
            // If we've filtered out too many, gradually relax the constraints
            if filteredSurahs.isEmpty {
                print(" QuranAudioPlayer: All surahs in recent history, relaxing constraints...")
                
                // Try excluding only the most recent surah
                filteredSurahs = availableSurahs.filter { surah in
                    surah != currentSurah && 
                    surah != recentSurahHistory.first
                }
                
                // If still empty, exclude only current surah
                if filteredSurahs.isEmpty {
                    filteredSurahs = availableSurahs.filter { $0 != currentSurah }
                }
                
                // Last resort: use any available surah
                if filteredSurahs.isEmpty {
                    filteredSurahs = availableSurahs
                }
            }
        } else {
            // Small pool: just avoid current surah, skip history filtering
            filteredSurahs = availableSurahs.filter { $0 != currentSurah }
            
            // If only one surah available, allow it (no choice)
            if filteredSurahs.isEmpty {
                filteredSurahs = availableSurahs
            }
            
            print(" QuranAudioPlayer: Small surah pool (\(availableSurahs.count)), skipping history filtering")
        }
        
        // Select randomly from filtered list
        guard let selectedSurah = filteredSurahs.randomElement() else { return nil }
        
        // Only update history if we're using history tracking
        if shouldUseHistory {
            updateSurahHistory(selectedSurah)
            print(" QuranAudioPlayer: Selected random surah: \(selectedSurah) (\(SurahNames.englishNames[selectedSurah] ?? "Unknown"))")
            print(" QuranAudioPlayer: Recent surah history: \(recentSurahHistory.map { "\($0)(\(SurahNames.englishNames[$0] ?? "?"))" })")
        } else {
            print(" QuranAudioPlayer: Selected random surah: \(selectedSurah) (\(SurahNames.englishNames[selectedSurah] ?? "Unknown")) (history disabled for small pool)")
        }
        
        return selectedSurah
    }
    
    private func updateSurahHistory(_ surahNumber: Int) {
        // Add to front of history
        recentSurahHistory.insert(surahNumber, at: 0)
        
        // Maintain max history size (use configurable setting)
        let maxSize = AppSettings.shared.randomSurahHistorySize
        if recentSurahHistory.count > maxSize {
            recentSurahHistory.removeLast()
        }
    }
    
    // MARK: - History Management
    
    /// Clear random selection history (useful for testing or reset)
    func clearRandomHistory() {
        recentReciterHistory.removeAll()
        recentSurahHistory.removeAll()
        lastRandomReciterID = nil
        print(" QuranAudioPlayer: Cleared random selection history")
    }
    
    /// Get current random selection statistics for debugging
    func getRandomSelectionStats() -> (reciters: [String], surahs: [Int]) {
        return (recentReciterHistory, recentSurahHistory)
    }
    
    // MARK: - Playback Mode Management
    
    private func handleRangeEnd() {
        // Manual end-of-range: just stop
        print(" QuranAudioPlayer: Range playback complete, stopping")
        stop()
    }
    
    func updatePlaylistForCurrentMode() {
        let settings = AppSettings.shared
        
        if settings.playbackMode == .range {
            // If currently playing outside the range, jump to start of range
            if currentSurah < settings.rangeStartSurah || currentSurah > settings.rangeEndSurah {
                loadSurah(settings.rangeStartSurah, startingAt: settings.rangeStartVerse, reciter: currentReciter, autoPlay: isPlaying)
            } else if currentSurah == settings.rangeStartSurah && currentAyah < settings.rangeStartVerse {
                // If in start surah but before start verse, seek to start verse
                if let reciter = currentReciter {
                    let databaseManager = reciterManager.getDatabaseManager(for: reciter)
                    if let startTime = databaseManager.getVerseStartTime(surahNumber: currentSurah, ayahNumber: settings.rangeStartVerse) {
                        seek(to: startTime)
                    }
                }
            }
        }
        // Always update navigation state
        updateNavigationState()
    }
    
    func clearMemory() {
        memoryManager.clearMemoryState()
    }
    
    // MARK: - Audio Normalization Controls
    
    /// Toggle audio normalization on/off
    func toggleNormalization() {
        let settings = AppSettings.shared
        // Don't toggle here - let the UI handle it
        audioNormalizer.updateSettings(enabled: settings.audioNormalizationEnabled)
        
        // Force immediate update
        audioNormalizer.forceUpdate()
        
        print(" QuranAudioPlayer: Audio normalization \(settings.audioNormalizationEnabled ? "enabled" : "disabled")")
    }
    
    /// Update normalization target level
    func setNormalizationTarget(_ lufs: Float) {
        let settings = AppSettings.shared
        settings.targetLUFS = lufs
        audioNormalizer.updateSettings(targetLUFS: lufs)
        
        print(" QuranAudioPlayer: Normalization target set to \(lufs) LUFS")
    }
    
    /// Get current normalization status
    var normalizationStatus: (enabled: Bool, currentLUFS: Float, targetLUFS: Float, currentGain: Float) {
        let settings = AppSettings.shared
        return (
            enabled: settings.audioNormalizationEnabled,
            currentLUFS: audioNormalizer.currentLUFS,
            targetLUFS: audioNormalizer.targetLUFS,
            currentGain: audioNormalizer.currentGain
        )
    }
    
    /// Clear artwork cache (useful for memory management or when images change)
    func clearArtworkCache() {
        artworkCache.removeAll()
        lastNowPlayingInfo.removeAll()
        print(" QuranAudioPlayer: Cleared artwork cache")
    }
}