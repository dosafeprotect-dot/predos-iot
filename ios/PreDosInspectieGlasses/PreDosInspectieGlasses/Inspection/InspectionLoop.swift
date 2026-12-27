import Foundation
import UIKit

@MainActor
final class InspectionLoop {
    private let api: PredosAPI
    private let glasses: GlassesBridging
    private let speech: SpeechCoach

    var inspection: InspectieDetail?
    var currentItemId: String?
    var paused = false
    var caption = ""
    var heard = ""
    var onChange: (() -> Void)?
    var onUnauthorized: (() -> Void)?
    private var handlingTurn = false
    private var listenRestartTask: Task<Void, Never>?

    init(api: PredosAPI, glasses: GlassesBridging, speech: SpeechCoach) {
        self.api = api
        self.glasses = glasses
        self.speech = speech
        speech.onPartial = { [weak self] text in
            self?.heard = text
            self?.onChange?()
        }
        speech.onFinal = { [weak self] text in
            Task { await self?.handleTranscript(text) }
        }
        speech.onListenEnded = { [weak self] recoverable in
            guard let self, recoverable, !self.handlingTurn else { return }
            self.scheduleListenRestart()
        }
    }

    func load(id: String) async throws {
        inspection = try await api.inspection(id: id)
        currentItemId = inspection?.items.first(where: { $0.assessment.isEmpty })?.id ?? inspection?.items.first?.id
        onChange?()
    }

    func startHandsFree() async {
        paused = false
        guard let item = currentItem else { return }
        let question = item.question ?? "Rubriek. \(item.prompt)"
        caption = question
        onChange?()
        await speech.speak("Hands-free brilinspectie is gestart. \(question)")
        listenIfNeeded()
    }

    func handleTranscript(_ transcript: String) async {
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let inspection else { return }
        if paused && !isResumeCommand(text) {
            scheduleListenRestart()
            return
        }
        handlingTurn = true
        heard = text
        onChange?()
        speech.stopListening()
        do {
            let image = await imageForTurn(transcript: text)
            let result = try await api.turn(
                inspectionId: inspection.id,
                transcript: text,
                currentItemId: currentItemId,
                imageDataUrl: image?.jpegDataURL()
            )
            currentItemId = result.currentItemId
            caption = result.spoken
            self.inspection = try await api.inspection(id: inspection.id)
            onChange?()
            if result.action == "pause" {
                paused = true
                await speech.speak(result.spoken)
                listenIfNeeded()
                return
            }
            if result.action == "resume" {
                paused = false
            }
            await speech.speak(result.spoken)
            if result.action == "complete" {
                _ = try await api.complete(inspectionId: inspection.id)
                handlingTurn = false
                return
            }
            handlingTurn = false
            listenIfNeeded()
        } catch {
            handlingTurn = false
            if let apiError = error as? PredosAPIError, apiError.isUnauthorized {
                onUnauthorized?()
                return
            }
            caption = error.localizedDescription
            onChange?()
            await speech.speak(error.localizedDescription)
            listenIfNeeded()
        }
    }

    private var currentItem: InspectieItem? {
        inspection?.items.first(where: { $0.id == currentItemId }) ?? inspection?.items.first
    }

    private func imageForTurn(transcript: String) async -> UIImage? {
        let normalized = transcript.lowercased()
        let wantsPhoto =
            normalized.contains("kijk mee") ||
            normalized.contains("foto") ||
            normalized.contains("bewaar beeld") ||
            normalized.contains("bewaar het beeld")
        let visual = currentItem?.visual ?? false
        guard wantsPhoto || visual else { return nil }
        if wantsPhoto {
            return try? await glasses.capturePhoto()
        }
        return glasses.currentFrame()
    }

    private func listenIfNeeded() {
        try? speech.startListening()
    }

    private func scheduleListenRestart() {
        listenRestartTask?.cancel()
        listenRestartTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled, !handlingTurn else { return }
            listenIfNeeded()
        }
    }

    private func isResumeCommand(_ text: String) -> Bool {
        let value = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return value == "hervat" || value.hasPrefix("hervat ") || value == "ga door" || value.hasPrefix("ga door ") || value == "verder" || value.hasPrefix("verder ") || value == "hervatten"
    }
}
