import SwiftUI
import UserNotifications

@MainActor
struct AppSettingsView: View {
    @ObservedObject var workspace: Workspace
    @ObservedObject var purchases: Purchases
    @State private var premium = PremiumGate()
    @State private var reminderDate = Date().addingTimeInterval(3600)
    @State private var reminderMessage: String?
    @State private var reminderPending = false
    @State private var scheduling = false

    private enum Reminder: String, CaseIterable {
        case basic, advance, repeatOnce

        var feature: PremiumFeature? {
            switch self {
            case .basic: return nil
            case .advance: return .advanceReminder
            case .repeatOnce: return .repeatReminder
            }
        }

        var offsets: [TimeInterval] {
            switch self {
            case .basic: return [0]
            case .advance: return [-1800, 0]
            case .repeatOnce: return [0, 3600]
            }
        }

        var title: String { "settings.reminder." + rawValue }
    }

    var body: some View {
        SheetFrame(title: L.t("settings.title"), background: workspace.state.theme.background) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !purchases.free && purchases.access?.purchasedPro != true { upgradeCard }
                    themes
                    reminders
                    feedback
                    if let error = workspace.error { Caption(error) }
                }.padding(20).frame(maxWidth: 560).frame(maxWidth: .infinity)
            }
        }
        .premiumGate($premium, purchases: purchases)
        .task { await updateReminderStatus() }
    }

    private var feedback: some View {
        VStack(alignment: .leading, spacing: 6) {
            Link(destination: URL(string: "mailto:2522855586@qq.com?subject=Sell%20or%20Donate%20"
                                  + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                                  + "%20Feedback")!) {
                Label(L.t("settings.feedback"), systemImage: "envelope").font(.headline).frame(minHeight: 44)
            }.accessibilityIdentifier("settings.feedback")
            Caption("2522855586@qq.com")
        }
    }

    private var upgradeCard: some View {
        Button { premium.showingPaywall = true } label: {
            HStack {
                PremiumRow("purchase.title", "purchase.lifetime", "sparkles", Palette.accentText)
                Image(systemName: "chevron.right").font(.subheadline.bold()).accessibilityHidden(true)
            }
            .padding(15)
            .background(LinearGradient(colors: [Palette.tint, Palette.sand],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.paywall")
    }

    private var themes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("settings.themes")).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(AppTheme.allCases) { theme in
                Button {
                    if theme == .mint { saveTheme(theme, preview: nil) }
                    else {
                        premium.run(.theme, workspace: workspace, purchases: purchases) { saveTheme(theme, preview: $0) }
                    }
                } label: {
                    HStack {
                        Circle().fill(theme.accent).frame(width: 20, height: 20).accessibilityHidden(true)
                        Text(L.t("settings.theme." + theme.rawValue))
                        Spacer()
                        if workspace.state.theme == theme {
                            Image(systemName: "checkmark").accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(workspace.state.theme == theme || workspace.busy)
                .accessibilityAddTraits(workspace.state.theme == theme ? .isSelected : [])
                .accessibilityIdentifier("settings.theme." + theme.rawValue)
            }
        }.padding(16).premiumPanel()
    }

    private func saveTheme(_ theme: AppTheme, preview: PremiumFeature?) {
        Task {
            _ = await workspace.commit(preview: preview) { state in
                state.theme = theme
                return true
            }
        }
    }

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("settings.reminders")).font(.headline).accessibilityAddTraits(.isHeader)
            DatePicker(L.t("settings.reminderDate"), selection: $reminderDate, in: Date()...)
                .accessibilityIdentifier("settings.reminderDate")
            ForEach(Reminder.allCases, id: \.self) { reminder in
                Button(L.t(reminder.title)) { requestReminder(reminder) }
                    .buttonStyle(ActionStyle(filled: reminder == .basic))
                    .disabled(scheduling)
                    .accessibilityIdentifier(reminder.title)
            }
            if reminderPending {
                Button(L.t("settings.clearReminders")) { Task { await clearReminders() } }
                    .buttonStyle(QuietStyle()).disabled(scheduling)
            }
            if let reminderMessage { Caption(reminderMessage) }
        }.padding(16).premiumPanel()
    }

    private func requestReminder(_ reminder: Reminder) {
        if let feature = reminder.feature {
            premium.run(feature, workspace: workspace, purchases: purchases) { preview in
                Task { await schedule(reminder, preview: preview) }
            }
        } else {
            Task { await schedule(reminder, preview: nil) }
        }
    }

    private var reminderPrefix: String { "declutter-reminder-" }

    private func schedule(_ reminder: Reminder, preview: PremiumFeature?) async {
        guard !scheduling else { return }
        scheduling = true
        defer { scheduling = false }
        let date = reminderDate
        let dates = reminder.offsets.map { date.addingTimeInterval($0) }
        guard dates.allSatisfy({ $0 > Date() }) else {
            reminderMessage = L.t("settings.reminderTooSoon")
            return
        }
        let center = UNUserNotificationCenter.current()
        var added: [String] = []
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                reminderMessage = L.t("settings.reminderPermission")
                return
            }
            guard dates.allSatisfy({ $0 > Date() }) else {
                reminderMessage = L.t("settings.reminderTooSoon")
                return
            }
            let previous = await reminderIDs()
            let content = UNMutableNotificationContent()
            content.title = L.t("app.name")
            content.body = L.t("settings.reminderBody")
            content.sound = .default
            for date in dates {
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                let id = reminderPrefix + UUID().uuidString
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                added.append(id)
            }
            guard await workspace.recordPreview(preview) else {
                center.removePendingNotificationRequests(withIdentifiers: added)
                reminderMessage = workspace.error ?? L.t("settings.reminderError")
                return
            }
            center.removePendingNotificationRequests(withIdentifiers: previous)
            reminderMessage = L.t("settings.reminderSaved")
            reminderPending = true
        } catch {
            center.removePendingNotificationRequests(withIdentifiers: added)
            reminderMessage = L.t("settings.reminderError")
        }
    }

    private func reminderIDs() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
            .map(\.identifier).filter { $0.hasPrefix(reminderPrefix) }
    }

    private func clearReminders() async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: await reminderIDs())
        reminderMessage = nil
        reminderPending = false
    }

    private func updateReminderStatus() async {
        reminderPending = !(await reminderIDs()).isEmpty
    }
}
