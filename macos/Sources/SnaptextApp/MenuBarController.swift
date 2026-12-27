import AppKit
import Combine
import SwiftUI
import SnaptextCore

/// Owns the macOS menu bar item (`NSStatusItem`), menu actions, global hotkeys,
/// and Settings window.
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let settings = AppSettings.shared
    private let permissions = PermissionsManager.shared
    private let ocrService = VisionOCRService()
    private let captureService = ScreenCaptureService()
    private let pasteboardService = PasteboardService.shared
    private let speechService = SpeechTranscriptionService()
    private let hotkeyManager = HotkeyManager()

    private var settingsWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()

    override init() {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureStatusButton(recording: false)
        rebuildMenu()

        hotkeyManager.registerDefaultHotkeys(
            onCaptureScreen: { [weak self] in self?.captureScreenText() },
            onCaptureClipboard: { [weak self] in self?.captureClipboardText() },
            onToggleSpeech: { [weak self] in self?.toggleSpeechTranscription() }
        )

        speechService.$isRecording
            .receive(on: DispatchQueue.main)
            .sink { [weak self] recording in
                self?.configureStatusButton(recording: recording)
                self?.rebuildMenu()
            }
            .store(in: &cancellables)

        pasteboardService.$history
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.rebuildMenu()
            }
            .store(in: &cancellables)
    }

    private func configureStatusButton(recording: Bool) {
        guard let button = statusItem.button else { return }
        let symbol = recording ? "mic.fill" : "text.viewfinder"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Snaptext")
        image?.isTemplate = true
        button.image = image
        button.toolTip = recording ? "Snaptext — Recording speech…" : "Snaptext — Copy any text from screen"
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        menu.delegate = self

        let captureScreenItem = NSMenuItem(
            title: "Capture Text from Screen",
            action: #selector(handleCaptureScreen),
            keyEquivalent: "2"
        )
        captureScreenItem.keyEquivalentModifierMask = [.command, .shift]
        captureScreenItem.target = self
        menu.addItem(captureScreenItem)

        let captureClipItem = NSMenuItem(
            title: "Capture Text from Clipboard",
            action: #selector(handleCaptureClipboard),
            keyEquivalent: "o"
        )
        captureClipItem.keyEquivalentModifierMask = [.command, .shift]
        captureClipItem.target = self
        menu.addItem(captureClipItem)

        let speechTitle = speechService.isRecording ? "Stop & Copy Speech" : "Transcribe Speech…"
        let speechItem = NSMenuItem(
            title: speechTitle,
            action: #selector(handleToggleSpeech),
            keyEquivalent: "d"
        )
        speechItem.keyEquivalentModifierMask = [.command, .shift]
        speechItem.target = self
        menu.addItem(speechItem)

        menu.addItem(.separator())

        menu.addItem(makeToggleItem(
            title: "Auto-Paste After Capture",
            isOn: settings.autoPaste,
            action: #selector(toggleAutoPaste)
        ))
        menu.addItem(makeToggleItem(
            title: "Append to Clipboard",
            isOn: settings.appendMode,
            action: #selector(toggleAppendMode)
        ))
        menu.addItem(makeToggleItem(
            title: "Preserve Line Breaks",
            isOn: settings.preserveLineBreaks,
            action: #selector(togglePreserveLineBreaks)
        ))
        menu.addItem(makeToggleItem(
            title: "Flag Low-Confidence [?]",
            isOn: settings.flagLowConfidence,
            action: #selector(toggleFlagLowConfidence)
        ))

        menu.addItem(.separator())

        let historyItem = NSMenuItem(title: "Recent Captures", action: nil, keyEquivalent: "")
        let historySubmenu = NSMenu()
        if pasteboardService.history.isEmpty {
            let empty = NSMenuItem(title: "No Recent Captures", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            historySubmenu.addItem(empty)
        } else {
            for (index, item) in pasteboardService.history.enumerated() {
                let entry = NSMenuItem(
                    title: "[\(item.source.rawValue)] \(item.preview)",
                    action: #selector(handleSelectHistory(_:)),
                    keyEquivalent: ""
                )
                entry.tag = index
                entry.target = self
                historySubmenu.addItem(entry)
            }
            historySubmenu.addItem(.separator())
            let clear = NSMenuItem(title: "Clear History", action: #selector(handleClearHistory), keyEquivalent: "")
            clear.target = self
            historySubmenu.addItem(clear)
        }
        historyItem.submenu = historySubmenu
        menu.addItem(historyItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: "Quit Snaptext", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func makeToggleItem(title: String, isOn: Bool, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.state = isOn ? .on : .off
        item.target = self
        return item
    }

    // MARK: - Actions

    @objc private func handleCaptureScreen() { captureScreenText() }
    @objc private func handleCaptureClipboard() { captureClipboardText() }
    @objc private func handleToggleSpeech() { toggleSpeechTranscription() }

    @objc private func toggleAutoPaste() {
        settings.autoPaste.toggle()
        if settings.autoPaste && !AXIsProcessTrusted() {
            permissions.requestAccessibility()
        }
        rebuildMenu()
    }

    @objc private func toggleAppendMode() {
        settings.appendMode.toggle()
        rebuildMenu()
    }

    @objc private func togglePreserveLineBreaks() {
        settings.preserveLineBreaks.toggle()
        rebuildMenu()
    }

    @objc private func toggleFlagLowConfidence() {
        settings.flagLowConfidence.toggle()
        rebuildMenu()
    }

    @objc private func handleSelectHistory(_ sender: NSMenuItem) {
        let index = sender.tag
        guard index >= 0, index < pasteboardService.history.count else { return }
        let item = pasteboardService.history[index]
        pasteboardService.copyHistoryItem(item, autoPaste: settings.autoPaste)
        if settings.showHUD {
            HUDPanel.shared.show(message: "Copied from history", symbolName: "doc.on.clipboard")
        }
    }

    @objc private func handleClearHistory() {
        pasteboardService.clearHistory()
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let view = SettingsView(settings: settings, permissions: permissions)
            let hosting = NSHostingController(rootView: view)
            let window = NSWindow(contentViewController: hosting)
            window.title = "Snaptext Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.settingsWindow = window
        }
        permissions.refresh()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - Workflows

    func captureScreenText() {
        captureService.captureInteractiveRegion { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                if self.settings.showHUD {
                    HUDPanel.shared.show(message: "Capture failed: \(error.localizedDescription)", symbolName: "exclamationmark.triangle")
                }
            case .success(let maybeImage):
                guard let cgImage = maybeImage else { return } // User cancelled with Esc
                self.runOCR(on: cgImage, source: .screen)
            }
        }
    }

    func captureClipboardText() {
        guard let cgImage = captureService.grabClipboardImage() else {
            if settings.showHUD {
                HUDPanel.shared.show(message: "No image on clipboard", symbolName: "clipboard")
            }
            return
        }
        runOCR(on: cgImage, source: .clipboard)
    }

    private func runOCR(on cgImage: CGImage, source: CaptureHistoryItem.Source) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            do {
                let result = try self.ocrService.recognize(
                    cgImage: cgImage,
                    preserveLineBreaks: self.settings.preserveLineBreaks,
                    flagLowConfidence: self.settings.flagLowConfidence,
                    confidenceThreshold: self.settings.lowConfidenceThreshold
                )
                DispatchQueue.main.async {
                    guard !result.text.isEmpty else {
                        if self.settings.showHUD {
                            HUDPanel.shared.show(message: "No text found", symbolName: "text.magnifyingglass")
                        }
                        return
                    }
                    self.pasteboardService.write(
                        text: result.text,
                        source: source,
                        append: self.settings.appendMode,
                        autoPaste: self.settings.autoPaste
                    )
                    if self.settings.showHUD {
                        let actionWord = self.settings.appendMode ? "Appended" : "Copied"
                        let flagNote = result.flaggedCount > 0 ? " · \(result.flaggedCount) [?]" : ""
                        HUDPanel.shared.show(
                            message: "\(actionWord) \(result.lineCount) lines · \(result.characterCount) chars\(flagNote)",
                            symbolName: "checkmark.circle.fill"
                        )
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    if self.settings.showHUD {
                        HUDPanel.shared.show(message: error.localizedDescription, symbolName: "exclamationmark.triangle")
                    }
                }
            }
        }
    }

    func toggleSpeechTranscription() {
        if speechService.isRecording {
            speechService.stop()
            return
        }

        permissions.requestMicrophoneAndSpeech { [weak self] granted in
            guard let self = self else { return }
            guard granted else {
                if self.settings.showHUD {
                    HUDPanel.shared.show(message: "Enable Mic & Speech in Settings", symbolName: "mic.slash")
                }
                self.openSettings()
                return
            }

            if self.settings.showHUD {
                HUDPanel.shared.show(message: "Listening… press ⌘⇧D to finish", symbolName: "mic.fill", duration: 2.5)
            }

            self.speechService.start(onDeviceOnly: self.settings.onDeviceSpeechOnly) { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .success(let text):
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else {
                        if self.settings.showHUD {
                            HUDPanel.shared.show(message: "No speech detected", symbolName: "mic.slash")
                        }
                        return
                    }
                    self.pasteboardService.write(
                        text: trimmed,
                        source: .speech,
                        append: self.settings.appendMode,
                        autoPaste: self.settings.autoPaste
                    )
                    if self.settings.showHUD {
                        let actionWord = self.settings.appendMode ? "Appended" : "Copied"
                        HUDPanel.shared.show(
                            message: "\(actionWord) transcript · \(trimmed.count) chars",
                            symbolName: "waveform"
                        )
                    }
                case .failure(let error):
                    if self.settings.showHUD {
                        HUDPanel.shared.show(message: error.localizedDescription, symbolName: "exclamationmark.triangle")
                    }
                }
            }
        }
    }
}
