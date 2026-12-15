import SwiftUI
import PhotosUI
import AVFoundation

/// "Today": what the signed-in person needs right now. Visits belong to the person, so the week
/// is shown once and counts in every challenge they are in.
struct HomeView: View {
    let name: String
    let checkIn: () -> Void
    let openChat: () -> Void
    let openRound: () -> Void
    @EnvironmentObject private var account: Account
    private var challenges: [DemoChallenge] { DemoChallenge.all }

    private var urgent: DemoChallenge? { GymRules.mostUrgent(challenges) }
    private var visitsThisWeek: Int { DemoDay.week.filter { $0.mark == .visited }.count }
    private var friends: [DemoMember] { GymRules.friends(in: challenges) }
    @State private var invitingTo: DemoChallenge?
    @State private var adding: AddChallenge?
    @State private var problem: String?

    /// Another challenge, from inside the app: a new one, or one a friend made.
    private enum AddChallenge: String, Identifiable {
        case create, join
        var id: String { rawValue }
    }

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    HStack {
                        BrandWordmark(height: 26)
                        Spacer()
                        if account.isLive { addMenu }
                    }

                    if challenges.isEmpty, let first = DemoChallenge.upcoming.first {
                        freshStart(first)
                    } else if challenges.isEmpty, let last = DemoChallenge.finished.first, let result = last.result {
                        roundOver(last, result)
                    } else {
                        headline
                        week
                        lastCheckIn
                        today
                        // With a single challenge, everything above is already about it.
                        if challenges.count + DemoChallenge.upcoming.count > 1 { challengeList }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .refreshable { await account.refresh() }
        }
        .checkInInset(checkIn)
        .sheet(item: $invitingTo) { challenge in
            InviteSheet(challenge: challenge, me: name)
        }
        .sheet(item: $adding) { path in
            switch path {
            case .join:
                JoinChallengeView(account: account) { adding = nil }
            case .create:
                ChallengeSetupPreview { draft in
                    Task {
                        do {
                            try await account.create(draft)
                            adding = nil
                            // Once this sheet is gone, so the invite can open.
                            try? await Task.sleep(for: .milliseconds(600))
                            invitingTo = account.created
                        } catch {
                            problem = BackendMessage.text(for: error)
                        }
                    }
                }
                .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(problem ?? "")
                }
            }
        }
    }

    private var addMenu: some View {
        Menu {
            Button("New challenge", systemImage: "plus") { adding = .create }
            Button("Join with a code", systemImage: "envelope.open") { adding = .join }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(GymPalette.ink)
                .frame(width: 44, height: 44)
                .gymGlass(in: Circle())
        }
        .accessibilityLabel("Add a challenge")
    }

    /// Nothing has started yet: a countdown, and getting the crew in before day one.
    @ViewBuilder
    private func freshStart(_ challenge: DemoChallenge) -> some View {
        ChallengePhotoPicker(challenge: challenge, size: 72)
            .frame(maxWidth: .infinity)
        VStack(spacing: 4) {
            Text(challenge.name)
                .font(BrandType.title(20))
                .foregroundStyle(GymPalette.ink)
            if challenge.waitingForFriend {
                Text("Waiting for a friend")
                    .font(BrandType.display(38))
                    .tracking(-1)
                    .foregroundStyle(GymPalette.accent)
                    .padding(.vertical, 12)
            } else {
                Text(verbatim: "\(challenge.startsIn)")
                    .font(BrandType.display(150))
                    .tracking(-6)
                    .foregroundStyle(GymPalette.accent)
                    .contentTransition(.numericText())
                Text(challenge.startsIn == 1 ? "day to go" : "days to go")
                    .font(BrandType.title(22))
                    .foregroundStyle(GymPalette.ink)
            }
            Text("\(challenge.weeklyTarget) per week · \(challenge.stake)")
                .font(.subheadline)
                .foregroundStyle(GymPalette.muted)
                .padding(.top, 6)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)

        CrewLobby(me: name, others: challenge.members.filter { !$0.isMe }, openSeats: challenge.openSeats)
        if challenge.canStartNow {
            StartNowButton(challenge: challenge)
            GlassAction(title: "Invite friends", symbol: "person.badge.plus") { invitingTo = challenge }
        } else {
            PrimaryAction(title: "Invite friends", symbol: "person.badge.plus") { invitingTo = challenge }
        }

        // The countdown already covers the only one.
        if DemoChallenge.upcoming.count > 1 { challengeList }
    }

    private func roundOver(_ challenge: DemoChallenge, _ result: DemoResult) -> some View {
        VStack(spacing: 14) {
            Text("\(challenge.name) is over")
                .font(BrandType.title(20))
                .foregroundStyle(GymPalette.muted)
            Text(result.headline)
                .font(BrandType.display(44))
                .tracking(-1.2)
                .multilineTextAlignment(.center)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryAction(title: "See the result", symbol: "trophy", action: openRound)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let urgent, let me = urgent.me {
                    let missing = GymRules.remaining(weekCount: me.weekCount, target: urgent.weeklyTarget)
                    Text("\(missing) more for \(urgent.name).")
                } else {
                    Text(challenges.count == 1 ? "Week done." : "Week done in every challenge.")
                }
            }
            .font(BrandType.display(36))
            .tracking(-1)
            .foregroundStyle(GymPalette.ink)
            .fixedSize(horizontal: false, vertical: true)
            Text(DemoDay.daysLeft == 1 ? "Last day of the week" : "\(DemoDay.daysLeft) days left")
                .font(.subheadline)
                .foregroundStyle(GymPalette.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private var week: some View {
        HStack(spacing: 0) {
            ForEach(DemoDay.week) { day in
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
        .accessibilityLabel(visitsThisWeek == 1 ? "1 visit this week" : "\(visitsThisWeek) visits this week")
    }

    @ViewBuilder
    private func dayDot(_ mark: DemoDay.Mark) -> some View {
        switch mark {
        case .visited:
            Circle().fill(GymPalette.good).frame(width: 34, height: 34)
                .overlay {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(.white)
                }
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
                        ChallengePhoto(challenge: challenge, size: 40)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(challenge.name)
                                .font(BrandType.title(17))
                                .foregroundStyle(GymPalette.ink)
                            Text(challenge.stake)
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer(minLength: 8)
                        Text(met ? "\(done)/\(challenge.weeklyTarget) ✓" : "\(done)/\(challenge.weeklyTarget)")
                            .font(BrandType.title(17))
                            .foregroundStyle(met ? GymPalette.muted : GymPalette.ink)
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) {
                        if index > 0 { Rectangle().fill(GymPalette.line).frame(height: 1) }
                    }
                    .accessibilityElement(children: .combine)
                }
                ForEach(DemoChallenge.upcoming) { challenge in
                    HStack(spacing: 12) {
                        ChallengePhoto(challenge: challenge, size: 40)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(challenge.name)
                                .font(BrandType.title(17))
                                .foregroundStyle(GymPalette.ink)
                            Text(challenge.stake)
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer(minLength: 8)
                        Text(challenge.startLabel)
                            .font(.caption)
                            .foregroundStyle(GymPalette.muted)
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) { Rectangle().fill(GymPalette.line).frame(height: 1) }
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
                            PersonAvatar(name: friend.name, size: 46, photoPath: friend.avatarPath)
                                .opacity(friend.wentToday ? 1 : 0.4)
                                .padding(3)
                                .overlay {
                                    if friend.wentToday { Circle().strokeBorder(GymPalette.good, lineWidth: 2) }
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

    /// The newest photo of any crew. Example posts have no date, and the first one is the newest.
    private var latestPost: DemoPost? {
        let posts = challenges.compactMap(\.posts.first)
        return posts.max { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }.flatMap { $0.date == nil ? posts.first : $0 }
    }

    @ViewBuilder
    private var lastCheckIn: some View {
        if let post = latestPost {
            Button(action: openChat) {
                LinearGradient(colors: [Color(white: 0.36), Color(white: 0.12)], startPoint: .top, endPoint: .bottom)
                    // Square, so who it is shows above the check-in button without scrolling.
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if let photo = post.photo {
                            RemotePhoto(ref: photo) { ProgressView().tint(.white) }
                        } else {
                            Image(systemName: "dumbbell.fill")
                                .font(.system(size: 54))
                                .foregroundStyle(.white.opacity(0.18))
                        }
                    }
                    .overlay(alignment: .bottom) {
                        HStack(spacing: 10) {
                            PersonAvatar(name: post.person, size: 40, photoPath: post.avatarPath)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(post.person) · \(post.visit)")
                                    .font(.headline)
                                Text(post.caption.isEmpty ? post.time : "\(post.time) · \(post.caption)")
                                    .font(.caption)
                                    .opacity(0.85)
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.white)
                            Spacer(minLength: 0)
                        }
                        .padding(16)
                        .padding(.top, 40)
                        .background(LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .contentShape(RoundedRectangle(cornerRadius: 24))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(post.person) checked in, \(post.visit). Open the chat")
        }
    }
}

/// Check-in, camera only: one photo taken on the spot, with the rear camera or a selfie, flipped
/// like the iPhone camera. Library photos never count as a check-in.
/// With example data nothing is saved, so the final step says so and offers a clear preview.
struct CheckInSheet: View {
    private enum Phase { case camera, review, result }

    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera = CheckInCamera()
    @FocusState private var captionFocused: Bool
    @State private var phase = Phase.camera
    @State private var photo: UIImage?
    @State private var takenAt = Date.now
    @State private var caption = ""
    @State private var flash = false
    @State private var showingNotice = false
    @EnvironmentObject private var account: Account
    /// Belongs to the photo: sending the same one again can't count twice.
    @State private var checkInID = UUID()
    @State private var outcome: [CheckInOutcome] = []
    @State private var sending = false
    @State private var problem: String?

    private var challenges: [DemoChallenge] { DemoChallenge.all }
    /// Where a visit still counts today. Example data always has room for one more.
    private var open: [DemoChallenge] {
        account.isLive ? challenges.filter { $0.me?.wentToday == false } : challenges
    }

    var body: some View {
        ZStack {
            if challenges.isEmpty {
                GymBackground()
                notStartedYet
            } else if phase == .camera, open.isEmpty {
                GymBackground()
                doneForToday
            } else {
            switch phase {
            case .camera:
                cameraScreen
            case .review:
                GymBackground()
                review
            case .result:
                GymBackground()
                CheckInResult(outcome: account.isLive ? outcome : GymRules.checkInOutcome(challenges),
                              isPreview: !account.isLive) { dismiss() }
                    .transition(.opacity)
            }
            }
        }
        .animation(.smooth(duration: 0.3), value: phase)
        .onAppear { if !open.isEmpty { camera.start() } }
        .onDisappear { camera.stop() }
        .alert("Check-in isn't available yet", isPresented: $showingNotice) {
            Button("See what happens next") { phase = .result }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your photo wasn't saved or shared, and no visit was counted.")
        }
        .alert("Your check-in wasn't counted", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func send() {
        guard account.isLive else {
            showingNotice = true
            return
        }
        guard let photo else { return }
        let expected = GymRules.checkInOutcome(open)
        sending = true
        Task {
            do {
                try await account.checkIn(id: checkInID, photo: photo, caption: caption)
                outcome = expected
                phase = .result
            } catch {
                problem = BackendMessage.text(for: error)
            }
            sending = false
        }
    }

    private var doneForToday: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(GymPalette.good)
            Text("You're done for today.")
                .font(BrandType.display(32))
                .tracking(-0.8)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("One visit a day counts.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            PrimaryAction(title: "Got it", symbol: nil) { dismiss() }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
    }

    /// No challenge is running, so a check-in wouldn't count. The button is hidden then; this
    /// covers a round that ends with the camera open.
    private var notStartedYet: some View {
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
            Spacer()
            Image(systemName: "flag")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(GymPalette.accent)
            Text("Nothing to check in to yet.")
                .font(BrandType.display(32))
                .tracking(-0.8)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let next = DemoChallenge.upcoming.first {
                Text("\(next.name) \(next.startLabel.lowercased()).")
                    .font(.body)
                    .foregroundStyle(GymPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            PrimaryAction(title: "Got it", symbol: nil) { dismiss() }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
    }

    // MARK: Camera

    private var cameraScreen: some View {
        VStack(spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Check in")
                        .font(BrandType.display(30))
                    Text("Counts in \(challenges.map(\.name).joined(separator: " · ")).")
                        .font(.footnote)
                        .opacity(0.7)
                }
                Spacer()
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.14), in: Circle())
                    .accessibilityLabel("Close")
            }
            .foregroundStyle(.white)

            viewfinder
                .aspectRatio(3 / 4, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .overlay { if flash { RoundedRectangle(cornerRadius: 24).fill(.white) } }

            Spacer(minLength: 0)
            HStack {
                Color.clear.frame(width: 52, height: 52)
                Spacer()
                shutter
                Spacer()
                flipButton
            }
            .padding(.horizontal, 12)
        }
        .padding(.horizontal, 18)
        .padding(.top, 20)
        .padding(.bottom, 30)
        .background(Color.black.ignoresSafeArea())
    }

    @ViewBuilder
    private var viewfinder: some View {
        switch camera.state {
        case .denied:
            cameraMessage(
                "allin needs your camera to check in.",
                detail: "Check-ins are taken on the spot, so photos from your library don't count.",
                action: ("Open Settings", {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                })
            )
        case .unavailable:
            #if targetEnvironment(simulator)
            cameraMessage("Simulator camera", detail: "Tap the shutter to use a sample photo.", action: nil)
            #else
            cameraMessage("No camera on this device.", detail: "Check in from an iPhone with a camera.", action: nil)
            #endif
        default:
            CameraPreview(session: camera.session)
        }
    }

    private func cameraMessage(_ title: String, detail: String, action: (String, () -> Void)?) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "camera.fill").font(.system(size: 30))
            Text(title).font(.headline).multilineTextAlignment(.center)
            Text(detail).font(.footnote).opacity(0.7).multilineTextAlignment(.center)
            if let action {
                Button(action.0, action: action.1)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(.white.opacity(0.16), in: Capsule())
                    .padding(.top, 6)
            }
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.12))
    }

    private var canShoot: Bool {
        #if targetEnvironment(simulator)
        if camera.state == .unavailable { return true }
        #endif
        return camera.state == .ready
    }

    private var shutter: some View {
        Button(action: shoot) {
            ZStack {
                Circle().strokeBorder(.white, lineWidth: 5).frame(width: 82, height: 82)
                Circle().fill(.white).frame(width: 66, height: 66)
            }
            .opacity(canShoot ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!canShoot)
        .accessibilityLabel("Take photo")
        .sensoryFeedback(.impact, trigger: flash) { _, on in on }
    }

    @ViewBuilder
    private var flipButton: some View {
        if camera.canFlip {
            Button {
                camera.flip()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(camera.state != .ready)
            .accessibilityLabel(camera.usingFront ? "Switch to the rear camera" : "Switch to selfie camera")
            .sensoryFeedback(.selection, trigger: camera.usingFront)
        } else {
            Color.clear.frame(width: 52, height: 52)
        }
    }

    private func shoot() {
        #if targetEnvironment(simulator)
        if camera.state == .unavailable {
            finishCapture(SimulatorPhoto.make("Gym", color: .darkGray))
            return
        }
        #endif
        blink()
        camera.capture { image in
            if let image { finishCapture(image) }
        }
    }

    private func blink() {
        flash = true
        withAnimation(.easeOut(duration: 0.25).delay(0.05)) { flash = false }
    }

    private func finishCapture(_ image: UIImage) {
        photo = image
        checkInID = UUID()
        takenAt = .now
        camera.stop()
        phase = .review
    }

    // MARK: Review

    private var review: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Check in")
                        .font(BrandType.display(36))
                        .foregroundStyle(GymPalette.ink)
                    Spacer()
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(GymPalette.ink)
                        .frame(width: 44, height: 44)
                        .gymGlass(in: Circle())
                        .accessibilityLabel("Close")
                }
                if let photo {
                    CheckInPhoto(image: photo, takenAt: takenAt)
                }
                GlassAction(title: "Retake", symbol: "camera.rotate") {
                    photo = nil
                    phase = .camera
                    camera.start()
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
                Text("One check-in counts in all your challenges: \(challenges.map(\.name).joined(separator: " · ")).")
                    .font(.footnote)
                    .foregroundStyle(GymPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                PrimaryAction(title: sending ? "Sending…" : "Check in", symbol: "checkmark", enabled: !sending) {
                    captionFocused = false
                    send()
                }
                .accessibilityIdentifier("confirm-check-in")
            }
            .disabled(sending)
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

/// The check-in as friends will see it, with its time stamp.
/// The stamp friends see in the chat comes from the server, not the phone.
private struct CheckInPhoto: View {
    let image: UIImage
    let takenAt: Date

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .frame(height: 440)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .bottomLeading) {
                PhotoStamp(text: takenAt.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                    .padding(12)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Check-in photo, \(takenAt.formatted(date: .abbreviated, time: .shortened))")
    }
}

/// After a check-in: each challenge's week moving on, who else went today and where the photo
/// goes. With example data it is marked as a preview, because nothing was counted.
private struct CheckInResult: View {
    let outcome: [CheckInOutcome]
    let isPreview: Bool
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private var friendsToday: [DemoMember] { GymRules.friends(in: DemoChallenge.all).filter(\.wentToday) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if isPreview {
                    Text("PREVIEW · NOTHING WAS COUNTED")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(GymPalette.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }

                ZStack {
                    Circle()
                        .fill(GymPalette.good)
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
                                        .foregroundStyle(item.completesWeek ? GymPalette.good : GymPalette.muted)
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
                                PersonAvatar(name: friend.name, size: 36, photoPath: friend.avatarPath)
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

                Label(outcome.count == 1 ? "Your photo goes to 1 chat" : "Your photo goes to \(outcome.count) chats", systemImage: "bubble.left.and.bubble.right")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)

                PrimaryAction(title: "Done", symbol: nil, action: done)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
        .overlay {
            if appeared, outcome.contains(where: \.completesWeek) { Confetti() }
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

/// The check-in camera: one photo, rear or front, flipped like the iPhone camera.
/// Session work runs on its own queue; published state only changes on the main thread.
final class CheckInCamera: NSObject, ObservableObject, @unchecked Sendable {
    enum State: Equatable { case starting, ready, capturing, unavailable, denied }

    @Published private(set) var state = State.starting
    @Published private(set) var usingFront = false
    let session = AVCaptureSession()
    let canFlip = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil
        && AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil

    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "allin.camera")
    private var input: AVCaptureDeviceInput?
    private var pending: ((UIImage?) -> Void)?

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            queue.async { self.run() }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted { self.queue.async { self.run() } } else { self.publish(.denied) }
            }
        default:
            publish(.denied)
        }
    }

    func stop() {
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    /// Switches between the rear and the front camera.
    func flip() {
        queue.async {
            let next: AVCaptureDevice.Position = self.input?.device.position == .front ? .back : .front
            if self.use(next) {
                DispatchQueue.main.async { self.usingFront = next == .front }
            }
        }
    }

    /// Takes one photo with the current camera. `done` runs on the main thread.
    func capture(_ done: @escaping (UIImage?) -> Void) {
        publish(.capturing)
        queue.async {
            guard self.session.isRunning, let connection = self.output.connection(with: .video) else {
                self.publish(.ready)
                DispatchQueue.main.async { done(nil) }
                return
            }
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = self.input?.device.position == .front
            }
            self.pending = { image in
                self.publish(.ready)
                DispatchQueue.main.async { done(image) }
            }
            self.output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    // Everything below runs on `queue`.

    private func run() {
        if input == nil {
            session.beginConfiguration()
            session.sessionPreset = .photo
            if session.canAddOutput(output) { session.addOutput(output) }
            session.commitConfiguration()
            guard use(.back) || use(.front) else { publish(.unavailable); return }
            let front = input?.device.position == .front
            DispatchQueue.main.async { self.usingFront = front }
        }
        if !session.isRunning { session.startRunning() }
        publish(.ready)
    }

    private func use(_ position: AVCaptureDevice.Position) -> Bool {
        if input?.device.position == position { return true }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let newInput = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if let input { session.removeInput(input) }
        if session.canAddInput(newInput) {
            session.addInput(newInput)
            input = newInput
            return true
        }
        if let input { session.addInput(input) }
        return false
    }

    private func publish(_ state: State) {
        DispatchQueue.main.async { self.state = state }
    }
}

extension CheckInCamera: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let image = error == nil ? photo.fileDataRepresentation().flatMap { UIImage(data: $0) } : nil
        queue.async {
            let completion = self.pending
            self.pending = nil
            completion?(image)
        }
    }
}

/// Live camera preview, filling its frame.
private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        override func layoutSubviews() {
            super.layoutSubviews()
            if let connection = previewLayer.connection, connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        view.setNeedsLayout()
    }
}

#if targetEnvironment(simulator)
/// The simulator has no camera: plain placeholders so the flow can be tried and tested there.
private enum SimulatorPhoto {
    static func make(_ label: String, color: UIColor) -> UIImage {
        let size = CGSize(width: 900, height: 1200)
        return UIGraphicsImageRenderer(size: size).image { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            (label as NSString).draw(at: CGPoint(x: 60, y: 540), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 80),
                .foregroundColor: UIColor.white
            ])
        }
    }
}
#endif
