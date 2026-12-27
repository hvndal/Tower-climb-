import FactumCore
import FactumDesign
import SwiftUI
import WidgetKit

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    private var placement: WidgetPlacement {
        switch family {
        case .systemSmall: .homeSmall
        case .accessoryCircular: .lockCircular
        case .accessoryRectangular: .lockRectangular
        case .accessoryInline: .lockInline
        default: .homeMedium
        }
    }

    var body: some View {
        let state = TodayWidgetState(
            content: entry.content, isPro: entry.isPro, placement: placement, isPreview: entry.isPreview)
        Group {
            switch placement {
            case .homeSmall: HomeTodayView(state: state, headlineSize: 17)
            case .homeMedium: HomeTodayView(state: state, headlineSize: 24)
            case .lockCircular: CircularTodayView(state: state)
            case .lockRectangular: RectangularTodayView(state: state)
            case .lockInline: InlineTodayView(state: state)
            }
        }
        // Widgets are still pictures: no shaders, glass or animation in any component.
        .environment(\.factumIsExport, true)
        // The system removes this in tinted and clear modes and on the Lock Screen.
        .containerBackground(for: .widget) {
            TodayBackground(photoID: state.photoID)
                .environment(\.factumIsExport, true)
        }
    }
}

// MARK: Home Screen

/// The mark at the top, one idea at the bottom, left aligned.
private struct HomeTodayView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let state: TodayWidgetState
    let headlineSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            mark
            Spacer(minLength: 0)
            if state.isExample {
                Text(L10n.string("widget.example"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.factumTextSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            message
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The lime tile in full colour. Tinted and clear modes would turn the tile into a plain white
    /// square, so they get the one colour runner.
    @ViewBuilder private var mark: some View {
        if renderingMode == .fullColor {
            ShareTile(side: 24)
        } else {
            FactumLogo(.oneColour)
                .frame(height: 20)
                .foregroundStyle(Color.factumTextPrimary)
                .widgetAccentable()
        }
    }

    @ViewBuilder private var message: some View {
        switch state.message {
        case .sentence(let sentence):
            if let distance = state.distance {
                Text(L10n.string("widget.today.distance", distance))
                    .rollingDigits()
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.factumLime)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .widgetAccentable()
            }
            LimeHeadline(sentence, spec: .cardHeadline.sized(headlineSize))
                .lineLimit(6)
                .layoutPriority(1)
        case .distance:
            if let distance = state.distance {
                HeroNumber(distance, spec: .heroDaily.sized(headlineSize * 2.6))
                    .widgetAccentable()
                Text(L10n.string("widget.today.under"))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.factumTextSecondary)
                    .lineLimit(1)
            }
        case .ready:
            note(L10n.string("widget.today.ready"))
        case .empty:
            note(L10n.string("widget.today.empty"))
        case .locked:
            Image(systemName: "lock.fill")
                .foregroundStyle(Color.factumTextSecondary)
                .accessibilityHidden(true)
            note(L10n.string("widget.locked"))
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.factumTextPrimary)
            .lineLimit(5)
            .minimumScaleFactor(0.7)
    }
}

// MARK: Lock Screen

private struct RectangularTodayView: View {
    let state: TodayWidgetState

    var body: some View {
        Text(text)
            .font(.headline)
            .lineLimit(3)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .privacySensitive()
    }

    private var text: String {
        switch state.message {
        case .sentence(let sentence): sentence
        case .distance: L10n.string("widget.today.distance", state.distance ?? "")
        case .ready: L10n.string("widget.today.ready")
        case .empty: L10n.string("widget.today.empty")
        case .locked: L10n.string("widget.locked")
        }
    }
}

/// The distance, or just the runner when there is none to show.
private struct CircularTodayView: View {
    let state: TodayWidgetState

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                if state.message == .locked {
                    Image(systemName: "lock.fill")
                        .accessibilityLabel(Text(L10n.string("widget.locked")))
                } else {
                    FactumLogo(.oneColour)
                        .frame(height: state.distance == nil ? 28 : 16)
                        .widgetAccentable()
                    if let distance = state.distance {
                        Text(distance)
                            .rollingDigits()
                            .font(.system(.headline, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .privacySensitive()
                    }
                }
            }
            .padding(4)
        }
    }
}

/// One line of text, so it holds the distance, never the whole sentence.
private struct InlineTodayView: View {
    let state: TodayWidgetState

    var body: some View {
        Label(text, systemImage: state.message == .locked ? "lock.fill" : "sun.max")
            .privacySensitive()
    }

    private var text: String {
        if state.message == .locked { return L10n.string("widget.locked.short") }
        if let distance = state.distance { return L10n.string("widget.today.distance", distance) }
        return state.message == .empty ? L10n.string("widget.today.empty.short") : L10n.string("widget.today.ready")
    }
}
