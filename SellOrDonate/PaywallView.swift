import StoreKit
import SwiftUI

@MainActor
struct PaywallView: View {
    @ObservedObject var purchases: Purchases
    var welcome = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.bold())
                        .frame(width: 44, height: 44)
                        .background(Palette.surface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L.t("action.close"))
                .accessibilityIdentifier("sheet.close")
            }.padding(.horizontal, 20).padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    hero
                    features
                    comparison
                    if typeSize.isAccessibilitySize { footer }
                }
                .padding(.horizontal, 20).padding(.bottom, 14)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            if !typeSize.isAccessibilitySize { footer.background(.regularMaterial) }
        }
        .background(Palette.paper.ignoresSafeArea())
        .foregroundStyle(Palette.ink)
        .tint(Palette.accentText)
        .task { await purchases.load() }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 0) {
                Image(systemName: "tag.fill")
                    .font(.system(size: 33, weight: .semibold)).rotationEffect(.degrees(-18))
                    .foregroundStyle(Palette.accentText).padding(12)
                    .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 18))
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 40, weight: .medium)).rotationEffect(.degrees(11))
                    .foregroundStyle(Palette.ochre).padding(13)
                    .background(Palette.sand, in: RoundedRectangle(cornerRadius: 19))
            }.accessibilityHidden(true)
            Text(L.t("purchase.title"))
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("paywall.title")
            Text(L.t("purchase.headline")).font(.subheadline)
            if purchases.access?.purchasedPro == true {
                Label(L.t("purchase.unlocked"), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accentText)
            } else if let access = purchases.access, access.remainingDays(at: max(purchases.now, Date())) > 0 {
                Caption(L.f("purchase.remaining", String(access.remainingDays(at: max(purchases.now, Date())))))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(LinearGradient(colors: [Palette.tint, Palette.sand],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22))
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 13) {
            PremiumRow("purchase.sessions", "purchase.sessionsBenefit", "tray.full.fill", Palette.accentText)
            PremiumRow("purchase.platforms", "purchase.platformsBenefit", "tag.fill", Palette.ochre)
            PremiumRow("purchase.stats", "purchase.statsBenefit", "chart.bar.xaxis", Palette.ocean)
            PremiumRow("purchase.cards", "purchase.cardsBenefit", "square.and.arrow.up", Palette.terracotta)
            PremiumRow("purchase.personalize", "purchase.personalizeBenefit", "bell.badge.fill", Palette.accentText)
        }
        .padding(16)
        .premiumPanel()
    }

    private var comparison: some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 12) {
            GridRow {
                Color.clear.frame(width: 0, height: 1).accessibilityHidden(true)
                Text(L.t("purchase.freePlan")).bold()
                Text(L.t("purchase.premiumPlan")).bold().foregroundStyle(Palette.accentText)
            }.accessibilityAddTraits(.isHeader)
            Divider().gridCellUnsizedAxes(.horizontal)
            GridRow {
                Text(L.t("purchase.compareItems"))
                Text(L.f("purchase.freeItems", String(LocalState.freeItemLimit)))
                Text(L.t("purchase.unlimited"))
            }
            GridRow {
                Text(L.t("session.history"))
                Text(L.t("purchase.recent"))
                Text(L.t("purchase.complete"))
            }
            GridRow {
                Text(L.t("settings.reminders"))
                Text(L.t("purchase.basic"))
                Text(L.t("purchase.advanced"))
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .premiumPanel()
    }

    private var footer: some View {
        VStack(spacing: 2) {
            if let message = purchases.message { Caption(message).accessibilityIdentifier("paywall.message") }
            if purchases.access?.purchasedPro != true && !purchases.free {
                Button {
                    Task { await purchases.buy() }
                } label: {
                    VStack(spacing: 3) {
                        Label(buttonTitle, systemImage: "lock.open.fill")
                        Text(L.t("purchase.lifetime")).font(.caption)
                    }
                }
                .buttonStyle(PremiumButtonStyle())
                .disabled(purchases.busy || (purchases.product == nil && purchases.uiTestPrice == nil))
                .accessibilityIdentifier("paywall.buy")
                Caption(L.t("purchase.noRenewal"))
                if !purchases.loading && !purchases.busy && purchases.product == nil && purchases.message != nil {
                    Button(L.t("action.retry")) { Task { await purchases.load() } }
                        .buttonStyle(QuietStyle()).accessibilityIdentifier("paywall.retry")
                }
                Button(L.t("purchase.restore")) { Task { await purchases.restore() } }
                    .buttonStyle(QuietStyle()).disabled(purchases.busy)
                    .accessibilityIdentifier("paywall.restore")
            }
            if welcome {
                Button(L.t(purchases.access?.purchasedPro == true ? "action.close" : "purchase.continueFree")) {
                    dismiss()
                }
                .buttonStyle(QuietStyle()).accessibilityIdentifier("paywall.continueFree")
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 7)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }

    private var buttonTitle: String {
        if let price = purchases.product?.displayPrice ?? purchases.uiTestPrice { return L.f("purchase.buy", price) }
        return L.t(purchases.loading ? "storage.loading" : "purchase.oneTime")
    }
}

@MainActor
struct PremiumGate {
    struct Request {
        let feature: PremiumFeature
        let action: (PremiumFeature?) -> Void
    }

    var request: Request?
    var confirming = false
    var showingPaywall = false

    mutating func run(_ feature: PremiumFeature, workspace: Workspace, purchases: Purchases,
                      action: @escaping (PremiumFeature?) -> Void) {
        if purchases.hasPro {
            action(nil)
        } else if workspace.state.usedPreviews.contains(feature) {
            showingPaywall = true
        } else {
            request = Request(feature: feature, action: action)
            confirming = true
        }
    }
}

@MainActor
extension View {
    func premiumGate(_ gate: Binding<PremiumGate>, purchases: Purchases) -> some View {
        alert(L.t("purchase.preview"), isPresented: gate.confirming, presenting: gate.wrappedValue.request) { request in
            Button(L.t("action.cancel"), role: .cancel) { gate.wrappedValue.request = nil }
            Button(L.t("purchase.previewContinue")) {
                gate.wrappedValue.request = nil
                request.action(purchases.hasPro ? nil : request.feature)
            }
            .accessibilityIdentifier("premium.preview.confirm")
        }
        .sheet(isPresented: gate.showingPaywall) { PaywallView(purchases: purchases) }
    }
}
