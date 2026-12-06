import Foundation

/// A second count that is written into the case, not guessed from it: the count, the sentence that states what happened,
/// and an exhibit that shows it. Used when the story itself supports no other second count, so the case file says
/// exactly what the extra charge rests on and the count never stands on facts the case does not state.
/// Facts are attributed to the officer, the victim or a bystander, so a defendant who denies them is still a fair dispute.
enum GroundedCharges {
    struct Pick {
        let lawID: String
        let specification: String
        /// The sentence added to the case summary and the State's opening.
        let fact: String
        let evidence: EvidenceSeed
        let delta: Int
    }

    private static let homicides: Set<String> = ["murder1", "murder2", "volManslaughter", "invManslaughter", "felonyDBV", "misdDBV", "deathByDistribution"]
    private static let threatLaws: Set<String> = ["communicatingThreats", "stalking", "stalkingFelony", "stalkingCourtOrder", "cyberstalking", "massViolenceThreat", "witnessIntimidation", "extortion", "dvpoViolation"]
    private static let scenelessLaws: Set<String> = ["perjury", "falseReport", "obstruction", "resisting", "fleeing", "assaultLEO", "impersonatingLEO", "interferingEmergency"]
    private static let careLaws: Set<String> = ["childAbuseMisd", "felonyChildAbuse", "patientNeglect", "firearmStorage", "transportChild", "animalCruelty"]
    private static let remoteWords = ["online", "email", "text message", "voicemail", "group chat", "posted", "prepaid phone", "anonymous", "under oath", "testif", "hearing", "claim to", "invoice"]
    private static let publicWords = ["street", "parking", "store", "restaurant", " bar", "park", "public", "stadium", "field", "school", "mall", "gas station", "bus", "hospital", "church", "road", "lobby", "gym", "festival", "game"]

    /// The extra count for a case that would otherwise have one charge, or nil when nothing honest fits (a child-care case, say).
    static func pick(law: String, category: LawCategory, hasVictim: Bool, victimDies: Bool, text: String, rng: inout SeededRNG) -> Pick? {
        let t = text.lowercased()
        func has(_ words: [String]) -> Bool { words.contains(where: t.contains) }
        let homicide = homicides.contains(law) || victimDies
        let remote = has(remoteWords)
        let still = has(["asleep", "sleeping", "unconscious", "dead on arrival"])
        let scene: Set<LawCategory> = [.violent, .robbery, .property, .drugs, .publicOrder, .traffic, .family]
        var options: [Pick] = []

        if scene.contains(category) && !homicide && !remote && !still && !scenelessLaws.contains(law) && (!careLaws.contains(law) || law == "animalCruelty") && !has(["cooperat", "complied", "calmly"])
            && has(["deputy", "officer", "trooper", "police", "sheriff"]) && has(["arrived", "responded", "stopped", "pulled over", "caught", "arrested", "chase", "pursu", "found him", "found her", "found them", "entered", "inspected", "investigat", "deputies came", "deputy came", "officers came", "police came", "called deputies", "called police", "called 911", "was called"]) {
            options.append(Pick(lawID: "resisting",
                specification: "Resisted the officers who responded, on or about {DATE}, by ignoring their orders and pulling away while being handcuffed.",
                fact: "The responding officer's report says {DL} ignored repeated orders to stop and step back, and pulled away while being handcuffed.",
                evidence: EvidenceSeed(.document, 2, "Officer's Report", "The responding officer's report says {DL} ignored repeated orders and pulled away while being handcuffed."),
                delta: 2))
        }
        if [.violent, .robbery, .property, .publicOrder, .family].contains(category) && !homicide && !remote && !still
            && !law.hasPrefix("injury") && !law.hasPrefix("arson") && law != "burningBuildings" && !careLaws.contains(law) && !scenelessLaws.contains(law) {
            if category == .violent || category == .family {
                if hasVictim {
                    options.append(Pick(lawID: "injuryPersonalProperty",
                        specification: "Deliberately smashed {V}'s phone during the incident described in Count 1, on or about {DATE}.",
                        fact: "According to {V}, {DL} also smashed {V.his} phone on the ground during the incident, and it cost $350 to replace.",
                        evidence: EvidenceSeed(.physical, 2, "Smashed Phone", "A phone with a shattered screen and a cracked case; {V} says it cost $350 to replace."),
                        delta: 2))
                }
            } else if category == .property && ["felonyLarceny", "misdLarceny", "burglary1", "burglary2", "feloniousBE", "breakingVehicle", "larcenyFirearm"].contains(law) && has(["home", "house", "shed", "car ", "vehicle", "store", "building", "garage", "truck", "apartment"]) {
                options.append(Pick(lawID: "injuryPersonalProperty",
                    specification: "Deliberately broke a window at the scene of the incident described in Count 1, on or about {DATE}, causing about $400 in damage.",
                    fact: "According to {V}, {DL} also broke a window at the scene, which cost about $400 to replace.",
                    evidence: EvidenceSeed(.physical, 2, "Broken Window", "Photographs of a broken window at the scene, with a $400 repair estimate."),
                    delta: 2))
            }
        }
        if hasVictim && !homicide && !still && !remote && [.violent, .family, .robbery].contains(category)
            && !law.hasPrefix("arson") && law != "burningBuildings" && !law.hasPrefix("injury") && !threatLaws.contains(law) && !careLaws.contains(law) && !scenelessLaws.contains(law) {
            options.append(Pick(lawID: "communicatingThreats",
                specification: "Threatened {V} on or about {DATE} by telling {V.him} {V.he} would be sorry if {V.he} reported what happened.",
                fact: "According to {V}, {DL} told {V.him} {V.he} would be sorry if {V.he} reported what happened.",
                evidence: EvidenceSeed(.statement, 2, "Victim's Account of the Warning", "{V} told the officer that {DL} warned {V.him} not to report what happened."),
                delta: 2))
        }
        if hasVictim && category == .cyber && !homicide && !threatLaws.contains(law) {
            options.append(Pick(lawID: "communicatingThreats",
                specification: "Threatened {V} on or about {DATE} by messaging {V.him} to drop it or face consequences.",
                fact: "According to {V}, {DL} also messaged {V.him} afterward, telling {V.him} to drop it or face consequences.",
                evidence: EvidenceSeed(.digital, 2, "Follow-Up Message", "A message from {DL}'s account to {V}: \"Drop it, or you'll be sorry.\""),
                delta: 2))
        }
        if ((category == .publicOrder && has(publicWords)) || (category == .violent && has(publicWords))) && !homicide && !remote && !still
            && law != "disorderly" && law != "riot" && !careLaws.contains(law) && !["perjury", "falseReport", "interferingEmergency"].contains(law) {
            options.append(Pick(lawID: "disorderly",
                specification: "Engaged in disorderly conduct in a public place on or about {DATE} by yelling and cursing at onlookers.",
                fact: "Bystanders told officers {DL} was yelling and cursing loudly in front of onlookers until the officers arrived.",
                evidence: EvidenceSeed(.statement, 1, "Bystander Statement", "A bystander told the officer {DL} was yelling and cursing in front of a crowd until officers arrived."),
                delta: 2))
        }
        if category == .property && hasVictim && !homicide && ["felonyLarceny", "misdLarceny", "larcenyFirearm", "injuryPersonalProperty", "injuryRealProperty", "arson1", "arson2", "burningBuildings"].contains(law) {
            options.append(Pick(lawID: "trespass2",
                specification: "Went onto {V}'s property on or about {DATE} after being told not to.",
                fact: "According to {V}, {V.he} had told {DL} not to come onto the property after an earlier dispute.",
                evidence: EvidenceSeed(.statement, 1, "Earlier Warning", "{V} told the officer {V.he} had warned {DL} to stay off the property."),
                delta: 2))
        }
        if category == .property && law == "larcenyMerchant" {
            options.append(Pick(lawID: "trespass2",
                specification: "Entered the store on or about {DATE} after being banned from it in writing.",
                fact: "The store manager says {DL} had been banned from the store in writing after an earlier incident.",
                evidence: EvidenceSeed(.document, 2, "Trespass Notice", "A written notice banning {DL} from the store, signed by the manager."),
                delta: 2))
        }
        if category == .drugs && law != "possParaphernalia" && law != "possMarijuana" && !has(["no drugs", "nothing was found"]) {
            options.append(Pick(lawID: "possParaphernalia",
                specification: "Had a glass pipe and a digital scale meant for use with illegal drugs.",
                fact: "Officers say a glass pipe and a digital scale were found with the drugs.",
                evidence: EvidenceSeed(.physical, 1, "Pipe and Scale", "A glass pipe with burnt residue and a digital scale, found with the drugs."),
                delta: 1))
        }
        if category == .traffic && !law.hasPrefix("dwlr") && !has(["license was revoked", "revoked for", "vessel", "boat", "ferry", "lake", "river"]) && has(["car", "truck", "driv", "motorcycle", "highway", "road"]) && !homicide {
            options.append(Pick(lawID: "dwlr",
                specification: "Drove on a public road while {D.his} driver's license was revoked.",
                fact: "A records check showed {DL}'s license had been revoked after an earlier offense.",
                evidence: EvidenceSeed(.document, 2, "DMV Record", "A certified DMV record showing {DL}'s license revoked, with notice mailed to {D.his} address."),
                delta: 1))
        }
        if law == "possStolen" && !old0(t) {
            options.append(Pick(lawID: "obstruction",
                specification: "Hid property connected to the incident in Count 1, on or about {DATE}, to keep police from finding it.",
                fact: "Investigators say {DL} moved some of the items to a relative's garage after learning police were asking about them.",
                evidence: EvidenceSeed(.statement, 2, "Relative's Statement", "A relative told the detective {DL} asked to store some boxes in the garage the week police began asking questions."),
                delta: 3))
        }
        let old = has(["decades", "years ago", "cold case", "1980", "1990", "19th"])
        if ([.violent, .robbery, .property, .drugs, .whiteCollar, .cyber].contains(category) || ["perjury", "falseReport"].contains(law))
            && law != "obstruction" && law != "trespass2" && !old {
            if [.whiteCollar, .cyber].contains(category) || ["perjury", "falseReport"].contains(law) {
                options.append(Pick(lawID: "obstruction",
                    specification: "Deleted messages and records connected to the incident in Count 1, on or about {DATE}, to keep police from finding them.",
                    fact: "Investigators say that after learning police were looking into it, {DL} deleted messages and records connected to the case.",
                    evidence: EvidenceSeed(.digital, 2, "Deletion Records", "Records show messages and files deleted from {DL}'s phone and computer the day {D.he} learned police were involved."),
                    delta: 3))
            } else if ["awdw", "aisi", "awdwisi", "awdwik", "awdwikisi", "attemptedMurder1", "strangulation", "commonLawRobbery", "dangerousRobbery", "conspiracyRobbery", "kidnapping1", "kidnapping2", "dischargingOccupied", "murder1", "murder2", "volManslaughter", "invManslaughter"].contains(law) {
                options.append(Pick(lawID: "obstruction",
                    specification: "Threw away clothing and cleaned a vehicle connected to the incident in Count 1, on or about {DATE}, to keep police from finding evidence.",
                    fact: "Investigators say {DL} threw away the clothes {D.he} had been wearing and had the vehicle cleaned before police could look at it.",
                    evidence: EvidenceSeed(.physical, 2, "Discarded Clothing", "Clothing matching {DL}'s description was recovered from a dumpster near {D.his} home."),
                    delta: 3))
            } else if ["felonyLarceny", "misdLarceny", "burglary1", "burglary2", "feloniousBE", "breakingVehicle", "larcenyFirearm", "pwisd", "saleSchedII", "deliverSchedII", "traffickingCocaine", "traffickingOpioid", "traffickingOpioid28"].contains(law) {
                options.append(Pick(lawID: "obstruction",
                    specification: "Deleted messages and got rid of items connected to the incident in Count 1, on or about {DATE}, to keep police from finding them.",
                    fact: "Investigators say that after learning police were looking into it, {DL} deleted messages and threw away items connected to the incident.",
                    evidence: EvidenceSeed(.digital, 2, "Deletion Records", "Records show messages deleted from {DL}'s phone the day {D.he} learned police were involved."),
                    delta: 3))
            }
        }
        return options.isEmpty ? nil : rng.pick(options)
    }

    private static func old0(_ t: String) -> Bool { ["decades", "years ago", "cold case"].contains { t.contains($0) } }

    /// Paper crimes can still be covered up; nothing is excluded, but the hook keeps room to refuse a case later.
    private static func remoteOnlyPaper(_ category: LawCategory, _ t: String) -> Bool { false }
}
