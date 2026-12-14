import SwiftUI
import PhotosUI

/// "Today": what the signed-in person needs right now. Visits belong to the person, so the week
/// is shown once and counts in every challenge they are in.
struct HomeView: View {
    let name: String
    let checkIn: () -> Void
    let openChat: () -> Void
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
                        MyAvatar(name: name, size: 44)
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
            Text("Week \(DemoChallenge.madrid.currentWeek) of \(DemoChallenge.madrid.durationWeeks)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GymPalette.muted)
            Group {
                if let urgent, let me = urgent.me {
                    let missing = GymRules.remaining(weekCount: me.weekCount, target: urgent.weeklyTarget)
                    Text("\(missing) more for \(urgent.name).")
                } else {
                    Text("Week done in every challenge.")
                }
            }
            .font(BrandType.display(36))
            .tracking(-1)
            .foregroundStyle(GymPalette.ink)
            .fixedSize(horizontal: false, vertical: true)
            Text("\(DemoDay.daysLeft) days left this week.")
                .font(.subheadline)
                .foregroundStyle(GymPalette.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private var week: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Your week",
                          detail: "\(visitsThisWeek) visits · count in every challenge")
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
            .accessibilityLabel("\(visitsThisWeek) visits this week")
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
                SectionHeader(title: "Your challenges")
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
            SectionHeader(title: "Went today",
                          detail: "\(friends.filter(\.wentToday).count) of \(friends.count)")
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
                        .accessibilityLabel(friend.wentToday ? "\(friend.name) went today" : "\(friend.name) hasn't gone today")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var lastCheckIn: some View {
        if let post = DemoChallenge.madrid.posts.first {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Latest check-in")
                Button(action: openChat) {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(GymPalette.raised)
                            .frame(width: 64, height: 64)
                            .overlay {
                                Image(systemName: "photo")
                                    .foregroundStyle(GymPalette.muted)
                            }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(post.person) checked in · \(post.visit)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(GymPalette.ink)
                            Text("\(post.time) · \(post.caption)")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "bubble.left.and.bubble.right")
                            .foregroundStyle(GymPalette.muted)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(post.person) checked in, \(post.visit). Open the chat")
            }
        }
    }
}

/// Check-in: take a photo at the gym (or pick one), see it stamped with the time, add an
/// optional caption, and check in once for every challenge. Saving and sharing need the backend,
/// so the final step says so and offers to show what happens next, clearly as a preview.
struct CheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var captionFocused: Bool
    @State private var libraryItem: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var takenAt = Date.now
    @State private var caption = ""
    @State private var photoFailed = false
    @State private var showingCamera = false
    @State private var showingNotice = false
    @State private var showingResult = false

    private let challenges = DemoChallenge.all
    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        ZStack {
            GymBackground()
            if showingResult {
                CheckInResult(photo: image, outcome: GymRules.checkInOutcome(challenges)) { dismiss() }
                    .transition(.opacity)
            } else {
                capture
            }
        }
        .animation(.smooth(duration: 0.3), value: showingResult)
        .fullScreenCover(isPresented: $showingCamera) {
            CameraPicker { photo in
                image = photo
                takenAt = .now
                photoFailed = false
            }
            .ignoresSafeArea()
        }
        .task(id: libraryItem) {
            guard let libraryItem else { return }
            photoFailed = false
            do {
                let data = try await libraryItem.loadTransferable(type: Data.self)
                guard !Task.isCancelled else { return }
                if let loaded = data.flatMap(UIImage.init(data:)) {
                    image = loaded
                    takenAt = .now
                } else {
                    photoFailed = true
                }
            } catch {
                if !Task.isCancelled { photoFailed = true }
            }
        }
        .alert("Check-in isn't available yet", isPresented: $showingNotice) {
            Button("See what happens next") { showingResult = true }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your photo wasn't saved or shared, and no visit was counted.")
        }
    }

    private var capture: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Spacer()
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(GymPalette.ink)
                        .frame(width: 44, height: 44)
                        .gymGlass(in: Circle())
                        .accessibilityLabel("Close")
                }
                Text("Check in")
                    .font(BrandType.display(36))
                    .foregroundStyle(GymPalette.ink)
                Text("One photo counts in all your challenges: \(challenges.map(\.name).joined(separator: " · ")).")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)

                if let image {
                    StampedPhoto(image: image, takenAt: takenAt)
                    HStack(spacing: 10) {
                        if cameraAvailable {
                            GlassAction(title: "Retake", symbol: "camera.rotate") { showingCamera = true }
                        }
                        PhotosPicker(selection: $libraryItem, matching: .images) {
                            Label("Library", systemImage: "photo.on.rectangle")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(GymPalette.ink)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 48)
                                .gymGlass(in: Capsule())
                                .overlay(Capsule().strokeBorder(GymPalette.line))
                        }
                        .accessibilityLabel("Choose another photo from library")
                    }
                    TextField("Add a caption (optional)", text: $caption)
                        .focused($captionFocused)
                        .submitLabel(.done)
                        .onSubmit { captionFocused = false }
                        .foregroundStyle(GymPalette.ink)
                        .padding(15)
                        .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(GymPalette.line))
                        .accessibilityLabel("Caption")
                        .onChange(of: caption) { _, text in
                            if text.count > 80 { caption = String(text.prefix(80)) }
                        }
                } else {
                    emptyPhoto
                }

                if photoFailed {
                    Text("Couldn't open this photo. Try another one.")
                        .font(.caption)
                        .foregroundStyle(GymPalette.accent)
                }

                PrimaryAction(title: "Check in", symbol: "checkmark", enabled: image != nil) {
                    captionFocused = false
                    showingNotice = true
                }
                .accessibilityIdentifier("confirm-check-in")
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var emptyPhoto: some View {
        VStack(spacing: 12) {
            if cameraAvailable {
                Button { showingCamera = true } label: {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 34))
                        Text("Take photo")
                            .font(.headline)
                        Text("At the gym, right now")
                            .font(.caption)
                            .foregroundStyle(GymPalette.muted)
                    }
                    .foregroundStyle(GymPalette.ink)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 220)
                    .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(GymPalette.soft, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Take photo")
            }
            PhotosPicker(selection: $libraryItem, matching: .images) {
                Label("Choose from library", systemImage: "photo.on.rectangle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(GymPalette.ink)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: cameraAvailable ? 48 : 220)
                    .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: cameraAvailable ? 24 : 20))
                    .overlay(RoundedRectangle(cornerRadius: cameraAvailable ? 24 : 20)
                        .strokeBorder(GymPalette.soft, style: StrokeStyle(lineWidth: 1.5, dash: cameraAvailable ? [] : [6, 4])))
            }
            .accessibilityLabel("Choose from library")
        }
    }
}

/// The check-in photo with its time stamp, like a ticket: day, time and the allin mark.
/// Once check-ins are live the stamp comes from the server, not the phone.
private struct StampedPhoto: View {
    let image: UIImage
    let takenAt: Date

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .frame(height: 340)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 8) {
                    Circle().fill(GymPalette.accent).frame(width: 8, height: 8)
                    Text(takenAt.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                        .font(.system(size: 13, weight: .bold).monospacedDigit())
                    Text("allin")
                        .font(.system(size: 13, weight: .heavy))
                        .opacity(0.8)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.black.opacity(0.55), in: Capsule())
                .padding(12)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Check-in photo, \(takenAt.formatted(date: .abbreviated, time: .shortened))")
    }
}

/// What a check-in will feel like once it is live: each challenge's week moving on, who else
/// went today and where the photo goes. Marked as a preview because nothing was counted.
private struct CheckInResult: View {
    let photo: UIImage?
    let outcome: [CheckInOutcome]
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private var friendsToday: [DemoMember] { GymRules.friends(in: DemoChallenge.all).filter(\.wentToday) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("PREVIEW · NOTHING WAS COUNTED")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(GymPalette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                ZStack {
                    Circle()
                        .fill(GymPalette.accent)
                        .frame(width: 96, height: 96)
                    Image(systemName: "checkmark")
                        .font(.system(size: 40, weight: .heavy))
                        .foregroundStyle(.white)
                }
                .scaleEffect(appeared ? 1 : 0.4)
                .opacity(appeared ? 1 : 0)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)

                Text(headline)
                    .font(BrandType.display(36))
                    .tracking(-1)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(GymPalette.ink)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)

                GymCard {
                    VStack(spacing: 0) {
                        ForEach(Array(outcome.enumerated()), id: \.element.id) { index, item in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name)
                                        .font(BrandType.title(17))
                                        .foregroundStyle(GymPalette.ink)
                                    Text(item.completesWeek ? "Week done" : item.wasAlreadyDone ? "Already done · keeps your streak safe" : "\(item.target - item.after) to go")
                                        .font(.caption.weight(item.completesWeek ? .semibold : .regular))
                                        .foregroundStyle(item.completesWeek ? GymPalette.accent : GymPalette.muted)
                                }
                                Spacer()
                                HStack(spacing: 6) {
                                    if !item.wasAlreadyDone {
                                        Text("\(item.before)/\(item.target)")
                                            .foregroundStyle(GymPalette.muted)
                                            .strikethrough()
                                        Image(systemName: "arrow.right")
                                            .font(.caption)
                                            .foregroundStyle(GymPalette.muted)
                                    }
                                    Text("\(item.after)/\(item.target)\(item.after >= item.target ? " ✓" : "")")
                                        .foregroundStyle(GymPalette.ink)
                                }
                                .font(BrandType.display(18))
                            }
                            .padding(.vertical, 12)
                            .overlay(alignment: .top) {
                                if index > 0 { Rectangle().fill(GymPalette.line).frame(height: 1) }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                if !friendsToday.isEmpty {
                    HStack(spacing: 12) {
                        HStack(spacing: -10) {
                            ForEach(friendsToday) { friend in
                                PersonAvatar(name: friend.name, size: 36)
                                    .overlay(Circle().strokeBorder(GymPalette.background, lineWidth: 2.5))
                            }
                        }
                        Text("\(friendsToday.map(\.name).formatted(.list(type: .and))) also went today.")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }

                Label("Your photo goes to \(outcome.count) chats", systemImage: "bubble.left.and.bubble.right")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)

                PrimaryAction(title: "Done", symbol: nil, action: done)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.1)) { appeared = true }
            }
        }
    }

    private var headline: String {
        if let done = outcome.first(where: \.completesWeek) {
            return "Week done in \(done.name)."
        }
        return "Checked in."
    }
}

/// The system camera, rear-facing. Only offered when the device has a camera.
private struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraDevice = .rear
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let photo = info[.originalImage] as? UIImage {
                parent.onCapture(photo)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
