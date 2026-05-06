import Foundation
import Combine

enum AudioDownloadError: Error, LocalizedError {
    case invalidURL
    case networkError(String)
    case insufficientStorage
    case fileCorrupted
    case unknown(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid audio URL"
        case .networkError(let message):
            return "Network error: \(message)"
        case .insufficientStorage:
            return "Insufficient storage space"
        case .fileCorrupted:
            return "Downloaded file is corrupted"
        case .unknown(let message):
            return "Unknown error: \(message)"
        }
    }
}

class ReciterAudioDownloadManager: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = ReciterAudioDownloadManager()
    
    // Thread-safe access queue for published properties
    private let stateQueue = DispatchQueue(label: "ReciterAudioDownloadManager.state", attributes: .concurrent)
    
    // Notification names for UI updates
    static let downloadCompletedNotification = Notification.Name("ReciterAudioDownloadCompleted")
    static let downloadStatusChangedNotification = Notification.Name("ReciterAudioDownloadStatusChanged")
    static let storageUsageChangedNotification = Notification.Name("ReciterAudioStorageUsageChanged")
    
    // Session identifier for background downloads (computed property)
    static var sessionIdentifier: String {
        let bundleId = Bundle.main.bundleIdentifier ?? "io.fazal.simplyquran"
        return "\(bundleId).reciter.audiodownloads"
    }
    
    // Background completion handler storage for AppDelegate
    var backgroundCompletionHandler: (() -> Void)?
    
    @Published var downloadProgress: [String: [Int: Double]] = [:]
    @Published var downloadStatus: [String: [Int: AudioDownloadStatus]] = [:]
    @Published var isDownloading = false
    @Published var totalProgress: Double = 0
    @Published var reciterDownloadingStatus: [String: Bool] = [:]
    @Published var reciterProgressStatus: [String: Double] = [:]
    
    enum AudioDownloadStatus: Equatable {
        case notDownloaded
        case queued      // Added for queued downloads
        case downloading
        case downloaded
        case paused
        case retrying(Int)  // Include retry count
        case failed(Error)
        
        static func == (lhs: AudioDownloadStatus, rhs: AudioDownloadStatus) -> Bool {
            switch (lhs, rhs) {
            case (.notDownloaded, .notDownloaded), (.queued, .queued), (.downloading, .downloading), (.downloaded, .downloaded), (.paused, .paused):
                return true
            case (.retrying(let lhsCount), .retrying(let rhsCount)):
                return lhsCount == rhsCount
            case (.failed(let lhsError), .failed(let rhsError)):
                return lhsError.localizedDescription == rhsError.localizedDescription
            default:
                return false
            }
        }
    }
    
    private var urlSession: URLSession!
    private var downloadTasks: [String: URLSessionDownloadTask] = [:]
    private var taskToReciterMapping: [URLSessionDownloadTask: String] = [:]  // Track which task belongs to which reciter
    private var downloadQueue: [String: [Int]] = [:]
    private var reciterDownloadOrder: [String] = []
    private var retryCount: [String: Int] = [:]
    private var resumeData: [String: Data] = [:]
    private var maxRetryAttempts = 3
    private var maxConcurrentDownloads = 3
    private var maxConcurrentDownloadsPerReciter = 2
    private var activeDownloads = 0
    
    private let downloadSerialQueue = DispatchQueue(label: "io.fazal.simplyquran.reciter.downloadqueue", qos: .utility)
    
    // Performance optimization: debounce UI updates
    private var progressUpdateTimer: Timer?
    private var pendingProgressUpdates: [String: [Int: Double]] = [:]
    private let progressUpdateInterval: TimeInterval = 0.5 // Update UI every 500ms max to reduce performance impact
    
    override init() {
        super.init()
        setupURLSession()
        loadDownloadStatus()
        loadResumeData()
    }
    
    private func setupURLSession() {
        // Use bundle identifier as part of session identifier for uniqueness
        let bundleId = Bundle.main.bundleIdentifier ?? "io.fazal.simplyquran"
        let sessionIdentifier = "\(bundleId).reciter.audiodownloads"
        
        let config = URLSessionConfiguration.background(withIdentifier: sessionIdentifier)
        
        // Network connectivity settings
        config.allowsCellularAccess = true
        config.isDiscretionary = false  // Don't let iOS delay downloads based on power/network
        config.sessionSendsLaunchEvents = true  // Wake app when downloads complete
        config.waitsForConnectivity = true  // Wait for connectivity instead of failing immediately
        
        // Timeout configurations (Apple recommended values)
        config.timeoutIntervalForRequest = 120.0  // 2 minutes for individual requests
        config.timeoutIntervalForResource = 600.0  // 10 minutes for entire resource
        
        // Performance optimizations
        config.httpMaximumConnectionsPerHost = 6  // Allow more concurrent connections
        config.networkServiceType = .default  // Standard service type for downloads
        
        // HTTP/2 support (enabled by default, but explicit for clarity)
        config.httpShouldUsePipelining = false  // HTTP/2 makes pipelining unnecessary
        
        // Create session with optimized delegate queue
        let delegateQueue = OperationQueue()
        delegateQueue.name = "ReciterAudioDownloadManager.DelegateQueue"
        delegateQueue.maxConcurrentOperationCount = 1  // Serial processing of delegate callbacks
        
        urlSession = URLSession(configuration: config, delegate: self, delegateQueue: delegateQueue)
        
        print("URLSession configured with identifier: \(sessionIdentifier)")
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        progressUpdateTimer?.invalidate()
        progressUpdateTimer = nil
        
        // iOS 18.4+ Session invalidation for proper cleanup
        if #available(iOS 18.4, *) {
            // Gracefully invalidate session to clean up resources
            urlSession?.invalidateAndCancel()
        }
    }
    
    // MARK: - Background Session Management
    
    /// Called when app returns to foreground to refresh download status
    func updateDownloadStatusFromBackground() {
        print("Updating download status from background")
        
        // Refresh all download states
        DispatchQueue.main.async {
            self.updateTotalProgress()
            self.updateIsDownloading()
            
            // Notify UI of potential changes
            NotificationCenter.default.post(
                name: Self.downloadStatusChangedNotification,
                object: nil,
                userInfo: ["status": "background_refresh"]
            )
        }
    }
    
    /// Calls the background completion handler when all downloads are finished
    private func callBackgroundCompletionHandlerIfNeeded() {
        // Only call if we have a completion handler and no active downloads
        guard let completionHandler = backgroundCompletionHandler,
              activeDownloads == 0,
              downloadQueue.allSatisfy({ $0.value.isEmpty }) else {
            return
        }
        
        print("All background downloads complete - calling completion handler")
        
        // Clear the completion handler and call it
        backgroundCompletionHandler = nil
        completionHandler()
        
        // Notify system that background processing is complete
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: Self.downloadStatusChangedNotification,
                object: nil,
                userInfo: ["status": "background_complete"]
            )
        }
    }
    
    // MARK: - Public Methods
    
    func downloadAllSurahs(for reciter: Reciter) {
        // Allow multiple reciters to download concurrently
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            self.initializeReciterData(for: reciter)
            
            // Filter out already downloaded surahs and sort in reverse order (114 -> 1)
            let pendingSurahs = Array(1...114).filter { surahNumber in
                let status = self.downloadStatus[reciter.id]?[surahNumber] ?? .notDownloaded
                return status != .downloaded && status != .downloading && status != .queued
            }.sorted(by: >) // Sort in descending order: 114, 113, 112... 3, 2, 1
            
            guard !pendingSurahs.isEmpty else {
                print("All surahs already downloaded or queued for \(reciter.name)")
                return
            }
            
            // Check available disk space before starting bulk downloads
            if let diskSpace = self.checkAvailableDiskSpace() {
                let estimatedSizePerSurah: Int64 = 10 * 1024 * 1024 // Estimate 10MB per surah
                let requiredSpace = Int64(pendingSurahs.count) * estimatedSizePerSurah
                let buffer: Int64 = 500 * 1024 * 1024 // 500MB buffer
                
                if diskSpace.available < requiredSpace + buffer {
                    print("Insufficient disk space for bulk download")
                    print("Available: \(self.formatBytes(diskSpace.available)), Required: \(self.formatBytes(requiredSpace))")
                    
                    // Notify UI of insufficient storage
                    NotificationCenter.default.post(
                        name: Self.downloadStatusChangedNotification,
                        object: nil,
                        userInfo: [
                            "reciterID": reciter.id,
                            "error": "insufficient_storage",
                            "available": diskSpace.available,
                            "required": requiredSpace
                        ]
                    )
                    return
                }
            }
            
            // Set reciter as having downloads (even if queued)
            self.reciterDownloadingStatus[reciter.id] = true
            
            // Update UI immediately to show that downloads are queued
            for surahNumber in pendingSurahs {
                // Set status to queued for UI feedback
                self.downloadStatus[reciter.id]?[surahNumber] = .queued
                self.downloadProgress[reciter.id]?[surahNumber] = 0.0
            }
            
            self.downloadQueue[reciter.id] = pendingSurahs
            
            // Add to download order if not already present
            if !self.reciterDownloadOrder.contains(reciter.id) {
                self.reciterDownloadOrder.append(reciter.id)
            }
            
            // Update overall download state
            self.updateIsDownloading()
            
            // Start downloads for this reciter immediately
            self.processDownloadQueue()
            
            print("Started download queue for \(reciter.name): \(pendingSurahs.count) surahs (starting with Surah \(pendingSurahs.first ?? 114))")
        }
    }
    
    func downloadSurah(_ surahNumber: Int, for reciter: Reciter) {
        initializeReciterData(for: reciter)
        
        let currentStatus = downloadStatus[reciter.id]![surahNumber]
        guard currentStatus != .downloading && currentStatus != .downloaded else {
            return
        }
        
        // Check disk space before starting download
        if let diskSpace = checkAvailableDiskSpace() {
            let minimumRequiredSpace: Int64 = 100 * 1024 * 1024 // 100MB minimum
            if diskSpace.available < minimumRequiredSpace {
                print("Insufficient disk space: \(formatBytes(diskSpace.available)) available")
                DispatchQueue.main.async {
                    self.downloadStatus[reciter.id]![surahNumber] = .failed(AudioDownloadError.insufficientStorage)
                }
                return
            }
        }
        
        // Reset retry count for new download attempts
        let taskKey = "\(reciter.id)_\(surahNumber)"
        if currentStatus == .notDownloaded {
            retryCount[taskKey] = 0
        }
        
        // Update UI immediately to show downloading state
        DispatchQueue.main.async {
            self.downloadStatus[reciter.id]![surahNumber] = .downloading
            self.downloadProgress[reciter.id]![surahNumber] = 0.0
        }
        
        // Get surah info from database
        let database = ReciterManager.shared.getDatabaseManager(for: reciter)
        guard let surahInfo = database.getSurahInfo(surahNumber: surahNumber),
              let url = URL(string: surahInfo.audioUrl) else {
            DispatchQueue.main.async {
                self.downloadStatus[reciter.id]![surahNumber] = .failed(AudioDownloadError.invalidURL)
                print("Failed to get info for surah \(surahNumber)")
            }
            return
        }
        
        DispatchQueue.main.async {
            let task: URLSessionDownloadTask
            
            // Check if we have resume data for this download
            if let resumeData = self.resumeData[taskKey] {
                // Resume from previous download
                task = self.urlSession.downloadTask(withResumeData: resumeData)
                self.resumeData.removeValue(forKey: taskKey)
                print("Resuming download for surah \(surahNumber) by \(reciter.name) from previous data")
            } else {
                // Start fresh download
                task = self.urlSession.downloadTask(with: url)
                print("Starting fresh download for surah \(surahNumber) by \(reciter.name)")
            }
            
            self.downloadTasks[taskKey] = task
            self.taskToReciterMapping[task] = reciter.id
            task.resume()
            
            self.activeDownloads += 1
            self.updateIsDownloading()
        }
    }
    
    func cancelDownload(_ surahNumber: Int, for reciter: Reciter) {
        let taskKey = "\(reciter.id)_\(surahNumber)"
        
        // Cancel the task if it exists
        if let task = downloadTasks[taskKey] {
            // Try to save resume data before canceling
            task.cancel(byProducingResumeData: { [weak self] resumeData in
                if let resumeData = resumeData {
                    self?.resumeData[taskKey] = resumeData
                    print("Saved resume data for surah \(surahNumber)")
                }
            })
            downloadTasks.removeValue(forKey: taskKey)
            taskToReciterMapping.removeValue(forKey: task)  // Clean up mapping
            retryCount.removeValue(forKey: taskKey)  // Clean up retry count
            
            DispatchQueue.main.async {
                self.downloadStatus[reciter.id]?[surahNumber] = .notDownloaded
                self.downloadProgress[reciter.id]?[surahNumber] = 0.0
                if self.activeDownloads > 0 {
                    self.activeDownloads -= 1
                } else {
                    print("Warning: activeDownloads already at 0, potential race condition")
                }
                self.updateIsDownloading()
                
                print("Cancelled download for surah \(surahNumber) by \(reciter.name). Active downloads: \(self.activeDownloads)")
            }
        }
        
        // Remove from queue if present and update status
        downloadQueue[reciter.id]?.removeAll { $0 == surahNumber }
        
        // If it was only queued (not actively downloading), just reset status
        if downloadStatus[reciter.id]?[surahNumber] == .queued {
            DispatchQueue.main.async {
                self.downloadStatus[reciter.id]?[surahNumber] = .notDownloaded
                self.downloadProgress[reciter.id]?[surahNumber] = 0.0
            }
        }
    }
    
    func cancelAllDownloads() {
        print(" Canceling all downloads...")
        
        // Cancel all active download tasks
        for (taskKey, task) in downloadTasks {
            print("Canceling task: \(taskKey)")
            task.cancel()
        }
        
        DispatchQueue.main.async {
            // Clear all task references
            self.downloadTasks.removeAll()
            self.taskToReciterMapping.removeAll()  // Clear task mappings
            self.downloadQueue.removeAll()
            self.reciterDownloadOrder.removeAll()  // Clear the order as well
            self.retryCount.removeAll()  // Clear retry counts
            self.resumeData.removeAll()  // Clear all resume data
            self.activeDownloads = 0
            self.totalProgress = 0
            
            // Clear per-reciter status
            self.reciterDownloadingStatus.removeAll()
            self.reciterProgressStatus.removeAll()
            
            // Reset downloading and queued statuses to not downloaded
            for reciterID in self.downloadStatus.keys {
                if let reciterStatus = self.downloadStatus[reciterID] {
                    for surahNumber in reciterStatus.keys {
                        let currentStatus = self.downloadStatus[reciterID]?[surahNumber]
                        if currentStatus == .downloading || currentStatus == .queued {
                            self.downloadStatus[reciterID]?[surahNumber] = .notDownloaded
                            self.downloadProgress[reciterID]?[surahNumber] = 0.0
                        }
                    }
                }
            }
            
            // Force update UI state
            self.updateIsDownloading()
            print(" All downloads cancelled and UI updated")
        }
    }
    
    func deleteDownload(_ surahNumber: Int, for reciter: Reciter) {
        // Cancel if currently downloading
        if downloadStatus[reciter.id]?[surahNumber] == .downloading {
            cancelDownload(surahNumber, for: reciter)
        }
        
        // Remove local file
        let localURL = getLocalURL(for: surahNumber, reciter: reciter)
        try? FileManager.default.removeItem(at: localURL)
        
        downloadStatus[reciter.id]?[surahNumber] = .notDownloaded
        downloadProgress[reciter.id]?[surahNumber] = 0.0
        
        saveDownloadStatus()
        
        // Notify UI of storage usage change
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: Self.storageUsageChangedNotification,
                object: nil,
                userInfo: ["reciterID": reciter.id]
            )
        }
    }
    
    func getLocalURL(for surahNumber: Int, reciter: Reciter) -> URL {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let audioDirectory = documentsPath.appendingPathComponent("QuranAudio").appendingPathComponent(reciter.id)
        
        // Create directory if it doesn't exist
        do {
            try FileManager.default.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        } catch {
            print("Failed to create directory: \(error)")
        }
        
        return audioDirectory.appendingPathComponent("surah_\(String(format: "%03d", surahNumber)).mp3")
    }
    
    func isDownloaded(_ surahNumber: Int, for reciter: Reciter) -> Bool {
        guard let reciterStatus = downloadStatus[reciter.id] else { return false }
        
        return reciterStatus[surahNumber] == .downloaded && 
               FileManager.default.fileExists(atPath: getLocalURL(for: surahNumber, reciter: reciter).path)
    }
    
    func getDownloadStatus(for surahNumber: Int, reciter: Reciter) -> AudioDownloadStatus {
        return stateQueue.sync {
            return downloadStatus[reciter.id]?[surahNumber] ?? .notDownloaded
        }
    }
    
    private func setDownloadStatus(for surahNumber: Int, reciter: Reciter, status: AudioDownloadStatus) {
        stateQueue.async(flags: .barrier) {
            DispatchQueue.main.async {
                self.downloadStatus[reciter.id]?[surahNumber] = status
            }
        }
    }
    
    private func setDownloadProgress(for surahNumber: Int, reciter: Reciter, progress: Double) {
        stateQueue.async(flags: .barrier) {
            DispatchQueue.main.async {
                self.downloadProgress[reciter.id]?[surahNumber] = progress
            }
        }
    }
    
    func getDownloadProgress(for surahNumber: Int, reciter: Reciter) -> Double {
        return downloadProgress[reciter.id]?[surahNumber] ?? 0.0
    }
    
    func getTotalStorageUsed(for reciter: Reciter) -> Int64 {
        var totalSize: Int64 = 0
        
        for surah in 1...114 {
            if isDownloaded(surah, for: reciter) {
                let url = getLocalURL(for: surah, reciter: reciter)
                if let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
                   let size = attributes[.size] as? Int64 {
                    totalSize += size
                }
            }
        }
        
        return totalSize
    }
    
    // Async version for background calculation
    func getTotalStorageUsedAsync(for reciter: Reciter) async -> Int64 {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let totalSize = self.getTotalStorageUsed(for: reciter)
                continuation.resume(returning: totalSize)
            }
        }
    }
    
    // MARK: - Private Methods
    
    func initializeReciterData(for reciter: Reciter) {
        if downloadStatus[reciter.id] == nil {
            downloadStatus[reciter.id] = [:]
            downloadProgress[reciter.id] = [:]
        }
        
        // Initialize per-reciter status
        if reciterDownloadingStatus[reciter.id] == nil {
            reciterDownloadingStatus[reciter.id] = false
        }
        if reciterProgressStatus[reciter.id] == nil {
            reciterProgressStatus[reciter.id] = 0.0
        }
        
        for surah in 1...114 {
            if downloadStatus[reciter.id]![surah] == nil {
                downloadStatus[reciter.id]![surah] = .notDownloaded
                downloadProgress[reciter.id]![surah] = 0.0
            }
        }
    }
    
    private func processDownloadQueue() {
        print("Processing download queue...")
        // Process downloads in the order they were added
        for reciterID in reciterDownloadOrder {
            guard let queue = downloadQueue[reciterID], !queue.isEmpty else {
                continue
            }
            
            guard let reciter = ReciterManager.shared.availableReciters.first(where: { $0.id == reciterID }) else {
                continue
            }
            
            // Count current downloads for this specific reciter
            let currentReciterDownloads = downloadTasks.keys.filter { $0.hasPrefix(reciterID) }.count
            
            // Check if we can start new downloads for this reciter
            let availableSlotsForReciter = maxConcurrentDownloadsPerReciter - currentReciterDownloads
            if availableSlotsForReciter <= 0 {
                continue
            }
            
            // Check global download limit
            if activeDownloads >= maxConcurrentDownloads {
                break
            }
            
            // Start new downloads
            let surahsToStart = queue.prefix(availableSlotsForReciter)
            for surahNumber in surahsToStart {
                if activeDownloads >= maxConcurrentDownloads {
                    break
                }
                
                // Double-check status before starting - start queued downloads
                let currentStatus = downloadStatus[reciterID]?[surahNumber]
                if currentStatus != .downloading && currentStatus != .downloaded {
                    downloadSurah(surahNumber, for: reciter)
                }
            }
            
            // Update the queue
            downloadQueue[reciterID]?.removeFirst(surahsToStart.count)
        }
        
        // Clean up empty queues and their order entries
        reciterDownloadOrder.removeAll { reciterID in
            let isEmpty = downloadQueue[reciterID]?.isEmpty ?? true
            if isEmpty {
                downloadQueue.removeValue(forKey: reciterID)
                return true
            }
            return false
        }
        
        updateIsDownloading()
    }
    
    private func updateIsDownloading() {
        let hasActiveDownloads = self.activeDownloads > 0
        let hasQueuedDownloads = self.downloadQueue.values.contains { !$0.isEmpty }
        
        // Use the already computed reciter downloading status instead of recalculating
        let hasDownloadingStatus = reciterDownloadingStatus.values.contains { $0 }
        
        let newIsDownloading = hasActiveDownloads || hasQueuedDownloads || hasDownloadingStatus
        
        // Only update if the state actually changed to reduce UI churn
        if self.isDownloading != newIsDownloading {
            self.isDownloading = newIsDownloading
        }
        
        // Don't update total progress here - it's handled by debounced updates
        
        print("Download Status: Active: \(self.activeDownloads), Queued: \(hasQueuedDownloads), HasDownloadingStatus: \(hasDownloadingStatus), IsDownloading: \(self.isDownloading)")
    }
    
    private func updateTotalProgress() {
        // Calculate total progress across only active downloads
        var totalProgress: Double = 0
        var activeDownloads = 0
        
        // Update per-reciter progress and downloading status
        for (reciterID, reciterProgress) in downloadProgress {
            var reciterActiveDownloads = 0
            var reciterTotalProgress: Double = 0
            var reciterDownloadedCount = 0
            
            for (surahNumber, progress) in reciterProgress {
                if let status = downloadStatus[reciterID]?[surahNumber] {
                    switch status {
                    case .downloading:
                        totalProgress += progress
                        activeDownloads += 1
                        reciterActiveDownloads += 1
                        reciterTotalProgress += progress
                    case .downloaded:
                        reciterDownloadedCount += 1
                    case .queued:
                        // Count queued downloads as active for UI purposes
                        reciterActiveDownloads += 1
                    default:
                        break
                    }
                }
            }
            
            // Update per-reciter downloading status
            let wasDownloading = reciterDownloadingStatus[reciterID] ?? false
            let isCurrentlyDownloading = reciterActiveDownloads > 0
            let hasQueuedItems = downloadQueue[reciterID]?.isEmpty == false
            
            // A reciter is downloading if they have active downloads OR queued items
            reciterDownloadingStatus[reciterID] = isCurrentlyDownloading || hasQueuedItems
            
            // If reciter finished downloading (was downloading, now not), send notification
            if wasDownloading && !isCurrentlyDownloading && !hasQueuedItems && reciterDownloadedCount == 114 {
                NotificationCenter.default.post(
                    name: Self.downloadStatusChangedNotification,
                    object: nil,
                    userInfo: [
                        "reciterID": reciterID,
                        "status": "completed",
                        "downloadedCount": reciterDownloadedCount
                    ]
                )
                print("All downloads completed for reciter: \(reciterID) (\(reciterDownloadedCount)/114)")
                
                // Clear the reciter's downloading status now that they're completely done
                reciterDownloadingStatus[reciterID] = false
                
                // Try to start downloads for other reciters
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.processDownloadQueue()
                }
            }
            
            // Update per-reciter overall progress (downloaded + active downloading)
            let reciterOverallProgress = Double(reciterDownloadedCount) / 114.0
            reciterProgressStatus[reciterID] = reciterOverallProgress
        }
        
        // Update global progress
        if activeDownloads > 0 {
            self.totalProgress = totalProgress / Double(activeDownloads)
        } else {
            self.totalProgress = 0
        }
    }
    
    // Performance optimization: debounced progress updates
    private func updateProgressDebounced(_ reciterID: String, _ surahNumber: Int, _ progress: Double) {
        // Store the progress update
        if pendingProgressUpdates[reciterID] == nil {
            pendingProgressUpdates[reciterID] = [:]
        }
        pendingProgressUpdates[reciterID]![surahNumber] = progress
        
        // Cancel existing timer
        progressUpdateTimer?.invalidate()
        
        // Schedule new timer
        progressUpdateTimer = Timer.scheduledTimer(withTimeInterval: progressUpdateInterval, repeats: false) { [weak self] _ in
            self?.flushPendingProgressUpdates()
        }
    }
    
    private func flushPendingProgressUpdates() {
        guard !pendingProgressUpdates.isEmpty else { return }
        
        // Apply all pending updates at once
        for (reciterID, updates) in pendingProgressUpdates {
            for (surahNumber, progress) in updates {
                downloadProgress[reciterID]?[surahNumber] = progress
            }
        }
        
        // Clear pending updates
        pendingProgressUpdates.removeAll()
        
        // Update total progress once
        updateTotalProgress()
    }
    
    private func saveDownloadStatus() {
        // Save download status to UserDefaults
        // Convert Int keys to String keys for UserDefaults compatibility
        let statusData = downloadStatus.compactMapValues { reciterStatus in
            return reciterStatus.compactMapValues { status -> String? in
                switch status {
                case .downloaded: return "downloaded"
                case .notDownloaded: return "notDownloaded"
                default: return nil
                }
            }.reduce(into: [String: String]()) { result, element in
                result[String(element.key)] = element.value
            }
        }
        
        UserDefaults.standard.set(statusData, forKey: "ReciterAudioDownloadStatus")
        
        // Also save resume data to UserDefaults
        saveResumeData()
        
        print("Successfully saved download status")
    }
    
    private func saveResumeData() {
        // Convert resume data to a format that can be saved to UserDefaults
        let resumeDataDict = resumeData.reduce(into: [String: Data]()) { result, element in
            result[element.key] = element.value
        }
        UserDefaults.standard.set(resumeDataDict, forKey: "ReciterAudioResumeData")
    }
    
    private func loadResumeData() {
        if let resumeDataDict = UserDefaults.standard.object(forKey: "ReciterAudioResumeData") as? [String: Data] {
            resumeData = resumeDataDict
            print("Loaded \(resumeData.count) resume data entries")
        }
    }
    
    private func loadDownloadStatus() {
        guard let statusData = UserDefaults.standard.object(forKey: "ReciterAudioDownloadStatus") as? [String: [String: String]] else {
            print("No existing download status found")
            return
        }
        
        for (reciterID, reciterData) in statusData {
            downloadStatus[reciterID] = [:]
            downloadProgress[reciterID] = [:]
            
            for (surahString, statusString) in reciterData {
                if let surah = Int(surahString) {
                    
                    // Determine reciter ID based on URL pattern
                    let urlString = ""
                    //if urlString.contains("yasser_ad-dussary") {
                    //    return ("yasser_dossary", surahNumber)
                    //} else if urlString.contains("maher_almu3aiqly") {
                    //    return ("maher_muaiqly", surahNumber)
                    //} else if urlString.contains("muhammad-ayyub") {
                    //    return ("muhammad_ayyub", surahNumber)
                    //} else if urlString.contains("hussary") {
                    //    return ("hussary", surahNumber)
                    //} else if urlString.contains("minshawi") {
                    //    return ("minshawi", surahNumber)
                    //} else if urlString.contains("/alafasy/") {
                    //    return ("alafasy", surahNumber)
                    //} else if urlString.contains("/alijabar/") {
                    //    return ("ali_jabar", surahNumber)
                    //} else if urlString.contains("/sudais/") {
                    //    return ("sudais", surahNumber)
                    //} else if urlString.contains("/naq/") {
                    //    return ("nassar_al_qatami", surahNumber)
                    //} else if urlString.contains("/juhany/") {
                    //    return ("juhany", surahNumber)
                    //} else {
                    //    return ("shaykh_ismael", surahNumber)
                    //}
                    
                    switch statusString {
                    case "downloaded":
                        // Verify file still exists
                        if let reciter = ReciterManager.shared.availableReciters.first(where: { $0.id == reciterID }) {
                            if FileManager.default.fileExists(atPath: getLocalURL(for: surah, reciter: reciter).path) {
                                downloadStatus[reciterID]![surah] = .downloaded
                                downloadProgress[reciterID]![surah] = 1.0
                            } else {
                                downloadStatus[reciterID]![surah] = .notDownloaded
                                downloadProgress[reciterID]![surah] = 0.0
                            }
                        }
                    default:
                        downloadStatus[reciterID]![surah] = .notDownloaded
                        downloadProgress[reciterID]![surah] = 0.0
                    }
                }
            }
        }
        
        print("Loaded download status")
    }
    
    // MARK: - URLSessionDownloadDelegate
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // Use the task mapping instead of URL parsing
        guard let reciterID = taskToReciterMapping[downloadTask],
              let originalURL = downloadTask.originalRequest?.url,
              let surahNumber = extractSurahNumber(from: originalURL) else {
            print("Could not identify reciter or surah number for completed download")
            return
        }
        
        guard let reciter = ReciterManager.shared.availableReciters.first(where: { $0.id == reciterID }) else {
            print("Could not find reciter with ID: \(reciterID)")
            return
        }
        
        let destinationURL = getLocalURL(for: surahNumber, reciter: reciter)
        
        do {
            // Remove existing file if it exists
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            
            // Move downloaded file to destination
            try FileManager.default.moveItem(at: location, to: destinationURL)
            
            DispatchQueue.main.async {
                self.downloadStatus[reciterID]?[surahNumber] = .downloaded
                self.downloadProgress[reciterID]?[surahNumber] = 1.0
                
                let taskKey = "\(reciterID)_\(surahNumber)"
                self.downloadTasks.removeValue(forKey: taskKey)
                self.taskToReciterMapping.removeValue(forKey: downloadTask)  // Clean up mapping
                self.retryCount.removeValue(forKey: taskKey)  // Clear retry count on success
                self.resumeData.removeValue(forKey: taskKey)  // Clear any resume data
                
                if self.activeDownloads > 0 {
                    self.activeDownloads -= 1
                } else {
                    print("Warning: activeDownloads already at 0, potential race condition")
                }
                self.saveDownloadStatus()
                
                print("Download completed for surah \(surahNumber) by \(reciter.name). Active downloads: \(self.activeDownloads)")
                
                // Notify UI of download completion
                NotificationCenter.default.post(
                    name: Self.downloadCompletedNotification,
                    object: nil,
                    userInfo: [
                        "reciterID": reciterID,
                        "surahNumber": surahNumber,
                        "reciterName": reciter.name
                    ]
                )
                
                // Notify UI of storage usage change
                NotificationCenter.default.post(
                    name: Self.storageUsageChangedNotification,
                    object: nil,
                    userInfo: ["reciterID": reciterID]
                )
                
                // Update progress tracking (this will trigger completion notifications if all done)
                self.updateTotalProgress()
                
                // Start next downloads from the queue
                self.processDownloadQueue()
                self.updateIsDownloading()
                
                // Call background completion handler if all downloads are complete
                self.callBackgroundCompletionHandlerIfNeeded()
            }
        } catch {
            DispatchQueue.main.async {
                // Check if error is due to disk space
                let nsError = error as NSError
                let downloadError: Error
                if nsError.code == NSFileWriteOutOfSpaceError || nsError.domain == NSCocoaErrorDomain && nsError.code == 640 {
                    downloadError = AudioDownloadError.insufficientStorage
                    print("Download failed - insufficient storage for surah \(surahNumber)")
                } else {
                    downloadError = error
                }
                
                self.downloadStatus[reciterID]?[surahNumber] = .failed(downloadError)
                let taskKey = "\(reciterID)_\(surahNumber)"
                self.downloadTasks.removeValue(forKey: taskKey)
                self.taskToReciterMapping.removeValue(forKey: downloadTask)  // Clean up mapping
                if self.activeDownloads > 0 {
                    self.activeDownloads -= 1
                } else {
                    print("Warning: activeDownloads already at 0, potential race condition")
                }
                
                print("Download failed for surah \(surahNumber) by \(reciter.name). Error: \(error.localizedDescription). Active downloads: \(self.activeDownloads)")
                
                // Start next downloads from the queue
                self.processDownloadQueue()
                self.updateIsDownloading()
            }
        }
    }
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        // Use the task mapping instead of URL parsing
        guard let reciterID = taskToReciterMapping[downloadTask],
              let originalURL = downloadTask.originalRequest?.url,
              let surahNumber = extractSurahNumber(from: originalURL),
              totalBytesExpectedToWrite > 0 else {
            return
        }
        
        let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        
        DispatchQueue.main.async {
            // Use debounced progress updates to reduce UI lag
            self.updateProgressDebounced(reciterID, surahNumber, progress)
        }
    }
    
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error,
              let downloadTask = task as? URLSessionDownloadTask,
              let reciterID = taskToReciterMapping[downloadTask],
              let originalURL = task.originalRequest?.url,
              let surahNumber = extractSurahNumber(from: originalURL) else {
            return
        }
        
        let taskKey = "\(reciterID)_\(surahNumber)"
        let currentRetryCount = retryCount[taskKey] ?? 0
        
        // Clean up mapping for this task
        taskToReciterMapping.removeValue(forKey: downloadTask)
        
        // Try to extract resume data from error
        if let nsError = error as NSError?,
           let resumeData = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            self.resumeData[taskKey] = resumeData
            print("Saved resume data from error for surah \(surahNumber)")
        }
        
        // Check if we should retry based on error type and retry count
        if shouldRetryDownload(error: error, retryCount: currentRetryCount) {
            print("Download failed for surah \(surahNumber) (attempt \(currentRetryCount + 1)/\(maxRetryAttempts)). Retrying... Error: \(error.localizedDescription)")
            
            // Increment retry count
            retryCount[taskKey] = currentRetryCount + 1
            
            // Update UI to show retrying status
            DispatchQueue.main.async {
                self.downloadStatus[reciterID]?[surahNumber] = .retrying(currentRetryCount + 1)
                self.downloadProgress[reciterID]?[surahNumber] = 0.0
                if self.activeDownloads > 0 {
                    self.activeDownloads -= 1
                } else {
                    print("Warning: activeDownloads already at 0, potential race condition")
                }
                self.updateIsDownloading()
            }
            
            // Add a delay before retrying (exponential backoff)
            let delay = Double(currentRetryCount + 1) * 2.0  // 2, 4, 6 seconds
            
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                // Retry the download
                if let reciter = ReciterManager.shared.availableReciters.first(where: { $0.id == reciterID }) {
                    self.downloadSurah(surahNumber, for: reciter)
                }
            }
        } else {
            // Max retries reached or non-retryable error
            print("Download permanently failed for surah \(surahNumber) after \(currentRetryCount) retries. Error: \(error.localizedDescription)")
            
            DispatchQueue.main.async {
                self.downloadStatus[reciterID]?[surahNumber] = .failed(AudioDownloadError.networkError(error.localizedDescription))
                self.downloadTasks.removeValue(forKey: taskKey)
                self.retryCount.removeValue(forKey: taskKey)
                if self.activeDownloads > 0 {
                    self.activeDownloads -= 1
                } else {
                    print("Warning: activeDownloads already at 0, potential race condition")
                }
                
                // Try to continue with next downloads
                self.processDownloadQueue()
                self.updateIsDownloading()
            }
        }
    }
    
    private func extractSurahNumber(from url: URL) -> Int? {
        let path = url.path
        let components = path.components(separatedBy: "/")
        
        guard let filename = components.last else { return nil }
        let nameWithoutExtension = filename.replacingOccurrences(of: ".mp3", with: "")
        
        let numberPattern = "\\d+"
        if let regex = try? NSRegularExpression(pattern: numberPattern),
           let match = regex.firstMatch(in: nameWithoutExtension, range: NSRange(nameWithoutExtension.startIndex..., in: nameWithoutExtension)),
           let range = Range(match.range, in: nameWithoutExtension) {
            let numberString = String(nameWithoutExtension[range])
            return Int(numberString)
        }
        
        return nil
    }
    
    private func parseTaskURL(_ url: URL) -> (reciterID: String, surahNumber: Int)? {
        // This method is now deprecated in favor of taskToReciterMapping
        // Keeping it for backward compatibility if needed
        guard let surahNumber = extractSurahNumber(from: url) else { return nil }
        
        // Determine reciter ID based on URL pattern
        let urlString = url.absoluteString
        if urlString.contains("yasser_ad-dussary") {
            return ("yasser_dossary", surahNumber)
        } else if urlString.contains("maher_almu3aiqly") {
            return ("maher_muaiqly", surahNumber)
        } else if urlString.contains("muhammad-ayyub") {
            return ("muhammad_ayyub", surahNumber)
        } else if urlString.contains("hussary") {
            return ("hussary", surahNumber)
        } else if urlString.contains("minshawi") {
            return ("minshawi", surahNumber)
        } else if urlString.contains("/alafasy/") {
            return ("alafasy", surahNumber)
        } else if urlString.contains("/alijabar/") {
            return ("ali_jabar", surahNumber)
        } else if urlString.contains("/sudais/") {
            return ("sudais", surahNumber)
        } else if urlString.contains("/naq/") {
            return ("nassar_al_qatami", surahNumber)
        } else if urlString.contains("/juhany/") {
            return ("juhany", surahNumber)
        } else {
            return ("shaykh_ismael", surahNumber)
        }
    }
    
    /// Check if a specific reciter has any active downloads
    func isReciterDownloading(_ reciterID: String) -> Bool {
        return reciterDownloadingStatus[reciterID] ?? false
    }
    
    /// Get download progress for a specific reciter (downloaded count / 114)
    func getReciterProgress(_ reciterID: String) -> Double {
        return reciterProgressStatus[reciterID] ?? 0.0
    }
    
    /// Check if a reciter has queued downloads
    func hasQueuedDownloads(_ reciterID: String) -> Bool {
        return downloadQueue[reciterID]?.isEmpty == false
    }
    
    /// Cancel all downloads for a specific reciter
    func cancelDownloadsForReciter(_ reciterID: String) {
        print(" Canceling downloads for reciter: \(reciterID)")
        
        // Find and cancel all download tasks for this reciter
        let reciterTasks = downloadTasks.filter { $0.key.hasPrefix(reciterID) }
        for (taskKey, task) in reciterTasks {
            print(" Canceling task: \(taskKey)")
            task.cancel()
        }
        
        DispatchQueue.main.async {
            // Update status for all downloading and queued surahs of this reciter
            if var reciterStatus = self.downloadStatus[reciterID] {
                for (surahNumber, status) in reciterStatus {
                    if case .downloading = status {
                        reciterStatus[surahNumber] = .notDownloaded
                        self.downloadProgress[reciterID]?[surahNumber] = 0
                    } else if case .queued = status {
                        reciterStatus[surahNumber] = .notDownloaded
                        self.downloadProgress[reciterID]?[surahNumber] = 0
                    }
                }
                self.downloadStatus[reciterID] = reciterStatus
            }
            
            // Remove canceled tasks and update active downloads counter
            let canceledTaskCount = reciterTasks.count
            for (taskKey, task) in reciterTasks {
                self.downloadTasks.removeValue(forKey: taskKey)
                self.taskToReciterMapping.removeValue(forKey: task)  // Clean up mapping
                self.retryCount.removeValue(forKey: taskKey)  // Clean up retry counts
            }
            self.activeDownloads = max(0, self.activeDownloads - canceledTaskCount)
            
            // Clear queue for this reciter and remove from order
            self.downloadQueue.removeValue(forKey: reciterID)
            self.reciterDownloadOrder.removeAll { $0 == reciterID }
            
            // Clear per-reciter status
            self.reciterDownloadingStatus[reciterID] = false
            
            // Update download state and try to start other reciter downloads
            self.updateIsDownloading()
            
            // Process queue to potentially start other reciters
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.processDownloadQueue()
            }
            
            print(" Canceled \(canceledTaskCount) downloads for \(reciterID). Active downloads: \(self.activeDownloads)")
        }
    }
    
    func deleteAllDownloads(for reciter: Reciter) {
        // Efficiently delete all downloads for a specific reciter
        DispatchQueue.global(qos: .background).async {
            let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let audioDirectory = documentsPath.appendingPathComponent("QuranAudio").appendingPathComponent(reciter.id)
            
            try? FileManager.default.removeItem(at: audioDirectory)
            
            DispatchQueue.main.async {
                self.downloadStatus[reciter.id] = [:]
                self.downloadProgress[reciter.id] = [:]
                
                // Clean up retry counts for this reciter
                let keysToRemove = self.retryCount.keys.filter { $0.hasPrefix(reciter.id) }
                for key in keysToRemove {
                    self.retryCount.removeValue(forKey: key)
                }
                
                // Clear per-reciter status
                self.reciterDownloadingStatus[reciter.id] = false
                self.reciterProgressStatus[reciter.id] = 0.0
                
                self.initializeReciterData(for: reciter)
                self.saveDownloadStatus()
                self.updateIsDownloading()
                
                // Notify UI of storage usage change
                NotificationCenter.default.post(
                    name: Self.storageUsageChangedNotification,
                    object: nil,
                    userInfo: ["reciterID": reciter.id]
                )
                
                print("Deleted all downloads for \(reciter.name)")
            }
        }
    }
    
    /// Enhanced Error Handling Functions
    
    /// Checks available disk space before starting downloads
    private func checkAvailableDiskSpace() -> (available: Int64, total: Int64)? {
        guard let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        
        do {
            let resourceValues = try documentsPath.resourceValues(forKeys: [
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeTotalCapacityKey
            ])
            
            let available = Int64(resourceValues.volumeAvailableCapacityForImportantUsage ?? 0)
            let total = Int64(resourceValues.volumeTotalCapacity ?? 0)
            
            return (available: available, total: total)
        } catch {
            print("Error checking disk space: \(error)")
            return nil
        }
    }
    
    /// Enhanced retry logic with better error categorization
    private func shouldRetryDownload(error: Error, retryCount: Int) -> Bool {
        // Don't retry if we've reached max attempts
        guard retryCount < maxRetryAttempts else { return false }
        
        // Check if error is retryable using existing logic
        if let nsError = error as NSError? {
            switch nsError.code {
            case NSURLErrorTimedOut,
                 NSURLErrorCannotFindHost,
                 NSURLErrorCannotConnectToHost,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorNotConnectedToInternet:
                return true
            default:
                return false
            }
        }
        return false
    }
    
    /// Format bytes for human-readable display
    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
    
    // MARK: - URLSessionDelegate
    
    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        print("Background URL session finished all events")
        
        // Call the background completion handler
        callBackgroundCompletionHandlerIfNeeded()
    }
    
    func urlSession(_ session: URLSession, didBecomeInvalidWithError error: Error?) {
        if let error = error {
            print("URL session became invalid with error: \(error.localizedDescription)")
        } else {
            print("URL session gracefully invalidated")
        }
        
        // Clean up any remaining resources
        DispatchQueue.main.async {
            self.downloadTasks.removeAll()
            self.taskToReciterMapping.removeAll()
            self.resumeData.removeAll()
            self.activeDownloads = 0
            self.updateIsDownloading()
        }
    }
}