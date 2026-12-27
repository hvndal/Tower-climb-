import FactumContent
import FactumCore
import FactumDesign
import FactumSystem
import StoreKit
import SwiftUI
import UIKit

/// One screen: what Pro adds, three plans with the store's own prices, and one lime button.
/// No timers, nothing about the person's health data, and closing it costs nothing.
///
/// Whoever presents it asks `model.shouldShowPaywall(_:)` first, so it never appears before the
/// first reveal or during a run.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.purchase) private var purchaseAction
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @FactumEffects private var effects
    /// The selected plan's border, which glides from card to card.
    @Namespace private var planBorder

    @State private var selection: ProPlan?
    @State private var isLoading = true
    @State private var isWorking = false
    @State private var isRestoring = false
    @State private var message: String?
    @State private var showsManage = false
    @State private var showsPrivacy = false
    @State private var picture: UIImage?
    @State private var result = ActionResult()
    @State private var buyFailures = 0

    private var plans: PaywallPlans { PaywallPlans(offers: model.offers) }

    /// Yearly until the person picks another, from the first frame that has prices.
    private var selected: ProPlan? { plans.offer(selection)?.plan ?? plans.preselected }

    private var photo: PhotoManifest.Photo? {
        model.photos?.roles["alternativeRunner"].flatMap { model.photos?.photo($0) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                backdrop
                GeometryReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            LimeHeadline(L10n.string("paywall.headline"), highlight: "Factum Pro", spec: .restHeadline.sized(38))
                            features
                            // One place, so that what stands in it can crossfade.
                            ZStack(alignment: .topLeading) {
                                if model.isPro { activeSection } else { offerSection }
                            }
                            .animation(Motion.fade, value: offerPhase)
                            if let message {
                                Text(message)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.factumTextPrimary)
                                    .transition(.opacity)
                            }
                            links
                        }
                        .padding(.horizontal, Metrics.buttonMargin)
                        .padding(.top, proxy.size.height * 0.12)
                        .padding(.bottom, 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .animation(Motion.fade, value: message)
                    }
                }
            }
            .toolbar {
                // There from the first frame: closing is never delayed.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier("paywall.close")
                }
            }
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        }
        .tint(.factumTextPrimary)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paywall.screen")
        .factumHaptic(trigger: result) { _, new in new.haptic }
        .manageSubscriptionsSheet(isPresented: $showsManage)
        .sheet(isPresented: $showsPrivacy) {
            NavigationStack {
                PrivacyView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(role: .close) { showsPrivacy = false }
                        }
                    }
            }
        }
        // No rating is asked for on the paywall or just after it.
        .onAppear { model.paywallAppeared() }
        .onDisappear { model.paywallDisappeared() }
        .task { await load() }
        .task(id: photo?.id) {
            guard let photo else { return }
            let loaded = await CollectionPhotoCache.shared.image(file: photo.file, maxPixel: 2400, graded: false)
            guard !Task.isCancelled else { return }
            withAnimation(Motion.reduced) { picture = loaded }
        }
    }

    @ViewBuilder
    private var backdrop: some View {
        if let photo, let picture {
            PhotoBackdrop(
                image: Image(uiImage: picture), imageSize: picture.size, focalPoint: photo.focalPoint,
                anchor: CGPoint(x: 0.5, y: 0.26), fade: BackdropFade(topShade: 0.6, clearUntil: 0.27, solidFrom: 0.45))
            .transition(.opacity)
        } else {
            FactumGradientBackdrop()
        }
    }

    // MARK: What Pro adds

    private var features: some View {
        VStack(alignment: .leading, spacing: 9) {
            feature("paywall.feature.history", symbol: "square.stack")
            feature("paywall.feature.feats", symbol: "calendar")
            feature("paywall.feature.target", symbol: "scope")
            feature("paywall.feature.spoken", symbol: "speaker.wave.2")
            feature("paywall.feature.watch", symbol: "applewatch")
            feature("paywall.feature.widgets", symbol: "square.grid.2x2")
            feature("paywall.feature.share", symbol: "square.and.arrow.up")
            Text(L10n.string("paywall.free"))
                .font(.footnote)
                .foregroundStyle(Color.factumTextSecondary)
                .padding(.top, 3)
        }
    }

    private func feature(_ key: String, symbol: String) -> some View {
        Label {
            Text(L10n.string(key))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.factumTextPrimary)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(Color.factumTextPrimary)
        }
    }

    // MARK: Plans

    /// Which of Pro, the plans, the skeleton and the unavailable note is showing.
    private var offerPhase: Int { model.isPro ? 0 : !plans.rows.isEmpty ? 1 : isLoading ? 2 : 3 }

    @ViewBuilder
    private var offerSection: some View {
        if !plans.rows.isEmpty {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 10) {
                    ForEach(plans.rows) { planButton($0) }
                }
                if let offer = plans.offer(selected) { buyBlock(offer) }
            }
        } else if isLoading {
            VStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { _ in SkeletonBlock(cornerRadius: 20).frame(height: 76) }
            }
        } else {
            // Offline, or the store is not answering.
            VStack(alignment: .leading, spacing: 20) {
                Text(L10n.string("paywall.unavailable"))
                    .font(.subheadline)
                    .foregroundStyle(Color.factumTextPrimary)
                Button(L10n.string("paywall.retry")) { Task { await load() } }
                    .buttonStyle(.factumGlassSecondary)
            }
        }
    }

    private func planButton(_ row: PaywallPlans.Row) -> some View {
        let offer = row.offer
        let isSelected = offer.plan == selected
        // Large text stacks the price under the name, so neither is squeezed.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return Button {
            // The border glides and the check turns over to the new plan. Reduce Motion: both fade.
            withAnimation(effects.movesContent ? Motion.snappy : Motion.reduced) { selection = offer.plan }
        } label: {
            layout {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .contentTransition(effects.movesContent ? .symbolEffect(.replace) : .opacity)
                    .font(.title3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(planName(offer.plan))
                        .font(.headline)
                    if row.isBestValue {
                        Text(L10n.string("paywall.bestvalue"))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.factumInk)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.factumTextPrimary, in: .capsule)
                    }
                    if let percent = offer.savingPercent {
                        Text(L10n.string("paywall.saving", PaywallPlans.percent(percent)))
                            .font(.footnote)
                            .foregroundStyle(Color.factumTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let days = offer.trialDays {
                        Text(TextKey("paywall.trial.days", [.int(days)]).resolved())
                            .font(.footnote)
                            .foregroundStyle(Color.factumTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 3) {
                    // The amount actually charged is the largest price on the screen.
                    Text(PaywallPlans.priceText(offer).resolved())
                        .font(.title3.weight(.bold))
                        // Wraps: a price is never cut short.
                        .fixedSize(horizontal: false, vertical: true)
                    if offer.plan != .monthly {
                        Text(L10n.string("paywall.permonth", offer.monthlyDisplayPrice))
                            .font(.footnote)
                            .foregroundStyle(Color.factumTextSecondary)
                    }
                }
            }
            .foregroundStyle(Color.factumTextPrimary)
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            // A solid card: glass is only for the floating layer.
            .background(
                Color.factumInk.opacity(reduceTransparency ? 1 : 0.8),
                in: .rect(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
            }
            .overlay { if isSelected { selectedBorder } }
            .contentShape(.rect(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(FactumPressStyle())
        // Over the other cards while the border arrives from one of them.
        .zIndex(isSelected ? 1 : 0)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("paywall.plan.\(offer.plan.rawValue)")
    }

    @ViewBuilder
    private var selectedBorder: some View {
        let border = RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white, lineWidth: 2)
        if effects.movesContent {
            border.matchedGeometryEffect(id: "selectedPlan", in: planBorder)
        } else {
            border.transition(.opacity)
        }
    }

    private func planName(_ plan: ProPlan) -> String {
        switch plan {
        case .monthly: L10n.string("paywall.plan.monthly")
        case .sixMonths: L10n.string("paywall.plan.sixmonths")
        case .yearly: L10n.string("paywall.plan.yearly")
        }
    }

    private func buyBlock(_ offer: ProOffer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                buy(offer.plan)
            } label: {
                Text(offer.trialDays == nil ? L10n.string("paywall.cta.subscribe") : L10n.string("paywall.cta.trial"))
            }
            .buttonStyle(.factumLime)
            // While restoring, the loader is on the Restore link instead.
            .factumBusy(isWorking && !isRestoring)
            .disabled(isWorking)
            .factumShake(trigger: buyFailures)
            .accessibilityIdentifier("paywall.buy")

            Group {
                Text(PaywallPlans.termsText(offer).resolved())
                // Only promised when the reminder can really be delivered.
                if let days = offer.trialDays, days > RecapNotificationPlanner.trialReminderDays,
                    model.notificationPermission == .authorized {
                    Text(TextKey("paywall.reminder", [.int(RecapNotificationPlanner.trialReminderDays)]).resolved())
                }
                Text(L10n.string("paywall.payment"))
            }
            .font(.footnote)
            .foregroundStyle(Color.factumTextSecondary)
        }
    }

    private var activeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L10n.string("paywall.active"), systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(Color.factumTextPrimary)
            Button(L10n.string("paywall.manage")) { showsManage = true }
                .buttonStyle(.factumGlassSecondary)
        }
    }

    // MARK: Links

    private var links: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.string("paywall.keep"))
                .font(.footnote)
                .foregroundStyle(Color.factumTextSecondary)
            // A row where it fits, a column with long words or large text.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { linkItems }
                VStack(alignment: .leading, spacing: 0) { linkItems }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.factumTextPrimary)
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var linkItems: some View {
        Button {
            restore()
        } label: {
            Text(L10n.string("paywall.restore"))
                .opacity(isRestoring ? 0 : 1)
                .overlay { if isRestoring { FactumLoader(height: 12).transition(.opacity) } }
                .animation(Motion.fade, value: isRestoring)
                .linkTarget()
        }
        .disabled(isWorking)
        .accessibilityIdentifier("paywall.restore")
        Link(destination: ProLegalLinks.terms) { Text(L10n.string("paywall.terms.link")).linkTarget() }
        Button {
            showsPrivacy = true
        } label: {
            Text(L10n.string("paywall.privacy.link")).linkTarget()
        }
        Button {
            showsManage = true
        } label: {
            Text(L10n.string("paywall.manage")).linkTarget()
        }
    }

    // MARK: Actions

    private func load() async {
        isLoading = true
        await model.loadOffers()
        isLoading = false
    }

    private func buy(_ plan: ProPlan) {
        isWorking = true
        message = nil
        Task {
            let outcome = await model.purchase(plan, using: purchaseAction)
            isWorking = false
            switch outcome {
            case .success:
                result.report(.success)
                dismiss()
            case .pending:
                result.report(.warning)
                message = L10n.string("paywall.pending")
            case .cancelled: break
            case .failed:
                result.report(.error)
                buyFailures += 1
                message = L10n.string("paywall.failed")
            }
        }
    }

    private func restore() {
        isWorking = true
        isRestoring = true
        message = nil
        Task {
            let reached = await model.restorePurchases()
            isWorking = false
            isRestoring = false
            result.report(!reached ? .error : model.isPro ? .success : .warning)
            message = !reached
                ? L10n.string("paywall.restore.failed")
                : model.isPro ? L10n.string("paywall.restore.done") : L10n.string("paywall.restore.none")
        }
    }
}

/// How something that was asked for ended. Counted, so the same end twice is felt twice.
struct ActionResult: Equatable {
    private(set) var haptic: FactumHaptic?
    private var count = 0

    mutating func report(_ haptic: FactumHaptic) {
        self.haptic = haptic
        count += 1
    }
}

private extension View {
    /// A 44 point touch target for a small text link.
    func linkTarget() -> some View {
        lineLimit(1)
            .frame(minHeight: Metrics.minimumHitTarget)
            .contentShape(.rect)
    }
}
