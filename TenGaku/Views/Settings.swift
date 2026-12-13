import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var reviews: ReviewStore
    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var grammarBookmarks: GrammarBookmarkStore
    @EnvironmentObject private var kanjiBookmarks: KanjiBookmarkStore
    @AppStorage("selectedAppearance") private var selectedAppearance: AppearanceMode = .system
    @AppStorage("showFurigana") private var showFurigana = true
    @AppStorage(SoundEffects.enabledKey) private var soundEffectsEnabled = true
    @AppStorage(ReviewStore.retentionKey) private var reviewRetention = 90
    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 19
    @AppStorage("reminderMinute") private var reminderMinute = 0
    @State private var testNotificationSent = false
    @State private var showingPlacement = false
    @AppStorage(Placement.resultKey) private var placementLevel = ""

    @State private var showingExporter = false
    @State private var showingImporter = false
    @State private var backupDocument = BackupDocument(data: Data())
    @State private var backupMessage: String?
    @State private var showingResetConfirm = false
    @Environment(\.openURL) private var openURL
    @State private var emailCopied = false

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    from: DateComponents(hour: reminderHour, minute: reminderMinute)
                ) ?? Date()
            },
            set: { newValue in
                let components = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                reminderHour = components.hour ?? 19
                reminderMinute = components.minute ?? 0
                updateReminder()
            }
        )
    }

    enum AppearanceMode: String, CaseIterable, Identifiable {
        case system = "System"
        case light = "Light"
        case dark = "Dark"

        var id: String { rawValue }

        var colorScheme: ColorScheme? {
            switch self {
            case .system: return nil
            case .light: return .light
            case .dark: return .dark
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 12) {
                    HStack {
                        Text("Appearance")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Picker("Appearance", selection: $selectedAppearance) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.menu)
                        .selectSound(on: selectedAppearance)
                    }

                    Divider()

                    HStack {
                        Text("Furigana")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Toggle("", isOn: $showFurigana)
                            .toggleSound(showFurigana)
                            .labelsHidden()
                            .tint(.primary)
                    }

                    Divider()

                    HStack {
                        Text("Sound effects")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Toggle("", isOn: $soundEffectsEnabled)
                            .toggleSound(soundEffectsEnabled)
                            .labelsHidden()
                            .tint(.primary)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Review retention")
                                .font(.body)
                                .foregroundColor(.primary)

                            Spacer()

                            Picker("Review retention", selection: $reviewRetention) {
                                Text("80%").tag(80)
                                Text("85%").tag(85)
                                Text("90%").tag(90)
                                Text("95%").tag(95)
                            }
                            .pickerStyle(.menu)
                            .selectSound(on: reviewRetention)
                        }

                        Text("How much you aim to remember. Higher means more frequent reviews.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Divider()

                    HStack {
                        Text("Notifications")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Button {
                            NotificationManager.shared.sendTestNotification()
                            withAnimation {
                                testNotificationSent = true
                            }
                            Task {
                                try? await Task.sleep(for: .seconds(3))
                                withAnimation {
                                    testNotificationSent = false
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image("icon-notification")
                                    .renderingMode(.template)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 14, height: 14)

                                Text("Test")
                                    .font(.subheadline.weight(.medium))
                            }
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if testNotificationSent {
                        HStack {
                            Text("Test Notification sent")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()
                        }
                    }

                    Divider()

                    HStack {
                        Text("Daily reminder")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Toggle("", isOn: $reminderEnabled)
                            .toggleSound(reminderEnabled)
                            .labelsHidden()
                            .tint(.primary)
                            .onChange(of: reminderEnabled) { _, _ in
                                updateReminder()
                            }
                    }

                    if reminderEnabled {
                        HStack {
                            Text("Time")
                                .font(.body)
                                .foregroundColor(.primary)

                            Spacer()

                            DatePicker(
                                "",
                                selection: reminderTime,
                                displayedComponents: .hourAndMinute
                            )
                            .labelsHidden()
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                )

                placementCard

                dataCard

                resetCard

                contactCard

                creditsCard
            }
            .padding()
            .padding(.bottom, 90)
            }
            .scrollEdgeEffectHidden(true, for: .bottom)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog(
                "Reset all progress?",
                isPresented: $showingResetConfirm,
                titleVisibility: .visible
            ) {
                Button("Reset progress", role: .destructive) {
                    resetProgress()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears learned items, your streak, review history, and all bookmarks. Settings are kept. Export a backup first if you might want it back.")
            }
            .fileExporter(
                isPresented: $showingExporter,
                document: backupDocument,
                contentType: .json,
                defaultFilename: exportFilename
            ) { result in
                if case .success = result {
                    backupMessage = "Backup saved."
                } else {
                    backupMessage = "Export failed."
                }
                clearBackupMessageSoon()
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleImport(result)
            }
        }
    }

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Backup")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text("Your progress is stored on this device only. Export a backup file to keep it safe or move to a new device.")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button {
                    if let data = BackupManager.export() {
                        backupDocument = BackupDocument(data: data)
                        showingExporter = true
                    } else {
                        backupMessage = "Nothing to export yet."
                        clearBackupMessageSoon()
                    }
                } label: {
                    Text("Export")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.primary, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    showingImporter = true
                } label: {
                    Text("Import")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            if let backupMessage {
                Text(backupMessage)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var resetCard: some View {
        Button {
            showingResetConfirm = true
        } label: {
            Text("Reset progress")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.red.opacity(0.4), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func resetProgress() {
        withAnimation(.snappy(duration: 0.25)) {
            learned.resetAll()
            reviews.resetAll()
            // Badges and the celebrated level start over too.
            UserDefaults.standard.removeObject(forKey: Achievements.earnedKey)
            UserDefaults.standard.set(0, forKey: "celebratedXPLevel")
            KanjiMatch.levels.forEach { UserDefaults.standard.removeObject(forKey: KanjiMatch.bestKey($0)) }
            LevelReports.reset()
            bookmarks.removeAll()
            grammarBookmarks.removeAll()
            kanjiBookmarks.removeAll()
        }
        backupMessage = "Progress reset."
        clearBackupMessageSoon()
    }

    private var placementCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Placement test")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text(placementLevel.isEmpty
                 ? "A short test that finds your level and opens every tab there. Your progress isn't changed."
                 : "Last result: \(placementLevel)\(placementDateText). Retake it to update the level on every tab.")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                showingPlacement = true
            } label: {
                Text(placementLevel.isEmpty ? "Find my level" : "Take it again")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .tapSound(.press)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
        .navigationDestination(isPresented: $showingPlacement) {
            PlacementTestView { _ in
                showingPlacement = false
            }
        }
    }

    private var placementDateText: String {
        guard let date = UserDefaults.standard.object(forKey: Placement.dateKey) as? Date else { return "" }
        return " on " + date.formatted(date: .abbreviated, time: .omitted)
    }

    private var contactCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Contact")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text("Found a mistake or have an idea? Send an email to \(Feedback.email).")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                if let url = Feedback.mailURL(subject: "TenGaku feedback") {
                    openURL(url) { accepted in
                        if !accepted {
                            UIPasteboard.general.string = Feedback.email
                            withAnimation { emailCopied = true }
                        }
                    }
                }
            } label: {
                Text(emailCopied ? "No mail app · email copied" : "Send feedback")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var creditsCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Credits")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text("Stroke-order diagrams use data from the KanjiVG project, licensed under CC BY-SA 3.0.")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("kanjivg.tagaini.net")
                .font(.caption)
                .foregroundColor(.secondary)

            Text("The dictionary uses the [JMdict](https://www.edrdg.org/wiki/index.php/JMdict-EDICT_Dictionary_Project) and [KANJIDIC2](https://www.edrdg.org/wiki/index.php/KANJIDIC_Project) files. These files are the property of the [Electronic Dictionary Research and Development Group](https://www.edrdg.org/), and are used in conformance with the Group's [licence](https://www.edrdg.org/edrdg/licence.html) (CC BY-SA 4.0).")
                .font(.caption)
                .foregroundColor(.secondary)
                .tint(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var exportFilename: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return "TenGaku-backup-\(formatter.string(from: Date()))"
    }

    private func handleImport(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else {
            backupMessage = "Import cancelled."
            clearBackupMessageSoon()
            return
        }

        let needsStop = url.startAccessingSecurityScopedResource()
        defer { if needsStop { url.stopAccessingSecurityScopedResource() } }

        guard
            let data = try? Data(contentsOf: url),
            BackupManager.restore(from: data)
        else {
            backupMessage = "Couldn't read that backup file."
            clearBackupMessageSoon()
            return
        }

        // Refresh every store so the UI reflects the restored data immediately.
        learned.reload()
        reviews.reload()
        bookmarks.reload()
        grammarBookmarks.reload()
        kanjiBookmarks.reload()

        backupMessage = "Backup restored."
        clearBackupMessageSoon()
    }

    private func clearBackupMessageSoon() {
        Task {
            try? await Task.sleep(for: .seconds(3))
            withAnimation { backupMessage = nil }
        }
    }

    private func updateReminder() {
        if reminderEnabled {
            NotificationManager.shared.scheduleDailyReminder(hour: reminderHour, minute: reminderMinute)
        } else {
            NotificationManager.shared.cancelDailyReminder()
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(LearnedStore())
        .environmentObject(ReviewStore())
        .environmentObject(BookmarkStore())
        .environmentObject(GrammarBookmarkStore())
        .environmentObject(KanjiBookmarkStore())
}
