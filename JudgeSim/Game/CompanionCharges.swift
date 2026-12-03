import Foundation

/// The second count a prosecutor files with almost every case: a related or alternative charge from the same incident,
/// worded so that it rests on the facts the first count already tells. Only about one case in twenty is a single count.
enum CompanionCharges {
    struct Pick { let lawID: String; let specification: String; let delta: Int }

    private static func item(_ law: String, _ spec: String, _ delta: Int = 1) -> Pick { Pick(lawID: law, specification: spec, delta: delta) }

    private static let stolen = item("possStolen", "Possessed the property described in Count 1 on or about {DATE}, knowing or having reasonable grounds to believe it had been stolen.")
    private static let byTrick = item("misdLarceny", "Took the property described in Count 1 on or about {DATE} by trick, obtaining the owner's consent through deception.", 2)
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
        "misdLarceny": stolen, "felonyLarceny": stolen, "larcenyMerchant": stolen, "larcenyFirearm": stolen, "possStolen": byTrick,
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

    /// The companion count for a case whose only charge is `law`, or nil when no sensible one exists.
    static func pick(for law: String, category: LawCategory, hasVictim: Bool, text: String) -> Pick? {
        let lowered = text.lowercased()
        let gun = ["gun", "shot", "shoot", "pistol", "firearm", "rifle"].contains { lowered.contains($0) }
        if ["murder1", "murder2", "volManslaughter"].contains(law) && gun && hasVictim { return assaultPoint }
        if law == "invManslaughter" && category == .traffic { return reckless }
        if law == "fleeing" && hasVictim { return item("injuryPersonalProperty", "Damaged property belonging to another while fleeing, on or about {DATE}, in the incident described in Count 1.", 2) }
        if let hit = byLaw[law] { return hit }
        switch category {
        case .violent: return hasVictim ? threats : disorderly
        case .robbery: return simple
        case .property: return stolen
        case .drugs: return paraphernalia
        case .whiteCollar: return falsePretenses
        case .publicOrder: return disorderly
        case .traffic: return reckless
        case .cyber: return threats
        case .family: return simple
        default: return nil
        }
    }
}
