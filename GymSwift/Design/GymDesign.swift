import SwiftUI

struct GymPalette {
    static let background = Color(red: 0.035, green: 0.055, blue: 0.07)
    static let surface = Color(red: 0.085, green: 0.115, blue: 0.13)
    static let raised = Color(red: 0.12, green: 0.16, blue: 0.17)
    static let line = Color.white.opacity(0.10)
    static let muted = Color(red: 0.64, green: 0.70, blue: 0.71)
    static let green = Color(red: 0.38, green: 0.90, blue: 0.56)
    static let amber = Color(red: 1.00, green: 0.70, blue: 0.38)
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
            RadialGradient(colors: [GymPalette.green.opacity(0.13), .clear], center: .topTrailing,
                           startRadius: 40, endRadius: 420)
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
            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 22))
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
            .font(.system(size: 16, weight: .bold))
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
        Text("DEMO · NOT LIVE")
            .font(.system(size: 10, weight: .heavy, design: .rounded))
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
