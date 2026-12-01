import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var store: AppStoreModel
    @Environment(\.dismiss) private var dismiss
    var onContinue: (() -> Void)?

    private var benefits: [(String, String, Color)] {
        [
            ("training", "figure.strengthtraining.traditional", Palette.action),
            ("history", "chart.bar.xaxis", .teal),
            ("export", "square.and.arrow.up", .blue),
            ("widget", "rectangle.3.group.fill", Color(red: 0.43, green: 0.32, blue: 0.14)),
            ("personal", "paintpalette.fill", Color(red: 0.55, green: 0.29, blue: 0.22))
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Action(title: L.t(onContinue == nil ? "shop.close" : store.rights.purchasedPro ? "shop.goToday" : "shop.continue"),
                       id: "paywall.close") { close() }
            }
            .frame(maxWidth: 540)
            .padding(.horizontal, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    hero
                    VStack(spacing: 12) {
                        ForEach(benefits.indices, id: \.self) { index in
                            let (key, icon, color) = benefits[index]
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: icon)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(color)
                                    .frame(width: 38, height: 38)
                                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(L.t("shop.benefit.\(key).title")).font(.subheadline.weight(.bold))
                                    Text(L.t("shop.benefit.\(key).body")).font(.footnote).foregroundStyle(Palette.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(14)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
                    .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
                    comparison
                }
                .page()
            }
            purchaseArea
        }
        .background(Color(red: 0.96, green: 0.96, blue: 0.94).ignoresSafeArea())
        .task {
            await store.loadProducts()
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 7) {
                ForEach(Array(["checkmark.square.fill", "checkmark.square.fill", "square",
                               "figure.strengthtraining.traditional"].enumerated()), id: \.offset) { item in
                    Image(systemName: item.element)
                        .font(.system(size: 22, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
                }
            }
            .accessibilityHidden(true)
            Text(L.t("shop.title")).font(.title.bold()).accessibilityAddTraits(.isHeader)
            Text(L.t("shop.subtitle")).font(.subheadline)
            if !store.rights.purchasedPro {
                let remaining = store.rights.remainingDays(at: store.now)
                if remaining > 0 {
                    Text(L.f("shop.remaining", remaining))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.white.opacity(0.18), in: Capsule())
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .background(
            LinearGradient(colors: [.init(red: 0.04, green: 0.30, blue: 0.37), Palette.action],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20)
        )
    }

    private var comparison: some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 10) {
            GridRow {
                Text("").accessibilityHidden(true)
                Text(L.t("shop.plan.free")).fontWeight(.semibold)
                Text(L.t("shop.plan.pro")).fontWeight(.bold).foregroundStyle(Palette.action)
            }
            Divider()
            comparisonRow("sheets", free: "one", pro: "unlimited")
            comparisonRow("moves", free: "five", pro: "unlimited")
            comparisonRow("history", free: "recent", pro: "all")
            comparisonRow("widgets", free: "basic", pro: "all")
        }
        .font(.caption)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.tint.opacity(0.60), in: RoundedRectangle(cornerRadius: 18))
    }

    private func comparisonRow(_ row: String, free: String, pro: String) -> some View {
        GridRow {
            Text(L.t("shop.table.\(row)")).fontWeight(.semibold)
            Text(L.t("shop.table.\(free)")).foregroundStyle(Palette.muted)
            Text(L.t("shop.table.\(pro)")).fontWeight(.semibold).foregroundStyle(Palette.action)
        }
    }

    private var purchaseArea: some View {
        VStack(spacing: 3) {
            if store.rights.purchasedPro {
                Text(L.t("shop.owned")).font(.headline).foregroundStyle(Palette.action)
            } else {
                Button {
                    Task { await store.buyPro() }
                } label: {
                    Label(store.proPrice.map { L.f("shop.buy.price", $0) } ?? L.t("shop.buy"),
                          systemImage: "lock.open.fill")
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(.white)
                        .background(Palette.action, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(store.shopBusy)
                .accessibilityIdentifier("paywall.buy")
                Text(L.t("shop.ownership")).font(.caption.weight(.semibold))
            }
            Text(L.t("shop.noRecurring")).font(.caption).foregroundStyle(Palette.muted)
            if store.shopBusy { ProgressView().accessibilityLabel(L.t("loading")) }
            if let message = store.shopMessage {
                Text(L.t(message)).font(.caption).multilineTextAlignment(.center)
                    .accessibilityIdentifier("paywall.status")
            }
            Action(title: L.t("shop.restore"), id: "paywall.restore") {
                Task { await store.restore() }
            }
            .disabled(store.shopBusy)
        }
        .frame(maxWidth: 540)
        .padding(.horizontal, 18)
        .padding(.top, 9)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
    }

    private func close() {
        if let onContinue { onContinue() } else { dismiss() }
    }
}

struct PremiumSettingsCard: View {
    @EnvironmentObject private var store: AppStoreModel
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: store.rights.purchasedPro ? "checkmark.seal.fill" : "lock.open.fill")
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 11))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t(store.rights.purchasedPro ? "shop.owned" : "shop.title")).font(.headline)
                    if !store.rights.purchasedPro {
                        let remaining = store.rights.remainingDays(at: store.now)
                        Text(remaining > 0 ? L.f("shop.remaining", remaining) : L.t("shop.settings.body"))
                            .font(.caption)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward").font(.caption.bold()).accessibilityHidden(true)
            }
            .padding(14)
            .foregroundStyle(.white)
            .background(
                LinearGradient(colors: [.init(red: 0.04, green: 0.30, blue: 0.37), Palette.action],
                               startPoint: .leading, endPoint: .trailing),
                in: RoundedRectangle(cornerRadius: 18)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.pro")
    }
}
