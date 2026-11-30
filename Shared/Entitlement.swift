import Foundation

struct Entitlement: Codable, Equatable {
    static let legacyTrialDays = 30

    var firstOpen = Date()
    var proStartedAt: Date?
    var trialClaimedAt: Date?
    var purchasedPro = false
    var lastSeen: Date?
    var trialDays = 0

    init(firstOpen: Date = Date(), proStartedAt: Date? = nil, purchasedPro: Bool = false,
         trialDays: Int = 0) {
        self.firstOpen = firstOpen
        self.proStartedAt = proStartedAt
        self.purchasedPro = purchasedPro
        self.trialDays = trialDays
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        firstOpen = try values.decode(Date.self, forKey: .firstOpen)
        proStartedAt = try values.decodeIfPresent(Date.self, forKey: .proStartedAt)
        trialClaimedAt = try values.decodeIfPresent(Date.self, forKey: .trialClaimedAt)
        purchasedPro = try values.decodeIfPresent(Bool.self, forKey: .purchasedPro) ?? false
        lastSeen = try values.decodeIfPresent(Date.self, forKey: .lastSeen)
        trialDays = try values.decodeIfPresent(Int.self, forKey: .trialDays) ?? Self.legacyTrialDays
    }

    var trialStart: Date {
        let local = proStartedAt ?? firstOpen
        return min(local, trialClaimedAt ?? local)
    }

    var trialEnd: Date { trialStart.addingTimeInterval(Double(trialDays) * 86400) }

    func effectiveNow(_ now: Date) -> Date { max(now, lastSeen ?? now, trialStart) }

    func hasPro(at now: Date, free: Bool = Launch.isFree) -> Bool {
        free || purchasedPro || remainingDays(at: now) > 0
    }

    func remainingDays(at now: Date) -> Int {
        guard trialDays > 0 else { return 0 }
        let remaining = trialEnd.timeIntervalSince(effectiveNow(now))
        return max(0, Int(ceil(remaining / 86400)))
    }

    mutating func open(at now: Date, free: Bool) {
        if !free, trialDays > 0, proStartedAt == nil { proStartedAt = now }
        lastSeen = max(now, lastSeen ?? now)
    }

    mutating func applyTrialReceipt(originalDate: Date) {
        trialDays = Self.legacyTrialDays
        trialClaimedAt = min(originalDate, trialClaimedAt ?? originalDate)
    }
}
