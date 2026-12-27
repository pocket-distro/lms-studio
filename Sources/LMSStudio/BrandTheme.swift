import SwiftUI

enum BrandTheme {
    // Cool paper #F4F6F8 (light) / #101415 (dark)
    static let canvas = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x10 / 255.0, green: 0x14 / 255.0, blue: 0x15 / 255.0, alpha: 1.0)
            : NSColor(srgbRed: 0xF4 / 255.0, green: 0xF6 / 255.0, blue: 0xF8 / 255.0, alpha: 1.0)
    })

    // Card surface #FFFFFF (light) / #171C1E (dark)
    static let surface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x17 / 255.0, green: 0x1C / 255.0, blue: 0x1E / 255.0, alpha: 1.0)
            : NSColor.white
    })

    // Subtle elevated pill surface
    static let subtleFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.06)
            : NSColor(srgbRed: 0x10 / 255.0, green: 0x14 / 255.0, blue: 0x15 / 255.0, alpha: 0.045)
    })

    // Crisp 1px hairline
    static let hairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.09)
            : NSColor(srgbRed: 0x10 / 255.0, green: 0x14 / 255.0, blue: 0x15 / 255.0, alpha: 0.09)
    })

    // Cobalt #1442B8 (light) / #4C7EFF (dark)
    static let cobalt = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x4C / 255.0, green: 0x7E / 255.0, blue: 0xFF / 255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x14 / 255.0, green: 0x42 / 255.0, blue: 0xB8 / 255.0, alpha: 1.0)
    })

    static let ink = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0xF4 / 255.0, green: 0xF6 / 255.0, blue: 0xF8 / 255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x10 / 255.0, green: 0x14 / 255.0, blue: 0x15 / 255.0, alpha: 1.0)
    })

    static let secondaryInk = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x9A / 255.0, green: 0xA4 / 255.0, blue: 0xA9 / 255.0, alpha: 1.0)
            : NSColor(srgbRed: 0x5B / 255.0, green: 0x64 / 255.0, blue: 0x69 / 255.0, alpha: 1.0)
    })

    static let activeGreen = Color(red: 0x16 / 255.0, green: 0xA3 / 255.0, blue: 0x4A / 255.0)
    static let busyAmber = Color(red: 0xD9 / 255.0, green: 0x77 / 255.0, blue: 0x06 / 255.0)
    static let sleepGray = Color(red: 0x6B / 255.0, green: 0x72 / 255.0, blue: 0x80 / 255.0)

    static let cornerRadius: CGFloat = 10
}

/// Exact 3×3 Halftone Grid brand mark drawn with SwiftUI `Canvas`.
struct HalftoneGridMark: View {
    var size: CGFloat = 20
    var tint: Color = BrandTheme.cobalt
    var monochrome: Bool = false

    private static let opacities: [Double] = [
        1.00, 0.80, 0.52,
        0.82, 0.58, 0.34,
        0.48, 0.30, 0.16,
    ]

    private static let radiusScales: [CGFloat] = [
        1.00, 0.88, 0.72,
        0.90, 0.76, 0.60,
        0.70, 0.58, 0.44,
    ]

    var body: some View {
        Canvas { context, canvasSize in
            let cell = min(canvasSize.width, canvasSize.height) / 3.0
            let maxRadius = cell * 0.36

            for row in 0..<3 {
                for col in 0..<3 {
                    let index = row * 3 + col
                    let center = CGPoint(
                        x: (CGFloat(col) + 0.5) * cell,
                        y: (CGFloat(row) + 0.5) * cell
                    )
                    let radius = maxRadius * Self.radiusScales[index]
                    let rect = CGRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )
                    let color = monochrome
                        ? Color.primary.opacity(Self.opacities[index])
                        : tint.opacity(Self.opacities[index])
                    context.fill(Path(ellipseIn: rect), with: .color(color))
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct CapabilityPill: View {
    let text: String
    var highlighted: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(highlighted ? BrandTheme.cobalt : BrandTheme.secondaryInk)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(highlighted ? BrandTheme.cobalt.opacity(0.12) : BrandTheme.subtleFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(highlighted ? BrandTheme.cobalt.opacity(0.28) : BrandTheme.hairline, lineWidth: 1)
            )
    }
}

struct StudioCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous)
                    .fill(BrandTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous)
                    .strokeBorder(BrandTheme.hairline, lineWidth: 1)
            )
    }
}

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}
