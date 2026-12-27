import FactumContent
import FactumCore
import FactumDesign
import FactumRun
import FactumSystem
import StoreKit
import SwiftUI
import UIKit

/// A standard grouped form. Present it as a sheet: it brings its own navigation and close button.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var name = ""
    @State private var location: LocationAuthorization?
    @State private var showsPaywall = false
    @State private var showsManage = false
    @State private var confirmsDelete = false
    @State private var restoreMessage: String?
    @State private var isRestoring = false
    @State private var isConnecting = false
    @State private var connectFailed = false
    @State private var restoreResult = ActionResult()
    @State private var showsWidgetGuide = false
    @AppStorage(FactumSound.enabledKey) private var soundsOn = true

    var body: some View {
        NavigationStack {
            Form {
                proSection
                generalSection
                recapSection
                notificationSection
                runSection
                accessSection
                aboutSection
                deleteSection
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L10n.string("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        saveName()
                        dismiss()
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("settings.form")
        }
        // The system's own look: no lime in Settings.
        .tint(.factumTextPrimary)
        .sheet(isPresented: $showsPaywall) { PaywallView() }
        .sheet(isPresented: $showsWidgetGuide) { WidgetGuideView() }
        .manageSubscriptionsSheet(isPresented: $showsManage)
        .onAppear { name = model.settings.name ?? "" }
        .onDisappear { saveName() }
        // Again after coming back from the system's Settings.
        .task(id: scenePhase) { location = await model.location.authorization() }
    }

    /// The paywall may not appear before the first reveal or during a run, so neither does its row.
    private var offersPro: Bool { model.shouldShowPaywall(.proFeature(.fullHistory)) }

    private func busyRow(_ title: String, busy: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            ZStack {
                if busy { FactumLoader().transition(.opacity) }
            }
            // Held, so the row does not move when the loader arrives.
            .frame(width: 17, height: 16)
        }
        .animation(Motion.fade, value: busy)
    }

    // MARK: Sections

    private var proSection: some View {
        Section {
            if model.isPro {
                Label(L10n.string("settings.pro.active"), systemImage: "checkmark.seal")
                Button(L10n.string("paywall.manage")) { showsManage = true }
            } else if offersPro {
                Button {
                    showsPaywall = true
                } label: {
                    LabeledContent(L10n.string("settings.pro.name")) {
                        Image(systemName: "chevron.forward").accessibilityHidden(true)
                    }
                }
                .accessibilityIdentifier("settings.pro")
            }
            Button {
                restore()
            } label: {
                busyRow(L10n.string("paywall.restore"), busy: isRestoring)
            }
            .disabled(isRestoring)
            .factumHaptic(trigger: restoreResult) { _, new in new.haptic }
        }
        .alert(
            restoreMessage ?? "",
            isPresented: Binding(
                get: { @MainActor in restoreMessage != nil },
                set: { @MainActor shown in if !shown { restoreMessage = nil } })
        ) {
            Button(L10n.string("settings.ok"), role: .cancel) {}
        }
    }

    private var generalSection: some View {
        Section {
            Picker(L10n.string("settings.units"), selection: setting(\.units)) {
                Text(L10n.string("settings.units.automatic")).tag(UnitsPreference.automatic)
                Text(L10n.string("settings.units.metric")).tag(UnitsPreference.metric)
                Text(L10n.string("settings.units.imperial")).tag(UnitsPreference.imperial)
            }
            Picker(L10n.string("settings.wheelchair"), selection: setting(\.wheelchairOverride)) {
                Text(L10n.string("settings.wheelchair.health")).tag(Bool?.none)
                Text(L10n.string("settings.wheelchair.on")).tag(Bool?.some(true))
                Text(L10n.string("settings.wheelchair.off")).tag(Bool?.some(false))
            }
            LabeledContent(L10n.string("settings.name")) {
                TextField(L10n.string("settings.name.placeholder"), text: $name)
                    .textContentType(.givenName)
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                    .onSubmit { saveName() }
            }
            Toggle(L10n.string("settings.sounds"), isOn: $soundsOn)
                .tint(.green)
            Button {
                showsWidgetGuide = true
            } label: {
                LabeledContent(L10n.string("widgetguide.row")) {
                    Image(systemName: "chevron.forward").accessibilityHidden(true)
                }
            }
            .accessibilityIdentifier("settings.widgets")
        } header: {
            Text(L10n.string("settings.section.general"))
        } footer: {
            Text(L10n.string("settings.name.footer"))
        }
    }

    private var recapSection: some View {
        Section {
            Toggle(L10n.string("settings.recaps.pause"), isOn: setting(\.recapsPaused))
                .tint(.green)
            Toggle(L10n.string("settings.recaps.mark"), isOn: setting(\.showMarkOnShares))
                .tint(.green)
        } header: {
            Text(L10n.string("settings.section.recaps"))
        } footer: {
            Text(L10n.string("settings.recaps.footer"))
        }
    }

    private var notificationSection: some View {
        Section {
            Toggle(L10n.string("settings.notifications.toggle"), isOn: notificationsOn)
                .tint(.green)
            if model.notificationPermission == .denied {
                Text(L10n.string("settings.notifications.denied"))
                    .foregroundStyle(.secondary)
                Button(L10n.string("settings.open.system")) { openSystemSettings() }
            } else if model.settings.notificationsEnabled {
                DatePicker(
                    L10n.string("settings.notifications.time"), selection: notificationTime,
                    displayedComponents: .hourAndMinute)
            }
            Toggle(L10n.string("settings.notifications.hide"), isOn: setting(\.hideNumbersOnLockScreen))
                .tint(.green)
        } header: {
            Text(L10n.string("settings.section.notifications"))
        } footer: {
            Text(L10n.string("settings.notifications.footer"))
        }
    }

    private var runSection: some View {
        Section {
            if model.isAllowed(.spokenCountdown) {
                Toggle(L10n.string("settings.runs.spoken"), isOn: setting(\.spokenCountdownEnabled))
                    .tint(.green)
            } else if offersPro {
                Button {
                    showsPaywall = true
                } label: {
                    LabeledContent(L10n.string("settings.runs.spoken"), value: L10n.string("settings.pro.name"))
                }
            }
            NavigationLink(L10n.string("settings.runs.kinds")) { SettingsKindsView() }
        } header: {
            Text(L10n.string("settings.section.runs"))
        } footer: {
            Text(L10n.string("settings.runs.footer"))
        }
    }

    /// HealthKit never says whether reading was allowed, so this only says whether it was asked.
    private var accessSection: some View {
        Section {
            if model.healthAccessRequestNeeded || (model.isExample && !model.options.isDemo) {
                Button {
                    isConnecting = true
                    connectFailed = false
                    Task {
                        let connected = await model.connectHealth()
                        withAnimation(Motion.fade) { connectFailed = !connected }
                        isConnecting = false
                    }
                } label: {
                    busyRow(L10n.string("settings.health.connect"), busy: isConnecting)
                }
                .disabled(isConnecting)
                .factumHaptic(trigger: connectFailed) { _, failed in failed ? .error : nil }
                if connectFailed {
                    Text(L10n.string("onboarding.connect.failed"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                LabeledContent(L10n.string("settings.health"), value: L10n.string("settings.health.asked"))
            }
            Text(L10n.string("settings.health.how"))
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let location {
                LabeledContent(L10n.string("settings.location"), value: locationStatus(location))
            }
            Button(L10n.string("settings.open.system")) { openSystemSettings() }
        } header: {
            Text(L10n.string("settings.section.access"))
        } footer: {
            Text(L10n.string("settings.location.footer"))
        }
    }

    private var aboutSection: some View {
        Section {
            NavigationLink(L10n.string("settings.sources")) { SettingsSourcesView() }
            NavigationLink(L10n.string("settings.privacy")) { PrivacyView() }
            Link(destination: ProLegalLinks.terms) { Text(L10n.string("paywall.terms.link")) }
            // Hidden until there is an App Store ID.
            if let url = AppStoreListing.writeReviewURL() {
                Link(destination: url) { Text(L10n.string("settings.rate")) }
                    .accessibilityIdentifier("settings.rate")
            }
        } header: {
            Text(L10n.string("settings.section.about"))
        }
    }

    private var deleteSection: some View {
        Section {
            Button(L10n.string("settings.delete"), role: .destructive) { confirmsDelete = true }
                .factumHaptic(trigger: confirmsDelete) { _, asked in asked ? .warning : nil }
                .confirmationDialog(
                    L10n.string("settings.delete.title"), isPresented: $confirmsDelete, titleVisibility: .visible
                ) {
                    Button(L10n.string("settings.delete.confirm"), role: .destructive) { deleteEverything() }
                } message: {
                    Text(L10n.string("settings.delete.message"))
                }
        } footer: {
            Text(L10n.string("settings.delete.footer"))
        }
    }

    // MARK: Values

    private func setting<Value: Sendable>(
        _ path: any WritableKeyPath<UserSettings, Value> & Sendable
    ) -> Binding<Value> {
        let model = model
        return Binding(
            get: { @MainActor in model.settings[keyPath: path] },
            set: { @MainActor value in Task { await model.updateSettings { $0[keyPath: path] = value } } })
    }

    private var notificationsOn: Binding<Bool> {
        let model = model
        return Binding(
            get: { @MainActor in model.settings.notificationsEnabled && model.notificationPermission != .denied },
            set: { @MainActor on in
                Task {
                    if on, model.notificationPermission == .notDetermined {
                        await model.requestNotificationPermission()
                    } else {
                        await model.updateSettings { $0.notificationsEnabled = on }
                    }
                }
            })
    }

    private var notificationTime: Binding<Date> {
        let model = model
        return Binding(
            get: { @MainActor in
                let time = model.settings.notificationTime
                return Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: Date())
                    ?? Date()
            },
            set: { @MainActor date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                let time = TimeOfDay(hour: parts.hour ?? 19, minute: parts.minute ?? 0)
                Task { await model.updateSettings { $0.notificationTime = time } }
            })
    }

    private func locationStatus(_ value: LocationAuthorization) -> String {
        switch value {
        case .notDetermined: L10n.string("settings.location.notasked")
        case .denied, .restricted: L10n.string("settings.location.off")
        case .whenInUse, .always: L10n.string("settings.location.on")
        }
    }

    // MARK: Actions

    private func saveName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let new = trimmed.isEmpty ? nil : trimmed
        guard new != model.settings.name else { return }
        Task {
            await model.updateSettings {
                $0.name = new
                if new != nil { $0.nameAsked = true }
            }
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    private func restore() {
        isRestoring = true
        Task {
            let reached = await model.restorePurchases()
            isRestoring = false
            restoreResult.report(!reached ? .error : model.isPro ? .success : .warning)
            restoreMessage = !reached
                ? L10n.string("paywall.restore.failed")
                : model.isPro ? L10n.string("paywall.restore.done") : L10n.string("paywall.restore.none")
        }
    }

    private func deleteEverything() {
        name = ""
        Task {
            await model.deleteAllData()
            dismiss()
        }
    }
}
