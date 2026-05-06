import CarPlay
import UIKit
import MediaPlayer

class CarPlayUtilities {
    static let shared = CarPlayUtilities()
    
    private init() {}
    
    // MARK: - UI Styling
    
    static let primaryColor = UIColor(red: 0.2, green: 0.024, blue: 0.361, alpha: 1.0) // #33065c
    static let accentColor = UIColor(red: 0.29, green: 0.055, blue: 0.478, alpha: 1.0) // #4a0e7a
    // Removed gradientColors
    
    // MARK: - Artwork Creation
    
    func createCircularArtwork(from image: UIImage?, size: CGSize = CGSize(width: 80, height: 80)) -> UIImage? {
        guard let baseImage = image else { 
            return createDefaultArtwork(size: size)
        }
        
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            // Create circular background with gradient
            let rect = CGRect(origin: .zero, size: size)
            let path = UIBezierPath(ovalIn: rect)
            
            // Add gradient background
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                    colors: [Self.primaryColor.cgColor, Self.accentColor.cgColor] as CFArray,
                                    locations: [0.0, 1.0])
            
            path.addClip()
            if let gradient = gradient {
                context.cgContext.drawLinearGradient(gradient,
                                                   start: CGPoint(x: 0, y: 0),
                                                   end: CGPoint(x: size.width, y: size.height),
                                                   options: [])
            }
            
            // Draw image with circular clipping
            let imageRect = rect.insetBy(dx: 3, dy: 3)
            let imagePath = UIBezierPath(ovalIn: imageRect)
            imagePath.addClip()
            
            baseImage.draw(in: imageRect)
            
            // Add subtle border
            context.cgContext.setStrokeColor(UIColor.white.withAlphaComponent(0.3).cgColor)
            context.cgContext.setLineWidth(1.0)
            context.cgContext.strokeEllipse(in: rect.insetBy(dx: 1, dy: 1))
        }
    }
    
    private func createDefaultArtwork(size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let rect = CGRect(origin: .zero, size: size)
            
            // Gradient background
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                    colors: [Self.primaryColor.cgColor, Self.accentColor.cgColor] as CFArray,
                                    locations: [0.0, 1.0])
            
            let path = UIBezierPath(ovalIn: rect)
            path.addClip()
            
            if let gradient = gradient {
                context.cgContext.drawLinearGradient(gradient,
                                                   start: CGPoint(x: 0, y: 0),
                                                   end: CGPoint(x: size.width, y: size.height),
                                                   options: [])
            }
            
            // Add Quran icon
            let iconSize = CGSize(width: size.width * 0.5, height: size.height * 0.5)
            let iconRect = CGRect(x: (size.width - iconSize.width) / 2,
                                y: (size.height - iconSize.height) / 2,
                                width: iconSize.width,
                                height: iconSize.height)
            
            // Draw book icon
            context.cgContext.setFillColor(UIColor.white.withAlphaComponent(0.9).cgColor)
            let bookPath = UIBezierPath(roundedRect: iconRect, cornerRadius: 2)
            bookPath.fill()
        }
    }
    
    // MARK: - Template Helpers
    
    func createStyledListItem(title: String, 
                            subtitle: String, 
                            artwork: UIImage? = nil, 
                            isPlaying: Bool = false,
                            handler: @escaping (CPListItem, @escaping () -> Void) -> Void) -> CPListItem {
        
        let prefix = isPlaying ? "" : ""
        let item = CPListItem(text: "\(prefix)\(title)", detailText: subtitle)
        
        // Note: CPListItem.image is read-only, we need to create a specialized item if artwork is needed
        // For now, we'll create a simple list item without custom artwork
        
        item.handler = { listItem, completion in
            handler(listItem as! CPListItem, completion)
        }
        
        return item
    }
    
    // MARK: - Time-based Recommendations
    
    func getRecommendedSurahs() -> [Int] {
        let hour = Calendar.current.component(.hour, from: Date())
        
        switch hour {
        case 5...11: // Morning (Fajr to Dhuhr)
            return [1, 2, 18, 36] // Fatiha, Baqarah, Kahf, Ya-Sin
        case 12...15: // Afternoon (Dhuhr to Asr)
            return [36, 55, 67, 76] // Ya-Sin, Rahman, Mulk, Insan
        case 16...18: // Late afternoon (Asr to Maghrib)
            return [18, 67, 73, 74] // Kahf, Mulk, Muzzammil, Muddaththir
        case 19...21: // Evening (Maghrib to Isha)
            return [1, 2, 112, 113, 114] // Fatiha, Baqarah, and three Quls
        default: // Night and early morning
            return [1, 67, 112, 113, 114] // Night protection surahs
        }
    }
    
    func getShortSurahs() -> [Int] {
        return [103, 108, 110, 111, 112, 113, 114] // Quick recitation surahs
    }
    
    func getPopularSurahs() -> [Int] {
        return [1, 2, 18, 36, 55, 67, 112, 113, 114] // Most commonly recited
    }
    
    // MARK: - CarPlay Safety Helpers
    
    func createSafeAlert(title: String, message: String, primaryAction: String = "OK") -> CPAlertTemplate {
        let action = CPAlertAction(title: primaryAction, style: .default) { _ in }
        let alert = CPAlertTemplate(titleVariants: [title], actions: [action])
        return alert
    }
    
    // Removed createActionAlert
}