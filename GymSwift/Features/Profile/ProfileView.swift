import SwiftUI

/// "You": the person's standing with their friends: rounds won, stakes paid, rivalries.
struct ProfileView: View {
    let name: String
    let reset: () -> Void
    @EnvironmentObject private var account: Account
    @State private var confirmReset = false
    @State private var editingName = false
    @State private var newName = ""
    @State private var problem: String?
    @State private var showingNotifications = false
    @State private var showingDelete = false
    private let fresh = DemoChallenge.startedFresh
    @AppStorage(NotificationPrefs.quietFromKey) private var quietFrom = NotificationPrefs.defaultQuietFrom
    @AppStorage(NotificationPrefs.quietToKey) private var quietTo = NotificationPrefs.defaultQuietTo
    @AppStorage(NotificationPrefs.quietKey) private var quietOn = true

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BrandWordmark(height: 30)
                    VStack(spacing: 12) {
                        ProfilePhotoPicker(name: name, size: 92)
                        Text(name)
                            .font(BrandType.display(32))
                            .foregroundStyle(GymPalette.ink)
                        Text(summary)
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)

                    GymCard {
                        HStack(alignment: .top, spacing: 10) {
                            stat(fresh ? "0" : "1", label: "Rounds won")
                            stat("0", label: "Stakes paid")
                            stat(fresh ? "0" : "2", label: "Weeks in a row")
                        }
                    }

                    if fresh {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeader(title: "Trophy case")
                            Text("Win a round and the trophy lands here. Lose one and so does the bill.")
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.muted)
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .overlay(RoundedRectangle(cornerRadius: 16)
                                    .strokeBorder(GymPalette.soft, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                        }
                    } else {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Trophy case")
                        GymCard {
                            HStack(spacing: 14) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 24))
                                    .foregroundStyle(GymPalette.accent)
                                    .frame(width: 52, height: 52)
                                    .background(GymPalette.raised, in: RoundedRectangle(cornerRadius: 14))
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

                    Button { showingNotifications = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(GymPalette.accent)
                                .frame(width: 44, height: 44)
                                .background(GymPalette.raised, in: RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Notifications")
                                    .font(.headline)
                                    .foregroundStyle(GymPalette.ink)
                                Text(quietOn ? "Quiet \(GymRules.clock(quietFrom))–\(GymRules.clock(quietTo))" : "No quiet hours")
                                    .font(.subheadline)
                                    .foregroundStyle(GymPalette.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(GymPalette.muted)
                        }
                        .padding(14)
                        .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GymPalette.line))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Notifications")

                    if account.isLive {
                        GlassAction(title: "Change name", symbol: "pencil") {
                            newName = name
                            editingName = true
                        }
                        GlassAction(title: "Sign out", symbol: "rectangle.portrait.and.arrow.right", action: reset)
                    } else {
                        GlassAction(title: "Change name", symbol: "arrow.counterclockwise") {
                            confirmReset = true
                        }
                    }

                    Button("Delete account", role: .destructive) { showingDelete = true }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GymPalette.accent)
                        .frame(maxWidth: .infinity, minHeight: 44)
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
                    try await account.deleteAccount()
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

    private var summary: String {
        guard fresh else { return "\(DemoChallenge.all.count) active challenges" }
        let active = DemoChallenge.all.count, soon = DemoChallenge.upcoming.count
        if active > 0 { return active == 1 ? "1 active challenge" : "\(active) active challenges" }
        return soon == 1 ? "1 challenge starting soon" : "\(soon) challenges starting soon"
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

    struct Kind: Identifiable {
        let id: String
        let title: String
        let example: String
        let when: String
        let symbol: String
    }

    static let kinds: [Kind] = [
        .init(id: "notify_friends", title: "Friends at the gym", example: "Willy and Lucas went today",
              when: "Grouped, once or twice a day", symbol: "figure.walk"),
        .init(id: "notify_nudges", title: "Nudges", example: "Lucas nudged you 👀",
              when: "Right away", symbol: "hand.point.right"),
        .init(id: "notify_chat", title: "Reactions and messages", example: "3 reactions to your photo",
              when: "Grouped", symbol: "bubble.left.and.bubble.right"),
        .init(id: "notify_danger", title: "Danger zone", example: "1 more, 2 days left",
              when: "Once a week, at your reminder time", symbol: "exclamationmark.triangle"),
        .init(id: "notify_week", title: "Week wrap-up", example: "Week 3: Willy 4/4, you 3/4",
              when: "Sunday night", symbol: "calendar"),
        .init(id: "notify_round", title: "Round results", example: "Willy wins October. Santi buys dinner",
              when: "When the round closes", symbol: "trophy")
    ]
}

struct NotificationSettingsView: View {
    @Environment(\.dismiss) private var dismiss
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
                        Text("A few, and only ones worth it. At most 3 a day.")
                            .font(.body)
                            .foregroundStyle(GymPalette.muted)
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
                        SectionHeader(title: "Your reminder", detail: "For the danger zone")
                        GymCard {
                            DatePicker("Remind me at", selection: minutes($reminder), displayedComponents: .hourAndMinute)
                                .font(.headline)
                                .foregroundStyle(GymPalette.ink)
                                .tint(GymPalette.accent)
                        }
                        Text("Pick when you usually go. If you're behind, that's when we'll tell you.")
                            .font(.footnote)
                            .foregroundStyle(GymPalette.muted)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Quiet hours", detail: quietOn ? "\(GymRules.clock(quietFrom))–\(GymRules.clock(quietTo))" : "Off")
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
                        Text("Nothing arrives in quiet hours; it waits until they end. Nudges too.")
                            .font(.footnote)
                            .foregroundStyle(GymPalette.muted)
                    }

                    Label("Notifications arrive with accounts. These choices are saved on this iPhone, and nothing is sent yet.",
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(GymPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 30)
            }
        }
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
                    Text(kind.when)
                        .font(.caption)
                        .foregroundStyle(GymPalette.muted)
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
                            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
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
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 56)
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
