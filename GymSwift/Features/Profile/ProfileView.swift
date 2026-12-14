import SwiftUI

/// "Tú": the person's standing with their friends: rounds won, stakes paid, rivalries.
struct ProfileView: View {
    let name: String
    let reset: () -> Void
    @State private var confirmReset = false

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BrandWordmark(height: 30)
                    VStack(spacing: 12) {
                        PersonAvatar(name: name, size: 92, isMe: true)
                        Text(name)
                            .font(BrandType.display(32))
                            .foregroundStyle(GymPalette.ink)
                        Text("\(DemoChallenge.all.count) retos activos")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)

                    GymCard {
                        HStack(alignment: .top, spacing: 10) {
                            stat("1", label: "Rondas ganadas")
                            stat("0", label: "Castigos pagados")
                            stat("2", label: "Semanas seguidas")
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Palmarés")
                        GymCard {
                            HStack(spacing: 14) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 24))
                                    .foregroundStyle(GymPalette.accent)
                                    .frame(width: 52, height: 52)
                                    .background(GymPalette.raised, in: RoundedRectangle(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Ronda de septiembre")
                                        .font(.headline)
                                        .foregroundStyle(GymPalette.ink)
                                    Text("Madrid Grind · 11 de 12 visitas")
                                        .font(.subheadline)
                                        .foregroundStyle(GymPalette.muted)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Rivalidades")
                        GymCard {
                            HStack(spacing: 12) {
                                PersonAvatar(name: "Willy", size: 40)
                                Text("Willy")
                                    .font(.headline)
                                    .foregroundStyle(GymPalette.ink)
                                Spacer()
                                Text("1 – 1")
                                    .font(BrandType.display(22))
                                    .foregroundStyle(GymPalette.ink)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }

                    GlassAction(title: "Cambiar de nombre", symbol: "arrow.counterclockwise") {
                        confirmReset = true
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .confirmationDialog("¿Borrar el nombre guardado en este iPhone?", isPresented: $confirmReset) {
            Button("Borrar nombre", role: .destructive, action: reset)
        } message: {
            Text("Volverás al inicio. No se borra ninguna cuenta ni ningún reto.")
        }
    }

    private func stat(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(BrandType.display(26))
                .foregroundStyle(GymPalette.ink)
            Text(label)
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
