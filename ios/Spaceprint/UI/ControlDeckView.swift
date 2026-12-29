import SwiftUI

struct ControlDeckView: View {
    @Binding var selectedMode: CaptureMode
    @Binding var shaping: IRShapingParams
    let isBusy: Bool
    let activeAudition: AuditionStimulus?
    let onPrimaryCaptureTap: () -> Void
    let onAuditionTap: (AuditionStimulus) -> Void

    var body: some View {
        HStack(spacing: 22) {
            // Left: Hardware Mode Segmented Switch
            HStack(spacing: 0) {
                ForEach(CaptureMode.allCases) { mode in
                    let active = selectedMode == mode
                    Button {
                        selectedMode = mode
                    } label: {
                        Text(mode.rawValue)
                            .font(SpaceprintTheme.mono(10.5, weight: .semibold))
                            .tracking(0.5)
                            .foregroundStyle(active ? SpaceprintTheme.safetyOrange : SpaceprintTheme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(active ? SpaceprintTheme.ink : SpaceprintTheme.surfaceElevated)
                    }
                    .buttonStyle(.plain)

                    if mode != CaptureMode.allCases.last {
                        Rectangle()
                            .fill(SpaceprintTheme.borderDark)
                            .frame(width: 1, height: 34)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(SpaceprintTheme.borderDark, lineWidth: 1.2)
            )

            Divider().frame(height: 76).overlay(SpaceprintTheme.border)

            // Center-Left: 4 Tactile Rotary Encoders
            HStack(spacing: 18) {
                RotaryKnob(
                    label: "TRIM",
                    value: $shaping.trimDB,
                    range: -12...12,
                    defaultValue: 0.0,
                    format: { String(format: "%+.1f dB", $0) }
                )
                RotaryKnob(
                    label: "TAIL CLEAN",
                    value: $shaping.tailClean,
                    range: 0...1,
                    defaultValue: 0.45,
                    format: { "\(Int(($0 * 100).rounded()))%" }
                )
                RotaryKnob(
                    label: "TILT EQ",
                    value: $shaping.tiltEQ,
                    range: -6...6,
                    defaultValue: 0.0,
                    format: { String(format: "%+.1f dB", $0) }
                )
                RotaryKnob(
                    label: "WIDTH",
                    value: $shaping.width,
                    range: 0...2,
                    defaultValue: 1.0,
                    format: { "\(Int(($0 * 100).rounded()))%" }
                )
            }

            Spacer()

            // Center-Right: Signature Safety-Orange Tactile Capture Trigger
            Button(action: onPrimaryCaptureTap) {
                ZStack {
                    Circle()
                        .fill(SpaceprintTheme.surface)
                        .frame(width: 88, height: 88)
                        .overlay(
                            Circle()
                                .stroke(SpaceprintTheme.borderDark, lineWidth: 1.5)
                        )
                        .shadow(color: Color.black.opacity(0.10), radius: 3, y: 2)

                    Circle()
                        .fill(isBusy ? SpaceprintTheme.ink : SpaceprintTheme.safetyOrange)
                        .frame(width: 74, height: 74)
                        .overlay(
                            Circle()
                                .stroke(Color.black.opacity(0.15), lineWidth: 1)
                        )

                    VStack(spacing: 4) {
                        Circle()
                            .fill(isBusy ? SpaceprintTheme.safetyOrange : SpaceprintTheme.ink)
                            .frame(width: 8, height: 8)
                        Text(captureButtonCaption)
                            .font(SpaceprintTheme.mono(9.5, weight: .bold))
                            .tracking(0.5)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(isBusy ? Color.white : SpaceprintTheme.ink)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            // Right: Instant Headphone Audition Trigger Pads
            HStack(spacing: 10) {
                ForEach(AuditionStimulus.allCases) { stim in
                    let isPlaying = activeAudition == stim
                    Button {
                        onAuditionTap(stim)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: isPlaying ? "speaker.wave.3.fill" : "speaker.wave.2")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(isPlaying ? SpaceprintTheme.safetyOrange : SpaceprintTheme.ink)
                            Text(stim.rawValue)
                                .font(SpaceprintTheme.mono(10.5, weight: .semibold))
                                .tracking(0.6)
                                .foregroundStyle(SpaceprintTheme.ink)
                        }
                        .frame(width: 62, height: 60)
                        .background(isPlaying ? SpaceprintTheme.surface : SpaceprintTheme.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(isPlaying ? SpaceprintTheme.safetyOrange : SpaceprintTheme.borderDark, lineWidth: isPlaying ? 1.5 : 1)
                        )
                        .shadow(color: Color.black.opacity(0.05), radius: 1.5, y: 1)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(SpaceprintTheme.surface.opacity(0.65))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(SpaceprintTheme.border)
                .frame(height: 1)
        }
    }

    private var captureButtonCaption: String {
        if isBusy { return "WORKING" }
        switch selectedMode {
        case .sweep: return "CAPTURE /\nSWEEP"
        case .r05Import: return "R-05 /\nPLAY+SD"
        case .transient: return "LISTEN /\nCLAP"
        }
    }
}
