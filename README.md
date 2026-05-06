# Simply Qur'an

Simply Qur'an is a reader-first iOS mus'haf app built with SwiftUI, UIKit paging patterns, GRDB, and bundled SQLite reference data. This revamp focuses on a quiet Tarteel-style reading experience without audio or account features.

## Features

- Book mode with single-page iPhone reading and iPad spread reading
- Flow mode for translation-assisted continuous reading
- GRDB-backed access to mus'haf pages, surah metadata, search, tafsir, word-by-word data, and similar phrase data
- Search by page, juz, surah, Arabic text, and transliteration
- Ayah details with translation, transliteration, tafsir, and word-by-word rows
- Quick reader settings for book/flow mode, tajweed coloring, mutashabihat marks, keep-awake, haptics, and Pencil navigation
- Simply Qur'an branding, public-safe bundle identifiers, and no active audio or CarPlay surfaces

## Architecture

- `MushafDatabase` owns the GRDB database queues and exposes the reader-facing data API.
- `ContentView` is the reader shell: page/flow presentation, search, settings, ayah details, and similar phrases.
- Bundled data lives in `Resources/Database`, fonts in `Resources/Fonts`, and layout assets in `Resources/Mushaf`.
- Audio is intentionally deferred. A future module can attach playback/following behavior to the current page and ayah selection callbacks.

## Attribution

- Qur'an mus'haf text, page layout data, tajweed blobs, mutashabihat data, English translation, tafsir, and word-by-word data are bundled as SQLite resources for offline use.
- DigitalKhatt and `surah_names.ttf` are used for Arabic rendering.
- GRDB.swift is included via Swift Package Manager, pinned to `7.10.0`.
- HarfBuzz/vector rendering assets are documented for the next rendering pass; this revision keeps the renderer boundary local and GRDB-backed.

## Screenshots

Add screenshots for:

- Book mode on iPhone
- iPad spread mode
- Flow mode
- Search
- Ayah details

## Build

```sh
xcodebuild -project "Simply Qur'an.xcodeproj" -scheme "Simply Qur'an" -destination 'generic/platform=iOS Simulator' -configuration Debug build CODE_SIGNING_ALLOWED=NO
```
