import FactumCore
import FactumDesign
import SwiftUI

/// What the reveal shows: the first two cards of "Your day".
struct TodayRevealContent: Equatable {
    var recap: Recap
    /// "So far today", today, yesterday or an earlier day.
    var moment: RecapMoment

    var comparison: ComparisonResult? { recap.card(.forComparison)?.payload.comparisonResult }
    /// Which reveal this is, so the same one does not start twice.
    var key: String { "\(recap.id)|\(comparison?.comparisonID ?? "")" }

    @MainActor
    init(recap: Recap, model: AppModel) {
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        self.recap = recap
        moment = RecapStory.moment(
            of: recap, today: model.today, time: TimeOfDay(hour: now.hour ?? 0, minute: now.minute ?? 0),
            readyAt: model.settings.notificationTime, isExample: model.isExample)
    }
}

/// The words of the reveal. Cards 1 and 2 are written by the recap's own writer, so Today and the
/// story never say the same day two ways.
@MainActor
struct TodayCopy {
    let content: TodayRevealContent
    let model: AppModel

    private var writer: RecapWriter {
        let model = model
        return RecapWriter(
            recap: content.recap, settings: model.settings, calendar: model.calendar, moment: content.moment,
            row: { model.catalog.comparison(id: $0) }, sentence: { model.sentence(for: $0, voice: $1) })
    }

    private func page(_ kind: RecapCardKind) -> RecapPage? {
        RecapStory.pages(for: content.recap).first { $0.kind == kind }
    }

    private func words(_ kind: RecapCardKind) -> RecapWords? {
        page(kind).map { writer.words(for: $0) }
    }

    /// The photo and drawing of a card, the same as in the story.
    func scene(_ kind: RecapCardKind) -> RecapScene? {
        page(kind).map {
            RecapSceneBuilder(recap: content.recap, writer: writer, photos: model.photos, snapshot: nil).scene(for: $0)
        }
    }

    var number: RecapWords? { words(.yourNumber) }

    /// Nil when there is no comparison, or nothing true to say about it.
    var comparison: RecapWords? {
        words(.forComparison).flatMap { $0.headline.isEmpty ? nil : $0 }
    }

    /// The line above the comparison.
    var kicker: String? {
        content.comparison.flatMap {
            Awe.key(
                $0.verdict, metres: content.recap.number.metres, itemID: $0.comparisonID,
                day: content.recap.period.first.dayNumber)
        }.map { L10n.string($0) }
    }

    /// The line under the comparison once Today rests: "5.2 km on foot today."
    var restDetail: String {
        let distance = FactumFormat.distance(content.recap.number.metres, units: model.settings.units)
        let wheelchair = content.recap.number.usesWheelchair
        switch content.moment {
        case .soFar:
            return wheelchair
                ? L10n.string("today.rest.moved.sofar", distance)
                : L10n.string("today.rest.foot.sofar", distance)
        case .current:
            return wheelchair ? L10n.string("today.rest.moved", distance) : L10n.string("today.rest.foot", distance)
        case .yesterday, .earlier:
            let weekday = content.recap.period.first.startDate(timeZone: .current)
                .formatted(.dateTime.weekday(.wide))
            return wheelchair
                ? L10n.string("today.rest.moved.day", distance, weekday)
                : L10n.string("today.rest.foot.day", distance, weekday)
        }
    }
}

/// The photo and drawing behind the reveal and behind Today at rest.
struct TodayRevealBackdrop: View {
    let content: TodayRevealContent
    let frame: TodayRevealFrame
    @Environment(AppModel.self) private var model

    /// Room kept clear at the top for the header or the bar, and at the bottom for the words.
    private static let chromeBottom: CGFloat = 110
    private static let textShare: CGFloat = 0.36

    var body: some View {
        let copy = TodayCopy(content: content, model: model)
        let showsComparison = frame.phase != .number && content.comparison != nil
        ZStack {
            Color.factumInk
            if showsComparison, let scene = copy.scene(.forComparison) {
                layer(scene, drawn: frame.drawn, lit: frame.lit).transition(.opacity)
            } else if let scene = copy.scene(.yourNumber) {
                layer(scene, drawn: 1, lit: 1).transition(.opacity)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func layer(_ scene: RecapScene, drawn: Double, lit: Double) -> some View {
        GeometryReader { proxy in
            ZStack {
                RecapBackdropView(
                    kind: scene.backdrop, drawn: drawn, flash: frame.flash,
                    textTop: proxy.size.height * (1 - Self.textShare), chromeBottom: Self.chromeBottom
                )
                .compositingGroup()
                .factumReveal(progress: lit)
                VStack(spacing: 0) {
                    Color.clear.frame(height: Self.chromeBottom)
                    RecapFigureView(figure: scene.figure, drawn: drawn, flash: frame.flash)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Color.clear.frame(height: proxy.size.height * Self.textShare)
                }
                .opacity(lit)
            }
        }
        .ignoresSafeArea()
    }
}

/// The words of the reveal, set at the bottom of the space it is given.
struct TodayRevealText: View {
    let content: TodayRevealContent
    let frame: TodayRevealFrame
    @Environment(AppModel.self) private var model
    @FactumEffects private var effects

    var body: some View {
        let copy = TodayCopy(content: content, model: model)
        VStack(alignment: .leading, spacing: 0) {
            if frame.phase != .number, let words = copy.comparison {
                comparisonCard(words, route: copy.scene(.forComparison)?.route, restDetail: copy.restDetail)
                    .transition(.opacity)
            } else if let words = copy.number {
                numberCard(words).transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Metrics.textMargin)
        .padding(.trailing, Metrics.headlineTrailing)
    }

    /// Card 1: the number drawn huge, inside its own whole sentence.
    private func numberCard(_ words: RecapWords) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if let hero = words.hero {
                    if !hero.before.isEmpty {
                        LimeHeadline(hero.before, spec: .cardHeadline.sized(44))
                    }
                    counting(hero)
                        // The tail of a decimal comma hangs below the number.
                        .padding(.bottom, hero.decimals > 0 && Locale.current.decimalSeparator == "," ? 14 : 0)
                    if !hero.after.isEmpty {
                        LimeHeadline(hero.after, spec: .cardHeadline.sized(44))
                    }
                } else {
                    LimeHeadline(words.headline, spec: .cardHeadline.sized(44))
                }
            }
            // VoiceOver reads the sentence as it was written, not in the pieces it is drawn in.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: words.headline))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("today.headline")
            DetailText(words.detail ?? "")
                .accessibilityIdentifier("today.distance")
        }
    }

    private func counting(_ hero: RecapHero) -> some View {
        let decimals = hero.decimals
        return CountingNumber(value: hero.value, unit: hero.unit, spec: .heroDaily) { current in
            RecapHero.text(current, decimals: decimals)
        }
    }

    /// Card 2, and Today at rest. The landmark is lime during the reveal and white at rest, where
    /// lime belongs to the Go button. At rest the line under it is the day's distance.
    private func comparisonCard(
        _ words: RecapWords, route: (fraction: Double, start: String, end: String)?, restDetail: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let kicker = TodayCopy(content: content, model: model).kicker {
                AweLine(kicker)
            }
            LimeHeadline(words.headline, highlight: frame.phase == .comparison ? words.lime : nil, spec: .restHeadline)
                .accessibilityIdentifier("today.headline")
            if let route {
                TowardsLineView(fraction: route.fraction * frame.drawn, startLabel: route.start, endLabel: route.end)
                    .padding(.trailing, 12)
            }
            DetailText(frame.phase == .rest ? restDetail : words.detail ?? restDetail)
                .accessibilityIdentifier("today.distance")
        }
        .opacity(frame.landed ? 1 : 0)
        .offset(y: frame.landed || !effects.movesContent ? 0 : Motion.itemRise)
    }
}

/// The small line at the top of a card during the reveal, such as "For comparison".
struct TodayRevealHeader: View {
    let content: TodayRevealContent
    let frame: TodayRevealFrame
    @Environment(AppModel.self) private var model

    var body: some View {
        let copy = TodayCopy(content: content, model: model)
        let words = frame.phase == .number ? copy.number : copy.comparison
        Text(words?.header ?? "")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(Color.factumTextSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, Metrics.textMargin)
            .padding(.top, 16)
            .allowsHitTesting(false)
    }
}

/// The short line of awe above a result.
struct AweLine: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(.title2, design: .rounded).weight(.heavy))
            .foregroundStyle(Color.factumLime)
            .fixedSize(horizontal: false, vertical: true)
            // Long headlines push this line up into the bright part of some photos.
            .shadow(color: .black.opacity(0.8), radius: 6)
    }
}
