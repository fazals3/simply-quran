import CoreText
import Foundation
import os.log
import UIKit

/// Thread-safe, lazy font registrar / PostScript-name cache.
/// All heavy work happens on a concurrent queue so the main thread stays free.
/// Handles PageFonts (original Tajweed fonts with special glyphs)
final class PageFontLoader {
    
    // MARK: – Public interface ------------------------------------------------
    
    static let shared = PageFontLoader()
    
    /// PostScript name for a Qur’an page font, e.g. **p204.woff2** / **r204.woff2**.
    func fontName(forPage page: Int, darkMode: Bool) -> String {
        let key = "\(darkMode ? "r" : "p")\(page)"   // e.g. “p1” or “r603”
        
        // 1️⃣ Fast path – lock-free read.
        if let cached = sync.sync(execute: { cache[key] }) { return cached }
        
        // 2️⃣ Slow path – barrier so only ONE thread registers the font.
        return sync.sync(flags: .barrier) {
            if let cached = cache[key] { return cached }           // registered while we waited?
            
            guard let url = Bundle.main.url(forResource: key, withExtension: "woff2") else {
                assertionFailure("\(key).woff2 missing from bundle")
                return FontHelper.systemFontName()
            }
            let ps = Self.register(url: url)
            cache[key] = ps
            return ps
        }
    }
    
    /// Convenience: warm-up *±radius* pages (both light & dark) on a background queue.
    func preloadFonts(around page: Int, radius: Int = 2) {
        DispatchQueue.global(qos: .utility).async {
            let modes = [false, true]   // light & dark
            for offset in -radius...radius {
                let p = min(max(AppConstants.Quran.pageRange.lowerBound, page + offset), AppConstants.Quran.pageRange.upperBound)
                modes.forEach { _ = self.fontName(forPage: p, darkMode: $0) }
            }
        }
    }
    
    var bismillahFont: String { base.bismillah }
    var surahFont:     String { base.surah }
    
    // MARK: – Private ---------------------------------------------------------
    
    private struct BaseFonts { let bismillah, surah: String }
    
    private let sync  = DispatchQueue(label: "io.fazal.simplyquran.fontloader", attributes: .concurrent)
    private var cache = [String:String]()      // “p1.woff2” → “LPMQuranPage1”
    private let base: BaseFonts
    
    private init() {
        base = BaseFonts(
            bismillah: Self.initialRegister(named: AppConstants.FileNames.bismillahFont),
            surah:     Self.initialRegister(named: AppConstants.FileNames.surahNamesFont)
        )
        
        cache["bismillah.woff2"]   = base.bismillah
        cache["surah_names.woff2"] = base.surah
        
    }
    
    // MARK: – Low-level registration helpers ---------------------------------
    
    private static func initialRegister(named name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "woff2") else {
            fatalError("\(name).woff2 missing from bundle")
        }
        return register(url: url)
    }
    
    /// Registers the font at `url` (if not already) and returns its PostScript name.
    private static func register(url: URL) -> String {
        guard let provider = CGDataProvider(url: url as CFURL),
              let cgFont   = CGFont(provider),
              let psName   = cgFont.postScriptName as String? else {
            os_log("Unreadable font at %{public}@", log: .default, type: .error, url.lastPathComponent)
            return FontHelper.systemFontName()
        }
        // Check if font is already available
        if FontHelper.fontExists(name: psName, size: 12) {
            // Font is already registered, skip registration
            return psName
        }
        var error: Unmanaged<CFError>?
        if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
            if let err = error?.takeUnretainedValue() {
                let desc = CFErrorCopyDescription(err) as String
                os_log("Font registration failed for %{public}@ - %{public}@", log: .default, type: .error, url.lastPathComponent, desc)
            } else {
                os_log("Font registration failed for %{public}@ (unknown error)", log: .default, type: .error, url.lastPathComponent)
            }
        }
        return psName
    }
    
    /// Validate that a font is properly loaded and available
    private static func validateFont(name: String, size: CGFloat) -> Bool {
        return FontHelper.fontExists(name: name, size: size)
    }
}

extension PageFontLoader {
    @available(*, deprecated, message: "Use .bismillahFont")
    func getBismillahFont() -> String { bismillahFont }
    
    @available(*, deprecated, message: "Use .surahFont")
    func getSurahFont() -> String { surahFont }
    
    @available(*, deprecated, message: "Use .preloadFonts(around:)")
    func preloadFontAsync(forPage p: Int,
                          darkMode d: Bool,
                          completion: @escaping () -> Void = {})
    {
        DispatchQueue.global(qos: .utility).async {
            _ = self.fontName(forPage: p, darkMode: d)
            completion()
        }
    }
    
    /// Clear the font cache to force re-registration
    static func clearFontCache() {
        shared.sync.sync(flags: .barrier) {
            shared.cache.removeAll()
        }
    }
}

/// Thread-safe, lazy font registrar for Traditional mode fonts.
/// Uses the same system as Tajweed fonts but with "nt" prefix for clean traditional rendering
final class NPageFontLoader {
    
    // MARK: – Public interface ------------------------------------------------
    
    static let shared = NPageFontLoader()
    
    /// PostScript name for a traditional Qur'an page font, e.g. **nt204.woff2**
    func fontName(forPage page: Int) -> String {
        let key = "nt\(page)"   // e.g. "nt1" or "nt603"
        
        // 1️⃣ Fast path – lock-free read.
        if let cached = sync.sync(execute: { cache[key] }) { return cached }
        
        // 2️⃣ Slow path – barrier so only ONE thread registers the font.
        return sync.sync(flags: .barrier) {
            if let cached = cache[key] { return cached }           // registered while we waited?
            
            guard let url = Bundle.main.url(forResource: key, withExtension: "woff2") else {
                assertionFailure("\(key).woff2 missing from bundle")
                return FontHelper.systemFontName()
            }
            let ps = Self.register(url: url)
            cache[key] = ps
            return ps
        }
    }
    
    /// Convenience: warm-up *±radius* pages on a background queue.
    func preloadFonts(around page: Int, radius: Int = 2) {
        DispatchQueue.global(qos: .utility).async {
            for offset in -radius...radius {
                let p = min(max(AppConstants.Quran.pageRange.lowerBound, page + offset), AppConstants.Quran.pageRange.upperBound)
                _ = self.fontName(forPage: p)
            }
        }
    }
    
    // MARK: – Private ---------------------------------------------------------
    
    private let sync  = DispatchQueue(label: "io.fazal.simplyquran.npagefontloader", attributes: .concurrent)
    private var cache = [String:String]()      // "nt1.woff2" → "TraditionalPage1"
    
    private init() {
    }
    
    // MARK: – Low-level registration helpers ---------------------------------
    
    /// Registers the font at `url` (if not already) and returns its PostScript name.
    private static func register(url: URL) -> String {
        guard let provider = CGDataProvider(url: url as CFURL),
              let cgFont   = CGFont(provider),
              let psName   = cgFont.postScriptName as String? else {
            os_log("Unreadable font at %{public}@", log: .default, type: .error, url.lastPathComponent)
            return FontHelper.systemFontName()
        }
        // Check if font is already available
        if FontHelper.fontExists(name: psName, size: 12) {
            // Font is already registered, skip registration
            return psName
        }
        var error: Unmanaged<CFError>?
        if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
            if let err = error?.takeUnretainedValue() {
                let desc = CFErrorCopyDescription(err) as String
                os_log("Font registration failed for %{public}@ - %{public}@", log: .default, type: .error, url.lastPathComponent, desc)
            } else {
                os_log("Font registration failed for %{public}@ (unknown error)", log: .default, type: .error, url.lastPathComponent)
            }
        }
        return psName
    }
    
    /// Clear the font cache to force re-registration
    static func clearFontCache() {
        shared.sync.sync(flags: .barrier) {
            shared.cache.removeAll()
        }
    }
}
