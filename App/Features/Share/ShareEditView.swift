// The Edit sheet: the exact picture, its format and what appears on it.

import FactumCore
import FactumDesign
import SwiftUI

struct ShareEditView: View {
    let recap: Recap
    let cardIndex: Int
    @Binding var options: ShareOptions

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.layoutDirection) private var direction
    @Environment(\.locale) private var locale
    @State private var content: ShareCardContent?
    @State private var assets = ShareAssets()
    @State private var isPickingPhoto = false
    @State private var isBusy = false
    @State private var notice: ShareNotice?

    private var maker: ShareMaker { ShareMaker(model: model, direction: direction, locale: locale) }
    private var format: ShareFormat { options.format == .post ? .post : .story }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                preview
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("share.preview")
                    .padding(.horizontal, Metrics.buttonMargin)
                    .padding(.vertical, 12)
                    .frame(maxHeight: .infinity)
                Form {
                    Section(L10n.string("share.edit.format")) {
                        Picker(L10n.string("share.edit.format"), selection: formatSelection) {
                            Text(L10n.string("share.format.story")).tag(ShareFormat.story)
                            Text(L10n.string("share.format.post")).tag(ShareFormat.post)
                            Text(L10n.string("share.format.sticker")).tag(ShareFormat.sticker)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                    ShareStylePicker(style: $options.style)
                    Section { toggles }
                }
                .frame(maxHeight: 280)
                buttons
            }
            .navigationTitle(L10n.string("share.edit.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.string("share.edit.done")) { dismiss() }
                        .accessibilityIdentifier("share.edit.done")
                }
            }
            .stickerPicker(
                isPresented: $isPickingPhoto, recap: recap, cardIndex: cardIndex, options: options, notice: $notice)
            .shareNotice($notice)
        }
        .task(id: maker.current(options)) { await load() }
    }

    private func load() async {
        let loaded = await maker.content(recap: recap, cardIndex: cardIndex, options: options)
        guard let loaded else {
            notice = .renderFailed
            return
        }
        let pictures = await maker.assets(for: loaded)
        guard !Task.isCancelled else { return }
        content = loaded
        assets = pictures
    }

    @ViewBuilder
    private var preview: some View {
        if let content {
            let size = ShareLayout.canvas(format)
            GeometryReader { proxy in
                let scale = min(proxy.size.width / size.width, proxy.size.height / size.height)
                ShareCardView(
                    content: content, format: format, showMark: model.settings.showMarkOnShares,
                    assets: maker.current(options).style == .classic ? assets : ShareAssets(),
                    style: maker.current(options).style,
                    onTapMark: { setMark(!model.settings.showMarkOnShares) }
                )
                .scaleEffect(scale)
                .frame(width: size.width * scale, height: size.height * scale)
                .clipShape(.rect(cornerRadius: 14, style: .continuous))
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        } else {
            ProgressView()
        }
    }

    @ViewBuilder
    private var toggles: some View {
        if let name = model.settings.name, !name.isEmpty {
            Toggle(L10n.string("share.edit.name"), isOn: $options.showName)
        }
        if let facts = SharePlan.facts(of: recap, cardIndex: cardIndex), recap.number.flights > 0,
            !recap.number.usesWheelchair {
            Toggle(
                L10n.string("share.edit.flights"),
                isOn: Binding(get: { options.showsFlights(on: facts) }, set: { options.showFlights = $0 }))
        }
        // A day or week that is over always carries its date.
        if SharePlan.period(of: recap, today: model.today) != .past {
            Toggle(L10n.string("share.edit.date"), isOn: $options.showDate)
        }
        Toggle(
            L10n.string("share.edit.mark"),
            isOn: Binding(get: { model.settings.showMarkOnShares }, set: { setMark($0) }))
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            Button(L10n.string("share.action.save")) {
                run { await ShareActions.save(await onePicture()) }
            }
            .buttonStyle(.factumGlassSecondary)
            Button(L10n.string("share.action.share")) {
                run { await ShareActions.share(await onePicture()) }
            }
            .buttonStyle(.factumLime)
        }
        .padding(.horizontal, Metrics.buttonMargin)
        .padding(.vertical, 12)
        .disabled(isBusy || content == nil)
    }

    /// Choosing "My photo" opens the picker and leaves the designed format as it was.
    private var formatSelection: Binding<ShareFormat> {
        Binding(
            get: { options.format },
            set: { chosen in
                if chosen == .sticker { isPickingPhoto = true } else { options.format = chosen }
            })
    }

    private func setMark(_ isOn: Bool) {
        Task { await model.updateSettings { $0.showMarkOnShares = isOn } }
    }

    private func onePicture() async -> [ShareFiles.Picture] {
        await maker.picture(recap: recap, cardIndex: cardIndex, options: options).map { [$0] } ?? []
    }

    private func run(_ work: @escaping @MainActor () async -> ShareNotice?) {
        guard !isBusy else { return }
        isBusy = true
        Task {
            notice = await work()
            isBusy = false
        }
    }
}

/// Classic, Plain or Lime. The last two are Pro: choosing one without Pro opens the paywall and
/// leaves the style as it was.
struct ShareStylePicker: View {
    @Binding var style: ShareStyle

    @Environment(AppModel.self) private var model
    @State private var showsPaywall = false

    private var selection: Binding<ShareStyle> {
        Binding(
            get: { style },
            set: { chosen in
                if !chosen.needsPro || model.isAllowed(.extraShareStyles) {
                    style = chosen
                } else if model.shouldShowPaywall(.proFeature(.extraShareStyles)) {
                    showsPaywall = true
                }
            })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker(L10n.string("share.edit.style"), selection: selection) {
                Text(L10n.string("share.style.classic")).tag(ShareStyle.classic)
                Text(L10n.string("share.style.plain")).tag(ShareStyle.plain)
                Text(L10n.string("share.style.lime")).tag(ShareStyle.lime)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if !model.isAllowed(.extraShareStyles) {
                Text(L10n.string("share.style.pro"))
                    .font(.footnote)
                    .foregroundStyle(Color.factumTextSecondary)
            }
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallView().environment(model)
        }
    }
}
