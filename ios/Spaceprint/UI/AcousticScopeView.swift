import SwiftUI

/// Main dot-grid acoustic oscilloscope showing the safety-orange impulse response waveform,
/// teal Schroeder logarithmic decay envelope, dB/time gridlines, and precision telemetry readouts.
struct AcousticScopeView: View {
    let capture: SpaceCapture?
    let captureProgress: Double
    let isBusy: Bool
    let statusMessage: String

    private let dbLabels = ["-0dB", "-12dB", "-24dB", "-36dB", "-48dB", "-60dB"]

    var body: some View {
        ZStack {
            SpaceprintTheme.background
            DotGridBackground(spacing: 18)

            VStack(spacing: 14) {
                // Telemetry Header
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("RT60")
                                .font(SpaceprintTheme.mono(22, weight: .regular))
                                .foregroundStyle(SpaceprintTheme.mutedInk)
                            Text(capture?.formattedRT60 ?? "--s")
                                .font(SpaceprintTheme.mono(26, weight: .bold))
                                .foregroundStyle(SpaceprintTheme.ink)
                        }

                        HStack(spacing: 10) {
                            Text("PRE-DELAY")
                                .font(SpaceprintTheme.mono(11.5, weight: .medium))
                                .foregroundStyle(SpaceprintTheme.mutedInk)
                            Text(capture.map { String(format: "%.0fms", $0.preDelayMs) } ?? "--ms")
                                .font(SpaceprintTheme.mono(12, weight: .bold))
                                .foregroundStyle(SpaceprintTheme.ink)

                            if let ppm = capture?.clockDriftPPM {
                                Text(String(format: "R-05 CLOCK LOCKED (%+.1f ppm)", ppm))
                                    .font(SpaceprintTheme.mono(10.5, weight: .semibold))
                                    .foregroundStyle(SpaceprintTheme.acousticTeal)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(SpaceprintTheme.onlinePillBg)
                                    .clipShape(Capsule())
                            }
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 5) {
                        Text(capture.map { "\(Int($0.sampleRate / 1000))kHz / \($0.bitDepth)-BIT" } ?? "48kHz / 24-BIT")
                            .font(SpaceprintTheme.mono(12, weight: .semibold))
                            .foregroundStyle(SpaceprintTheme.ink)
                        HStack(spacing: 10) {
                            Text("NOISE REJECT \(capture?.noiseRejectPasses ?? 3)x")
                                .font(SpaceprintTheme.mono(11.5, weight: .medium))
                                .foregroundStyle(SpaceprintTheme.mutedInk)
                            if let snr = capture?.snrDB {
                                Text(String(format: "SNR %.0fdB", snr))
                                    .font(SpaceprintTheme.mono(11, weight: .semibold))
                                    .foregroundStyle(SpaceprintTheme.acousticTeal)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Main Waveform & Decay Graph Canvas
                GeometryReader { geo in
                    ZStack(alignment: .topTrailing) {
                        ScopeCanvas(
                            waveform: capture?.waveformPreview ?? [],
                            decayCurveDB: capture?.decayCurveDB ?? [],
                            trimDB: capture?.shaping.trimDB ?? 0,
                            tailClean: capture?.shaping.tailClean ?? 0.45
                        )

                        // Right-edge dB axis labels
                        VStack {
                            ForEach(dbLabels, id: \.self) { lbl in
                                Text(lbl)
                                    .font(SpaceprintTheme.mono(9.5, weight: .regular))
                                    .foregroundStyle(SpaceprintTheme.mutedInk)
                                if lbl != dbLabels.last {
                                    Spacer()
                                }
                            }
                        }
                        .padding(.vertical, 6)
                        .padding(.trailing, 8)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .overlay(
                        Rectangle()
                            .stroke(SpaceprintTheme.borderDark.opacity(0.65), lineWidth: 1)
                    )
                }
                .padding(.horizontal, 24)

                // Time axis ticks
                HStack {
                    let dur = max(1.0, capture?.durationSeconds ?? 2.2)
                    ForEach([0.0, 0.1, 0.25, 0.5, 1.0, 1.5, 2.0], id: \.self) { t in
                        Text(t < 1.0 ? "\(Int(t * 1000))ms" : String(format: "%.1fs", t))
                            .font(SpaceprintTheme.mono(10, weight: .regular))
                            .foregroundStyle(SpaceprintTheme.mutedInk)
                        if t < 2.0 { Spacer() }
                    }
                    let _ = dur
                }
                .padding(.horizontal, 24)

                // Mini timeline overview bar / live capture progress strip
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(SpaceprintTheme.surfaceElevated.opacity(0.9))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(SpaceprintTheme.border, lineWidth: 1)
                        )

                    if isBusy {
                        GeometryReader { g in
                            RoundedRectangle(cornerRadius: 3)
                                .fill(SpaceprintTheme.safetyOrange.opacity(0.22))
                                .frame(width: g.size.width * max(0.03, min(1, captureProgress)))
                        }
                        HStack {
                            ProgressView()
                                .controlSize(.small)
                            Text(statusMessage)
                                .font(SpaceprintTheme.mono(11, weight: .semibold))
                                .foregroundStyle(SpaceprintTheme.ink)
                        }
                        .padding(.horizontal, 12)
                    } else {
                        MiniOverviewBars(waveform: capture?.waveformPreview ?? [])
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                    }
                }
                .frame(height: 30)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
    }
}

private struct ScopeCanvas: View {
    let waveform: [Float]
    let decayCurveDB: [Float]
    let trimDB: Double
    let tailClean: Double

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let midY = h * 0.50

            // Horizontal dB gridlines
            for row in 1..<6 {
                let y = h * CGFloat(row) / 6.0
                var grid = Path()
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: w, y: y))
                ctx.stroke(grid, with: .color(SpaceprintTheme.border.opacity(0.75)), lineWidth: 0.75)
            }

            // Vertical time divisions
            for col in 1..<8 {
                let x = w * CGFloat(col) / 8.0
                var vline = Path()
                vline.move(to: CGPoint(x: x, y: 0))
                vline.addLine(to: CGPoint(x: x, y: h))
                ctx.stroke(vline, with: .color(SpaceprintTheme.border.opacity(0.6)), lineWidth: 0.75)
            }

            // Teal Schroeder logarithmic decay curve + soft gradient wash
            if decayCurveDB.count > 2 {
                var curve = Path()
                var fillPath = Path()
                let onsetX = w * 0.045
                let spanW = w - onsetX

                curve.move(to: CGPoint(x: 0, y: h * 0.05))
                curve.addLine(to: CGPoint(x: onsetX, y: h * 0.05))

                fillPath.move(to: CGPoint(x: onsetX, y: midY))
                fillPath.addLine(to: CGPoint(x: onsetX, y: h * 0.05))

                for i in 0..<decayCurveDB.count {
                    let frac = Double(i) / Double(decayCurveDB.count - 1)
                    let x = onsetX + spanW * CGFloat(frac)
                    // Map -60..0 dB into top half of scope down toward centerline
                    let cleanBias = Float(tailClean * 8.0 * frac)
                    let db = max(-60.0, min(0.0, decayCurveDB[i] - cleanBias))
                    let norm = CGFloat((db + 60.0) / 60.0)
                    let y = midY - norm * (midY - h * 0.05)
                    curve.addLine(to: CGPoint(x: x, y: y))
                    fillPath.addLine(to: CGPoint(x: x, y: y))
                }
                fillPath.addLine(to: CGPoint(x: w, y: midY))
                fillPath.closeSubpath()

                ctx.fill(
                    fillPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            SpaceprintTheme.acousticTeal.opacity(0.24),
                            SpaceprintTheme.acousticTeal.opacity(0.02),
                        ]),
                        startPoint: CGPoint(x: 0, y: h * 0.05),
                        endPoint: CGPoint(x: 0, y: midY)
                    )
                )
                ctx.stroke(curve, with: .color(SpaceprintTheme.acousticTeal), lineWidth: 1.6)
            }

            // Safety-Orange Impulse Response Waveform
            if !waveform.isEmpty {
                let onsetX = w * 0.045
                let spanW = w - onsetX
                let gainScale = Float(pow(10.0, trimDB / 20.0))

                var leadLine = Path()
                leadLine.move(to: CGPoint(x: 0, y: midY))
                leadLine.addLine(to: CGPoint(x: onsetX, y: midY))
                ctx.stroke(leadLine, with: .color(SpaceprintTheme.safetyOrange), lineWidth: 1.2)

                var wavePath = Path()
                let count = waveform.count
                for i in 0..<count {
                    let frac = CGFloat(i) / CGFloat(max(1, count - 1))
                    let x = onsetX + spanW * frac
                    let amp = min(1.0, abs(waveform[i] * gainScale))
                    let halfBar = CGFloat(amp) * (h * 0.44)
                    wavePath.move(to: CGPoint(x: x, y: midY - halfBar))
                    wavePath.addLine(to: CGPoint(x: x, y: midY + halfBar))
                }
                ctx.stroke(wavePath, with: .color(SpaceprintTheme.safetyOrange), lineWidth: 1.5)
            }
        }
    }
}

private struct MiniOverviewBars: View {
    let waveform: [Float]

    var body: some View {
        Canvas { ctx, size in
            guard !waveform.isEmpty else { return }
            let bars = 120
            let step = max(1, waveform.count / bars)
            let barW = size.width / CGFloat(bars)

            for i in 0..<bars {
                let idx = min(waveform.count - 1, i * step)
                let amp = CGFloat(min(1.0, abs(waveform[idx])))
                let barH = max(2.0, amp * size.height)
                let rect = CGRect(
                    x: CGFloat(i) * barW,
                    y: size.height - barH,
                    width: max(1.2, barW * 0.55),
                    height: barH
                )
                ctx.fill(Path(rect), with: .color(SpaceprintTheme.mutedInk.opacity(0.42)))
            }
        }
    }
}
