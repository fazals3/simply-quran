import SwiftUI

/// Example view demonstrating the DB normalizer functionality
struct AudioNormalizationExample: View {
    @ObservedObject private var audioPlayer = QuranAudioPlayer.shared
    @ObservedObject private var appSettings = AppSettings.shared
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Audio Normalization Demo")
                .font(.title)
                .fontWeight(.bold)
            
            // Current normalization status
            VStack(alignment: .leading, spacing: 8) {
                Text("Current Status:")
                    .font(.headline)
                
                HStack {
                    Text("Enabled:")
                    Spacer()
                    Text(audioPlayer.normalizationStatus.enabled ? "Yes" : "No")
                        .foregroundColor(audioPlayer.normalizationStatus.enabled ? .green : .red)
                }
                
                HStack {
                    Text("Current LUFS:")
                    Spacer()
                    Text("\(String(format: "%.1f", audioPlayer.normalizationStatus.currentLUFS))")
                        .font(.system(.body, design: .monospaced))
                }
                
                HStack {
                    Text("Target LUFS:")
                    Spacer()
                    Text("\(String(format: "%.1f", audioPlayer.normalizationStatus.targetLUFS))")
                        .font(.system(.body, design: .monospaced))
                }
                
                HStack {
                    Text("Current Gain:")
                    Spacer()
                    Text("\(String(format: "%.2f", audioPlayer.normalizationStatus.currentGain))")
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(gainColor)
                }
                
                HStack {
                    Text("Gain (dB):")
                    Spacer()
                    Text("\(String(format: "%.1f", 20 * log10(audioPlayer.normalizationStatus.currentGain)))")
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(gainColor)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
            
            // Control buttons
            VStack(spacing: 12) {
                Button("Toggle Normalization") {
                    audioPlayer.toggleNormalization()
                }
                .buttonStyle(.borderedProminent)
                
                HStack(spacing: 16) {
                    Button("Broadcast (-23 LUFS)") {
                        audioPlayer.setNormalizationTarget(-23.0)
                    }
                    .buttonStyle(.bordered)
                    
                    Button("Streaming (-16 LUFS)") {
                        audioPlayer.setNormalizationTarget(-16.0)
                    }
                    .buttonStyle(.bordered)
                    
                    Button("Loud (-12 LUFS)") {
                        audioPlayer.setNormalizationTarget(-12.0)
                    }
                    .buttonStyle(.bordered)
                }
            }
            
            Spacer()
        }
        .padding()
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

#Preview {
    AudioNormalizationExample()
}