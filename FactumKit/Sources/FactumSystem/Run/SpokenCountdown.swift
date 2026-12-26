#if os(iOS) || os(watchOS)
import AVFoundation
import Foundation

/// Speaks a finished sentence during a run. Other audio is ducked while it speaks, and it works with
/// the screen locked (the app has the audio background mode).
@MainActor
public final class SpokenCountdown: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func speak(_ sentence: String, language: String? = Bundle.main.preferredLocalizations.first) {
        // Without a voice for the app's language the system voice would read the sentence in the wrong
        // one, so nothing is said.
        guard let voice = Self.voice(for: language ?? "en") else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: sentence)
        utterance.voice = voice
        synthesizer.speak(utterance)
    }

    /// A voice for an app language such as "de", "pt-BR" or "zh-Hant", preferring the person's own
    /// region. Nil when the system has none.
    public static func voice(for language: String) -> AVSpeechSynthesisVoice? {
        let wanted: String
        switch language {
        case "zh-Hant": wanted = "zh-TW"
        case "zh-Hans": wanted = "zh-CN"
        default: wanted = language
        }
        let base = wanted.split(separator: "-").first.map(String.init) ?? wanted
        let own = AVSpeechSynthesisVoice.currentLanguageCode()
        if own == wanted || (wanted == base && own.hasPrefix(base + "-")), let voice = AVSpeechSynthesisVoice(language: own) {
            return voice
        }
        let voices = AVSpeechSynthesisVoice.speechVoices()
        if let exact = voices.first(where: { $0.language == wanted }) { return exact }
        return AVSpeechSynthesisVoice(language: base == "en" ? "en-US" : wanted)
            ?? voices.first { $0.language.hasPrefix(base + "-") }
    }

    public func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        release()
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }

    /// Gives other audio its volume back.
    private func release() {
        guard !synthesizer.isSpeaking else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
#endif
