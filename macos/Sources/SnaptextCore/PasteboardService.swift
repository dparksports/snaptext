import AppKit
import ApplicationServices
import Foundation

public struct CaptureHistoryItem: Identifiable, Equatable {
    public let id: UUID
    public let text: String
    public let source: Source
    public let timestamp: Date

    public enum Source: String {
        case screen = "Screen"
        case clipboard = "Clipboard"
        case speech = "Speech"
    }

    public init(id: UUID = UUID(), text: String, source: Source, timestamp: Date = Date()) {
        self.id = id
        self.text = text
        self.source = source
        self.timestamp = timestamp
    }

    public var preview: String {
        let singleLine = text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if singleLine.count <= 48 {
            return singleLine
        }
        return String(singleLine.prefix(45)) + "…"
    }
}

/// Manages clipboard writes, append mode, capture history, and optional Cmd+V auto-paste.
public final class PasteboardService: ObservableObject {
    public static let shared = PasteboardService()

    @Published public private(set) var history: [CaptureHistoryItem] = []
    private let maxHistory = 10

    public init() {}

    /// Writes `text` to `NSPasteboard.general` (or appends to existing text when `append` is true)
    /// and records it in recent history.
    @discardableResult
    public func write(
        text: String,
        source: CaptureHistoryItem.Source,
        append: Bool,
        autoPaste: Bool
    ) -> String {
        let pb = NSPasteboard.general
        let finalText: String

        if append, let existing = pb.string(forType: .string), !existing.isEmpty {
            finalText = existing + "\n" + text
        } else {
            finalText = text
        }

        pb.clearContents()
        pb.setString(finalText, forType: .string)

        let item = CaptureHistoryItem(text: text, source: source)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.history.insert(item, at: 0)
            if self.history.count > self.maxHistory {
                self.history.removeLast(self.history.count - self.maxHistory)
            }
        }

        if autoPaste {
            triggerPasteIfTrusted()
        }

        return finalText
    }

    public func copyHistoryItem(_ item: CaptureHistoryItem, autoPaste: Bool) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(item.text, forType: .string)
        if autoPaste {
            triggerPasteIfTrusted()
        }
    }

    public func clearHistory() {
        DispatchQueue.main.async { [weak self] in
            self?.history.removeAll()
        }
    }

    /// Synthesizes Cmd+V into the active application if Accessibility permission is granted.
    public func triggerPasteIfTrusted() {
        guard AXIsProcessTrusted() else { return }

        // Slight delay so the target app regains focus after menu/hotkey dismissal.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let source = CGEventSource(stateID: .hidSystemState)
            let vKeyCode: CGKeyCode = 9 // 'v' on US ANSI layout
            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false) else {
                return
            }
            keyDown.flags = .maskCommand
            keyUp.flags = .maskCommand
            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)
        }
    }
}
