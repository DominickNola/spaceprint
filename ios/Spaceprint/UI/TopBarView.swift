import SwiftUI

struct TopBarView: View {
    @ObservedObject var captureEngine: AudioCaptureEngine
    @ObservedObject var beamer: AbletonBeamer
    let activeCapture: SpaceCapture?
    let onBeamTap: () -> Void
    let onOpenSettings: () -> Void
    let onExportWAV: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            // Left: Brand Wordmark
            HStack(spacing: 10) {
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(SpaceprintTheme.ink)
                Text("SPACEPRINT")
                    .font(SpaceprintTheme.mono(18, weight: .bold))
                    .tracking(2.4)
                    .foregroundStyle(SpaceprintTheme.ink)
            }

            Spacer()

            // Center: Input Source & Live Level Pill
            Button {
                captureEngine.inputMode = (captureEngine.inputMode == .builtInStereo)
                    ? .rawMeasurement
                    : .builtInStereo
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "mic")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SpaceprintTheme.ink)
                    Text("R-05 SPLIT / \(captureEngine.inputMode.rawValue)")
                        .font(SpaceprintTheme.mono(11.5, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(SpaceprintTheme.ink)

                    // 8-LED mini meter strip
                    HStack(spacing: 2.5) {
                        ForEach(0..<8, id: \.self) { idx in
                            let threshold = Float(idx + 1) * 0.08
                            let active = captureEngine.inputLevelRMS > threshold
                            Circle()
                                .fill(active ? (idx >= 6 ? SpaceprintTheme.safetyOrange : SpaceprintTheme.acousticTeal) : SpaceprintTheme.borderDark.opacity(0.45))
                                .frame(width: 4, height: 4)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(SpaceprintTheme.surfaceElevated)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(SpaceprintTheme.border, lineWidth: 1))
                .shadow(color: Color.black.opacity(0.04), radius: 2, y: 1)
            }
            .buttonStyle(.plain)

            Spacer()

            // Right: Beam to Ableton status button + utility icons
            HStack(spacing: 12) {
                Button(action: onBeamTap) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(beamDotColor)
                            .frame(width: 8, height: 8)
                        Text(beamButtonTitle)
                            .font(SpaceprintTheme.mono(11.5, weight: .semibold))
                            .tracking(0.7)
                            .foregroundStyle(beamTextColor)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(beamBackgroundColor)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(beamDotColor.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(SpaceprintTheme.ink)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)

                Button(action: onExportWAV) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(activeCapture == nil ? SpaceprintTheme.mutedInk : SpaceprintTheme.ink)
                        .frame(width: 32, height: 32)
                }
                .disabled(activeCapture == nil)
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(SpaceprintTheme.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(SpaceprintTheme.border)
                .frame(height: 1)
        }
    }

    private var beamButtonTitle: String {
        switch beamer.state {
        case .searching:
            return "FINDING ABLETON · LAN"
        case .connected(let hostName, _):
            return "BEAM TO ABLETON · \(hostName)"
        case .beaming:
            return "BEAMING IR..."
        case .beamed:
            return "LOADED IN ABLETON ✓"
        case .error:
            return "ABLETON OFFLINE · SETUP"
        }
    }

    private var beamDotColor: Color {
        switch beamer.state {
        case .connected, .beamed: return SpaceprintTheme.acousticTeal
        case .beaming: return SpaceprintTheme.safetyOrange
        case .searching, .error: return SpaceprintTheme.warningText
        }
    }

    private var beamBackgroundColor: Color {
        switch beamer.state {
        case .connected, .beamed: return SpaceprintTheme.onlinePillBg
        case .beaming, .searching, .error: return SpaceprintTheme.warningBg
        }
    }

    private var beamTextColor: Color {
        switch beamer.state {
        case .connected, .beamed: return SpaceprintTheme.onlinePillText
        case .beaming, .searching, .error: return SpaceprintTheme.warningText
        }
    }
}
