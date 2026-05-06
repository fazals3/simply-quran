import SwiftUI

struct AudioSettingsView: View {
    @StateObject private var audioPlayer = QuranAudioPlayer.shared
    @StateObject private var appSettings = AppSettings.shared
    @StateObject private var reciterManager = ReciterManager.shared
    @StateObject private var playbackManager = ReciterPlaybackManager.shared
    @Environment(\.colorScheme) private var colorScheme
    
    private var isIPad: Bool {
        CrossPlatformHelper.isIPad
    }
    
    private var sortedReciters: [Reciter] {
        let allReciters = playbackManager.getSortedReciters(reciters: reciterManager.availableReciters)
        
        // Always put the selected reciter first
        guard let currentReciter = reciterManager.currentReciter else {
            return allReciters
        }
        
        // Remove current reciter from the array and prepend it
        let otherReciters = allReciters.filter { $0.id != currentReciter.id }
        return [currentReciter] + otherReciters
    }
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: isIPad ? 24 : 20) {
                reciterSection
                normalizationSection
                randomReciterSection
                randomSurahSection
                playbackSpeedSection
                autoPageFlipSection
                downloadSettingsLink
            }
            .padding(.horizontal)
            .padding(.top, 20) 
        }
        .navigationTitle("Audio Settings")
        .navigationBarTitleDisplayMode(.large)
        .background(
            LinearGradient(
                stops: [
                    .init(color: (colorScheme == .dark ? Color.blue.opacity(0.1) : Color(hex: "#33065c").opacity(0.05)), location: 0.0),
                    .init(color: Color.clear, location: 0.3),
                    .init(color: (colorScheme == .dark ? Color.blue.opacity(0.05) : Color(hex: "#33065c").opacity(0.02)), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
    }

    private var playbackSpeedSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "speedometer")
                        .foregroundStyle(.primary)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Playback Speed")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text("Adjust audio playback speed")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                }
                
                Picker("Playback Speed", selection: Binding(
                    get: { audioPlayer.playbackRate },
                    set: { audioPlayer.setPlaybackRate($0) }
                )) {
                    Text("0.25x").tag(Float(0.25))
                    Text("0.5x").tag(Float(0.5))
                    Text("0.75x").tag(Float(0.75))
                    Text("1.0x").tag(Float(1.0))
                    Text("1.25x").tag(Float(1.25))
                    Text("1.5x").tag(Float(1.5))
                    Text("2.0x").tag(Float(2.0))
                }
                .pickerStyle(.segmented)
                .scaleEffect(isIPad ? 0.9 : 1.0)
            }
            .padding(.vertical, 8)
        }
        .groupBoxStyle(TransparentGroupBoxStyle())
    }

    private var reciterSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "person.wave.2")
                        .foregroundStyle(.primary)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Reciter")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text("Choose reciter voice")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                }
                
                if reciterManager.availableReciters.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(sortedReciters, id: \.id) { reciter in
                                ReciterSelectionCard(
                                    reciter: reciter,
                                    isSelected: reciterManager.currentReciter?.id == reciter.id
                                ) {
                                    reciterManager.selectReciter(reciter)
                                }
                            }
                        }
                        .padding(.horizontal, 8) // Add horizontal padding to the scroll content
                    }
                    .padding(.horizontal, -8) // Negative padding to offset the GroupBox padding
                } else {
                    Text("Only one reciter available")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
        }
        .groupBoxStyle(TransparentGroupBoxStyle())
    }

    private var downloadSettingsLink: some View {
        GroupBox {
            NavigationLink(destination: AudioDownloadSettingsView()) {
                HStack {
                    Image(systemName: "arrow.down.circle")
                        .foregroundStyle(.primary)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Download Settings")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text("Manage offline audio")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .groupBoxStyle(TransparentGroupBoxStyle())
    }

    private var autoPageFlipSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "book.pages")
                        .foregroundStyle(.primary)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Auto Page Flip")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text("Automatically turn pages during long recitations")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    Toggle("", isOn: $appSettings.autoFlipPages)
                        .toggleStyle(SwitchToggleStyle(tint: colorScheme == .dark ? Color.blue : Color(hex: "#33065c")))
                }
            }
            .padding(.vertical, 8)
        }
        .groupBoxStyle(TransparentGroupBoxStyle())
    }

    private var randomReciterSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "shuffle")
                        .foregroundStyle(.primary)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Random Reciter")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text("Shuffle between different reciters")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    Toggle("", isOn: $appSettings.randomReciterEnabled)
                        .toggleStyle(SwitchToggleStyle(tint: colorScheme == .dark ? Color.blue : Color(hex: "#33065c")))
                }
                
                if appSettings.randomReciterEnabled {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Change reciter every:")
                                .font(.subheadline)
                            Spacer()
                            Picker("Frequency", selection: $appSettings.randomReciterFrequency) {
                                ForEach(1...10, id: \.self) { frequency in
                                    if frequency == 1 {
                                        Text("Every Surah").tag(frequency)
                                    } else {
                                        Text("Every \(frequency) Surahs").tag(frequency)
                                    }
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                        
                        NavigationLink(destination: ReciterWhitelistView()) {
                            HStack {
                                Text("Select Reciters")
                                    .font(.subheadline)
                                Spacer()
                                Text(appSettings.randomReciterWhitelist.isEmpty ? "All" : "\(appSettings.randomReciterWhitelist.count) selected")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .groupBoxStyle(TransparentGroupBoxStyle())
    }
    
    private var randomSurahSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "shuffle.circle")
                        .foregroundStyle(.primary)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Random Surah")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text(appSettings.playbackMode == .range ? "Not available in range mode" : "Play random surah after current ends")
                            .font(.caption)
                            .foregroundStyle(appSettings.playbackMode == .range ? .tertiary : .secondary)
                    }
                    
                    Spacer()
                    
                    Toggle("", isOn: $appSettings.randomSurahEnabled)
                        .toggleStyle(SwitchToggleStyle(tint: colorScheme == .dark ? Color.blue : Color(hex: "#33065c")))
                        .disabled(appSettings.playbackMode == .range)
                }
                
                if appSettings.randomSurahEnabled {
                    NavigationLink(destination: SurahWhitelistView()) {
                        HStack {
                            Text("Select Surahs")
                                .font(.subheadline)
                            Spacer()
                            Text(appSettings.randomSurahWhitelist.isEmpty ? "All" : "\(appSettings.randomSurahWhitelist.count) selected")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .groupBoxStyle(TransparentGroupBoxStyle())
    }

    private var normalizationSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "waveform.path")
                        .foregroundStyle(.primary)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Volume Normalization")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text("Automatically adjusts audio levels for consistent volume")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                }
                
                AudioNormalizationSettingsView()
            }
            .padding(.vertical, 8)
        }
        .groupBoxStyle(TransparentGroupBoxStyle())
    }
    
    struct TransparentGroupBoxStyle: GroupBoxStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.content
                .padding()
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

#Preview {
    NavigationStack {
        AudioSettingsView()
    }
}