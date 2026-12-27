import Foundation
import Vision
import AppKit

/// Result of an OCR pass over an image.
public struct OCRResult: Equatable {
    public let text: String
    public let lineCount: Int
    public let characterCount: Int
    public let flaggedCount: Int
    public let averageConfidence: Double

    public init(
        text: String,
        lineCount: Int,
        characterCount: Int,
        flaggedCount: Int,
        averageConfidence: Double
    ) {
        self.text = text
        self.lineCount = lineCount
        self.characterCount = characterCount
        self.flaggedCount = flaggedCount
        self.averageConfidence = averageConfidence
    }
}

/// Recognized line prior to formatting.
public struct RecognizedLine: Equatable {
    public let text: String
    public let confidence: Double
    /// Normalized Vision bounding box (origin at bottom-left, 0...1).
    public let boundingBox: CGRect

    public init(text: String, confidence: Double, boundingBox: CGRect) {
        self.text = text
        self.confidence = confidence
        self.boundingBox = boundingBox
    }
}

/// Local OCR powered by Apple's Vision framework (`VNRecognizeTextRequest`).
public final class VisionOCRService {
    public enum OCRError: LocalizedError {
        case failedToCreateCGImage
        case visionFailed(Error)

        public var errorDescription: String? {
            switch self {
            case .failedToCreateCGImage:
                return "Could not read image data for text recognition."
            case .visionFailed(let error):
                return "Text recognition failed: \(error.localizedDescription)"
            }
        }
    }

    public init() {}

    public func recognize(
        image: NSImage,
        preserveLineBreaks: Bool = true,
        flagLowConfidence: Bool = false,
        confidenceThreshold: Double = 0.6
    ) throws -> OCRResult {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw OCRError.failedToCreateCGImage
        }
        return try recognize(
            cgImage: cgImage,
            preserveLineBreaks: preserveLineBreaks,
            flagLowConfidence: flagLowConfidence,
            confidenceThreshold: confidenceThreshold
        )
    }

    public func recognize(
        cgImage: CGImage,
        preserveLineBreaks: Bool = true,
        flagLowConfidence: Bool = false,
        confidenceThreshold: Double = 0.6
    ) throws -> OCRResult {
        var recognizedLines: [RecognizedLine] = []
        var requestError: Error?

        let request = VNRecognizeTextRequest { request, error in
            if let error = error {
                requestError = error
                return
            }
            let observations = request.results as? [VNRecognizedTextObservation] ?? []
            for obs in observations {
                guard let candidate = obs.topCandidates(1).first else { continue }
                let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                recognizedLines.append(
                    RecognizedLine(
                        text: trimmed,
                        confidence: Double(candidate.confidence),
                        boundingBox: obs.boundingBox
                    )
                )
            }
        }

        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        if #available(macOS 13.0, *) {
            request.automaticallyDetectsLanguage = true
        }

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            throw OCRError.visionFailed(error)
        }

        if let requestError = requestError {
            throw OCRError.visionFailed(requestError)
        }

        return Self.format(
            lines: recognizedLines,
            preserveLineBreaks: preserveLineBreaks,
            flagLowConfidence: flagLowConfidence,
            confidenceThreshold: confidenceThreshold
        )
    }

    /// Formats recognized Vision lines into clean clipboard-ready text.
    /// Exposed as static for deterministic unit testing.
    public static func format(
        lines: [RecognizedLine],
        preserveLineBreaks: Bool,
        flagLowConfidence: Bool,
        confidenceThreshold: Double
    ) -> OCRResult {
        guard !lines.isEmpty else {
            return OCRResult(text: "", lineCount: 0, characterCount: 0, flaggedCount: 0, averageConfidence: 0)
        }

        // Vision uses bottom-left origin: sort top-to-bottom (higher midY first), then left-to-right.
        let sorted = lines.sorted { lhs, rhs in
            let yDiff = abs(lhs.boundingBox.midY - rhs.boundingBox.midY)
            let lineHeight = max(lhs.boundingBox.height, rhs.boundingBox.height, 0.01)
            if yDiff < lineHeight * 0.5 {
                return lhs.boundingBox.minX < rhs.boundingBox.minX
            }
            return lhs.boundingBox.midY > rhs.boundingBox.midY
        }

        var flaggedCount = 0
        var totalConfidence = 0.0
        var formattedLines: [String] = []

        for line in sorted {
            totalConfidence += line.confidence
            if flagLowConfidence && line.confidence < confidenceThreshold {
                flaggedCount += 1
                formattedLines.append("\(line.text) [?]")
            } else {
                formattedLines.append(line.text)
            }
        }

        let joined: String
        if preserveLineBreaks {
            joined = formattedLines.joined(separator: "\n")
        } else {
            joined = unwrapParagraphs(sorted: sorted, formattedLines: formattedLines)
        }

        let avg = totalConfidence / Double(sorted.count)
        return OCRResult(
            text: joined,
            lineCount: sorted.count,
            characterCount: joined.count,
            flaggedCount: flaggedCount,
            averageConfidence: avg
        )
    }

    private static func unwrapParagraphs(sorted: [RecognizedLine], formattedLines: [String]) -> String {
        guard !formattedLines.isEmpty else { return "" }
        var paragraphs: [String] = [formattedLines[0]]

        for i in 1..<formattedLines.count {
            let prevBox = sorted[i - 1].boundingBox
            let currBox = sorted[i].boundingBox
            let verticalGap = prevBox.minY - currBox.maxY
            let lineHeight = max(prevBox.height, currBox.height, 0.01)

            // Large vertical gap indicates a new paragraph.
            if verticalGap > lineHeight * 0.85 {
                paragraphs.append(formattedLines[i])
            } else {
                let lastIndex = paragraphs.count - 1
                paragraphs[lastIndex] += " " + formattedLines[i]
            }
        }

        return paragraphs.joined(separator: "\n\n")
    }
}
