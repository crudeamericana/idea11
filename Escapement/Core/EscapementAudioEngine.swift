import Foundation
import AVFoundation

@MainActor
final class EscapementAudioEngine {
    var isEnabled: Bool = true
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var format: AVAudioFormat?
    private var isAvailable: Bool = true

    func playTick(stiffness: Double = 220.0, velocity: Double = 2.0, accent: Bool = false) {
        guard isEnabled, isAvailable else { return }
        ensureStarted()
        guard let player, let format, let engine, engine.isRunning else { return }

        let sr = format.sampleRate
        let duration = accent ? 0.022 : 0.014
        let frameCount = AVAudioFrameCount(max(64, Int(sr * duration)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount
        guard let ch = buffer.floatChannelData?[0] else { return }

        let baseFreq = min(2400.0, max(620.0, 740.0 + sqrt(max(10.0, stiffness)) * 34.0))
        let gain = Float(min(0.28, max(0.05, 0.09 + min(1.0, abs(velocity) / 8.0) * 0.14))) * (accent ? 1.25 : 0.85)
        let decayRate = accent ? 220.0 : 340.0

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sr
            let env = exp(-decayRate * t)
            let tone = sin(2.0 * Double.pi * baseFreq * t) + 0.35 * sin(2.0 * Double.pi * (baseFreq * 2.71) * t)
            ch[i] = Float(tone * env) * gain
        }

        player.scheduleBuffer(buffer, completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    func playSettle() {
        playTick(stiffness: 110.0, velocity: 1.0, accent: false)
    }

    func shutdown() {
        player?.stop()
        engine?.stop()
        engine = nil
        player = nil
    }

    private func ensureStarted() {
        if let engine, engine.isRunning { return }
        let newEngine = AVAudioEngine()
        let newPlayer = AVAudioPlayerNode()
        let fmt = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
        guard let fmt else {
            isAvailable = false
            return
        }
        newEngine.attach(newPlayer)
        newEngine.connect(newPlayer, to: newEngine.mainMixerNode, format: fmt)
        newEngine.prepare()
        do {
            try newEngine.start()
            self.engine = newEngine
            self.player = newPlayer
            self.format = fmt
        } catch {
            // Gracefully silence audio on headless VMs or missing output hardware
            isAvailable = false
            self.engine = nil
            self.player = nil
        }
    }
}
