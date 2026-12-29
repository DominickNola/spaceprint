import Foundation
import UIKit

@MainActor
final class SpaceLibraryStore: ObservableObject {
    @Published var captures: [SpaceCapture] = []
    @Published var selectedID: UUID?

    private let rootDir: URL
    private let indexURL: URL

    var selectedCapture: SpaceCapture? {
        captures.first(where: { $0.id == selectedID }) ?? captures.first
    }

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.rootDir = docs.appendingPathComponent("SpaceprintLibrary", isDirectory: true)
        self.indexURL = rootDir.appendingPathComponent("library.json")
        try? FileManager.default.createDirectory(at: rootDir, withIntermediateDirectories: true)
        load()
        if captures.isEmpty {
            seedStarterSpaces()
        }
        selectedID = captures.first?.id
    }

    func wavURL(for capture: SpaceCapture) -> URL {
        rootDir.appendingPathComponent(capture.wavFilename)
    }

    func photoURL(for capture: SpaceCapture) -> URL? {
        capture.photoFilename.map { rootDir.appendingPathComponent($0) }
    }

    func loadAudio(for capture: SpaceCapture) -> (left: [Float], right: [Float], sampleRate: Double)? {
        try? WAVCodec.readStereoAudio(from: wavURL(for: capture))
    }

    /// Returns the shaped 24-bit stereo WAV ready for beaming to Ableton Live.
    func exportShapedWAVData(for capture: SpaceCapture) throws -> Data {
        let raw = try WAVCodec.readStereoAudio(from: wavURL(for: capture))
        let shaped = IRDeconvolver.applyShaping(
            left: raw.left,
            right: raw.right,
            sampleRate: raw.sampleRate,
            shaping: capture.shaping
        )
        return try WAVCodec.encodeStereo24BitWAV(
            left: shaped.left,
            right: shaped.right,
            sampleRate: Int(raw.sampleRate)
        )
    }

    @discardableResult
    func saveNewCapture(
        name: String,
        location: String,
        mode: CaptureMode,
        passes: Int,
        result: ProcessedIRResult,
        photoImage: UIImage? = nil
    ) throws -> SpaceCapture {
        let id = UUID()
        let wavName = "\(id.uuidString).wav"
        let wavData = try WAVCodec.encodeStereo24BitWAV(
            left: result.left,
            right: result.right,
            sampleRate: Int(result.sampleRate)
        )
        try wavData.write(to: rootDir.appendingPathComponent(wavName), options: .atomic)

        var photoName: String? = nil
        if let image = photoImage, let jpeg = image.jpegData(compressionQuality: 0.82) {
            photoName = "\(id.uuidString).jpg"
            try? jpeg.write(to: rootDir.appendingPathComponent(photoName!), options: .atomic)
        }

        let capture = SpaceCapture(
            id: id,
            name: name.isEmpty ? "Untitled Space" : name,
            location: location,
            createdAt: Date(),
            captureMode: mode,
            sampleRate: result.sampleRate,
            bitDepth: 24,
            channels: 2,
            durationSeconds: Double(result.left.count) / result.sampleRate,
            rt60Seconds: result.rt60Seconds,
            preDelayMs: result.preDelayMs,
            snrDB: result.snrDB,
            noiseRejectPasses: passes,
            clockDriftPPM: result.clockDriftPPM,
            wavFilename: wavName,
            photoFilename: photoName,
            shaping: IRShapingParams(),
            waveformPreview: result.waveformPreview,
            decayCurveDB: result.decayCurveDB
        )

        captures.insert(capture, at: 0)
        selectedID = capture.id
        persistIndex()
        return capture
    }

    func updateShaping(for id: UUID, shaping: IRShapingParams) {
        guard let idx = captures.firstIndex(where: { $0.id == id }) else { return }
        captures[idx].shaping = shaping
        persistIndex()
    }

    func attachPhoto(_ image: UIImage, to id: UUID) {
        guard let idx = captures.firstIndex(where: { $0.id == id }),
              let jpeg = image.jpegData(compressionQuality: 0.82) else { return }
        let name = "\(id.uuidString).jpg"
        try? jpeg.write(to: rootDir.appendingPathComponent(name), options: .atomic)
        captures[idx].photoFilename = name
        persistIndex()
    }

    func delete(_ capture: SpaceCapture) {
        try? FileManager.default.removeItem(at: wavURL(for: capture))
        if let p = photoURL(for: capture) {
            try? FileManager.default.removeItem(at: p)
        }
        captures.removeAll { $0.id == capture.id }
        if selectedID == capture.id {
            selectedID = captures.first?.id
        }
        persistIndex()
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([SpaceCapture].self, from: data) else {
            return
        }
        captures = decoded
    }

    private func persistIndex() {
        if let data = try? JSONEncoder().encode(captures) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    /// Seeds realistic synthetic New Orleans reference IRs on first launch so headphone auditioning
    /// and Ableton beaming work immediately out of the box.
    private func seedStarterSpaces() {
        let presets: [(String, Double, Double, CaptureMode)] = [
            ("French Quarter Courtyard", 1.84, 12.0, .r05Import),
            ("Bywater Warehouse", 3.40, 22.0, .sweep),
            ("Marigny Stairwell", 1.22, 8.0, .transient),
            ("Underpass Arch", 2.90, 18.0, .r05Import),
        ]

        for (title, rt60, preDelay, mode) in presets {
            let sr = 48000.0
            let dur = min(4.2, rt60 * 1.15)
            let n = Int(dur * sr)
            var left = [Float](repeating: 0, count: n)
            var right = [Float](repeating: 0, count: n)

            let preSamples = Int((preDelay / 1000.0) * sr)
            left[0] = 0.85
            right[0] = 0.85

            var seedL: UInt64 = UInt64(abs(title.hashValue)) ^ 0xA1B2C3D4
            var seedR: UInt64 = seedL ^ 0x9E3779B97F4A7C15
            let tau = rt60 / log(1000.0)
            var lpL: Float = 0
            var lpR: Float = 0

            for i in preSamples..<n {
                let t = Double(i - preSamples) / sr
                let env = Float(exp(-t / tau))
                seedL = seedL &* 6364136223846793005 &+ 1
                seedR = seedR &* 6364136223846793005 &+ 1
                let nL = Float(Double(Int64(bitPattern: seedL) >> 33) / Double(Int32.max))
                let nR = Float(Double(Int64(bitPattern: seedR) >> 33) / Double(Int32.max))
                // Frequency-dependent natural air damping (highs decay faster than lows)
                let dampAlpha = Float(max(0.06, 0.55 * exp(-t * 1.1)))
                lpL += dampAlpha * (nL - lpL)
                lpR += dampAlpha * (nR - lpR)
                left[i] = lpL * env * 0.45
                right[i] = lpR * env * 0.45
            }

            let res = IRDeconvolver.finalizeIR(
                left: left,
                right: right,
                sampleRate: sr,
                shaping: IRShapingParams(),
                clockDriftPPM: mode == .r05Import ? 14.2 : nil
            )
            _ = try? saveNewCapture(
                name: title,
                location: "New Orleans, LA (Demo)",
                mode: mode,
                passes: 3,
                result: res
            )
        }
        captures.reverse()
        persistIndex()
    }
}
