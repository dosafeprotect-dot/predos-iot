import AVFoundation
import Foundation

enum GlassesAudioSession {
    static func activateHandsFree() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .voiceChat,
            options: [.allowBluetooth, .allowBluetoothA2DP, .defaultToSpeaker]
        )
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        preferGlassesRoute()
    }

    static func activateSpokenGuidance() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .spokenAudio,
            options: [.allowBluetooth, .allowBluetoothA2DP, .defaultToSpeaker]
        )
        try session.setActive(true)
        preferGlassesRoute()
    }

    static func preferGlassesRoute() {
        let session = AVAudioSession.sharedInstance()
        let glasses = session.availableInputs?.first { input in
            let name = input.portName.lowercased()
            return name.contains("ray-ban") || name.contains("rayban") || name.contains("meta") || input.portType == .bluetoothHFP
        }
        if let glasses {
            try? session.setPreferredInput(glasses)
        }
    }

    static func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
