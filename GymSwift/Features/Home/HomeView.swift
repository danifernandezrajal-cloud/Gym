import SwiftUI
import PhotosUI

/// "Hoy": what the signed-in person needs right now. Visits belong to the person, so the week
/// is shown once and counts in every challenge they are in.
struct HomeView: View {
    let name: String
    let checkIn: () -> Void
    private let challenges = DemoChallenge.all

    private var urgent: DemoChallenge? { GymRules.mostUrgent(challenges) }
    private var visitsThisWeek: Int { DemoDay.sampleWeek.filter { $0.mark == .visited }.count }
    private var friends: [DemoMember] { GymRules.friends(in: challenges) }

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        BrandWordmark(height: 30)
                        Spacer()
                        PersonAvatar(name: name, size: 44, isMe: true)
                    }

                    headline
                    week
                    challengeList
                    today
                    lastCheckIn
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .checkInInset(checkIn)
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Semana \(DemoChallenge.madrid.currentWeek) de \(DemoChallenge.madrid.durationWeeks)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GymPalette.muted)
            Group {
                if let urgent, let me = urgent.me {
                    let missing = GymRules.remaining(weekCount: me.weekCount, target: urgent.weeklyTarget)
                    Text("\(missing == 1 ? "Te falta 1" : "Te faltan \(missing)") para \(urgent.name).")
                } else {
                    Text("Semana cumplida en todos tus retos.")
                }
            }
            .font(BrandType.display(36))
            .tracking(-1)
            .foregroundStyle(GymPalette.ink)
            .fixedSize(horizontal: false, vertical: true)
            Text("Quedan \(DemoDay.daysLeft) días para cerrar la semana.")
                .font(.subheadline)
                .foregroundStyle(GymPalette.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private var week: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Tu semana",
                          detail: "\(visitsThisWeek) visitas · cuentan en todos tus retos")
            HStack(spacing: 0) {
                ForEach(DemoDay.sampleWeek) { day in
                    VStack(spacing: 7) {
                        dayDot(day.mark)
                        Text(day.label)
                            .font(.caption.weight(day.mark == .today ? .bold : .medium))
                            .foregroundStyle(day.mark == .today ? GymPalette.accent : GymPalette.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(visitsThisWeek) visitas esta semana")
        }
    }

    @ViewBuilder
    private func dayDot(_ mark: DemoDay.Mark) -> some View {
        switch mark {
        case .visited:
            Circle().fill(GymPalette.ink).frame(width: 34, height: 34)
        case .today:
            Circle().strokeBorder(GymPalette.accent, lineWidth: 2.5).frame(width: 34, height: 34)
        case .rest, .upcoming:
            Circle().strokeBorder(GymPalette.soft, lineWidth: 1.5).frame(width: 34, height: 34)
        }
    }

    private var challengeList: some View {
        GymCard {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: "Tus retos")
                    .padding(.bottom, 4)
                ForEach(Array(challenges.enumerated()), id: \.element.id) { index, challenge in
                    let done = challenge.me?.weekCount ?? 0
                    let met = done >= challenge.weeklyTarget
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(challenge.name)
                                .font(BrandType.title(17))
                                .foregroundStyle(GymPalette.ink)
                            Text(challenge.stake)
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 6) {
                            Text(met ? "\(done)/\(challenge.weeklyTarget) ✓" : "\(done)/\(challenge.weeklyTarget)")
                                .font(BrandType.display(20))
                                .foregroundStyle(met ? GymPalette.muted : GymPalette.ink)
                            ProgressPips(completed: done, target: challenge.weeklyTarget)
                        }
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) {
                        if index > 0 { Rectangle().fill(GymPalette.line).frame(height: 1) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var today: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Hoy han ido",
                          detail: "\(friends.filter(\.wentToday).count) de \(friends.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(friends) { friend in
                        VStack(spacing: 6) {
                            PersonAvatar(name: friend.name, size: 46)
                                .opacity(friend.wentToday ? 1 : 0.5)
                                .padding(3)
                                .overlay {
                                    if friend.wentToday {
                                        Circle().strokeBorder(GymPalette.accent, lineWidth: 2.5)
                                    } else {
                                        Circle().strokeBorder(GymPalette.soft,
                                                              style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                    }
                                }
                            Text(friend.name)
                                .font(.caption.weight(friend.wentToday ? .semibold : .medium))
                                .foregroundStyle(friend.wentToday ? GymPalette.ink : GymPalette.muted)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(friend.wentToday ? "\(friend.name) ha ido hoy" : "\(friend.name) no ha ido hoy")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var lastCheckIn: some View {
        if let post = DemoChallenge.madrid.posts.first {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Último fichaje")
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(GymPalette.raised)
                        .frame(width: 64, height: 64)
                        .overlay {
                            Image(systemName: "photo")
                                .foregroundStyle(GymPalette.muted)
                        }
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(post.person) ha fichado · \(post.visit)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(GymPalette.ink)
                        Text("\(post.time) · \(post.caption)")
                            .font(.caption)
                            .foregroundStyle(GymPalette.muted)
                            .lineLimit(2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Check-in: one photo, counted in every challenge. Saving and sharing need the backend,
/// which does not exist yet, so the final step says so instead of pretending to succeed.
struct CheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var previewImage: UIImage?
    @State private var photoFailed = false
    @State private var showingNotice = false

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Spacer()
                        Button("Cerrar", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                            .accessibilityLabel("Cerrar")
                    }
                    Text("Fichar")
                        .font(BrandType.display(36))
                        .foregroundStyle(GymPalette.ink)
                    Text("Una foto y cuenta en todos tus retos: \(DemoChallenge.all.map(\.name).joined(separator: " · ")).")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        VStack(spacing: 12) {
                            if let previewImage {
                                Image(uiImage: previewImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity)
                                    .frame(maxHeight: 260)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .accessibilityLabel("Foto elegida")
                            } else {
                                Image(systemName: "camera")
                                    .font(.system(size: 34, weight: .regular))
                                Text("Elegir foto")
                                    .font(.headline)
                            }
                            if previewImage != nil {
                                Text("Cambiar foto").font(.caption)
                            }
                        }
                        .foregroundStyle(GymPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 200)
                        .padding(16)
                        .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(GymPalette.soft, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                    }
                    .accessibilityLabel(previewImage == nil ? "Elegir foto" : "Cambiar foto")

                    if photoFailed {
                        Text("No se ha podido abrir esta foto. Prueba con otra.")
                            .font(.caption)
                            .foregroundStyle(GymPalette.accent)
                    }
                    PrimaryAction(title: "Fichar", symbol: "checkmark", enabled: previewImage != nil) {
                        showingNotice = true
                    }
                    .accessibilityIdentifier("confirm-check-in")
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
            }
        }
        .task(id: selectedPhoto) {
            previewImage = nil
            photoFailed = false
            guard let selectedPhoto else { return }
            do {
                let data = try await selectedPhoto.loadTransferable(type: Data.self)
                guard !Task.isCancelled else { return }
                previewImage = data.flatMap(UIImage.init(data:))
                photoFailed = previewImage == nil
            } catch {
                if !Task.isCancelled { photoFailed = true }
            }
        }
        .alert("Fichar aún no está disponible", isPresented: $showingNotice) {
            Button("Vale", role: .cancel) {}
        } message: {
            Text("La foto no se ha guardado ni compartido y no se ha contado ninguna visita.")
        }
    }
}
