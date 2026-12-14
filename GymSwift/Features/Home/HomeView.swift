import SwiftUI
import PhotosUI
import AVFoundation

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

/// Check-in, camera only: the gym with the rear camera, then a quick selfie with the front one,
/// taken on the spot like a ticket and its witness. Library photos never count as a check-in.
/// Saving and sharing need the backend, so the final step says so and offers a clear preview.
struct CheckInSheet: View {
    private enum Phase { case camera, review, result }

    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera = DualCamera()
    @FocusState private var captionFocused: Bool
    @State private var phase = Phase.camera
    @State private var back: UIImage?
    @State private var selfie: UIImage?
    @State private var takenAt = Date.now
    @State private var caption = ""
    @State private var flash = false
    @State private var showingNotice = false

    private let challenges = DemoChallenge.all

    var body: some View {
        ZStack {
            switch phase {
            case .camera:
                cameraScreen
            case .review:
                GymBackground()
                review
            case .result:
                GymBackground()
                CheckInResult(outcome: GymRules.checkInOutcome(challenges)) { dismiss() }
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.3), value: phase)
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .alert("Check-in isn't available yet", isPresented: $showingNotice) {
            Button("See what happens next") { phase = .result }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your photos weren't saved or shared, and no visit was counted.")
        }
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
                .overlay(alignment: .top) { cameraHint }

            Spacer(minLength: 0)
            shutter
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
            cameraMessage("Simulator camera", detail: "Tap the shutter to use two sample photos.", action: nil)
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

    private var hintText: String? {
        switch camera.state {
        case .capturingFront: return "Now you. Smile."
        case .ready: return camera.hasFront ? "The gym first, then a quick selfie" : nil
        default: return nil
        }
    }

    @ViewBuilder
    private var cameraHint: some View {
        if let text = hintText {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.black.opacity(0.5), in: Capsule())
                .padding(14)
                .transition(.opacity)
        }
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
        .accessibilityHint("Takes the gym photo, then a selfie")
        .sensoryFeedback(.impact, trigger: flash) { _, on in on }
    }

    private func shoot() {
        #if targetEnvironment(simulator)
        if camera.state == .unavailable {
            finishCapture(back: SimulatorPhoto.make("Gym", color: .darkGray),
                          selfie: DualCamera.takesSelfie ? SimulatorPhoto.make("Selfie", color: .gray) : nil)
            return
        }
        #endif
        blink()
        camera.captureBoth(onBack: { blink() }) { back, selfie in
            guard let back else { return }
            finishCapture(back: back, selfie: selfie)
        }
    }

    private func blink() {
        flash = true
        withAnimation(.easeOut(duration: 0.25).delay(0.05)) { flash = false }
    }

    private func finishCapture(back: UIImage, selfie: UIImage?) {
        self.back = back
        self.selfie = selfie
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
                if let back {
                    DualPhoto(back: back, selfie: selfie, takenAt: takenAt)
                }
                GlassAction(title: "Retake", symbol: "camera.rotate") {
                    back = nil
                    selfie = nil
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
                PrimaryAction(title: "Check in", symbol: "checkmark") {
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
}

/// The check-in as friends will see it: the gym big, the selfie small in the corner (tap to swap),
/// and the time stamp. Once check-ins are live the stamp comes from the server, not the phone.
private struct DualPhoto: View {
    let back: UIImage
    let selfie: UIImage?
    let takenAt: Date
    @State private var swapped = false

    var body: some View {
        let main = swapped ? (selfie ?? back) : back
        let inset = swapped ? back : selfie
        Image(uiImage: main)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .frame(height: 440)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .contentShape(RoundedRectangle(cornerRadius: 20))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Check-in photo, \(takenAt.formatted(date: .abbreviated, time: .shortened))")
            .overlay(alignment: .topLeading) {
                if let inset {
                    Button {
                        withAnimation(.snappy) { swapped.toggle() }
                    } label: {
                        Image(uiImage: inset)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 104, height: 138)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white, lineWidth: 2.5))
                            .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                    .padding(12)
                    .accessibilityLabel("Swap photos")
                }
            }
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
                .accessibilityHidden(true)
            }
    }
}

/// What a check-in will feel like once it is live: each challenge's week moving on, who else
/// went today and where the photo goes. Marked as a preview because nothing was counted.
private struct CheckInResult: View {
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

                Label("Your photos go to \(outcome.count) chats", systemImage: "bubble.left.and.bubble.right")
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

/// The rear and front cameras, one after the other, like a ticket and its witness.
/// Session work runs on its own queue; published state only changes on the main thread.
final class DualCamera: NSObject, ObservableObject, @unchecked Sendable {
    enum State: Equatable { case starting, ready, capturingBack, capturingFront, unavailable, denied }

    /// Set to false to check in with the gym photo alone, without the selfie after it.
    static let takesSelfie = true

    @Published private(set) var state = State.starting
    let session = AVCaptureSession()
    let hasFront = DualCamera.takesSelfie
        && AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil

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

    /// Takes the gym photo with the rear camera, flips to the front one and takes the selfie.
    /// `done` runs on the main thread; the selfie is nil if the device has no front camera.
    func captureBoth(onBack: @escaping () -> Void, done: @escaping (UIImage?, UIImage?) -> Void) {
        publish(.capturingBack)
        capture(mirrored: false) { back in
            let finish = { (selfie: UIImage?) in
                _ = self.use(.back)
                self.publish(.ready)
                DispatchQueue.main.async { done(back, selfie) }
            }
            guard back != nil, self.hasFront, self.use(.front) else { finish(nil); return }
            self.publish(.capturingFront)
            DispatchQueue.main.async(execute: onBack)
            // A moment for the front camera to settle exposure before the selfie.
            self.queue.asyncAfter(deadline: .now() + 0.8) {
                self.capture(mirrored: true, finish)
            }
        }
    }

    // Everything below runs on `queue`.

    private func run() {
        if input == nil {
            session.beginConfiguration()
            session.sessionPreset = .photo
            if session.canAddOutput(output) { session.addOutput(output) }
            session.commitConfiguration()
            guard use(.back) else { publish(.unavailable); return }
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

    private func capture(mirrored: Bool, _ completion: @escaping (UIImage?) -> Void) {
        queue.async {
            guard self.session.isRunning, let connection = self.output.connection(with: .video) else {
                completion(nil)
                return
            }
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = mirrored
            }
            self.pending = completion
            self.output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    private func publish(_ state: State) {
        DispatchQueue.main.async { self.state = state }
    }
}

extension DualCamera: AVCapturePhotoCaptureDelegate {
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
