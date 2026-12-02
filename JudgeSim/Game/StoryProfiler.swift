import Foundation

/// A job that needs a license, certification or registration, and what a conviction does to it. A nurse who diverts drugs, a
/// deputy convicted of a felony and a teacher convicted of assault lose more than a case: the board acts, the employer lets them go,
/// and the person is barred from that work. What the judge enters (a conviction, a conditional discharge, a prayer for judgment)
/// decides whether any of it happens.
struct LicensedTrade: Hashable {
    var title: String
    var authority: String
    var keywords: [String]
    /// Violent or domestic convictions end this work even as misdemeanors (people who care for, teach or guard others).
    var dutyOfCare = false
    /// Fraud and theft convictions end this work even as misdemeanors (people who handle other people's money or records).
    var trust = false
    var lawEnforcement = false
    var healthcare = false
}

struct LicenseAction: Codable, Hashable {
    var trade: String
    var authority: String
    var revoked: Bool
    var date: Date
    var until: Date?
    var occupation: String
}

enum StoryProfiler {
    static let trades: [LicensedTrade] = [
        LicensedTrade(title: "law enforcement officer", authority: "the N.C. Criminal Justice Standards Commission",
                      keywords: ["police", "sheriff", "deputy", "detective", "sergeant", "trooper", "officer", "detention", "probation", "corrections", "marshal", "lieutenant"],
                      lawEnforcement: true),
        LicensedTrade(title: "nurse", authority: "the N.C. Board of Nursing", keywords: ["nurse", "nurse practitioner"], dutyOfCare: true, healthcare: true),
        LicensedTrade(title: "nursing assistant", authority: "the N.C. Nurse Aide Registry", keywords: ["nursing assistant", "nurse aide", "home health aide", "home aide", "caregiver"],
                      dutyOfCare: true, healthcare: true),
        LicensedTrade(title: "physician", authority: "the N.C. Medical Board", keywords: ["doctor", "physician", "surgeon", "practitioner", "therapist"], dutyOfCare: true, healthcare: true),
        LicensedTrade(title: "pharmacist", authority: "the N.C. Board of Pharmacy", keywords: ["pharmacist", "pharmacy technician", "pharmacy tech"], trust: true, healthcare: true),
        LicensedTrade(title: "dental professional", authority: "the N.C. Board of Dental Examiners", keywords: ["dentist", "hygienist", "dental assistant", "dental hygien"], dutyOfCare: true, healthcare: true),
        LicensedTrade(title: "lawyer", authority: "the North Carolina State Bar", keywords: ["lawyer", "attorney"], trust: true),
        LicensedTrade(title: "teacher", authority: "the N.C. Department of Public Instruction", keywords: ["teacher", "teacher's aide", "school aide", "coach", "professor", "instructor"], dutyOfCare: true),
        LicensedTrade(title: "child care worker", authority: "the N.C. Division of Child Development", keywords: ["day care", "daycare", "child care", "babysitter"], dutyOfCare: true),
        LicensedTrade(title: "real estate agent", authority: "the N.C. Real Estate Commission", keywords: ["real estate", "realtor", "property manager"], trust: true),
        LicensedTrade(title: "financial professional", authority: "the N.C. Department of Insurance", keywords: ["financial advisor", "insurance", "mortgage", "broker", "underwriter", "accountant", "cpa", "bookkeeper", "tax"], trust: true),
        LicensedTrade(title: "bail bondsman", authority: "the N.C. Department of Insurance", keywords: ["bondsman", "bail bond"], trust: true),
        LicensedTrade(title: "security guard", authority: "the N.C. Private Protective Services Board", keywords: ["security guard", "armed guard", "guard"], dutyOfCare: true),
        LicensedTrade(title: "licensed contractor", authority: "the N.C. Licensing Board for General Contractors", keywords: ["contractor", "electrician", "plumber", "hvac", "roofer", "builder"], trust: true),
        LicensedTrade(title: "professional driver", authority: "the N.C. Division of Motor Vehicles", keywords: ["bus driver", "school bus", "truck driver", "trucker", "tractor-trailer", "cdl", "rideshare driver", "delivery driver"]),
    ]

    /// The licensed trade an occupation belongs to, if any ("Former" and "retired" jobs are no longer practiced).
    static func trade(for occupation: String) -> LicensedTrade? {
        let lower = occupation.lowercased()
        if lower.hasPrefix("former ") || lower.hasPrefix("retired ") || lower.hasPrefix("unemployed") { return nil }
        // Front-office and clerical jobs at a practice or school are not the licensed work.
        if ["technician", "apprentice", "receptionist", "secretary", "office manager", "billing", "custodian", "janitor", "cafeteria", "bus monitor", "coordinator"].contains(where: lower.contains) && !lower.contains("nurse") && !lower.contains("nursing") { return nil }
        // The most specific words first: "nurse practitioner" before "nurse", "school bus" before "bus".
        for trade in trades {
            if trade.keywords.contains(where: { lower.contains($0) }) {
                if trade.title == "security guard", lower.contains("guard") == false { continue }
                return trade
            }
        }
        return nil
    }

    enum Archetype { case firstOffender, ordinary, careerCriminal, whiteCollar, professional }

    /// What kind of life the defendant has had, from the charges, the job and the record: it sets how long the resume is.
    static func archetype(category: LawCategory, lawID: String, occupation: String, priors: [PriorConviction]) -> Archetype {
        if trade(for: occupation) != nil { return .professional }
        let fraud = ["falsePretenses", "forgery", "uttering", "embezzlement", "identityTheft", "obtainingProperty"].contains { lawID.contains($0) }
        if category == .whiteCollar || category == .cyber || fraud { return .whiteCollar }
        let felonies = priors.filter { $0.ncClass.isFelony }.count
        if priors.count >= 5 || felonies >= 3 { return .careerCriminal }
        return priors.isEmpty ? .firstOffender : .ordinary
    }

    /// What a conviction does to a licensed trade, or nil when nothing happens. A conditional discharge or a prayer for judgment
    /// enters no conviction, so the license is kept; a conviction for a felony ends the work; a misdemeanor that goes to the heart of
    /// the work suspends it for a year.
    static func consequence(trade: LicensedTrade, category: LawCategory, felony: Bool, convictionEntered: Bool, impaired: Bool) -> (revoked: Bool, months: Int)? {
        guard convictionEntered else { return nil }
        if trade.title == "professional driver" { return impaired || felony ? (false, 12) : nil }
        if felony { return (true, 0) }
        if trade.lawEnforcement {
            return [LawCategory.violent, .family, .whiteCollar, .drugs, .robbery].contains(category) ? (true, 0) : (false, 12)
        }
        let related: Bool
        switch category {
        case .violent, .family, .robbery: related = trade.dutyOfCare
        case .whiteCollar, .cyber: related = trade.trust
        case .drugs: related = trade.healthcare
        case .property: related = trade.trust
        default: related = false
        }
        return related ? (false, 12) : nil
    }
}
