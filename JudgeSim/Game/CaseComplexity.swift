import Foundation

/// Extra counts that often ride along with the main charge, and complications that make close cases hard to call.
enum CaseComplexity {

    /// A count the State adds when the facts support it, with the evidence that goes with it.
    struct AddOn {
        let lawID: String
        let specification: String
        let categories: Set<LawCategory>
        /// Added to the template's threshold: negative means easier to prove than the main charge.
        let thresholdDelta: Int
        let evidence: EvidenceSeed
        var needsVictim = false
        var needsFelonyPrior = false
        /// Template keys this count would contradict.
        var excludedKeys: Set<String> = []
        /// Words at least one of which the case itself must contain, so a count never rests on facts the case does not state.
        var requires: [String] = []
        /// Words that rule this count out when the case contains any of them.
        var forbids: [String] = []
    }

    static let addOns: [AddOn] = [
        AddOn(lawID: "resisting",
              specification: "Resisted arrest by pulling away from {OFF} and refusing to be handcuffed.",
              categories: [.violent, .robbery, .property, .drugs, .traffic, .publicOrder, .family],
              thresholdDelta: -3,
              evidence: EvidenceSeed(.video, 1, "Arrest Bodycam", "Bodycam shows {DL} twisting away twice before being taken to the ground and handcuffed."),
              requires: ["fled", "resist", "struggl", "ran from", "ran off", "chase", "pursu", "refused to leave", "refused to comply", "wouldn't leave"],
              forbids: ["group chat", "posted", "online", "email", "voicemail", "text message", "under oath", "testified"]),
        AddOn(lawID: "communicatingThreats",
              specification: "Threatened to kill {V} in a way that made the threat believable.",
              categories: [.violent, .robbery, .family],
              thresholdDelta: -2,
              evidence: EvidenceSeed(.digital, 2, "Threatening Message", "A text from {DL}'s number days earlier: \"You'll regret this. I mean it.\""),
              needsVictim: true,
              requires: ["threat", "threatened", "kill", "killed", "warned", "shouted", "yelled", "swore"]),
        AddOn(lawID: "felonFirearm",
              specification: "Had a handgun even though {D.he} has a prior felony conviction, which bars {D.him} from owning one.",
              categories: [.violent, .robbery, .drugs, .publicOrder],
              thresholdDelta: -1,
              evidence: EvidenceSeed(.physical, 2, "Recovered Handgun", "A loaded 9mm handgun recovered when {DL} was searched.", .search),
              needsFelonyPrior: true,
              excludedKeys: ["felonGun", "hiddenGun"],
              requires: ["gun", "guns", "pistol", "pistols", "firearm", "firearms", "rifle", "shotgun", "handgun", "revolver"]),
        AddOn(lawID: "concealedWeapon",
              specification: "Carried a handgun hidden on {D.his} person in public, away from {D.his} own home, without a concealed handgun permit.",
              categories: [.violent, .robbery, .drugs, .publicOrder],
              thresholdDelta: -2,
              evidence: EvidenceSeed(.physical, 1, "Pistol on Defendant", "A small pistol found hidden under {DL}'s jacket when {D.he} was searched.", .search),
              excludedKeys: ["felonGun", "hiddenGun", "unsecuredGun"],
              requires: ["gun", "guns", "pistol", "pistols", "firearm", "firearms", "rifle", "shotgun", "handgun", "revolver"]),
        AddOn(lawID: "injuryPersonalProperty",
              specification: "Deliberately damaged property belonging to {V} during the incident described in the first count.",
              categories: [.violent, .robbery, .family],
              thresholdDelta: -3,
              evidence: EvidenceSeed(.physical, 1, "Damaged Property", "Photographs of the damage to {V}'s property, with a repair estimate of $640."),
              needsVictim: true,
              requires: ["damag", "smash", "windshield", "shatter", "slash", "vandal", "wreck", "dented", "keyed"]),
        AddOn(lawID: "possStolen",
              specification: "Possessed property belonging to {V}, knowing, or having good reason to know, it was stolen.",
              categories: [.property, .robbery],
              thresholdDelta: -1,
              evidence: EvidenceSeed(.physical, 2, "Items Identified by Owner", "{V} identified items found in {DL}'s possession as {V.his} property.", .search),
              needsVictim: true,
              requires: ["stole", "stolen", "theft", "robbed", "burglar", "larceny", "pawn", "shoplift"]),
        AddOn(lawID: "injuryRealProperty",
              specification: "Deliberately damaged the door and window frame of the building during the break-in.",
              categories: [.property],
              thresholdDelta: -2,
              evidence: EvidenceSeed(.physical, 1, "Pry Marks", "Fresh pry marks on the door frame, photographed the morning after."),
              requires: ["door", "window", "pry", "pried", "prying", "break-in", "broke in", "burglar", "fence", "wall"]),
        AddOn(lawID: "possParaphernalia",
              specification: "Had a glass pipe and a digital scale meant for use with illegal drugs.",
              categories: [.drugs],
              thresholdDelta: -3,
              evidence: EvidenceSeed(.physical, 1, "Pipe and Scale", "A glass pipe with burnt residue and a digital scale, found during the search.", .search),
              requires: ["pipe", "paraphernalia", "scale", "syringe", "needle", "needles", "smoked", "injected"]),
        AddOn(lawID: "possMarijuana",
              specification: "Possessed less than one-half ounce of marijuana.",
              categories: [.drugs, .traffic],
              thresholdDelta: -3,
              evidence: EvidenceSeed(.forensic, 1, "Green Plant Material", "A small bag of plant material, 4.1 grams. The lab report doesn't measure THC concentration.", .search),
              requires: ["marijuana", "cannabis", "weed"]),
        AddOn(lawID: "dwlr",
              specification: "Drove on a public road while {D.his} driver's license was revoked.",
              categories: [.traffic, .drugs],
              thresholdDelta: -3,
              evidence: EvidenceSeed(.document, 1, "DMV Record", "A certified DMV record showing {DL}'s license revoked, with a notice mailed to an old address."),
              requires: ["drive", "driving", "driver", "drove", "driven", "car", "truck", "vehicle", "highway", "traffic stop", "pulled over"]),
        AddOn(lawID: "obstruction",
              specification: "Destroyed records after learning of the investigation, to keep police from finding them.",
              categories: [.whiteCollar, .cyber],
              thresholdDelta: -1,
              evidence: EvidenceSeed(.digital, 2, "Deleted Files", "Forensic recovery shows records deleted from {DL}'s work computer after {D.he} learned of the investigation."),
              requires: ["deleted", "shredded", "destroyed", "wiped", "erased", "backdated", "altered the records", "hid the records", "covered up"]),
        AddOn(lawID: "identityTheft",
              specification: "Used {V}'s personal information to open accounts without {V.his} permission.",
              categories: [.whiteCollar],
              thresholdDelta: 0,
              evidence: EvidenceSeed(.document, 2, "Account Applications", "Two credit applications in {V}'s name, listing {DL}'s mailing address."),
              needsVictim: true,
              requires: ["identity", "credit", "account", "social security", "bank"]),
        AddOn(lawID: "cyberstalking",
              specification: "Repeatedly sent messages to {V} meant to harass or frighten {V.him}.",
              categories: [.cyber],
              thresholdDelta: -2,
              evidence: EvidenceSeed(.digital, 1, "Message Log", "Forty-one messages to {V} over nine days, most of them after {V.he} blocked {DL}'s first account."),
              needsVictim: true,
              requires: ["message", "text", "texts", "texted", "texting", "email", "online", "social media", "stalk", "harass"])
    ]

    /// Charges for taking the property itself.
    private static func takes(_ lawID: String) -> Bool {
        let id = lawID.lowercased()
        return id.contains("larceny") || id.contains("robbery") || id.contains("embezzle")
    }

    /// Picks extra counts that fit the template, so more cases carry several charges.
    /// Officers, deputies, and troopers may carry concealed (G.S. 14-269(b)), so a concealed-weapon count never fits them.
    static func isLawEnforcement(_ occupation: String) -> Bool {
        let o = occupation.lowercased()
        return ["police", "officer", "deputy", "trooper", "sheriff", "detective", "sergeant", "lieutenant", "corporal", "agent"].contains { o.contains($0) }
            && !o.contains("probation") && !o.contains("loan") && !o.contains("compliance") && !o.contains("call center") && !o.contains("real estate")
            && !o.contains("insurance") && !o.contains("travel") && !o.contains("sales") && !o.contains("customer service") && !o.contains("security")
    }

    /// Whole-word matching, so "gun" never matches inside a surname like Gunter or a word like "begun".
    /// A short word must match a whole word; one of five or more letters may also start a longer word ("damag" for damaged).
    /// Words with a space or hyphen are matched as written.
    static func matches(_ facts: String, _ word: String) -> Bool {
        if word.contains(" ") || word.contains("-") { return facts.contains(word) }
        return facts.split(whereSeparator: { !$0.isLetter }).contains { token in token == word || (word.count >= 5 && token.hasPrefix(word)) }
    }

    static func pickAddOns(for t: CaseTemplate, hasFelonyPrior: Bool, existing: Set<String>, lawEnforcement: Bool = false,
                           filledFacts: String? = nil, rng: inout SeededRNG) -> [AddOn] {
        // What the case itself says: its summaries, its charge and its evidence.
        let facts = (filledFacts ?? (t.summaries + [t.specification] + t.prosecutionEvidence.flatMap { [$0.title, $0.detail] }).joined(separator: " ")).lowercased()
        let fitting = addOns.filter { addOn in
            addOn.categories.contains(t.category)
                && !existing.contains(addOn.lawID)
                && addOn.lawID != t.primaryLaw && addOn.lawID != t.lesserLaw
                && !addOn.excludedKeys.contains(t.key)
                // Stalking charges already cover the pattern of contact; a second stalking count would double it.
                && !(addOn.lawID == "cyberstalking" && t.primaryLaw.lowercased().contains("stalking"))
                && (!addOn.needsVictim || t.hasVictim)
                && (addOn.requires.isEmpty || addOn.requires.contains { matches(facts, $0) })
                && !addOn.forbids.contains { matches(facts, $0) }
                && (!addOn.needsFelonyPrior || hasFelonyPrior)
                && !(lawEnforcement && addOn.lawID == "concealedWeapon")
                // A defendant can't be convicted of both stealing goods and possessing the same stolen goods (State v. Perry).
                && !(addOn.lawID == "possStolen" && ([t.primaryLaw, t.lesserLaw ?? ""] + Array(existing)).contains { takes($0) })
        }
        guard !fitting.isEmpty else { return [] }
        let roll = Double.random(in: 0..<1, using: &rng)
        let count = roll < 0.15 ? 0 : (roll < 0.45 ? 1 : (roll < 0.75 ? 2 : (roll < 0.92 ? 3 : 4)))
        return rng.pick(fitting, count: min(count, fitting.count))
    }

    // MARK: Complications for cases on the line

    struct Complication {
        let side: Side
        let evidence: EvidenceSeed
        /// Paper crimes (fraud, computer) get their own set.
        let paper: Bool
        /// Only for these kinds of case (nil means any).
        var categories: [LawCategory]? = nil
        /// Words at least one of which the case itself must contain, so a complication never invents what the case lacks.
        var requires: [String] = []
    }

    static let complications: [Complication] = [
        // Points toward the defense
        Complication(side: .defense, evidence: EvidenceSeed(.forensic, 3, "Second DNA Profile", "The lab also found a second, unidentified person's DNA on the same item. It was never run through the database."), paper: false, categories: [.violent, .robbery, .property], requires: ["dna","swab","blood","hair","saliva","sweat","fingerprint","forensic"]),
        Complication(side: .defense, evidence: EvidenceSeed(.digital, 3, "Phone Location Gap", "Phone records place {DL}'s phone across town 14 minutes before the incident. The drive takes at least 12 minutes without traffic."), paper: false, categories: [.violent, .robbery, .property]),
        Complication(side: .defense, evidence: EvidenceSeed(.document, 3, "Uninvestigated Tip", "A Crime Stoppers tip named another person, {ALT}, who matches the description. Detectives never followed up."), paper: false, categories: [.violent, .robbery, .property]),
        Complication(side: .defense, evidence: EvidenceSeed(.video, 2, "Missing Bodycam Minutes", "The first eleven minutes of the responding officer's bodycam were never uploaded. The department says the battery died."), paper: false, requires: ["officer","deputy","trooper","bodycam","body camera","police","arrest","stop"]),
        Complication(side: .defense, evidence: EvidenceSeed(.document, 2, "Witness's Second Statement", "A State's witness gave a second written statement saying, \"I'm not as sure as I was. It happened fast.\""), paper: false, categories: [.violent, .robbery, .property, .publicOrder], requires: ["witness","saw","eyewitness","identif","described","neighbor","clerk"]),
        Complication(side: .defense, evidence: EvidenceSeed(.digital, 3, "Shared Credentials", "Audit logs show three other employees used the same login during the relevant months."), paper: true),
        Complication(side: .defense, evidence: EvidenceSeed(.document, 3, "Supervisor's Approval", "An email from a supervisor appears to approve the transactions the State calls theft."), paper: true),
        Complication(side: .defense, evidence: EvidenceSeed(.document, 2, "Accounting Errors", "The State's forensic accountant corrected their own totals twice before trial."), paper: true),
        // Points toward the State
        Complication(side: .prosecution, evidence: EvidenceSeed(.statement, 3, "Jail Phone Call", "On a recorded jail call after the arrest, {DL} told a relative not to talk to anyone about what happened."), paper: false),
        Complication(side: .prosecution, evidence: EvidenceSeed(.statement, 2, "Two Different Stories", "{DL} told the first officer one account of the evening, and told the detective a different one an hour later."), paper: false),
        Complication(side: .prosecution, evidence: EvidenceSeed(.document, 3, "Gas Station Receipt", "A receipt from {DL}'s debit card, timestamped nine minutes before the incident, from a business a few blocks from the scene."), paper: false, categories: [.violent, .robbery, .property]),
        Complication(side: .prosecution, evidence: EvidenceSeed(.digital, 2, "Deleted Account", "{DL} deleted social media accounts the night of the incident and changed phone numbers two days later."), paper: false),
        Complication(side: .prosecution, evidence: EvidenceSeed(.document, 3, "Spending Records", "Bank records show {DL} paid off a car loan and two credit cards in the same months the money went missing."), paper: true),
        Complication(side: .prosecution, evidence: EvidenceSeed(.digital, 2, "After-Hours Logins", "Every disputed transaction was entered between 11 p.m. and 2 a.m. from {DL}'s home IP address."), paper: true)
    ]

    /// One complication on each side, so a close case pulls both ways.
    static func pickComplications(for t: CaseTemplate, filledFacts: String? = nil, rng: inout SeededRNG) -> [Complication] {
        let paper = t.category == .whiteCollar || t.category == .cyber
        let facts = (filledFacts ?? (t.summaries + [t.specification] + t.prosecutionEvidence.flatMap { [$0.title, $0.detail] }).joined(separator: " ")).lowercased()
        let pool = complications.filter {
            $0.paper == paper && ($0.categories?.contains(t.category) ?? true)
                && ($0.requires.isEmpty || $0.requires.contains { matches(facts, $0) })
        }
        let defense = pool.filter { $0.side == .defense }
        let state = pool.filter { $0.side == .prosecution }
        var picks: [Complication] = []
        if !defense.isEmpty { picks.append(rng.pick(defense)) }
        if !state.isEmpty { picks.append(rng.pick(state)) }
        return picks
    }
}
