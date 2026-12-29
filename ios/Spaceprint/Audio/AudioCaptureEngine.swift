import Foundation
import AVFoundation
import Combine
import UIKit

@MainActor
final class AudioCaptureEngine: ObservableObject {
    @Published var isCapturing: Bool = false
    @Published var isEmittingR05Sweep: Bool = false
    @Published var statusMessage: String = "READY"
    @Published var progress: Double = 0.0
    @Published var inputLevelRMS: Float = 0.0
    @Published var inputMode: InputCaptureMode = .builtInStereo
    @Published var noiseRejectPasses: Int = 3

    private var engine = AVAudioEngine()
    private var playerNode = AVAudioPlayerNode()
    private var recordedL: [Float] = []
    private var recordedR: [Float] = []
    private var activeSequence: GeneratedSweepSequence?
    private var activeSampleRate: Double = 48000

    /// Configures AVAudioSession for either Built-in Stereo (iPadOS 14+ polarPattern) or Raw Measurement mode.
    func configureSession(for mode: InputCaptureMode) throws {
        let session = AVAudioSession.sharedInstance()
        let sessionMode: AVAudioSession.Mode = (mode == .rawMeasurement) ? .measurement : .default
        try session.setCategory(
            .playAndRecord,
            mode: sessionMode,
            options: [.defaultToSpeaker, .allowBluetoothA2DP]
        )
        try session.setPreferredSampleRate(48000)

        // Enable iPadOS built-in stereo mics when not in raw measurement mode
        if mode == .builtInStereo,
           let builtInMic = session.availableInputs?.first(where: { $0.portType == .builtInMic }),
           let dataSources = builtInMic.dataSources {
            if let stereoSource = dataSources.first(where: { $0.supportedPolarPatterns?.contains(.stereo) == true }) {
                try stereoSource.setPreferredPolarPattern(.stereo)
                try builtInMic.setPreferredDataSource(stereoSource)
                try session.setPreferredInput(builtInMic)
                try session.setPreferredInputOrientation(currentStereoOrientation())
            }
        }
        try session.setActive(true)
    }

    private func currentStereoOrientation() -> AVAudioSession.StereoOrientation {
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        switch scene?.interfaceOrientation {
        case .landscapeLeft: return .landscapeLeft
        case .landscapeRight: return .landscapeRight
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .portrait
        }
    }

    // MARK: - 1. iPad All-in-One Sine Sweep Capture

    func runSweepCapture() async throws -> ProcessedIRResult {
        guard !isCapturing else { throw CancellationError() }
        isCapturing = true
        progress = 0
        statusMessage = "GENERATING \(noiseRejectPasses)x SWEEP..."
        defer {
            stopEngine()
            isCapturing = false
            progress = 0
        }

        try configureSession(for: inputMode)

        let spec = SweepSpec(
            sampleRate: 48000,
            durationSeconds: 3.5,
            startHz: 25.0,
            endHz: 20000.0,
            passes: noiseRejectPasses,
            tailSeconds: 2.2
        )
        let sequence = SweepGenerator.makeSequence(spec: spec)
        activeSequence = sequence

        recordedL.removeAll(keepingCapacity: true)
        recordedR.removeAll(keepingCapacity: true)

        engine = AVAudioEngine()
        playerNode = AVAudioPlayerNode()
        engine.attach(playerNode)

        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        activeSampleRate = inputFormat.sampleRate > 0 ? inputFormat.sampleRate : 48000

        let playFormat = AVAudioFormat(standardFormatWithSampleRate: spec.sampleRate, channels: 1)!
        engine.connect(playerNode, to: engine.mainMixerNode, format: playFormat)

        guard let pcmBuffer = AVAudioPCMBuffer(
            pcmFormat: playFormat,
            frameCapacity: AVAudioFrameCount(sequence.emissionBuffer.count)
        ) else {
            throw WAVCodec.CodecError.emptyAudio
        }
        pcmBuffer.frameLength = AVAudioFrameCount(sequence.emissionBuffer.count)
        if let ch0 = pcmBuffer.floatChannelData?[0] {
            sequence.emissionBuffer.withUnsafeBufferPointer { src in
                ch0.update(from: src.baseAddress!, count: sequence.emissionBuffer.count)
            }
        }

        inputNode.installTap(onBus: 0, bufferSize: 2048, format: inputFormat) { [weak self] buffer, _ in
            guard let self, let data = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            let leftChunk = Array(UnsafeBufferPointer(start: data[0], count: frames))
            let rightChunk = buffer.format.channelCount >= 2
                ? Array(UnsafeBufferPointer(start: data[1], count: frames))
                : leftChunk
            let rms = sqrt(leftChunk.reduce(0) { $0 + $1 * $1 } / Float(max(1, frames)))

            Task { @MainActor in
                self.recordedL.append(contentsOf: leftChunk)
                self.recordedR.append(contentsOf: rightChunk)
                self.inputLevelRMS = rms
            }
        }

        try engine.start()
        statusMessage = "EMITTING & RECORDING (\(noiseRejectPasses)x PASSES)..."

        let totalDuration = Double(sequence.emissionBuffer.count) / spec.sampleRate
        let startTime = Date()
        playerNode.scheduleBuffer(pcmBuffer, at: nil, options: [])
        playerNode.play()

        while Date().timeIntervalSince(startTime) < totalDuration + 0.35 {
            progress = min(0.95, Date().timeIntervalSince(startTime) / totalDuration)
            try await Task.sleep(nanoseconds: 60_000_000)
        }

        inputNode.removeTap(onBus: 0)
        stopEngine()

        statusMessage = "DECONVOLVING & CLEANING TAIL..."
        progress = 0.98

        let recL = recordedL
        let recR = recordedR
        let sr = activeSampleRate

        return await Task.detached(priority: .userInitiated) {
            IRDeconvolver.processSweepRecording(
                left: recL,
                right: recR,
                recordingSampleRate: sr,
                sequence: sequence,
                alignWithPilots: true
            )
        }.value
    }

    // MARK: - 2. Stealth Transient Capture (Clap / Balloon / Clave)

    func runTransientCapture(durationSeconds: Double = 5.0) async throws -> ProcessedIRResult {
        guard !isCapturing else { throw CancellationError() }
        isCapturing = true
        progress = 0
        statusMessage = "LISTENING — CLAP OR POP BALLOON..."
        defer {
            stopEngine()
            isCapturing = false
            progress = 0
        }

        try configureSession(for: inputMode)
        recordedL.removeAll(keepingCapacity: true)
        recordedR.removeAll(keepingCapacity: true)

        engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        activeSampleRate = inputFormat.sampleRate > 0 ? inputFormat.sampleRate : 48000

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
            guard let self, let data = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            let leftChunk = Array(UnsafeBufferPointer(start: data[0], count: frames))
            let rightChunk = buffer.format.channelCount >= 2
                ? Array(UnsafeBufferPointer(start: data[1], count: frames))
                : leftChunk
            let rms = sqrt(leftChunk.reduce(0) { $0 + $1 * $1 } / Float(max(1, frames)))

            Task { @MainActor in
                self.recordedL.append(contentsOf: leftChunk)
                self.recordedR.append(contentsOf: rightChunk)
                self.inputLevelRMS = rms
            }
        }

        try engine.start()
        let startTime = Date()
        while Date().timeIntervalSince(startTime) < durationSeconds {
            progress = min(0.95, Date().timeIntervalSince(startTime) / durationSeconds)
            try await Task.sleep(nanoseconds: 50_000_000)
        }

        inputNode.removeTap(onBus: 0)
        stopEngine()

        statusMessage = "TRIMMING & ANALYZING..."
        let recL = recordedL
        let recR = recordedR
        let sr = activeSampleRate

        return await Task.detached(priority: .userInitiated) {
            IRDeconvolver.processTransientRecording(left: recL, right: recR, sampleRate: sr)
        }.value
    }

    // MARK: - 3. Roland R-05 Split-Device Emitter & SD WAV Import

    /// Plays the pilot-synced sweep sequence out of the iPad (or Bluetooth/wired portable speaker)
    /// while your Roland R-05 records independently across the space onto SD card.
    func playR05PilotSweep() async throws {
        guard !isEmittingR05Sweep else { return }
        isEmittingR05Sweep = true
        progress = 0
        statusMessage = "PLAYING R-05 PILOT SWEEP (\(noiseRejectPasses)x)..."
        defer {
            stopEngine()
            isEmittingR05Sweep = false
            progress = 0
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [])
        try session.setActive(true)

        let spec = SweepSpec(
            sampleRate: 48000,
            durationSeconds: 4.0,
            startHz: 25.0,
            endHz: 20000.0,
            passes: noiseRejectPasses,
            tailSeconds: 2.5
        )
        let sequence = SweepGenerator.makeSequence(spec: spec)
        activeSequence = sequence

        engine = AVAudioEngine()
        playerNode = AVAudioPlayerNode()
        engine.attach(playerNode)

        let playFormat = AVAudioFormat(standardFormatWithSampleRate: spec.sampleRate, channels: 1)!
        engine.connect(playerNode, to: engine.mainMixerNode, format: playFormat)

        guard let pcmBuffer = AVAudioPCMBuffer(
            pcmFormat: playFormat,
            frameCapacity: AVAudioFrameCount(sequence.emissionBuffer.count)
        ) else {
            throw WAVCodec.CodecError.emptyAudio
        }
        pcmBuffer.frameLength = AVAudioFrameCount(sequence.emissionBuffer.count)
        if let ch0 = pcmBuffer.floatChannelData?[0] {
            sequence.emissionBuffer.withUnsafeBufferPointer { src in
                ch0.update(from: src.baseAddress!, count: sequence.emissionBuffer.count)
            }
        }

        try engine.start()
        let totalDuration = Double(sequence.emissionBuffer.count) / spec.sampleRate
        let startTime = Date()
        playerNode.scheduleBuffer(pcmBuffer, at: nil, options: [])
        playerNode.play()

        while Date().timeIntervalSince(startTime) < totalDuration + 0.2 {
            progress = min(1.0, Date().timeIntervalSince(startTime) / totalDuration)
            try await Task.sleep(nanoseconds: 60_000_000)
        }
        statusMessage = "READY TO IMPORT R-05 SD WAV"
    }

    /// Imports a raw WAV from the Roland R-05 SD card, corrects crystal clock drift via pilot chirps,
    /// and deconvolves (or processes as transient if `isTransient` is true).
    func importRolandR05WAV(from url: URL, isTransient: Bool) async throws -> ProcessedIRResult {
        statusMessage = "READING R-05 WAV..."
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access { url.stopAccessingSecurityScopedResource() }
            statusMessage = "READY"
        }

        let audio = try WAVCodec.readStereoAudio(from: url)
        let sequence = activeSequence ?? SweepGenerator.makeSequence(
            spec: SweepSpec(
                sampleRate: 48000,
                durationSeconds: 4.0,
                startHz: 25.0,
                endHz: 20000.0,
                passes: noiseRejectPasses,
                tailSeconds: 2.5
            )
        )

        statusMessage = isTransient ? "TRIMMING R-05 TRANSIENT..." : "LOCKING CLOCK & DECONVOLVING..."

        return await Task.detached(priority: .userInitiated) {
            if isTransient {
                return IRDeconvolver.processTransientRecording(
                    left: audio.left,
                    right: audio.right,
                    sampleRate: audio.sampleRate
                )
            } else {
                return IRDeconvolver.processSweepRecording(
                    left: audio.left,
                    right: audio.right,
                    recordingSampleRate: audio.sampleRate,
                    sequence: sequence,
                    alignWithPilots: true
                )
            }
        }.value
    }

    private func stopEngine() {
        playerNode.stop()
        engine.stop()
    }
}
