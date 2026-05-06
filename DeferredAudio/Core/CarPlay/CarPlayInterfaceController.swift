import CarPlay
import UIKit
import MediaPlayer
import Combine

@MainActor
class CarPlayInterfaceController: NSObject, ObservableObject {
    private let interfaceController: CPInterfaceController
    private let audioPlayer = QuranAudioPlayer.shared
    private let reciterManager = ReciterManager.shared
    private let navigationHelper = CarPlayNavigationHelper.shared
    private let appSettings = AppSettings.shared
    
    private var nowPlayingTemplate: CPNowPlayingTemplate?
    private var cancellables = Set<AnyCancellable>()
    
    // Store references to current templates for state updates
    private var currentSurahsTemplate: CPListTemplate?
    private var currentRecitersTemplate: CPListTemplate?
    private var currentSettingsTemplate: CPListTemplate?
    
    init(interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        super.init()
        
        setupObservers()
    }
    
    deinit {
        cancellables.forEach { $0.cancel() }
    }
    
    // MARK: - Setup
    
    @MainActor
    func setupInterface() {
        let tabTemplates = createTabTemplates()
        let tabBarTemplate = CPTabBarTemplate(templates: tabTemplates)
        
        interfaceController.delegate = self
        interfaceController.setRootTemplate(tabBarTemplate, animated: false, completion: nil)
        
        // Set up Now Playing template
        setupNowPlayingTemplate()
        
        // Enhanced CarPlay connection handling
        setupCarPlayConnectionObserver()
        
        print(" CarPlay interface setup complete")
    }
    
    private func setupObservers() {
        // Listen to audio player changes
        audioPlayer.$isPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.updateNowPlayingButtons()
                    self?.updateCurrentlyPlayingIndicators()
                }
            }
            .store(in: &cancellables)
        
        audioPlayer.$currentSurah
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    // Don't update now playing info here - let the audio player handle it
                    // when it's ready to avoid synchronization issues
                    self?.updateCurrentlyPlayingIndicators()
                }
            }
            .store(in: &cancellables)
        
        audioPlayer.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                if !isLoading && self?.audioPlayer.currentItem != nil {
                    // Audio is ready, present Now Playing template after a short delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        Task { @MainActor in
                            self?.presentNowPlayingTemplate()
                        }
                    }
                }
            }
            .store(in: &cancellables)
        
        reciterManager.$currentReciter
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    // Don't update now playing info here - let the audio player handle it
                    // when it's ready to avoid synchronization issues
                    self?.updateCurrentlyPlayingIndicators()
                }
            }
            .store(in: &cancellables)
        
        // Observe reciter changing state to update when complete
        audioPlayer.$isReciterChanging
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isChanging in
                if !isChanging {
                    // Reciter change completed, update indicators
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        Task { @MainActor in
                            self?.updateCurrentlyPlayingIndicators()
                            // Don't force update Now Playing here - the audio player will handle it
                            // when the player item is ready
                        }
                    }
                }
            }
            .store(in: &cancellables)
        
        // Observe navigation state changes to update templates
        navigationHelper.$currentState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.handleNavigationStateChange(state)
            }
            .store(in: &cancellables)
        
        // Listen to settings changes to update the settings template
        appSettings.$randomReciterEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.updateSettingsTemplate()
                }
            }
            .store(in: &cancellables)
        
        appSettings.$randomSurahEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.updateSettingsTemplate()
                }
            }
            .store(in: &cancellables)
    }
    
    private func setupCarPlayConnectionObserver() {
        // Listen for CarPlay connection events
        NotificationCenter.default.addObserver(
            forName: .carPlayDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            print(" CarPlay: Connected - restoring audio state")
            self?.handleCarPlayConnection()
        }
        
        NotificationCenter.default.addObserver(
            forName: .carPlayDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            print(" CarPlay: Disconnected - saving audio state")
            self?.handleCarPlayDisconnection()
        }
    }
    
    private func handleCarPlayConnection() {
        // Give CarPlay a moment to initialize
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self = self else { return }
            
            // Update Now Playing info for CarPlay
            self.audioPlayer.updateNowPlayingInfo()
            
            // Update all indicators
            self.updateCurrentlyPlayingIndicators()
            
            // If audio is currently playing, present Now Playing template
            if self.audioPlayer.currentItem != nil && self.audioPlayer.isPlaying {
                self.presentNowPlayingTemplate()
            }
        }
    }
    
    private func handleCarPlayDisconnection() {
        // Save current state when disconnecting from CarPlay
        audioPlayer.saveMemoryState()
    }
    
    // MARK: - Tab Templates Creation
    
    private func createTabTemplates() -> [CPTemplate] {
        var templates: [CPTemplate] = []
        
        // Surahs Tab - Hierarchical navigation
        let surahsTemplate = navigationHelper.createTemplate(for: .categories)
        currentSurahsTemplate = surahsTemplate
        templates.append(surahsTemplate)
        
        // Reciters Tab
        let recitersTemplate = createRecitersTab()
        currentRecitersTemplate = recitersTemplate
        templates.append(recitersTemplate)
        
        // Settings Tab
        let settingsTemplate = createSettingsTab()
        currentSettingsTemplate = settingsTemplate
        templates.append(settingsTemplate)
        
        return templates
    }
    
    // MARK: - Navigation State Handling
    
    private func handleNavigationStateChange(_ state: CarPlayNavigationState) {
        print(" CarPlay: Handling navigation state change to \(state.title)")
        
        // Create new template for the navigation state
        let newTemplate = navigationHelper.createTemplate(for: state)
        
        // If we're going deeper (not back to categories), push the template
        if case .categories = state {
            // Back to root - this should be handled by the back navigation
            currentSurahsTemplate = newTemplate
        } else {
            // Push new template
            currentSurahsTemplate = newTemplate
            interfaceController.pushTemplate(newTemplate, animated: true) { success, error in
                if let error = error {
                    print(" CarPlay: Error pushing navigation template: \(error)")
                } else {
                    print(" CarPlay: Successfully pushed template for \(state.title)")
                }
            }
        }
    }
    
    // MARK: - Simple Reciters Tab
    
    private func createRecitersTab() -> CPListTemplate {
        let items = reciterManager.availableReciters.map { reciter in
            createReciterItem(for: reciter)
        }
        
        let section = CPListSection(items: items)
        
        let template = CPListTemplate(title: "Reciters", sections: [section])
        template.tabImage = UIImage(systemName: "person.circle")
        
        return template
    }
    
    private func createReciterItem(for reciter: Reciter) -> CPListItem {
        let item = CPListItem(
            text: reciter.name,
            detailText: reciter.description
        )
        
        // Set the playing indicator if this is the current reciter
        if reciter.id == audioPlayer.currentReciter?.id && audioPlayer.currentItem != nil {
            item.isPlaying = audioPlayer.isPlaying
        }
        
        item.handler = { [weak self] _, completion in
            self?.selectReciter(reciter)
            completion()
        }
        
        return item
    }
    
    // MARK: - Update Currently Playing Indicators
    
    @MainActor
    private func updateCurrentlyPlayingIndicators() {
        print(" CarPlay: Updating currently playing indicators - Surah: \(audioPlayer.currentSurah), Reciter: \(audioPlayer.currentReciter?.name ?? "none"), Playing: \(audioPlayer.isPlaying), ReciterChanging: \(audioPlayer.isReciterChanging)")
        
        // Less aggressive filtering - allow updates during reciter changes for better UX
        if audioPlayer.isReciterChanging && audioPlayer.pendingReciterChange != nil {
            print(" CarPlay: Deferring indicator update - reciter changing")
            // Schedule a delayed update instead of skipping entirely
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.updateCurrentlyPlayingIndicators()
            }
            return
        }
        
        // Update surah template using navigation helper
        if let surahsTemplate = currentSurahsTemplate {
            navigationHelper.updatePlayingIndicators(in: surahsTemplate)
        }
        
        // Update reciter template if it exists
        if let recitersTemplate = currentRecitersTemplate,
           let section = recitersTemplate.sections.first {
            
            // Update all items to remove playing indicators first
            for item in section.items {
                if let listItem = item as? CPListItem {
                    listItem.isPlaying = false
                }
            }
            
            // Set playing indicator for current reciter - with enhanced validation
            if let currentReciter = audioPlayer.currentReciter,
               audioPlayer.currentItem != nil {
                // More lenient check for reciter changing state
                if let currentItem = section.items.first(where: { item in
                    // Match by reciter name since we don't have direct access to reciter ID
                    item.text == currentReciter.name
                }) as? CPListItem {
                    currentItem.isPlaying = audioPlayer.isPlaying
                    print(" CarPlay: Set playing indicator for Reciter \(currentReciter.name): \(audioPlayer.isPlaying)")
                }
            }
            
            recitersTemplate.updateSections(recitersTemplate.sections)
        }
    }
    
    // MARK: - Enhanced Settings Tab
    
    private func createSettingsTab() -> CPListTemplate {
        // Just playback settings - keep it simple and focused
        let items = [
            createRandomReciterSettingItem(),
            createRandomSurahSettingItem()
        ]
        
        let section = CPListSection(items: items)
        
        let template = CPListTemplate(title: "Settings", sections: [section])
        template.tabImage = UIImage(systemName: "gearshape.fill")
        
        return template
    }
    
    private func createRandomReciterSettingItem() -> CPListItem {
        let isEnabled = appSettings.randomReciterEnabled
        
        let item = CPListItem(
            text: "Random Reciter",
            detailText: isEnabled ? "Enabled • Switch reciters automatically" : "Disabled • Use selected reciter only"
        )
        
        // Use a more prominent visual indicator
        if isEnabled {
            item.setAccessoryImage(UIImage(systemName: "shuffle.circle.fill"))
        } else {
            item.setAccessoryImage(UIImage(systemName: "person.circle"))
        }
        
        item.handler = { [weak self] _, completion in
            Task { @MainActor in
                self?.toggleRandomReciter()
            }
            completion()
        }
        
        return item
    }
    
    private func createRandomSurahSettingItem() -> CPListItem {
        let isEnabled = appSettings.randomSurahEnabled
        
        let item = CPListItem(
            text: "Random Surahs",
            detailText: isEnabled ? "Enabled • Play surahs in random order" : "Disabled • Play surahs in sequence"
        )
        
        // Use a more prominent visual indicator
        if isEnabled {
            item.setAccessoryImage(UIImage(systemName: "shuffle.circle.fill"))
        } else {
            item.setAccessoryImage(UIImage(systemName: "list.number.circle"))
        }
        
        item.handler = { [weak self] _, completion in
            Task { @MainActor in
                self?.toggleRandomSurah()
            }
            completion()
        }
        
        return item
    }
    
    @MainActor
    private func toggleRandomReciter() {
        print(" CarPlay: Toggling Random Reciter from \(appSettings.randomReciterEnabled) to \(!appSettings.randomReciterEnabled)")
        appSettings.randomReciterEnabled.toggle()
        updateSettingsTemplate()
        
        // Provide feedback
        if appSettings.randomReciterEnabled {
            print(" CarPlay: Random Reciter enabled - will switch between reciters automatically")
        } else {
            print(" CarPlay: Random Reciter disabled - will use selected reciter only")
        }
    }
    
    @MainActor
    private func toggleRandomSurah() {
        print(" CarPlay: Toggling Random Surah from \(appSettings.randomSurahEnabled) to \(!appSettings.randomSurahEnabled)")
        appSettings.randomSurahEnabled.toggle()
        updateSettingsTemplate()
        
        // Provide feedback
        if appSettings.randomSurahEnabled {
            print(" CarPlay: Random Surahs enabled - will play in random order")
        } else {
            print(" CarPlay: Random Surahs disabled - will play in sequence")
        }
    }
    
    @MainActor
    private func updateSettingsTemplate() {
        guard let settingsTemplate = currentSettingsTemplate else { return }
        
        // Recreate the items with updated states - simple single section
        let updatedItems = [
            createRandomReciterSettingItem(),
            createRandomSurahSettingItem()
        ]
        
        let updatedSection = CPListSection(items: updatedItems)
        settingsTemplate.updateSections([updatedSection])
        
        print(" CarPlay: Settings template updated")
    }
    
    // MARK: - Now Playing Template
    
    @MainActor
    private func setupNowPlayingTemplate() {
        nowPlayingTemplate = CPNowPlayingTemplate.shared
        
        // Configure Now Playing buttons
        updateNowPlayingButtons()
        // Don't force update Now Playing here - let it happen naturally when audio loads
        
        // Add Now Playing observers
        nowPlayingTemplate?.add(self)
    }
    
    @MainActor
    private func presentNowPlayingTemplate() {
        guard let nowPlayingTemplate = nowPlayingTemplate else { 
            print(" CarPlay: Now Playing template not available")
            return 
        }
        
        // Enhanced content validation for CarPlay handoff scenarios
        guard audioPlayer.currentItem != nil else {
            print(" CarPlay: No audio content available for Now Playing")
            // Try to restore from memory if available
            if audioPlayer.resumeFromMemory() {
                // Retry after memory restore
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                    self?.presentNowPlayingTemplate()
                }
            }
            return
        }
        
        // Check if Now Playing template is already presented
        if interfaceController.templates.contains(nowPlayingTemplate) {
            print(" CarPlay: Now Playing template already presented")
            // Update the buttons and force Now Playing info update
            updateNowPlayingButtons()
            
            // Force Now Playing info update for CarPlay handoff scenarios
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                self?.audioPlayer.updateNowPlayingInfo()
            }
            return
        }
        
        print(" CarPlay: Presenting Now Playing template...")
        
        // Use pushTemplate to navigate to Now Playing
        interfaceController.pushTemplate(nowPlayingTemplate, animated: true) { [weak self] success, error in
            if let error = error {
                print(" CarPlay: Error presenting Now Playing template: \(error.localizedDescription)")
                // Try again after a short delay for transient issues
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                    Task { @MainActor in
                        self?.presentNowPlayingTemplate()
                    }
                }
            } else if success {
                print(" CarPlay: Successfully presented Now Playing template")
                Task { @MainActor in
                    self?.updateNowPlayingButtons()
                    
                    // Force Now Playing info update after successful presentation
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                        self?.audioPlayer.updateNowPlayingInfo()
                    }
                }
            } else {
                print(" CarPlay: Failed to present Now Playing template for unknown reason")
            }
        }
    }
    
    @MainActor
    private func updateNowPlayingButtons() {
        guard let nowPlayingTemplate = nowPlayingTemplate else { return }
        
        var buttons: [CPNowPlayingButton] = []
        
        // Previous button (only if we have previous)
        if audioPlayer.hasPrevious {
            let previousButton = CPNowPlayingButton { [weak self] _ in
                self?.audioPlayer.skipToPrevious()
            }
            buttons.append(previousButton)
        }
        
        // Play/Pause button (always present)
        let playPauseButton = CPNowPlayingButton { [weak self] _ in
            self?.togglePlayback()
        }
        buttons.append(playPauseButton)
        
        // Next button (only if we have next)
        if audioPlayer.hasNext {
            let nextButton = CPNowPlayingButton { [weak self] _ in
                self?.audioPlayer.skipToNext()
            }
            buttons.append(nextButton)
        }
        
        nowPlayingTemplate.updateNowPlayingButtons(buttons)
    }
    
    // MARK: - Actions
    
    private func togglePlayback() {
        if audioPlayer.isPlaying {
            audioPlayer.pause()
        } else {
            if audioPlayer.currentItem == nil {
                // If no content is loaded, load current surah
                audioPlayer.loadSurah(audioPlayer.currentSurah, startingAt: 1, reciter: reciterManager.currentReciter, autoPlay: true)
            } else {
                audioPlayer.play()
            }
        }
    }
    
    
    private func selectReciter(_ reciter: Reciter) {
        print(" CarPlay: Selecting reciter \(reciter.name)")
        
        let wasPlaying = audioPlayer.isPlaying
        let currentSurah = audioPlayer.currentSurah
        
        // Set reciter changing state to prevent UI mismatches
        audioPlayer.isReciterChanging = true
        
        reciterManager.selectReciter(reciter)
        
        // Don't update indicators immediately - wait for synchronization
        // updateCurrentlyPlayingIndicators() will be called automatically when isReciterChanging becomes false
        
        // If was playing, restart with new reciter
        if wasPlaying {
            audioPlayer.loadSurah(currentSurah, startingAt: 1, reciter: reciter, autoPlay: true)
            
            // Wait a bit for the audio to load, then present Now Playing
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                guard let self = self else { return }
                // Double-check that the audio actually loaded before presenting
                if self.audioPlayer.currentItem != nil {
                    Task { @MainActor in
                        self.presentNowPlayingTemplate()
                    }
                } else {
                    print(" CarPlay: Audio not ready yet, trying again...")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                        Task { @MainActor in
                            self?.presentNowPlayingTemplate()
                        }
                    }
                }
            }
        } else {
            // Not playing, but still need to mark reciter change as complete
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.audioPlayer.isReciterChanging = false
            }
        }
    }
}

// MARK: - CPInterfaceControllerDelegate

extension CarPlayInterfaceController: CPInterfaceControllerDelegate {
    func templateWillAppear(_ template: CPTemplate, animated: Bool) {
        // Clean logging
    }
    
    func templateDidAppear(_ template: CPTemplate, animated: Bool) {
        if template is CPNowPlayingTemplate {
            Task { @MainActor in
                updateNowPlayingButtons()
                // Let audio player handle Now Playing info update when ready
            }
        } else {
            // Update indicators when returning to list templates
            Task { @MainActor in
                updateCurrentlyPlayingIndicators()
            }
        }
    }
    
    func templateWillDisappear(_ template: CPTemplate, animated: Bool) {
        // Clean logging
    }
    
    func interfaceController(_ interfaceController: CPInterfaceController, didPop template: CPTemplate) {
        // Handle back navigation
        if template == currentSurahsTemplate {
            if navigationHelper.goBack() {
                // Update the surahs template to the new navigation state
                let newTemplate = navigationHelper.createTemplate(for: navigationHelper.currentState)
                currentSurahsTemplate = newTemplate
                
                // The interface should update automatically when we pop
            }
        }
    }
}

// MARK: - CPNowPlayingTemplateObserver

extension CarPlayInterfaceController: @MainActor CPNowPlayingTemplateObserver {
    func nowPlayingTemplateUpNextButtonTapped(_ nowPlayingTemplate: CPNowPlayingTemplate) {
        // Navigate to surahs list for next selection
        let surahsTemplate = navigationHelper.createTemplate(for: .categories)
        currentSurahsTemplate = surahsTemplate
        interfaceController.pushTemplate(surahsTemplate, animated: true, completion: nil)
    }
    
    func nowPlayingTemplateAlbumArtistButtonTapped(_ nowPlayingTemplate: CPNowPlayingTemplate) {
        // Navigate to reciters for changing voice
        let recitersTemplate = createRecitersTab()
        currentRecitersTemplate = recitersTemplate
        interfaceController.pushTemplate(recitersTemplate, animated: true, completion: nil)
    }
}