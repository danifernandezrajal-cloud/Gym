import SwiftUI

/// "You": the person's standing with their friends: rounds won, stakes paid, rivalries.
struct ProfileView: View {
    let name: String
    let reset: () -> Void
    @State private var confirmReset = false
    @State private var showingNotifications = false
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
                        Text(fresh ? "1 challenge starting soon" : "\(DemoChallenge.all.count) active challenges")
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

                    GlassAction(title: "Change name", symbol: "arrow.counterclockwise") {
                        confirmReset = true
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showingNotifications) { NotificationSettingsView() }
        .confirmationDialog("Remove the name and photo saved on this iPhone?", isPresented: $confirmReset) {
            Button("Remove name and photo", role: .destructive, action: reset)
        } message: {
            Text("You'll go back to the start. No account or challenge is deleted.")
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
