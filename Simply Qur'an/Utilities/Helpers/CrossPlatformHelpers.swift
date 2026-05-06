import SwiftUI
import UIKit

// MARK: - iOS-Only Device Detection
enum DeviceType {
    case iPhone
    case iPad
}

struct CrossPlatformHelper {
    static var currentDevice: DeviceType {
        if UIDevice.current.userInterfaceIdiom == .pad {
            return .iPad
        } else {
            return .iPhone
        }
    }
    
    static var isIPad: Bool {
        return currentDevice == .iPad
    }
    
    static var isIPhone: Bool {
        return currentDevice == .iPhone
    }
}

// MARK: - iOS Screen Management
struct ScreenHelper {
    static func setScreenSleepDisabled(_ disabled: Bool) {
        UIApplication.shared.isIdleTimerDisabled = disabled
    }
}

// MARK: - iOS Font Helper
struct FontHelper {
    static func fontExists(name: String, size: CGFloat) -> Bool {
        let font = UIFont(name: name, size: size)
        return font != nil && font?.fontName == name
    }
    
    static func systemFontName() -> String {
        return UIFont.systemFont(ofSize: 12).fontName
    }
}