import Foundation

/// How likely a plea judgment's probation terms are to draw an appeal, read from the case itself: what the offense is, whether
/// anyone was harmed or lost property, and what the State and defense actually agreed to. Heavy terms for a serious offense are
/// ordinary; the same terms for disorderly conduct are not. Conditions that have nothing to do with the offense (restitution with
/// no loss, a stay-away order with no victim, treatment for a problem neither the case nor the defendant's record mentions) are
/// the ones courts strike down. The defendant's record sets how heavy is heavy: a first offender can bear little, a repeat offender more.
enum PleaAppealRisk {
    struct Assessment {
        /// 0 (nobody would appeal) to 1 (nearly certain, and likely to succeed).
        var value: Double
        /// The biggest reason, in a plain sentence; nil when the terms are sound.
        var reason: String?

        var label: String {
            switch value {
            case ..<0.2: return "Low"
            case ..<0.45: return "Moderate"
            case ..<0.7: return "High"
            default: return "Very high"
            }
        }
    }

    /// How heavy a condition package a court would call proportionate, by how serious the offense is (0 minor ... 4 grave).
    private static func tier(_ cls: NCClass?) -> Int {
        switch cls {
        case .misd3?, .misd2?: return 0
        case .misd1?, .misdA1?, nil: return 1
        case .I?, .H?: return 2
        case .G?, .F?: return 3
        default: return 4
        }
    }

    private static let hourLimits: [Double] = [40, 75, 125, 200, 300]
    private static let houseArrestLimits: [Double] = [10, 20, 45, 90, 150]
    private static let curfewLimits: [Double] = [30, 60, 120, 210, 365]

    /// The risk of the terms as written, judged against the offense alone.
    private static func raw(_ t: PleaTerms, law: Law?, category: LawCategory?, hasVictim: Bool, isFelony: Bool,
                            priors: [PriorConviction], caseWeight: Double) -> (Double, [(Double, String)]) {
        let level = tier(law?.ncClass)
        var parts: [(Double, String)] = []
        // A record changes what is proportionate: a first offender can bear little, and someone with a long record, felonies
        // especially, can be held to much more without a court calling it excessive.
        let felonies = priors.filter { $0.ncClass.isFelony }.count
        let tolerance = 0.85 + 0.12 * Double(min(priors.count, 6)) + 0.1 * Double(min(felonies, 3)) + caseWeight
        let firstOffender = priors.isEmpty
        let record = priors.map { $0.offense.lowercased() }.joined(separator: " ")
        let drugRecord = ["schedule", "controlled", "marijuana", "trafficking", "paraphernalia", "impaired", "dwi", "narcotic"].contains(where: record.contains)
        let violentRecord = priors.contains { Corrections.soundsViolent($0.offense) }

        // Length: the statute caps probation (G.S. 15A-1343.2(d)): community punishment 18 months for a misdemeanor and 30 for a
        // felony; supervised (intermediate) 24 and 36.
        let monthsLimit = isFelony ? (t.supervised ? 36 : 30) : (t.supervised ? 24 : 18)
        if t.months > monthsLimit {
            parts.append((0.45, "\(t.months) months of probation is longer than the statute allows for this kind of sentence."))
        }

        // Each burden against what this offense can bear: nothing until it nears the limit, then fast.
        var stacked = 0.0
        func burden(_ value: Double, _ limit: Double, _ label: String) {
            guard value > 0 else { return }
            let ratio = value / (limit * tolerance)
            stacked += ratio
            let weight = min(1, max(0, (ratio - 0.6) / 1.4)) * 0.32
            if weight > 0 { parts.append((weight, "\(label) is far more than " + (firstOffender ? "a first offense like this supports." : "this offense and record support."))) }
        }
        burden(Double(t.communityHours), hourLimits[level], "\(t.communityHours) hours of community service")
        burden(Double(t.houseArrestDays), houseArrestLimits[level], "\(t.houseArrestDays) days of monitored house arrest")
        burden(Double(t.curfewDays), curfewLimits[level], "A \(t.curfewDays)-day curfew")
        // Piling conditions on until the whole package is out of proportion, even if no one of them is.
        if stacked > 2.2 { parts.append((min(0.25, 0.1 * (stacked - 2.2)), "Taken together, the conditions are out of proportion to the offense.")) }

        // Conditions with nothing to attach to.
        let lossCategories: Set<LawCategory> = [.property, .robbery, .whiteCollar, .violent, .cyber]
        if t.restitution && !(hasVictim && (category.map(lossCategories.contains) ?? false)) {
            parts.append((0.3, "Restitution needs a victim with a loss; the case shows none."))
        }
        if t.stayAway && !hasVictim {
            parts.append((0.3, "A stay-away order protects a victim, and this case has none."))
        }
        if t.treatment == 1 && !violentRecord && !(category.map { [.violent, .family, .publicOrder, .robbery].contains($0) } ?? false) {
            parts.append((0.18, "Anger management has no connection to this offense."))
        }
        if t.treatment == 2 && !drugRecord && !(category.map { [.drugs, .traffic].contains($0) } ?? false) {
            parts.append((0.22, "Substance abuse treatment has no connection to this offense."))
        }

        let total = min(1, parts.reduce(0) { $0 + $1.0 })
        return (total, parts)
    }

    /// The risk that these terms draw an appeal. Terms the parties agreed to carry little risk (the defendant took the deal);
    /// whatever the judge adds beyond the agreement carries it in full.
    static func assess(_ terms: PleaTerms, agreed: PleaTerms?, law: Law?, category: LawCategory?, hasVictim: Bool, isFelony: Bool,
                       priors: [PriorConviction] = [], courtCase: CourtCase? = nil) -> Assessment {
        // The case itself: a death, several counts, or serious harm to a victim all make heavier terms easier to defend.
        var caseWeight = 0.0
        if let c = courtCase {
            if Consequences.victimDied(c) { caseWeight += 0.3 }
            else if hasVictim && category == .violent { caseWeight += 0.12 }
            caseWeight += min(0.2, 0.06 * Double(max(0, c.charges.count - 1)))
            if c.charges.contains(where: { Corrections.soundsViolent($0.law.title) }) { caseWeight += 0.08 }
        }
        let (risk, parts) = raw(terms, law: law, category: category, hasVictim: hasVictim, isFelony: isFelony, priors: priors, caseWeight: caseWeight)
        let baseline = agreed.map { raw($0, law: law, category: category, hasVictim: hasVictim, isFelony: isFelony, priors: priors, caseWeight: caseWeight).0 } ?? 0
        let value = min(1, baseline * 0.3 + max(0, risk - baseline))
        let top = parts.max { $0.0 < $1.0 }
        return Assessment(value: value, reason: value >= 0.2 ? top?.1 : nil)
    }
}
