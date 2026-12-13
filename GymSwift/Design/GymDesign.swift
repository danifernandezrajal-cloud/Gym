import SwiftUI

struct GymPalette {
    static let background = Color(red: 0.039, green: 0.071, blue: 0.078)
    static let surface = Color(red: 0.077, green: 0.112, blue: 0.117)
    static let raised = Color(red: 0.13, green: 0.18, blue: 0.18)
    static let line = Color.white.opacity(0.09)
    static let muted = Color(red: 0.68, green: 0.73, blue: 0.72)
    static let green = Color(red: 0.376, green: 0.898, blue: 0.557)
    static let amber = Color(red: 1.00, green: 0.70, blue: 0.38)
}

enum BrandType {
    static func display(_ size: CGFloat) -> Font {
        .custom("AvenirNext-Heavy", size: size, relativeTo: .largeTitle)
    }

    static func title(_ size: CGFloat) -> Font {
        .custom("AvenirNext-DemiBold", size: size, relativeTo: .title)
    }
}

struct BrandWordmark: View {
    var body: some View {
        HStack(spacing: 7) {
            Image("BrandMark")
                .resizable()
                .scaledToFit()
                .frame(width: 25, height: 25)
            Text("allin")
                .font(BrandType.display(23))
                .tracking(-1.6)
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("allin")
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
        ZStack {
            GymPalette.background
            RadialGradient(colors: [GymPalette.green.opacity(0.10), .clear], center: .topTrailing,
                           startRadius: 40, endRadius: 420)
            RadialGradient(colors: [GymPalette.amber.opacity(0.035), .clear], center: .bottomLeading,
                           startRadius: 50, endRadius: 390)
        }
        .ignoresSafeArea()
    }
}

struct GymCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(LinearGradient(colors: [GymPalette.raised.opacity(0.72), GymPalette.surface],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(GymPalette.line))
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
            .font(BrandType.title(16))
            .foregroundStyle(GymPalette.background)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .background(enabled ? GymPalette.green : GymPalette.green.opacity(0.35),
                        in: RoundedRectangle(cornerRadius: 16))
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
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 48)
                .padding(.horizontal, 12)
                .gymGlass(in: RoundedRectangle(cornerRadius: 15))
        }
        .accessibilityLabel(title)
    }
}

struct ProgressPips: View {
    let completed: Int
    let target: Int

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<max(0, target), id: \.self) { index in
                Circle()
                    .fill(index < completed ? GymPalette.green : Color.white.opacity(0.24))
                    .frame(width: 12, height: 12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(completed) of \(target) visits this week")
    }
}

struct DemoBadge: View {
    var body: some View {
        Text("PREVIEW · NOT LIVE")
            .font(BrandType.title(10))
            .tracking(1.6)
            .foregroundStyle(GymPalette.green)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .gymGlass(in: Capsule())
            .accessibilityLabel("Demo mode, no real workouts or challenges")
    }
}

struct PersonAvatar: View {
    let name: String
    var size: CGFloat = 42

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
            .foregroundStyle(GymPalette.green)
            .frame(width: size, height: size)
            .background(GymPalette.green.opacity(0.16), in: Circle())
            .overlay(Circle().strokeBorder(GymPalette.green.opacity(0.28)))
            .accessibilityLabel(name)
    }
}
