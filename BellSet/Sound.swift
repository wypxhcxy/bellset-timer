import AudioToolbox
import AVFoundation
import Foundation

final class SoundPlayer {
    static let shared = SoundPlayer()
    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()

    func preview(soundID: String) {
        guard let file = SoundCatalog.option(soundID).fileName,
              let url = Bundle.main.url(forResource: file, withExtension: nil) else {
            AudioServicesPlaySystemSound(1005)
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: url)
            player?.play()
        } catch {
            AudioServicesPlaySystemSound(1005)
        }
    }

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = 0.52
        synthesizer.speak(utterance)
    }
}
