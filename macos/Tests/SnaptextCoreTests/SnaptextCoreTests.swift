import Testing
import AppKit
@testable import SnaptextCore

@Suite("SnaptextCore Tests")
struct SnaptextCoreTests {

    @Test("Preserves reading order and line breaks")
    func formatPreservesReadingOrderAndLineBreaks() {
        // Vision coordinates: bottom-left origin (larger midY is higher on screen).
        let lines = [
            RecognizedLine(text: "Second line", confidence: 0.95, boundingBox: CGRect(x: 0.1, y: 0.5, width: 0.4, height: 0.05)),
            RecognizedLine(text: "First line", confidence: 0.98, boundingBox: CGRect(x: 0.1, y: 0.8, width: 0.4, height: 0.05))
        ]

        let result = VisionOCRService.format(
            lines: lines,
            preserveLineBreaks: true,
            flagLowConfidence: false,
            confidenceThreshold: 0.6
        )

        #expect(result.text == "First line\nSecond line")
        #expect(result.lineCount == 2)
        #expect(result.flaggedCount == 0)
    }

    @Test("Flags low-confidence lines with [?]")
    func formatFlagsLowConfidenceLines() {
        let lines = [
            RecognizedLine(text: "Clear text", confidence: 0.92, boundingBox: CGRect(x: 0.1, y: 0.8, width: 0.4, height: 0.05)),
            RecognizedLine(text: "Blurry text", confidence: 0.42, boundingBox: CGRect(x: 0.1, y: 0.7, width: 0.4, height: 0.05))
        ]

        let result = VisionOCRService.format(
            lines: lines,
            preserveLineBreaks: true,
            flagLowConfidence: true,
            confidenceThreshold: 0.6
        )

        #expect(result.text == "Clear text\nBlurry text [?]")
        #expect(result.flaggedCount == 1)
    }

    @Test("Unwraps paragraphs when preserveLineBreaks is false")
    func formatUnwrapsParagraphs() {
        let lines = [
            RecognizedLine(text: "This is a sentence", confidence: 0.99, boundingBox: CGRect(x: 0.1, y: 0.80, width: 0.6, height: 0.04)),
            RecognizedLine(text: "that wraps to line two.", confidence: 0.99, boundingBox: CGRect(x: 0.1, y: 0.75, width: 0.6, height: 0.04)),
            RecognizedLine(text: "New paragraph here.", confidence: 0.99, boundingBox: CGRect(x: 0.1, y: 0.60, width: 0.6, height: 0.04))
        ]

        let result = VisionOCRService.format(
            lines: lines,
            preserveLineBreaks: false,
            flagLowConfidence: false,
            confidenceThreshold: 0.6
        )

        #expect(result.text == "This is a sentence that wraps to line two.\n\nNew paragraph here.")
    }

    @Test("Vision OCR reads synthetic image")
    func visionOCRRendersAndReadsSyntheticImage() throws {
        let size = NSSize(width: 640, height: 140)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 36, weight: .regular),
            .foregroundColor: NSColor.black
        ]
        "Warranty Claim BA7763".draw(at: NSPoint(x: 32, y: 48), withAttributes: attrs)
        image.unlockFocus()

        let service = VisionOCRService()
        let result = try service.recognize(image: image)
        #expect(result.text.contains("Warranty Claim"))
        #expect(result.text.contains("BA7763"))
    }

    @Test("Capture history preview truncates long text")
    func captureHistoryPreviewTruncatesLongText() {
        let longText = String(repeating: "a", count: 80)
        let item = CaptureHistoryItem(text: longText, source: .screen)
        #expect(item.preview.hasSuffix("…"))
        #expect(item.preview.count <= 46)
    }
}
