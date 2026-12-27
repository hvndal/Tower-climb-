import FactumCore
import FactumDesign
import FactumSystem
import SwiftUI
import UIKit

/// Full-bleed runner, run or walk, an optional target and one lime Start button.
struct GoStartView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @AppStorage("go.activity") private var activityName = RunActivity.run.rawValue
    @State private var targetID: String?
    @State private var authorization = LocationAuthorization.notDetermined
    @State private var isStarting = false
    @State private var showsTargets = false
    @State private var showsPaywall = false
    /// Why something could not be switched on.
    @State private var note: String?
    /// Goes up each time a button could not do what it was asked.
    @State private var targetRefusals = 0
    @State private var spokenRefusals = 0
    @FactumEffects private var effects

    private var activity: RunActivity { RunActivity(rawValue: activityName) ?? .run }
    private var target: Feat? { targetID.flatMap { model.catalog.feat(id: $0) } }

    var body: some View {
        ZStack {
            GoPhotoLayer(photo: model.goRunnerPhoto, fade: .tall)
            // At large text sizes the controls scroll instead of clipping.
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    controls
                }
                ScrollView { controls }
                    .defaultScrollAnchor(.bottom)
            }
        }
        // Again on every return to the app: the person may have changed it in Settings.
        .task(id: scenePhase) { authorization = await model.location.authorization() }
        .sheet(isPresented: $showsTargets) { GoTargetSheet(selection: $targetID) }
        .factumHaptic(.selection, trigger: activityName)
        .factumHaptic(.selection, trigger: targetID)
        .factumHaptic(.warning, trigger: targetRefusals + spokenRefusals)
        .sheet(isPresented: $showsPaywall) { PaywallView() }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                LimeHeadline(headline, spec: .restHeadline)
                DetailText(detail)
            }
            .padding(.horizontal, Metrics.textMargin - Metrics.buttonMargin)

            if authorization == .denied || authorization == .restricted { locationNotice }
            if let note {
                DetailText(note, size: 15)
                    .transition(.opacity.animation(Motion.fade))
            }

            Picker(L10n.string("go.activity.label"), selection: $activityName) {
                Text(L10n.string(model.usesWheelchair ? "go.activity.run.wheel" : "go.activity.run"))
                    .tag(RunActivity.run.rawValue)
                Text(L10n.string(model.usesWheelchair ? "go.activity.walk.wheel" : "go.activity.walk"))
                    .tag(RunActivity.walk.rawValue)
            }
            .pickerStyle(.segmented)

            HStack(spacing: 10) {
                targetButton
                    .factumShake(trigger: targetRefusals, amplitude: 5)
                spokenButton
                    .factumShake(trigger: spokenRefusals, amplitude: 5)
            }

            Button {
                start()
            } label: {
                Text(L10n.string("go.start"))
            }
            .buttonStyle(.factumLime)
            .factumBusy(isStarting)
            .disabled(isStarting)
            .accessibilityIdentifier("go.start")
        }
        .padding(.horizontal, Metrics.buttonMargin)
        .padding(.top, 16)
        .padding(.bottom, 16)
        // The headline makes room for the note.
        .animation(effects.movesContent ? Motion.snappy : nil, value: note)
    }

    private var headline: String {
        guard let target else { return L10n.string("go.start.headline.justGo") }
        return L10n.string("go.start.headline.target", GoText.name(target.id))
    }

    private var detail: String {
        guard let metres = target?.metres else { return L10n.string("go.start.detail") }
        return L10n.string("go.start.detail.target", FactumFormat.distance(metres, units: model.settings.units))
    }

    private var locationNotice: some View {
        VStack(alignment: .leading, spacing: 4) {
            DetailText(L10n.string("go.location.denied"), size: 15)
            Button(L10n.string("go.location.openSettings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.factumTextPrimary)
            .underline()
            .frame(minHeight: Metrics.minimumHitTarget)
        }
    }

    private var targetButton: some View {
        Button {
            chooseTarget()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: model.isAllowed(.targetFeat) ? "flag.checkered" : "lock.fill")
                    .accessibilityHidden(true)
                Text(target.map { GoText.standaloneName($0.id) } ?? L10n.string("go.target.button.justGo"))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.factumTextPrimary)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(.capsule)
            .factumGlass(in: Capsule())
        }
        .buttonStyle(FactumPressStyle())
        .accessibilityHint(Text(L10n.string("go.target.button.hint")))
    }

    private var spokenButton: some View {
        let isOn = model.settings.spokenCountdownEnabled && model.isAllowed(.spokenCountdown)
        return Button {
            toggleSpoken(isOn: isOn)
        } label: {
            Image(systemName: isOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                .contentTransition(effects.movesContent ? .symbolEffect(.replace) : .opacity)
                .animation(Motion.snappy, value: isOn)
                .font(.body.weight(.semibold))
                // The circle does not grow, so the symbol stops growing while it still fits.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(Color.factumTextPrimary)
                .frame(width: 52, height: 52)
                .contentShape(.circle)
                .factumGlass(in: Circle())
        }
        .buttonStyle(FactumPressStyle())
        .accessibilityLabel(Text(L10n.string("go.spoken.label")))
        .accessibilityValue(Text(L10n.string(isOn ? "go.spoken.on" : "go.spoken.off")))
    }

    private func chooseTarget() {
        note = nil
        if model.isAllowed(.targetFeat) {
            showsTargets = true
        } else if model.shouldShowPaywall(.proFeature(.targetFeat)) {
            showsPaywall = true
        } else {
            note = L10n.string("go.target.locked")
            targetRefusals += 1
        }
    }

    private func toggleSpoken(isOn: Bool) {
        note = nil
        guard model.isAllowed(.spokenCountdown) else {
            if model.shouldShowPaywall(.proFeature(.spokenCountdown)) {
                showsPaywall = true
            } else {
                note = L10n.string("go.spoken.locked")
                spokenRefusals += 1
            }
            return
        }
        // Never read one language with another language's voice.
        if !isOn, !Self.hasVoice(language: GoText.language) {
            note = L10n.string("go.spoken.noVoice")
            spokenRefusals += 1
            return
        }
        Task { await model.updateSettings { $0.spokenCountdownEnabled = !isOn } }
    }

    private static func hasVoice(language: String) -> Bool {
        SpokenCountdown.voice(for: language) != nil
    }

    private func start() {
        guard !isStarting else { return }
        isStarting = true
        note = nil
        Task {
            // Asks for location the first time.
            await model.startRun(activity: activity, targetFeatID: targetID)
            isStarting = false
        }
    }
}
