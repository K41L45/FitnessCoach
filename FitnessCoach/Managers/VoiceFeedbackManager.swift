import AVFoundation
import Foundation

final class VoiceFeedbackManager: NSObject {
    private let synthesizer = AVSpeechSynthesizer()
    var isEnabled: Bool = true

    override init() {
        super.init()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers, .duckOthers])
        try? session.setActive(true, options: [])
    }

    // Interrupts current speech and speaks immediately (for coaching corrections)
    func speak(_ text: String) {
        guard isEnabled, !text.isEmpty else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .word) }
        synthesizer.speak(makeUtterance(text, rate: 0.50, pitch: 1.05))
    }

    // Speaks only when synthesizer is idle (for rep counts — avoids piling up)
    func speakIfFree(_ text: String) {
        guard isEnabled, !synthesizer.isSpeaking, !text.isEmpty else { return }
        synthesizer.speak(makeUtterance(text, rate: 0.52, pitch: 1.0))
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func makeUtterance(_ text: String, rate: Float, pitch: Float) -> AVSpeechUtterance {
        let u = AVSpeechUtterance(string: text)
        // Use Siri-quality compact voice when available, fall back gracefully
        u.voice = AVSpeechSynthesisVoice(identifier: "com.apple.voice.compact.en-US.Samantha")
               ?? AVSpeechSynthesisVoice(language: "en-US")
        u.rate            = rate
        u.pitchMultiplier = pitch
        u.volume          = 1.0
        return u
    }
}
