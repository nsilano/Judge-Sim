import Foundation

/// The second count a prosecutor files with almost every case: a related or alternative charge from the same incident,
/// worded so that it rests on the facts the first count already tells. Only about one case in twenty is a single count.
enum CompanionCharges {
    struct Pick { let lawID: String; let specification: String; let delta: Int; var always = false }

    private static func item(_ law: String, _ spec: String, _ delta: Int = 1) -> Pick { Pick(lawID: law, specification: spec, delta: delta) }

    private static let stolen = item("possStolen", "Possessed the property described in Count 1 on or about {DATE}, knowing or having reasonable grounds to believe it had been stolen.")
    private static let byTrick = item("misdLarceny", "Took the property described in Count 1 on or about {DATE} by trick, obtaining the owner's consent through deception.", 2)
    private static let alternativeStolen = item("possStolen", "In the alternative, possessed the property described in Count 1 on or about {DATE}, knowing or having reasonable grounds to believe it had been stolen.", 1)
    private static let disorderly = item("disorderly", "Engaged in disorderly conduct in a public place on or about {DATE} during the incident described in Count 1, disturbing the peace of those nearby.", 2)
    private static let threats = item("communicatingThreats", "Willfully threatened to physically injure the person described in Count 1, on or about {DATE}, in a way that would cause a reasonable person to believe the threat.", 1)
    private static let reckless = item("recklessDriving", "Drove a vehicle on a highway carelessly and heedlessly, in willful disregard of the rights and safety of others, in the same incident described in Count 1, on or about {DATE}.", 1)
    private static let obstruct = item("obstruction", "Obstructed justice on or about {DATE} by discarding or concealing items connected to the incident described in Count 1, with intent to hinder the investigation.", 3)
    private static let resisting = item("resisting", "Delayed and obstructed the officers who responded to the incident described in Count 1 by failing to obey their lawful commands, on or about {DATE}.", 2)
    private static let paraphernalia = item("possParaphernalia", "Possessed drug paraphernalia used or intended for use with the substance described in Count 1, on or about {DATE}.", 1)
    private static let possession = item("possSchedII", "Possessed the controlled substance described in Count 1 on or about {DATE}.", 0)
    private static let falsePretenses = item("falsePretenses", "Obtained money or property described in Count 1 on or about {DATE} through a false representation made to deceive.", 1)
    private static let assaultPoint = item("assaultPointingGun", "Pointed a gun at another person during the incident described in Count 1, on or about {DATE}.", 1)
    private static let simple = item("simpleAssault", "Assaulted the person described in Count 1 by an act that put that person in fear of immediate harm, on or about {DATE}.", 1)
    private static let larceny = item("felonyLarceny", "Took and carried away property from the place described in Count 1, on or about {DATE}, pursuant to the entry in Count 1.", 1)
    private static let trespass = item("trespass2", "Entered or remained on the premises described in Count 1 on or about {DATE} without authority, after being notified not to.", 2)
    private static let injuryProperty = item("injuryPersonalProperty", "Damaged personal property belonging to another in the course of the incident described in Count 1, on or about {DATE}.", 2)

    private static let byLaw: [String: Pick] = [
        "possStolen": byTrick,
        "falsePretenses": byTrick, "falsePretenses100k": byTrick, "embezzlement": falsePretenses, "embezzlement100k": falsePretenses,
        "forgery": item("uttering", "Offered to another, knowing it to be forged, the instrument described in Count 1, on or about {DATE}, with intent to defraud."),
        "uttering": item("forgery", "Forged the instrument offered in Count 1, on or about {DATE}, with intent to defraud."),
        "identityTheft": falsePretenses, "cardFraud": falsePretenses, "insuranceFraud": falsePretenses, "securitiesFraud": falsePretenses,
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
        "possMarijuana": paraphernalia, "possSchedII": paraphernalia, "possParaphernalia": possession, "maintainingDwelling": paraphernalia,
        "pwisd": possession, "saleSchedII": possession, "deliverSchedII": possession, "deathByDistribution": item("deliverSchedII", "Delivered the substance described in Count 1 to the person named there, on or about {DATE}.", 1),
        "traffickingCocaine": possession, "traffickingOpioid": possession, "traffickingOpioid28": possession,
        "dwi": reckless, "habitualDWI": reckless, "dwlr": reckless, "dwlrImpaired": reckless, "recklessDriving": item("hitAndRunProperty", "Struck property belonging to another in the same incident and left the scene without giving required information, on or about {DATE}.", 2),
        "fleeing": item("resisting", "Resisted, delayed and obstructed the officers who pursued {D.him} in the incident described in Count 1, on or about {DATE}.", 2),
        "hitAndRun": reckless, "hitAndRunProperty": reckless, "felonyDBV": reckless, "misdDBV": reckless, "seriousInjuryVehicle": reckless,
        "felonFirearm": item("concealedWeapon", "Carried a concealed weapon about {D.his} person on or about {DATE}, in the incident described in Count 1.", 2),
        "concealedWeapon": disorderly, "firearmStorage": item("childAbuseMisd", "Failed to supervise the minor described in Count 1, creating a substantial risk of harm, on or about {DATE}.", 2),
        "massViolenceThreat": threats, "accessingComputers": item("damagingComputers", "Altered or damaged the computer data described in Count 1, on or about {DATE}.", 2),
        "damagingComputers": item("accessingComputers", "Accessed the computer described in Count 1 without authority, on or about {DATE}.", 0),
        "privateImages": threats, "sexualBattery": simple, "rape2": simple,
        "felonyChildAbuse": item("childAbuseMisd", "Failed to provide proper care and supervision to the child described in Count 1, on or about {DATE}.", 1),
        "childAbuseMisd": simple, "transportChild": item("resisting", "Refused to obey the lawful order of an officer who tried to stop {D.him} on or about {DATE}.", 3),
        "patientNeglect": simple,
        "concealingDeath": obstruct, "interferingEmergency": disorderly, "firefighterInjury": injuryProperty,
        "murder1": obstruct, "murder2": obstruct, "volManslaughter": obstruct, "invManslaughter": obstruct,
    ]

    /// Whoever police respond to is told to stop, leave or put something down: a count that holds when the story gives no more.
    private static let ignoredCommands = Pick(lawID: "resisting", specification: "Delayed and obstructed the officers who responded to the incident described in Count 1, on or about {DATE}, by failing to comply with their lawful commands.", delta: 2, always: true)
    private static let gunWords = ["gun", "pistol", "firearm", "rifle", "shotgun", "handgun", "revolver"]
    private static let drugWords = ["cocaine", "heroin", "fentanyl", "opioid", "methamphetamine", "oxycodone", "pills", "crack", "powder", "marijuana", "morphine"]
    private static let noDrugs = ["no drugs", "found no", "nothing was found", "but no ", "no controlled", "not find", "no cocaine", "no heroin"]
    private static let notRoad = ["boat", "ferry", "golf cart", "mower", "bicycle", " bike", "scooter", "on foot", "asleep", "sleeping", "checkpoint", "lake", "dock ", "moped"]

    /// Whether a companion count rests on facts the story states. Anything it does not state, it does not get.
    private static func fits(_ pick: Pick, law: String, text t: String, hasVictim: Bool) -> Bool {
        func has(_ words: [String]) -> Bool { words.contains(where: t.contains) }
        if pick.always { return true }
        switch pick.lawID {
        case "assaultPointingGun": return has(gunWords) && !has(["knife", "stab", "asleep", "sleeping", "mercy", "conspir"])
        case "possSchedII", "deliverSchedII": return has(drugWords) && !has(noDrugs)
        case "possParaphernalia": return has(["pipe", "scale", "baggie", "syringe", "paraphernalia", "needle"]) && !has(noDrugs)
        case "recklessDriving":
            guard has(["driv", " car ", "truck", "vehicle", "highway", "crash", "wreck"]) && !has(notRoad) else { return false }
            return law != "dwi" || has(["swerv", "speed", "crash", "red light", "weav", "wreck", "collision", "ran off", "struck", "cross"])
        case "hitAndRunProperty": return has(["left the scene", "drove off", "did not stop", "fled", "drove away", "left without"]) && !has(["stayed", "remained at the scene", "gave me his information"])
        case "disorderly": return !has(["asleep", "sleeping", "chained", "quiet", "neglect", "alone", "online", "email", "text message"])
        case "communicatingThreats": return hasVictim && !has(["asleep", "sleeping", "mercy", "accident"])
        case "simpleAssault": return hasVictim && !has(["neglect", "charting", "pool", "asleep", "mercy", "accident", "left a child"])
        case "concealedWeapon": return has(["concealed", "waistband", "pocket", "under the seat", "glove"]) && has(gunWords)
        case "resisting": return has(["fled", "ran ", "refus", "resist", "ignored", "pursu", "chase"]) && !has(["asleep", "sleeping"])
        case "obstruction": return has(["hid", "dispos", "burn", "discard", "bury", "buried", "cleaned", "destroy", "wiped", "threw", "deleted"])
        case "concealingDeath": return has(["body", "hid", "buried", "dispos"])
        case "injuryPersonalProperty", "injuryRealProperty": return has(["damag", "broke", "smash", "cut ", "through the", "fence", "window", "wall", "crash"])
        case "trespass2": return has(["premises", "lot ", "yard", "property", "building", "store", "house", "home"])
        case "falsePretenses": return !has(["accident"])
        case "uttering", "forgery": return has(["forg", "check", "signature", "document", "instrument", "fake"])
        default: return true
        }
    }

    private static func has(_ t: String, _ words: [String]) -> Bool { words.contains(where: t.contains) }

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
            options = [item("uttering", "Offered to another, knowing it to be false, the instrument described in Count 1, on or about {DATE}, with intent to defraud."),
                       item("misdLarceny", "In the alternative, took the property described in Count 1 on or about {DATE} by trick, obtaining the owner's consent through deception.", 2)]
        case "disorderly":
            options = [resisting, trespass, threats, injuryProperty, ignoredCommands]
        case "fleeing":
            let real = ["fence", "wall", "building", "window", "gate", "house", "storefront"].contains(where: t.contains)
            if hasVictim {
                options = [item(real ? "injuryRealProperty" : "injuryPersonalProperty", real ? "Damaged real property belonging to another while fleeing, on or about {DATE}, in the incident described in Count 1." : "Damaged property belonging to another while fleeing, on or about {DATE}, in the incident described in Count 1.", 2)]
            } else { options = [reckless, resisting] }
        case "misdLarceny", "felonyLarceny", "larcenyMerchant", "larcenyFirearm":
            options = [injuryProperty, item("trespass2", "Entered or remained on the premises described in Count 1 on or about {DATE} without authority, after being notified not to.", 2), resisting, alternativeStolen]
        case "recklessDriving": options = [injuryProperty, item("hitAndRunProperty", "Struck property belonging to another in the same incident and left the scene without giving required information, on or about {DATE}.", 2), resisting]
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
        if ["recklessDriving", "dwi", "animalCruelty", "falseReport", "communicatingThreats", "habitualDWI", "hitAndRun"].contains(law) { options.append(ignoredCommands) }
        // The natural pairing most of the time, any other count the facts support the rest, so the same two charges don't always travel together.
        var seen = Set<String>()
        let fitting = options.filter { $0.lawID != law && fits($0, law: law, text: t, hasVictim: hasVictim) && seen.insert($0.lawID).inserted }
        guard !fitting.isEmpty else {
            // Where police were called to the scene, someone almost always ignored an order to stop, leave or put something down.
            // Paper offenses (fraud, perjury, computer, neglect) and homicides have no such scene, so they stay single counts.
            let scene: Set<LawCategory> = [.violent, .robbery, .property, .drugs, .publicOrder, .traffic]
            let homicide = ["murder1", "murder2", "volManslaughter", "invManslaughter"].contains(law)
            return scene.contains(category) && !homicide && law != "resisting" && !has(t, ["asleep", "sleeping", "unconscious"]) ? ignoredCommands : nil
        }
        return variety % 100 < 55 ? fitting[0] : fitting[(variety / 100) % fitting.count]
    }
}
