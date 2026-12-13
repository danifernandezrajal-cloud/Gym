import SwiftUI
import PhotosUI

struct HomeView: View {
    let name: String
    @State private var notice: PreviewNotice?
    @State private var showingCheckIn = false
    private let challenge = DemoChallenge.madrid

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            BrandWordmark()
                            Text("Hey, \(name).")
                                .font(BrandType.title(34))
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        PersonAvatar(name: name)
                    }

                    DemoBadge()

                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("FEATURED CHALLENGE · SAMPLE").font(.caption.bold()).tracking(1.1).foregroundStyle(GymPalette.muted)
                            Text(challenge.name).font(.title2.bold()).foregroundStyle(.white)
                            Text("Week \(challenge.currentWeek) of \(challenge.durationWeeks)  ·  4 days left")
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer()
                    }
                    .padding(18)
                    .gymGlass(in: RoundedRectangle(cornerRadius: 22))
                    .accessibilityElement(children: .combine)

                    GymCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("MADRID GRIND · SAMPLE WEEK").font(.caption.bold()).tracking(1.3).foregroundStyle(GymPalette.muted)
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("3 / 4").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                Text("visits").font(BrandType.title(18)).foregroundStyle(GymPalette.muted)
                            }
                            ProgressPips(completed: 3, target: challenge.weeklyTarget)
                            Label("2 week commitment streak", systemImage: "flame.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(GymPalette.amber)
                        }
                    }
                    PrimaryAction(title: "Check in", symbol: "plus.circle.fill") { showingCheckIn = true }

                    GymCard {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: "trophy.fill")
                                .font(.title3)
                                .foregroundStyle(GymPalette.amber)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("AT STAKE").font(.caption.bold()).tracking(1.3).foregroundStyle(GymPalette.muted)
                                Text(challenge.stake).font(.headline).foregroundStyle(.white)
                                Text("Social commitment only · no money handled")
                                    .font(.caption)
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                    }

                    Text("THE CREW")
                        .font(.caption.bold())
                        .tracking(1.8)
                        .foregroundStyle(GymPalette.muted)
                        .padding(.top, 8)
                    ForEach(challenge.posts) { post in
                        postCard(post)
                    }

                    GymCard {
                        HStack(spacing: 14) {
                            PersonAvatar(name: "Santi")
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Santi needs 3 more visits")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                Text("4 days remaining")
                                    .font(.caption)
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                        GlassAction(title: "Nudge", symbol: "hand.raised.fill") { notice = .nudge }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 30)
            }
        }
        .sheet(isPresented: $showingCheckIn) {
            CheckInPreview()
        }
        .alert(item: $notice) { item in
            switch item {
            case .nudge:
                Alert(title: Text("Nudges aren't live yet"),
                      message: Text("No notification has been sent."),
                      dismissButton: .default(Text("Got it")))
            }
        }
    }

    private func postCard(_ post: DemoPost) -> some View {
        GymCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    PersonAvatar(name: post.person)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(post.person) completed visit \(post.visit)")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        Text(post.time).font(.caption).foregroundStyle(GymPalette.muted)
                    }
                }
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(LinearGradient(colors: [GymPalette.raised, GymPalette.background],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    RoundedRectangle(cornerRadius: 22)
                        .strokeBorder(GymPalette.green.opacity(0.26), lineWidth: 1)
                        .frame(width: 132, height: 100)
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 38, weight: .ultraLight))
                        .foregroundStyle(GymPalette.green.opacity(0.8))
                    Text("PHOTO PROOF · SAMPLE")
                        .font(BrandType.title(10))
                        .tracking(2)
                        .foregroundStyle(GymPalette.muted)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 18)
                }
                .frame(height: 205)
                Text(post.caption).font(.subheadline).foregroundStyle(.white)
                Text(post.reactions).font(.caption.weight(.medium)).foregroundStyle(GymPalette.green)
            }
        }
    }
}

private enum PreviewNotice: String, Identifiable {
    case nudge
    var id: String { rawValue }
}

private struct CheckInPreview: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedChallengeID: String?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var previewImage: UIImage?
    @State private var photoFailed = false
    @State private var showingNotice = false

    private var selectedChallenge: DemoChallenge? {
        DemoChallenge.all.first { $0.id == selectedChallengeID }
    }

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        DemoBadge()
                        Spacer()
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                            .accessibilityLabel("Close check-in preview")
                    }
                    Text("+ Check in")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Text("Choose one challenge and one photo as proof of your visit.")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)

                    Text("1 · WHICH CHALLENGE?")
                        .font(.caption.bold())
                        .tracking(1.3)
                        .foregroundStyle(GymPalette.green)
                    ForEach(DemoChallenge.all) { challenge in
                        Button {
                            selectedChallengeID = challenge.id
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(challenge.name).font(.headline).foregroundStyle(.white)
                                    Text("\(challenge.weeklyTarget) visits/week · Week \(challenge.currentWeek)")
                                        .font(.caption)
                                        .foregroundStyle(GymPalette.muted)
                                }
                                Spacer()
                                Image(systemName: selectedChallengeID == challenge.id ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedChallengeID == challenge.id ? GymPalette.green : GymPalette.muted)
                            }
                            .padding(18)
                            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18)
                                .strokeBorder(selectedChallengeID == challenge.id ? GymPalette.green : GymPalette.line))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Select \(challenge.name) for check-in")
                        .accessibilityAddTraits(selectedChallengeID == challenge.id ? .isSelected : [])
                    }

                    Text("2 · ADD PHOTO PROOF")
                        .font(.caption.bold())
                        .tracking(1.3)
                        .foregroundStyle(GymPalette.green)
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        VStack(spacing: 12) {
                            if let previewImage {
                                Image(uiImage: previewImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity)
                                    .frame(maxHeight: 230)
                                    .accessibilityLabel("Selected photo preview")
                            } else {
                                Image(systemName: "photo.badge.plus")
                                    .font(.system(size: 38))
                                Text("Choose a photo from your library")
                                    .font(.headline)
                            }
                            Text(previewImage == nil ? "Photo stays on this screen only" : "Change photo")
                                .font(.caption)
                        }
                        .foregroundStyle(GymPalette.green)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 165)
                        .padding(16)
                        .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GymPalette.line))
                    }
                    .accessibilityLabel(previewImage == nil ? "Choose a photo from your library" : "Change photo")
                    if photoFailed {
                        Text("This photo couldn't be opened. Please choose another.")
                            .font(.caption)
                            .foregroundStyle(GymPalette.amber)
                    }
                    PrimaryAction(title: "Preview check-in", symbol: "arrow.right",
                                  enabled: selectedChallenge != nil && previewImage != nil) {
                        showingNotice = true
                    }
                    Text("Demo only · no photo is saved, uploaded or shared. No visit is counted.")
                        .font(.caption)
                        .foregroundStyle(GymPalette.muted)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 24)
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
        .alert("Check-in preview only", isPresented: $showingNotice) {
            Button("Got it", role: .cancel) {}
        } message: {
            Text("Photo chosen for \(selectedChallenge?.name ?? "this challenge"). Nothing was saved or uploaded, and no visit was counted.")
        }
    }
}
