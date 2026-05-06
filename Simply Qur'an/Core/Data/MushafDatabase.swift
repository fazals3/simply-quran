import CoreText
import Foundation
import GRDB

struct MushafLine: Identifiable, Hashable {
    enum LineType: String {
        case ayah
        case surahName = "surah_name"
        case basmallah
    }

    var id: Int { lineNumber }
    let pageNumber: Int
    let lineNumber: Int
    let type: LineType
    let isCentered: Bool
    let surahNumber: Int?
    let text: String
}

struct MushafSurah: Identifiable, Hashable {
    let id: Int
    let arabicName: String
    let englishName: String
    let versesCount: Int
    let pageStart: Int
    let pageEnd: Int
}

struct MushafAyah: Identifiable, Hashable {
    var id: String { key }
    let surah: Int
    let ayah: Int
    let key: String
    let page: Int
    let arabic: String
    let translation: String
    let transliteration: String
    let tafsir: String
}

struct MushafWord: Identifiable, Hashable {
    var id: String { "\(verseKey):\(position)" }
    let verseKey: String
    let position: Int
    let uthmani: String
    let translation: String
    let transliteration: String
}

struct MushafSimilarPhrase: Identifiable, Hashable {
    var id: String { "\(phraseId):\(verseKey):\(wordFrom)-\(wordTo)" }
    let phraseId: Int
    let verseKey: String
    let page: Int
    let wordFrom: Int
    let wordTo: Int
    let arabic: String
    let translation: String
}

enum MushafFontRegistrar {
    static let digitalKhattPostScript = "DigitalKhattNewMadinaRegular"
    static let surahNamesPostScript = "surah-name-v4"

    static func registerBundledFonts() {
        ["otf", "ttf"].forEach { ext in
            Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: nil)?.forEach {
                CTFontManagerRegisterFontsForURL($0 as CFURL, .process, nil)
            }
            Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: "Fonts")?.forEach {
                CTFontManagerRegisterFontsForURL($0 as CFURL, .process, nil)
            }
        }
    }
}

actor MushafDatabase {
    static let shared = MushafDatabase()

    enum DatabaseError: LocalizedError {
        case missingResource(String)

        var errorDescription: String? {
            switch self {
            case .missingResource(let name):
                return "Missing bundled resource: \(name)"
            }
        }
    }

    private let referenceDB: DatabaseQueue
    private let searchDB: DatabaseQueue
    private let englishDB: DatabaseQueue
    private let wbwDB: DatabaseQueue
    private var pageCache: [Int: [MushafLine]] = [:]
    private var surahCache: [MushafSurah]?
    private var ayahCache: [String: MushafAyah] = [:]

    private init() {
        do {
            referenceDB = try DatabaseQueue(path: Self.resourcePath("reference_data", "sqlite"))
            searchDB = try DatabaseQueue(path: Self.resourcePath("search_index", "sqlite"))
            englishDB = try DatabaseQueue(path: Self.resourcePath("quran_english", "db"))
            wbwDB = try DatabaseQueue(path: Self.resourcePath("wbw-en", "db"))
        } catch {
            fatalError("Mushaf databases are not bundled correctly: \(error.localizedDescription)")
        }
    }

    private static func resourcePath(_ name: String, _ ext: String) throws -> String {
        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            return url.path
        }
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Database") {
            return url.path
        }
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Database/WBW") {
            return url.path
        }
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Resources/Database") {
            return url.path
        }
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Resources/Database/WBW") {
            return url.path
        }
        throw DatabaseError.missingResource("\(name).\(ext)")
    }

    func prewarm() async throws {
        _ = try await pageLines(page: 1)
        _ = try await pageLines(page: 2)
        _ = try await surahs()
    }

    func pageLines(page: Int) async throws -> [MushafLine] {
        let page = min(max(page, 1), AppConstants.Quran.totalPages)
        if let cached = pageCache[page] { return cached }

        let rows = try await referenceDB.read { db in
            try Row.fetchAll(db, sql: """
                SELECT page_number, line_number, line_type, is_centered, surah_number, text
                FROM lines
                WHERE page_number = ?
                ORDER BY line_number
                """, arguments: [page])
        }

        let lines = rows.map { row in
            MushafLine(
                pageNumber: row["page_number"],
                lineNumber: row["line_number"],
                type: MushafLine.LineType(rawValue: row["line_type"]) ?? .ayah,
                isCentered: (row["is_centered"] as Int) == 1,
                surahNumber: row["surah_number"],
                text: row["text"]
            )
        }
        pageCache[page] = lines
        return lines
    }

    func surahs() async throws -> [MushafSurah] {
        if let cached = surahCache { return cached }
        let rows = try await referenceDB.read { db in
            try Row.fetchAll(db, sql: """
                SELECT surah_number, name_arabic, name_english, total_ayahs, page_start, page_end
                FROM quran_surah
                ORDER BY surah_number
                """)
        }
        let surahs = rows.map { row in
            MushafSurah(
                id: row["surah_number"],
                arabicName: row["name_arabic"],
                englishName: row["name_english"],
                versesCount: row["total_ayahs"],
                pageStart: row["page_start"] ?? 1,
                pageEnd: row["page_end"] ?? 1
            )
        }
        surahCache = surahs
        return surahs
    }

    func surah(for number: Int) async throws -> MushafSurah? {
        try await surahs().first { $0.id == number }
    }

    func surahForPage(_ page: Int) async throws -> MushafSurah? {
        try await surahs().last { $0.pageStart <= page }
    }

    func pageForSurah(_ surah: Int) async throws -> Int? {
        try await self.surah(for: surah)?.pageStart
    }

    func pageForAyah(surah: Int, ayah: Int) async throws -> Int? {
        try await referenceDB.read { db in
            try Int.fetchOne(db, sql: """
                SELECT MIN(p.page_number)
                FROM pages p
                JOIN words w ON w.id BETWEEN p.first_word_id AND p.last_word_id
                WHERE w.surah = ? AND w.ayah = ?
                """, arguments: [surah, ayah])
        }
    }

    func firstAyah(onPage page: Int) async throws -> (surah: Int, ayah: Int)? {
        try await referenceDB.read { db in
            guard let row = try Row.fetchOne(db, sql: """
                SELECT w.surah, w.ayah
                FROM pages p
                JOIN words w ON w.id = p.first_word_id
                WHERE p.page_number = ? AND p.first_word_id IS NOT NULL
                ORDER BY p.line_number
                LIMIT 1
                """, arguments: [page]) else {
                return nil
            }
            return (row["surah"], row["ayah"])
        }
    }

    func firstAyah(onPage page: Int, line: Int) async throws -> (surah: Int, ayah: Int)? {
        try await referenceDB.read { db in
            guard let row = try Row.fetchOne(db, sql: """
                SELECT w.surah, w.ayah
                FROM pages p
                JOIN words w ON w.id = p.first_word_id
                WHERE p.page_number = ? AND p.line_number = ? AND p.first_word_id IS NOT NULL
                LIMIT 1
                """, arguments: [page, line]) else {
                return nil
            }
            return (row["surah"], row["ayah"])
        }
    }

    func ayah(surah: Int, ayah: Int) async throws -> MushafAyah {
        let key = "\(surah):\(ayah)"
        if let cached = ayahCache[key] { return cached }

        async let pageValue = pageForAyah(surah: surah, ayah: ayah)
        async let arabicValue = arabicForAyah(surah: surah, ayah: ayah)
        let english = try await englishDB.read { db in
            try Row.fetchOne(db, sql: """
                SELECT text_en, transliteration, tafsir_baghawi
                FROM verses
                WHERE ayah_key = ?
                """, arguments: [key])
        }

        let value = MushafAyah(
            surah: surah,
            ayah: ayah,
            key: key,
            page: try await pageValue ?? 1,
            arabic: try await arabicValue,
            translation: english?["text_en"] ?? "",
            transliteration: english?["transliteration"] ?? "",
            tafsir: english?["tafsir_baghawi"] ?? ""
        )
        ayahCache[key] = value
        return value
    }

    func arabicForAyah(surah: Int, ayah: Int) async throws -> String {
        try await referenceDB.read { db in
            let words = try String.fetchAll(db, sql: """
                SELECT text
                FROM words
                WHERE surah = ? AND ayah = ?
                ORDER BY word
                """, arguments: [surah, ayah])
            return words.joined(separator: " ")
        }
    }

    func arabicForAyahRange(verseKey: String, wordFrom: Int, wordTo: Int) async throws -> String {
        try await referenceDB.read { db in
            let parts = verseKey.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return "" }
            let words = try String.fetchAll(db, sql: """
                SELECT text
                FROM words
                WHERE surah = ? AND ayah = ? AND word BETWEEN ? AND ?
                ORDER BY word
                """, arguments: [parts[0], parts[1], wordFrom, wordTo])
            return words.joined(separator: " ")
        }
    }

    func wordByWord(for verseKey: String) async throws -> [MushafWord] {
        let rows = try await wbwDB.read { db in
            try Row.fetchAll(db, sql: """
                SELECT verse_key, position, text_uthmani, translation, transliteration
                FROM words
                WHERE verse_key = ?
                ORDER BY position
                """, arguments: [verseKey])
        }
        return rows.map { row in
            MushafWord(
                verseKey: row["verse_key"],
                position: row["position"],
                uthmani: row["text_uthmani"] ?? "",
                translation: row["translation"] ?? "",
                transliteration: row["transliteration"] ?? ""
            )
        }
    }

    func ayahs(onPage page: Int) async throws -> [MushafAyah] {
        let rows = try await referenceDB.read { db in
            try Row.fetchAll(db, sql: """
                SELECT DISTINCT w.surah, w.ayah
                FROM pages p
                JOIN words w ON w.id BETWEEN p.first_word_id AND p.last_word_id
                WHERE p.page_number = ?
                ORDER BY w.id
                """, arguments: [page])
        }
        var out: [MushafAyah] = []
        out.reserveCapacity(rows.count)
        for row in rows {
            out.append(try await ayah(surah: row["surah"], ayah: row["ayah"]))
        }
        return out
    }

    func search(_ query: String, limit: Int = 30) async throws -> [QuranSearch.SearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var results: [QuranSearch.SearchResult] = []
        if let number = Int(trimmed) {
            if (1...604).contains(number) {
                let title = try await pageLabel(number)
                results.append(.init(page: number, matchType: .pageNumber, query: trimmed, surahName: title))
            }
            if let page = try await pageForSurah(number), let surah = try await surah(for: number) {
                results.append(.init(page: page, matchType: .surahNumber, query: trimmed, surahName: surah.englishName))
            }
            if let juzPage = try await pageForJuz(number) {
                results.append(.init(page: juzPage, matchType: .juzNumber, query: trimmed, surahName: "Juz \(number)"))
            }
            return stableUnique(results)
        }

        let normalized = trimmed.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let token = normalized.replacingOccurrences(of: "'", with: "''")

        let surahRows = try await searchDB.read { db in
            try Row.fetchAll(db, sql: """
                SELECT key
                FROM surah_index
                WHERE term MATCH ?
                LIMIT 12
                """, arguments: ["\(token)*"])
        }
        for row in surahRows {
            if let number = Int(row["key"] as String),
               let page = try await pageForSurah(number),
               let surah = try await surah(for: number) {
                results.append(.init(page: page, matchType: .surahName, query: trimmed, surahName: surah.englishName))
            }
        }

        let ayahRows = try await searchDB.read { db in
            try Row.fetchAll(db, sql: """
                SELECT key
                FROM ayah_index_unicode
                WHERE term MATCH ?
                LIMIT ?
                """, arguments: ["\(token)*", limit])
        }
        for row in ayahRows {
            let key = row["key"] as String
            guard let pair = Self.parseVerseKey(key),
                  let page = try await pageForAyah(surah: pair.surah, ayah: pair.ayah) else {
                continue
            }
            let surah = try await surah(for: pair.surah)
            results.append(.init(page: page, matchType: .ayahText, query: "\(pair.surah):\(pair.ayah)", surahName: surah?.englishName))
        }

        return stableUnique(results)
    }

    func pageLabel(_ page: Int) async throws -> String {
        if let surah = try await surahForPage(page) {
            return "Page \(page) - \(surah.englishName)"
        }
        return "Page \(page)"
    }

    func pageForJuz(_ juz: Int) async throws -> Int? {
        guard (1...30).contains(juz) else { return nil }
        let key = try await referenceDB.read { db in
            try String.fetchOne(db, sql: "SELECT first_verse_key FROM juz WHERE juz_number = ?", arguments: [juz])
        }
        guard let key, let pair = Self.parseVerseKey(key) else { return nil }
        return try await pageForAyah(surah: pair.surah, ayah: pair.ayah)
    }

    func similarPhrases(for verseKey: String) async throws -> [MushafSimilarPhrase] {
        let phraseIDs = try await referenceDB.read { db in
            try Int.fetchAll(db, sql: """
                SELECT DISTINCT phrase_id
                FROM phrase_verses
                WHERE verse_key = ?
                LIMIT 8
                """, arguments: [verseKey])
        }
        guard !phraseIDs.isEmpty else { return [] }

        var values: [MushafSimilarPhrase] = []
        for phraseID in phraseIDs {
            let rows = try await referenceDB.read { db in
                try Row.fetchAll(db, sql: """
                    SELECT verse_key, word_from, word_to
                    FROM phrase_ayahs
                    WHERE phrase_id = ?
                    ORDER BY verse_key
                    LIMIT 12
                    """, arguments: [phraseID])
            }
            for row in rows {
                let key = row["verse_key"] as String
                let wordFrom = row["word_from"] as Int
                let wordTo = row["word_to"] as Int
                guard let pair = Self.parseVerseKey(key),
                      let page = try await pageForAyah(surah: pair.surah, ayah: pair.ayah) else {
                    continue
                }
                let arabic = try await arabicForAyahRange(verseKey: key, wordFrom: wordFrom, wordTo: wordTo)
                let ayah = try await ayah(surah: pair.surah, ayah: pair.ayah)
                values.append(MushafSimilarPhrase(
                    phraseId: phraseID,
                    verseKey: key,
                    page: page,
                    wordFrom: wordFrom,
                    wordTo: wordTo,
                    arabic: arabic,
                    translation: ayah.translation
                ))
            }
        }
        return values
    }

    private func stableUnique(_ values: [QuranSearch.SearchResult]) -> [QuranSearch.SearchResult] {
        var seen = Set<String>()
        return values.filter { result in
            let key = "\(result.page)-\(result.matchType)-\(result.query)"
            return seen.insert(key).inserted
        }
        .sorted { lhs, rhs in
            if lhs.page == rhs.page { return lhs.query < rhs.query }
            return lhs.page < rhs.page
        }
    }

    private static func parseVerseKey(_ key: String) -> (surah: Int, ayah: Int)? {
        let parts = key.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return (parts[0], parts[1])
    }
}
