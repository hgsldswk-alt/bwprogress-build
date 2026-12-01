import SwiftUI

struct PremiumAccess {
    let feature: PremiumFeature
    let showPaywall: () -> Void
    var detailKey: String = "premium.preview.body"
    var consumeOnConfirm = true
}

struct PremiumAction: View {
    @EnvironmentObject private var store: AppStoreModel
    @State private var confirming = false
    var title: String
    var id: String
    var style: ActionStyle = .outline
    var access: PremiumAccess
    var run: () -> Void

    var body: some View {
        Action(title: title, id: id, style: style) {
            if store.pro { run() }
            else if store.previews.available(access.feature) { confirming = true }
            else { access.showPaywall() }
        }
        .premiumPreviewAlert($confirming, detailKey: access.detailKey) {
            if store.pro || !access.consumeOnConfirm || store.usePreview(access.feature) { run() }
        }
    }
}

extension View {
    func premiumPreviewAlert(_ presented: Binding<Bool>, detailKey: String, confirm: @escaping () -> Void) -> some View {
        alert(L.t("premium.preview.title"), isPresented: presented) {
            Button(L.t("premium.preview.use"), action: confirm)
                .accessibilityIdentifier("premium.preview.confirm")
            Button(L.t("cancel"), role: .cancel) {}
        } message: {
            Text(L.t(detailKey))
        }
    }
}
