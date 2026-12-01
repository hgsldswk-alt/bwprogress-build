import Foundation

struct WidgetSnapshot: Codable, Sendable {
    static let group = "group.com.hgsldswk.bodyweightprogression"
    static let kind = "BodyweightProgressionToday"
    static let filename = "today.json"
    static let destination = URL(string: "bwprogression://today")!
    static let stylesDestination = URL(string: "bwprogression://widget-styles")!
    static let lockDestination = URL(string: "bwprogression://lock-widget")!

    var count: Int
    var goal: Int
    var weekEnd: Date?
    var pinned: Movement?
    var last: Int?
    var afterMidnight: Int?
    var nextMidnight: Date?
    var expires: Date?
    var premiumWidgets: Bool?
    var premiumExpires: Date?
    var stylesPreviewExpires: Date?
    var lockPreviewExpires: Date?

    init(state: TrainingState, entitlement: Entitlement, now: Date, zone: TimeZone,
         previews: PremiumPreviews = PremiumPreviews()) {
        count = state.weeklyCount(at: now, zone: zone)
        goal = state.goal
        weekEnd = TrainingState.week(at: now, zone: zone)?.end
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        nextMidnight = calendar.dateInterval(of: .day, for: now)?.end
        let pro = entitlement.hasPro(at: now)
        premiumWidgets = pro
        premiumExpires = pro && !entitlement.purchasedPro && !Launch.isFree ? entitlement.trialEnd : nil
        stylesPreviewExpires = previews.widgetExpirations[.widgetStyles]
        lockPreviewExpires = previews.widgetExpirations[.lockWidget]
        let pinPreview = previews.widgetExpirations[.pin].flatMap { now < $0 ? $0 : nil }
        if pro || pinPreview != nil {
            let pin = pro ? state.pinID : previews.widgetPin
            pinned = state.activeSheet.currentMoves.first { $0.id == pin }
                ?? state.activeSheet.currentMoves.first
            if let pinned {
                last = state.last(pinned, excluding: state.currentSession(at: now, zone: zone)?.id)?.sets.last?.value
                afterMidnight = state.last(pinned, excluding: nil)?.sets.last?.value
            }
            expires = pro ? premiumExpires : pinPreview
        }
    }

    func count(at date: Date) -> Int { weekEnd.map { date < $0 ? count : 0 } ?? count }
    func allows(_ feature: PremiumFeature, at date: Date) -> Bool {
        if premiumWidgets == true, premiumExpires.map({ date < $0 }) ?? true { return true }
        let expiry = feature == .lockWidget ? lockPreviewExpires : stylesPreviewExpires
        return expiry.map { date < $0 } ?? false
    }
    func movement(at date: Date) -> Movement? {
        if let expires, date >= expires { return nil }
        return pinned
    }
    func value(at date: Date) -> Int? {
        if let nextMidnight, date >= nextMidnight { return afterMidnight }
        return last
    }
}
