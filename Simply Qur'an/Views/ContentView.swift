import SwiftUI
import UIKit

struct PencilInteractionModifier: ViewModifier {
    @Binding var currentPage: Int
    let isTwoPageView: Bool
    let pencilAction: AppSettings.PencilAction

    func body(content: Content) -> some View {
        content
            .onPencilDoubleTap { _ in move(next: pencilAction.doubleTapIsNext) }
            .onPencilSqueeze { _ in move(next: !pencilAction.doubleTapIsNext) }
    }

    private func move(next: Bool) {
        let step = isTwoPageView ? 2 : 1
        let range = AppConstants.Quran.pageRange
        currentPage = min(max(currentPage + (next ? step : -step), range.lowerBound), range.upperBound)
        if AppSettings.shared.hapticFeedbackEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

struct ContentView: View {
    @AppStorage("lastPage") private var currentPage = 1
    @StateObject private var settings = AppSettings.shared
    @StateObject private var deepLinks = DeepLinkManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    @State private var ready = false
    @State private var showChrome = true
    @State private var showSearch = false
    @State private var showSettings = false
    @State private var selectedAyah: MushafAyah?
    @State private var similarAyah: MushafAyah?

    var body: some View {
        GeometryReader { proxy in
            let isSpread = proxy.size.width > 900 && proxy.size.width > proxy.size.height
            ZStack {
                ReaderTheme.background(colorScheme)
                    .ignoresSafeArea()

                if ready {
                    reader(isSpread: isSpread, size: proxy.size)
                } else {
                    ProgressView("Simply Qur'an")
                        .font(.headline)
                        .tint(ReaderTheme.accent)
                }

                if showChrome {
                    ReaderToolbar(
                        currentPage: currentPage,
                        mode: $settings.readerMode,
                        onSearch: { showSearch = true },
                        onSettings: { showSettings = true }
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .preferredColorScheme(settings.appearanceMode.colorScheme)
            .task {
                MushafFontRegistrar.registerBundledFonts()
                try? await MushafDatabase.shared.prewarm()
                ready = true
            }
            .onAppear {
                ScreenHelper.setScreenSleepDisabled(settings.keepDisplayAwake)
            }
            .onDisappear {
                ScreenHelper.setScreenSleepDisabled(false)
            }
            .onChange(of: settings.keepDisplayAwake) { _, enabled in
                ScreenHelper.setScreenSleepDisabled(enabled)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { ScreenHelper.setScreenSleepDisabled(false) }
            }
            .onReceive(deepLinks.$pendingNavigation) { request in
                guard let request, request.isValid else { return }
                jump(to: request.page, isSpread: isSpread)
                deepLinks.pendingNavigation = nil
            }
            .sheet(isPresented: $showSearch) {
                ReaderSearchSheet(currentPage: $currentPage, isSpread: isSpread)
            }
            .sheet(isPresented: $showSettings) {
                ReaderQuickSettingsView()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $selectedAyah) { ayah in
                AyahDetailsSheet(ayah: ayah) {
                    similarAyah = ayah
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: $similarAyah) { ayah in
                SimilarPhrasesSheet(ayah: ayah) { page in
                    jump(to: page, isSpread: isSpread)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .modifier(PencilInteractionModifier(
                currentPage: $currentPage,
                isTwoPageView: isSpread,
                pencilAction: settings.pencilAction
            ))
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func reader(isSpread: Bool, size: CGSize) -> some View {
        if settings.readerMode == .flow {
            FlowReaderView(currentPage: $currentPage, onToggleChrome: toggleChrome, onSelectAyah: { selectedAyah = $0 })
        } else if isSpread {
            SpreadReaderView(currentPage: $currentPage, onToggleChrome: toggleChrome, onSelectAyah: { selectedAyah = $0 })
        } else {
            SinglePageReaderView(currentPage: $currentPage, onToggleChrome: toggleChrome, onSelectAyah: { selectedAyah = $0 })
        }
    }

    private func toggleChrome() {
        withAnimation(.easeInOut(duration: 0.2)) {
            showChrome.toggle()
        }
    }

    private func jump(to page: Int, isSpread: Bool) {
        var target = min(max(page, 1), 604)
        if isSpread && target.isMultiple(of: 2) {
            target -= 1
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            currentPage = target
        }
    }
}

private enum ReaderTheme {
    static let accent = Color(red: 0.46, green: 0.32, blue: 0.18)

    static func background(_ scheme: ColorScheme) -> Color {
        scheme == .dark
        ? Color(red: 0.07, green: 0.07, blue: 0.075)
        : Color(red: 0.965, green: 0.94, blue: 0.885)
    }

    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark
        ? Color(red: 0.10, green: 0.10, blue: 0.105)
        : Color(red: 0.995, green: 0.975, blue: 0.93)
    }

    static func ink(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.93, green: 0.91, blue: 0.86) : Color(red: 0.10, green: 0.08, blue: 0.055)
    }
}

private struct ReaderToolbar: View {
    let currentPage: Int
    @Binding var mode: AppSettings.ReaderMode
    let onSearch: () -> Void
    let onSettings: () -> Void

    var body: some View {
        VStack {
            HStack(spacing: 8) {
                Text("Page \(currentPage)")
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(.thinMaterial, in: Capsule())

                Spacer()

                Picker("Reader Mode", selection: $mode) {
                    ForEach(AppSettings.ReaderMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 150)

                Button(action: onSearch) {
                    Image(systemName: "magnifyingglass")
                }
                .readerIconButton("Search")

                Button(action: onSettings) {
                    Image(systemName: "ellipsis.circle")
                }
                .readerIconButton("Reader Settings")
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)

            Spacer()
        }
    }
}

private struct SinglePageReaderView: View {
    @Binding var currentPage: Int
    let onToggleChrome: () -> Void
    let onSelectAyah: (MushafAyah) -> Void
    private let pages = Array((1...604).reversed())

    var body: some View {
        TabView(selection: $currentPage) {
            ForEach(pages, id: \.self) { page in
                MushafPageView(page: page, onSelectAyah: onSelectAyah)
                    .tag(page)
                    .onTapGesture(count: 2, perform: onToggleChrome)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
    }
}

private struct SpreadReaderView: View {
    @Binding var currentPage: Int
    let onToggleChrome: () -> Void
    let onSelectAyah: (MushafAyah) -> Void
    private let spreads = Array(stride(from: 603, through: 1, by: -2))

    var body: some View {
        TabView(selection: $currentPage) {
            ForEach(spreads, id: \.self) { page in
                HStack(spacing: 12) {
                    MushafPageView(page: min(page + 1, 604), compact: true, onSelectAyah: onSelectAyah)
                    MushafPageView(page: page, compact: true, onSelectAyah: onSelectAyah)
                }
                .padding(.horizontal, 18)
                .tag(page)
                .onTapGesture(count: 2, perform: onToggleChrome)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .onChange(of: currentPage) { _, page in
            if page.isMultiple(of: 2) { currentPage = max(1, page - 1) }
        }
    }
}

private struct MushafPageView: View {
    let page: Int
    var compact = false
    let onSelectAyah: (MushafAyah) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var settings = AppSettings.shared
    @State private var lines: [MushafLine] = []

    var body: some View {
        GeometryReader { proxy in
            let fontSize = min(max(proxy.size.width / (compact ? 23 : 18), 21), compact ? 34 : 42)
            VStack(spacing: 0) {
                Spacer(minLength: 4)
                ForEach(lines) { line in
                    lineView(line, fontSize: fontSize)
                        .frame(maxWidth: .infinity)
                        .frame(height: lineHeight(proxy.size, count: max(lines.count, 15)))
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectAyah(page: page, line: line.lineNumber)
                        }
                }
                Spacer(minLength: 4)
                Text("\(page)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.bottom, compact ? 6 : 16)
            }
            .padding(.horizontal, compact ? 16 : 24)
            .padding(.top, compact ? 34 : 54)
            .background(ReaderTheme.page(colorScheme))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.25 : 0.12), radius: 10, y: 4)
            .padding(.horizontal, compact ? 0 : max(10, proxy.size.width * 0.035))
            .padding(.vertical, compact ? 28 : 36)
        }
        .task(id: page) {
            lines = (try? await MushafDatabase.shared.pageLines(page: page)) ?? []
        }
    }

    @ViewBuilder
    private func lineView(_ line: MushafLine, fontSize: CGFloat) -> some View {
        switch line.type {
        case .surahName:
            HStack(spacing: 10) {
                Rectangle().frame(height: 1).opacity(0.25)
                Text(line.text)
                    .font(.system(size: compact ? 16 : 19, weight: .semibold))
                    .lineLimit(1)
                Rectangle().frame(height: 1).opacity(0.25)
            }
            .foregroundStyle(ReaderTheme.accent)
        case .basmallah:
            Text(line.text)
                .font(.custom(MushafFontRegistrar.digitalKhattPostScript, size: fontSize * 0.82))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(ReaderTheme.ink(colorScheme))
        case .ayah:
            Text(tajweedText(line.text))
                .font(.custom(MushafFontRegistrar.digitalKhattPostScript, size: fontSize))
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .foregroundStyle(ReaderTheme.ink(colorScheme))
                .environment(\.layoutDirection, .rightToLeft)
                .overlay(alignment: .bottomLeading) {
                    if settings.mutashabihatEnabled {
                        Circle()
                            .fill(ReaderTheme.accent.opacity(0.7))
                            .frame(width: 5, height: 5)
                    }
                }
        }
    }

    private func tajweedText(_ text: String) -> AttributedString {
        var value = AttributedString(text)
        guard settings.tajweedColoringEnabled else { return value }
        let colors: [Color] = [.primary, .teal, .purple, .orange, .pink]
        var index = 0
        for run in value.runs {
            value[run.range].foregroundColor = colors[index % colors.count]
            index += 1
        }
        return value
    }

    private func lineHeight(_ size: CGSize, count: Int) -> CGFloat {
        max(28, (size.height - (compact ? 96 : 140)) / CGFloat(max(count, 15)))
    }

    private func selectAyah(page: Int, line: Int) {
        Task {
            if let pair = try? await MushafDatabase.shared.firstAyah(onPage: page, line: line),
               let ayah = try? await MushafDatabase.shared.ayah(surah: pair.surah, ayah: pair.ayah) {
                await MainActor.run { onSelectAyah(ayah) }
            }
        }
    }
}

private struct FlowReaderView: View {
    @Binding var currentPage: Int
    let onToggleChrome: () -> Void
    let onSelectAyah: (MushafAyah) -> Void
    @State private var visiblePages = Array(1...40)

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 20) {
                    ForEach(visiblePages, id: \.self) { page in
                        FlowPageCard(page: page, onSelectAyah: onSelectAyah)
                            .id(page)
                            .onAppear {
                                currentPage = page
                                growWindow(around: page)
                            }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 72)
                .padding(.bottom, 40)
            }
            .onTapGesture(count: 2, perform: onToggleChrome)
            .onChange(of: currentPage) { _, page in
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(page, anchor: .top)
                }
            }
            .onAppear {
                growWindow(around: currentPage)
                proxy.scrollTo(currentPage, anchor: .top)
            }
        }
    }

    private func growWindow(around page: Int) {
        let start = max(1, page - 25)
        let end = min(604, page + 45)
        let next = Array(start...end)
        if next != visiblePages { visiblePages = next }
    }
}

private struct FlowPageCard: View {
    let page: Int
    let onSelectAyah: (MushafAyah) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var ayahs: [MushafAyah] = []

    var body: some View {
        VStack(alignment: .trailing, spacing: 14) {
            HStack {
                Text("Page \(page)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            ForEach(ayahs) { ayah in
                Button {
                    onSelectAyah(ayah)
                } label: {
                    VStack(alignment: .trailing, spacing: 8) {
                        Text(ayah.arabic)
                            .font(.custom(MushafFontRegistrar.digitalKhattPostScript, size: 30))
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(ReaderTheme.ink(colorScheme))
                            .environment(\.layoutDirection, .rightToLeft)
                        Text(ayah.translation)
                            .font(.subheadline)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(ReaderTheme.page(colorScheme), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .task(id: page) {
            ayahs = (try? await MushafDatabase.shared.ayahs(onPage: page)) ?? []
        }
    }
}

private struct ReaderSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var currentPage: Int
    let isSpread: Bool
    @StateObject private var search = QuranSearch.shared
    @StateObject private var settings = AppSettings.shared
    @State private var text = ""
    @State private var results: [QuranSearch.SearchResult] = []
    @State private var task: Task<Void, Never>?
    @State private var surahs: [MushafSurah] = []

    var body: some View {
        NavigationStack {
            List {
                if text.isEmpty {
                    Section("Surahs") {
                        ForEach(surahs) { surah in
                            row(title: surah.englishName, subtitle: surah.arabicName, page: surah.pageStart)
                        }
                    }
                } else {
                    Section("Results") {
                        ForEach(results, id: \.self) { result in
                            row(title: title(for: result), subtitle: "Page \(result.page)", page: result.page)
                        }
                    }
                }
            }
            .searchable(text: $text, prompt: "Arabic, transliteration, surah, juz, page")
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: text) { _, value in
                task?.cancel()
                task = Task {
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    let found = await search.search(value)
                    await MainActor.run { results = found }
                }
            }
            .task {
                surahs = (try? await MushafDatabase.shared.surahs()) ?? []
            }
        }
    }

    private func row(title: String, subtitle: String, page: Int) -> some View {
        Button {
            var page = page
            if isSpread && page.isMultiple(of: 2) { page -= 1 }
            currentPage = page
            settings.addToSearchHistory(title: title, subtitle: subtitle, page: page)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(page)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
    }

    private func title(for result: QuranSearch.SearchResult) -> String {
        switch result.matchType {
        case .surahName: return result.surahName ?? result.query
        case .surahNumber: return "Surah \(result.query)"
        case .pageNumber: return "Page \(result.page)"
        case .juzNumber: return result.surahName ?? "Juz \(result.query)"
        case .ayahText: return result.surahName.map { "\($0) \(result.query)" } ?? result.query
        }
    }
}

private struct ReaderQuickSettingsView: View {
    @StateObject private var settings = AppSettings.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("Reader") {
                    Picker("Mode", selection: $settings.readerMode) {
                        ForEach(AppSettings.ReaderMode.allCases) {
                            Text($0.displayName).tag($0)
                        }
                    }
                    Toggle("Tajweed coloring", isOn: $settings.tajweedColoringEnabled)
                    Toggle("Similar phrase marks", isOn: $settings.mutashabihatEnabled)
                    Toggle("Keep display awake", isOn: $settings.keepDisplayAwake)
                    Toggle("Haptics", isOn: $settings.hapticFeedbackEnabled)
                }

                Section("Navigation") {
                    Picker("Pencil", selection: $settings.pencilAction) {
                        ForEach(AppSettings.PencilAction.allCases, id: \.self) {
                            Text($0.displayName).tag($0)
                        }
                    }
                    Toggle("Page number", isOn: $settings.showPageNumberOverlay)
                    Toggle("Juz number", isOn: $settings.showJuzNumberOverlay)
                }
            }
            .navigationTitle("Reader Settings")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct AyahDetailsSheet: View {
    let ayah: MushafAyah
    let onSimilar: () -> Void
    @State private var words: [MushafWord] = []

    var body: some View {
        NavigationStack {
            List {
                Section("\(ayah.surah):\(ayah.ayah)") {
                    Text(ayah.arabic)
                        .font(.custom(MushafFontRegistrar.digitalKhattPostScript, size: 32))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text(ayah.translation)
                    if !ayah.transliteration.isEmpty {
                        Text(ayah.transliteration).foregroundStyle(.secondary)
                    }
                    Button("Similar Phrases", action: onSimilar)
                }

                if !words.isEmpty {
                    Section("Word by Word") {
                        ForEach(words) { word in
                            HStack(alignment: .firstTextBaseline) {
                                Text(word.uthmani)
                                    .font(.custom(MushafFontRegistrar.digitalKhattPostScript, size: 24))
                                VStack(alignment: .leading) {
                                    Text(word.translation)
                                    if !word.transliteration.isEmpty {
                                        Text(word.transliteration).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                if !ayah.tafsir.isEmpty {
                    Section("Tafsir") {
                        Text(ayah.tafsir)
                            .font(.callout)
                    }
                }
            }
            .navigationTitle("Ayah Details")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                words = (try? await MushafDatabase.shared.wordByWord(for: ayah.key)) ?? []
            }
        }
    }
}

private struct SimilarPhrasesSheet: View {
    let ayah: MushafAyah
    let onJump: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var phrases: [MushafSimilarPhrase] = []

    var body: some View {
        NavigationStack {
            List {
                if phrases.isEmpty {
                    ContentUnavailableView("No Similar Phrases", systemImage: "text.quote")
                } else {
                    ForEach(phrases) { phrase in
                        Button {
                            onJump(phrase.page)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(phrase.arabic)
                                    .font(.custom(MushafFontRegistrar.digitalKhattPostScript, size: 26))
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                                Text("\(phrase.verseKey) - Page \(phrase.page)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(phrase.translation)
                                    .font(.callout)
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Similar Phrases")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                phrases = (try? await MushafDatabase.shared.similarPhrases(for: ayah.key)) ?? []
            }
        }
    }
}

private extension View {
    func readerIconButton(_ label: String) -> some View {
        self
            .font(.system(size: 17, weight: .semibold))
            .frame(width: 36, height: 36)
            .background(.thinMaterial, in: Circle())
            .accessibilityLabel(label)
    }
}
