import CarPlay
import UIKit
import MediaPlayer

class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    var interfaceController: CPInterfaceController?
    private var carPlayManager: CarPlayInterfaceController?
    
    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        print("🚗 CarPlay connected")
        
        // Post connection notification
        NotificationCenter.default.post(name: .carPlayDidConnect, object: nil)
        
        self.interfaceController = interfaceController
        self.carPlayManager = CarPlayInterfaceController(interfaceController: interfaceController)
        
        // Set up the CarPlay interface
        carPlayManager?.setupInterface()
        
        // Automatically start playing when CarPlay connects
        startAutoPlaybackForCarPlay()
    }
    
    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        print("🚗 CarPlay disconnected")
        
        // Post disconnection notification
        NotificationCenter.default.post(name: .carPlayDidDisconnect, object: nil)
        
        self.interfaceController = nil
        self.carPlayManager = nil
    }
    
    // MARK: - Auto Playback
    
    private func startAutoPlaybackForCarPlay() {
        let audioPlayer = QuranAudioPlayer.shared
        let memoryManager = AudioMemoryManager.shared
        
        // Check if audio is already playing
        guard !audioPlayer.isPlaying else {
            print(" CarPlay: Audio already playing, no need to auto-start")
            return
        }
        
        // Only start auto playback if memory exists
        guard memoryManager.hasMemoryState else {
            print(" CarPlay: No memory state found, skipping auto playback")
            return
        }
        
        // Try to resume from memory first
        let resumedFromMemory = audioPlayer.resumeFromMemory()
        
        if resumedFromMemory {
            print(" CarPlay: Successfully resumed from memory")
            // Start playback after a brief delay to ensure everything is loaded
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                audioPlayer.play()
                print(" CarPlay: Auto playback started from memory")
            }
        } else {
            print(" CarPlay: Failed to resume from memory, no auto playback")
        }
    }
}