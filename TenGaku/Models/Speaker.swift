import AVFoundation

/// Shared text-to-speech helper for reading vocabulary words aloud.
enum Speaker {
    private static let synthesizer = AVSpeechSynthesizer()

    static func speak(_ text: String, language: String = "ja-JP") {
        synthesizer.stopSpeaking(at: .immediate)

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        synthesizer.speak(utterance)
    }
}
