import Foundation
import Combine

/// Persistent user preferences for Snaptext.
public final class AppSettings: ObservableObject {
    public static let shared = AppSettings()

    private enum Keys {
        static let autoPaste = "snaptext.autoPaste"
        static let appendMode = "snaptext.appendMode"
        static let preserveLineBreaks = "snaptext.preserveLineBreaks"
        static let flagLowConfidence = "snaptext.flagLowConfidence"
        static let lowConfidenceThreshold = "snaptext.lowConfidenceThreshold"
        static let onDeviceSpeechOnly = "snaptext.onDeviceSpeechOnly"
        static let showHUD = "snaptext.showHUD"
        static let launchAtLogin = "snaptext.launchAtLogin"
    }

    private let defaults: UserDefaults

    @Published public var autoPaste: Bool {
        didSet { defaults.set(autoPaste, forKey: Keys.autoPaste) }
    }

    @Published public var appendMode: Bool {
        didSet { defaults.set(appendMode, forKey: Keys.appendMode) }
    }

    @Published public var preserveLineBreaks: Bool {
        didSet { defaults.set(preserveLineBreaks, forKey: Keys.preserveLineBreaks) }
    }

    @Published public var flagLowConfidence: Bool {
        didSet { defaults.set(flagLowConfidence, forKey: Keys.flagLowConfidence) }
    }

    @Published public var lowConfidenceThreshold: Double {
        didSet { defaults.set(lowConfidenceThreshold, forKey: Keys.lowConfidenceThreshold) }
    }

    @Published public var onDeviceSpeechOnly: Bool {
        didSet { defaults.set(onDeviceSpeechOnly, forKey: Keys.onDeviceSpeechOnly) }
    }

    @Published public var showHUD: Bool {
        didSet { defaults.set(showHUD, forKey: Keys.showHUD) }
    }

    @Published public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.autoPaste = defaults.object(forKey: Keys.autoPaste) as? Bool ?? false
        self.appendMode = defaults.object(forKey: Keys.appendMode) as? Bool ?? false
        self.preserveLineBreaks = defaults.object(forKey: Keys.preserveLineBreaks) as? Bool ?? true
        self.flagLowConfidence = defaults.object(forKey: Keys.flagLowConfidence) as? Bool ?? false
        self.lowConfidenceThreshold = defaults.object(forKey: Keys.lowConfidenceThreshold) as? Double ?? 0.6
        self.onDeviceSpeechOnly = defaults.object(forKey: Keys.onDeviceSpeechOnly) as? Bool ?? true
        self.showHUD = defaults.object(forKey: Keys.showHUD) as? Bool ?? true
        self.launchAtLogin = defaults.object(forKey: Keys.launchAtLogin) as? Bool ?? false
    }
}
