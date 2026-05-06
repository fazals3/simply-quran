// JuzInfo.swift
// Contains static info for Juz lookup by page

import Foundation
import SwiftUI

struct JuzInfo: Codable, Hashable {
    let juz: Int
    let startSurahNumber: Int
    let startAyah: Int
    let page: Int
    
    var startSurahName: String {
        SurahNames.englishNames[startSurahNumber] ?? ""
    }
}

let allJuzInfo: [JuzInfo] = [
    JuzInfo(juz: 1, startSurahNumber: 1, startAyah: 1, page: 1),
    JuzInfo(juz: 2, startSurahNumber: 2, startAyah: 142, page: 22),
    JuzInfo(juz: 3, startSurahNumber: 2, startAyah: 253, page: 42),
    JuzInfo(juz: 4, startSurahNumber: 3, startAyah: 93, page: 62),
    JuzInfo(juz: 5, startSurahNumber: 4, startAyah: 24, page: 82),
    JuzInfo(juz: 6, startSurahNumber: 4, startAyah: 148, page: 102),
    JuzInfo(juz: 7, startSurahNumber: 7, startAyah: 82, page: 121),
    JuzInfo(juz: 8, startSurahNumber: 7, startAyah: 111, page: 142),
    JuzInfo(juz: 9, startSurahNumber: 7, startAyah: 88, page: 162),
    JuzInfo(juz: 10, startSurahNumber: 8, startAyah: 41, page: 182),
    JuzInfo(juz: 11, startSurahNumber: 9, startAyah: 93, page: 202),
    JuzInfo(juz: 12, startSurahNumber: 11, startAyah: 6, page: 222),
    JuzInfo(juz: 13, startSurahNumber: 12, startAyah: 53, page: 242),
    JuzInfo(juz: 14, startSurahNumber: 15, startAyah: 1, page: 262),
    JuzInfo(juz: 15, startSurahNumber: 17, startAyah: 1, page: 282),
    JuzInfo(juz: 16, startSurahNumber: 18, startAyah: 75, page: 302),
    JuzInfo(juz: 17, startSurahNumber: 21, startAyah: 1, page: 322),
    JuzInfo(juz: 18, startSurahNumber: 23, startAyah: 1, page: 342),
    JuzInfo(juz: 19, startSurahNumber: 25, startAyah: 21, page: 362),
    JuzInfo(juz: 20, startSurahNumber: 27, startAyah: 56, page: 382),
    JuzInfo(juz: 21, startSurahNumber: 29, startAyah: 46, page: 402),
    JuzInfo(juz: 22, startSurahNumber: 33, startAyah: 31, page: 422),
    JuzInfo(juz: 23, startSurahNumber: 36, startAyah: 28, page: 442),
    JuzInfo(juz: 24, startSurahNumber: 39, startAyah: 32, page: 462),
    JuzInfo(juz: 25, startSurahNumber: 41, startAyah: 47, page: 482),
    JuzInfo(juz: 26, startSurahNumber: 46, startAyah: 1, page: 502),
    JuzInfo(juz: 27, startSurahNumber: 51, startAyah: 31, page: 522),
    JuzInfo(juz: 28, startSurahNumber: 58, startAyah: 1, page: 542),
    JuzInfo(juz: 29, startSurahNumber: 67, startAyah: 1, page: 562),
    JuzInfo(juz: 30, startSurahNumber: 78, startAyah: 1, page: 582)
]

func juzNumber(forPage page: Int) -> Int {
    // Returns the highest juz whose start page is <= page
    var result = 1
    for info in allJuzInfo {
        if page >= info.page {
            result = info.juz
        } else {
            break
        }
    }
    return result
}
