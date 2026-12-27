import AppKit
import Foundation

/// Captures screen regions using macOS's native interactive selector (`screencapture`)
/// and reads images from the system pasteboard.
public final class ScreenCaptureService {
    public init() {}

    /// Launches the native macOS crosshair selection UI (`screencapture -i -x`).
    /// Returns `nil` if the user pressed Escape to cancel.
    public func captureInteractiveRegion(completion: @escaping (Result<CGImage?, Error>) -> Void) {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("snaptext-capture-\(UUID().uuidString).png")

        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            // -i: interactive selection, -x: mute shutter sound, -t png: lossless PNG
            process.arguments = ["-i", "-x", "-t", "png", tempURL.path]

            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
                return
            }

            defer {
                try? FileManager.default.removeItem(at: tempURL)
            }

            // If cancelled (Escape), screencapture exits 0 or 1 without creating the file.
            guard FileManager.default.fileExists(atPath: tempURL.path),
                  let nsImage = NSImage(contentsOf: tempURL),
                  let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                DispatchQueue.main.async {
                    completion(.success(nil))
                }
                return
            }

            DispatchQueue.main.async {
                completion(.success(cgImage))
            }
        }
    }

    /// Reads an image from `NSPasteboard.general` if one is present.
    public func grabClipboardImage() -> CGImage? {
        let pb = NSPasteboard.general
        guard let image = NSImage(pasteboard: pb) else {
            return nil
        }
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}
