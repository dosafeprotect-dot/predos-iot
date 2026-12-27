import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechCoach: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "nl-BE"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var speakContinuation: CheckedContinuation<Void, Never>?
    private var listenGeneration = 0
    var onPartial: ((String) -> Void)?
    var onFinal: ((String) -> Void)?
    var onListenEnded: ((Bool) -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        let mic = await AVAudioApplication.requestRecordPermission()
        return speech && mic
    }

    func speak(_ text: String) async {
        stopListening()
        finishSpeaking()
        try? GlassesAudioSession.activateSpokenGuidance()
        GlassesAudioSession.preferGlassesRoute()
        await withCheckedContinuation { continuation in
            speakContinuation = continuation
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: "nl-BE") ?? AVSpeechSynthesisVoice(language: "nl-NL")
            utterance.rate = 0.48
            synthesizer.speak(utterance)
        }
    }

    func startListening() throws {
        stopListening()
        listenGeneration += 1
        let generation = listenGeneration
        try GlassesAudioSession.activateHandsFree()
        GlassesAudioSession.preferGlassesRoute()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = false
        self.request = request
        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        audioEngine.prepare()
        try audioEngine.start()
        task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                guard generation == self.listenGeneration else { return }
                if let result {
                    let text = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.onFinal?(text)
                    } else {
                        self.onPartial?(text)
                    }
                }
                if error != nil {
                    let recoverable = self.isRecoverable(error)
                    self.stopListening()
                    self.onListenEnded?(recoverable)
                }
            }
        }
    }

    func stopListening() {
        listenGeneration += 1
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.finishSpeaking()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.finishSpeaking()
        }
    }

    private func finishSpeaking() {
        speakContinuation?.resume()
        speakContinuation = nil
    }

    private func isRecoverable(_ error: Error?) -> Bool {
        guard let error else { return true }
        let text = error.localizedDescription.lowercased()
        return !text.contains("denied") && !text.contains("not authorized")
    }
}
