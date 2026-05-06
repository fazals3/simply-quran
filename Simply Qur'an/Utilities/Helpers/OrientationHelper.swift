import SwiftUI

/// A utility class for reliable orientation detection.
class OrientationHelper: ObservableObject {
    static let shared = OrientationHelper()

    @Published var isLandscapeAndiPad: Bool = false
    @Published var didJustSwitchToLandscape: Bool = false
    @Published var didJustSwitchToPortrait: Bool = false

    private var previousLandscapeState: Bool = false

    private init() {
        // Initial setup can be done, but the main logic will be driven by view updates.
    }

    /// Updates the orientation based on the provided size.
    /// This should be called from a `GeometryReader` in a SwiftUI view.
    func update(for size: CGSize) {
        let isIPad = CrossPlatformHelper.isIPad
        guard isIPad else {
            // Ensure state is correct for non-iPad devices
            if isLandscapeAndiPad {
                isLandscapeAndiPad = false
                updateTransitionFlags(wasLandscape: true, isLandscape: false)
            }
            return
        }
        
        let newLandscapeState = size.width > size.height
        let wasLandscape = isLandscapeAndiPad
        
        if wasLandscape != newLandscapeState {
            isLandscapeAndiPad = newLandscapeState
            updateTransitionFlags(wasLandscape: wasLandscape, isLandscape: newLandscapeState)
        }
    }

    private func updateTransitionFlags(wasLandscape: Bool, isLandscape: Bool) {
        // Reset flags first
        didJustSwitchToLandscape = false
        didJustSwitchToPortrait = false

        // Set appropriate flag if there was a change
        if wasLandscape != isLandscape {
            if isLandscape {
                didJustSwitchToLandscape = true
            } else {
                didJustSwitchToPortrait = true
            }

            // Don't clear cache on every orientation change - font scaling is already optimized
            DispatchQueue.global(qos: .userInitiated).async {
                if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let window = windowScene.windows.first {
                    let newSize = window.bounds.size
                    let colorScheme: ColorScheme = window.traitCollection.userInterfaceStyle == .dark ? .dark : .light
                    
                    // Precompute font size for new orientation (will be cached)
                    _ = FontScaler.fontSize(for: newSize, colorScheme: colorScheme)
                }
            }
            
            // Reset the flags after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.didJustSwitchToLandscape = false
                self.didJustSwitchToPortrait = false
            }
        }
    }

    /// Static method for one-off checks.
    static func getCurrentLandscapeState() -> Bool {
        guard CrossPlatformHelper.isIPad else { return false }
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            let windowBounds = window.bounds
            return windowBounds.width > windowBounds.height
        }
        
        return false // Fallback
    }
}