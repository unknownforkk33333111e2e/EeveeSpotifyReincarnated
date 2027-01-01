import EeveeSpotifyC
import SwiftUI
import UIKit

struct EeveeSettingsView: View {
    let navigationController: UINavigationController

    @State private var hasShownCommonIssuesTip = UserDefaults.hasShownCommonIssuesTip
    @State private var isClearingData = false
    @State private var isPresentingDevNoteSheet = false
    @State private var query = ""

    private func exportDebugLog() {
        guard let data = FileManager.default.contents(atPath: EeveeLog.path), !data.isEmpty else {
            PopUpHelper.showPopUp(message: "no_debug_log_found".localized, buttonText: "no_debug_log_found_ok".localized)
            return
        }
        let share = UIActivityViewController(activityItems: [URL(fileURLWithPath: EeveeLog.path)], applicationActivities: nil)
        if let popover = share.popoverPresentationController, let view = navigationController.view {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        }
        WindowHelper.shared.present(share)
    }

    private func clearDebugLog() {
        EeveeLog.clear()
        writeDebugLog("Log cleared by user")
        PopUpHelper.showPopUp(message: "debug_log_cleared".localized, buttonText: "debug_log_cleared_ok".localized)
    }

    // Donations are where the tweak is funded from. It is the only place we ask for money, so the button
    // lives with the other "about" style rows near the bottom of the page rather than up in the feature.
    private static let supportURL = URL(string: "https://sideloadlabs.github.io/donate/")!

    private func openSupportPage() {
        UIApplication.shared.open(Self.supportURL)
    }

    private func wipe(_ work: @escaping () -> Void) {
        isClearingData = true
        DispatchQueue.global(qos: .userInitiated).async {
            work()
            DispatchQueue.main.async { exitApplication() }
        }
    }

    // Pixie's download manager sits with the listening settings. The row only exists when the Pixie
    // companion is loaded; it opens Pixie's own page, so the entry's view is never used.
    private static let pixieDownloadsKey = "manage_downloads"

    // Catalog of individual tweak toggles/buttons, mapped to the top-level
    // settings section that contains them. Used by the search field so the
    // user can find any feature, not just section names.
    private static let searchCatalog: [(String, String)] = [
        ("patching", "do_not_patch_premium"),
        ("patching", "overwrite_configuration"),
        ("patching", "overwrite_configuration_description"),
        ("miscellaneous", "local_playlist_download_button"),
        ("experiments", "livecontainer_sharing"),
        ("experiments", "livecontainer_sharing_description"),
        ("spotify_features", "features_search"),
        ("spotify_features", "features_playback"),
        ("spotify_features", "features_trim_silence"),
        ("spotify_features", "features_library"),
        ("spotify_features", "features_recents"),
        ("spotify_features", "features_recents_sort"),
        ("spotify_features", "features_sort_playlists"),
        ("spotify_features", "features_sort_artists"),
        ("spotify_features", "features_denser_rows"),
        ("spotify_features", "features_library_settings"),
        ("spotify_features", "features_library_pro"),
        ("spotify_features", "features_shake_random"),
        ("spotify_features", "features_lockscreen"),
        ("spotify_features", "features_lock_like"),
        ("spotify_features", "features_lock_podcast_skip"),
        ("spotify_features", "features_lock_chapters"),
        ("spotify_features", "features_lock_animated"),
        ("spotify_features", "features_sleep_timer"),
        ("spotify_features", "features_sleep_fade"),
        ("spotify_features", "features_sleep_one_minute"),
        ("spotify_features", "features_home"),
        ("spotify_features", "features_dj_button"),
        ("spotify_features", "features_dj_badge"),
        ("spotify_features", "features_other"),
        ("spotify_features", "features_local_files"),
    ]

    private static var pixieDownloadsEntries: [SettingsEntry] {
        guard EeveePixieDownloadsAvailable() else { return [] }
        return [SettingsEntry(key: pixieDownloadsKey, icon: "arrow.down.circle.fill", color: .green) { AnyView(EmptyView()) }]
    }

        private static let groups: [SettingsGroup] = [
        SettingsGroup(key: "settings_group_listening", entries: [
            SettingsEntry(key: "patching", icon: "hammer.fill", color: .orange) { AnyView(EeveePatchingSettingsView()) },
        ] + pixieDownloadsEntries),
        SettingsGroup(key: "settings_group_advanced", entries: [
            SettingsEntry(key: "spotify_features", icon: "switch.2", color: .green) { AnyView(SpotifyFeaturesView()) },
            SettingsEntry(key: "flags", icon: "flag.fill", color: Color(hex: "#5E5CE6")) { AnyView(FlagBrowserView()) },
            SettingsEntry(key: "experiments", icon: "sparkle", color: .purple) { AnyView(EeveeExperimentsSettingsView()) },
            SettingsEntry(key: "miscellaneous", icon: "ellipsis.circle.fill", color: .gray) { AnyView(EeveeMiscellaneousSettingsView()) },
        ]),
    ]

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
        SettingsNavigator.navigationController = navigationController
    }

    // Typing suggestions leave a space at the end.
    private var searchText: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var searchResults: [String] {
        let q = searchText
        var sections = [String]()
        var seen = Set<String>()
        func add(_ sectionKey: String) {
            if seen.contains(sectionKey) { return }
            seen.insert(sectionKey)
            sections.append(sectionKey)
        }
        // Section names themselves.
        for group in Self.groups {
            for entry in group.entries {
                let normalized = entry.key.replacingOccurrences(of: "_", with: " ")
                if entry.key.localized.localizedStandardContains(q)
                    || entry.key.localizedStandardContains(q)
                    || normalized.localizedStandardContains(q) {
                    add(entry.key)
                }
            }
        }
        // Individual options: only record which section they live in.
        for (sectionKey, titleKey) in Self.searchCatalog {
            let titleNormalized = titleKey.replacingOccurrences(of: "_", with: " ")
            let sectionNormalized = sectionKey.replacingOccurrences(of: "_", with: " ")
            if titleKey.localized.localizedStandardContains(q)
                || titleNormalized.localizedStandardContains(q)
                || sectionKey.localized.localizedStandardContains(q)
                || sectionNormalized.localizedStandardContains(q) {
                add(sectionKey)
            }
        }
        return sections
    }

    var body: some View {
        List {
            Section {
                SettingsHero()
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            EeveeSettingsVersionView()

            if !hasShownCommonIssuesTip {
                CommonIssuesTipView(
                    onDismiss: {
                        hasShownCommonIssuesTip = true
                        UserDefaults.hasShownCommonIssuesTip = true
                    }
                )
            }

            Section {
                TextField("settings_search".localized, text: $query)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
            }

            if searchText.isEmpty {
                ForEach(Self.groups) { group in
                    SettingsGroupSection(group: group) { entry in
                        if entry.key == Self.pixieDownloadsKey, let page = EeveePixieMakeDownloadsController() {
                            navigationController.pushViewController(page, animated: true)
                            return
                        }
                        SettingsNavigator.push(entry.make(), title: entry.key.localized)
                    }
                }
            } else {
                Section(header: Text("settings_search".localized)) {
                    ForEach(searchResults, id: \.self) { sectionKey in
                        let entry = Self.groups.flatMap { $0.entries }.first { $0.key == sectionKey }
                        Button {
                            if sectionKey == Self.pixieDownloadsKey, let page = EeveePixieMakeDownloadsController() {
                                navigationController.pushViewController(page, animated: true)
                                return
                            }
                            if let entry = entry {
                                SettingsNavigator.push(entry.make(), title: sectionKey.localized)
                            }
                        } label: {
                            if let entry = entry {
                                SettingsLabel(title: sectionKey.localized, icon: entry.icon, color: entry.color, chevron: true)
                            } else {
                                Text(sectionKey.localized)
                            }
                        }
                    }
                }
            }

            Section {
                Button {
                    isPresentingDevNoteSheet = true
                } label: {
                    HStack {
                        Image(systemName: "person.fill.questionmark")
                        Text("\("developer_note".localized)...")
                    }
                }
            }
            .sheet(isPresented: $isPresentingDevNoteSheet) {
                EeveeDevNoteView()
            }

            Section {
                Button(action: openSupportPage) {
                    SettingsLabel(
                        title: "support_the_project".localized,
                        subtitle: "support_the_project_description".localized,
                        icon: "cup.and.saucer.fill",
                        color: Color(hex: "#FF5E5B")
                    )
                }
            }

            Section(header: Text("troubleshooting".localized), footer: Text("debug_section_footer".localized)) {
                Toggle(
                    "debug_logging".localized,
                    isOn: Binding<Bool>(
                        get: { UserDefaults.debugLoggingEnabled },
                        set: { UserDefaults.debugLoggingEnabled = $0 }
                    )
                )

                Button(action: exportDebugLog) {
                    SettingsLabel(title: "export_debug_log".localized, icon: "square.and.arrow.up", color: .blue)
                }
                Button(action: clearDebugLog) {
                    SettingsLabel(title: "clear_debug_log".localized, icon: "trash.fill", color: .gray)
                }
            }

            SettingsBackupSection()

            Section(header: Text("reset_section".localized), footer: Text("reset_section_footer".localized)) {
                Button {
                    confirmDestructive(title: "reset_data".localized, message: "reset_data_description".localized, confirm: "reset_data".localized) {
                        wipe { OfflineHelper.resetData(clearCaches: true) }
                    }
                } label: {
                    SettingsLabel(title: "reset_data".localized, subtitle: "reset_data_subtitle".localized, icon: "arrow.counterclockwise", color: .orange)
                }
                Button {
                    confirmDestructive(title: "resetButtonTitle".localized, message: "resetFooter".localized, confirm: "resetButtonTitle".localized) {
                        wipe { FullResetHelper.wipeSpotifyState() }
                    }
                } label: {
                    SettingsLabel(title: "resetButtonTitle".localized, subtitle: "full_reset_subtitle".localized, icon: "exclamationmark.triangle.fill", color: .red)
                }
            }
            .disabled(isClearingData)

            SpacerView()
        }
        .eeveeSettingsStyle()

        .animation(.default, value: isClearingData)
        .animation(.default, value: hasShownCommonIssuesTip)
    }
}
