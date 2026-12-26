#if os(iOS) || os(watchOS)
import SwiftUI

/// The supplied artwork, from Shared/Resources/Assets.xcassets (in every target's bundle).
/// Never redrawn, recolored, stretched or mirrored: the runner always faces right.
public struct FactumLogo: View {
    public enum Style: Hashable, Sendable {
        /// Runner and "Factum" for dark photos and ink.
        case onDark
        /// Runner and "Factum" for lime backgrounds.
        case onLime
        /// Runner with its shadows, no name.
        case markOnDark
        case markOnLime
        /// Template image for widgets, lock screen, complications and Siri snippets.
        /// Tinted with the current foreground style.
        case oneColour

        var asset: String {
            switch self {
            case .onDark: "FactumLogoOnDark"
            case .onLime: "FactumLogoOnLime"
            case .markOnDark: "FactumMarkOnDark"
            case .markOnLime: "FactumMarkOnLime"
            case .oneColour: "FactumLogoOneColour"
            }
        }
    }

    private let style: Style
    private let decorative: Bool

    /// Set `decorative` when the name is already written next to it.
    public init(_ style: Style = .onDark, decorative: Bool = false) {
        self.style = style
        self.decorative = decorative
    }

    public var body: some View {
        // Keep clear space around it at least as tall as the "a" of the wordmark.
        if decorative {
            Image(decorative: style.asset).resizable().scaledToFit()
        } else {
            Image(style.asset, label: Text(verbatim: "Factum")).resizable().scaledToFit()
        }
    }
}

/// The lime tile with the runner. Used wherever the logo is under 44 pt.
public struct ShareTile: View {
    private let side: CGFloat
    /// Corner radius of the tile artwork, as a share of its side.
    private let cornerShare: CGFloat = 236.0 / 1024.0

    public init(side: CGFloat) {
        self.side = side
    }

    public var body: some View {
        Image(decorative: "FactumShareMark")
            .resizable()
            .frame(width: side, height: side)
            .clipShape(.rect(cornerRadius: side * cornerShare))
    }
}

/// Tile plus "Factum" in white: the mark on recap and share cards.
public struct ShareMark: View {
    private let fontSize: CGFloat
    private let showsName: Bool

    public init(fontSize: CGFloat = 19, showsName: Bool = true) {
        self.fontSize = fontSize
        self.showsName = showsName
    }

    public var body: some View {
        HStack(spacing: fontSize * 0.37) {
            ShareTile(side: fontSize * 1.75)
            if showsName {
                Text(verbatim: "Factum")
                    .font(.factum(.wordmark, size: fontSize))
                    .tracking(fontSize * CGFloat(TypeSpec.wordmark.tracking))
                    .foregroundStyle(Color.factumTextPrimary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        // A lockup of artwork and the brand name: same order in every language.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Factum"))
    }
}

#Preview("Logo") {
    VStack(spacing: 24) {
        FactumLogo(.onDark).frame(width: 280)
        FactumLogo(.onLime).frame(width: 280).padding().background(Color.factumLime)
        FactumLogo(.oneColour).frame(width: 90).foregroundStyle(.white)
        ShareMark()
    }
    .padding(32)
    .background(Color.factumInk)
}
#endif
