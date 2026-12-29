import Foundation

enum CaptureMode: String, Codable, CaseIterable, Identifiable {
    case sweep = "SWEEP"
    case r05Import = "R-05 IMPORT"
    case transient = "TRANSIENT"

    var id: String { rawValue }

    var protocolTag: String {
        switch self {
        case .sweep: return "sweep"
        case .r05Import: return "r05_split"
        case .transient: return "transient"
        }
    }

    var subtitle: String {
        switch self {
        case .sweep: return "Play & capture log sweep with iPad mic"
        case .r05Import: return "Play pilot sweep + import Roland R-05 SD WAV"
        case .transient: return "Stealth clap, balloon pop, or clave tap"
        }
    }
}

enum InputCaptureMode: String, Codable, CaseIterable, Identifiable {
    case builtInStereo = "IPAD STEREO"
    case rawMeasurement = "RAW MEASURE"

    var id: String { rawValue }
}

enum AuditionStimulus: String, CaseIterable, Identifiable {
    case snare = "SNARE"
    case synth = "SYNTH"
    case vocal = "VOCAL"

    var id: String { rawValue }
}

struct IRShapingParams: Codable, Equatable {
    /// Gain trim in dB (-12 to +12)
    var trimDB: Double = 0.0
    /// Per-band noise floor tail cleanup amount (0.0 to 1.0)
    var tailClean: Double = 0.45
    /// Warmth / brightness spectral tilt EQ in dB (-6 to +6)
    var tiltEQ: Double = 0.0
    /// Mid/Side stereo width multiplier (0.0 = mono, 1.0 = 100%, 2.0 = 200%)
    var width: Double = 1.0
}

struct SpaceCapture: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var location: String = "New Orleans, LA"
    var createdAt: Date = Date()
    var captureMode: CaptureMode = .sweep
    var sampleRate: Double = 48000
    var bitDepth: Int = 24
    var channels: Int = 2
    var durationSeconds: Double = 2.0
    var rt60Seconds: Double = 1.84
    var preDelayMs: Double = 12.0
    var snrDB: Double = 64.0
    var noiseRejectPasses: Int = 3
    var clockDriftPPM: Double? = nil
    var wavFilename: String
    var photoFilename: String? = nil
    var shaping: IRShapingParams = IRShapingParams()

    /// Downsampled signed waveform peaks (-1...1) for the scope display
    var waveformPreview: [Float] = []
    /// Downsampled logarithmic Schroeder decay curve in dB (-72...0)
    var decayCurveDB: [Float] = []

    var formattedRT60: String {
        String(format: "%.2fs", rt60Seconds)
    }

    var shortRT60: String {
        String(format: "%.1fs", rt60Seconds)
    }

    var formattedTime: String {
        let f = DateFormatter()
        f.dateFormat = "hh:mm a"
        return f.string(from: createdAt)
    }
}
