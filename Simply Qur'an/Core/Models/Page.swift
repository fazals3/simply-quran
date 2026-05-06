// Page.swift
import Foundation

struct QuranFile: Codable {          // top-level { "pages": … }
    let pages: [Page]
}

struct Page: Identifiable, Codable {
    var id: Int           { pageNumber }
    let pageNumber: Int
    let lines: [Line]

    enum CodingKeys: String, CodingKey {
        case pageNumber = "page_number"
        case lines
    }
}

struct Line: Identifiable, Codable, Equatable {
    static func == (lhs: Line, rhs: Line) -> Bool {
        return lhs.id == rhs.id && lhs.lineNumber == rhs.lineNumber && lhs.lineType == rhs.lineType && lhs.isCentered == rhs.isCentered && lhs.surahNumber == rhs.surahNumber && lhs.text == rhs.text
    }
    
    enum LineType: String, Codable { case ayah, surah_name, basmallah }

    var id: Int            { lineNumber }
    let lineNumber: Int
    let lineType: LineType
    let isCentered: Bool
    let surahNumber: Int?
    let text: String       // we'll fill this from `words` at decode time

    // we need the Word array for search functionality
    let words: [Word]?

    enum CodingKeys: String, CodingKey {
        case lineNumber   = "line_number"
        case lineType     = "line_type"
        case isCentered   = "is_centered"
        case surahNumber  = "surah_number"
        case words
    }

    // custom init – join glyphs immediately, drop Word payload
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lineNumber  = try c.decode(Int.self,    forKey: .lineNumber)
        lineType    = try c.decode(LineType.self, forKey: .lineType)
        isCentered  = try c.decode(Bool.self,   forKey: .isCentered)
        surahNumber = try? c.decode(Int.self,   forKey: .surahNumber)
        words       = try? c.decode([Word].self, forKey: .words)
        // Line.init(from:)  – replace the last line
        if lineType == .basmallah {
            text = "\u{FDFD}"
        } else if lineType == .surah_name {
            func surahNameGlyph(for surahNumber: Int) -> String {
                guard (1...114).contains(surahNumber) else {
                    return "?" // Fallback for invalid input
                }
                let base = 0xE000
                let unicodeScalar = UnicodeScalar(base + surahNumber)!
                return String(unicodeScalar)
            }
            text = surahNameGlyph(for: surahNumber ?? 1) + "\u{2009}\u{E000}"
        } else {
            text = words?.map(\.text).joined(separator: "\u{2009}\u{2009}") /* thin space */ ?? ""
        }
    }
}

struct Word: Codable {
    let text: String
    let location: String
    
    enum CodingKeys: String, CodingKey {
        case text
        case location
    }
}
