import FactumContent
import FactumCore
import FactumDesign
import FactumSystem
import SwiftUI

/// First launch: the welcome, the system Health sheet, the first reveal straight away, and only
/// then the question about notifications. "Not now" opens the labelled example day.
struct OnboardingView: View {
    private let onFinish: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FactumEffects private var effects

    @State private var clock = TodayRevealClock()
    /// Set once Health is connected and there is a day to reveal.
    @State private var reveal: TodayRevealContent? = nil
    @State private var revealedRecap: Recap? = nil
    @State private var revealDone = false
    @State private var isBusy = false
    @State private var choseExample = false
    @State private var cheers = 0
    @State private var failed = false
    /// Goes up with each failed attempt to connect.
    @State private var failures = 0

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        ZStack {
            Color.factumInk.ignoresSafeArea()
            if let reveal {
                firstReveal(reveal).transition(.opacity)
            } else {
                welcome.transition(.opacity)
            }
        }
        .animation(effects.movesContent ? Motion.smooth : Motion.reduced, value: reveal?.key)
        .factumHaptic(.settle, trigger: clock.settles)
        .factumHaptic(.success, trigger: clock.successes)
        .onChange(of: clock.successes) {
            FactumSound.reveal.play()
            cheers += 1
        }
        .overlay {
            if cheers > 0 {
                CelebrationOverlay()
                    .id(cheers)
            }
        }
    }

    // MARK: Welcome

    private var welcome: some View {
        ZStack {
            welcomePhoto
            BottomAlignedScroll {
                VStack(alignment: .leading, spacing: 0) {
                    FactumLogo()
                        .frame(height: 48)
                        .padding(.horizontal, Metrics.textMargin)
                        .padding(.top, 16)
                        .factumAppear(0)
                    Spacer(minLength: 24)
                    LimeHeadline(
                        L10n.string("onboarding.welcome.headline"),
                        highlight: L10n.string("onboarding.welcome.highlight"), spec: .restHeadline)
                        .padding(.leading, Metrics.textMargin)
                        .padding(.trailing, Metrics.headlineTrailing)
                        .factumAppear(1)
                    if failed {
                        DetailText(L10n.string("onboarding.connect.failed"), size: 15)
                            .padding(.horizontal, Metrics.textMargin)
                            .padding(.top, 14)
                            .transition(.opacity)
                    }
                    VStack(spacing: 12) {
                        Button {
                            connect()
                        } label: {
                            Text(L10n.string("onboarding.welcome.connect"))
                        }
                        .buttonStyle(.factumLime)
                        .factumBusy(isBusy && !choseExample)
                        .accessibilityIdentifier("onboarding.connect")
                        .factumShake(trigger: failures)
                        .factumHaptic(.error, trigger: failures)
                        Button {
                            notNow()
                        } label: {
                            Text(L10n.string("onboarding.welcome.notnow"))
                        }
                        .buttonStyle(.factumGlassSecondary)
                        .factumBusy(isBusy && choseExample)
                        .accessibilityIdentifier("onboarding.notNow")
                    }
                    .disabled(isBusy)
                    .padding(.horizontal, Metrics.buttonMargin)
                    .padding(.top, 36)
                    .padding(.bottom, 8)
                    .factumAppear(2)
                }
                .animation(Motion.fade, value: failed)
            }
        }
    }

    /// The stops of design/source/onboarding.html.
    private static var welcomeFade: [Gradient.Stop] {
        let shade = Color(TokenColor(hex: 0x00181E))
        return [
            Gradient.Stop(color: .factumDeepTeal, location: 0),
            Gradient.Stop(color: .factumDeepTeal, location: 0.06),
            Gradient.Stop(color: shade.opacity(0), location: 0.22),
            Gradient.Stop(color: shade.opacity(0), location: 0.44),
            Gradient.Stop(color: shade.opacity(0.94), location: 0.84),
            Gradient.Stop(color: shade, location: 1),
        ]
    }

    /// Version C of the design: the runner, shifted down under a deep teal top.
    private var welcomePhoto: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                Color.factumDeepTeal
                if let photo = RecapPhoto(model.photos?.roles["onboarding"].flatMap { model.photos?.photo($0) }) {
                    let frame = PhotoLayout.aspectFill(
                        image: photo.size, container: proxy.size, focalPoint: photo.info.focalPoint,
                        anchor: CGPoint(x: 0.5, y: 0.5))
                    Image(uiImage: photo.image)
                        .resizable()
                        .frame(width: frame.width, height: frame.height)
                        .factumDrift()
                        .offset(y: proxy.size.height * 52 / Metrics.artboardHeight)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                        .clipped()
                }
                LinearGradient(stops: Self.welcomeFade, startPoint: .top, endPoint: .bottom)
                if effects.increaseContrast {
                    Color.factumInk.opacity(0.25)
                }
            }
        }
        .factumGrain()
        // Photos are never mirrored.
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: The first reveal

    private func firstReveal(_ content: TodayRevealContent) -> some View {
        ZStack {
            TodayRevealBackdrop(content: content, frame: clock.frame)
            if clock.isPlaying {
                TodayRevealHeader(content: content, frame: clock.frame)
            }
            BottomAlignedScroll {
                VStack(alignment: .leading, spacing: 20) {
                    Spacer(minLength: 0)
                    TodayRevealText(content: content, frame: clock.frame)
                        .accessibilityElement(children: voiceOver ? .combine : .contain)
                    if revealDone {
                        afterReveal
                    }
                }
                .padding(.bottom, 8)
            }
            if clock.isPlaying {
                Button {
                    clock.advance()
                } label: {
                    Color.clear.contentShape(.rect)
                }
                .buttonStyle(.plain)
                .ignoresSafeArea()
                .accessibilityLabel(Text(L10n.string("today.reveal.skip")))
                .accessibilityIdentifier("today.reveal")
            }
        }
    }

    /// The question about notifications, only now that the person has seen what one would bring.
    private var afterReveal: some View {
        VStack(spacing: 16) {
            if model.notificationPermission == .notDetermined {
                DetailText(L10n.string("onboarding.notifications.body"), size: 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Metrics.textMargin - Metrics.buttonMargin)
            }
            Button {
                finishAfterReveal()
            } label: {
                Text(L10n.string("onboarding.continue"))
            }
            .buttonStyle(.factumLime)
            .factumBusy(isBusy)
            .disabled(isBusy)
            .accessibilityIdentifier("onboarding.continue")
        }
        .padding(.horizontal, Metrics.buttonMargin)
        .factumAppear()
    }

    // MARK: Actions

    private func connect() {
        isBusy = true
        failed = false
        Task {
            guard await model.connectHealth() else {
                failed = true
                failures += 1
                isBusy = false
                return
            }
            await showFirstReveal()
            isBusy = false
        }
    }

    /// Today, or when today is still empty the best recent day. With no day at all, straight in.
    private func showFirstReveal() async {
        guard let day = await model.firstRevealDay() else { return await finish() }
        var recap: Recap?
        if day == model.today {
            await model.loadToday()
            recap = model.todayState.recap
        } else {
            recap = await model.recap(.day, containing: day).recap
        }
        guard let recap else { return await finish() }
        let content = TodayRevealContent(recap: recap, model: model)
        revealedRecap = recap
        let verdict = content.comparison?.verdict.kind
        // The clock starts before the screen appears, so there is no flash of the finished frame.
        clock.play(
            TodayRevealClock.Plan(
                key: content.key, hasComparison: content.comparison != nil,
                reached: verdict != nil && verdict != .almost,
                automatic: !dynamicTypeSize.isAccessibilitySize, animates: effects.animatesDrawings)
        ) {
            revealEnded()
        }
        reveal = content
        if voiceOver { clock.finish() }
    }

    private func revealEnded() {
        revealDone = true
        Task {
            guard let recap = revealedRecap else { return }
            if recap.period.first == model.today {
                await model.markRevealed()
            } else {
                await model.markSeen(.forComparison, in: recap)
            }
        }
    }

    private func finishAfterReveal() {
        isBusy = true
        Task {
            if model.notificationPermission == .notDetermined {
                await model.requestNotificationPermission()
            }
            await finish()
        }
    }

    private func finish() async {
        await model.completeOnboarding()
        onFinish()
    }

    private func notNow() {
        choseExample = true
        isBusy = true
        Task {
            await model.showExampleDay()
            onFinish()
        }
    }
}

/// Content that sits at the bottom of the screen, and scrolls once large text no longer fits.
private struct BottomAlignedScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .bottomLeading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
    }
}
