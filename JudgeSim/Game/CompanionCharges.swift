import Foundation

/// The second count a prosecutor files with almost every case: a related or alternative charge from the same incident,
/// worded so that it rests on the facts the first count already tells. Only about one case in twenty is a single count.
enum CompanionCharges {
    struct Pick { let lawID: String; let specification: String; let delta: Int; var always = false }

    private static func item(_ law: String, _ spec: String, _ delta: Int = 1) -> Pick { Pick(lawID: law, specification: spec, delta: delta) }

    private static let stolen = item("possStolen", "Possessed the property described in Count 1 on or about {DATE}, knowing, or having good reason to know, it had been stolen.")
    private static let byTrick = item("misdLarceny", "Took the property described in Count 1 on or about {DATE} by tricking the owner into allowing it.", 2)
    private static let alternativeStolen = item("possStolen", "In the alternative, possessed the property described in Count 1 on or about {DATE}, knowing, or having good reason to know, it had been stolen.", 1)
    private static let disorderly = item("disorderly", "Engaged in disorderly conduct in a public place on or about {DATE} during the incident described in Count 1, disturbing the peace of those nearby.", 2)
    private static let threats = item("communicatingThreats", "Threatened to physically injure {V}, on or about {DATE}, during the incident described in Count 1, in a way that made the threat believable.", 1)
    private static let reckless = item("recklessDriving", "Drove recklessly on a public road with no regard for the safety of others, during the incident described in Count 1, on or about {DATE}.", 1)
    private static let obstruct = item("obstruction", "Hid or got rid of items connected to the incident in Count 1, on or about {DATE}, to keep police from investigating.", 3)
    private static let resisting = item("resisting", "Interfered with the officers who responded to the incident in Count 1, on or about {DATE}, by refusing to follow their lawful orders.", 2)
    private static let paraphernalia = item("possParaphernalia", "Possessed drug paraphernalia used or intended for use with the substance described in Count 1, on or about {DATE}.", 1)
    private static let possession = item("possSchedII", "Possessed the controlled substance described in Count 1 on or about {DATE}.", 0)
    private static let falsePretenses = item("falsePretenses", "Obtained money or property through the false statements described in Count 1, on or about {DATE}.", 1)
    private static let assaultPoint = item("assaultPointingGun", "Pointed a gun at another person during the incident described in Count 1, on or about {DATE}.", 1)
    private static let simple = item("simpleAssault", "Threatened {V} with immediate harm during the incident described in Count 1, on or about {DATE}, in a way that made {V.him} afraid.", 1)
    private static let larceny = item("felonyLarceny", "Took property from the place described in Count 1, on or about {DATE}, after getting in as described in that count.", 1)
    private static let trespass = item("trespass2", "Went onto {V}'s property without permission on or about {DATE}, during the incident described in Count 1.", 2)
    private static let injuryProperty = item("injuryPersonalProperty", "Damaged personal property belonging to another in the course of the incident described in Count 1, on or about {DATE}.", 2)

    private static let byLaw: [String: Pick] = [
        "falsePretenses": byTrick, "falsePretenses100k": byTrick, "embezzlement": falsePretenses, "embezzlement100k": falsePretenses,
        "forgery": item("uttering", "Handed over the forged document described in Count 1, on or about {DATE}, knowing it was forged and intending to cheat someone with it."),
        "uttering": item("forgery", "Forged the document used in Count 1, on or about {DATE}, intending to cheat someone with it."),
        "identityTheft": falsePretenses, "cardFraud": falsePretenses, "securitiesFraud": falsePretenses,
        "exploitationElder": falsePretenses, "prescriptionFraud": item("forgery", "Altered or forged the prescription described in Count 1, on or about {DATE}."),
        "bribery": obstruct, "extortion": threats, "perjury": obstruct, "falseReport": obstruct, "obstruction": resisting,
        "injuryPersonalProperty": disorderly, "injuryRealProperty": trespass, "trespass2": disorderly, "disorderly": resisting,
        "riot": disorderly, "resisting": disorderly, "impersonatingLEO": falsePretenses,
        "burglary1": larceny, "burglary2": larceny, "feloniousBE": larceny, "breakingVehicle": item("misdLarceny", "Took property from the vehicle described in Count 1 on or about {DATE}.", 1),
        "arson1": injuryProperty, "burningBuildings": injuryProperty, "animalCruelty": disorderly,
        "simpleAssault": disorderly, "assaultFemale": threats, "awdw": threats, "aisi": threats, "awdwisi": threats, "awdwik": threats, "awdwikisi": threats,
        "strangulation": simple, "assaultLEO": resisting, "assaultGovOfficial": disorderly, "assaultPointingGun": threats,
        "dischargingOccupied": assaultPoint, "attemptedMurder1": assaultPoint, "habitualMisdAssault": threats,
        "commonLawRobbery": simple, "dangerousRobbery": assaultPoint, "conspiracyRobbery": assaultPoint,
        "kidnapping1": simple, "kidnapping2": simple, "witnessIntimidation": threats, "communicatingThreats": disorderly,
        "stalking": threats, "stalkingFelony": threats, "stalkingCourtOrder": threats, "cyberstalking": threats, "dvpoViolation": threats,
        "possMarijuana": paraphernalia, "possMarijuanaMid": paraphernalia, "possMarijuanaOver": paraphernalia, "manufactureMarijuana": paraphernalia, "possSchedII": paraphernalia, "possParaphernalia": possession, "maintainingDwelling": paraphernalia,
        "pwisd": paraphernalia, "saleSchedII": possession, "deliverSchedII": possession, 
        "traffickingCocaine": paraphernalia, "traffickingOpioid": paraphernalia, "traffickingOpioid28": paraphernalia,
        "dwi": reckless, "habitualDWI": reckless, "dwlr": reckless, "dwlrImpaired": reckless, "recklessDriving": item("hitAndRunProperty", "Hit someone else's property during the same incident and drove off without leaving the required information, on or about {DATE}.", 2),
        "fleeing": item("resisting", "Interfered with the officers who chased {D.him} in the incident described in Count 1, on or about {DATE}.", 2),
        "hitAndRun": reckless, "hitAndRunProperty": reckless, "felonyDBV": reckless, "misdDBV": reckless, "seriousInjuryVehicle": reckless,
        "felonFirearm": item("concealedWeapon", "Carried a weapon hidden on {D.his} person on or about {DATE}, during the incident described in Count 1.", 2),
        "concealedWeapon": disorderly, "firearmStorage": item("childAbuseMisd", "Failed to supervise the minor described in Count 1, creating a substantial risk of harm, on or about {DATE}.", 2),
        "massViolenceThreat": threats, "accessingComputers": item("damagingComputers", "Altered or damaged the computer data described in Count 1, on or about {DATE}.", 2),
        "damagingComputers": item("accessingComputers", "Accessed the computer described in Count 1 without authority, on or about {DATE}.", 0),
        "privateImages": threats, "sexualBattery": simple, "rape2": simple,
        "felonyChildAbuse": item("childAbuseMisd", "Failed to provide proper care and supervision to the child described in Count 1, on or about {DATE}.", 1),
        "childAbuseMisd": simple, "transportChild": item("resisting", "Refused to follow the lawful order of an officer who tried to stop {D.him} on or about {DATE}.", 3),
        "patientNeglect": simple,
        "concealingDeath": obstruct, "interferingEmergency": disorderly, "firefighterInjury": injuryProperty,
        "murder1": obstruct, "murder2": obstruct, "volManslaughter": obstruct, "invManslaughter": obstruct,
    ]

    /// Whoever police respond to is told to stop, leave or put something down: a count that holds when the story gives no more.
    private static let ignoredCommands = Pick(lawID: "resisting", specification: "Interfered with the officers who responded to the incident in Count 1, on or about {DATE}, by refusing to follow their lawful orders.", delta: 2, always: true)
    private static let officerWords = ["officer", "deputy", "deputies", "trooper", "police", "patrol", "arrested", "responded", "pulled over", "traffic stop"]
    private static let remoteWords = ["prepaid phone", "anonymous", "group chat", "email", "online", "text message", "voicemail", "posted", "sworn", "under oath", "hearing", "testif", "fraud", "claim to", "invoice"]
    private static let assaultLaws: Set<String> = ["simpleAssault", "assaultFemale", "awdw", "aisi", "awdwisi", "awdwik", "awdwikisi", "assaultLEO", "assaultGovOfficial", "assaultPointingGun", "habitualMisdAssault", "strangulation", "dischargingOccupied", "attemptedMurder1", "firefighterInjury"]
    private static let gunWords = ["gun", "pistol", "firearm", "rifle", "shotgun", "handgun", "revolver"]
    private static let drugWords = ["cocaine", "heroin", "fentanyl", "opioid", "methamphetamine", "oxycodone", "pills", "crack", "powder", "marijuana", "morphine"]
    private static let noDrugs = ["no drugs", "found no", "nothing was found", "but no ", "no controlled", "not find", "no cocaine", "no heroin"]
    private static let notRoad = ["boat", "ferry", "golf cart", "mower", "bicycle", " bike", "scooter", "on foot", "asleep", "sleeping", "checkpoint", "lake", "dock ", "moped"]

    /// Whether a companion count rests on facts the story states. Anything it does not state, it does not get.
    private static func fits(_ pick: Pick, law: String, text t: String, hasVictim: Bool) -> Bool {
        func has(_ words: [String]) -> Bool { words.contains(where: t.contains) }
        // Whole-word starts, so "hit" never matches inside "white" or "Hinson".
        let tokens = t.split(whereSeparator: { !$0.isLetter }).map(String.init)
        func hasW(_ stems: [String]) -> Bool { tokens.contains { token in stems.contains { token.hasPrefix($0) } } }
        if pick.always { return has(officerWords) && !has(remoteWords) && has(["fled", "resist", "ran from", "ran off", "chase", "pursu", "refused to leave", "refused to comply", "refused to get out", "refused to stop", "refused to put", "wouldn't leave", "would not leave", "ignored the", "ignored officers", "ignored deputies"]) }
        switch pick.lawID {
        case "assaultPointingGun": return has(gunWords) && hasW(["pointed", "aimed", "raised", "leveled", "brandished", "waved", "pulled out", "drew"]) && !has(["knife", "stab", "asleep", "sleeping", "mercy", "conspir"])
        case "possSchedII", "deliverSchedII": return !law.hasPrefix("trafficking") && law != "pwisd" && !law.lowercased().contains("marijuana") && has(drugWords) && !has(noDrugs)
        case "possParaphernalia": return has(["pipe", "scale", "baggie", "syringe", "paraphernalia", "needle"]) && !has(noDrugs)
        case "recklessDriving":
            guard has(["driv", " car ", "truck", "vehicle", "highway", "crash", "wreck"]) && !has(notRoad) else { return false }
            return law != "dwi" || has(["swerv", "speed", "crash", "red light", "weav", "wreck", "collision", "ran off", "struck", "cross"])
        case "hitAndRunProperty": return has(["left the scene", "drove off", "did not stop", "fled", "drove away", "left without"]) && !has(["stayed", "remained at the scene", "gave me his information"])
        case "disorderly": return ["simpleAssault", "assaultLEO", "assaultGovOfficial", "assaultFemale", "resisting", "trespass2", "communicatingThreats", "injuryPersonalProperty", "injuryRealProperty", "riot", "concealedWeapon", "assaultPointingGun", "obstruction", "impersonatingLEO"].contains(law) && !has(["asleep", "sleeping", "chained", "quiet", "neglect", "alone", "online", "email", "text message", "sexual", "breast", "rape", "molest", "elevator"]) && has(["shout", "yell", "scream", "argu", "fight", "brawl", "crowd", "cursed", "disturb", "loud", "swore at", "cursing"]) && has(["street", "parking", "store", "restaurant", " bar", "park", "public", "stadium", "field", "school", "mall", "gas station", "bus", "hospital", "church", "road", "lobby", "gym", "festival"])
        case "communicatingThreats": return hasVictim && ["stalking", "stalkingFelony", "cyberstalking", "dvpoViolation", "massViolenceThreat", "disorderly", "trespass2"].contains(law) && !has(["asleep", "sleeping", "mercy", "accident"]) && hasW(["threat", "kill", "warned", "swore", "vowed", "menac"]) || (hasVictim && has(["said he would", "said she would", "or else", "next time"]) && ["stalking", "stalkingFelony", "dvpoViolation", "disorderly"].contains(law))
        case "simpleAssault": return hasVictim && !assaultLaws.contains(law) && !law.lowercased().contains("assault") && !law.lowercased().contains("murder") && !law.lowercased().contains("manslaughter") && !law.lowercased().contains("robbery") && !law.lowercased().contains("dbv") && !law.lowercased().contains("arson") && !law.lowercased().contains("burning") && hasW(["hit", "struck", "punch", "shov", "pushed", "grabbed", "swung", "slap", "fight", "attack", "threw", "kick", "choke", "stab", "shot", "swing", "lunged", "chased"]) && !has(["neglect", "charting", "pool", "asleep", "mercy", "accident", "left a child"])
        case "concealedWeapon": return has(["concealed", "waistband", "pocket", "under the seat", "glove"]) && has(gunWords)
        case "resisting": return has(officerWords) && !has(remoteWords) && has(["fled", "resist", "ran from", "ran off", "chase", "pursu", "refused to leave", "refused to comply", "refused to get out", "refused to stop", "refused to put", "wouldn't leave", "would not leave", "ignored the", "ignored officers", "ignored deputies"]) && !has(["asleep", "sleeping"])
        case "obstruction": return hasW(["hid", "dispos", "burn", "discard", "bury", "buried", "cleaned", "destroy", "wiped", "threw", "deleted"])
        case "concealingDeath": return has(["body", "hid", "buried", "dispos"])
        case "injuryPersonalProperty", "injuryRealProperty": return !law.hasPrefix("injury") && !law.hasPrefix("arson") && law != "burningBuildings" && !has(["no damage", "undamaged", "not damaged", "without damage", "unharmed"]) && (hasW(["damag", "smash", "shatter", "slash", "vandal", "wreck", "dented", "keyed", "graffiti", "pried", "crashed", "ripped", "torn"]) || has(["flat tire", "spray-paint", "kicked in", "broken window", "broke the window", "broke a window"]))
        case "childAbuseMisd": return has(["child", "toddler", "infant", "baby", "daughter", "minor", "kids"]) && !has(["classmate", "locker", "backpack"])
        case "damagingComputers": return has(["delet", "erase", "wipe", "corrupt", "encrypt", "ransom", "altered", "destroy"])
        case "trespass2": return hasVictim && ["injuryPersonalProperty", "injuryRealProperty"].contains(law) && has(["yard", "shed", "porch", "garage", "driveway", "lawn", "backyard", "barn", "greenhouse"]) && !has(["hospital", "church", "school", "store"])
        case "falsePretenses": return !["embezzlement", "embezzlement100k", "identityTheft", "exploitationElder"].contains(law) && has(["lied", "lie ", "false", "fake", "pretend", "claimed", "misrepresent", "deceiv", "scam", "fraud", "posed as", "impersonat"]) && !has(["accident"]) && (law != "impersonatingLEO" || has(["money", "$", "paid", "cash", "deposit", "handed over"]))
        case "possStolen": return ["felonyLarceny", "misdLarceny", "larcenyMerchant", "larcenyFirearm"].contains(law) && has(["stole", "stolen", "theft", "took", "taken", "missing", "disappeared", "shoplift"]) && !has(["services", "fuel", "gasoline", "drive off", "drove off", "meal", "skipped", "never paid", "tab "])
        case "uttering", "forgery": return law != "worthlessCheck" && has(["forg", "fake", "counterfeit", "altered", "falsif", "phony"])
        default: return true
        }
    }

    private static func has(_ t: String, _ words: [String]) -> Bool { words.contains(where: t.contains) }

    /// Whether a template's own extra count rests on facts the chosen summary states.
    static func supports(_ lawID: String, primary: String, text: String, hasVictim: Bool) -> Bool {
        fits(Pick(lawID: lawID, specification: "", delta: 0), law: primary, text: text.lowercased(), hasVictim: hasVictim)
    }

    /// The companion count for a case whose only charge is `law`: the first fitting option, or nil when the story's own
    /// facts support no second count (such a case stays a single charge rather than inventing one).
    static func pick(for law: String, category: LawCategory, hasVictim: Bool, text: String, felon: Bool = false, variety: Int = 0) -> Pick? {
        let t = text.lowercased()
        var options: [Pick] = []
        let gun = gunWords.contains(where: t.contains)
        switch law {
        case "murder1", "murder2", "volManslaughter", "invManslaughter":
            if category == .traffic { options = [reckless] }
            else {
                if gun && felon { options.append(item("felonFirearm", "Possessed a firearm on or about {DATE} having previously been convicted of a felony, in the incident described in Count 1.", 1)) }
                options += [assaultPoint, obstruct, item("concealingDeath", "Concealed the death described in Count 1 by hiding or disposing of the body, on or about {DATE}.", 3)]
            }
        case "falsePretenses", "falsePretenses100k":
            options = [item("uttering", "Handed over the false document described in Count 1, on or about {DATE}, knowing it was false and intending to cheat someone with it."),
                       item("misdLarceny", "In the alternative, took the property described in Count 1 on or about {DATE} by trick, obtaining the owner's consent through deception.", 2)]
        case "disorderly":
            options = [resisting, trespass, threats, injuryProperty, ignoredCommands]
        case "fleeing":
            let real = ["fence", "wall", "building", "window", "gate", "house", "storefront"].contains(where: t.contains)
            if hasVictim {
                options = [item(real ? "injuryRealProperty" : "injuryPersonalProperty", real ? "Damaged real property belonging to another while fleeing, on or about {DATE}, in the incident described in Count 1." : "Damaged property belonging to another while fleeing, on or about {DATE}, in the incident described in Count 1.", 2)]
            } else { options = [reckless, resisting] }
        case "misdLarceny", "felonyLarceny", "larcenyMerchant", "larcenyFirearm":
            options = [injuryProperty, item("trespass2", "Went onto {V}'s property without permission on or about {DATE}, during the incident described in Count 1.", 2), resisting, alternativeStolen]
        case "recklessDriving": options = [injuryProperty, item("hitAndRunProperty", "Hit someone else's property during the same incident and drove off without leaving the required information, on or about {DATE}.", 2), resisting]
        default:
            if let hit = byLaw[law] { options = [hit] }
            switch category {
            case .violent: options += [threats, simple, disorderly]
            case .robbery: options += [simple, assaultPoint, alternativeStolen]
            case .property: options += [injuryProperty, trespass, alternativeStolen]
            case .drugs: options += [paraphernalia, possession]
            case .whiteCollar: options += [falsePretenses]
            case .publicOrder: options += [disorderly, resisting]
            case .traffic: options += [reckless, resisting]
            case .cyber: options += [threats]
            case .family: options += [simple, threats]
            default: break
            }
        }
        if ["recklessDriving", "dwi", "animalCruelty", "habitualDWI", "hitAndRun"].contains(law) { options.append(ignoredCommands) }
        // The natural pairing most of the time, any other count the facts support the rest, so the same two charges don't always travel together.
        var seen = Set<String>()
        let fitting = options.filter { $0.lawID != law && fits($0, law: law, text: t, hasVictim: hasVictim) && seen.insert($0.lawID).inserted }
        guard !fitting.isEmpty else {
            // Where police were called to the scene, someone almost always ignored an order to stop, leave or put something down.
            // Paper offenses (fraud, perjury, computer, neglect) and homicides have no such scene, so they stay single counts.
            let scene: Set<LawCategory> = [.violent, .robbery, .property, .drugs, .publicOrder, .traffic]
            let homicide = ["murder1", "murder2", "volManslaughter", "invManslaughter"].contains(law)
            return scene.contains(category) && !homicide && law != "resisting" && has(t, officerWords) && has(t, ["fled", "resist", "ran from", "ran off", "chase", "pursu", "refused to leave", "refused to comply", "refused to get out", "refused to stop", "refused to put", "wouldn't leave", "would not leave", "ignored the", "ignored officers", "ignored deputies"]) && !has(t, remoteWords) && !has(t, ["asleep", "sleeping", "unconscious"]) ? ignoredCommands : nil
        }
        return variety % 100 < 55 ? fitting[0] : fitting[(variety / 100) % fitting.count]
    }
}
