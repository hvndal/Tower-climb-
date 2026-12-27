// One card: the photo, the drawing and the words, and the "almost" gesture that joins them.

import FactumCore
import FactumDesign
import SwiftUI

/// Room taken by the story chrome and the home indicator.
struct RecapCardLayout: Equatable {
    var size: CGSize
    /// Bottom of the header and its buttons.
    var chromeBottom: CGFloat
    var bottomPadding: CGFloat
}

struct RecapCardView: View {
    let recap: Recap
    let page: RecapPage
    let words: RecapWords
    let scene: RecapScene
    let layout: RecapCardLayout
    let showsMark: Bool
    let toggleMark: () -> Void
    /// VoiceOver actions, and taps on the words at accessibility text sizes.
    let next: () -> Void
    let previous: () -> Void
    let close: () -> Void
    let focus: AccessibilityFocusState<String?>.Binding

    /// The camera has arrived.
    @State private var settled = false
    /// Drawings without the gesture grow once.
    @State private var grown = false
    @State private var textTop: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.locale) private var locale
    @FactumEffects private var effects

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init(
        recap: Recap, page: RecapPage, words: RecapWords, scene: RecapScene, layout: RecapCardLayout,
        showsMark: Bool, toggleMark: @escaping () -> Void, next: @escaping () -> Void,
        previous: @escaping () -> Void, close: @escaping () -> Void,
        focus: AccessibilityFocusState<String?>.Binding
    ) {
        self.recap = recap
        self.page = page
        self.words = words
        self.scene = scene
        self.layout = layout
        self.showsMark = showsMark
        self.toggleMark = toggleMark
        self.next = next
        self.previous = previous
        self.close = close
        self.focus = focus
    }

    private var isShare: Bool { page.kind == .share }

    var body: some View {
        if let target = scene.gestureTarget, !isShare {
            AlmostGestureView(gesture: AlmostGesture(target: target)) { drawn, landed, flash in
                content(drawn: drawn, landed: landed, flash: flash)
            }
        } else {
            content(drawn: isShare || !effects.animatesDrawings || grown ? 1 : 0, landed: true, flash: 0)
                .onAppear {
                    withAnimation(.easeOut(duration: Motion.countUpDuration)) { grown = true }
                }
        }
    }

    private func content(drawn: Double, landed: Bool, flash: Double) -> some View {
        let large = typeSize.isAccessibilitySize
        // VoiceOver never waits for the drawing, and at accessibility sizes there is none to wait for.
        let shown = landed || voiceOver || large
        return ZStack(alignment: .top) {
            RecapBackdropView(
                kind: scene.backdrop, drawn: drawn, flash: flash,
                textTop: textTop > 0 ? textTop : layout.size.height * 0.64, chromeBottom: layout.chromeBottom
            )
            // Cards join by moving the camera, not by sliding.
            .scaleEffect(settled || !effects.movesContent ? 1 : 1.07)
            .allowsHitTesting(false)
            if large {
                Color.factumInk.opacity(0.55).allowsHitTesting(false)
            }
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: layout.chromeBottom)
                    .allowsHitTesting(false)
                if large {
                    scrollingText(shown: shown)
                } else {
                    RecapFigureView(figure: scene.figure, drawn: drawn, flash: flash)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    text(shown: shown, drawn: drawn)
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.frame(in: .named("recapCard")).minY
                        } action: { top in
                            textTop = top
                        }
                }
                if isShare {
                    RecapShareBar(recap: recap)
                        .padding(.horizontal, 16)
                        .padding(.top, 20)
                }
            }
            .padding(.bottom, layout.bottomPadding)
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .coordinateSpace(.named("recapCard"))
        .onAppear {
            withAnimation(.easeOut(duration: 1.2)) { settled = true }
        }
    }

    /// At accessibility sizes the words scroll, and the drawing makes way for them.
    private func scrollingText(shown: Bool) -> some View {
        GeometryReader { proxy in
            ScrollView {
                text(shown: shown, drawn: 1)
                    .padding(.vertical, 12)
                    .frame(minHeight: proxy.size.height, alignment: .bottom)
                    // Tap the leading third to go back, anywhere else to go on. The row mirrors
                    // by itself in right to left languages.
                    .background {
                        HStack(spacing: 0) {
                            Color.clear
                                .contentShape(.rect)
                                .frame(width: proxy.size.width / 3)
                                .onTapGesture { previous() }
                            Color.clear
                                .contentShape(.rect)
                                .onTapGesture { next() }
                        }
                        .accessibilityHidden(true)
                    }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    // MARK: Words

    private func text(shown: Bool, drawn: Double) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sentence(drawn: drawn)
                // One sentence per card for VoiceOver.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: words.spoken))
                .accessibilityValue(Text(verbatim: scene.spokenValue ?? ""))
                .accessibilityIdentifier("recap.card.\(page.kind?.rawValue ?? "extra")")
                .accessibilityFocused(focus, equals: page.id)
                .accessibilityActions {
                    Button(L10n.string("recap.a11y.next")) { next() }
                    Button(L10n.string("recap.a11y.previous")) { previous() }
                }
                .accessibilityAction(.escape) { close() }
                .accessibilityScrollAction { edge in
                    if edge == .trailing { next() }
                    if edge == .leading { previous() }
                }
            if isShare { mark }
        }
        .padding(.leading, Metrics.textMargin)
        .padding(.trailing, Metrics.headlineTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Above the share bar the words can reach up into the drawing, so they bring their own shade.
        .background {
            if isShare {
                LinearGradient(
                    stops: [
                        .init(color: Color.factumInk.opacity(0), location: 0),
                        .init(color: Color.factumInk.opacity(0.75), location: 0.3),
                        .init(color: Color.factumInk.opacity(0.75), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom)
                .padding(.top, -48)
                .allowsHitTesting(false)
            }
        }
        .opacity(shown ? 1 : 0)
        .offset(y: shown || !effects.movesContent ? 0 : Motion.itemRise)
    }

    /// Above the comparison, on its own card and on the one to share.
    private var kicker: String? {
        guard page.kind == .forComparison || page.kind == .share,
            let result = recap.card(.forComparison)?.payload.comparisonResult
        else { return nil }
        return Awe.key(
            result.verdict, metres: recap.number.metres, itemID: result.comparisonID,
            day: recap.period.first.dayNumber
        ).map { L10n.string($0) }
    }

    private func sentence(drawn: Double) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let kicker { AweLine(kicker) }
            if let hero = words.hero {
                number(hero)
            } else {
                LimeHeadline(words.headline, highlight: words.lime, spec: isShare ? .shareHeadline : .cardHeadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let route = scene.route {
                TowardsLineView(fraction: route.fraction * drawn, startLabel: route.start, endLabel: route.end)
                    .padding(.trailing, 12)
            }
            if let detail = words.detail {
                DetailText(detail, size: isShare ? 16 : 18)
                    .padding(.trailing, Metrics.detailTrailing - Metrics.headlineTrailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let footnote = words.footnote {
                DetailText(footnote, size: 13)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !words.totals.isEmpty { totals }
        }
        .allowsHitTesting(false)
    }

    /// "Alex, you moved", the number huge, and "today." Long names shrink, never cut off.
    private func number(_ hero: RecapHero) -> some View {
        let spec = TypeSpec.cardHeadline.sized(44)
        let decimals = hero.decimals
        // The counting closure is Sendable, so it takes copies.
        let language = locale
        return VStack(alignment: .leading, spacing: 8) {
            if !hero.before.isEmpty {
                LimeHeadline(hero.before, spec: spec)
                    .lineLimit(4)
                    .minimumScaleFactor(0.4)
            }
            CountingNumber(
                value: hero.value, unit: hero.unit, spec: recap.type == .day ? .heroDaily : .heroWeekly
            ) { current in
                RecapHero.text(current, decimals: decimals, locale: language)
            }
            // The tail of a decimal comma hangs below the number.
            .padding(.bottom, decimals > 0 && locale.decimalSeparator == "," ? 14 : 0)
            if !hero.after.isEmpty {
                LimeHeadline(hero.after, spec: spec)
                    .lineLimit(4)
                    .minimumScaleFactor(0.4)
            }
        }
    }

    /// The three small totals of the weekly share card.
    private var totals: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 30))
        return layout {
            ForEach(words.totals, id: \.self) { total in
                VStack(alignment: .leading, spacing: 2) {
                    Text(total.value)
                        .font(.title3.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(Color.factumTextPrimary)
                    Text(total.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.factumTextSecondary)
                }
            }
        }
    }

    /// The mark under the text. Tapping it hides or shows it on the shared picture.
    private var mark: some View {
        Button {
            toggleMark()
        } label: {
            ShareMark(fontSize: 19)
                .opacity(showsMark ? 1 : 0.28)
                .frame(minHeight: Metrics.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "Factum"))
        .accessibilityHint(Text(showsMark
            ? L10n.string("recap.share.mark.hide")
            : L10n.string("recap.share.mark.show")))
        .accessibilityIdentifier("recap.mark")
    }
}
