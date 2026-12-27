import FactumContent
import FactumCore
import FactumDesign
import SwiftUI
import WatchKit

/// Cards 1 and 2 of the day, then Go, one screen each, turned with the Digital Crown.
struct WatchTodayPages: View {
    @Binding var page: WatchPage
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var revealProgress = 0.0
    @State private var handoff: WatchHandoff?

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init(page: Binding<WatchPage>) {
        _page = page
    }

    /// "Connect Apple Health" instead of the cards, on the first launch.
    private var needsHealth: Bool { model.isReady && model.healthAccessRequestNeeded && !model.isExample }

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                if needsHealth {
                    WatchConnectPage()
                        .tag(WatchPage.number)
                } else {
                    WatchNumberPage()
                        .toolbar { shareButton }
                        .tag(WatchPage.number)
                    if model.todayState.comparison != nil {
                        WatchComparisonPage(progress: model.revealPending ? revealProgress : 1)
                            .toolbar { shareButton }
                            .tag(WatchPage.comparison)
                    }
                }
                WatchGoPage()
                    .tag(WatchPage.go)
            }
            .tabViewStyle(.verticalPage)
        }
        .sheet(item: $handoff) { WatchHandoffView(handoff: $0) }
        .task(id: comparisonOnScreen) { await showComparison() }
    }

    /// Hands the day to the iPhone, which makes and shares the picture.
    @ToolbarContentBuilder
    private var shareButton: some ToolbarContent {
        // The example day is not the person's to share.
        if let recap = model.todayState.recap, model.todayState.comparison != nil, !model.isExample {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    handoff = .recap(recap.period.first)
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(Text(L10n.string("watch.share.button")))
            }
        }
    }

    /// The comparison the person is looking at, or nil.
    private var comparisonOnScreen: String? {
        guard page == .comparison, scenePhase == .active else { return nil }
        return model.todayState.comparison?.comparisonID
    }

    /// The first look at a comparison is the reveal: the photo lights up, one soft tap.
    private func showComparison() async {
        guard comparisonOnScreen != nil, let recap = model.todayState.recap else { return }
        if model.revealPending {
            revealProgress = 0
            // Lets the dark state draw first.
            await Task.yield()
            withAnimation(.easeOut(duration: Motion.revealDuration)) { revealProgress = 1 }
            // Turned away before the light arrived: it plays again next time.
            do { try await Task.sleep(for: .seconds(Motion.revealDuration)) } catch { return }
            WKInterfaceDevice.current().play(.click)
            await model.markRevealed()
        } else {
            await model.markSeen(.forComparison, in: recap)
        }
        await model.markRecapOpened(recap)
    }
}

/// A card: text at the bottom over a full-screen photo, scrolling when large text needs it.
struct WatchCardScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 5) { content }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .bottomLeading)
                    .padding(.horizontal, 4)
            }
        }
    }
}

/// Card 1: your number.
struct WatchNumberPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        WatchCardScroll {
            // The numbers fade in over their placeholder. Stacked, so neither moves the other.
            ZStack(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 5) { content }
                    .id(isLoading)
                    .transition(.opacity)
            }
            .animation(Motion.fade, value: isLoading)
            if model.isExample, !model.options.isDemo {
                WatchConnectButton()
            }
        }
        .containerBackground(for: .tabView) {
            WatchBackdrop(photo: model.photo(role: "dailyNumber"))
        }
    }

    private var isLoading: Bool {
        if case .loading = model.todayState { true } else { false }
    }

    @ViewBuilder
    private var content: some View {
        switch model.todayState {
        case .loading:
            HeroNumber(FactumFormat.distance(0, units: model.settings.units), spec: .heroDaily.sized(52))
                .factumSkeleton(true)
        case .noData:
            LimeHeadline(L10n.string("watch.today.noData.title"), spec: .cardHeadline.sized(21))
            DetailText(L10n.string("watch.today.noData.detail"), size: 14)
        case .tooLittle(let snapshot):
            figures(Self.number(snapshot))
            DetailText(L10n.string("watch.today.tooLittle"), size: 14)
        case .paused(let snapshot):
            figures(Self.number(snapshot))
            DetailText(L10n.string("watch.today.paused"), size: 14)
        case .confirm(_, _, let metres):
            LimeHeadline(
                L10n.string("watch.today.confirm", FactumFormat.distance(metres, units: model.settings.units)),
                spec: .cardHeadline.sized(21))
            Button(L10n.string("watch.today.confirmYes")) {
                Task { _ = await model.confirmBigNumber(.day, containing: model.today) }
            }
            .buttonStyle(.factumLime)
        case .ready(let recap, _):
            figures(recap.number)
        }
    }

    private static func number(_ snapshot: ActivitySnapshot) -> NumberSummary {
        NumberSummary(
            metres: snapshot.headlineMetres, steps: snapshot.steps, flights: snapshot.flightsClimbed,
            wheelchairPushes: snapshot.wheelchairPushes, usesWheelchair: snapshot.usesWheelchair)
    }

    private func figures(_ number: NumberSummary) -> some View {
        let distance = FactumFormat.distance(number.metres, units: model.settings.units)
        return VStack(alignment: .leading, spacing: 3) {
            Text(model.isExample ? L10n.string("watch.today.example") : L10n.string("watch.today.sofar"))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.factumTextDetail)
            HeroNumber(distance, spec: .heroDaily.sized(52))
                .accessibilityLabel(Text(L10n.string("watch.today.a11y", distance)))
            ForEach(details(number), id: \.self) { line in
                Text(line)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.factumTextDetail)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Never "0 flights", and never steps for someone who uses a wheelchair.
    private func details(_ number: NumberSummary) -> [String] {
        if number.usesWheelchair {
            guard number.wheelchairPushes > 0 else { return [] }
            return [TextKey("watch.today.pushes", [.int(number.wheelchairPushes)]).resolved()]
        }
        // Said so that a long bike ride is not mistaken for "you moved 5 km".
        var lines = [L10n.string("watch.today.onFoot")]
        if number.steps > 0 { lines.append(TextKey("watch.today.steps", [.int(number.steps)]).resolved()) }
        if number.flights > 0 { lines.append(TextKey("watch.today.flights", [.int(number.flights)]).resolved()) }
        return lines
    }
}

/// Card 2: for comparison. The landmark lights up, with lime rings for laps.
struct WatchComparisonPage: View {
    /// 0...1 of the reveal.
    var progress: Double
    @Environment(AppModel.self) private var model

    var body: some View {
        WatchCardScroll {
            if let result = model.todayState.comparison, let sentence = model.sentence(for: result) {
                VStack(alignment: .leading, spacing: 6) {
                    LimeHeadline(sentence, spec: .cardHeadline.sized(22))
                    if let detail = detail(result.comparisonID) {
                        DetailText(detail, size: 13)
                    }
                    if model.isExample {
                        Text(L10n.string("watch.today.example"))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.factumTextDetail)
                    }
                }
                .opacity(progress)
                .accessibilityElement(children: .combine)
            }
        }
        .containerBackground(for: .tabView) { backdrop }
    }

    private func detail(_ comparisonID: String) -> String? {
        let key = ComparisonKeys.detail(comparisonID)
        let text = L10n.string(key)
        return text == key || text.isEmpty ? nil : text
    }

    private var backdrop: WatchBackdrop {
        guard let result = model.todayState.comparison else { return WatchBackdrop(reveal: progress) }
        var photo = model.item(result.comparisonID)?.photoID.flatMap { model.photos?.photo($0) }
        var rings: (geometry: HeroGeometry, laps: Double)?
        if let drawing = model.photos?.overlay(for: result.comparisonID), drawing.overlay.kind == .ring,
            let geometry = HeroGeometry.load(photoID: drawing.photo.id) {
            photo = drawing.photo
            rings = (geometry, WatchFigures.laps(result))
        }
        return WatchBackdrop(photo: photo, reveal: progress, solidFrom: 0.72, rings: rings)
    }
}
