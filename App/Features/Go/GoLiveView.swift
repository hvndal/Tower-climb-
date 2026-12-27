import FactumCore
import FactumDesign
import FactumRun
import FactumSystem
import MapKit
import SwiftUI
import UIKit

/// The run: a huge distance while cruising, a countdown in the last 300 m, and the hit.
struct GoLiveView: View {
    let state: RunState
    let celebration: GoCelebration?

    @Environment(AppModel.self) private var model
    @Environment(\.goMinimize) private var minimize
    @Environment(\.openURL) private var openURL
    @FactumEffects private var effects
    @State private var showsMap = false
    @State private var camera: MapCameraPosition = .automatic
    @State private var confirmsDiscard = false

    // Written out: with Xcode 27's @State macro the memberwise initializer may not be synthesized.
    init(state: RunState, celebration: GoCelebration?) {
        self.state = state
        self.celebration = celebration
    }

    private var units: UnitsPreference { model.settings.units }
    private var isPaused: Bool { state.phase == .paused }
    private var isSoClose: Bool { GoLogic.isSoClose(remaining: state.remainingMetres) }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                topControls
                notices
                Spacer(minLength: 12)
                Group {
                    if let celebration {
                        hitBlock(celebration).transition(Self.takeTurns)
                    } else {
                        numberBlock.transition(Self.takeTurns)
                    }
                }
                .padding(.horizontal, 20)
                GoLiveBar(
                    state: state, units: units,
                    pause: { Task { await model.run.pause() } },
                    resume: { Task { await model.run.resume() } },
                    end: { Task { await model.run.end() } }
                )
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 6)
            }
        }
        .overlay {
            if let celebration {
                CelebrationOverlay()
                    .id(celebration)
            }
        }
        // The numbers are already huge; this keeps them on screen at the largest sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    // MARK: Behind the numbers

    @ViewBuilder private var backdrop: some View {
        if showsMap, !model.run.route.isEmpty {
            Map(position: $camera, interactionModes: [.pan, .zoom]) {
                RouteLine(model.run.route)
                ForEach(state.hits, id: \.featID) { hit in
                    if let location = hit.location {
                        RoutePin(
                            location, label: GoText.standaloneName(hit.featID),
                            isNewest: hit.featID == state.hits.last?.featID,
                            photo: model.goPhoto(featID: hit.featID)?.image)
                    }
                }
            }
            .factumMapStyle()
            .overlay { MapInkShade() }
            .ignoresSafeArea()
            .transition(.opacity)
        } else {
            photos
                .transition(.opacity)
        }
    }

    private var photos: some View {
        let closeness = celebration == nil ? GoLogic.closeness(remaining: state.remainingMetres) : 0
        let blur = GoLogic.speedBlur(
            secondsPerKilometre: state.secondsPerKilometre, remaining: state.remainingMetres, isPaused: isPaused)
        return ZStack {
            GoPhotoLayer(photo: model.goRunnerPhoto, speed: celebration == nil ? blur : 0)
            // The next landmark starts to show through the dark.
            if closeness > 0, let next = state.next, let photo = model.goPhoto(featID: next.featID) {
                GoPhotoLayer(photo: photo)
                    .opacity(closeness * 0.6)
                    .transition(.opacity)
            }
            if let celebration {
                GoHitBackdrop(photo: model.goPhoto(featID: celebration.featID))
                    .id(celebration)
                    .transition(.opacity)
            }
        }
        .animation(.linear(duration: 1), value: closeness)
    }

    // MARK: Top

    private var topControls: some View {
        HStack(spacing: 8) {
            if let minimize {
                GlassCircleButton(systemImage: "chevron.down", label: L10n.string("go.live.minimize")) { minimize() }
            }
            Spacer()
            if !model.run.route.isEmpty {
                GlassCircleButton(
                    systemImage: showsMap ? "photo" : "map",
                    label: L10n.string(showsMap ? "go.live.map.hide" : "go.live.map.show")
                ) {
                    camera = .automatic
                    withAnimation(Motion.smooth) { showsMap.toggle() }
                }
            }
            if isPaused {
                GlassCircleButton(systemImage: "trash", label: L10n.string("go.discard")) { confirmsDiscard = true }
                    .confirmationDialog(
                        Text(L10n.string("go.discard.title")), isPresented: $confirmsDiscard, titleVisibility: .visible
                    ) {
                        Button(L10n.string("go.discard"), role: .destructive) {
                            Task {
                                await model.run.discard()
                                // A discard sends no run event, so the Live Activity is ended here.
                                await RunLiveActivityController.endAll()
                            }
                        }
                        Button(L10n.string("go.discard.keep"), role: .cancel) {}
                    } message: {
                        Text(L10n.string("go.discard.message"))
                    }
            }
        }
        .padding(.horizontal, Metrics.buttonMargin - 4)
        .padding(.top, 4)
    }

    private struct Notice: Identifiable {
        var id: String
        var opensSettings: Bool
    }

    private var currentNotices: [Notice] {
        guard state.phase == .running || state.phase == .paused else { return [] }
        var result: [Notice] = []
        if model.run.isPreciseLocationOff {
            result.append(Notice(id: "go.live.precise", opensSettings: true))
        } else if !state.usesGPS {
            let allowed = model.run.locationAuthorization.allowsUpdates
            result.append(Notice(id: allowed ? "go.live.noGPS" : "go.live.locationOff", opensSettings: !allowed))
        }
        if !model.run.isWorkoutRecording {
            result.append(Notice(id: "go.live.notSaved", opensSettings: false))
        }
        return result
    }

    private var notices: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(currentNotices) { notice in
                Group {
                    if notice.opensSettings {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        } label: {
                            noticeLabel(L10n.string(notice.id), systemImage: "location.slash")
                        }
                        .buttonStyle(FactumPressStyle())
                        .accessibilityHint(Text(L10n.string("go.location.openSettings")))
                    } else {
                        noticeLabel(L10n.string(notice.id), systemImage: "info.circle")
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metrics.buttonMargin - 4)
        .padding(.top, 8)
        .animation(Motion.fade, value: currentNotices.map(\.id))
    }

    private func noticeLabel(_ text: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
            Text(text)
                .multilineTextAlignment(.leading)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Color.factumTextPrimary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.minimumHitTarget)
        .factumGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous), interactive: false)
    }

    // MARK: The number

    /// The one leaving is gone before the next shows, so two sets of words never lie on each other.
    private static let takeTurns = AnyTransition.asymmetric(
        insertion: .opacity.animation(Motion.fade.delay(Motion.fadeDuration)),
        removal: .opacity.animation(Motion.fade))

    private var numberBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isPaused {
                DetailText(L10n.string("go.paused"))
                    .padding(.horizontal, 8)
                    .transition(.opacity)
            }
            // The huge number flips from distance run to distance left.
            ZStack(alignment: .bottomLeading) {
                if isSoClose {
                    countdown.transition(flip)
                } else {
                    distance.transition(flip)
                }
            }
            // The tail of a decimal comma hangs below the number.
            .padding(.bottom, Locale.current.decimalSeparator == "," ? 14 : 0)
            .frame(maxWidth: .infinity, alignment: .leading)

            Group {
                if let next = state.next {
                    if isSoClose {
                        LimeHeadline(
                            L10n.string("go.soClose.to", GoText.name(next.featID)),
                            highlight: GoText.highlight(next.featID), spec: .goalLine)
                    } else {
                        DetailText(GoText.next(next.featID, inMetres: next.metres - state.metres, units: units))
                    }
                    GoProgressLine(fraction: state.progressToNext)
                        .padding(.top, 8)
                } else {
                    DetailText(L10n.string("go.chain.done"))
                }
            }
            .padding(.horizontal, 8)
        }
        // On the whole block, so the number and the lines under it move together and never overlap.
        .animation(effects.movesContent ? Motion.smooth : Motion.reduced, value: isSoClose)
        .animation(Motion.fade, value: isPaused)
    }

    private var distance: some View {
        let parts = GoLogic.split(quantity: FactumFormat.distance(state.metres, units: units))
        return HeroNumber(parts.number, unit: parts.unit, spec: .heroLive)
            .accessibilityIdentifier("go.distance")
    }

    private var countdown: some View {
        let remaining = state.remainingMetres ?? 0
        let text = FactumFormat.countdown(remaining, units: units)
        let parts = GoLogic.split(quantity: text)
        return HeroNumber(parts.number, unit: parts.unit, spec: .heroLive, countsDown: true)
            .accessibilityLabel(Text(FactumFormat.countdown(remaining, units: units, spoken: true)))
            .accessibilityIdentifier("go.countdown")
    }

    private var flip: AnyTransition {
        guard effects.movesContent else { return .opacity }
        return .asymmetric(
            insertion: .modifier(active: GoFlip(degrees: -90), identity: GoFlip(degrees: 0)),
            removal: .modifier(active: GoFlip(degrees: 90), identity: GoFlip(degrees: 0)))
    }

    // MARK: The hit

    private func hitBlock(_ celebration: GoCelebration) -> some View {
        let sentence = GoText.hit(celebration.featID, activity: state.activity, wheelchair: model.usesWheelchair)
        let name = GoText.highlight(celebration.featID)
        let kicker = Awe.key(
            Verdict(kind: .times, count: 1), metres: state.metres, itemID: celebration.featID, day: celebration.ordinal)
        return VStack(alignment: .leading, spacing: 18) {
            if let kicker { AweLine(L10n.string(kicker)).factumAppear(0) }
            // The full stop is lime too, when the sentence ends with the name.
            LimeHeadline(
                sentence, highlight: sentence.hasSuffix(name + ".") ? name + "." : name, spec: .restHeadline
            )
            .accessibilityIdentifier("go.hit")
            .factumAppear(0)
            if let next = state.next {
                DetailText(GoText.next(next.featID, inMetres: next.metres - state.metres, units: units))
                    // Wraps: the distance at the end is never cut off.
                    .fixedSize(horizontal: false, vertical: true)
                    .factumAppear(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .id(celebration)
    }
}

/// One face of the flipping number.
private struct GoFlip: ViewModifier {
    let degrees: Double

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(degrees), axis: (x: 1, y: 0, z: 0), anchor: .center, perspective: 0.5)
            .opacity(abs(degrees) < 90 ? 1 : 0)
    }
}
