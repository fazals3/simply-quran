import SwiftUI

struct AudioNormalizationSettingsView: View {
    @ObservedObject private var appSettings = AppSettings.shared
    @ObservedObject private var audioPlayer = QuranAudioPlayer.shared
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Audio Normalization")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Automatically adjusts volume levels for consistent playback")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Toggle("", isOn: Binding(
                    get: { appSettings.audioNormalizationEnabled },
                    set: { newValue in
                        appSettings.audioNormalizationEnabled = newValue
                        audioPlayer.toggleNormalization()
                    }
                ))
                    .labelsHidden()
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
            
            if appSettings.audioNormalizationEnabled {
                VStack(spacing: 16) {
                    // Current Status
                    StatusIndicatorView()
                    
                    // Target Level Settings
                    TargetLevelSlider()
                }
                .padding(.top)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .animation(.easeInOut(duration: 0.3), value: appSettings.audioNormalizationEnabled)
    }
}

// MARK: - Status Indicator
private struct StatusIndicatorView: View {
    @ObservedObject private var audioPlayer = QuranAudioPlayer.shared
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Current Status")
                    .font(.subheadline)
                    .fontWeight(.medium)
                Spacer()
            }
            
            HStack(spacing: 16) {
                // Current LUFS (after normalization)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current Level")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(String(format: "%.1f", actualCurrentLUFS)) LUFS")
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.medium)
                }
                
                Spacer()
                
                // Current Gain
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Gain Applied")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(String(format: "%.1f", 20 * log10(audioPlayer.normalizationStatus.currentGain))) dB")
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.medium)
                        .foregroundColor(gainColor)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(8)
        }
    }
    
    private var actualCurrentLUFS: Float {
        // Calculate the actual current level after gain is applied
        let originalLUFS = audioPlayer.normalizationStatus.currentLUFS
        let gainDB = 20 * log10(audioPlayer.normalizationStatus.currentGain)
        return originalLUFS + gainDB
    }
    
    private var gainColor: Color {
        let gainDB = 20 * log10(audioPlayer.normalizationStatus.currentGain)
        if gainDB > 6 {
            return .orange
        } else if gainDB > 3 {
            return .yellow
        } else if gainDB < -6 {
            return .red
        } else {
            return .green
        }
    }
}

// MARK: - Target Level Slider
private struct TargetLevelSlider: View {
    @ObservedObject private var appSettings = AppSettings.shared
    @ObservedObject private var audioPlayer = QuranAudioPlayer.shared
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Target Level")
                    .font(.subheadline)
                    .fontWeight(.medium)
                Spacer()
                Text("\(String(format: "%.1f", appSettings.targetLUFS)) LUFS")
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            
            HStack {
                Text("Quiet")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Slider(value: Binding(
                    get: { appSettings.targetLUFS },
                    set: { newValue in
                        appSettings.targetLUFS = newValue
                        audioPlayer.setNormalizationTarget(newValue)
                    }
                ), in: -30...(-12), step: 0.5)
                    .accentColor(.blue)
                
                Text("Loud")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // Preset buttons
            HStack(spacing: 8) {
                PresetButton(title: "Broadcast", value: -23.0, description: "EBU R128")
                PresetButton(title: "Streaming", value: -16.0, description: "Balanced")
                PresetButton(title: "Dynamic", value: -12.0, description: "Louder")
            }
            
            // Description
            Text("Higher values make audio louder but may reduce dynamic range. Lower values preserve dynamics but audio will be quieter.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

private struct PresetButton: View {
    let title: String
    let value: Float
    let description: String
    @ObservedObject private var appSettings = AppSettings.shared
    @ObservedObject private var audioPlayer = QuranAudioPlayer.shared
    
    var body: some View {
        Button(action: {
            appSettings.targetLUFS = value
            audioPlayer.setNormalizationTarget(value)
        }) {
            VStack(spacing: 2) {
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                Text(description)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.blue.opacity(0.2) : Color(.systemGray5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var isSelected: Bool {
        abs(appSettings.targetLUFS - value) < 0.1
    }
}

// MARK: - Preview
struct AudioNormalizationSettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            AudioNormalizationSettingsView()
                .navigationTitle("Audio Settings")
        }
    }
}