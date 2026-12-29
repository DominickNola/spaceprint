import Foundation
import AVFoundation

struct SweepSpec {
    let sampleRate: Double
    let durationSeconds: Double
    let startHz: Double
    let endHz: Double
    let passes: Int
    let tailSeconds: Double

    static let fieldDefault = SweepSpec(
        sampleRate: 48000,
        durationSeconds: 4.0,
        startHz: 25.0,
        endHz: 20000.0,
        passes: 3,
        tailSeconds: 2.5
    )

    static let quickSingle = SweepSpec(
        sampleRate: 48000,
        durationSeconds: 4.0,
        startHz: 25.0,
        endHz: 20000.0,
        passes: 1,
        tailSeconds: 2.5
    )
}

struct GeneratedSweepSequence {
    let spec: SweepSpec
    /// Mono emission buffer (played through iPad / portable speaker)
    let emissionBuffer: [Float]
    /// Single sweep reference
    let singleSweep: [Float]
    /// Matched Farina inverse filter (-6 dB/oct decay, normalized)
    let inverseFilter: [Float]
    /// Pilot chirp template (used for Roland R-05 clock-drift alignment)
    let pilotChirp: [Float]
    /// Expected sample distance between Pilot A and Pilot B
    let expectedPilotDeltaSamples: Int
    /// Expected start sample offset of each sweep relative to Pilot A
    let sweepOffsetsFromPilotA: [Int]
}

enum SweepGenerator {
    /// Generates a Farina logarithmic sine sweep and its matched inverse filter.
    static func makeSingleSweep(
        sampleRate: Double,
        duration: Double,
        f1: Double,
        f2: Double,
        amplitude: Float = 0.85
    ) -> (sweep: [Float], inverse: [Float]) {
        let count = Int((sampleRate * duration).rounded())
        let lnRatio = log(f2 / f1)
        let L = duration / lnRatio
        let fadeIn = min(Int(0.020 * sampleRate), count / 10)
        let fadeOut = min(Int(0.012 * sampleRate), count / 10)

        var sweep = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let phase = 2.0 * Double.pi * f1 * L * (exp(t / L) - 1.0)
            var sample = sin(phase)
            if i < fadeIn {
                sample *= 0.5 * (1.0 - cos(Double.pi * Double(i) / Double(fadeIn)))
            } else if i >= count - fadeOut {
                let rem = count - 1 - i
                sample *= 0.5 * (1.0 - cos(Double.pi * Double(rem) / Double(fadeOut)))
            }
            sweep[i] = Float(sample) * amplitude
        }

        // Farina inverse filter: time-reversed sweep with -6 dB/octave amplitude weighting
        var inverse = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let decay = exp(-t / L)
            inverse[i] = sweep[count - 1 - i] * Float(decay)
        }

        // Normalize inverse filter so self-convolution peaks at 1.0
        let selfConv = IRDeconvolver.fftConvolve(sweep, inverse)
        if let maxVal = selfConv.map({ abs($0) }).max(), maxVal > 1e-6 {
            let scale = 1.0 / maxVal
            for i in 0..<inverse.count {
                inverse[i] *= scale
            }
        }

        return (sweep, inverse)
    }

    /// Generates a short high-bandwidth pilot chirp (1.2 kHz -> 6 kHz) for split-device sync.
    static func makePilotChirp(sampleRate: Double, duration: Double = 0.08) -> [Float] {
        makeSingleSweep(sampleRate: sampleRate, duration: duration, f1: 1200.0, f2: 6000.0, amplitude: 0.75).sweep
    }

    /// Builds a complete sequence:
    /// [0.5s lead] [Pilot A] [0.4s gap] [Sweep 1 + tail] ... [Sweep N + tail] [Pilot B] [0.4s pad]
    static func makeSequence(spec: SweepSpec = .fieldDefault) -> GeneratedSweepSequence {
        let sr = spec.sampleRate
        let leadSamples = Int(0.5 * sr)
        let pilotGap = Int(0.4 * sr)
        let tailSamples = Int(spec.tailSeconds * sr)
        let padSamples = Int(0.4 * sr)

        let pilot = makePilotChirp(sampleRate: sr)
        let (sweep, inverse) = makeSingleSweep(
            sampleRate: sr,
            duration: spec.durationSeconds,
            f1: spec.startHz,
            f2: spec.endHz
        )

        var buffer: [Float] = []
        buffer.reserveCapacity(
            leadSamples + pilot.count * 2 + pilotGap + spec.passes * (sweep.count + tailSamples) + padSamples
        )

        buffer.append(contentsOf: repeatElement(0, count: leadSamples))
        let pilotAStart = buffer.count
        buffer.append(contentsOf: pilot)
        buffer.append(contentsOf: repeatElement(0, count: pilotGap))

        var sweepOffsets: [Int] = []
        for _ in 0..<spec.passes {
            sweepOffsets.append(buffer.count - pilotAStart)
            buffer.append(contentsOf: sweep)
            buffer.append(contentsOf: repeatElement(0, count: tailSamples))
        }

        let pilotBStart = buffer.count
        buffer.append(contentsOf: pilot)
        buffer.append(contentsOf: repeatElement(0, count: padSamples))

        return GeneratedSweepSequence(
            spec: spec,
            emissionBuffer: buffer,
            singleSweep: sweep,
            inverseFilter: inverse,
            pilotChirp: pilot,
            expectedPilotDeltaSamples: pilotBStart - pilotAStart,
            sweepOffsetsFromPilotA: sweepOffsets
        )
    }
}

// MARK: - Stereo 24-bit PCM WAV Encoder & Decoder

enum WAVCodec {
    enum CodecError: Error, LocalizedError {
        case invalidFile
        case emptyAudio

        var errorDescription: String? {
            switch self {
            case .invalidFile: return "Could not read audio file."
            case .emptyAudio: return "Audio buffer is empty."
            }
        }
    }

    /// Encodes stereo Float buffers (-1...1) as a standard 24-bit PCM stereo WAV.
    static func encodeStereo24BitWAV(left: [Float], right: [Float], sampleRate: Int = 48000) throws -> Data {
        let frames = min(left.count, right.count)
        guard frames > 0 else { throw CodecError.emptyAudio }

        let channels: UInt16 = 2
        let bitsPerSample: UInt16 = 24
        let blockAlign: UInt16 = channels * (bitsPerSample / 8)
        let byteRate: UInt32 = UInt32(sampleRate) * UInt32(blockAlign)
        let dataSize: UInt32 = UInt32(frames) * UInt32(blockAlign)

        var data = Data(capacity: 44 + Int(dataSize))
        func appendASCII(_ str: String) {
            data.append(contentsOf: str.utf8)
        }
        func appendUInt16(_ val: UInt16) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt32(_ val: UInt32) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendUInt32(36 + dataSize)
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16)
        appendUInt16(1) // PCM
        appendUInt16(channels)
        appendUInt32(UInt32(sampleRate))
        appendUInt32(byteRate)
        appendUInt16(blockAlign)
        appendUInt16(bitsPerSample)
        appendASCII("data")
        appendUInt32(dataSize)

        let scale = Float(8388607.0) // 2^23 - 1
        for i in 0..<frames {
            for sample in [left[i], right[i]] {
                let clamped = max(-1.0, min(1.0, sample))
                let intVal = Int32((clamped * scale).rounded())
                data.append(UInt8(intVal & 0xff))
                data.append(UInt8((intVal >> 8) & 0xff))
                data.append(UInt8((intVal >> 16) & 0xff))
            }
        }
        return data
    }

    /// Reads any AVAudioFile-supported recording (e.g. Roland R-05 24-bit 48/96kHz WAV) into stereo Float arrays.
    static func readStereoAudio(from url: URL) throws -> (left: [Float], right: [Float], sampleRate: Double) {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        let frameCount = AVAudioFrameCount(file.length)
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            throw CodecError.invalidFile
        }
        try file.read(into: buffer)
        guard let channelData = buffer.floatChannelData else {
            throw CodecError.invalidFile
        }
        let n = Int(buffer.frameLength)
        let left = Array(UnsafeBufferPointer(start: channelData[0], count: n))
        let right: [Float]
        if format.channelCount >= 2 {
            right = Array(UnsafeBufferPointer(start: channelData[1], count: n))
        } else {
            right = left
        }
        return (left, right, format.sampleRate)
    }
}
