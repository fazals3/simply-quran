import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var settings = AppSettings.shared
    @State private var showingAppearanceOptions = false
    @State private var showingPageBackgroundOptions = false
    @State private var showingPencilActionOptions = false
    @State private var showingTextStyleOptions = false
    @State private var showingFontColorOptions = false
    @State private var showingAudioOptions = false
    @State private var lastTapTime: Date = Date()
    private let tapThrottleInterval: TimeInterval = 0.15
    
    var body: some View {
        NavigationStack {
            settingsContent
                .preferredColorScheme(settings.appearanceMode.colorScheme)
                .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: showingAppearanceOptions, condition: { oldValue, newValue in settings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone })
                .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: showingPageBackgroundOptions, condition: { oldValue, newValue in settings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone })
                .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: showingPencilActionOptions, condition: { oldValue, newValue in settings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone })
                .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: showingTextStyleOptions, condition: { oldValue, newValue in settings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone })
                .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: showingFontColorOptions, condition: { oldValue, newValue in settings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone })
                .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: showingAudioOptions, condition: { oldValue, newValue in settings.hapticFeedbackEnabled && CrossPlatformHelper.isIPhone })
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(action: {
                            dismiss()
                        }) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 16, weight: .medium))
                        }
                    }
                }
        }
    }
    
    // Helper function to prevent rapid tapping issues
    private func canPerformAction() -> Bool {
        let now = Date()
        if now.timeIntervalSince(lastTapTime) >= tapThrottleInterval {
            lastTapTime = now
            return true
        }
        return false
    }
    
    private var settingsContent: some View {
        ScrollView {
            VStack(spacing: 20) {
                
                // Settings Options
                VStack(spacing: 16) {
                    appearanceSetting
                    
                    Divider()
                        .padding(.horizontal)
                    
                    
                    pageBackgroundSetting
                    
                    Divider()
                        .padding(.horizontal)
                    
                    textStyleSetting
                    
                    // Only show font color setting when in Traditional text style
                    if settings.canUseCustomFontColors {
                        Divider()
                            .padding(.horizontal)
                        
                        fontColorSetting
                    }
                    
                    // Only show pencil settings on iPad
                    if CrossPlatformHelper.isIPad {
                        Divider()
                            .padding(.horizontal)
                        
                        pencilActionSetting
                    }
                    
                    Divider()
                        .padding(.horizontal)
                    
                    keepDisplayAwakeSetting
                    
                    Divider()
                        .padding(.horizontal)
                    
                    displayPageNumberSetting
                    
                    Divider()
                        .padding(.horizontal)
                    
                    displayJuzNumberSetting
                }
                .padding(.bottom, 20)
            }
        }
        .scrollIndicators(.automatic)
    }
    
    private var appearanceSetting: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "paintbrush.fill")
                    .font(.title2)
                    .foregroundColor(.indigo)
                    .frame(width: 32)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Appearance")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Choose your preferred theme")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    guard canPerformAction() else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        showingAppearanceOptions.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Text(settings.appearanceMode.displayName)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                        
                        Image(systemName: showingAppearanceOptions ? "chevron.up" : "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityLabel("Appearance: \(settings.appearanceMode.displayName)")
                .accessibilityHint(showingAppearanceOptions ? "Collapse options" : "Expand options")
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .frame(minHeight: 44)
            }
            .padding(.horizontal)
            
            if showingAppearanceOptions {
                HStack(spacing: 12) {
                    ForEach(AppSettings.AppearanceMode.allCases, id: \.self) { mode in
                        Button(action: {
                            guard canPerformAction() else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                settings.appearanceMode = mode
                            }
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: appearanceIcon(for: mode))
                                    .font(.system(size: 16, weight: .medium))
                                
                                Text(mode.displayName)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                            }
                            .foregroundColor(settings.appearanceMode == mode ? .white : .primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                settings.appearanceMode == mode
                                ? Color.indigo
                                : Color.clear,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                                    .opacity(settings.appearanceMode == mode ? 0 : 1)
                            )
                        }
                        .accessibilityLabel(mode.displayName)
                        .accessibilityAddTraits(settings.appearanceMode == mode ? .isSelected : [])
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
    
    
    private var pageBackgroundSetting: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "doc.text.fill")
                    .font(.title2)
                    .foregroundColor(.indigo)
                    .frame(width: 32)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Page Background")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Choose background tone for comfortable reading")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    guard canPerformAction() else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        showingPageBackgroundOptions.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Text(settings.pageBackground.displayName)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                        
                        Image(systemName: showingPageBackgroundOptions ? "chevron.up" : "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityLabel("Page Background: \(settings.pageBackground.displayName)")
                .accessibilityHint(showingPageBackgroundOptions ? "Collapse options" : "Expand options")
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .frame(minHeight: 44)
            }
            .padding(.horizontal)
            
            if showingPageBackgroundOptions {
                VStack(spacing: 8) {
                    ForEach(AppSettings.PageBackground.allCases, id: \.self) { background in
                        Button(action: {
                            guard canPerformAction() else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                settings.pageBackground = background
                            }
                        }) {
                            VStack(spacing: 8) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(background.displayName)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                        
                                        Text(background.description)
                                            .font(.caption)
                                            .opacity(0.8)
                                            .lineLimit(nil)
                                            .multilineTextAlignment(.leading)
                                    }
                                    
                                    Spacer()
                                    
                                    // Color preview circles
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(background.backgroundColor(for: .light))
                                            .frame(width: 16, height: 16)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                                            )
                                        
                                        Circle()
                                            .fill(background.backgroundColor(for: .dark))
                                            .frame(width: 16, height: 16)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                                            )
                                    }
                                    
                                    if settings.pageBackground == background {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 20))
                                            .foregroundColor(.indigo)
                                    }
                                }
                                
                                // Custom color pickers for the custom option
                                if background == .custom && settings.pageBackground == .custom {
                                    VStack(spacing: 12) {
                                        HStack {
                                            Text("Light Mode")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                                .frame(width: 80, alignment: .leading)
                                            
                                            ColorPicker("", selection: $settings.customLightBackground)
                                                .labelsHidden()
                                                .frame(width: 48, height: 44)
                                                .accessibilityLabel("Light mode background color")
                                        }
                                        
                                        HStack {
                                            Text("Dark Mode")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                                .frame(width: 80, alignment: .leading)
                                            
                                            ColorPicker("", selection: $settings.customDarkBackground)
                                                .labelsHidden()
                                                .frame(width: 48, height: 44)
                                                .accessibilityLabel("Dark mode background color")
                                        }
                                    }
                                    .padding(.top, 8)
                                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                                }
                            }
                            .foregroundColor(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                settings.pageBackground == background
                                ? Color.indigo.opacity(0.1)
                                : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        settings.pageBackground == background
                                        ? Color.indigo
                                        : Color.secondary.opacity(0.2),
                                        lineWidth: settings.pageBackground == background ? 2 : 1
                                    )
                            )
                        }
                    }
                }
                .padding(.horizontal)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
    
    private var textStyleSetting: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "textformat")
                    .font(.title2)
                    .foregroundColor(.purple)
                    .frame(width: 32)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Text Style")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Choose between traditional or Tajweed text")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    guard canPerformAction() else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        showingTextStyleOptions.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Text(settings.textStyle.displayName)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                        
                        Image(systemName: showingTextStyleOptions ? "chevron.up" : "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityLabel("Text Style: \(settings.textStyle.displayName)")
                .accessibilityHint(showingTextStyleOptions ? "Collapse options" : "Expand options")
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .frame(minHeight: 44)
            }
            .padding(.horizontal)
            
            if showingTextStyleOptions {
                VStack(spacing: 8) {
                    ForEach(AppSettings.TextStyle.allCases, id: \.self) { style in
                        Button(action: {
                            guard canPerformAction() else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                settings.textStyle = style
                            }
                        }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(style.displayName)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    
                                    Text(style.description)
                                        .font(.caption)
                                        .opacity(0.8)
                                        .lineLimit(nil)
                                        .multilineTextAlignment(.leading)
                                }
                                
                                Spacer()
                                
                                if settings.textStyle == style {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(.indigo)
                                }
                            }
                            .foregroundColor(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                settings.textStyle == style
                                ? Color.indigo.opacity(0.1)
                                : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        settings.textStyle == style
                                        ? Color.indigo
                                        : Color.secondary.opacity(0.2),
                                        lineWidth: settings.textStyle == style ? 2 : 1
                                    )
                            )
                        }
                    }
                }
                .padding(.horizontal)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
    
    private var pencilActionSetting: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "pencil.tip")
                    .font(.title2)
                    .foregroundColor(.orange)
                    .frame(width: 32)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pencil Actions")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Configure Apple Pencil double-tap and squeeze")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    guard canPerformAction() else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        showingPencilActionOptions.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Text(settings.pencilAction.displayName)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                        
                        Image(systemName: showingPencilActionOptions ? "chevron.up" : "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityLabel("Pencil Action: \(settings.pencilAction.displayName)")
                .accessibilityHint(showingPencilActionOptions ? "Collapse options" : "Expand options")
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .frame(minHeight: 44)
            }
            .padding(.horizontal)
            
            if showingPencilActionOptions {
                VStack(spacing: 8) {
                    ForEach(AppSettings.PencilAction.allCases, id: \.self) { action in
                        Button(action: {
                            guard canPerformAction() else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                settings.pencilAction = action
                            }
                        }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(action.displayName)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    
                                    Text(action.description)
                                        .font(.caption)
                                        .opacity(0.8)
                                        .lineLimit(nil)
                                        .multilineTextAlignment(.leading)
                                }
                                
                                Spacer()
                                
                                if settings.pencilAction == action {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(.indigo)
                                }
                            }
                            .foregroundColor(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                settings.pencilAction == action
                                ? Color.indigo.opacity(0.1)
                                : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        settings.pencilAction == action
                                        ? Color.indigo
                                        : Color.secondary.opacity(0.2),
                                        lineWidth: settings.pencilAction == action ? 2 : 1
                                    )
                            )
                        }
                    }
                }
                .padding(.horizontal)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
    
    private var fontColorSetting: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "paintbrush.fill")
                    .font(.title2)
                    .foregroundColor(.pink)
                    .frame(width: 32)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Font Color")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Customize text color (Traditional mode only)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    guard canPerformAction() else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        showingFontColorOptions.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Text(settings.fontColorMode.displayName)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                        
                        Image(systemName: showingFontColorOptions ? "chevron.up" : "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityLabel("Font Color: \(settings.fontColorMode.displayName)")
                .accessibilityHint(showingFontColorOptions ? "Collapse options" : "Expand options")
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .frame(minHeight: 44)
            }
            .padding(.horizontal)
            
            if showingFontColorOptions {
                VStack(spacing: 8) {
                    ForEach(AppSettings.FontColorMode.allCases, id: \.self) { mode in
                        Button(action: {
                            guard canPerformAction() else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                settings.fontColorMode = mode
                            }
                        }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mode.displayName)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    
                                    Text(mode.description)
                                        .font(.caption)
                                        .opacity(0.8)
                                        .lineLimit(nil)
                                        .multilineTextAlignment(.leading)
                                }
                                
                                Spacer()
                                
                                if settings.fontColorMode == mode {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(.indigo)
                                }
                            }
                            .foregroundColor(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                settings.fontColorMode == mode
                                ? Color.indigo.opacity(0.1)
                                : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        settings.fontColorMode == mode
                                        ? Color.indigo
                                        : Color.secondary.opacity(0.2),
                                        lineWidth: settings.fontColorMode == mode ? 2 : 1
                                    )
                            )
                        }
                    }
                    
                    // Show color pickers when in Bid'ah Dalalah mode
                    if settings.fontColorMode == .bidahDalalah {
                        VStack(spacing: 12) {
                            HStack {
                                Text("Light Mode Font Color")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                ColorPicker("", selection: $settings.customLightFontColor)
                                    .labelsHidden()
                                    .frame(width: 44, height: 44)
                                    .accessibilityLabel("Light mode font color")
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                            
                            HStack {
                                Text("Dark Mode Font Color")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                ColorPicker("", selection: $settings.customDarkFontColor)
                                    .labelsHidden()
                                    .frame(width: 44, height: 44)
                                    .accessibilityLabel("Dark mode font color")
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                        }
                        .padding(.top, 8)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                }
                .padding(.horizontal)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
    
    
    private var keepDisplayAwakeSetting: some View {
        HStack {
            Image(systemName: "display")
                .font(.title2)
                .foregroundColor(.green)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Keep Display Awake")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text("Prevents the screen from turning off during reading")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Toggle("", isOn: $settings.keepDisplayAwake)
                .labelsHidden()
                .tint(.green)
                .accessibilityLabel("Keep Display Awake")
                .accessibilityValue(settings.keepDisplayAwake ? "On" : "Off")
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            guard canPerformAction() else { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                settings.keepDisplayAwake.toggle()
            }
        }
    }
    
    private var displayPageNumberSetting: some View {
        HStack {
            Image(systemName: "eye")
                .font(.title2)
                .foregroundColor(.blue)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Display Page Number")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text("Show page numbers at the bottom of each page")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Toggle("", isOn: $settings.showPageNumberOverlay)
                .labelsHidden()
                .tint(.blue)
                .accessibilityLabel("Display Page Number")
                .accessibilityValue(settings.showPageNumberOverlay ? "On" : "Off")
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            guard canPerformAction() else { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                settings.showPageNumberOverlay.toggle()
            }
        }
    }
    
    private var displayJuzNumberSetting: some View {
        HStack {
            Image(systemName: "number")
                .font(.title2)
                .foregroundColor(.purple)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Display Juz Number")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text("Show juz numbers at the top corners of pages")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Toggle("", isOn: $settings.showJuzNumberOverlay)
                .labelsHidden()
                .tint(.purple)
                .accessibilityLabel("Display Juz Number")
                .accessibilityValue(settings.showJuzNumberOverlay ? "On" : "Off")
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            guard canPerformAction() else { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                settings.showJuzNumberOverlay.toggle()
            }
        }
    }
    
    private func appearanceIcon(for mode: AppSettings.AppearanceMode) -> String {
        switch mode {
        case .automatic:
            return "gearshape.fill"
        case .light:
            return "sun.max.fill"
        case .dark:
            return "moon.fill"
        }
    }
    
}

#Preview {
    SettingsView()
}
