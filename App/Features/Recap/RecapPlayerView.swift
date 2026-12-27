// "Your day", "Your week" and "Your month" as full screen stories (recap brief, sections 3, 4 and 6).
// Tap to move, hold to pause, swipe down to close. The last card never moves by itself.

import FactumCore
import FactumDesign
import FactumSystem
import Observation
import SwiftUI

struct RecapPlayerView: View {
    private enum Stage: Equatable {
        case opening, name, story
    }

    private struct TimerKey: Equatable {
        var page: String
        var runs: Bool
    }

    /// The recap the screen was opened with.
    private let original: Recap

    /// A newer version: the running period read again, a confirmed number or late data.
    @State private var replacement: Recap?
    @State private var stage = Stage.opening
    @State private var index = 0
    /// Cards the person turned themselves, for the tap under the finger.
    @State private var turns = 0
    @State private var clock = RecapClock()
    /// For the charts, which need more than the stored recap holds.
    @State private var snapshot: ActivitySnapshot?
    @State private var firstDays: Int?
    @State private var hasUpdate = false
    @State private var isSharing = false
    /// The last card was reached: a finished recap.
    @State private var reachedEnd = false
    @State private var pressStart: Date?
    @GestureState private var isPressing = false
    @GestureState private var pull: CGFloat = 0
    @AccessibilityFocusState private var focusedPage: String?

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.locale) private var locale
    @FactumEffects private var effects

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init(recap: Recap) {
        original = recap
    }

    private var recap: Recap { replacement ?? original }
    private var pages: [RecapPage] { RecapStory.pages(for: recap) }
    private var isConfirming: Bool { RecapStory.needsConfirmation(recap) }

    private var page: RecapPage? {
        let pages = pages
        return pages.isEmpty ? nil : pages[min(max(index, 0), pages.count - 1)]
    }

    /// The story moves on by itself only while nothing holds it: never with VoiceOver, Switch
    /// Control or accessibility text sizes, and never past the last card.
    private var runsByItself: Bool {
        stage == .story && !isConfirming && !isPressing && !isSharing && scenePhase == .active
            && !voiceOver && !switchControl && !typeSize.isAccessibilitySize
            && index < pages.count - 1 && !Self.holdsStories
    }

    /// UI tests stop the cards from advancing, so that each screenshot shows the card it names.
    private static let holdsStories = ProcessInfo.processInfo.arguments.contains("-factum.holdStories")

    var body: some View {
        GeometryReader { safe in
            ZStack {
                Color.factumInk.ignoresSafeArea()
                switch stage {
                case .opening:
                    EmptyView()
                case .name:
                    RecapNameView(done: saveName, close: { dismiss() })
                case .story:
                    story(insets: safe.safeAreaInsets)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task { await open() }
        .onDisappear {
            if reachedEnd { model.recordWin("recap:\(recap.id)") }
            model.reviewMomentPassed()
        }
        .task(id: "\(stage)|\(page?.id ?? "")") { await arrived() }
        .task(id: TimerKey(page: page?.id ?? "", runs: runsByItself)) { await runTimer() }
        .factumHaptic(.selection, trigger: turns)
        .onChange(of: isPressing) { _, pressing in
            // Also when the system takes the touch away.
            if !pressing { pressStart = nil }
        }
    }

    // MARK: Story

    private func makeWriter() -> RecapWriter {
        let model = model
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let moment = RecapStory.moment(
            of: recap, today: model.today, time: TimeOfDay(hour: now.hour ?? 0, minute: now.minute ?? 0),
            readyAt: model.settings.notificationTime, isExample: model.isExample)
        return RecapWriter(
            recap: recap, settings: model.settings, calendar: model.calendar, moment: moment,
            row: { model.catalog.comparison(id: $0) },
            sentence: { model.sentence(for: $0, voice: $1) },
            firstDays: firstDays, locale: locale)
    }

    private func scene(for page: RecapPage, writer: RecapWriter) -> RecapScene {
        RecapSceneBuilder(recap: recap, writer: writer, photos: model.photos, snapshot: snapshot).scene(for: page)
    }

    private func story(insets: EdgeInsets) -> some View {
        GeometryReader { full in
            let layout = RecapCardLayout(
                size: full.size, chromeBottom: insets.top + 64,
                // The share bar sits lower than the text of the other cards.
                bottomPadding: page?.kind == .share
                    ? max(insets.bottom - 8, 16) : max(insets.bottom, 16) + 24)
            ZStack(alignment: .top) {
                touchLayer(width: full.size.width)
                if isConfirming {
                    confirmation(layout: layout)
                } else if let page {
                    let writer = makeWriter()
                    RecapCardView(
                        recap: recap, page: page, words: writer.words(for: page),
                        scene: scene(for: page, writer: writer), layout: layout,
                        showsMark: model.settings.showMarkOnShares, toggleMark: toggleMark,
                        next: next, previous: previous, close: { dismiss() }, focus: $focusedPage
                    )
                    .id(page.id)
                    .transition(.opacity)
                }
                chrome(top: insets.top)
            }
        }
        .ignoresSafeArea()
        .offset(y: pull)
        .scaleEffect(effects.movesContent ? 1 - min(pull, 300) / 3000 : 1)
        // A pull that was let go springs back instead of jumping.
        .animation(effects.movesContent ? Motion.snappy : Motion.reduced, value: pull == 0)
    }

    /// Everything that is not a button: tap, hold and swipe.
    private func touchLayer(width: CGFloat) -> some View {
        let rightToLeft = layoutDirection == .rightToLeft
        return Color.clear
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isPressing) { _, pressing, _ in pressing = true }
                    .updating($pull) { value, pull, _ in
                        let down = value.translation.height
                        if down > abs(value.translation.width) { pull = max(0, down) }
                    }
                    .onChanged { value in
                        if pressStart == nil { pressStart = value.time }
                    }
                    .onEnded { value in
                        let held = value.time.timeIntervalSince(pressStart ?? value.time)
                        pressStart = nil
                        let touch = RecapStory.touch(
                            x: value.startLocation.x, width: width, dx: value.translation.width,
                            dy: value.translation.height, held: held, rightToLeft: rightToLeft)
                        switch touch {
                        case .next: next()
                        case .previous: previous()
                        case .close: dismiss()
                        case .resume: break
                        }
                    }
            )
            // Screen coordinates, so left and right are what the finger touched.
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
    }

    /// The progress line, the small header, share and close.
    private func chrome(top: CGFloat) -> some View {
        let page = page
        return VStack(alignment: .leading, spacing: 0) {
            if !isConfirming {
                RecapProgress(clock: clock, count: pages.count, index: index)
                    .padding(.horizontal, Metrics.storyBarInset)
            }
            HStack(spacing: 0) {
                if !isConfirming, let page {
                    Text(makeWriter().words(for: page).header)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.factumTextSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .allowsHitTesting(false)
                }
                Spacer(minLength: 8)
                if !isConfirming, let page, page.hasShareButton, let cardIndex = page.cardIndex {
                    RecapCardShareButton(recap: recap, cardIndex: cardIndex, onSharingChange: { isSharing = $0 })
                        .id(page.id)
                }
                GlassCircleButton(systemImage: "xmark", label: L10n.string("recap.a11y.close")) { dismiss() }
                    .accessibilityIdentifier("recap.close")
            }
            .padding(.leading, Metrics.textMargin)
            .padding(.trailing, 16)
            .padding(.top, 8)
            if hasUpdate, !isConfirming {
                Button {
                    Task { await showUpdate() }
                } label: {
                    Text(L10n.string("recap.updated"))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.factumTextPrimary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .factumGlass(in: Capsule())
                        .frame(minHeight: Metrics.minimumHitTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(FactumPressStyle())
                .padding(.leading, Metrics.textMargin)
                .accessibilityIdentifier("recap.updated")
                .transition(.opacity)
            }
        }
        .animation(Motion.fade, value: hasUpdate)
        .padding(.top, top + 2)
    }

    /// "That's a big one. Is 160 km right?" No comparison until the person says so.
    private func confirmation(layout: RecapCardLayout) -> some View {
        ZStack(alignment: .bottom) {
            FactumGradientBackdrop().allowsHitTesting(false)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    LimeHeadline(L10n.string(
                        "recap.confirm.title",
                        FactumFormat.distance(recap.number.metres, units: model.settings.units, locale: locale)))
                        .padding(.bottom, 12)
                    Button(L10n.string("recap.confirm.yes")) {
                        Task { await confirmNumber() }
                    }
                    .buttonStyle(.factumLime)
                    Button(L10n.string("recap.confirm.no")) { dismiss() }
                        .buttonStyle(.factumGlassSecondary)
                }
                .padding(.horizontal, Metrics.buttonMargin)
                .padding(.top, layout.chromeBottom)
            }
            .defaultScrollAnchor(.bottom)
            .scrollBounceBehavior(.basedOnSize)
            .padding(.bottom, layout.bottomPadding)
        }
        .frame(width: layout.size.width, height: layout.size.height)
    }

    // MARK: Moving

    private func go(to target: Int) {
        clock.reset()
        isSharing = false
        withAnimation(effects.movesContent ? Motion.snappy : Motion.reduced) {
            index = target
        }
    }

    private func next() {
        turns += 1
        advance()
    }

    private func advance() {
        if index < pages.count - 1 { go(to: index + 1) }
    }

    private func previous() {
        turns += 1
        if index > 0 { go(to: index - 1) } else { clock.reset() }
    }

    private func runTimer() async {
        guard runsByItself, let page else { return }
        let writer = makeWriter()
        let duration = RecapStory.duration(
            characters: writer.words(for: page).spoken.count,
            gesture: page.kind != .share && effects.animatesDrawings
                && scene(for: page, writer: writer).gestureTarget != nil)
        var last = ContinuousClock.now
        while clock.elapsed < duration {
            do { try await Task.sleep(for: .milliseconds(30)) } catch { return }
            let now = ContinuousClock.now
            clock.advance(by: (now - last) / .seconds(1), of: duration)
            last = now
        }
        advance()
    }

    // MARK: Model

    private func open() async {
        await model.markRecapOpened(original)
        // Asked once, inside the first recap. The example day is nobody's.
        if stage == .opening {
            stage = !model.settings.nameAsked && !model.isExample ? .name : .story
        }
        await refresh()
    }

    /// A running period is worked out again at each open; a finished one is stored for good.
    private func refresh() async {
        if !RecapStory.needsConfirmation(original) {
            switch await model.recap(original.type, containing: original.period.first) {
            case .recap(let fresh, let newerData):
                if fresh.id == original.id {
                    replacement = fresh
                    hasUpdate = newerData
                }
            case .needsConfirmation(let fresh, _):
                if fresh.id == original.id { replacement = fresh }
            case .unavailable, .paused, .locked:
                break
            }
        }
        // A newer version may have fewer cards.
        index = min(index, max(pages.count - 1, 0))
        await readDetails()
    }

    private func readDetails() async {
        snapshot = await model.snapshot(for: recap.period)
        guard recap.type == .week, let snapshot else { return }
        let week = recap.period.first
        let hadOne = await model.pastRecaps().contains { $0.type == .week && $0.period.first < week }
        let days = RecapAssembler.daysWithData(snapshot)
        // "Your first 4 days: 18 km on foot." Nothing is extrapolated.
        firstDays = !hadOne && days > 0 && days < recap.period.dayCount ? days : nil
    }

    /// A card is on screen: its landmark now belongs to the Collection.
    private func arrived() async {
        guard stage == .story, !isConfirming, let page else { return }
        let shown = recap
        if index >= pages.count - 1 { reachedEnd = true }
        if voiceOver {
            // After the new card is in place.
            try? await Task.sleep(for: .milliseconds(150))
            focusedPage = page.id
        }
        if case .activity(let result) = page.content {
            await model.markSeen(result, in: shown)
        } else if let kind = page.kind {
            await model.markSeen(kind, in: shown)
        }
    }

    private func saveName(_ name: String?) {
        withAnimation(effects.movesContent ? Motion.smooth : Motion.reduced) { stage = .story }
        Task {
            await model.updateSettings {
                $0.name = name
                $0.nameAsked = true
            }
        }
    }

    private func toggleMark() {
        Task { await model.updateSettings { $0.showMarkOnShares.toggle() } }
    }

    private func confirmNumber() async {
        let outcome = await model.confirmBigNumber(recap.type, containing: recap.period.first)
        guard let confirmed = outcome.recap else { return }
        replacement = confirmed
        go(to: 0)
        await readDetails()
    }

    private func showUpdate() async {
        guard let updated = await model.updatedRecap(recap) else { return }
        replacement = updated
        hasUpdate = false
        go(to: 0)
        await readDetails()
    }
}

/// How far the card on screen has run. Only the progress line watches it.
@MainActor @Observable
final class RecapClock {
    private(set) var progress = 0.0
    @ObservationIgnored private(set) var elapsed = 0.0

    func advance(by seconds: Double, of duration: Double) {
        elapsed += seconds
        progress = duration > 0 ? min(1, elapsed / duration) : 1
    }

    func reset() {
        elapsed = 0
        progress = 0
    }
}

private struct RecapProgress: View {
    let clock: RecapClock
    let count: Int
    let index: Int

    var body: some View {
        StoryProgressBar(
            count: count, index: index,
            // The last card waits, so its line is simply full.
            progress: index >= count - 1 ? 1 : clock.progress,
            accessibilityText: L10n.string("recap.a11y.position", Int64(index + 1), Int64(count)))
            // Fills in between the timer's 30 ms steps. A new card starts at once.
            .animation(clock.progress > 0 ? .linear(duration: 0.03) : nil, value: clock.progress)
    }
}
