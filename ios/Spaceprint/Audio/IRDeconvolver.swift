import Foundation
import Accelerate

struct ProcessedIRResult {
    let left: [Float]
    let right: [Float]
    let sampleRate: Double
    let rt60Seconds: Double
    let preDelayMs: Double
    let snrDB: Double
    let clockDriftPPM: Double?
    let waveformPreview: [Float]
    let decayCurveDB: [Float]
}

enum IRDeconvolver {
    // MARK: - Radix-2 FFT Convolution (Accelerate vDSP)

    static func nextPowerOfTwo(_ n: Int) -> Int {
        var p = 1
        while p < n { p <<= 1 }
        return p
    }

    static func fftConvolve(_ a: [Float], _ b: [Float]) -> [Float] {
        guard !a.isEmpty, !b.isEmpty else { return [] }
        let outCount = a.count + b.count - 1
        let n = max(8, nextPowerOfTwo(outCount))
        let log2n = vDSP_Length(round(log2(Double(n))))

        guard let fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2)) else {
            return []
        }
        defer { vDSP_destroy_fftsetup(fftSetup) }

        let halfN = n / 2
        var aPad = a + [Float](repeating: 0, count: n - a.count)
        var bPad = b + [Float](repeating: 0, count: n - b.count)

        var aReal = [Float](repeating: 0, count: halfN)
        var aImag = [Float](repeating: 0, count: halfN)
        var bReal = [Float](repeating: 0, count: halfN)
        var bImag = [Float](repeating: 0, count: halfN)
        var cReal = [Float](repeating: 0, count: halfN)
        var cImag = [Float](repeating: 0, count: halfN)

        var result = [Float](repeating: 0, count: n)

        aReal.withUnsafeMutableBufferPointer { aRealPtr in
            aImag.withUnsafeMutableBufferPointer { aImagPtr in
                bReal.withUnsafeMutableBufferPointer { bRealPtr in
                    bImag.withUnsafeMutableBufferPointer { bImagPtr in
                        cReal.withUnsafeMutableBufferPointer { cRealPtr in
                            cImag.withUnsafeMutableBufferPointer { cImagPtr in
                                var splitA = DSPSplitComplex(realp: aRealPtr.baseAddress!, imagp: aImagPtr.baseAddress!)
                                var splitB = DSPSplitComplex(realp: bRealPtr.baseAddress!, imagp: bImagPtr.baseAddress!)
                                var splitC = DSPSplitComplex(realp: cRealPtr.baseAddress!, imagp: cImagPtr.baseAddress!)

                                aPad.withUnsafeMutableBytes { rawA in
                                    let complexPtr = rawA.bindMemory(to: DSPComplex.self).baseAddress!
                                    vDSP_ctoz(complexPtr, 2, &splitA, 1, vDSP_Length(halfN))
                                }
                                bPad.withUnsafeMutableBytes { rawB in
                                    let complexPtr = rawB.bindMemory(to: DSPComplex.self).baseAddress!
                                    vDSP_ctoz(complexPtr, 2, &splitB, 1, vDSP_Length(halfN))
                                }

                                vDSP_fft_zrip(fftSetup, &splitA, 1, log2n, FFTDirection(FFT_FORWARD))
                                vDSP_fft_zrip(fftSetup, &splitB, 1, log2n, FFTDirection(FFT_FORWARD))

                                // Packed Nyquist multiplication: real[0] = DC, imag[0] = Nyquist
                                let dc = splitA.realp[0] * splitB.realp[0]
                                let nyq = splitA.imagp[0] * splitB.imagp[0]
                                vDSP_zvmul(&splitA, 1, &splitB, 1, &splitC, 1, vDSP_Length(halfN), 1)
                                splitC.realp[0] = dc
                                splitC.imagp[0] = nyq

                                vDSP_fft_zrip(fftSetup, &splitC, 1, log2n, FFTDirection(FFT_INVERSE))

                                result.withUnsafeMutableBytes { rawOut in
                                    let complexPtr = rawOut.bindMemory(to: DSPComplex.self).baseAddress!
                                    vDSP_ztoc(&splitC, 1, complexPtr, 2, vDSP_Length(halfN))
                                }
                            }
                        }
                    }
                }
            }
        }

        // Apple vDSP forward+inverse real FFT scale factor is 2 * N (with packed scale 0.5 -> 1 / (2*N))
        var scale = Float(1.0 / Double(2 * n))
        vDSP_vsmul(result, 1, &scale, &result, 1, vDSP_Length(n))
        return Array(result.prefix(outCount))
    }

    static func fftCorrelate(_ signal: [Float], _ template: [Float]) -> [Float] {
        fftConvolve(signal, template.reversed())
    }

    // MARK: - Split-Device Clock Drift Correction (Roland R-05)

    static func parabolicPeakIndex(in arr: [Float], range: Range<Int>) -> Double {
        let lower = max(0, range.lowerBound)
        let upper = min(arr.count, range.upperBound)
        guard lower < upper else { return Double(lower) }

        var bestIdx = lower
        var bestVal = abs(arr[lower])
        for i in (lower + 1)..<upper {
            let v = abs(arr[i])
            if v > bestVal {
                bestVal = v
                bestIdx = i
            }
        }

        if bestIdx > 0 && bestIdx + 1 < arr.count {
            let y0 = Double(abs(arr[bestIdx - 1]))
            let y1 = Double(abs(arr[bestIdx]))
            let y2 = Double(abs(arr[bestIdx + 1]))
            let denom = y0 - 2.0 * y1 + y2
            if abs(denom) > 1e-12 {
                let delta = max(-0.5, min(0.5, 0.5 * (y0 - y2) / denom))
                return Double(bestIdx) + delta
            }
        }
        return Double(bestIdx)
    }

    /// Catmull-Rom cubic interpolation to correct quartz crystal clock mismatch.
    static func resampleCubic(_ samples: [Float], ratio: Double) -> [Float] {
        guard !samples.isEmpty, ratio > 0.5, ratio < 2.0 else { return samples }
        let outLen = Int(Double(samples.count) / ratio)
        let n = samples.count
        var out = [Float](repeating: 0, count: outLen)

        for i in 0..<outLen {
            let pos = Double(i) * ratio
            let idx = Int(pos)
            let frac = Float(pos - Double(idx))
            if idx < 1 || idx + 2 >= n {
                out[i] = samples[min(max(idx, 0), n - 1)]
                continue
            }
            let y0 = samples[idx - 1]
            let y1 = samples[idx]
            let y2 = samples[idx + 1]
            let y3 = samples[idx + 2]

            let a0 = -0.5 * y0 + 1.5 * y1 - 1.5 * y2 + 0.5 * y3
            let a1 = y0 - 2.5 * y1 + 2.0 * y2 - 0.5 * y3
            let a2 = -0.5 * y0 + 0.5 * y2
            let a3 = y1
            out[i] = ((a0 * frac + a1) * frac + a2) * frac + a3
        }
        return out
    }

    // MARK: - Full Sweep Deconvolution Pipeline (Single or Multi-Pass Median)

    static func processSweepRecording(
        left: [Float],
        right: [Float],
        recordingSampleRate: Double,
        sequence: GeneratedSweepSequence,
        alignWithPilots: Bool
    ) -> ProcessedIRResult {
        var procL = left
        var procR = right
        let targetSR = sequence.spec.sampleRate

        // Resample if the Roland R-05 recorded at 96 kHz while sweep spec is 48 kHz
        if abs(recordingSampleRate - targetSR) > 1.0 {
            let srRatio = recordingSampleRate / targetSR
            procL = resampleCubic(procL, ratio: srRatio)
            procR = resampleCubic(procR, ratio: srRatio)
        }

        var driftPPM: Double? = nil
        var pilotAStart = 0

        if alignWithPilots {
            let monoSum = zip(procL, procR).map { 0.5 * ($0 + $1) }
            let corr = fftCorrelate(monoSum, sequence.pilotChirp)
            let mid = corr.count / 2
            let pA = parabolicPeakIndex(in: corr, range: 0..<mid)
            let pB = parabolicPeakIndex(in: corr, range: mid..<corr.count)
            let measuredDelta = pB - pA
            let expectedDelta = Double(sequence.expectedPilotDeltaSamples)
            if expectedDelta > 0 && abs(measuredDelta - expectedDelta) < expectedDelta * 0.05 {
                let ratio = measuredDelta / expectedDelta
                driftPPM = (ratio - 1.0) * 1_000_000.0
                if abs(ratio - 1.0) > 1e-6 {
                    procL = resampleCubic(procL, ratio: ratio)
                    procR = resampleCubic(procR, ratio: ratio)
                }
                pilotAStart = max(0, Int((pA / ratio).rounded()) - sequence.pilotChirp.count + 1)
            }
        }

        let irLen = Int(min(6.0, sequence.spec.tailSeconds + 1.0) * targetSR)
        let sweepLen = sequence.singleSweep.count
        let tailLen = Int(sequence.spec.tailSeconds * targetSR)
        let segmentLen = sweepLen + tailLen

        var takesL: [[Float]] = []
        var takesR: [[Float]] = []

        for offset in sequence.sweepOffsetsFromPilotA {
            let start = max(0, min(procL.count - 1, pilotAStart + offset))
            let end = min(procL.count, start + segmentLen)
            guard end - start > sweepLen / 2 else { continue }

            let segL = Array(procL[start..<end])
            let segR = Array(procR[start..<end])

            let decL = fftConvolve(segL, sequence.inverseFilter)
            let decR = fftConvolve(segR, sequence.inverseFilter)

            let onset = findOnset(left: decL, right: decR, around: sweepLen - 1, window: Int(0.15 * targetSR))
            let sliceEnd = min(decL.count, onset + irLen)
            var irL = Array(decL[onset..<sliceEnd])
            var irR = Array(decR[onset..<sliceEnd])
            if irL.count < irLen {
                irL.append(contentsOf: repeatElement(0, count: irLen - irL.count))
                irR.append(contentsOf: repeatElement(0, count: irLen - irR.count))
            }
            takesL.append(irL)
            takesR.append(irR)
        }

        // Fallback if offsets missed (single direct deconvolution)
        if takesL.isEmpty {
            let decL = fftConvolve(procL, sequence.inverseFilter)
            let decR = fftConvolve(procR, sequence.inverseFilter)
            let onset = findPeakIndex(left: decL, right: decR)
            let sliceEnd = min(decL.count, onset + irLen)
            takesL = [Array(decL[onset..<sliceEnd])]
            takesR = [Array(decR[onset..<sliceEnd])]
        }

        let mergedL = medianCombine(takesL)
        let mergedR = medianCombine(takesR)

        return finalizeIR(
            left: mergedL,
            right: mergedR,
            sampleRate: targetSR,
            shaping: IRShapingParams(),
            clockDriftPPM: driftPPM
        )
    }

    // MARK: - Transient / Clap / Balloon Capture Pipeline

    static func processTransientRecording(
        left: [Float],
        right: [Float],
        sampleRate: Double,
        maxDuration: Double = 4.0
    ) -> ProcessedIRResult {
        let peak = findPeakIndex(left: left, right: right)
        // Step back 1.5ms to keep crisp transient attack intact
        let start = max(0, peak - Int(0.0015 * sampleRate))
        let maxLen = Int(maxDuration * sampleRate)
        let end = min(left.count, start + maxLen)
        let irL = Array(left[start..<end])
        let irR = Array(right[start..<end])

        return finalizeIR(
            left: irL,
            right: irR,
            sampleRate: sampleRate,
            shaping: IRShapingParams(),
            clockDriftPPM: nil
        )
    }

    // MARK: - Non-Destructive IR Shaping & Telemetry

    static func applyShaping(
        left: [Float],
        right: [Float],
        sampleRate: Double,
        shaping: IRShapingParams
    ) -> (left: [Float], right: [Float]) {
        var outL = left
        var outR = right
        let n = min(outL.count, outR.count)
        guard n > 0 else { return ([], []) }

        // 1. Per-band tail noise cleanup (gentle high-band earlier rolloff when tailClean > 0)
        if shaping.tailClean > 0.01 {
            outL = applyTailNoiseCleanup(outL, sampleRate: sampleRate, strength: Float(shaping.tailClean))
            outR = applyTailNoiseCleanup(outR, sampleRate: sampleRate, strength: Float(shaping.tailClean))
        }

        // 2. Tilt EQ (1-pole crossover shelf: warm negative / bright positive)
        if abs(shaping.tiltEQ) > 0.05 {
            outL = applyTiltEQ(outL, sampleRate: sampleRate, tiltDB: Float(shaping.tiltEQ))
            outR = applyTiltEQ(outR, sampleRate: sampleRate, tiltDB: Float(shaping.tiltEQ))
        }

        // 3. Mid/Side Stereo Width
        let w = Float(shaping.width)
        if abs(w - 1.0) > 0.005 {
            for i in 0..<n {
                let mid = 0.5 * (outL[i] + outR[i])
                let side = 0.5 * (outL[i] - outR[i]) * w
                outL[i] = mid + side
                outR[i] = mid - side
            }
        }

        // 4. Normalize to -1 dBFS then apply Trim dB
        var peak: Float = 0
        for i in 0..<n {
            peak = max(peak, max(abs(outL[i]), abs(outR[i])))
        }
        let targetGain = Float(pow(10.0, (-1.0 + shaping.trimDB) / 20.0))
        if peak > 1e-6 {
            let scale = min(4.0, targetGain / peak)
            for i in 0..<n {
                outL[i] = max(-1.0, min(1.0, outL[i] * scale))
                outR[i] = max(-1.0, min(1.0, outR[i] * scale))
            }
        }

        // Smooth 30ms end fade to eliminate click at end of IR buffer
        let fadeLen = min(Int(0.030 * sampleRate), n / 4)
        if fadeLen > 0 {
            for i in 0..<fadeLen {
                let gain = Float(0.5 * (1.0 + cos(Double.pi * Double(i) / Double(fadeLen))))
                let idx = n - fadeLen + i
                outL[idx] *= gain
                outR[idx] *= gain
            }
        }

        return (outL, outR)
    }

    static func finalizeIR(
        left: [Float],
        right: [Float],
        sampleRate: Double,
        shaping: IRShapingParams,
        clockDriftPPM: Double?
    ) -> ProcessedIRResult {
        let shaped = applyShaping(left: left, right: right, sampleRate: sampleRate, shaping: shaping)
        let metrics = analyzeAcoustics(left: shaped.left, right: shaped.right, sampleRate: sampleRate)
        let preview = downsampleWaveform(left: shaped.left, right: shaped.right, bins: 260)

        return ProcessedIRResult(
            left: shaped.left,
            right: shaped.right,
            sampleRate: sampleRate,
            rt60Seconds: metrics.rt60,
            preDelayMs: metrics.preDelayMs,
            snrDB: metrics.snrDB,
            clockDriftPPM: clockDriftPPM,
            waveformPreview: preview,
            decayCurveDB: metrics.decayCurveDB
        )
    }

    // MARK: - Helpers (Median Combine, Per-Band Tail Cleanup, Schroeder RT60)

    private static func medianCombine(_ takes: [[Float]]) -> [Float] {
        guard takes.count > 1 else { return takes.first ?? [] }
        let n = takes.map(\.count).min() ?? 0
        var out = [Float](repeating: 0, count: n)
        var scratch = [Float](repeating: 0, count: takes.count)
        let mid = takes.count / 2
        for i in 0..<n {
            for k in 0..<takes.count {
                scratch[k] = takes[k][i]
            }
            scratch.sort()
            out[i] = scratch[mid]
        }
        return out
    }

    private static func findOnset(left: [Float], right: [Float], around center: Int, window: Int) -> Int {
        let low = max(0, center - window)
        let high = min(min(left.count, right.count), center + window)
        guard low < high else { return max(0, min(center, left.count - 1)) }
        var bestIdx = low
        var bestEnergy: Float = 0
        for i in low..<high {
            let e = left[i] * left[i] + right[i] * right[i]
            if e > bestEnergy {
                bestEnergy = e
                bestIdx = i
            }
        }
        return max(0, bestIdx - 24)
    }

    private static func findPeakIndex(left: [Float], right: [Float]) -> Int {
        let n = min(left.count, right.count)
        var bestIdx = 0
        var bestEnergy: Float = 0
        for i in 0..<n {
            let e = left[i] * left[i] + right[i] * right[i]
            if e > bestEnergy {
                bestEnergy = e
                bestIdx = i
            }
        }
        return bestIdx
    }

    /// Splits tail into Low (<1.5 kHz) and High (>=1.5 kHz) bands and rolls off each band
    /// smoothly once its local RMS approaches the tail's ambient noise floor.
    private static func applyTailNoiseCleanup(_ samples: [Float], sampleRate: Double, strength: Float) -> [Float] {
        let n = samples.count
        guard n > 512 else { return samples }

        // 1-pole crossover at 1500 Hz
        let alpha = Float(1.0 - exp(-2.0 * Double.pi * 1500.0 / sampleRate))
        var low = [Float](repeating: 0, count: n)
        var high = [Float](repeating: 0, count: n)
        var lp: Float = 0
        for i in 0..<n {
            lp += alpha * (samples[i] - lp)
            low[i] = lp
            high[i] = samples[i] - lp
        }

        // Estimate noise floor from final 10% of the recording
        let tailStart = Int(Double(n) * 0.90)
        func cleanBand(_ band: [Float], extraHighFactor: Float) -> [Float] {
            var noiseEnergy: Float = 0
            for i in tailStart..<n { noiseEnergy += band[i] * band[i] }
            let noiseRMS = sqrt(noiseEnergy / Float(max(1, n - tailStart)))
            let threshold = noiseRMS * (1.2 + strength * 3.5 * extraHighFactor)

            var out = band
            let block = max(64, Int(0.025 * sampleRate))
            var env: Float = 1.0
            for start in stride(from: 0, to: n, by: block) {
                let end = min(n, start + block)
                var sumSq: Float = 0
                for i in start..<end { sumSq += band[i] * band[i] }
                let rms = sqrt(sumSq / Float(end - start))
                // Preserve first 40ms of early reflections untouched
                let target: Float
                if start < Int(0.040 * sampleRate) || rms > threshold {
                    target = 1.0
                } else {
                    let ratio = max(0, rms / max(threshold, 1e-7))
                    target = pow(ratio, 1.0 + strength * 2.5)
                }
                for i in start..<end {
                    env = env * 0.996 + target * 0.004
                    out[i] *= env
                }
            }
            return out
        }

        let cleanLow = cleanBand(low, extraHighFactor: 0.85)
        let cleanHigh = cleanBand(high, extraHighFactor: 1.45)
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n {
            out[i] = cleanLow[i] + cleanHigh[i]
        }
        return out
    }

    private static func applyTiltEQ(_ samples: [Float], sampleRate: Double, tiltDB: Float) -> [Float] {
        let alpha = Float(1.0 - exp(-2.0 * Double.pi * 1000.0 / sampleRate))
        let highGain = pow(10.0, (tiltDB * 0.5) / 20.0)
        let lowGain = pow(10.0, (-tiltDB * 0.5) / 20.0)
        var out = [Float](repeating: 0, count: samples.count)
        var lp: Float = 0
        for i in 0..<samples.count {
            lp += alpha * (samples[i] - lp)
            let hp = samples[i] - lp
            out[i] = lp * lowGain + hp * highGain
        }
        return out
    }

    private static func analyzeAcoustics(
        left: [Float],
        right: [Float],
        sampleRate: Double
    ) -> (rt60: Double, preDelayMs: Double, snrDB: Double, decayCurveDB: [Float]) {
        let n = min(left.count, right.count)
        guard n > 10 else { return (0, 0, 0, []) }

        var energy = [Double](repeating: 0, count: n)
        var totalEnergy: Double = 0
        var peakEnergy: Double = 0
        for i in 0..<n {
            let e = 0.5 * (Double(left[i] * left[i]) + Double(right[i] * right[i]))
            energy[i] = e
            totalEnergy += e
            if e > peakEnergy { peakEnergy = e }
        }
        guard totalEnergy > 1e-12 else { return (0, 0, 0, []) }

        // Schroeder backward integration
        var schroederDB = [Double](repeating: -72.0, count: n)
        var acc: Double = 0
        for i in stride(from: n - 1, through: 0, by: -1) {
            acc += energy[i]
            schroederDB[i] = max(-72.0, 10.0 * log10(max(acc / totalEnergy, 1e-12)))
        }

        let i5 = schroederDB.firstIndex(where: { $0 <= -5.0 }) ?? 0
        let i25 = schroederDB.firstIndex(where: { $0 <= -25.0 }) ?? (n - 1)
        let rt60 = i25 > i5 ? (Double(i25 - i5) / sampleRate) * 3.0 : Double(n) / sampleRate

        // Estimate early reflection gap (pre-delay) after direct hit
        let directEnd = min(n - 1, Int(0.004 * sampleRate))
        let searchEnd = min(n - 1, Int(0.060 * sampleRate))
        var maxReflIdx = directEnd
        var maxReflEnergy: Double = 0
        if directEnd < searchEnd {
            for i in directEnd..<searchEnd where energy[i] > maxReflEnergy {
                maxReflEnergy = energy[i]
                maxReflIdx = i
            }
        }
        let preDelayMs = (Double(maxReflIdx) / sampleRate) * 1000.0

        // Peak-to-tail SNR estimate
        let tailStart = Int(Double(n) * 0.90)
        var noiseMean: Double = 0
        for i in tailStart..<n { noiseMean += energy[i] }
        noiseMean /= Double(max(1, n - tailStart))
        let snrDB = min(96.0, max(12.0, 10.0 * log10(max(peakEnergy / max(noiseMean, 1e-12), 1.0))))

        // Downsample decay curve to 120 points for UI overlay
        let curveBins = 120
        var curve = [Float](repeating: -72, count: curveBins)
        for b in 0..<curveBins {
            let idx = min(n - 1, Int(Double(b) / Double(curveBins - 1) * Double(n - 1)))
            curve[b] = Float(schroederDB[idx])
        }

        return (min(12.0, max(0.15, rt60)), preDelayMs, snrDB, curve)
    }

    static func downsampleWaveform(left: [Float], right: [Float], bins: Int) -> [Float] {
        let n = min(left.count, right.count)
        guard n > 0, bins > 0 else { return [] }
        var out = [Float](repeating: 0, count: bins)
        let step = max(1, n / bins)
        for b in 0..<bins {
            let start = b * step
            let end = min(n, start + step)
            var peak: Float = 0
            for i in start..<end {
                let s = 0.5 * (left[i] + right[i])
                if abs(s) > abs(peak) { peak = s }
            }
            out[b] = peak
        }
        return out
    }
}
