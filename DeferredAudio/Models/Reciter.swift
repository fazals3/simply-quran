import Foundation

struct Reciter {
    let id: String
    let name: String
    let description: String
    let timestampType: TimestampType
    let isActive: Bool
    
    enum TimestampType {
        case perAyah
        case perWord
        case none
    }
    
    var imageName: String {
        switch id {
        case "shaykh_ismael":
            return "ShaykhIsmael<3"
        case "yasser_dossary":
            return "YassarDossary"
        case "maher_muaiqly":
            return "MaherMuaiqly"
        case "muhammad_ayyub":
            return "MohammadAyyub"
        case "hussary":
            return "Hussary"
        case "minshawi":
            return "Minshawi"
        case "alafasy":
            return "Alafasy"
        case "ali_jabar":
            return "Ali Jabar"
        case "sudais":
            return "Sudais"
        case "nassar_al_qatami":
            return "Nassar Al Qatami"
        case "juhany":
            return "Juhany"
        case "bandar_baleela":
            return "Baleela"
        case "abdulrahman_aloosi":
            return "Ossi"
        case "abdurrashid_sufi":
            return "Sufi"
        default:
            return "ShaykhIsmael<3"
        }
    }
}

extension Reciter: Equatable {
    static func == (lhs: Reciter, rhs: Reciter) -> Bool {
        lhs.id == rhs.id
    }
}

class ReciterManager: ObservableObject {
    static let shared = ReciterManager()
    @Published var currentReciter: Reciter?
    @Published var availableReciters: [Reciter] = []
    
    private let userDefaults = UserDefaults.standard
    private let currentReciterKey = "CurrentReciterID"
    
    private init() {
        loadAvailableReciters()
        loadCurrentReciter()
    }
    
    private func loadAvailableReciters() {
        availableReciters = [
            Reciter(
                id: "shaykh_ismael",
                name: "Shaykh Ismael Essa",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "yasser_dossary",
                name: "Yasser Ad-Dussary",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "maher_muaiqly",
                name: "Maher Al-Muaiqly",
                description: "Imam of Masjid Al-Haram",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "muhammad_ayyub",
                name: "Muhammad Ayyub",
                description: "Former Imam of Masjid An-Nabawi",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "hussary",
                name: "Mahmoud Khalil Al-Hussary",
                description: "Master of Quranic Recitation",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "minshawi",
                name: "Mohamed Siddiq El-Minshawi",
                description: "Master of Tajweed",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "alafasy",
                name: "Mishary Rashid Alafasy",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "ali_jabar",
                name: "Ali Jabar",
                description: "Imam of Masjid An-Nabawi",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "sudais",
                name: "Abdul Rahman As-Sudais",
                description: "Imam of Masjid Al-Haram",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "nassar_al_qatami",
                name: "Nassar Al Qatami",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "juhany",
                name: "Abdullah Al-Juhany",
                description: "Imam of Masjid Al-Haram",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "bandar_baleela",
                name: "Bandar Baleela",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "abdulrahman_aloosi",
                name: "Abdul Rahman Al-Ossi",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            ),
            Reciter(
                id: "abdurrashid_sufi",
                name: "Abdur Rashid Sufi",
                description: "Renowned Qari",
                timestampType: .perAyah,
                isActive: true
            )
        ]
    }
    
    private func loadCurrentReciter() {
        let savedReciterID = userDefaults.string(forKey: currentReciterKey) ?? "shaykh_ismael"
        currentReciter = availableReciters.first { $0.id == savedReciterID } ?? availableReciters.first
    }
    
    func selectReciter(_ reciter: Reciter) {
        currentReciter = reciter
        userDefaults.set(reciter.id, forKey: currentReciterKey)
        
        // Notify other components about reciter change
        NotificationCenter.default.post(name: .reciterChanged, object: reciter)
    }
    
    func getDatabaseManager(for reciter: Reciter? = nil) -> QuranAudioDatabaseProtocol {
        let selectedReciter = reciter ?? currentReciter ?? availableReciters.first!
        
        // Use the new AudioDatabase with reciter-specific proxy
        return AudioDatabase.shared.createReciterSpecificInstance(reciterID: selectedReciter.id)
    }
}

extension Notification.Name {
    static let reciterChanged = Notification.Name("ReciterChanged")
}