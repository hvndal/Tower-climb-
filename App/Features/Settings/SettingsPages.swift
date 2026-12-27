import FactumContent
import FactumCore
import FactumDesign
import SwiftUI

/// Which kinds of feat a run may pass. At least one stays on, or there would be nothing to run to.
struct SettingsKindsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let kinds = model.featKinds
        let on = kinds.filter { !model.settings.excludedKinds.contains($0) }
        Form {
            Section {
                ForEach(kinds, id: \.self) { kind in
                    Toggle(L10n.string(CollectionShelf.kindKey(kind)), isOn: binding(kind))
                        .tint(.green)
                        .disabled(on == [kind])
                }
            } footer: {
                Text(L10n.string("settings.runs.footer"))
            }
        }
        .navigationTitle(L10n.string("settings.runs.kinds"))
    }

    private func binding(_ kind: String) -> Binding<Bool> {
        let model = model
        return Binding(
            get: { @MainActor in !model.settings.excludedKinds.contains(kind) },
            set: { @MainActor included in
                Task {
                    await model.updateSettings {
                        if included { $0.excludedKinds.remove(kind) } else { $0.excludedKinds.insert(kind) }
                    }
                }
            })
    }
}

/// Where the photos and the figures come from. It names websites, never landmarks, so nothing
/// still to come is given away.
struct SettingsSourcesView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                ForEach(licences, id: \.self) { licence in
                    Text(licence)
                }
            } header: {
                Text(L10n.string("settings.sources.photos"))
            } footer: {
                // Credits are names, so they are the same in every language.
                Text(verbatim: "Archivo © 2020 The Archivo Project Authors · SIL Open Font License 1.1")
            }
            Section {
                ForEach(hosts, id: \.self) { host in
                    if let url = URL(string: "https://\(host)") {
                        Link(destination: url) { Text(verbatim: host) }
                    }
                }
            } header: {
                Text(L10n.string("settings.sources.facts"))
            } footer: {
                Text(L10n.string("settings.sources.footer"))
            }
        }
        .navigationTitle(L10n.string("settings.sources"))
    }

    /// The licence of every bundled photo, each once.
    private var licences: [String] {
        Set(model.photos?.photos.map(\.licence) ?? []).sorted()
    }

    private var hosts: [String] {
        let sources = model.catalog.comparisons.map(\.source) + model.catalog.feats.map(\.source)
        return Set(sources.compactMap { URL(string: $0)?.host() }).sorted()
    }
}

/// What the app does with data, in plain words. Also the privacy link on the paywall.
struct PrivacyView: View {
    var body: some View {
        Form {
            Section {
                Text(L10n.string("settings.privacy.device"))
                Text(L10n.string("settings.privacy.health"))
                Text(L10n.string("settings.privacy.location"))
                Text(L10n.string("settings.privacy.sharing"))
                Text(L10n.string("settings.privacy.purchases"))
                Text(L10n.string("settings.privacy.delete"))
            }
            if let url = ProLegalLinks.privacyPolicy {
                Section {
                    Link(destination: url) { Text(L10n.string("paywall.privacy.link")) }
                }
            }
        }
        .navigationTitle(L10n.string("settings.privacy"))
    }
}
