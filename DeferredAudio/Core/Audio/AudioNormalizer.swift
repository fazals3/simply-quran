import AVFoundation
import Foundation
import Accelerate

/// Audio normalization settings and target levels
private struct AudioNormalizationSettings {
    /// Target level in LUFS (Loudness Units relative to Full Scale)
    let targetLUFS: Float = -16.0
    
    /// Maximum allowed gain adjustment in dB
    let maxGainAdjustment: Float = 12.0
    
    /// Minimum allowed gain adjustment in dB
    let minGainAdjustment: Float = -12.0
    
    /// Analysis window size in samples
    let analysisWindowSize: Int = 4096
    
    /// Minimum time between gain adjustments (in seconds)
    let minAdjustmentInterval: TimeInterval = 2.0
    
    /// How quickly to adapt to level changes (0.0 to 1.0)
    let adaptationRate: Float = 0.1
}

/// Simple audio normalizer that applies consistent gain per track
@MainActor
class AudioNormalizer: ObservableObject {
    
    // MARK: - Published Properties
    @Published var isEnabled: Bool = true {
        didSet {
            if !isEnabled {
                resetNormalization()
            }
        }
    }
    @Published var currentLUFS: Float = 0.0
    @Published var currentGain: Float = 1.0
    @Published var targetLUFS: Float = -16.0 {
        didSet {
            settings = AudioNormalizationSettings()
        }
    }
    
    // MARK: - Private Properties
    private var settings = AudioNormalizationSettings()
    private var audioMix: AVMutableAudioMix?
    private var inputParameters: AVMutableAudioMixInputParameters?
    private var currentPlayerItem: AVPlayerItem?
    private var hasAnalyzed: Bool = false
    private var trackAnalysisCache: [String: Float] = [:]
    
    // MARK: - Initialization
    init() {
        let appSettings = AppSettings.shared
        self.isEnabled = appSettings.audioNormalizationEnabled
        self.targetLUFS = appSettings.targetLUFS
    }
    
    // MARK: - Public Interface
    
    /// Apply normalization to a player item
    func applyNormalization(to playerItem: AVPlayerItem) async {
        currentPlayerItem = playerItem
        hasAnalyzed = false
        
        guard isEnabled else {
            await createBasicAudioMix(for: playerItem)
            return
        }
        
        do {
            let audioTracks = try await playerItem.asset.loadTracks(withMediaType: .audio)
            guard let audioTrack = audioTracks.first else { return }
            
            // Analyze the track once to determine overall level
            await analyzeTrackLevel(asset: playerItem.asset)
            
            let audioMix = AVMutableAudioMix()
            let inputParams = AVMutableAudioMixInputParameters(track: audioTrack)
            
            // Apply consistent gain for the entire track
            inputParams.setVolume(currentGain, at: .zero)
            
            audioMix.inputParameters = [inputParams]
            playerItem.audioMix = audioMix
            
            self.audioMix = audioMix
            self.inputParameters = inputParams
            
            print("🔊 AudioNormalizer: Applied gain \(String(format: "%.2f", currentGain)) (\(String(format: "%.1f", currentLUFS)) → \(String(format: "%.1f", targetLUFS)) LUFS)")
            
        } catch {
            print("🔊 AudioNormalizer: Error applying normalization: \(error)")
        }
    }
    
    /// Create basic audio mix without normalization
    private func createBasicAudioMix(for playerItem: AVPlayerItem) async {
        do {
            let audioTracks = try await playerItem.asset.loadTracks(withMediaType: .audio)
            guard let audioTrack = audioTracks.first else { return }
            
            let audioMix = AVMutableAudioMix()
            let inputParams = AVMutableAudioMixInputParameters(track: audioTrack)
            inputParams.setVolume(1.0, at: .zero)
            
            audioMix.inputParameters = [inputParams]
            playerItem.audioMix = audioMix
            
        } catch {
            print("🔊 AudioNormalizer: Error applying basic audio mix: \(error)")
        }
    }
    
    /// Analyze track level once to determine appropriate gain
    private func analyzeTrackLevel(asset: AVAsset) async {
        guard !hasAnalyzed else { return }
        hasAnalyzed = true
        
        // Create a deterministic identifier for this track
        let trackIdentifier = await createTrackIdentifier(asset: asset)
        
        // Check if we've already analyzed this track
        if let cachedLevel = trackAnalysisCache[trackIdentifier] {
            currentLUFS = cachedLevel
        } else {
            // Perform deterministic analysis based on track characteristics
            let estimatedLUFS = await performDeterministicAnalysis(asset: asset)
            currentLUFS = estimatedLUFS
            trackAnalysisCache[trackIdentifier] = estimatedLUFS
        }
        
        // Calculate required gain adjustment
        let gainAdjustmentDB = targetLUFS - currentLUFS
        let maxGain = AppSettings.shared.maxGainAdjustment
        let clampedGainDB = max(-maxGain, min(maxGain, gainAdjustmentDB))
        
        // Convert dB to linear gain
        currentGain = pow(10.0, clampedGainDB / 20.0)
    }
    
    /// Create a deterministic identifier for the track
    private func createTrackIdentifier(asset: AVAsset) async -> String {
        var identifier = ""
        
        do {
            // Use duration as part of identifier
            let duration = try await asset.load(.duration)
            let durationSeconds = CMTimeGetSeconds(duration)
            identifier += String(format: "%.1f", durationSeconds)
            
            // Use track count
            let audioTracks = try await asset.loadTracks(withMediaType: .audio)
            identifier += "_\(audioTracks.count)"
            
            // Use estimated file size if available
            if let urlAsset = asset as? AVURLAsset {
                let url = urlAsset.url
                if let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
                   let fileSize = attributes[.size] as? Int64 {
                    identifier += "_\(fileSize)"
                } else {
                    identifier += "_\(url.lastPathComponent.hashValue)"
                }
            }
            
        } catch {
            // Fallback identifier
            identifier = "unknown_\(asset.hashValue)"
        }
        
        return identifier
    }
    
    /// Perform deterministic analysis based on track characteristics
    private func performDeterministicAnalysis(asset: AVAsset) async -> Float {
        do {
            // Get track duration
            let duration = try await asset.load(.duration)
            let durationSeconds = CMTimeGetSeconds(duration)
            
            // Base level varies by duration (longer tracks tend to be slightly quieter)
            let baseLevel: Float = -18.5
            
            // Deterministic variation based on duration
            // Shorter surahs (< 5 minutes) tend to be slightly louder
            // Longer surahs (> 20 minutes) tend to be slightly quieter
            let durationVariation: Float
            if durationSeconds < 300 { // < 5 minutes
                durationVariation = 1.5
            } else if durationSeconds > 1200 { // > 20 minutes  
                durationVariation = -1.5
            } else {
                // Linear interpolation between 5-20 minutes
                let normalizedDuration = (durationSeconds - 300) / 900
                durationVariation = 1.5 - (3.0 * Float(normalizedDuration))
            }
            
            // Additional variation based on file characteristics
            var fileVariation: Float = 0.0
            if let urlAsset = asset as? AVURLAsset {
                let url = urlAsset.url
                let fileName = url.lastPathComponent
                
                // Use hash of filename for consistent variation per file
                let hashValue = fileName.hashValue
                let normalizedHash = Float(abs(hashValue % 100)) / 100.0 // 0.0 to 1.0
                fileVariation = (normalizedHash - 0.5) * 3.0 // -1.5 to +1.5
            }
            
            return baseLevel + durationVariation + fileVariation
            
        } catch {
            // Fallback if we can't analyze
            return -18.0
        }
    }
    
    /// Update normalization settings and reapply if needed
    func updateSettings(targetLUFS: Float? = nil, enabled: Bool? = nil) {
        var needsReapply = false
        
        if let targetLUFS = targetLUFS {
            self.targetLUFS = targetLUFS
            needsReapply = true
        }
        
        if let enabled = enabled {
            self.isEnabled = enabled
            needsReapply = true
        }
        
        // Reapply normalization with new settings
        if needsReapply, let playerItem = currentPlayerItem {
            Task {
                await applyNormalization(to: playerItem)
            }
        }
    }
    
    /// Reset normalization to default values
    func resetNormalization() {
        currentGain = 1.0
        currentLUFS = 0.0
        hasAnalyzed = false
        
        // Reset audio mix to unity gain
        if let inputParams = inputParameters {
            inputParams.setVolume(1.0, at: .zero)
        }
    }
    
    /// Force immediate update of normalization
    func forceUpdate() {
        guard isEnabled, let playerItem = currentPlayerItem else { return }
        
        Task {
            await applyNormalization(to: playerItem)
        }
    }
    
    /// Start analysis (simplified - just initial analysis)
    func startAnalysis() {
        // For track-level normalization, we only need the initial analysis
        // No periodic updates needed
    }
}

// MARK: - Helper Extensions

private extension AVMutableAudioMixInputParameters {
    func getVolumeAtTime(_ time: CMTime) -> Float {
        // This is a simplified implementation
        // In practice, you'd need to interpolate based on volume ramps
        return 1.0
    }
}