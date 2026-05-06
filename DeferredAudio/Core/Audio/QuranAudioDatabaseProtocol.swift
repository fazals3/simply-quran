import Foundation

struct SurahInfo {
    let surahNumber: Int
    let audioUrl: String
    let verses: [VerseInfo]
}

struct VerseInfo {
    let ayahNumber: Int
    let startTime: Int
}

protocol QuranAudioDatabaseProtocol {
    func getSurahInfo(surahNumber: Int) -> SurahInfo?
    func getVerseStartTime(surahNumber: Int, ayahNumber: Int) -> TimeInterval?
    func getCurrentAyah(surahNumber: Int, currentTime: TimeInterval) -> Int?
    func getAllSurahs() -> [SurahInfo]
}

enum VerseTimestamp {
    case perAyah(startTime: TimeInterval)
    case perWord(words: [WordTimestamp])
    case none
    
    var startTime: TimeInterval {
        switch self {
        case .perAyah(let time):
            return time
        case .perWord(let words):
            return words.first?.startTime ?? 0
        case .none:
            return 0
        }
    }
}

struct WordTimestamp {
    let word: String
    let startTime: TimeInterval
    let endTime: TimeInterval
}

// Extended SurahInfo to support different timestamp types
extension SurahInfo {
    var reciterID: String {
        // For now, all surahs are from Shaykh Ismael
        return "shaykh_ismael"
    }
}