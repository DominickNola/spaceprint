import Foundation
import AVFoundation

/// Synthesizes dry test stimuli (Snare, Synth Chord, Vocal Formant) and convolves them
/// with the active impulse response for instant headphone auditioning right on location.
@MainActor
final class AuditionPlayer: ObservableObject {
    @Published var activeStimulus: AuditionStimulus? = nil

    private var engine = AVAudioEngine()
    private var player = AVAudioPlayerNode()

    func preview(stimulus: AuditionStimulus, irLeft: [Float], irRight: [Float], sampleRate: Double = 48000) {
        stop()
        activeStimulus = stimulus

        let dry = synthesizeDryStimulus(stimulus, sampleRate: sampleRate)
        let wetL = IRDeconvolver.fftConvolve(dry, irLeft)
        let wetR = IRDeconvolver.fftConvolve(dry, irRight)
        let n = min(wetL.count, wetR.count)
        guard n > 0 else {
            activeStimulus = nil
            return
        }

        // Mix 55% dry + 45% wet and normalize safely to -1.5 dBFS
        var outL = [Float](repeating: 0, count: n)
        var outR = [Float](repeating: 0, count: n)
        var peak: Float = 0.0001
        for i in 0..<n {
            let d = i < dry.count ? dry[i] : 0
            let l = 0.55 * d + 0.45 * wetL[i]
            let r = 0.55 * d + 0.45 * wetR[i]
            outL[i] = l
            outR[i] = r
            peak = max(peak, max(abs(l), abs(r)))
        }
        let scale = 0.84 / peak
        for i in 0..<n {
            outL[i] *= scale
            outR[i] *= scale
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            engine = AVAudioEngine()
            player = AVAudioPlayerNode()
            engine.attach(player)

            let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
            engine.connect(player, to: engine.mainMixerNode, format: format)

            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)) else {
                return
            }
            buffer.frameLength = AVAudioFrameCount(n)
            if let ch0 = buffer.floatChannelData?[0], let ch1 = buffer.floatChannelData?[1] {
                outL.withUnsafeBufferPointer { ch0.update(from: $0.baseAddress!, count: n) }
                outR.withUnsafeBufferPointer { ch1.update(from: $0.baseAddress!, count: n) }
            }

            try engine.start()
            player.scheduleBuffer(buffer) { [weak self] in
                Task { @MainActor in
                    if self?.activeStimulus == stimulus {
                        self?.activeStimulus = nil
                    }
                }
            }
            player.play()
        } catch {
            activeStimulus = nil
        }
    }

    func stop() {
        player.stop()
        engine.stop()
        activeStimulus = nil
    }

    // MARK: - Dry Test Stimuli Synthesis

    private func synthesizeDryStimulus(_ stimulus: AuditionStimulus, sampleRate: Double) -> [Float] {
        switch stimulus {
        case .snare:
            // Punchy dry acoustic snare burst (180 Hz body + crisp band-shaped snare wire snap)
            let n = Int(0.24 * sampleRate)
            var out = [Float](repeating: 0, count: n)
            var seed: UInt64 = 0x5EED1234
            for i in 0..<n {
                let t = Double(i) / sampleRate
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let noise = Float(Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max))
                let bodyFreq = 195.0 * exp(-t * 14.0) + 140.0
                let body = Float(sin(2.0 * .pi * bodyFreq * t) * exp(-t * 28.0))
                let snap = noise * Float(exp(-t * 22.0))
                out[i] = 0.55 * body + 0.65 * snap
            }
            return out

        case .synth:
            // Warm electric-piano / Rhodes Minor 9 stab (C4, Eb4, G4, Bb4, D5)
            let n = Int(0.65 * sampleRate)
            let freqs = [261.63, 311.13, 392.00, 466.16, 587.33]
            var out = [Float](repeating: 0, count: n)
            for i in 0..<n {
                let t = Double(i) / sampleRate
                let attack = min(1.0, t / 0.008)
                let decay = exp(-t * 4.2)
                var sum = 0.0
                for f in freqs {
                    sum += sin(2.0 * .pi * f * t) + 0.22 * sin(2.0 * .pi * f * 2.0 * t) * exp(-t * 9.0)
                }
                out[i] = Float((sum / Double(freqs.count)) * attack * decay * 0.85)
            }
            return out

        case .vocal:
            // Resonant formant "Ah" vocal phrase (two syllables) to expose midrange room color
            let n = Int(0.75 * sampleRate)
            var out = [Float](repeating: 0, count: n)
            let f0 = 220.0
            let formants: [(freq: Double, amp: Double)] = [(730, 1.0), (1090, 0.55), (2440, 0.22)]
            for i in 0..<n {
                let t = Double(i) / sampleRate
                let env1 = t < 0.28 ? sin(.pi * t / 0.28) : 0.0
                let env2 = (t > 0.34 && t < 0.68) ? sin(.pi * (t - 0.34) / 0.34) : 0.0
                let env = max(env1, env2)
                let vibrato = 1.0 + 0.008 * sin(2.0 * .pi * 5.2 * t)
                let pitch = f0 * vibrato * (t > 0.34 ? 1.122 : 1.0)
                var v = 0.0
                for k in 1...14 {
                    let fk = pitch * Double(k)
                    var gain = 0.0
                    for form in formants {
                        let d = (fk - form.freq) / 140.0
                        gain += form.amp * exp(-d * d)
                    }
                    v += gain * sin(2.0 * .pi * fk * t)
                }
                out[i] = Float(v * env * 0.22)
            }
            return out
        }
    }
}
