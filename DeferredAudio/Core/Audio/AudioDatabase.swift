import Foundation
import SQLite3

class AudioDatabase: QuranAudioDatabaseProtocol {
    static let shared = AudioDatabase()
    
    private var db: OpaquePointer?
    private let dbQueue = DispatchQueue(label: "io.fazal.simplyquran.audio.database", qos: .userInitiated)
    
    // Database configuration
    private struct DatabaseConfig: Sendable {
        let fileName: String
        let reciterID: String
        let hasUnifiedSchema: Bool
    }
    
    // Map reciter IDs to their database files (legacy mode)
    private let reciterDatabaseMap: [String: DatabaseConfig] = [
        "shaykh_ismael": DatabaseConfig(fileName: "complete", reciterID: "shaykh_ismael", hasUnifiedSchema: false),
        "yasser_dossary": DatabaseConfig(fileName: "dossary", reciterID: "yasser_dossary", hasUnifiedSchema: false),
        "maher_muaiqly": DatabaseConfig(fileName: "muaiqly", reciterID: "maher_muaiqly", hasUnifiedSchema: false),
        "muhammad_ayyub": DatabaseConfig(fileName: "muhammad_ayyub", reciterID: "muhammad_ayyub", hasUnifiedSchema: false),
        "hussary": DatabaseConfig(fileName: "hussary", reciterID: "hussary", hasUnifiedSchema: false),
        "minshawi": DatabaseConfig(fileName: "minshawi", reciterID: "minshawi", hasUnifiedSchema: false),
        "alafasy": DatabaseConfig(fileName: "alafasy", reciterID: "alafasy", hasUnifiedSchema: false),
        "ali_jabar": DatabaseConfig(fileName: "alijabar", reciterID: "ali_jabar", hasUnifiedSchema: false),
        "sudais": DatabaseConfig(fileName: "sudais", reciterID: "sudais", hasUnifiedSchema: false),
        "nassar_al_qatami": DatabaseConfig(fileName: "naq", reciterID: "nassar_al_qatami", hasUnifiedSchema: false),
        "juhany": DatabaseConfig(fileName: "juhany", reciterID: "juhany", hasUnifiedSchema: false),
        "bandar_baleela": DatabaseConfig(fileName: "bandar_baleela", reciterID: "bandar_baleela", hasUnifiedSchema: true),
        "abdulrahman_aloosi": DatabaseConfig(fileName: "abdulrahman_aloosi", reciterID: "abdulrahman_aloosi", hasUnifiedSchema: true),
        "abdurrashid_sufi": DatabaseConfig(fileName: "abdurrashid_sufi", reciterID: "abdurrashid_sufi", hasUnifiedSchema: true)
    ]
    
    // Connection pool for multiple databases (legacy mode)
    private var connectionPool: [String: OpaquePointer?] = [:]
    
    // Unified database mode
    private var unifiedDb: OpaquePointer?
    private var useUnifiedDatabase: Bool = false
    
    // Cache for frequently accessed data
    private var surahInfoCache: [String: SurahInfo] = [:]
    private var verseTimeCache: [String: TimeInterval] = [:]
    
    // Cache invalidation timer
    private var cacheCleanupTimer: Timer?
    
    // Current reciter context
    private var currentReciterID: String = "shaykh_ismael"
    
    private init() {
        setupCacheCleanup()
        checkForUnifiedDatabase()
    }
    
    deinit {
        closeAllConnections()
        if let unifiedDb = unifiedDb {
            sqlite3_close(unifiedDb)
        }
        cacheCleanupTimer?.invalidate()
    }
    
    // MARK: - Public Interface
    
    func setReciterContext(_ reciterID: String) {
        currentReciterID = reciterID
    }
    
    func getCurrentReciterID() -> String {
        return currentReciterID
    }
    
    // MARK: - QuranAudioDatabaseProtocol Implementation
    
    func getSurahInfo(surahNumber: Int) -> SurahInfo? {
        return getSurahInfo(surahNumber: surahNumber, reciterID: currentReciterID)
    }
    
    func getVerseStartTime(surahNumber: Int, ayahNumber: Int) -> TimeInterval? {
        return getVerseStartTime(surahNumber: surahNumber, ayahNumber: ayahNumber, reciterID: currentReciterID)
    }
    
    func getCurrentAyah(surahNumber: Int, currentTime: TimeInterval) -> Int? {
        return getCurrentAyah(surahNumber: surahNumber, currentTime: currentTime, reciterID: currentReciterID)
    }
    
    func getAllSurahs() -> [SurahInfo] {
        return getAllSurahs(reciterID: currentReciterID)
    }
    
    // MARK: - Enhanced Methods with Reciter Support
    
    func getSurahInfo(surahNumber: Int, reciterID: String) -> SurahInfo? {
        let cacheKey = "\(reciterID)_surah_\(surahNumber)"
        
        // Check cache first
        if let cachedInfo = surahInfoCache[cacheKey] {
            return cachedInfo
        }
        
        // Use async operation for better performance
        return dbQueue.sync {
            if self.useUnifiedDatabase {
                return self.getSurahInfoFromUnifiedDatabase(surahNumber: surahNumber, reciterID: reciterID, cacheKey: cacheKey)
            } else {
                return self.getSurahInfoFromLegacyDatabase(surahNumber: surahNumber, reciterID: reciterID, cacheKey: cacheKey)
            }
        }
    }
    
    func getSurahInfoAsync(surahNumber: Int, reciterID: String) async -> SurahInfo? {
        let cacheKey = "\(reciterID)_surah_\(surahNumber)"
        
        // Check cache first - access on main actor
        if let cachedInfo = await MainActor.run(
            body: { self.surahInfoCache[cacheKey]
            }) {
            return cachedInfo
        }
        
        return await withCheckedContinuation { [weak self] continuation in
            guard let self else {
                continuation.resume(returning: nil)
                return
            }
            self.dbQueue.async { @Sendable [weak self] in
                guard let strongSelf = self else {
                    continuation.resume(returning: nil)
                    return
                }
                Task { @MainActor in
                    let result: SurahInfo?
                    if strongSelf.useUnifiedDatabase {
                        result = strongSelf.getSurahInfoFromUnifiedDatabase(surahNumber: surahNumber, reciterID: reciterID, cacheKey: cacheKey)
                    } else {
                        result = strongSelf.getSurahInfoFromLegacyDatabase(surahNumber: surahNumber, reciterID: reciterID, cacheKey: cacheKey)
                    }
                    continuation.resume(returning: result)
                }
            }
        }
    }
    
    private func getSurahInfoFromUnifiedDatabase(surahNumber: Int, reciterID: String, cacheKey: String) -> SurahInfo? {
        guard let db = self.getUnifiedDatabase() else {
            print("❌ AudioDatabase: Unified database not available")
            return nil
        }
        
        let versesTableName = "verses_\(reciterID)"
        let audioTableName = "surah_audio_\(reciterID)"
        
        // First, get the audio URL from the surah audio table
        let audioQuery = "SELECT audio_url FROM \(audioTableName) WHERE surah_number = ?"
        var audioStmt: OpaquePointer?
        var audioUrl: String?
        
        if sqlite3_prepare_v2(db, audioQuery, -1, &audioStmt, nil) == SQLITE_OK {
            sqlite3_bind_int(audioStmt, 1, Int32(surahNumber))
            if sqlite3_step(audioStmt) == SQLITE_ROW {
                if let textPointer = sqlite3_column_text(audioStmt, 0) {
                    audioUrl = String(cString: textPointer)
                }
            }
            sqlite3_finalize(audioStmt)
        }
        
        guard let url = audioUrl else {
            print("❌ AudioDatabase: No audio URL found for surah \(surahNumber) and reciter \(reciterID)")
            return nil
        }
        
        // Now get the verses with timing information
        let versesQuery = "SELECT surah_number, ayah_number, start_time FROM \(versesTableName) WHERE surah_number = ? ORDER BY ayah_number"
        var versesStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, versesQuery, -1, &versesStmt, nil) == SQLITE_OK else {
            print("❌ AudioDatabase: Failed to prepare unified verses statement for reciter \(reciterID)")
            return nil
        }
        
        sqlite3_bind_int(versesStmt, 1, Int32(surahNumber))
        
        var verses: [VerseInfo] = []
        
        while sqlite3_step(versesStmt) == SQLITE_ROW {
            let ayahNumber = Int(sqlite3_column_int(versesStmt, 1))
            let startTime = Int(sqlite3_column_int(versesStmt, 2))
            
            verses.append(VerseInfo(ayahNumber: ayahNumber, startTime: startTime))
        }
        
        sqlite3_finalize(versesStmt)
        
        let surahInfo = SurahInfo(surahNumber: surahNumber, audioUrl: url, verses: verses)
        
        // Cache the result
        Task { @MainActor in
            self.surahInfoCache[cacheKey] = surahInfo
        }
        
        return surahInfo
    }
    
    private func getSurahInfoFromLegacyDatabase(surahNumber: Int, reciterID: String, cacheKey: String) -> SurahInfo? {
        guard let db = self.getConnection(for: reciterID) else {
            print("❌ AudioDatabase: Database not available for reciter \(reciterID)")
            return nil
        }
        
        let query = "SELECT surah_number, ayah_number, audio_url, start_time FROM verses WHERE surah_number = ? ORDER BY ayah_number"
        
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
            print("❌ AudioDatabase: Failed to prepare statement for reciter \(reciterID)")
            return nil
        }
        
        sqlite3_bind_int(stmt, 1, Int32(surahNumber))
        
        var audioUrl: String?
        var verses: [VerseInfo] = []
        
        while sqlite3_step(stmt) == SQLITE_ROW {
            let ayahNumber = Int(sqlite3_column_int(stmt, 1))
            let startTime = Int(sqlite3_column_int(stmt, 3))
            
            if audioUrl == nil {
                if let textPointer = sqlite3_column_text(stmt, 2) {
                    audioUrl = String(cString: textPointer)
                }
            }
            
            verses.append(VerseInfo(ayahNumber: ayahNumber, startTime: startTime))
        }
        
        sqlite3_finalize(stmt)
        
        guard let url = audioUrl else { return nil }
        
        let surahInfo = SurahInfo(surahNumber: surahNumber, audioUrl: url, verses: verses)
        
        // Cache the result
        Task { @MainActor in
            self.surahInfoCache[cacheKey] = surahInfo
        }
        
        return surahInfo
    }
    
    func getVerseStartTime(surahNumber: Int, ayahNumber: Int, reciterID: String) -> TimeInterval? {
        let cacheKey = "\(reciterID)_verse_\(surahNumber)_\(ayahNumber)"
        
        // Check cache first
        if let cachedTime = verseTimeCache[cacheKey] {
            return cachedTime
        }
        
        return dbQueue.sync {
            if self.useUnifiedDatabase {
                guard let db = self.getUnifiedDatabase() else { return nil }
                
                let tableName = "verses_\(reciterID)"
                let query = "SELECT start_time FROM \(tableName) WHERE surah_number = ? AND ayah_number = ?"
                
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
                    return nil
                }
                
                sqlite3_bind_int(stmt, 1, Int32(surahNumber))
                sqlite3_bind_int(stmt, 2, Int32(ayahNumber))
                
                var startTime: TimeInterval?
                if sqlite3_step(stmt) == SQLITE_ROW {
                    startTime = TimeInterval(sqlite3_column_int(stmt, 0)) / 1000.0
                    
                    // Cache the result
                    if let time = startTime {
                        Task { @MainActor in
                            self.verseTimeCache[cacheKey] = time
                        }
                    }
                }
                
                sqlite3_finalize(stmt)
                return startTime
            } else {
                guard let db = self.getConnection(for: reciterID) else { return nil }
                
                let query = "SELECT start_time FROM verses WHERE surah_number = ? AND ayah_number = ?"
                
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
                    return nil
                }
                
                sqlite3_bind_int(stmt, 1, Int32(surahNumber))
                sqlite3_bind_int(stmt, 2, Int32(ayahNumber))
                
                var startTime: TimeInterval?
                if sqlite3_step(stmt) == SQLITE_ROW {
                    startTime = TimeInterval(sqlite3_column_int(stmt, 0)) / 1000.0
                    
                    // Cache the result
                    if let time = startTime {
                        Task { @MainActor in
                            self.verseTimeCache[cacheKey] = time
                        }
                    }
                }
                
                sqlite3_finalize(stmt)
                return startTime
            }
        }
    }
    
    func getCurrentAyah(surahNumber: Int, currentTime: TimeInterval, reciterID: String) -> Int? {
        return dbQueue.sync {
            let currentTimeMs = Int(currentTime * 1000)
            
            if self.useUnifiedDatabase {
                guard let db = self.getUnifiedDatabase() else { return nil }
                
                let tableName = "verses_\(reciterID)"
                let query = """
                    SELECT ayah_number FROM \(tableName) 
                    WHERE surah_number = ? AND start_time <= ? 
                    ORDER BY start_time DESC 
                    LIMIT 1
                """
                
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
                    return nil
                }
                
                sqlite3_bind_int(stmt, 1, Int32(surahNumber))
                sqlite3_bind_int(stmt, 2, Int32(currentTimeMs))
                
                var ayahNumber: Int?
                if sqlite3_step(stmt) == SQLITE_ROW {
                    ayahNumber = Int(sqlite3_column_int(stmt, 0))
                }
                
                sqlite3_finalize(stmt)
                return ayahNumber
            } else {
                guard let db = self.getConnection(for: reciterID) else { return nil }
                
                let query = """
                    SELECT ayah_number FROM verses 
                    WHERE surah_number = ? AND start_time <= ? 
                    ORDER BY start_time DESC 
                    LIMIT 1
                """
                
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
                    return nil
                }
                
                sqlite3_bind_int(stmt, 1, Int32(surahNumber))
                sqlite3_bind_int(stmt, 2, Int32(currentTimeMs))
                
                var ayahNumber: Int?
                if sqlite3_step(stmt) == SQLITE_ROW {
                    ayahNumber = Int(sqlite3_column_int(stmt, 0))
                }
                
                sqlite3_finalize(stmt)
                return ayahNumber
            }
        }
    }
    
    func getAllSurahs(reciterID: String) -> [SurahInfo] {
        var surahs: [SurahInfo] = []
        
        for surahNumber in 1...114 {
            if let surahInfo = getSurahInfo(surahNumber: surahNumber, reciterID: reciterID) {
                surahs.append(surahInfo)
            }
        }
        
        return surahs
    }
    
    // MARK: - Connection Management
    
    private func getConnection(for reciterID: String) -> OpaquePointer? {
        // Check if connection already exists
        if let existingConnection = connectionPool[reciterID] {
            return existingConnection
        }
        
        // Create new connection
        guard let config = reciterDatabaseMap[reciterID] else {
            print("❌ UniversalAudioDatabase: No database configuration for reciter \(reciterID)")
            return nil
        }
        
        let connection = openDatabase(fileName: config.fileName, reciterID: reciterID)
        connectionPool[reciterID] = connection
        
        return connection
    }
    
    private func openDatabase(fileName: String, reciterID: String) -> OpaquePointer? {
        guard let dbPath = Bundle.main.path(forResource: fileName, ofType: "db") else {
            print("❌ UniversalAudioDatabase: Could not find \(fileName).db")
            
            // Try to find it in other locations
            if let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                let altPath = documentsPath.appendingPathComponent("\(fileName).db").path
                if FileManager.default.fileExists(atPath: altPath) {
                    var db: OpaquePointer?
                    if sqlite3_open(altPath, &db) == SQLITE_OK {
                        print("✅ UniversalAudioDatabase: Opened \(fileName).db from documents directory")
                        return db
                    }
                }
            }
            return nil
        }
        
        var db: OpaquePointer?
        if sqlite3_open(dbPath, &db) != SQLITE_OK {
            print("❌ UniversalAudioDatabase: Unable to open \(fileName).db")
            // Close the database handle even on failure as it might have been allocated
            if db != nil {
                sqlite3_close(db)
            }
            return nil
        } else {
            print("✅ UniversalAudioDatabase: Successfully opened \(fileName).db for reciter \(reciterID)")
            return db
        }
    }
    
    private func closeAllConnections() {
        for (reciterID, connection) in connectionPool {
            if let db = connection {
                sqlite3_close(db)
                print("✅ UniversalAudioDatabase: Closed connection for reciter \(reciterID)")
            }
        }
        connectionPool.removeAll()
    }
    
    // MARK: - Cache Management
    
    private func setupCacheCleanup() {
        // Reduce cleanup frequency to avoid performance impact (every 10 minutes instead of 5)
        cacheCleanupTimer = Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.cleanupCache()
            }
        }
    }
    
    private func cleanupCache() {
        // Clear cache every 5 minutes to prevent memory bloat
        let cacheLimit = 100
        
        if surahInfoCache.count > cacheLimit {
            let keysToRemove = Array(surahInfoCache.keys.prefix(surahInfoCache.count - cacheLimit))
            keysToRemove.forEach { surahInfoCache.removeValue(forKey: $0) }
        }
        
        if verseTimeCache.count > cacheLimit {
            let keysToRemove = Array(verseTimeCache.keys.prefix(verseTimeCache.count - cacheLimit))
            keysToRemove.forEach { verseTimeCache.removeValue(forKey: $0) }
        }
        
        print("🧹 AudioDatabase: Cache cleanup completed")
    }
    
    func clearCache() {
        surahInfoCache.removeAll()
        verseTimeCache.removeAll()
        print("🧹 AudioDatabase: Cache cleared manually")
    }
    
    // MARK: - Unified Database Support
    
    private func checkForUnifiedDatabase() {
        // Check app bundle first
        if Bundle.main.path(forResource: "quran_audio", ofType: "db") != nil {
            print("✅ AudioDatabase: Found unified database in bundle, switching to unified mode")
            useUnifiedDatabase = true
            return
        }
        
        // Check documents directory
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let unifiedDbPath = documentsPath.appendingPathComponent("quran_audio.db").path
        
        if FileManager.default.fileExists(atPath: unifiedDbPath) {
            print("✅ AudioDatabase: Found unified database in documents, switching to unified mode")
            useUnifiedDatabase = true
        } else {
            print("ℹ️ AudioDatabase: Using legacy database mode")
            useUnifiedDatabase = false
        }
    }
    
    private func getUnifiedDatabase() -> OpaquePointer? {
        if let existingDb = unifiedDb {
            return existingDb
        }
        
        // Try app bundle first
        if let bundlePath = Bundle.main.path(forResource: "quran_audio", ofType: "db") {
            var db: OpaquePointer?
            if sqlite3_open(bundlePath, &db) == SQLITE_OK {
                print("✅ AudioDatabase: Successfully opened unified database from bundle")
                unifiedDb = db
                return db
            }
        }
        
        // Try documents directory
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let unifiedDbPath = documentsPath.appendingPathComponent("quran_audio.db").path
        
        guard FileManager.default.fileExists(atPath: unifiedDbPath) else {
            print("❌ AudioDatabase: Unified database not found")
            return nil
        }
        
        var db: OpaquePointer?
        if sqlite3_open(unifiedDbPath, &db) == SQLITE_OK {
            print("✅ AudioDatabase: Successfully opened unified database from documents")
            unifiedDb = db
            return db
        } else {
            print("❌ AudioDatabase: Failed to open unified database")
            return nil
        }
    }
    
    // Force switch to unified database mode (for testing)
    func switchToUnifiedDatabase() {
        useUnifiedDatabase = true
        if let existingDb = unifiedDb {
            sqlite3_close(existingDb)
            unifiedDb = nil
        }
        clearCache()
        print("🔄 AudioDatabase: Switched to unified database mode")
    }
    
    // Force switch to legacy database mode (for fallback)
    func switchToLegacyDatabase() {
        useUnifiedDatabase = false
        if let existingDb = unifiedDb {
            sqlite3_close(existingDb)
            unifiedDb = nil
        }
        clearCache()
        print("🔄 AudioDatabase: Switched to legacy database mode")
    }
    
    // Get current database mode
    func getDatabaseMode() -> String {
        return useUnifiedDatabase ? "Unified" : "Legacy"
    }
    
    // Run database merger (use Python script: python3 merge_databases.py)
    func runDatabaseMerger() {
        print("🔄 AudioDatabase: Database merger should be run with Python script")
        print("Run: python3 merge_databases.py")
        checkForUnifiedDatabase()
    }
    
    // MARK: - Batch Operations
    
    func preloadSurahInfo(surahNumbers: [Int], reciterID: String) {
        dbQueue.async {
            Task { @MainActor in
                for surahNumber in surahNumbers {
                    _ = self.getSurahInfo(surahNumber: surahNumber, reciterID: reciterID)
                }
            }
        }
    }
    
    func preloadVerseStartTimes(surahNumber: Int, reciterID: String) {
        dbQueue.async {
            Task { @MainActor in
                if let surahInfo = self.getSurahInfo(surahNumber: surahNumber, reciterID: reciterID) {
                    for verse in surahInfo.verses {
                        _ = self.getVerseStartTime(surahNumber: surahNumber, ayahNumber: verse.ayahNumber, reciterID: reciterID)
                    }
                }
            }
        }
    }
    
    // MARK: - Database Health Check
    
    func checkDatabaseHealth() -> [String: Bool] {
        var healthStatus: [String: Bool] = [:]
        
        for (reciterID, _) in reciterDatabaseMap {
            if let connection = getConnection(for: reciterID) {
                // Simple query to check if database is readable
                let query = "SELECT COUNT(*) FROM verses LIMIT 1"
                var stmt: OpaquePointer?
                
                if sqlite3_prepare_v2(connection, query, -1, &stmt, nil) == SQLITE_OK {
                    healthStatus[reciterID] = sqlite3_step(stmt) == SQLITE_ROW
                    sqlite3_finalize(stmt)
                } else {
                    healthStatus[reciterID] = false
                }
            } else {
                healthStatus[reciterID] = false
            }
        }
        
        return healthStatus
    }
}

// MARK: - ReciterAware Protocol Extension
extension AudioDatabase {
    func createReciterSpecificInstance(reciterID: String) -> ReciterSpecificDatabaseProxy {
        return ReciterSpecificDatabaseProxy(audioDatabase: self, reciterID: reciterID)
    }
}

// MARK: - Reciter-Specific Database Proxy
class ReciterSpecificDatabaseProxy: QuranAudioDatabaseProtocol {
    private let audioDatabase: AudioDatabase
    private let reciterID: String
    
    init(audioDatabase: AudioDatabase, reciterID: String) {
        self.audioDatabase = audioDatabase
        self.reciterID = reciterID
    }
    
    func getSurahInfo(surahNumber: Int) -> SurahInfo? {
        return audioDatabase.getSurahInfo(surahNumber: surahNumber, reciterID: reciterID)
    }
    
    func getVerseStartTime(surahNumber: Int, ayahNumber: Int) -> TimeInterval? {
        return audioDatabase.getVerseStartTime(surahNumber: surahNumber, ayahNumber: ayahNumber, reciterID: reciterID)
    }
    
    func getCurrentAyah(surahNumber: Int, currentTime: TimeInterval) -> Int? {
        return audioDatabase.getCurrentAyah(surahNumber: surahNumber, currentTime: currentTime, reciterID: reciterID)
    }
    
    func getAllSurahs() -> [SurahInfo] {
        return audioDatabase.getAllSurahs(reciterID: reciterID)
    }
}
