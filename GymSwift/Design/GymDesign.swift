import SwiftUI
import UIKit

/// allin palette. Every colour adapts to light (warm paper and ink) and dark (black and white)
/// appearance; the poker-chip red accent and the avatar tints keep colour in both.
struct GymPalette {
    static let background = Color(light: 0xF4F1EA, dark: 0x0B0A09)
    static let surface = Color(light: 0xFFFFFF, dark: 0x171615)
    static let raised = Color(light: 0xEEE9DF, dark: 0x22201E)
    static let ink = Color(light: 0x1A1714, dark: 0xFFFFFF)
    static let muted = Color(light: 0x6B645B, dark: 0xA19C96)
    static let line = Color(light: 0xE2DCD0, dark: 0x2B2927)
    static let soft = Color(light: 0xD3CCBF, dark: 0x45413D)
    static let accent = Color(light: 0xD2401F, dark: 0xFF5A36)

    /// Avatar tints, picked per person so the same friend keeps the same colour everywhere.
    static let tints: [Color] = [
        Color(light: 0xE7D7C1, dark: 0x5A4632),
        Color(light: 0xD6DDE4, dark: 0x2F4A63),
        Color(light: 0xE4D9E2, dark: 0x563A55),
        Color(light: 0xDCE2D3, dark: 0x3D5234),
        Color(light: 0xE9DFD0, dark: 0x5C4A2E)
    ]

    static func tint(for id: String) -> Color {
        let sum = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return tints[sum % tints.count]
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

enum BrandType {
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy)
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold)
    }
}

/// The allin wordmark drawn as strokes, so it follows light and dark mode. Geometry matches
/// `Branding/make_logo.py` (812 × 340 units, 56-unit rounded stroke, accent dot on the i).
struct BrandWordmark: View {
    var height: CGFloat = 28

    var body: some View {
        let scale = height / 340
        ZStack(alignment: .topLeading) {
            WordmarkStrokes()
                .stroke(GymPalette.ink, style: StrokeStyle(lineWidth: 56 * scale, lineCap: .round))
            Circle()
                .fill(GymPalette.accent)
                .frame(width: 70 * scale, height: 70 * scale)
                .offset(x: 473 * scale, y: -7 * scale)
        }
        .frame(width: 812 * scale, height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("allin")
    }
}

private struct WordmarkStrokes: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.height / 340
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var path = Path()
        path.addEllipse(in: CGRect(x: rect.minX + 28 * s, y: rect.minY + 138 * s, width: 174 * s, height: 174 * s))
        let stems: [(CGFloat, CGFloat)] = [(202, 128), (304, 28), (406, 28), (508, 128)]
        for (x, top) in stems {
            path.move(to: point(x, top))
            path.addLine(to: point(x, 302))
        }
        path.move(to: point(610, 302))
        path.addLine(to: point(610, 215))
        path.addArc(center: point(697, 215), radius: 87 * s,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: point(784, 302))
        return path
    }
}

extension View {
    @ViewBuilder
    func gymGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
        }
    }
}

struct GymBackground: View {
    var body: some View {
        GymPalette.background.ignoresSafeArea()
    }
}

struct GymCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GymPalette.line))
    }
}

/// Small section header used across screens ("Tu semana", "Hoy han ido"…).
struct SectionHeader: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(GymPalette.ink)
            Spacer(minLength: 8)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(GymPalette.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct PrimaryAction: View {
    let title: String
    var symbol: String? = nil
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let symbol { Image(systemName: symbol) }
                Text(title)
            }
            .font(BrandType.title(17))
            .foregroundStyle(GymPalette.background)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background(enabled ? GymPalette.ink : GymPalette.soft, in: Capsule())
        }
        .disabled(!enabled)
        .accessibilityLabel(title)
    }
}

struct GlassAction: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(GymPalette.ink)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 48)
                .padding(.horizontal, 12)
                .gymGlass(in: Capsule())
                .overlay(Capsule().strokeBorder(GymPalette.line))
        }
        .accessibilityLabel(title)
    }
}

/// The check-in button. On iOS 26 it lives in the tab bar's glass accessory; on earlier
/// versions it floats above the tab bar with a material background.
struct CheckInButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Fichar", systemImage: "camera.fill")
                .font(BrandType.title(17))
                .foregroundStyle(GymPalette.ink)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
        }
        .accessibilityLabel("Fichar")
    }
}

extension View {
    /// Adds the floating check-in button on iOS 18–25, where there is no tab bar accessory.
    @ViewBuilder
    func checkInInset(_ action: @escaping () -> Void) -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            safeAreaInset(edge: .bottom) {
                CheckInButton(action: action)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(GymPalette.line))
                    .padding(.horizontal, 22)
                    .padding(.bottom, 8)
            }
        }
    }
}

struct ProgressPips: View {
    let completed: Int
    let target: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(0, target), id: \.self) { index in
                Capsule()
                    .fill(index < completed ? GymPalette.ink : GymPalette.soft)
                    .frame(width: 16, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(completed) de \(target) visitas esta semana")
    }
}

struct PersonAvatar: View {
    let name: String
    var size: CGFloat = 42
    var isMe = false

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.38, weight: .bold))
            .foregroundStyle(isMe ? GymPalette.background : GymPalette.ink)
            .frame(width: size, height: size)
            .background(isMe ? GymPalette.ink : GymPalette.tint(for: name), in: Circle())
            .accessibilityLabel(name)
    }
}
