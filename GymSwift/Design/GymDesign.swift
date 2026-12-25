import AVFoundation
import SwiftUI
import UIKit
import PhotosUI

/// allin palette: clean white (or near-black) with colour where it means something. Red-orange
/// is the brand and last place; green is something done; gold is the winner. Each friend has
/// their own colour.
struct GymPalette {
    static let background = Color(light: 0xFFFFFF, dark: 0x09090B)
    static let surface = Color(light: 0xFFFFFF, dark: 0x09090B)
    static let raised = Color(light: 0xF4F4F5, dark: 0x27272A)
    /// Cards that slide up, like a friend's stats: grey, so they stand apart from the page.
    static let sheet = Color(light: 0xF4F4F5, dark: 0x18181B)
    static let ink = Color(light: 0x09090B, dark: 0xFAFAFA)
    static let muted = Color(light: 0x71717A, dark: 0xA1A1AA)
    static let line = Color(light: 0xE4E4E7, dark: 0x27272A)
    static let soft = Color(light: 0xD4D4D8, dark: 0x3F3F46)
    static let accent = Color(light: 0xE5431F, dark: 0xFF5A36)
    /// A visit or a week that's done.
    static let good = Color(light: 0x14874C, dark: 0x3DD68C)
    /// The winner: crown, first place.
    static let gold = Color(light: 0xD99100, dark: 0xF2B53A)

    /// Friend colours, the same for a person everywhere. All of them carry a white initial.
    static let tints: [Color] = [
        Color(light: 0x3E6FE0, dark: 0x4C7CF0),
        Color(light: 0x8A4DE8, dark: 0x9358F0),
        Color(light: 0x0F8F8F, dark: 0x139A9A),
        Color(light: 0xD9488F, dark: 0xE0559A),
        Color(light: 0xB8661A, dark: 0xC4712A),
        Color(light: 0x4F5BD5, dark: 0x5C68E0)
    ]

    static func tint(for id: String) -> Color {
        let sum = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return tints[sum % tints.count]
    }

    /// A person's colour: ink for you, their own colour for a friend.
    static func color(for name: String, isMe: Bool) -> Color {
        isMe ? ink : tint(for: name)
    }
}

/// Light, dark, or whatever the iPhone uses. Chosen in You and kept on this iPhone.
enum Appearance: String, CaseIterable, Identifiable {
    case system = "System", light = "Light", dark = "Dark"
    static let key = "appearance"

    var id: Self { self }
    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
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
        // Tall, tight and black for headlines: SF Pro's compressed cut.
        .system(size: size, weight: .black).width(.compressed)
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
    /// Liquid Glass on iOS 26, material before that. A tint makes it a filled glass button.
    @ViewBuilder
    func gymGlass<S: Shape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(tint.map { Glass.regular.tint($0) } ?? .regular, in: shape)
        } else if let tint {
            background(tint, in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(GymPalette.line, lineWidth: 1))
        }
    }

    /// Cards and fields.
    func shadSurface(_ radius: CGFloat = 20) -> some View {
        gymGlass(in: RoundedRectangle(cornerRadius: radius))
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
            .shadSurface()
    }
}

/// Small section header used across screens ("Your week", "Went today"…).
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
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(GymPalette.background)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
            .gymGlass(in: Capsule(), tint: enabled ? GymPalette.ink : GymPalette.soft)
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
        }
        .accessibilityLabel(title)
    }
}

struct PersonAvatar: View {
    let name: String
    var size: CGFloat = 42
    var isMe = false
    /// Where their photo is, when they have one.
    var photoPath: String?

    var body: some View {
        Group {
            if let photoPath {
                RemotePhoto(ref: .init(bucket: .avatars, path: photoPath)) { initial }
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                initial
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }

    private var initial: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.38, weight: .bold))
            .foregroundStyle(isMe ? GymPalette.background : .white)
            .frame(width: size, height: size)
            .background(isMe ? GymPalette.ink : GymPalette.tint(for: name), in: Circle())
    }
}

/// The signed-in person's profile photo on this iPhone (Application Support), resized.
/// `Account` keeps it in step with the server.
enum ProfilePhoto {
    static let versionKey = "gym_swift_profile_photo_version"
    static let needsUploadKey = "gym_swift_profile_photo_needs_upload"
    private static var cache: (version: Int, image: UIImage?)?

    private static var url: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("profile-photo.jpg")
    }

    static var version: Int { UserDefaults.standard.integer(forKey: versionKey) }
    static var current: UIImage? { image(version: version) }
    static var needsUpload: Bool {
        get { UserDefaults.standard.bool(forKey: needsUploadKey) }
        set { UserDefaults.standard.set(newValue, forKey: needsUploadKey) }
    }

    static func image(version: Int) -> UIImage? {
        if let cache, cache.version == version { return cache.image }
        let image = UIImage(contentsOfFile: url.path)
        cache = (version, image)
        return image
    }

    static func save(_ image: UIImage) throws {
        let side: CGFloat = 512
        let scale = min(1, side / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let data = resized.jpegData(compressionQuality: 0.85) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        needsUpload = true
        bumpVersion()
    }

    static func remove() {
        try? FileManager.default.removeItem(at: url)
        needsUpload = false
        bumpVersion()
    }

    private static func bumpVersion() {
        let defaults = UserDefaults.standard
        defaults.set(defaults.integer(forKey: versionKey) + 1, forKey: versionKey)
    }
}

/// The signed-in person's avatar: their photo if they chose one, otherwise their initial.
struct MyAvatar: View {
    let name: String
    var size: CGFloat = 42
    @AppStorage(ProfilePhoto.versionKey) private var version = 0

    var body: some View {
        if let image = ProfilePhoto.image(version: version) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .accessibilityLabel(name)
        } else {
            PersonAvatar(name: name, size: size, isMe: true)
        }
    }
}

/// Tap the avatar to take a profile photo or choose one from the library.
struct ProfilePhotoPicker: View {
    let name: String
    var size: CGFloat = 96
    @EnvironmentObject private var account: Account
    @State private var selection: PhotosPickerItem?
    @State private var failed = false
    @State private var showingLibrary = false
    @State private var showingCamera = false
    @State private var cameraDenied = false
    /// Asks for the hardware: the simulator claims the camera source is available without one.
    private static let hasCamera = AVCaptureDevice.default(for: .video) != nil
        && UIImagePickerController.isSourceTypeAvailable(.camera)

    var body: some View {
        VStack(spacing: 10) {
            Menu {
                if Self.hasCamera {
                    Button("Take photo", systemImage: "camera") { openCamera() }
                }
                Button("Choose from library", systemImage: "photo.on.rectangle") { showingLibrary = true }
            } label: {
                MyAvatar(name: name, size: size)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: size * 0.14, weight: .semibold))
                            .foregroundStyle(GymPalette.background)
                            .frame(width: size * 0.32, height: size * 0.32)
                            .background(GymPalette.accent, in: Circle())
                            .overlay(Circle().strokeBorder(GymPalette.background, lineWidth: 3))
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose profile photo")
            if failed {
                Text("Couldn't open this photo. Try another one.")
                    .font(.caption)
                    .foregroundStyle(GymPalette.accent)
            }
        }
        .photosPicker(isPresented: $showingLibrary, selection: $selection, matching: .images)
        .fullScreenCover(isPresented: $showingCamera) {
            SelfieCamera { image in
                showingCamera = false
                guard let image else { return }
                do {
                    try ProfilePhoto.save(image)
                    failed = false
                    Task { await account.syncProfilePhoto() }
                } catch {
                    failed = true
                }
            }
            .ignoresSafeArea()
        }
        .alert("allin can't use your camera", isPresented: $cameraDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Turn on Camera for allin in Settings, or choose a photo from your library.")
        }
        .task(id: selection) {
            failed = false
            guard let selection else { return }
            do {
                guard let data = try await selection.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else {
                    failed = true
                    return
                }
                try ProfilePhoto.save(image)
                Task { await account.syncProfilePhoto() }
            } catch {
                failed = true
            }
        }
    }

    /// Without permission the system camera opens as a black screen, so ask first.
    private func openCamera() {
        Task {
            if await AVCaptureDevice.requestAccess(for: .video) { showingCamera = true } else { cameraDenied = true }
        }
    }
}

/// The system camera, starting on the front lens unless told otherwise. Returns nil when the
/// person cancels.
struct SelfieCamera: UIViewControllerRepresentable {
    var front = true
    let done: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        if front, UIImagePickerController.isCameraDeviceAvailable(.front) { picker.cameraDevice = .front }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void

        init(done: @escaping (UIImage?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}

/// The time stamp on a check-in photo: a red dot, the day and time, and the allin mark.
/// The same stamp appears when checking in and in the chat, so a photo reads as proof.
struct PhotoStamp: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(.white).frame(width: 8, height: 8)
            Text(text)
                .font(.system(size: 13, weight: .bold).monospacedDigit())
            Text("allin")
                .font(.system(size: 13, weight: .heavy))
                .opacity(0.8)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.black.opacity(0.55), in: Capsule())
        .accessibilityHidden(true)
    }
}

/// A short burst of confetti in the friends' colours, for a week done or a round won.
/// Draws nothing with Reduce Motion on. It never takes touches.
struct Confetti: View {
    var pieces = 60
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    private struct Piece {
        let x: Double, drift: Double, speed: Double, spin: Double, delay: Double, size: Double, color: Color
    }

    private var colors: [Color] { GymPalette.tints + [GymPalette.good, GymPalette.gold, GymPalette.accent] }

    private var all: [Piece] {
        var generator = SeededGenerator(seed: 7)
        return (0..<pieces).map { index in
            Piece(x: .random(in: 0...1, using: &generator),
                  drift: .random(in: -60...60, using: &generator),
                  speed: .random(in: 380...620, using: &generator),
                  spin: .random(in: 180...720, using: &generator),
                  delay: .random(in: 0...0.35, using: &generator),
                  size: .random(in: 6...11, using: &generator),
                  color: colors[index % colors.count])
        }
    }

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { timeline in
                let elapsed = timeline.date.timeIntervalSince(start)
                Canvas { context, size in
                    for piece in all {
                        let t = elapsed - piece.delay
                        guard t > 0, t < 2.6 else { continue }
                        let y = -20 + piece.speed * t + 120 * t * t
                        guard y < size.height + 20 else { continue }
                        let x = piece.x * size.width + piece.drift * t
                        var copy = context
                        copy.opacity = min(1, max(0, 2.6 - t))
                        copy.translateBy(x: x, y: y)
                        copy.rotate(by: .degrees(piece.spin * t))
                        let rect = CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)
                        copy.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(piece.color))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { start = Date() }
        }
    }
}

/// The same confetti every time, so the burst doesn't change between redraws.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        var z = state
        z = (z ^ (z >> 33)) &* 0xff51afd7ed558ccd
        return z ^ (z >> 33)
    }
}

/// A challenge's crew photo, or its first letter on the challenge's colour until the creator
/// sets one.
struct ChallengePhoto: View {
    let challenge: DemoChallenge
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let path = challenge.photoPath {
                RemotePhoto(ref: .init(bucket: .challengePhotos, path: path)) { initial }
            } else {
                initial
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(challenge.name) photo")
    }

    private var initial: some View {
        Text(String(challenge.name.prefix(1)).uppercased())
            .font(.system(size: size * 0.42, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(GymPalette.tint(for: challenge.id))
    }
}

/// The crew photo, which its creator can tap to take, choose or remove. Everyone else just sees it.
struct ChallengePhotoPicker: View {
    let challenge: DemoChallenge
    var size: CGFloat = 56
    @EnvironmentObject private var account: Account
    @State private var selection: PhotosPickerItem?
    @State private var showingLibrary = false
    @State private var showingCamera = false
    @State private var cameraDenied = false
    @State private var saving = false
    @State private var problem: String?
    private static let hasCamera = AVCaptureDevice.default(for: .video) != nil
        && UIImagePickerController.isSourceTypeAvailable(.camera)

    private var canEdit: Bool { account.isLive && challenge.createdByMe }

    var body: some View {
        if canEdit {
            Menu {
                if Self.hasCamera {
                    Button("Take photo", systemImage: "camera") { openCamera() }
                }
                Button("Choose from library", systemImage: "photo.on.rectangle") { showingLibrary = true }
                if challenge.photoPath != nil {
                    Button("Remove photo", systemImage: "trash", role: .destructive) { save(nil) }
                }
            } label: {
                ChallengePhoto(challenge: challenge, size: size)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: saving ? "ellipsis" : "camera.fill")
                            .font(.system(size: size * 0.18, weight: .semibold))
                            .foregroundStyle(GymPalette.background)
                            .frame(width: size * 0.36, height: size * 0.36)
                            .background(GymPalette.ink, in: Circle())
                            .overlay(Circle().strokeBorder(GymPalette.background, lineWidth: 2.5))
                            .offset(x: 4, y: 4)
                    }
            }
            .buttonStyle(.plain)
            .disabled(saving)
            .accessibilityLabel("Change \(challenge.name) photo")
            .photosPicker(isPresented: $showingLibrary, selection: $selection, matching: .images)
            .fullScreenCover(isPresented: $showingCamera) {
                SelfieCamera(front: false) { image in
                    showingCamera = false
                    if let image { save(image) }
                }
                .ignoresSafeArea()
            }
            .alert("allin can't use your camera", isPresented: $cameraDenied) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Turn on Camera for allin in Settings, or choose a photo from your library.")
            }
            .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
            .task(id: selection) {
                guard let selection else { return }
                self.selection = nil
                guard let data = try? await selection.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else {
                    problem = "Couldn't open this photo. Try another one."
                    return
                }
                save(image)
            }
        } else {
            ChallengePhoto(challenge: challenge, size: size)
        }
    }

    private func save(_ image: UIImage?) {
        saving = true
        Task {
            do { try await account.setPhoto(image, for: challenge) } catch { problem = BackendMessage.text(for: error) }
            saving = false
        }
    }

    private func openCamera() {
        Task {
            if await AVCaptureDevice.requestAccess(for: .video) { showingCamera = true } else { cameraDenied = true }
        }
    }
}

extension View {
    /// Hides the navigation bar and keeps the swipe from the left edge that goes back, which iOS
    /// switches off along with the bar.
    func hidesBarKeepingSwipeBack() -> some View {
        toolbar(.hidden, for: .navigationBar).background(SwipeBack())
    }
}

private struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        private weak var original: UIGestureRecognizerDelegate?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let gesture = navigationController?.interactivePopGestureRecognizer, gesture.delegate !== self else { return }
            original = gesture.delegate
            gesture.delegate = self
            gesture.isEnabled = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let gesture = navigationController?.interactivePopGestureRecognizer, gesture.delegate === self else { return }
            gesture.delegate = original
        }

        /// On the first page there is nothing to go back to, and starting would freeze the app.
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}
