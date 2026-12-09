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
    private static let publicWords = ["street", "parking", "store", "restaurant", " bar", "the park", "city park", "public", "stadium", "field", "school", "mall", "gas station", "bus", "hospital", "church", "roadside", "lobby", "gym", "festival", "game"]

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
        if hasVictim && !homicide && !still && !remote && ([.violent, .family, .robbery].contains(category) || (category == .publicOrder && law == "disorderly"))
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
            && law != "disorderly" && law != "riot" && !law.lowercased().contains("strangul") && !law.lowercased().contains("awdwik")
            && !has(["kitchen", "apartment", "bedroom", "living room", "residence", "his home", "her home", "their home", "the home", "warrant", "raid", "no-knock"]) && !careLaws.contains(law) && !["perjury", "falseReport", "interferingEmergency"].contains(law) {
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
        if category == .drugs && law != "possParaphernalia" && !law.lowercased().contains("marijuana") && !has(["no drugs", "nothing was found"])
            && has(["pipe", "scale", "syringe", "needle", "baggie", "smoked", "inject", "snort", "crack", "dealer", "selling", "sold "])
            && !has(["hold them", "hold the", "to hold", "roommate", "mailed", "envelope", "prescription", "friend asked"]) {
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
        // A concealed handgun, where the case says the gun was kept out of sight.
        let gunWords = ["handgun", "pistol", "revolver", "firearm", " gun"]
        if [.violent, .robbery, .drugs, .publicOrder].contains(category) && !homicide && has(gunWords)
            && has(["waistband", "in a pocket", "in his pocket", "in her pocket", "concealed", "glove box", "glovebox", "center console", "under the seat", "in a purse", "in a backpack", "under his jacket", "under her jacket"])
            && !["concealedWeapon", "felonFirearm", "firearmStorage", "assaultPointingGun", "dischargingOccupied", "larcenyFirearm", "dangerousRobbery"].contains(law) {
            options.append(Pick(lawID: "concealedWeapon",
                specification: "Carried a concealed handgun without a permit, on or about {DATE}.",
                fact: "Officers say the gun was kept out of sight on {DL}, and {DL} had no concealed-carry permit.",
                evidence: EvidenceSeed(.physical, 2, "Concealed Handgun", "A handgun recovered from where it was kept out of sight; the sheriff's records show no concealed-carry permit for {DL}."),
                delta: 2))
        }
        // Reckless driving beside a driving charge, where the case describes the driving.
        if category == .traffic && !["recklessDriving", "hitAndRunProperty", "fleeing"].contains(law)
            && has(["speed", "racing", "swerv", "weav", "ran a red", "red light", "stop sign", "wrong side", "passing", "tailgat", "fishtail"])
            && has(["stopped", "pulled over", "traffic stop", "pulled him over", "pulled her over"]) && !homicide && !still && !has(["slumped", "parked", "idling"]) {
            options.append(Pick(lawID: "recklessDriving",
                specification: "Drove recklessly, with no regard for the safety of others, on or about {DATE}.",
                fact: "The officer says {DL}'s driving before the stop put other drivers at risk.",
                evidence: EvidenceSeed(.document, 2, "Officer's Report on the Driving", "The officer's report describes {DL}'s driving before the stop and the other cars that had to brake or swerve."),
                delta: 2))
        }
        // A child in the car with an impaired driver.
        if ["dwi", "habitualDWI", "dwlrImpaired"].contains(law)
            && has(["child", "children", "kids", "toddler", "infant", "her son", "his son", "daughter"])
            && has(["in the car", "in the back", "in the vehicle", "back seat", "car seat", "passenger"]) {
            options.append(Pick(lawID: "childAbuseMisd",
                specification: "Drove while impaired with a child in the vehicle, on or about {DATE}.",
                fact: "The officer says a child was riding in the vehicle while {DL} was driving impaired.",
                evidence: EvidenceSeed(.statement, 2, "Officer's Account of the Child", "The officer wrote that a child was in the vehicle when {DL} was stopped."),
                delta: 2))
        }
        // A forged item the case says was passed or cashed.
        if law == "forgery" && has(["cashed", "passed", "deposited", "presented", "handed", "used the"]) {
            options.append(Pick(lawID: "uttering",
                specification: "Offered the forged item as genuine, knowing it was false, on or about {DATE}.",
                fact: "The records show {DL} presented the forged item for payment.",
                evidence: EvidenceSeed(.document, 2, "Record of the Transaction", "A record of the transaction in which {DL} presented the forged item for payment."),
                delta: 2))
        }
        // Counts that belong to the kind of crime, stated through the officer, the records or the victim.
        if ["embezzlement", "embezzlement100k"].contains(law) && hasVictim && !has(["signed", "signature"]) {
            options.append(Pick(lawID: "forgery",
                specification: "Signed another person's name on checks drawn on the account, without authority, on or about {DATE}.",
                fact: "According to {V}, two checks drawn on the account were signed with a name that nobody had authorized.",
                evidence: EvidenceSeed(.document, 2, "Signed Checks", "Two checks drawn on the account, signed with a name that nobody had authority to sign."),
                delta: 2))
        }
        if law == "exploitationElder" && hasVictim {
            options.append(Pick(lawID: "falsePretenses",
                specification: "Got {V} to hand over money by falsely saying it was needed for bills, on or about {DATE}.",
                fact: "According to {V}, {DL} said the money was needed for bills and then used it for other things.",
                evidence: EvidenceSeed(.statement, 2, "Victim's Account of the Request", "{V} told the investigator that {DL} asked for the money to pay bills."),
                delta: 2))
        }
        if ["cardFraud", "identityTheft"].contains(law) && hasVictim && !has(["bought", "purchased", "ordered"]) {
            options.append(Pick(lawID: "falsePretenses",
                specification: "Obtained goods by using another person's account information, on or about {DATE}.",
                fact: "Store records show purchases made with {V}'s account information that {V} never authorized.",
                evidence: EvidenceSeed(.document, 2, "Purchase Records", "Store records of purchases made with {V}'s account information that {V} did not authorize."),
                delta: 2))
        }
        if law == "possStolen" && has(["pawn", "sold", "sell", "resale", "listing", "marketplace", "online"]) {
            options.append(Pick(lawID: "falsePretenses",
                specification: "Obtained money by falsely presenting the items as {D.his} own to sell, on or about {DATE}.",
                fact: "A buyer told the investigator that {DL} presented the items as {D.his} own when selling them.",
                evidence: EvidenceSeed(.statement, 2, "Buyer's Statement", "The person who bought the items says {DL} said they were {D.his} to sell."),
                delta: 2))
        }
        if law == "disorderly" && has(["store", " bar", "restaurant", "gas station", "mall", "church", "school", "gym", "hospital", "lobby", "office"]) {
            options.append(Pick(lawID: "trespass2",
                specification: "Stayed at the location after being told to leave, on or about {DATE}.",
                fact: "The manager says {DL} was told to leave and refused until deputies arrived.",
                evidence: EvidenceSeed(.statement, 1, "Manager's Statement", "The manager told the officer that {DL} was asked to leave and would not go."),
                delta: 2))
        }
        if ["communicatingThreats", "animalCruelty", "trespass2"].contains(law) && hasVictim && !has(["no trespass", "banned"])
            && has(["home", "house", "yard", "property", "porch", "driveway", "door", "fence"]) && law != "trespass2" {
            options.append(Pick(lawID: "trespass2",
                specification: "Went onto {V}'s property on or about {DATE} after being told not to.",
                fact: "According to {V}, {V.he} had told {DL} not to come onto the property.",
                evidence: EvidenceSeed(.statement, 1, "Earlier Warning", "{V} told the officer {V.he} had warned {DL} to stay off the property."),
                delta: 2))
        }
        if law == "trespass2" && hasVictim && has(["broke", "broken", "damag", "smash", "kicked", "cut the", "fence", "lock", "door", "window"]) {
            options.append(Pick(lawID: "injuryRealProperty",
                specification: "Damaged {V}'s property while on it, on or about {DATE}.",
                fact: "According to {V}, {DL} damaged part of the property while there.",
                evidence: EvidenceSeed(.physical, 2, "Damage to the Property", "Photographs of the damage to {V}'s property, with a repair estimate."),
                delta: 2))
        }
        if ["murder1", "murder2", "volManslaughter"].contains(law) && has(["body", "remains"]) && has(["dumped", "wrapped", "trunk", "woods", "river", "buried", "moved the", "drove the"]) && !old0(t) {
            options.append(Pick(lawID: "concealingDeath",
                specification: "Concealed the death described in Count 1 by moving and hiding the body, on or about {DATE}.",
                fact: "Investigators say the body was moved after the killing and left where it was not likely to be found.",
                evidence: EvidenceSeed(.physical, 2, "Where the Body Was Found", "The scene report shows the body was found some distance from where the victim was last seen alive."),
                delta: 3))
        }
        if ["murder1", "murder2", "volManslaughter", "invManslaughter"].contains(law) && has(["wallet", "purse", "phone", "cash", "jewelry", "keys"]) && has(["missing", "taken", "took", "stole", "gone"]) {
            options.append(Pick(lawID: "misdLarceny",
                specification: "Took the victim's belongings during the incident described in Count 1, on or about {DATE}.",
                fact: "Investigators say items belonging to the victim were missing from the scene and later found with {DL}.",
                evidence: EvidenceSeed(.physical, 2, "Victim's Belongings", "An item belonging to the victim was recovered from a place connected to {DL}."),
                delta: 2))
        }
        if law == "falseReport" && has(["911", "dispatch", "emergency", "deputies were sent", "responded to"]) {
            options.append(Pick(lawID: "interferingEmergency",
                specification: "Interfered with emergency services by making the false report described in Count 1, on or about {DATE}, sending responders to a call that was not real.",
                fact: "Dispatch records show units were sent out on the call and tied up while the report was checked.",
                evidence: EvidenceSeed(.document, 2, "Dispatch Records", "Dispatch records list the units sent on the call and the time they spent on it."),
                delta: 2))
        }
        if law == "extortion" && hasVictim && has(["photo", "image", "video", "nude", "picture"]) {
            options.append(Pick(lawID: "privateImages",
                specification: "Threatened to share private images of {V}, on or about {DATE}, to force {V.him} to comply.",
                fact: "According to {V}, {DL} said the images would be sent to {V.his} family unless the demand was met.",
                evidence: EvidenceSeed(.digital, 2, "Record of the Demand", "{V} kept a record of the demand in which {DL} says what would happen to the images."),
                delta: 2))
        }
        if law == "extortion" && hasVictim && has(["account", "password", "hacked", "laptop", "locked", "phone"]) && !has(["photo", "image", "nude"]) {
            options.append(Pick(lawID: "accessingComputers",
                specification: "Got into {V}'s account or device without permission, on or about {DATE}, in the course of the incident in Count 1.",
                fact: "According to {V}, {DL} used {V.his} password without permission to get into the account.",
                evidence: EvidenceSeed(.digital, 2, "Account Access Log", "The account's access log shows a sign-in from a device {V} did not recognize."),
                delta: 2))
        }
        if law == "recklessDriving" && has(["license", "suspended", "revoked"]) {
            options.append(Pick(lawID: "dwlr",
                specification: "Drove on a public road on or about {DATE} while {D.his} license was revoked.",
                fact: "The officer's records check showed {DL}'s license was revoked at the time.",
                evidence: EvidenceSeed(.document, 2, "License Record", "A state record showing {DL}'s license status on the date of the stop."),
                delta: 1))
        }
        if ["disorderly", "communicatingThreats"].contains(law) && hasVictim && has(["shoved", "pushed", "swung", "grabbed", "punched", "lunged", "threw a", "slapped"]) && !has(["asleep", "accident"]) {
            options.append(Pick(lawID: "simpleAssault",
                specification: "Assaulted {V} by putting hands on {V.him} during the incident, on or about {DATE}.",
                fact: "According to {V}, {DL} grabbed and shoved {V.him} during the confrontation.",
                evidence: EvidenceSeed(.statement, 2, "{V}'s Statement", "{V} told the officer that {DL} grabbed and shoved {V.him}."),
                delta: 2))
        }
        if ["disorderly", "communicatingThreats", "animalCruelty", "trespass2", "possStolen"].contains(law) && has(["gun", "pistol", "handgun"]) && has(["pocket", "waistband", "jacket", "under the seat", "glove box", "concealed"]) {
            options.append(Pick(lawID: "concealedWeapon",
                specification: "Carried a concealed handgun on {D.his} person on or about {DATE}.",
                fact: "The officer says a handgun was found hidden on {DL} when {D.he} was searched.",
                evidence: EvidenceSeed(.physical, 2, "Handgun", "The handgun taken from {DL}, with the officer's note of where it was found."),
                delta: 2))
        }
        if ["embezzlement", "embezzlement100k"].contains(law) && category == .whiteCollar && !has(["forg"]) {
            options.append(Pick(lawID: "falsePretenses",
                specification: "Obtained money by recording the payments as ordinary business expenses, on or about {DATE}, when they were not.",
                fact: "The auditor says the payments were entered in the books as ordinary expenses that had no matching invoices.",
                evidence: EvidenceSeed(.document, 2, "Expense Entries", "The ledger entries for the payments, with the auditor's note that no invoices match them."),
                delta: 2))
        }
        if law == "communicatingThreats" && hasVictim && !remote && !still {
            options.append(Pick(lawID: "injuryPersonalProperty",
                specification: "Damaged {V}'s car during the incident described in Count 1, on or about {DATE}, by kicking it and leaving a dent.",
                fact: "According to {V}, {DL} kicked {V.his} car as {D.he} left and left a dent in the door.",
                evidence: EvidenceSeed(.physical, 2, "Dented Car Door", "Photographs of a dent in the car door, with a repair estimate of about $450."),
                delta: 2))
        }
        if law == "trespass2" && hasVictim && !remote && !still && has(["padlock", "fence", " shed", "outbuilding", "barn", " gate"]) {
            options.append(Pick(lawID: "injuryPersonalProperty",
                specification: "Damaged {V}'s property while on it, on or about {DATE}, by breaking a padlock on an outbuilding.",
                fact: "According to {V}, a padlock on an outbuilding was found broken after {DL} had been on the property.",
                evidence: EvidenceSeed(.physical, 2, "Broken Padlock", "A cut padlock from {V}'s outbuilding, with a photograph of where it hung."),
                delta: 2))
        }
        // A cover-up is only charged where the case itself describes one; otherwise the case gets a count that fits what happened.
        let coverUp = has(["hid ", "hidden", "dispos", "burned", "burnt", "discard", "buried", "cleaned", "destroy", "wiped", "threw away", "thrown away", "deleted", "shredded", "erased", "got rid", "ditched"])
        if law == "possStolen" && coverUp && !old0(t) {
            options.append(Pick(lawID: "obstruction",
                specification: "Hid property connected to the incident in Count 1, on or about {DATE}, to keep police from finding it.",
                fact: "Investigators say {DL} moved some of the items to a relative's garage after learning police were asking about them.",
                evidence: EvidenceSeed(.statement, 2, "Relative's Statement", "A relative told the detective {DL} asked to store some boxes in the garage the week police began asking questions."),
                delta: 3))
        }
        let old = has(["decades", "years ago", "cold case", "1980", "1990", "19th"])
        if ([.violent, .robbery, .property, .drugs, .whiteCollar, .cyber].contains(category) || ["perjury", "falseReport"].contains(law))
            && law != "obstruction" && law != "trespass2" && !old && coverUp {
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
