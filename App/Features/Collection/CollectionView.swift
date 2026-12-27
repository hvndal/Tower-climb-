import FactumContent
import FactumCore
import FactumDesign
import SwiftUI

/// Everything the person has matched, newest first, one photo frame each. No locked frames and no
/// completion count: only what they have had.
struct CollectionView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @State private var recaps: [Recap] = []
    @State private var kind: String?
    @State private var showsSettings = false
    @State private var showsPaywall = false
    @Namespace private var zoom
    @FactumEffects private var effects

    private var items: [CollectionShelf.Item] {
        CollectionShelf.items(model.collection, recaps: recaps, catalog: model.catalog)
    }

    var body: some View {
        let all = items
        let kinds = CollectionShelf.kinds(in: all)
        // A kind that has gone (older entries hidden) stops filtering.
        let selected = kind.flatMap { kinds.contains($0) ? $0 : nil }
        NavigationStack {
            content(CollectionShelf.filtered(all, kind: selected))
                .background(Color.factumInk.ignoresSafeArea())
                .navigationTitle(L10n.string("tab.collection"))
                .toolbar {
                    if kinds.count > 1 {
                        ToolbarItem(placement: .topBarTrailing) { filterMenu(kinds, selected: selected) }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showsSettings = true
                        } label: {
                            Label(L10n.string("collection.settings"), systemImage: "gearshape")
                        }
                        .accessibilityIdentifier("settings.open")
                    }
                }
                .navigationDestination(for: UUID.self) { id in
                    if let item = items.first(where: { $0.id == id }) {
                        CollectionDetailView(item: item)
                            .navigationTransition(.zoom(sourceID: id, in: zoom))
                    }
                }
        }
        // Lime is for the person's own numbers and the Go button, not for this screen's controls.
        .tint(.factumTextPrimary)
        .factumHaptic(.selection, trigger: kind)
        .sheet(isPresented: $showsSettings) { SettingsView() }
        .sheet(isPresented: $showsPaywall) { PaywallView() }
        .task { await model.reloadCollection() }
        // Stored recaps hold the sentences the person was told.
        .task(id: model.collection) { recaps = await model.pastRecaps() }
    }

    @ViewBuilder
    private func content(_ shown: [CollectionShelf.Item]) -> some View {
        if shown.isEmpty, model.isReady {
            // Scrolls so that large text is never cut off.
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 24) {
                        Text(L10n.string("collection.empty"))
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.factumTextPrimary)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("collection.empty")
                        // Somewhere to go from an empty shelf.
                        Button(L10n.string("tab.go")) { router.selection = .go }
                            .buttonStyle(.factumGlassSecondary)
                        if model.lockedCollectionCount > 0 { olderNote }
                    }
                    .padding(.horizontal, Metrics.textMargin)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
            }
        } else {
            let moves = effects.movesContent
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(shown) { item in
                        NavigationLink(value: item.id) {
                            CollectionFrame(item: item)
                        }
                        .buttonStyle(FactumPressStyle())
                        .scrollTransition { [movesContent = effects.movesContent] card, phase in
                            card
                                .scaleEffect(movesContent && !phase.isIdentity ? 0.97 : 1)
                                .opacity(phase.isIdentity ? 1 : 0.6)
                        }
                        .matchedTransitionSource(id: item.id, in: zoom)
                        .accessibilityIdentifier("collection.item")
                    }
                    if model.lockedCollectionCount > 0 { olderNote.padding(.top, 8) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                // Filtering moves the cards to their new places.
                .animation(moves ? Motion.smooth : nil, value: shown.map(\.id))
            }
            // Reduce Motion: no card travels, the new list fades in where it is.
            .keyframeAnimator(initialValue: 1.0, trigger: shown.map(\.id)) { list, opacity in
                list.opacity(moves ? 1 : opacity)
            } keyframes: { _ in
                MoveKeyframe(0.0)
                LinearKeyframe(1.0, duration: Motion.reducedFade)
            }
        }
    }

    /// Older entries are hidden on the free plan, never deleted. One quiet line, no locked frames.
    private var olderNote: some View {
        VStack(spacing: 12) {
            Text(L10n.string("collection.older.note"))
                .font(.subheadline)
                .foregroundStyle(Color.factumTextSecondary)
                .multilineTextAlignment(.center)
            if model.shouldShowPaywall(.proFeature(.fullHistory)) {
                Button(L10n.string("collection.older.button")) { showsPaywall = true }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.factumTextPrimary)
                    .frame(minHeight: Metrics.minimumHitTarget)
            }
        }
        .padding(.horizontal, 12)
    }

    private func filterMenu(_ kinds: [String], selected: String?) -> some View {
        Menu {
            Picker(L10n.string("collection.filter"), selection: $kind) {
                Text(L10n.string("collection.filter.all")).tag(String?.none)
                ForEach(kinds, id: \.self) { name in
                    Text(L10n.string(CollectionShelf.kindKey(name))).tag(String?.some(name))
                }
            }
        } label: {
            Label(
                L10n.string("collection.filter"),
                systemImage: selected == nil
                    ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
        }
    }
}

/// One full width photo frame with the feat and when it happened.
struct CollectionFrame: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let item: CollectionShelf.Item

    var body: some View {
        let title = CollectionCopy.title(item, model: model)
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .factumType(.restHeadline.sized(24), for: title)
                .foregroundStyle(Color.factumTextPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(CollectionCopy.date(item.entry, timeZone: model.calendar.timeZone))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.factumTextDetail)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 240, alignment: .bottomLeading)
        .background {
            CollectionPhoto(photo: item.photoID.flatMap { model.photos?.photo($0) })
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: Color.factumInk.opacity(0), location: 0.35),
                            .init(color: Color.factumInk.opacity(0.92), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom)
                }
                // Large words cover the whole picture, bright sky included.
                .overlay(Color.factumInk.opacity(typeSize.isAccessibilitySize ? 0.5 : 0))
        }
        .clipShape(.rect(cornerRadius: 24, style: .continuous))
        .contentShape(.rect(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// The words of an entry, in the person's language and calendar.
@MainActor
enum CollectionCopy {
    static func title(_ item: CollectionShelf.Item, model: AppModel) -> String {
        switch item.words {
        case .sentence(let result):
            model.sentence(for: result) ?? name(item.entry.itemID)
        case .featName(let id):
            name(id)
        }
    }

    /// Feat names are written to sit inside a sentence; on their own they start with a capital.
    private static func name(_ featID: String) -> String {
        let text = L10n.string(FeatKeys.name(featID))
        return text.prefix(1).uppercased(with: .current) + text.dropFirst()
    }

    static func date(_ entry: CollectionEntry, timeZone: TimeZone) -> String {
        // Noon, so no time zone can move it to the day before.
        let date = entry.day.startDate(timeZone: timeZone).addingTimeInterval(43_200)
        var day = Date.FormatStyle.dateTime.day().month(.wide).year()
        day.timeZone = timeZone
        switch entry.window {
        case .day:
            return date.formatted(day)
        case .week:
            return L10n.string("collection.date.week", date.formatted(day))
        case .month:
            var month = Date.FormatStyle.dateTime.month(.wide).year()
            month.timeZone = timeZone
            return date.formatted(month)
        case .year:
            var year = Date.FormatStyle.dateTime.year()
            year.timeZone = timeZone
            return date.formatted(year)
        case .run:
            return L10n.string("collection.date.run", date.formatted(day))
        }
    }
}
