import Foundation
import Combine

class ReciterPlaybackManager: ObservableObject {
    static let shared = ReciterPlaybackManager()
    
    @Published private(set) var playbackStats: [String: TimeInterval]
    
    private let playbackStatsKey = "reciterPlaybackStats"
    private var cancellable: AnyCancellable?
    
    private init() {
        self.playbackStats = Self.loadPlaybackStats()
        
        // Use Combine's `debounce` to throttle save operations.
        // This will save the stats at most once every 15 seconds, and only when data has changed.
        // The operation is performed on a background queue to avoid any main thread blocking.
        cancellable = $playbackStats
            .debounce(for: .seconds(15), scheduler: DispatchQueue.global(qos: .background))
            .sink { stats in
                UserDefaults.standard.set(stats, forKey: "reciterPlaybackStats")
                print("ReciterPlaybackManager: Playback stats saved.")
            }
    }
    
    func addPlaybackTime(_ time: TimeInterval, for reciterId: String) {
        DispatchQueue.main.async {
            self.playbackStats[reciterId, default: 0] += time
        }
    }
    
    func getSortedReciters(reciters: [Reciter]) -> [Reciter] {
        reciters.sorted {
            let playbackTime1 = playbackStats[$0.id] ?? 0
            let playbackTime2 = playbackStats[$1.id] ?? 0
            
            // Prioritize reciters with any playback time
            if playbackTime1 > 0 && playbackTime2 == 0 {
                return true
            } else if playbackTime1 == 0 && playbackTime2 > 0 {
                return false
            }
            
            // If both have playback time, sort by who has more
            if playbackTime1 != playbackTime2 {
                return playbackTime1 > playbackTime2
            }
            
            // If playback times are equal (or both zero), maintain original order or sort by name
            return $0.name < $1.name
        }
    }
    
    private static func loadPlaybackStats() -> [String: TimeInterval] {
        UserDefaults.standard.dictionary(forKey: "reciterPlaybackStats") as? [String: TimeInterval] ?? [:]
    }
    
    private func savePlaybackStats() {
        UserDefaults.standard.set(playbackStats, forKey: "reciterPlaybackStats")
    }
    
    func getFormattedPlaybackTime(for reciterId: String) -> String {
        guard let time = playbackStats[reciterId], time > 0 else {
            return "Not played yet"
        }
        
        let totalSeconds = Int(time)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else if minutes > 0 {
            return "\(minutes)m"
        } else {
            return "<1m"
        }
    }
}