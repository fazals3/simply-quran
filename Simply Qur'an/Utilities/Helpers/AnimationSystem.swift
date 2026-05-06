import SwiftUI

// MARK: - Animation Constants

struct AnimationConstants {
    static let quickDuration: Double = 0.2
    static let standardDuration: Double = 0.3
    static let slowDuration: Double = 0.5
    
    static let springResponse: Double = 0.4
    static let springDamping: Double = 0.8
    
    static let pageTransition = Animation.spring(response: springResponse, dampingFraction: springDamping)
    static let settingsTransition = Animation.easeInOut(duration: standardDuration)
    static let quickFade = Animation.easeInOut(duration: quickDuration)
    static let smoothFade = Animation.easeInOut(duration: slowDuration)
}

// MARK: - Custom Transitions

extension AnyTransition {
    static var pageSlide: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }
    
    static var bottomSheet: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .move(edge: .bottom).combined(with: .opacity)
        )
    }
    
    static var scaleAndFade: AnyTransition {
        .scale(scale: 0.8).combined(with: .opacity)
    }
    
    static var slideAndFade: AnyTransition {
        .slide.combined(with: .opacity)
    }
}

// MARK: - Animation Modifiers

struct BounceEffect: ViewModifier {
    @State private var scale: CGFloat = 1.0
    let trigger: Bool
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .onChange(of: trigger) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                    scale = 1.1
                }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5).delay(0.1)) {
                    scale = 1.0
                }
            }
    }
}

struct ShakeEffect: GeometryEffect {
    var amount: CGFloat = 10
    var shakesPerUnit = 3
    var animatableData: CGFloat
    
    func effectValue(size: CGSize) -> ProjectionTransform {
        let translation = amount * sin(animatableData * .pi * CGFloat(shakesPerUnit))
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

struct PulseEffect: ViewModifier {
    @State private var opacity: Double = 1.0
    let isAnimating: Bool
    
    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .onAppear {
                if isAnimating {
                    withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                        opacity = 0.6
                    }
                }
            }
            .onDisappear {
                // Stop animation when view disappears to prevent resource leaks
                withAnimation(.linear(duration: 0)) {
                    opacity = 1.0
                }
            }
            .onChange(of: isAnimating) { _, newValue in
                if newValue {
                    withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                        opacity = 0.6
                    }
                } else {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        opacity = 1.0
                    }
                }
            }
    }
}

// MARK: - View Extensions

extension View {
    func bounceEffect(trigger: Bool) -> some View {
        modifier(BounceEffect(trigger: trigger))
    }
    
    func shake(amount: CGFloat = 10, trigger: Bool) -> some View {
        self.modifier(ShakeEffect(amount: amount, animatableData: trigger ? 1 : 0))
    }
    
    func pulse(when isAnimating: Bool) -> some View {
        modifier(PulseEffect(isAnimating: isAnimating))
    }
}

// MARK: - Haptic Feedback Manager

class AnimationHapticManager {
    static let shared = AnimationHapticManager()
    
    private init() {}
    
    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }
    
    func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }
    
    func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }
}

// MARK: - Interactive Spring Animation

struct InteractiveSpring: ViewModifier {
    @GestureState private var dragOffset: CGSize = .zero
    @State private var position: CGSize = .zero
    
    func body(content: Content) -> some View {
        content
            .offset(x: position.width + dragOffset.width, y: position.height + dragOffset.height)
            .gesture(
                DragGesture()
                    .updating($dragOffset) { value, state, _ in
                        state = value.translation
                    }
                    .onEnded { value in
                        withAnimation(.interactiveSpring()) {
                            position.width += value.translation.width
                            position.height += value.translation.height
                        }
                    }
            )
    }
}

// MARK: - Onboarding Highlights

struct HighlightOverlay: View {
    let message: String
    let arrowDirection: ArrowDirection
    @Binding var isShowing: Bool
    
    enum ArrowDirection {
        case up, down, left, right
    }
    
    var body: some View {
        VStack(spacing: 0) {
            if arrowDirection == .down {
                arrow
            }
            
            HStack(spacing: 0) {
                if arrowDirection == .right {
                    arrow
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(message)
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Button("Got it") {
                        withAnimation {
                            isShowing = false
                        }
                    }
                    .font(.caption)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.2))
                    .cornerRadius(12)
                }
                .padding()
                
                if arrowDirection == .left {
                    arrow
                }
            }
            
            if arrowDirection == .up {
                arrow
            }
        }
        .background(Color.black.opacity(0.8))
        .cornerRadius(12)
        .transition(.scale.combined(with: .opacity))
    }
    
    private var arrow: some View {
        Triangle()
            .fill(Color.black.opacity(0.8))
            .frame(width: 20, height: 10)
            .rotationEffect(arrowRotation)
    }
    
    private var arrowRotation: Angle {
        switch arrowDirection {
        case .up: return .degrees(0)
        case .down: return .degrees(180)
        case .left: return .degrees(-90)
        case .right: return .degrees(90)
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}