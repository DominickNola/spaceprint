import SwiftUI

enum SpaceprintTheme {
    // Warm Braun / Teenage Engineering matte light hardware palette
    static let background = Color(red: 0.949, green: 0.945, blue: 0.925)       // #F2F1EC
    static let surface = Color(red: 0.918, green: 0.914, blue: 0.890)          // #EAE9E3
    static let surfaceElevated = Color(red: 0.973, green: 0.971, blue: 0.957)  // #F8F8F4
    static let border = Color(red: 0.824, green: 0.820, blue: 0.788)           // #D2D1C9
    static let borderDark = Color(red: 0.690, green: 0.686, blue: 0.655)       // #B0AFA7

    static let ink = Color(red: 0.133, green: 0.137, blue: 0.145)              // #222325
    static let mutedInk = Color(red: 0.459, green: 0.459, blue: 0.439)         // #757570

    static let safetyOrange = Color(red: 0.949, green: 0.329, blue: 0.106)     // #F2541B
    static let acousticTeal = Color(red: 0.122, green: 0.616, blue: 0.545)     // #1F9D8B
    static let onlinePillBg = Color(red: 0.847, green: 0.941, blue: 0.902)     // #D8F0E6
    static let onlinePillText = Color(red: 0.090, green: 0.498, blue: 0.345)   // #177F58
    static let warningBg = Color(red: 0.980, green: 0.925, blue: 0.843)        // #FAEBD7
    static let warningText = Color(red: 0.710, green: 0.365, blue: 0.060)      // #B55D0F

    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func sans(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

/// Subtle architectural dot-grid background for the main acoustic scope display.
struct DotGridBackground: View {
    var spacing: CGFloat = 18

    var body: some View {
        Canvas { ctx, size in
            let dotColor = SpaceprintTheme.border.opacity(0.75)
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    let rect = CGRect(x: x - 0.85, y: y - 0.85, width: 1.7, height: 1.7)
                    ctx.fill(Path(ellipseIn: rect), with: .color(dotColor))
                    x += spacing
                }
                y += spacing
            }
        }
    }
}
