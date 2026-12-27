import AVFoundation
import Foundation
import Speech

/// Local speech-to-text transcription using Apple's Speech framework (`SFSpeechRecognizer`).
public final class SpeechTranscriptionService: ObservableObject {
    public enum SpeechError: LocalizedError {
        case recognizerUnavailable
        case onDeviceUnavailable
        case permissionDenied

        public var errorDescription: String? {
            switch self {
            case .recognizerUnavailable:
                return "Speech recognizer is unavailable for the current locale."
            case .onDeviceUnavailable:
                return "On-device speech recognition is not available for this locale."
            case .permissionDenied:
                return "Microphone or Speech Recognition permission was denied."
            }
        }
    }

    @Published public private(set) var isRecording: Bool = false
    @Published public private(set) var liveTranscript: String = ""

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let speechRecognizer: SFSpeechRecognizer?

    public init(locale: Locale = .current) {
        self.speechRecognizer = SFSpeechRecognizer(locale: locale)
    }

    public func start(
        onDeviceOnly: Bool,
        onPartial: ((String) -> Void)? = nil,
        onFinish: @escaping (Result<String, Error>) -> Void
    ) {
        guard !isRecording else { return }

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            onFinish(.failure(SpeechError.recognizerUnavailable))
            return
        }

        if onDeviceOnly && !recognizer.supportsOnDeviceRecognition {
            onFinish(.failure(SpeechError.onDeviceUnavailable))
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if onDeviceOnly {
            request.requiresOnDeviceRecognition = true
        }
        self.recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            request.append(buffer)
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            cleanup()
            onFinish(.failure(error))
            return
        }

        DispatchQueue.main.async {
            self.isRecording = true
            self.liveTranscript = ""
        }

        var deliveredFinal = false
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            if let result = result {
                let text = result.bestTranscription.formattedString
                DispatchQueue.main.async {
                    self.liveTranscript = text
                    onPartial?(text)
                }
                if result.isFinal && !deliveredFinal {
                    deliveredFinal = true
                    self.cleanup()
                    DispatchQueue.main.async {
                        onFinish(.success(text))
                    }
                }
            }
            if let error = error, !deliveredFinal {
                deliveredFinal = true
                let fallback = self.liveTranscript
                self.cleanup()
                DispatchQueue.main.async {
                    if !fallback.isEmpty {
                        onFinish(.success(fallback))
                    } else {
                        onFinish(.failure(error))
                    }
                }
            }
        }
    }

    public func stop() {
        guard isRecording else { return }
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
    }

    private func cleanup() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest = nil
        recognitionTask = nil
        DispatchQueue.main.async {
            self.isRecording = false
        }
    }
}
