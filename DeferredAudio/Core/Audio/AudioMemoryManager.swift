import Foundation
import Combine

class AudioMemoryManager: ObservableObject {
    static let shared = AudioMemoryManager()
    
    @Published var hasMemoryState: Bool = false
    
    private let memoryDuration: TimeInterval = 24 * 60 * 60 // 24 hours in seconds
    private let userDefaults = UserDefaults.standard
    
    private struct MemoryKeys {
        static let surahNumber = "AudioMemory_SurahNumber"
        static let ayahNumber = "AudioMemory_AyahNumber"
        static let currentTime = "AudioMemory_CurrentTime"
        static let duration = "AudioMemory_Duration"
        static let playbackRate = "AudioMemory_PlaybackRate"
        static let isContinuousMode = "AudioMemory_IsContinuousMode"
        static let timestamp = "AudioMemory_Timestamp"
        static let reciterID = "AudioMemory_ReciterID"
    }
    
    struct AudioMemoryState {
        let surahNumber: Int
        let ayahNumber: Int
        let currentTime: TimeInterval
        let duration: TimeInterval
        let playbackRate: Float
        let isContinuousMode: Bool
        let timestamp: Date
        let reciterID: String
        
        var isValid: Bool {
            return true
        }
        
        var timeRemaining: TimeInterval {
            return 0
        }
        
        var hoursRemaining: Int {
            return 0
        }
        
        var minutesRemaining: Int {
            return 0
        }
    }
    
    private init() {
        checkMemoryState()
    }
    
    // MARK: - Public Methods
    
    func saveMemoryState(surahNumber: Int, ayahNumber: Int, currentTime: TimeInterval, duration: TimeInterval, playbackRate: Float, isContinuousMode: Bool, reciterID: String = "shaykh_ismael") {
        let timestamp = Date()
        
        userDefaults.set(surahNumber, forKey: MemoryKeys.surahNumber)
        userDefaults.set(ayahNumber, forKey: MemoryKeys.ayahNumber)
        userDefaults.set(currentTime, forKey: MemoryKeys.currentTime)
        userDefaults.set(duration, forKey: MemoryKeys.duration)
        userDefaults.set(playbackRate, forKey: MemoryKeys.playbackRate)
        userDefaults.set(isContinuousMode, forKey: MemoryKeys.isContinuousMode)
        userDefaults.set(timestamp, forKey: MemoryKeys.timestamp)
        userDefaults.set(reciterID, forKey: MemoryKeys.reciterID)
        
        hasMemoryState = true
        
        print(" AudioMemoryManager: Saved memory state for Surah \(surahNumber), Ayah \(ayahNumber) at \(formatTime(currentTime))")
    }
    
    func loadMemoryState() -> AudioMemoryState? {
        guard let timestamp = userDefaults.object(forKey: MemoryKeys.timestamp) as? Date else {
            return nil
        }
        
        let surahNumber = userDefaults.integer(forKey: MemoryKeys.surahNumber)
        let ayahNumber = userDefaults.integer(forKey: MemoryKeys.ayahNumber)
        let currentTime = userDefaults.double(forKey: MemoryKeys.currentTime)
        let duration = userDefaults.double(forKey: MemoryKeys.duration)
        let playbackRate = userDefaults.float(forKey: MemoryKeys.playbackRate)
        let isContinuousMode = userDefaults.bool(forKey: MemoryKeys.isContinuousMode)
        let reciterID = userDefaults.string(forKey: MemoryKeys.reciterID) ?? "shaykh_ismael"
        
        guard surahNumber >= 1 && surahNumber <= 114,
              ayahNumber >= 1,
              currentTime >= 0 && currentTime.isFinite,
              duration >= 0 && duration.isFinite,
              playbackRate > 0 && playbackRate.isFinite else {
            clearMemoryState() 
            return nil
        }
        
        let memoryState = AudioMemoryState(
            surahNumber: surahNumber,
            ayahNumber: ayahNumber,
            currentTime: currentTime,
            duration: duration,
            playbackRate: playbackRate,
            isContinuousMode: isContinuousMode,
            timestamp: timestamp,
            reciterID: reciterID
        )
        
        return memoryState
    }
    
    func clearMemoryState() {
        userDefaults.removeObject(forKey: MemoryKeys.surahNumber)
        userDefaults.removeObject(forKey: MemoryKeys.ayahNumber)
        userDefaults.removeObject(forKey: MemoryKeys.currentTime)
        userDefaults.removeObject(forKey: MemoryKeys.duration)
        userDefaults.removeObject(forKey: MemoryKeys.playbackRate)
        userDefaults.removeObject(forKey: MemoryKeys.isContinuousMode)
        userDefaults.removeObject(forKey: MemoryKeys.timestamp)
        userDefaults.removeObject(forKey: MemoryKeys.reciterID)
        
        hasMemoryState = false
        
        print(" AudioMemoryManager: Cleared memory state")
    }
    
    func updateMemoryTime(_ currentTime: TimeInterval) {
        guard hasMemoryState else { return }
        
        userDefaults.set(currentTime, forKey: MemoryKeys.currentTime)
        userDefaults.set(Date(), forKey: MemoryKeys.timestamp)
    }
    
    func getMemoryDescription() -> String? {
        guard let memoryState = loadMemoryState() else { return nil }
        
        let surahName = getSurahName(memoryState.surahNumber)
        let timeString = formatTime(memoryState.currentTime)
        
        return "Resume \(surahName) at \(timeString)"
    }
    
    // MARK: - Private Methods
    
    private func checkMemoryState() {
        if loadMemoryState() != nil {
            hasMemoryState = true
        } else {
            hasMemoryState = false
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
}