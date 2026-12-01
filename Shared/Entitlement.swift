import Foundation

struct Entitlement: Codable, Equatable, Sendable {
    static let legacyTrialDays = 30

    var firstOpen: Date
    var proStartedAt: Date?
    var trialClaimedAt: Date?
    var trialRevoked: Bool?
    var purchasedPro: Bool
    var trialDays: Int

    init(firstOpen: Date = Date(), purchasedPro: Bool = false, trialDays: Int = 0) {
        self.firstOpen = firstOpen
        self.purchasedPro = purchasedPro
        self.trialDays = trialDays
    }

    private enum CodingKeys: String, CodingKey {
        case firstOpen, proStartedAt, trialClaimedAt, trialRevoked, purchasedPro, trialDays
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        firstOpen = try values.decode(Date.self, forKey: .firstOpen)
        proStartedAt = try values.decodeIfPresent(Date.self, forKey: .proStartedAt)
        trialClaimedAt = try values.decodeIfPresent(Date.self, forKey: .trialClaimedAt)
        trialRevoked = try values.decodeIfPresent(Bool.self, forKey: .trialRevoked)
        purchasedPro = try values.decode(Bool.self, forKey: .purchasedPro)
        trialDays = try values.decodeIfPresent(Int.self, forKey: .trialDays) ?? Self.legacyTrialDays
    }

    var trialStart: Date { proStartedAt ?? firstOpen }
    var trialEnd: Date { trialStart.addingTimeInterval(Double(trialDays) * 86_400) }

    func remainingDays(at date: Date) -> Int {
        guard trialDays > 0, trialRevoked != true, date >= trialStart, date < trialEnd else { return 0 }
        return Int(ceil(trialEnd.timeIntervalSince(date) / 86_400))
    }

    func hasPro(at date: Date, free: Bool = Launch.isFree) -> Bool {
        free || purchasedPro || remainingDays(at: date) > 0
    }

    mutating func verifyTrial(originalDate: Date) {
        proStartedAt = trialDays > 0 ? min(trialStart, originalDate) : originalDate
        trialClaimedAt = originalDate
        trialDays = Self.legacyTrialDays
    }
}

enum PremiumFeature: String, Codable, Hashable, Sendable {
    case fullHistory, charts, export, card, pin, widgetStyles, lockWidget, theme, earlyReminder, repeatReminder
}

struct PremiumPreviews: Codable, Equatable, Sendable {
    private(set) var used: Set<PremiumFeature> = []
    var widgetExpirations: [PremiumFeature: Date] = [:]
    var widgetPin: String?

    func available(_ feature: PremiumFeature) -> Bool { !used.contains(feature) }

    @discardableResult
    mutating func use(_ feature: PremiumFeature) -> Bool { used.insert(feature).inserted }
}

enum FreePlan {
    static let sheetLimit = 1
    static let customMoveLimit = 5
    static let historyDays = 7

    static func historyCutoff(at date: Date, zone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let today = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1 - historyDays, to: today) ?? today
    }
}
