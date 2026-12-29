import SwiftUI

/// Tactile Braun / Teenage Engineering inspired rotary dial with vertical drag and double-tap reset.
struct RotaryKnob: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let defaultValue: Double
    let format: (Double) -> String

    @State private var dragStartValue: Double?

    private var normalized: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0.5 }
        return max(0, min(1, (value - range.lowerBound) / span))
    }

    private var angleDegrees: Double {
        // -135° to +135° sweep
        -135.0 + normalized * 270.0
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(label)
                .font(SpaceprintTheme.mono(10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(SpaceprintTheme.mutedInk)

            ZStack {
                // Radial tick marks around the dial
                ForEach(0..<11, id: \.self) { idx in
                    let deg = -135.0 + Double(idx) * 27.0
                    Rectangle()
                        .fill(idx == 5 ? SpaceprintTheme.ink.opacity(0.45) : SpaceprintTheme.borderDark.opacity(0.65))
                        .frame(width: 1.2, height: idx == 5 ? 6 : 4)
                        .offset(y: -29)
                        .rotationEffect(.degrees(deg))
                }

                // Recessed knob body
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [SpaceprintTheme.surfaceElevated, SpaceprintTheme.surface],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)
                    .overlay(
                        Circle()
                            .stroke(SpaceprintTheme.borderDark, lineWidth: 1.1)
                    )
                    .shadow(color: Color.black.opacity(0.08), radius: 2, x: 0, y: 1.5)

                // Indicator line
                RoundedRectangle(cornerRadius: 1)
                    .fill(SpaceprintTheme.ink)
                    .frame(width: 2.2, height: 14)
                    .offset(y: -12)
                    .rotationEffect(.degrees(angleDegrees))
            }
            .frame(width: 62, height: 62)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { gesture in
                        if dragStartValue == nil {
                            dragStartValue = value
                        }
                        let start = dragStartValue ?? value
                        let deltaNormalized = Double(-gesture.translation.height) / 140.0
                        let span = range.upperBound - range.lowerBound
                        let next = start + deltaNormalized * span
                        value = min(range.upperBound, max(range.lowerBound, next))
                    }
                    .onEnded { _ in
                        dragStartValue = nil
                    }
            )
            .onTapGesture(count: 2) {
                value = defaultValue
            }

            Text(format(value))
                .font(SpaceprintTheme.mono(10.5, weight: .regular))
                .foregroundStyle(SpaceprintTheme.mutedInk)
        }
    }
}
