import AuthenticationServices
import SwiftUI
import UserNotifications

/// "You": the person's standing with their friends: rounds won, stakes paid, rivalries.
struct ProfileView: View {
    let name: String
    let reset: () -> Void
    @EnvironmentObject private var account: Account
    @Environment(\.authorizationController) private var authorization
    @State private var confirmReset = false
    @State private var editingName = false
    @State private var newName = ""
    @State private var problem: String?
    @State private var showingNotifications = false
    @State private var showingDelete = false
    /// No past rounds yet, so no stats, trophies or rivalries to show.
    private let fresh = DemoChallenge.startedFresh
    @AppStorage(Appearance.key) private var appearance = Appearance.system

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BrandWordmark(height: 26)
                    VStack(spacing: 12) {
                        ProfilePhotoPicker(name: name, size: 104)
                        Text(name)
                            .font(BrandType.display(32))
                            .foregroundStyle(GymPalette.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)

                    if fresh {
                        myChallenges
                    } else {
                    GymCard {
                        HStack(alignment: .top, spacing: 10) {
                            stat("1", label: "Rounds won")
                            stat("0", label: "Stakes paid")
                            stat("2", label: "Weeks in a row")
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Trophy case")
                        GymCard {
                            HStack(spacing: 14) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 24))
                                    .foregroundStyle(GymPalette.accent)
                                    .frame(width: 52, height: 52)
                                    .background(GymPalette.raised, in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("September round")
                                        .font(.headline)
                                        .foregroundStyle(GymPalette.ink)
                                    Text("Madrid Grind · 11 of 12 visits")
                                        .font(.subheadline)
                                        .foregroundStyle(GymPalette.muted)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Rivalries")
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

                    }

                    settings
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showingNotifications) { NotificationSettingsView() }
        .sheet(isPresented: $showingDelete) {
            DeleteAccountView(name: name) {
                if account.isLive {
                    var appleCode: String?
                    if account.usesApple {
                        // Apple confirms it's them; cancelling keeps the account.
                        guard let code = try await AppleConfirm.code(using: authorization) else { return }
                        appleCode = code
                    }
                    try await account.deleteAccount(appleCode: appleCode)
                } else {
                    LocalAccount.erase()
                    showingDelete = false
                    reset()
                }
            }
        }
        .alert("What should your crew call you?", isPresented: $editingName) {
            TextField("Your name", text: $newName)
            Button("Save") { saveName() }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Your name wasn't changed", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
        .confirmationDialog("Remove the name and photo saved on this iPhone?", isPresented: $confirmReset) {
            Button("Remove name and photo", role: .destructive, action: reset)
        } message: {
            Text("You'll go back to the start. No account or challenge is deleted.")
        }
    }

    private var myChallenges: some View {
        GymCard {
            VStack(spacing: 0) {
                let challenges = DemoChallenge.all + DemoChallenge.upcoming + DemoChallenge.finished
                ForEach(Array(challenges.enumerated()), id: \.element.id) { index, challenge in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(challenge.name)
                                .font(BrandType.title(17))
                                .foregroundStyle(GymPalette.ink)
                            Text(challenge.stake)
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer(minLength: 8)
                        Text(challenge.result != nil ? "Finished" : challenge.isUpcoming ? challenge.startLabel
                             : "Week \(challenge.currentWeek) of \(challenge.durationWeeks)")
                            .font(.caption)
                            .foregroundStyle(GymPalette.muted)
                    }
                    // The same space around every line; the card already pads its top and bottom.
                    .padding(.top, index == 0 ? 0 : 12)
                    .padding(.bottom, index == challenges.count - 1 ? 0 : 12)
                    .overlay(alignment: .top) { if index > 0 { divider } }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// Everything that isn't about the crew, in one list like the iPhone's own settings.
    private var settings: some View {
        VStack(spacing: 0) {
            settingButton("Notifications", symbol: "bell.fill") {
                showingNotifications = true
            }
            divider
            HStack(spacing: 12) {
                settingLabel("Appearance", symbol: "circle.lefthalf.filled")
                Spacer(minLength: 8)
                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(GymPalette.muted)
            }
            .frame(minHeight: 52)
            divider
            settingButton("Change name", symbol: "pencil") {
                if account.isLive {
                    newName = name
                    editingName = true
                } else {
                    confirmReset = true
                }
            }
            if account.isLive {
                divider
                settingButton("Sign out", symbol: "rectangle.portrait.and.arrow.right", action: reset)
            }
            divider
            settingButton("Delete account", symbol: "trash", destructive: true) { showingDelete = true }
        }
        .padding(.horizontal, 16)
        .shadSurface()
    }

    private var divider: some View {
        Rectangle().fill(GymPalette.line).frame(height: 1)
    }

    private func settingLabel(_ title: String, symbol: String, destructive: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(destructive ? GymPalette.accent : GymPalette.muted)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(destructive ? GymPalette.accent : GymPalette.ink)
        }
        .font(.body.weight(.medium))
    }

    private func settingButton(_ title: String, symbol: String, destructive: Bool = false,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                settingLabel(title, symbol: symbol, destructive: destructive)
                Spacer(minLength: 8)
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func saveName() {
        let name = String(newName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        guard !name.isEmpty else { return }
        Task {
            do { try await account.setName(name) } catch { problem = BackendMessage.text(for: error) }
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

/// Notification preferences, kept on this iPhone. Few and worth it: friends at the gym and
/// reactions are batched, only the danger reminder is urgent, and nothing comes in quiet hours.
enum NotificationPrefs {
    static let quietKey = "notify_quiet_on"
    static let quietFromKey = "notify_quiet_from"
    static let quietToKey = "notify_quiet_to"
    static let reminderKey = "notify_reminder_at"
    static let defaultQuietFrom = 23 * 60
    static let defaultQuietTo = 8 * 60
    static let defaultReminder = 18 * 60 + 30

    /// The choices in the shape the server stores them.
    struct Saved: Encodable, Equatable {
        let p_friends, p_nudges, p_chat, p_danger, p_week, p_round: Bool
        let p_reminder_at, p_quiet_from, p_quiet_to: Int
        let p_timezone: String
    }

    static func saved(defaults: UserDefaults = .standard, timezone: TimeZone = .current) -> Saved {
        func isOn(_ key: String) -> Bool { defaults.object(forKey: key) as? Bool ?? true }
        func minute(_ key: String, _ fallback: Int) -> Int { defaults.object(forKey: key) as? Int ?? fallback }
        let from = minute(quietFromKey, defaultQuietFrom)
        return Saved(
            p_friends: isOn("notify_friends"), p_nudges: isOn("notify_nudges"), p_chat: isOn("notify_chat"),
            p_danger: isOn("notify_danger"), p_week: isOn("notify_week"), p_round: isOn("notify_round"),
            p_reminder_at: minute(reminderKey, defaultReminder), p_quiet_from: from,
            // Same start and end means no quiet hours.
            p_quiet_to: isOn(quietKey) ? minute(quietToKey, defaultQuietTo) : from,
            p_timezone: timezone.identifier)
    }

    struct Kind: Identifiable {
        let id: String
        let title: String
        let example: String
        let when: String
        let symbol: String
    }

    static let kinds: [Kind] = [
        .init(id: "notify_friends", title: "Friends at the gym", example: "Lucas checked in",
              when: "Grouped", symbol: "figure.walk"),
        .init(id: "notify_nudges", title: "Nudges", example: "Lucas nudged you 👀",
              when: "Right away", symbol: "hand.point.right"),
        .init(id: "notify_chat", title: "Reactions and messages", example: "3 new in the chat",
              when: "Grouped", symbol: "bubble.left.and.bubble.right"),
        .init(id: "notify_danger", title: "Danger zone", example: "1 more, 2 days left",
              when: "Once a week, at your reminder time", symbol: "exclamationmark.triangle"),
        .init(id: "notify_week", title: "Week wrap-up", example: "Week 3: you 3/4",
              when: "Sunday night", symbol: "calendar"),
        .init(id: "notify_round", title: "Round results", example: "The round is over. See who won.",
              when: "When the round closes", symbol: "trophy")
    ]
}

struct NotificationSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var account: Account
    @State private var denied = false
    @State private var failed = false
    @State private var saving: Task<Void, Never>?
    @AppStorage(NotificationPrefs.quietKey) private var quietOn = true
    @AppStorage(NotificationPrefs.quietFromKey) private var quietFrom = NotificationPrefs.defaultQuietFrom
    @AppStorage(NotificationPrefs.quietToKey) private var quietTo = NotificationPrefs.defaultQuietTo
    @AppStorage(NotificationPrefs.reminderKey) private var reminder = NotificationPrefs.defaultReminder

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        Spacer()
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                            .accessibilityLabel("Close")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notifications")
                            .font(BrandType.display(36))
                            .tracking(-1)
                            .foregroundStyle(GymPalette.ink)
                        Text("Grouped, so they don't pile up.")
                            .font(.body)
                            .foregroundStyle(GymPalette.muted)
                    }

                    if denied {
                        PrimaryAction(title: "Turn on in Settings", symbol: "bell.badge") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    }

                    GymCard {
                        VStack(spacing: 0) {
                            ForEach(Array(NotificationPrefs.kinds.enumerated()), id: \.element.id) { index, kind in
                                KindToggle(kind: kind)
                                    .padding(.vertical, 12)
                                    .overlay(alignment: .top) {
                                        if index > 0 { Rectangle().fill(GymPalette.line).frame(height: 1) }
                                    }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Danger zone reminder")
                        GymCard {
                            DatePicker("Remind me at", selection: minutes($reminder), displayedComponents: .hourAndMinute)
                                .font(.headline)
                                .foregroundStyle(GymPalette.ink)
                                .tint(GymPalette.accent)
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        GymCard {
                            VStack(spacing: 12) {
                                Toggle("Quiet hours", isOn: $quietOn)
                                    .font(.headline)
                                    .foregroundStyle(GymPalette.ink)
                                if quietOn {
                                    Rectangle().fill(GymPalette.line).frame(height: 1)
                                    DatePicker("From", selection: minutes($quietFrom), displayedComponents: .hourAndMinute)
                                    DatePicker("To", selection: minutes($quietTo), displayedComponents: .hourAndMinute)
                                }
                            }
                            .foregroundStyle(GymPalette.ink)
                            .tint(GymPalette.accent)
                        }
                    }

                    if !account.isLive {
                        Label("Not sent with example data.", systemImage: "info.circle")
                            .font(.footnote)
                            .foregroundStyle(GymPalette.muted)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
        .task(id: scenePhase) { await checkPermission() }
        .onChange(of: NotificationPrefs.saved()) { save() }
        // The switches keep their own state, so this view doesn't see them change.
        .onDisappear { if account.isLive { Task { try? await account.saveNotificationSettings() } } }
        .alert("Your choices weren't saved", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check your connection and try again.")
        }
    }

    private func save() {
        guard account.isLive else { return }
        saving?.cancel()
        saving = Task {
            // Wait for the time wheel to stop.
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            do { try await account.saveNotificationSettings() } catch { failed = !Task.isCancelled }
        }
    }

    private func checkPermission() async {
        guard account.isLive else { return }
        denied = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// A time picker binding over minutes after midnight, stored as an Int.
    private func minutes(_ value: Binding<Int>) -> Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: value.wrappedValue / 60, minute: value.wrappedValue % 60,
                                      second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                value.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }
}

private struct KindToggle: View {
    let kind: NotificationPrefs.Kind
    @AppStorage private var isOn: Bool

    init(kind: NotificationPrefs.Kind) {
        self.kind = kind
        _isOn = AppStorage(wrappedValue: true, kind.id)
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: kind.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(isOn ? GymPalette.accent : GymPalette.muted)
                    .frame(width: 24)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(kind.title)
                        .font(BrandType.title(16))
                        .foregroundStyle(GymPalette.ink)
                    Text("“\(kind.example)”")
                        .font(.footnote)
                        .foregroundStyle(GymPalette.ink.opacity(0.8))
                }
            }
        }
        .tint(GymPalette.accent)
        .accessibilityHint(kind.when)
    }
}

/// What allin keeps about the person on this iPhone. `Account` deletes what is on the server.
enum LocalAccount {
    static let nameKey = "gym_swift_demo_name"

    static var storedKeys: [String] {
        [nameKey, NotificationPrefs.quietKey, NotificationPrefs.quietFromKey, NotificationPrefs.quietToKey,
         NotificationPrefs.reminderKey] + NotificationPrefs.kinds.map(\.id)
    }

    static func erase(defaults: UserDefaults = .standard) {
        storedKeys.forEach { defaults.removeObject(forKey: $0) }
        LocalChallenge.remove(from: defaults)
        if defaults == .standard { ProfilePhoto.remove() }
    }
}

/// Delete account: says plainly what goes and what friends keep, then asks once more.
struct DeleteAccountView: View {
    let name: String
    let delete: () async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @State private var deleting = false
    @State private var problem: String?
    @FocusState private var typing: Bool

    private var confirmed: Bool { typed.trimmingCharacters(in: .whitespaces).uppercased() == "DELETE" }

    private var challengeNames: String {
        let names = (DemoChallenge.all + DemoChallenge.upcoming).map(\.name)
        return names.isEmpty ? "your challenges" : ListFormatter.localizedString(byJoining: names)
    }

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        Spacer()
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                            .accessibilityLabel("Close")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Delete your account?")
                            .font(BrandType.display(34))
                            .tracking(-0.9)
                            .foregroundStyle(GymPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("This can't be undone. If you just want a break, you can turn off notifications instead.")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "What gets deleted")
                        GymCard {
                            VStack(alignment: .leading, spacing: 14) {
                                item("person.crop.circle", "Your profile", "\(name), your photo and your sign-in.")
                                item("camera", "Your check-ins", "Every photo and caption you posted.")
                                item("bubble.left", "Your messages", "Chat messages and reactions.")
                                item("flag", "Your spot", "You leave \(challengeNames).")
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "What your friends keep")
                        Text("Their own check-ins, and past results. In old rounds you show up as \u{201C}Former member\u{201D}, so nobody's win disappears.")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Type DELETE to confirm")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GymPalette.muted)
                        TextField("DELETE", text: $typed)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .focused($typing)
                            .font(.headline)
                            .foregroundStyle(GymPalette.ink)
                            .padding(14)
                            .shadSurface()
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(confirmed ? GymPalette.accent : GymPalette.line, lineWidth: confirmed ? 1.5 : 1))
                            .accessibilityLabel("Type DELETE to confirm")
                    }

                    Button(role: .destructive) {
                        typing = false
                        deleting = true
                        Task {
                            do { try await delete() } catch { problem = BackendMessage.text(for: error) }
                            deleting = false
                        }
                    } label: {
                        Text("Delete account")
                            .font(BrandType.title(17))
                            .foregroundStyle(GymPalette.background)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(confirmed ? GymPalette.accent : GymPalette.soft, in: Capsule())
                    }
                    .disabled(!confirmed || deleting)
                    .accessibilityLabel("Delete account")
                    .accessibilityIdentifier("confirm-delete-account")

                    Text(problem.map { "Your account was not deleted. \($0)" }
                         ?? (DemoChallenge.live == nil
                             ? "For now your account lives only on this iPhone, so this erases it here. Once accounts are live, it also deletes everything from allin's servers."
                             : "This deletes your account from allin's servers and from this iPhone. A challenge you created that hasn't started is cancelled for everyone."))
                        .font(.caption)
                        .foregroundStyle(GymPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func item(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(GymPalette.accent)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(GymPalette.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
