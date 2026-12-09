import Foundation

/// One short matter handled at an administrative calendar call.
/// The terms the judge sets on a plea that ends in a suspended sentence: how long, how closely supervised, and which conditions.
struct PleaTerms: Codable, Hashable {
    var months = 12
    var supervised = false
    var communityHours = 0
    var houseArrestDays = 0
    var curfewDays = 0
    /// 0 none, 1 anger management course, 2 substance abuse assessment and treatment.
    var treatment = 0
    var restitution = false
    var stayAway = false
    var fine = false
    /// The judge took the step a plea's colloquy question called for (see PleaColloquy).
    var colloquyHandled: Bool? = nil

    var conditions: [String] {
        var out: [String] = []
        if communityHours > 0 { out.append("Complete \(communityHours) hours of community service.") }
        if houseArrestDays > 0 { out.append("House arrest with electronic monitoring for \(houseArrestDays) days.") }
        if curfewDays > 0 { out.append("Observe a curfew for \(curfewDays) days.") }
        if treatment == 1 { out.append("Complete an anger management course.") }
        if treatment == 2 { out.append("Obtain a substance abuse assessment and complete recommended treatment.") }
        if restitution { out.append("Pay restitution within 60 days.") }
        if stayAway { out.append("Stay away from the complaining witness.") }
        if fine { out.append("Pay a fine and costs.") }
        return out
    }

    /// The terms in a sentence, for the record.
    var summary: String {
        "\(months) months \(supervised ? "supervised" : "unsupervised") probation"
            + (conditions.isEmpty ? "" : "; " + conditions.map { String($0.dropLast()).lowercased() }.joined(separator: "; "))
    }
}

struct CalendarMatter: Identifiable, Codable, Hashable {
    enum Kind: String, Codable {
        case quickPlea, failureToAppear, continuance, bondModification, capacity, pvAdmission, earlyTermination, searchWarrant, motionForRelief, firstAppearance, arraignment, contempt
        case expunction, bondForfeiture, drivingPrivilege, treatmentReview, treatmentGraduation, counselWithdrawal, ethics, pleaColloquy, jurySelection, dismissalMotion

        var label: String {
            switch self {
            case .quickPlea: return "Plea"
            case .dismissalMotion: return "Motion to dismiss"
            case .failureToAppear: return "Failure to appear"
            case .continuance: return "Motion to continue"
            case .bondModification: return "Bond motion"
            case .capacity: return "Capacity motion"
            case .pvAdmission: return "Probation violation admission"
            case .earlyTermination: return "Motion to end probation early"
            case .searchWarrant: return "Search warrant application"
            case .motionForRelief: return "Motion for appropriate relief"
            case .firstAppearance: return "Bond hearing"
            case .arraignment: return "Arraignment"
            case .contempt: return "Show cause: contempt"
            case .expunction: return "Petition to expunge"
            case .bondForfeiture: return "Motion to set aside bond forfeiture"
            case .drivingPrivilege: return "Limited driving privilege"
            case .treatmentReview: return "Treatment court review"
            case .treatmentGraduation: return "Treatment court graduation"
            case .counselWithdrawal: return "Motion to withdraw as counsel"
            case .ethics: return "Judicial conduct"
            case .pleaColloquy: return "Plea colloquy"
            case .jurySelection: return "Jury selection"
            }
        }

        var icon: String {
            switch self {
            case .quickPlea: return "signature"
            case .dismissalMotion: return "xmark.seal.fill"
            case .failureToAppear: return "person.fill.xmark"
            case .continuance: return "calendar.badge.clock"
            case .bondModification: return "dollarsign.circle"
            case .capacity: return "brain.head.profile"
            case .pvAdmission: return "person.badge.clock.fill"
            case .earlyTermination: return "checkmark.seal.fill"
            case .searchWarrant: return "doc.text.magnifyingglass"
            case .motionForRelief: return "arrow.uturn.backward.circle.fill"
            case .firstAppearance: return "lock.open.fill"
            case .arraignment: return "person.wave.2.fill"
            case .contempt: return "exclamationmark.shield.fill"
            case .expunction: return "eraser.fill"
            case .bondForfeiture: return "banknote.fill"
            case .drivingPrivilege: return "car.fill"
            case .treatmentReview: return "heart.text.square.fill"
            case .treatmentGraduation: return "graduationcap.fill"
            case .counselWithdrawal: return "person.crop.circle.badge.minus"
            case .ethics: return "scalemass.fill"
            case .pleaColloquy: return "text.bubble.fill"
            case .jurySelection: return "person.3.fill"
            }
        }
    }

    var id = UUID()
    var kind: Kind
    var personID: UUID
    var personName: String
    var personAge: Int
    var occupation: String
    var docket: String
    var summary: String
    var stateAsk: String
    var defenseAsk: String
    var options: [String]
    /// For pleas: the offense and its class.
    var lawID: String?
    var priors: [PriorConviction] = []
    /// Days or months that go with option 2 of a plea (an active term).
    var activeTerm: Int = 0
    var isFelony = false
    var lawNote: String?
    /// For early termination: whether the probationer still owes money under the judgment (optional for older saves).
    var owesMoney: Bool?
    /// The real case behind a plea, a motion to continue, a failure to appear, or a capacity motion. Whatever the
    /// court orders puts it on an actual calendar (optional for older saves).
    var pendingCase: CourtCase? = nil
    /// For a warrant application: the affidavit and what it asks to search.
    var warrant: WarrantApplication? = nil
    /// For a motion for appropriate relief: the motion and the case as it would be retried.
    var relief: ReliefMotion? = nil
    /// For a plea: something in this defendant's case the judge must deal with before accepting it.
    var colloquy: PleaColloquy? = nil
    /// For a bond hearing: what each option sets and what the court can't see.
    var bond: BondFacts? = nil
    /// Options where the judge sets the dollar amount, and the range allowed.
    var amountOptions: [Int]? = nil
    var amountRange: ClosedRange<Int>? = nil
    var suggestedAmount: Int? = nil
    /// A different starting figure for some amount options (an unsecured bond starts lower than a secured one).
    var suggestedAmounts: [Int: Int]? = nil
    /// For a plea: the terms the State and defense propose, where the judge starts.
    var suggestedTerms: PleaTerms? = nil

    /// The amount the picker starts at for this option.
    func suggested(for choice: Int?) -> Int? {
        choice.flatMap { suggestedAmounts?[$0] } ?? suggestedAmount
    }
    /// Options the law doesn't allow here (a PJC on a Class A through E felony), kept out of the list.
    var unavailableOptions: Set<Int>? = nil
    /// For a petition (expunction, bond forfeiture, driving privilege): what the law turns on, kept off the card.
    var petition: PetitionFacts? = nil
    /// For a treatment court review or graduation: the program, phase, and this period's report.
    var review: TreatmentReviewFacts? = nil
    /// What the victim or the victim's family says at the hearing, and what they want (optional for older saves).
    var victimVoice: String? = nil
    var victimWish: String? = nil

    /// How the matter is captioned on its card.
    var caption: String {
        switch kind {
        case .ethics: return "A question for the judge"
        case .pleaColloquy: return "The plea colloquy"
        case .jurySelection: return "Jury selection"
        case .searchWarrant: return "In re: search of \(personName)"
        case .expunction: return "In re: petition of \(personName)"
        case .drivingPrivilege: return "In re: \(personName), limited driving privilege"
        case .bondForfeiture: return "State v. \(personName) · surety: \(petition?.company ?? "the bonding company")"
        default: return "State v. \(personName)"
        }
    }

    /// The option text with the amount the judge chose filled in.
    func optionText(_ choice: Int, amount: Int?) -> String {
        let option = options.indices.contains(choice) ? options[choice] : (options.first ?? "")
        guard amountOptions?.contains(choice) == true, let amount = amount ?? suggested(for: choice) else { return option }
        return option.replacingOccurrences(of: "an amount you set", with: "$\(amount.formatted())")
    }

    /// The person's whole file is worth opening for these.
    var concernsProbationer: Bool {
        [.pvAdmission, .earlyTermination, .contempt, .expunction, .bondForfeiture, .drivingPrivilege, .treatmentReview, .treatmentGraduation].contains(kind)
    }
}

/// A petition decided on the papers and short argument. Whether the law allows it is in the facts on the card, not
/// announced; a ruling the law doesn't support comes back later.
struct PetitionFacts: Codable, Hashable {
    var eligible: Bool
    /// Why the law allows it or doesn't, in a sentence, for the result and any later news.
    var reason: String
    var offense: String?
    var priorID: UUID?
    /// Bond forfeiture: the amount; the surety.
    var amount: Int?
    var company: String?
    /// Driving privilege: how likely the person is to drive impaired again, and whether an interlock is required.
    var risk: Double?
    var interlockRequired: Bool?
    /// The person isn't in the court's records yet (a petitioner from another court or years ago).
    var newPerson: Bool?
}

/// Pretrial release under G.S. 15A-534: the least restrictive conditions that will reasonably assure the
/// defendant appears and the public is safe.
struct BondFacts: Codable, Hashable {
    /// Secured bond amounts for options 2 and 3.
    var moderate: Int
    var high: Int
    /// The most the defendant can post.
    var canPost: Int
    /// Hidden: how likely the defendant is to miss court if released, and to be arrested again.
    var flightRisk: Double
    var danger: Double
    /// A bail bondsman's fee, as a share of the bond, and whether one will write it (optional for older saves:
    /// those bonds had to be posted in cash).
    var feeRate: Double? = nil
    var bondsman: Bool? = nil
    /// What a bondsman will write at most, and the reason one won't (optional for older saves).
    var ceiling: Int? = nil
    var reason: String? = nil
    /// What the State asked for at the first appearance (optional for older saves).
    var stateAsk: Int? = nil
    /// What the defense asked for, when it asked for money (optional for older saves).
    var defenseAsk: Int? = nil

    var money: BailMoney { BailMoney(cash: canPost, feeRate: feeRate ?? 0.15, bondsman: bondsman ?? false, ceiling: ceiling ?? 250_000, reason: reason) }
}

/// What a defendant can come up with for bail: cash on hand, and whether a bail bondsman will write the bond for a fee.
/// North Carolina caps a bondsman's premium at 15 percent of the bond (G.S. 58-71-95); the bondsman posts the whole
/// amount and keeps the fee.
struct BailMoney: Hashable {
    var cash: Int
    var feeRate: Double
    var bondsman: Bool
    /// The most a bondsman will write for this defendant, and why one won't when none will.
    var ceiling: Int = 250_000
    var reason: String? = nil

    /// The largest secured bond the defendant can make: in cash, or through a bondsman who will write up to $250,000.
    var reach: Int {
        guard bondsman, cash > 0 else { return cash }
        let viaBondsman = Int((Double(cash) / feeRate / 500).rounded(.down)) * 500
        return max(cash, min(ceiling, viaBondsman))
    }

    func canMake(_ amount: Int) -> Bool { amount <= reach }

    /// Whether a bond of this amount would go through a bondsman rather than cash.
    func throughBondsman(_ amount: Int) -> Bool { amount > cash && canMake(amount) }

    func fee(on amount: Int) -> Int { Int((Double(amount) * feeRate).rounded()) }

    /// One short line for a calendar card: "Can pay ~$5,000; a bondsman would cover up to $50,000."
    func short(against ask: Int?) -> String {
        if cash == 0 { return "Can't pay anything." }
        if let ask, ask > 0, cash >= ask { return "Can post the State's $\(ask.formatted()) in cash." }
        if !bondsman { return "Has ~$\(cash.formatted()); no bondsman will take it." }
        return "Can pay ~$\(cash.formatted()); a bondsman would cover up to $\(reach.formatted())."
    }

    /// The same, measured against the bond the State wants: whether it can be posted outright, through a bondsman, or not at all.
    func plain(against ask: Int?) -> String {
        guard let ask, ask > 0, cash > 0 else { return plain }
        let pct = Int((feeRate * 100).rounded())
        if cash >= ask {
            return "can pay about $\(cash.formatted()), enough to post the State's $\(ask.formatted()) in cash and get it back at the end of the case"
                + (bondsman ? " (through a bondsman, a bond up to about $\(reach.formatted()))" : "")
        }
        if bondsman && reach >= ask {
            return "can pay about $\(cash.formatted()): not the State's $\(ask.formatted()) in cash, but enough for a bondsman's \(pct)% fee on it (a $\(fee(on: ask).formatted()) fee); the most a bondsman would write is about $\(reach.formatted())"
        }
        return plain + ", short of the State's $\(ask.formatted())"
    }

    /// "can pay about $2,500, enough for a bondsman's fee on a bond up to about $16,500"
    var plain: String {
        if cash == 0 { return "can't pay anything toward a bond" }
        if !bondsman { return "has about $\(cash.formatted()), but no bail bondsman will take the case" + (reason.map { " (\($0))" } ?? "") + ", so any secured bond has to be paid in full out of pocket" }
        return "can pay about $\(cash.formatted()), enough for a bondsman's \(Int((feeRate * 100).rounded()))% fee on a bond up to about $\(reach.formatted())"
    }

    static func draw(employed: Bool, local: Bool, ftas: Int, rng: inout SeededRNG) -> BailMoney {
        var cash = employed
            ? rng.pick([500, 750, 1_000, 1_500, 2_000, 3_000, 4_000, 5_000, 7_500, 10_000, 15_000, 25_000])
            : rng.pick([0, 0, 250, 500, 750, 1_000, 1_500, 2_500])
        // Family sometimes chips in.
        if rng.chance(0.3) { cash += rng.pick([300, 500, 1_000, 2_000, 5_000]) }
        let rate = rng.pick([0.10, 0.12, 0.15, 0.15])
        // A bondsman won't take someone who has skipped court twice, and is wary of someone with no ties here.
        let willing = ftas < 2 && (local || rng.chance(0.5)) && rng.chance(0.92)
        return BailMoney(cash: cash, feeRate: rate, bondsman: willing)
    }
}

struct CalendarCall: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var matters: [CalendarMatter]
    /// First appearances and show-cause hearings: short matters heard apart from the week's calendar call.
    var bondSession: Bool? = nil
    var isBondSession: Bool { bondSession == true }
    /// What the short session is called, by what's on it.
    var sessionTitle: String {
        let contempt = matters.contains { $0.kind == .contempt }
        let bonds = matters.contains { $0.kind == .firstAppearance }
        return contempt && bonds ? "Bond and show-cause hearings" : (contempt ? "Show-cause hearings" : "First appearances: bond hearings")
    }
}

enum CalendarCalls {
    /// How hard the State bargains in front of this judge, from its memory of the judge's rulings (-0.3 to 0.3).
    static var prosecutorEdge = 0.0
    /// How the judge has ruled lately, which both sides take into account.
    static var memory = JudgeMemory()
    /// How full the county jail is (people held over beds), 0 to a little over 1.
    static var jailLoad = 0.0


    /// The charges a placeholder calendar matter may carry before it is bound to a real defendant.
    private static let placeholderLaws = ["felonyLarceny", "pwisd", "awdw", "feloniousBE", "fleeing", "embezzlement", "possSchedII",
                                          "breakingVehicle", "larcenyMerchant", "uttering", "commonLawRobbery", "possStolen", "awdwisi", "burglary2"]
    private static let pleaLaws = ["felonyLarceny", "possSchedII", "breakingVehicle", "larcenyMerchant", "feloniousBE",
                                   "uttering", "pwisd", "commonLawRobbery", "possStolen", "strangulation", "awdwisi", "burglary2"]

    /// Where the parties stand on a plea. The State doesn't hand out probation: with a record, a victim, or a chart
    /// that calls for prison, it fights for time, and the defense fights back.
    struct PleaPositions {
        var stateAsk: String
        var defenseAsk: String
        var options: [String]
        var terms = PleaTerms()
    }

    /// The State's position on a plea follows the law and the facts: the class of the offense, the prior record, whether
    /// the charge is violent, whether it repeats an earlier offense, and what the sentencing chart calls for. A heavier
    /// charge or record always draws a harder ask. The defense answers that ask, in proportion, and says why.
    static func pleaPositions(_ law: Law, priors: [PriorConviction], rangeText: String, notes: [String], name: String,
                              activeTerm: Int = 0, occupation: String = "", prosecutor: String = "", defender: String = "",
                              rng: inout SeededRNG) -> PleaPositions {
        let cls = law.ncClass ?? .misd1
        let last = name.components(separatedBy: " ").last ?? name
        let felonies = priors.filter { $0.ncClass.isFelony }.count
        let sameKind = priors.filter { $0.offense.lowercased().contains(law.title.lowercased().components(separatedBy: " ").last ?? "~") }.count
        let violent = [LawCategory.violent, .robbery].contains(law.category) || ["strangulation", "awdwisi", "commonLawRobbery", "burglary2"].contains(law.id)
        let chartActive = notes.contains { $0.contains("calls for an active sentence") }
        // How heavy the case is, in points: the class, the record, violence, a repeat, and the chart.
        var points = 0
        if cls.isFelony {
            points += cls.severity <= NCClass.E.severity ? 3 : (cls.severity <= NCClass.G.severity ? 2 : 1)
        } else if cls == .misdA1 {
            points += 1
        }
        points += 2 * min(felonies, 3) + min(3, max(0, priors.count - felonies))
        if violent { points += 2 }
        if sameKind > 0 { points += 1 }
        if chartActive { points += 4 }
        // The DA's office remembers this judge: after lenient rulings it digs in a notch, after tough ones it bargains a notch.
        if prosecutorEdge > 0.08 { points += 1 } else if prosecutorEdge < -0.08 { points -= 1 }
        // The prosecutor's own style, and what this judge has done with pleas of this kind: a prosecutor who knows the judge
        // turns down hard recommendations asks for less; one who knows the judge takes them asks for more.
        let tier = JudgeMemory.tier(category: law.category, felony: cls.isFelony)
        let tierWords = JudgeMemory.phrase(tier)
        let prosecutorStyle = LawyerStyle.of(prosecutor, prosecutor: true)
        let defenseStyle = LawyerStyle.of(defender, prosecutor: false)
        if !prosecutor.isEmpty { if prosecutorStyle == .hardliner { points += 1 } else if prosecutorStyle == .dealmaker { points -= 1 } }
        var stateSpoken = ""
        let crowdedJail = jailLoad >= 0.9 && !violent
        if crowdedJail { points -= 1 }
        if let f = memory.pleaFollowRate(tier: tier) {
            if f.rate <= 0.3 && prosecutorStyle != .hardliner {
                points -= 1
                stateSpoken = " The State has kept its recommendation to what this court has been willing to accept in recent \(tierWords) pleas."
            } else if f.rate >= 0.8 && prosecutorStyle != .dealmaker {
                points += 1
                stateSpoken = " This court has taken the State's recommendation in most of its recent \(tierWords) pleas."
            }
        }
        // 0 joint probation, 1 split sentence, 2 active time, 3 prayer for judgment, 5 small joint deal.
        var stance: Int
        if chartActive || points >= 6 { stance = 2 }
        else if points >= 4 { stance = 1 }
        else if points >= 2 || cls.isFelony || violent { stance = 0 }
        else { stance = (cls == .misdA1 || cls == .misd1) ? 5 : 3 }
        // Special probation may not exceed one-fourth of the maximum term (G.S. 15A-1351(a)); a term too short to split
        // gets no split offer, and the State asks for probation instead.
        let splitCap = activeTerm <= 0 ? Int.max
            : (cls.isFelony ? StructuredSentencing.maximum(forMinimum: activeTerm, cls: cls) * 30 / 4 : activeTerm / 4)
        if stance == 1 && splitCap < 1 { stance = 0 }
        // The jail time in a split sentence grows with the class and the record.
        var wantedDays = cls.isFelony ? (cls.severity <= NCClass.F.severity ? 90 : 60) + (felonies > 0 ? 30 : 0)
                                      : (violent || priors.count >= 2 ? 30 : (cls == .misdA1 || cls == .misd1 ? 14 : 10))
        if sameKind > 0 && !cls.isFelony { wantedDays += 10 }
        let jailDays = max(1, min(wantedDays, splitCap))

        var reasons: [String] = []
        if cls.isFelony { reasons.append("This is a \(cls.shortLabel), and the State weighs it as one.") }
        if felonies >= 2 { reasons.append("\(last) has \(felonies) prior felonies. Probation has been tried.") }
        else if felonies == 1 { reasons.append("\(last) has a felony conviction already.") }
        else if !priors.isEmpty { reasons.append("\(last) has \(priors.count) earlier conviction\(priors.count == 1 ? "" : "s").") }
        if sameKind > 0 { reasons.append("It's the same kind of offense \(last) was convicted of before.") }
        if violent { reasons.append(rng.pick(["This was a violent offense, and the State takes it seriously.", "The victim wants \(last) to serve time, and the State agrees.", "Someone was hurt, and the State won't treat that as a small matter.", "The injuries in this case were real, and the State asks for a sentence that reflects them.", "This was a violent offense, and the victim is still recovering.", "The State is concerned about the danger \(last) poses to the person involved.", "Violence is why the State is not offering probation here.", "A person was seriously hurt here, and the State doesn't think probation reflects that.", "The State has to take into account that \(last) put someone in danger of real harm.", "The injuries were documented, and the State asks for a sentence that matches them.", "This was not a misunderstanding. Someone was injured, and the State asks for time.", "The State has spoken with the victim, who is still dealing with what happened.", "Cases involving violence are the ones the State is least willing to discount."])) }
        if chartActive { reasons.append("The sentencing chart calls for an active sentence at this record level.") }
        if reasons.isEmpty { reasons.append(rng.pick(["A plea doesn't erase what happened.", "The State made its offer already. This is it.", "The State already gave ground to reach this plea.", "The offer reflects the evidence the State has, and the State won't go lower.", "A plea is a benefit, and the State has already extended it.", "\(last) is getting a break by pleading, and the State believes the sentence it asks for is fair.", "The State has weighed the facts and the record and this is the figure it can stand behind.", "The offer already accounts for the weaknesses in the State's case, and it won't move.", "The State has been reasonable up to now, and this is where the State stays.", "Pleading guilty already gets \(last) a lower number than a trial would.", "The State took the record into account when it made the offer, and nothing since has changed that.", "This is the same recommendation the State would make in any case like this one.", "The State isn't asking for the most it could. It's asking for what's fair."])) }
        let why = reasons.prefix(3).joined(separator: " ")

        // What the defense can say for its client, from what is actually known.
        let working = !occupation.isEmpty && !occupation.lowercasedPhrase.contains("unemployed")
        var forClient: [String] = []
        if priors.isEmpty { forClient.append("\(last) has no record") }
        else if felonies == 0 { forClient.append("\(last) has no felony convictions") }
        if working { forClient.append("\(last) works as \(occupation.lowercasedPhrase.withIndefiniteArticle) and supports a household on it") }
        forClient.append("\(last) took responsibility early and saved the State a trial")
        if violent { forClient.append("a plea spares the victim from testifying") }
        func argue(_ extra: String = "") -> String {
            var pool = forClient
            var picked: [String] = []
            while picked.count < 2 && !pool.isEmpty { picked.append(pool.remove(at: rng.int(0...(pool.count - 1)))) }
            var out = (picked.isEmpty ? "" : picked.joined(separator: "; ").capitalizedFirst + ".")
            if !extra.isEmpty { out += " " + extra }
            return out.trimmingCharacters(in: .whitespaces)
        }
        // The defense answers the State's own ground.
        var answer = ""
        if felonies >= 2 { answer = "The State says probation has been tried before, but \(last) is in a different place now." }
        else if sameKind > 0 { answer = "An earlier conviction doesn't make this one worse than what it is." }
        else if chartActive { answer = "We understand what the chart says; we ask the court to weigh \(last)'s circumstances within it." }

        // The probation a joint recommendation names; the judgment entered on it carries the same terms.
        let months = cls.isFelony ? 24 : (priors.isEmpty ? 12 : 18)
        let supervision = !cls.isFelony && priors.isEmpty && !violent && rng.chance(0.4) ? "unsupervised" : "supervised"
        let hours = rng.pick([24, 50, 75, 100])
        // The terms a joint recommendation names fit the offense.
        var terms = PleaTerms()
        terms.months = months
        terms.supervised = supervision == "supervised"
        var condition = ""
        switch law.category {
        case .violent, .robbery, .family:
            condition = " and an anger management course"; terms.treatment = 1
        case .drugs:
            condition = " and a substance abuse assessment with any treatment recommended"; terms.treatment = 2
        case .property, .whiteCollar:
            condition = " and restitution to the victim"; terms.restitution = true
        case .traffic:
            condition = " and \(hours) hours of community service"; terms.communityHours = hours
        default:
            if rng.chance(0.5) { condition = " and \(hours) hours of community service"; terms.communityHours = hours }
            else { condition = " and a curfew for the first six months"; terms.curfewDays = 180 }
        }
        if violent { terms.stayAway = true; condition += ", and no contact with the victim" }
        // A small case's deal: community service and one other condition, unsupervised.
        var smallKind = 0
        switch law.category {
        case .property, .whiteCollar: smallKind = 3
        case .drugs: smallKind = 2
        case .violent, .family: smallKind = 1
        default: smallKind = rng.int(0...3)
        }
        let smallCondition = ["unsupervised probation for six months", "a stay-away condition and unsupervised probation",
                              "an anger management or substance abuse class", "restitution paid within 60 days"][smallKind]
        var smallTerms = PleaTerms()
        smallTerms.months = 6
        smallTerms.communityHours = hours
        smallTerms.stayAway = smallKind == 1
        smallTerms.treatment = smallKind == 2 ? 1 : 0
        smallTerms.restitution = smallKind == 3
        var stateAsk: String
        let defenseAsk: String
        switch stance {
        case 2:
            stateAsk = "The State will take the plea, but not a probation deal. We ask for \(rangeText) active. " + why
            if violent && (cls.isFelony || felonies > 0) || felonies >= 2 {
                defenseAsk = "Asks for a split sentence at most, not the full term. " + argue(answer)
            } else if chartActive {
                defenseAsk = "Asks the court to consider a split sentence in place of the full active term, and credit for any time already served. " + argue(answer)
            } else {
                defenseAsk = "Asks for a suspended sentence and supervised probation. " + argue(answer)
            }
        case 1:
            stateAsk = "The State asks for \(rangeText) suspended, with \(jailDays) day\(jailDays == 1 ? "" : "s") in the county jail up front as special probation, then 18 months supervised. " + why
            defenseAsk = "Asks for regular probation without the jail time. " + argue(answer.isEmpty ? "Jail now would cost \(last) the job that pays any restitution, and if probation fails, the court will see us again." : answer)
        case 3:
            stateAsk = Variety.pick(["The State doesn't oppose a prayer for judgment continued on payment of costs. \(last) has no record, and this was a mistake, not a pattern.",
                                 "The State is satisfied with a PJC and costs. \(last) has no record and has done everything asked since the arrest.",
                                 "Given \(last)'s clean record and the low class of the offense, the State asks for a prayer for judgment continued. The conviction stays on the books; that's enough.", "The State has no objection to a prayer for judgment continued with costs. \(last) has stayed out of trouble, and this is the kind of case a PJC is for.", "The State agrees to a PJC and costs. \(last) has no prior record, and nothing here suggests it will happen again.", "For an offense this minor, the State is comfortable with a prayer for judgment continued. \(last) has been cooperative throughout.", "The State will join in a PJC on costs. This was one lapse in an otherwise clean record for \(last).", "A PJC and payment of costs is fair here, and the State asks for nothing more. \(last) has done everything asked.", "The State has reviewed \(last)'s record, found nothing, and consents to a prayer for judgment continued with costs."], rng: &rng)
            defenseAsk = "We join the State. " + argue()
            if !priors.isEmpty { stateAsk = Self.withRecord(stateAsk) }
        case 5:
            stateAsk = "The State and defense jointly recommend \(hours) hours of community service within 90 days, \(smallCondition), and costs, with the charge reduced to a plea of guilty. "
                + Variety.pick(["No one was hurt, and this resolves it fairly.", "\(last) has no record and has cooperated since the arrest.", "A trial would cost more than the case is worth.", "The harm was minor, and both sides would rather see this finished.", "\(last) has been compliant since the arrest, and the service hours are a real consequence.", "Both sides agree this is a proportionate result.", "The court's time is better spent on cases that need it, and this one can be resolved today.", "It was a minor charge, and this resolves it without a trial.", "\(last) took responsibility early, and the State is glad to resolve it this way."], rng: &rng)
            defenseAsk = "We agree with the State. " + argue()
            if !priors.isEmpty { stateAsk = Self.withRecord(stateAsk) }
        default:
            let recordLine = priors.isEmpty
                ? "\(last) has no real record and took responsibility early."
                : "It's a fair resolution given \(last)'s record and what the State can prove."
            stateAsk = "The State and defense jointly recommend \(rangeText), suspended, \(months) months of \(supervision) probation\(condition), and costs. "
                + recordLine + (violent ? " The victim was consulted and agrees." : "")
            defenseAsk = "We agree with the State's recommendation. " + argue(answer)
        }
        var stateAskFinal = stateAsk
        var defenseAskFinal = defenseAsk
        // What the lawyers add from knowing this judge and each other.
        if (stance == 1 || stance == 2) && !stateSpoken.isEmpty && rng.chance(0.7) { stateAskFinal += stateSpoken }
        if crowdedJail && (stance == 1 || stance == 2) && rng.chance(0.6) { stateAskFinal += " The jail is at capacity, and the State is not asking for jail time it does not need on a non-violent case." }
        if (stance == 1 || stance == 2), let fav = memory.pleaFavorite(tier: tier), fav.share >= 0.5 {
            if fav.option == 0 { defenseAskFinal += " This court has put most recent \(tierWords) defendants on probation." }
            else if fav.option == 4 && stance == 2 { defenseAskFinal += " This court has taken a split sentence in most recent \(tierWords) pleas." }
        }
        if (stance == 1 || stance == 2) && defenseStyle == .fighter && !defender.isEmpty { defenseAskFinal += " The defense is ready to try this case if the State will not move." }
        if defenseStyle == .stretched && !defender.isEmpty && stance != 3 && stance != 5 {
            // A lawyer with too many cases keeps it short: the answer to the State's ground is dropped.
            defenseAskFinal = defenseAskFinal.components(separatedBy: ". ").prefix(2).joined(separator: ". ")
            if !defenseAskFinal.hasSuffix(".") { defenseAskFinal += "." }
        }
        // Where the judge starts when setting the probation terms: what the parties proposed.
        var startTerms = PleaTerms()
        startTerms.months = 12
        startTerms.supervised = true
        if stance == 0 { startTerms = terms } else if stance == 5 { startTerms = smallTerms }
        let options = [
            "Accept the plea; suspended sentence and probation, on terms you set" + (stance == 0 || stance == 5 ? " (joint recommendation)" : (stance == 3 ? "" : " (defense's ask)")),
            "Accept the plea; continue prayer for judgment on costs" + (stance == 3 ? " (State's ask)" : ""),
            "Accept the plea; impose \(rangeText) active" + (stance == 2 ? " (State's ask)" : ""),
            "Reject the plea; set the case for trial",
            "Accept the plea; split sentence: \(jailDays) day\(jailDays == 1 ? "" : "s") in jail, then probation" + (stance == 1 ? " (State's ask)" : "")
        ]
        return PleaPositions(stateAsk: stateAskFinal, defenseAsk: defenseAskFinal, options: options, terms: startTerms)
    }

    /// The days in jail a split sentence's option names.
    static func splitDays(_ option: String) -> Int {
        guard let range = option.regexRange(of: #"\d+(?= days in jail)"#, options: .regularExpression) else { return 30 }
        return Int(option[range]) ?? 30
    }

    /// The sentence a plea would carry for this offense and record: the term for an active sentence, the range as
    /// the parties describe it, and anything the court should know about what the chart allows.
    static func pleaTerms(_ law: Law, priors: [PriorConviction]) -> (active: Int, rangeText: String, notes: [String]) {
        let cls = law.ncClass ?? .misd1
        let record = PriorRecord(priors: priors, onSupervision: false)
        var notes: [String] = []
        if cls.isFelony, let cell = StructuredSentencing.felonyCell(cls, level: record.felonyLevel) {
            if [.A, .B1, .B2, .C, .D, .E].contains(cls) { notes.append("PJC not allowed for this class.") }
            if !cell.dispositions.contains(.community) && !cell.dispositions.contains(.intermediate) {
                notes.append("At prior record level \(SentenceFormat.romanLevels[record.felonyLevel - 1]) the chart calls for an active sentence; suspending it departs from Structured Sentencing.")
            }
            if !cell.dispositions.contains(.active) {
                notes.append("At prior record level \(SentenceFormat.romanLevels[record.felonyLevel - 1]) the chart allows only community punishment; an active term departs from Structured Sentencing.")
            }
            return (cell.presumptive.low, "\(cell.presumptive.low)–\(StructuredSentencing.maximum(forMinimum: cell.presumptive.low, cls: cls)) months", notes)
        }
        let cell = StructuredSentencing.misdemeanorCell(cls, level: record.misdemeanorLevel)
        let active = max(1, (cell?.maxDays ?? 30) / 3)
        if let cell, !cell.dispositions.contains(.active) {
            notes.append("At this prior conviction level the chart allows only community punishment; an active term departs from it.")
        }
        return (active, "\(active) day\(active == 1 ? "" : "s")", notes)
    }

    /// Ties a matter to the real case it is about: the defendant, the docket, the charge, and the record.
    static func bind(_ m: CalendarMatter, to c: CourtCase) -> CalendarMatter {
        var bound = m
        let oldName = m.personName
        let law = c.charges.first?.law
        func swap(_ text: String) -> String {
            var out = text.replacingOccurrences(of: oldName, with: c.defendant.name)
            if let oldLaw = m.lawID.map({ LawLibrary.law($0).title }), let law, oldLaw != law.title, !out.contains(law.title) {
                out = out.replacingOccurrences(of: oldLaw, with: law.title)
            }
            return out
        }
        bound.personID = c.defendant.personID
        bound.personName = c.defendant.name
        bound.personAge = c.defendant.age
        bound.occupation = c.defendant.occupation
        bound.docket = c.docket
        bound.pendingCase = c
        if m.kind == .quickPlea || m.kind == .continuance, let voice = VictimStatement.statement(for: c, kind: m.kind, seed: c.seed) {
            bound.victimVoice = voice.text
            bound.victimWish = voice.wish
        }
        if m.kind == .quickPlea, let charged = law {
            // Most pleas are bargains: the State often reduces the charge, more so when the charge as filed would carry
            // mandatory prison time.
            var bargainRNG = SeededRNG(seed: c.seed ^ 0xBA6A)
            let lesser = c.charges.first?.lesserLaw
            let chargedForcesActive = pleaTerms(charged, priors: c.defendant.priors).notes.contains { $0.contains("calls for an active sentence") }
            let reduced = lesser.map { _ in bargainRNG.chance(chargedForcesActive ? 0.75 : 0.5) } ?? false
            let law = reduced ? lesser! : charged
            let cls = law.ncClass ?? .misd1
            let terms = pleaTerms(law, priors: c.defendant.priors)
            let priorCount = c.defendant.priors.count
            bound.lawID = law.id
            bound.priors = c.defendant.priors
            bound.isFelony = cls.isFelony
            bound.activeTerm = terms.active
            bound.lawNote = terms.notes.filter { !$0.hasPrefix("PJC not allowed") }.joined(separator: " ")
            if bound.lawNote?.isEmpty == true { bound.lawNote = nil }
            // Option 1 is the prayer for judgment; it isn't offered where the law bars it.
            if [NCClass.A, .B1, .B2, .C, .D, .E].contains(cls) { bound.unavailableOptions = [1] }
            bound.summary = "\(c.defendant.name), \(c.defendant.age), \(c.defendant.occupation.lowercasedPhrase.withIndefiniteArticle), offers to plead guilty to "
                + (reduced ? "the reduced charge of \(law.title) (\(cls.shortLabel)); the State will dismiss the \(charged.title) charge" : "\(law.title) (\(cls.shortLabel))")
                + ". Prior record: \(priorCount == 0 ? "none" : "\(priorCount) conviction\(priorCount == 1 ? "" : "s")")."
            if let wrinkle = PleaColloquies.wrinkle(for: c) {
                bound.colloquy = wrinkle
                bound.summary += " " + wrinkle.summary
            }
            var rng = SeededRNG(seed: c.seed ^ 0x9EA)
            let positions = pleaPositions(law, priors: c.defendant.priors, rangeText: terms.rangeText, notes: terms.notes,
                                          name: c.defendant.name, activeTerm: terms.active, occupation: c.defendant.occupation,
                                          prosecutor: c.prosecutor, defender: c.defenseAttorney, rng: &rng)
            bound.suggestedTerms = positions.terms
            bound.stateAsk = positions.stateAsk
            bound.defenseAsk = positions.defenseAsk
            bound.options = positions.options
        } else {
            bound.summary = m.summary.replacingOccurrences(of: oldName, with: c.defendant.name)
            if let law {
                // Only the placeholder charge as a whole ("on Felony Larceny." or "on Felony Larceny,"), never as the start of a
                // longer title, or "Assault with a Deadly Weapon" turns into a doubled name.
                for id in placeholderLaws {
                    let old = LawLibrary.law(id).title
                    for end in [".", ",", ";"] {
                        bound.summary = bound.summary.replacingOccurrences(of: " on \(old)\(end)", with: " on \(law.title)\(end)")
                    }
                }
            }
            bound.stateAsk = swap(m.stateAsk)
            bound.defenseAsk = swap(m.defenseAsk)
        }
        // Someone this court has judged before: the State says so, more pointedly the more often it has happened.
        if let remark = returnRemark(for: c) { bound.stateAsk = remark + " " + bound.stateAsk }
        if let remark = defenseReturnRemark(for: c) { bound.defenseAsk = remark + " " + bound.defenseAsk }
        return bound
    }

    /// What defense counsel says when the client has been here before: a lawyer who has stood with the person already.
    static func defenseReturnRemark(for c: CourtCase) -> String? {
        let before = c.defendant.priors.filter(\.fromThisCourt).count
        guard before >= 2 else { return nil }
        let last = c.defendant.name.components(separatedBy: " ").last ?? c.defendant.name
        var rng = SeededRNG(seed: c.seed ^ 0x5DE)
        return Variety.pick(["Counsel has stood with \(last) before and asks for something other than jail.",
                         "Counsel knows this is not \(last)'s first time here and asks the court to look at the whole picture.",
                         "Counsel concedes \(last)'s history and asks for terms \(last) can actually meet.", "Counsel has represented \(last) before and asks the court to look past the file to the person.", "Counsel acknowledges the record and asks for terms that fit this case rather than the history.", "Counsel notes \(last) has come back before this court and asks for a sentence built to keep \(last) from coming back again.", "Counsel asks the court to remember that \(last)'s earlier cases came at a different time in \(last)'s life.", "Counsel agrees the history is there and asks for conditions that deal with what's behind it.", "Counsel says \(last) is working to turn things around and asks for the chance to show it.", "Counsel acknowledges the prior matters and asks the court to treat this one on its own facts.", "Counsel doesn't dispute the record and asks for a sentence \(last) can actually complete.", "Counsel asks that the court weigh what \(last) has done since the last case, not only what's in the file."], rng: &rng)
    }

    /// What the prosecutor notes about a defendant who has been before this court before (nothing the first time).
    static func returnRemark(for c: CourtCase) -> String? {
        // Counted by court appearances, the way the news counts them, not only by convictions.
        let appearances = c.defendant.history.filter { !$0.docket.hasSuffix("(PV)") && $0.docket != c.docket }.count
        let before = max(c.defendant.priors.filter(\.fromThisCourt).count, appearances)
        guard before >= 1 else { return nil }
        let last = c.defendant.name.components(separatedBy: " ").last ?? c.defendant.name
        let words = ["second", "third", "fourth", "fifth", "sixth", "seventh", "eighth"]
        let ordinal = before - 1 < words.count ? words[before - 1] : "\(before + 1)th"
        var rng = SeededRNG(seed: c.seed ^ 0x2E7)
        if before == 1 {
            return rng.pick(["The State notes \(last) has been in front of this court once before.",
                             "This is \(last)'s second matter before this court.", "This is \(last)'s second case in this court.", "\(last) was here once before, the prosecutor notes.", "The State points out that \(last) has one earlier matter before this court.", "\(last) has one prior matter in this court, the State says.", "The prosecutor notes that \(last) appeared before this court once already.", "This isn't \(last)'s first time here. There was one earlier case.", "The State reminds the court that \(last) has been through this courthouse once before.", "There is one prior case for \(last) in this court.", "\(last) has been in front of this court exactly once before, the State says."])
        }
        return Variety.pick(["This is \(last)'s \(ordinal) matter before this court.",
                         "The prosecutor notes this is the \(ordinal) time \(last) has been in front of this court.",
                         "\(last) is back again: the \(ordinal) case in this court.", "This is the \(ordinal) matter for \(last) in this court.", "The State points out this is \(last)'s \(ordinal) appearance here.", "\(last) has now been before this court \(before + 1) times, the prosecutor notes.", "The State notes this is \(last)'s \(ordinal) case before this court.", "This is the \(ordinal) case the State has brought against \(last) in this court.", "By the prosecutor's count, this is \(last)'s \(ordinal) matter here.", "Counting this one, the State says, it's \(last)'s \(ordinal) case in this courthouse.", "\(last) is no stranger to this court. It's the \(ordinal) case.", "The State points out that this is the \(ordinal) matter in this court for \(last)."], rng: &rng)
    }

    /// What the State asks for at a first appearance, scaled to the most serious charge, the whole record (felony and
    /// misdemeanor convictions) and missed court dates. A murder charge draws a request to hold without bond. A clean-record,
    /// non-violent misdemeanor gets an unsecured bond; a violent charge, any record, any missed court date, or any felony gets
    /// a secured bond. A violent misdemeanor is never set below the usual figure for a Class 1 misdemeanor.
    static func bondScale(_ cls: NCClass?, violent: Bool, felonies: Int, ftas: Int, priors: Int = 0,
                          rng: inout SeededRNG) -> (unsecured: Int, secured: Int, stateAsk: String, wantsSecured: Bool) {
        // A charge with no felony/misdemeanor class of its own (impaired driving is sentenced by level) is set like a Class 1 misdemeanor.
        let cls: NCClass? = cls ?? .misd1
        let severity = cls?.severity ?? NCClass.H.severity
        let misdemeanorPriors = max(0, priors - felonies)
        var base = bondBase(cls)
        if violent && severity > NCClass.I.severity { base = max(base, 2_500) }
        let factor = (1.0 + 0.25 * Double(min(felonies, 6)) + 0.1 * Double(min(misdemeanorPriors, 5)) + 0.5 * Double(min(ftas, 3))) * (violent ? 1.25 : 1.0)
        let jitter = Double.random(in: 0.85...1.2, using: &rng)
        // Even a homicide with a long record is set at no more than $1,000,000 here.
        let secured = roundBond(min(1_000_000, Double(base) * factor * jitter))
        let unsecured = roundBond(Double(min(base, 15_000)) * min(factor, 2.0) * Double.random(in: 0.2...0.8, using: &rng))
        // The State says why: the county's bond schedule for the class (G.S. 15A-535), then what the court may weigh
        // beyond the charge (G.S. 15A-534: the record, missed court dates, danger to the community).
        let classText = cls.map { $0.isFelony ? "Class \($0.rawValue) felony" : "Class \($0.rawValue) misdemeanor" } ?? "Class H felony"
        var adds: [String] = []
        if violent { adds.append("a violent charge") }
        if felonies > 0 { adds.append("\(felonies) prior felon\(felonies == 1 ? "y" : "ies")") }
        if misdemeanorPriors > 0 { adds.append("\(misdemeanorPriors) prior misdemeanor conviction\(misdemeanorPriors == 1 ? "" : "s")") }
        if ftas > 0 { adds.append("\(ftas) missed court date\(ftas == 1 ? "" : "s")") }
        let schedule = "the county's bond schedule (G.S. 15A-535) sets about $\(roundBond(Double(base)).formatted()) for a \(classText)"
        let floorNote = violent && severity > NCClass.I.severity ? ", and a violent charge against a person is treated as at least a Class 1 misdemeanor" : ""
        let because: String
        if adds.isEmpty {
            because = " Why: the schedule amount for a \(classText); no record, no missed court."
        } else {
            because = " Why: schedule is about $\(roundBond(Double(base)).formatted()) for a \(classText), plus \(adds.joined(separator: ", "))."
        }
        let ask: String
        if cls == .A {
            ask = "Hold without bond, or $\(secured.formatted()) secured with house arrest. Why: a Class A felony; the State asks that the defendant be held (G.S. 15A-533) and, if released at all, on house arrest with a secured bond.\(adds.isEmpty ? "" : " The record also counts: \(adds.joined(separator: ", ")).")"
        } else if severity <= NCClass.E.severity && (violent || felonies > 0 || ftas > 0) {
            ask = "$\(secured.formatted()) secured with house arrest." + because
        } else if severity <= NCClass.I.severity || felonies > 0 || misdemeanorPriors > 0 || ftas > 0 || violent {
            ask = "$\(secured.formatted()) secured." + because
        } else {
            ask = "Agrees to an unsecured bond of $\(unsecured.formatted()). Why: a non-violent misdemeanor, no record, no missed court."
            return (unsecured, secured, ask, false)
        }
        return (unsecured, secured, ask, true)
    }

    /// What the defense knows about its client that bears on release, used to argue the bond.
    struct BondContext {
        var violent = false
        var felonies = 0
        var priors = 0
        var ftas = 0
        var employed = true
        var local = true
        var felony = false
        /// What this judge has done on bonds of this kind: releases on a promise or an unsecured bond most of the time,
        /// or almost never. Only set with enough rulings to say.
        var judgeLoose = false
        var judgeRefusesUnsecured = false
        var tierPhrase = ""
        /// A recent release on this kind of charge went wrong, and a ruling the defense can cite as consistency.
        var recentFallout = false
        var precedent: String? = nil
    }

    /// The defense answers the State's position, in proportion to it and with a reason drawn from the client's real
    /// circumstances: ties, work, record, missed court, and what the client can actually post. It answers the State's own
    /// ground (the record, the missed date, the violence) and never asks for something out of scale with the State's ask.
    static func defenseBondAsk(_ scale: (unsecured: Int, secured: Int, stateAsk: String, wantsSecured: Bool), money: BailMoney, last: String,
                               context k: BondContext = BondContext(), rng: inout SeededRNG) -> String {
        let keeper = Variety.pick(["a parent", "a relative", "the pastor", "a pretrial release program", "a grandparent", "an aunt", "a church member", "an employer", "a sibling", "a family friend", "a community supervision program", "a grown child"], rng: &rng)
        // The client's side of the ledger.
        var for_: [String] = []
        if k.local { for_.append("\(last) has lived here for years and has nowhere else to go") }
        if k.employed { for_.append("\(last) has a job to get back to") }
        if k.ftas == 0 { for_.append("\(last) has never missed court") }
        if k.priors == 0 { for_.append("\(last) has no record") }
        else if k.felonies == 0 { for_.append("\(last) has no felony convictions") }
        if !k.violent && !k.felony { for_.append("this is a misdemeanor and no one was hurt") }
        else if !k.violent { for_.append("no one was hurt") }
        var rebuttal = ""
        if k.ftas > 0 { rebuttal = " The State leans on the missed court date, but one missed setting doesn't make \(last) a flight risk, and a monitor answers it." }
        else if k.violent { rebuttal = " The State calls this violent; a monitor and a stay-away condition answer any safety concern without a bond \(last) can't make." }
        else if k.felonies >= 2 { rebuttal = " The State points to the record, but none of it is a failure to appear." }
        else if k.priors > 0 { rebuttal = " The State points to the record, but \(last) has always come back to court." }
        var pool = for_
        var picked: [String] = []
        while picked.count < 1 && !pool.isEmpty { picked.append(pool.remove(at: rng.int(0...(pool.count - 1)))) }
        rebuttal = ""
        let because = " " + (picked.isEmpty ? "\(last) will appear" : picked.joined(separator: "; ").capitalizedFirst) + "." + rebuttal
        let reach = money.reach
        let state = scale.secured
        // This judge has released on a promise or an unsecured bond in most recent bonds of this kind: say so and ask for it.
        if k.judgeLoose && scale.wantsSecured && !(k.violent && k.felony) && state <= 25_000 {
            return "Asks for an unsecured bond; this court has released on unsecured bonds in most of its recent \(k.tierPhrase) cases." + because
        }
        // No money asked for: agree, and say why the law favors it.
        if !scale.wantsSecured {
            return rng.pick(["Agrees to the unsecured bond.", "Asks for a written promise and won't fight the unsecured bond.", "Doesn't oppose release on an unsecured bond.", "Agrees to the unsecured bond and a promise to appear.", "Asks for the unsecured bond; the State has no reason to hold anyone here.", "Has no objection to release on an unsecured bond.", "Consents to an unsecured bond and a written promise to appear.", "Agrees \(last) can be released on a promise, with the usual conditions.", "Doesn't ask for money; a written promise to appear is enough for the State.", "Is satisfied with an unsecured bond given what the State knows about \(last).", "Does not seek a secured bond and agrees to the written promise."])
        }
        let monitor = state >= 20_000 || k.violent
        // Can't pay anything: argue for the least restrictive condition that still fits this charge.
        if reach == 0 {
            if state <= 5_000 && !k.violent && !k.judgeRefusesUnsecured {
                return rng.pick(["Can't pay anything. Asks for a written promise to appear.", "Asks for release to \(keeper), since \(last) can't pay anything.", "Has nothing to post. Asks for release on a written promise.", "Can't afford any bond; asks for release to a responsible person, \(keeper).", "Asks the court not to hold \(last) over money \(last) doesn't have.", "Has no money to post. Asks for a written promise to appear and will accept conditions.", "Asks for release on a promise, since \(last) can't put up anything.", "Asks for release to \(keeper) and a written promise; \(last) has nothing to post.", "Can't afford even a small secured bond; asks the court to release on a promise to appear.", "Asks the court not to keep \(last) in jail just for being poor, and offers a written promise to appear.", "Has no way to post any amount; asks for release on conditions instead of money."])
                    + because
            }
            // On a serious charge the defense counters close to the State, not at zero: a lawyer who asks for nothing loses the middle.
            if state > 5_000 {
                let counter = roundBond(Double(state) * Double.random(in: 0.5...0.65, using: &rng))
                return "Asks for $\(counter.formatted()) secured with house arrest; \(last) has nothing to post, and a monitor answers the safety concern." + because
            }
            return "Asks for house arrest with a monitor and no money bond; \(last) can't pay anything." + because
        }
        if money.cash >= state {
            let options = ["Will post the State's figure.",
                           "Can post the State's figure but asks for it to be unsecured, since \(last) will appear either way."]
            return (k.judgeRefusesUnsecured ? options[0] : rng.pick(options)) + because
        }
        if reach >= state {
            let lower = roundBond(Double(min(state, max(money.cash, state * 6 / 10))) * 0.9)
            let figure = max(500, lower)
            // "In cash" is only said when the client has that much; otherwise the figure is one a bondsman would write.
            let cashLine = figure <= money.cash
                ? "Asks for $\(figure.formatted()) secured, which \(last) can post in cash."
                : "Asks for $\(figure.formatted()) secured, which \(last) can make through a bondsman."
            return rng.pick([cashLine, "Asks the court to cut the State's $\(state.formatted()) to $\(figure.formatted()) secured."]) + because
        }
        // The client can't reach the State's figure. On a serious charge the defense counters in the middle of what the State
        // asks and what the client can post, so the two sides negotiate; on a small bond it asks for what can be posted.
        if state > 5_000 {
            let counter = max(roundBond(Double(state) * Double.random(in: 0.5...0.65, using: &rng)), roundBond(Double(max(reach, 500)) * 0.9))
            let means = money.cash > 0 ? "\(last) has about $\(money.cash.formatted()) to post" : "\(last) has little to post"
            return "Asks for $\(min(counter, state).formatted()) secured" + (monitor ? " with house arrest" : "") + "; \(means), and a monitor answers the safety concern." + because
        }
        let ask = roundBond(Double(max(reach, 500)) * Double.random(in: 0.8...1.0, using: &rng))
        let askText = "$\(min(ask, max(money.cash, reach)).formatted())"
        if !money.bondsman {
            // "The most the client can pay" is the same figure the card shows as what the client has.
            return "Asks for $\(money.cash.formatted()) secured, the most \(last) can pay." + because
        }
        return "Asks for \(askText) secured" + (monitor ? " with house arrest" : "") + "; that is what a bondsman would write for \(last)." + because
    }

    /// The first dollar figure in a line of text ("Asks for $62,500 secured..."), or nil when it names none.
    static func firstDollarAmount(_ text: String) -> Int? {
        guard let r = text.range(of: #"\$[0-9][0-9,]*"#, options: .regularExpression) else { return nil }
        return Int(text[r].filter { $0.isNumber })
    }

    /// The usual secured bond for a charge of this class, before record and missed court dates.
    static func bondBase(_ cls: NCClass?) -> Int {
        switch cls {
        case .A: return 1_000_000
        case .B1, .B2: return 500_000
        case .C: return 250_000
        case .D: return 150_000
        case .E: return 75_000
        case .F: return 50_000
        case .G: return 30_000
        case .H: return 15_000
        case .I: return 7_500
        case .misdA1: return 5_000
        case .misd1: return 2_500
        default: return 1_000
        }
    }

    /// Bonds come in round amounts.
    static func roundBond(_ x: Double) -> Int {
        let step = x >= 100_000 ? 25_000.0 : x >= 20_000 ? 5_000.0 : x >= 5_000 ? 1_000.0 : 500.0
        return max(500, Int((x / step).rounded()) * Int(step))
    }

    /// A newly charged defendant's first appearance in superior court: setting conditions of release.
    /// Court dates the defendant has missed before: failure-to-appear convictions, plus, for someone with an earlier case,
    /// sometimes a missed date that never became a conviction. The same answer at every hearing. A person with no
    /// record has no earlier court dates to miss.
    static func missedCourtDates(_ c: CourtCase) -> Int {
        let d = c.defendant
        // The court date missed in this very case counts too.
        let thisCase = c.background?.missedCourt != nil ? 1 : 0
        guard !d.priors.isEmpty else { return thisCase }
        let convictions = d.priors.filter { $0.offense.lowercased().contains("failure to appear") }.count
        var rng = SeededRNG(seed: c.seed ^ 0xF7A)
        return thisCase + convictions + (rng.chance(0.25) ? 1 : 0)
    }

    static func bondMatter(for c: CourtCase, rng: inout SeededRNG) -> CalendarMatter {
        let d = c.defendant
        let felonies = d.priors.filter { $0.ncClass.isFelony }.count
        let ftas = missedCourtDates(c)
        let violent = c.category == .violent || c.category == .robbery
        let employed = !d.occupation.lowercasedPhrase.contains("unemployed")
        let local = rng.chance(0.75)
        let flight = min(0.6, 0.06 + 0.12 * Double(ftas) + (local ? 0 : 0.12) + (employed ? 0 : 0.06) + 0.02 * Double(d.priors.count))
        let danger = min(0.5, 0.04 + (violent ? 0.08 : 0) + 0.05 * Double(felonies))
        let worst = c.charges.compactMap { $0.law.ncClass }.min { $0.severity < $1.severity }
        var scale = bondScale(worst, violent: violent, felonies: felonies, ftas: ftas, priors: d.priors.count, rng: &rng)
        // The lawyers know this judge. The State's style and what the judge has done on bonds like this one shift the ask,
        // within limits: it never goes below what the charge and record justify, and a hold or a Class A ask is left alone.
        let tier = JudgeMemory.tier(category: c.charges.first?.law.category ?? c.category, felony: worst?.isFelony ?? false)
        let prosecutorStyle = LawyerStyle.of(c.prosecutor, prosecutor: true)
        var context = BondContext(violent: violent, felonies: felonies, priors: d.priors.count, ftas: ftas,
                                  employed: employed, local: local, felony: worst?.isFelony ?? false)
        context.tierPhrase = JudgeMemory.phrase(tier)
        let crowded = jailLoad >= 0.9
        let fallout = memory.recentFallout(tier: tier, asOf: c.sessionDate)
        context.recentFallout = fallout != nil
        // The lawyers hold the judge to what the court has done before: the defense cites a lenient ruling on a like charge,
        // the State a strict one.
        if let lenient = memory.precedent(tier: tier, lenient: true, excluding: d.name, asOf: c.sessionDate), let who = lenient.who, let what = lenient.outcome, rng.chance(0.3) {
            context.precedent = "In State v. \(who), this court ruled on a \(context.tierPhrase) charge: \(what.prefix(1).lowercased() + what.dropFirst())."
        }
        var strictCite = ""
        if let strict = memory.precedent(tier: tier, lenient: false, excluding: d.name, asOf: c.sessionDate), let who = strict.who, let what = strict.outcome, prosecutorStyle != .dealmaker, rng.chance(0.3) {
            strictCite = " In State v. \(who), on a \(context.tierPhrase) charge, this court ordered: \(what.prefix(1).lowercased() + what.dropFirst())."
        }
        if worst != .A && scale.wantsSecured && crowded && !violent && ftas == 0 && felonies == 0 && !(worst?.isFelony ?? false) {
            // With the jail full, the State doesn't ask the court to spend a bed on a clean-record misdemeanor.
            scale.wantsSecured = false
            scale.stateAsk = "Agrees to an unsecured bond of $\(scale.unsecured.formatted()). Why: the jail is at capacity, and this is a non-violent misdemeanor with no record and no missed court; the State won't ask the court to fill a bed over it."
        }
        if worst != .A && scale.wantsSecured {
            var factor = 1.0
            if prosecutorStyle == .hardliner { factor *= 1.1 } else if prosecutorStyle == .dealmaker { factor *= 0.92 }
            var spoken = ""
            if let f = fallout {
                if prosecutorStyle != .dealmaker { factor *= 1.12 }
                if rng.chance(0.4) { spoken += " The State reminds the court that \(f.who), released on \(f.condition) in a \(context.tierPhrase) case, " + (f.kind == "rearrest" ? "was arrested again within weeks." : "missed court.") }
                context.judgeLoose = false
            }
            if crowded && !violent {
                factor *= 0.88
                spoken += " With the jail near capacity, the State has trimmed its figure."
            }
            if let t = memory.bond(tier: tier) {
                context.judgeLoose = t.unsecuredShare >= 0.6
                context.judgeRefusesUnsecured = t.unsecuredShare <= 0.1
                if t.ratio < 0.85 && t.typical > 0 {
                    if prosecutorStyle == .hardliner { factor *= min(1.2, 1 / max(t.ratio, 0.5)) }
                    else if prosecutorStyle == .dealmaker { factor *= max(0.8, t.ratio); }
                } else if t.ratio > 1.1 && t.typical > 0 {
                    factor *= min(1.2, t.ratio)
                }
            }
            // The State reads this defendant and this case, not only the schedule: how old and how like this charge the record is,
            // whether earlier cases were violent, and what ties the defendant has. It asks for less when the facts are mild and more
            // when they are not, so it does not ask the top of the range every time.
            var weighs: [String] = []
            let earlierViolent = d.priors.contains { $0.ncClass.isFelony && Corrections.soundsViolent($0.offense) }
            var caseFactor = 1.0
            let year = Calendar.current.component(.year, from: c.sessionDate)
            if !d.priors.isEmpty {
                let newest = d.priors.map(\.year).max() ?? year
                if year - newest >= 8 { caseFactor *= 0.8; weighs.append("the record is old, nothing in \(year - newest) years") }
                let alike = d.priors.filter { p in c.charges.contains { BondsmanUnderwriting.sameKind(p.offense, $0.law.title) } }.count
                if alike > 0 { caseFactor *= 1.12; weighs.append("\(alike) earlier conviction\(alike == 1 ? "" : "s") for the same kind of offense") }
                else if !earlierViolent && felonies == 0 { caseFactor *= 0.88; weighs.append("none of the record is like this charge") }
                if earlierViolent { caseFactor *= 1.1; weighs.append("an earlier violent conviction") }
            } else {
                caseFactor *= 0.85
            }
            if employed && local && ftas == 0 { caseFactor *= 0.9; weighs.append("steady work and local ties") }
            else if !employed && !local { caseFactor *= 1.1; weighs.append("no job and no local ties") }
            if violent, c.evidence.contains(where: { e in e.side == .prosecution && ["hospital", "surgery", "surgical", "serious injury", "emergency"].contains { e.title.lowercased().contains($0) } }) {
                caseFactor *= 1.1; weighs.append("the victim was seriously hurt")
            }
            caseFactor = min(1.3, max(0.7, caseFactor))
            factor *= caseFactor
            if !weighs.isEmpty { spoken += " The State also notes: " + weighs.prefix(2).joined(separator: "; ") + "." }
            if abs(factor - 1) > 0.03 {
                let old = scale.secured
                let adjusted = roundBond(Double(old) * factor)
                if adjusted != old {
                    scale.secured = adjusted
                    scale.stateAsk = scale.stateAsk.replacingOccurrences(of: "$\(old.formatted()) secured", with: "$\(adjusted.formatted()) secured") + spoken
                } else if !spoken.isEmpty { scale.stateAsk += spoken }
            } else if !spoken.isEmpty { scale.stateAsk += spoken }
        } else if let t = memory.bond(tier: tier) {
            context.judgeLoose = t.unsecuredShare >= 0.6
            context.judgeRefusesUnsecured = t.unsecuredShare <= 0.1
        }
        if fallout != nil { context.judgeLoose = false }
        let voice = VictimStatement.statement(for: c, kind: .firstAppearance, seed: c.seed)
        let moderate = scale.unsecured
        let high = scale.secured
        var money = BailMoney.draw(employed: employed, local: local, ftas: ftas, rng: &rng)
        // Whether a bondsman will write this bond is underwriting: the charge, the record, the State's ask, and the
        // defendant's ties and means decide it, not a coin flip.
        let underwriting = BondsmanUnderwriting.assess(
            BondsmanUnderwriting.inputs(for: c, local: local, employed: employed, ftas: ftas, ask: high, cash: money.cash), seed: c.seed)
        money.bondsman = underwriting.willing
        money.feeRate = underwriting.feeRate
        money.ceiling = underwriting.ceiling
        money.reason = underwriting.reason
        let canPost = money.cash
        let law = c.charges.first?.law
        // Iryna's Law (S.L. 2025-93): a felony charge involving violence. Only a judge sets conditions, the law presumes
        // no condition will reasonably assure the public's safety, and the judge may hold the defendant without bond.
        // Release, if any, is on a secured bond or house arrest with electronic monitoring; after an earlier violent
        // conviction, house arrest with monitoring only.
        // The felony itself has to be a violent one: a drug or child-care felony in a family case is not.
        let violentOffense = c.charges.contains { $0.law.ncClass?.isFelony == true
            && ([LawCategory.violent, .robbery].contains($0.law.category) || Corrections.soundsViolent($0.law.title)) }
        let priorViolent = d.priors.contains { $0.ncClass.isFelony && Corrections.soundsViolent($0.offense) }
        var record = d.priors.isEmpty ? "No record" : "\(d.priors.count) prior\(d.priors.count == 1 ? "" : "s") (\(felonies) felon\(felonies == 1 ? "y" : "ies"))"
        if ftas > 0 { record += ", \(ftas) missed court date\(ftas == 1 ? "" : "s")" }
        var stateAsk = scale.stateAsk
        var defenseAsk = defenseBondAsk(scale, money: money, last: d.lastName, context: context, rng: &rng)
        var options = ["Written promise to appear",
                       "Release to the custody of a designated person or program",
                       "Unsecured bond of an amount you set",
                       "Secured bond of an amount you set",
                       "Secured bond of an amount you set, with electronic house arrest"]
        var unavailable: Set<Int>? = nil
        var lawNote: String? = nil
        if violentOffense {
            options.append("Hold without bond: no condition of release will reasonably assure the public's safety (Iryna's Law)")
            unavailable = priorViolent ? [0, 1, 2, 3] : [0, 1, 2]
            lawNote = "Iryna's Law: violent felony. You may hold without bond; release only on "
                + (priorViolent ? "house arrest (earlier violent conviction)." : "a secured bond or house arrest.")
            if danger >= 0.15 || felonies > 0 || [NCClass.A, .B1, .B2, .C].contains(worst ?? .misd1) {
                stateAsk = "Hold without bond (Iryna's Law). Why: a violent felony\(priorViolent ? ", and \(d.lastName) has an earlier violent conviction" : felonies > 0 ? ", and \(d.lastName) has \(felonies == 1 ? "a prior felony" : "prior felonies") on record" : "")."
            }
            // The defense counters in the middle of what the State would accept short of a hold, not at what the client can pay.
            let counter = max(roundBond(Double(scale.secured) * Double.random(in: 0.5...0.65, using: &rng)), 1_000)
            defenseAsk = (priorViolent ? "Asks for $\(counter.formatted()) secured with house arrest and a monitor." : "Asks for $\(counter.formatted()) secured with a monitor.")
                + " Release on a monitor answers the safety concern the State raises, and \(d.lastName) " + (ftas == 0 ? "has never missed court." : "has come back to court before.")
        }
        // A case the State can't support: the defense argues no probable cause, and the judge may find none and dismiss.
        let soundness = CaseSoundness.of(c)
        // Probable cause is found or not at the first hearing; a case already arraigned or brought back on an order for arrest has had it.
        if soundness == .weak && c.background?.arraigned != true && c.background?.servedOrder == nil {
            options.append("Find no probable cause: release \(d.lastName) and dismiss the charge")
            defenseAsk = "Moves for a finding of no probable cause and dismissal. \(CaseSoundness.evidence(c).prefix(1).uppercased() + CaseSoundness.evidence(c).dropFirst()) \(CaseSoundness.be(c)) all the State has. If the court finds probable cause: " + defenseAsk.prefix(1).lowercased() + defenseAsk.dropFirst()
            stateAsk += " The arrest rests on \(CaseSoundness.evidence(c))."
        } else if soundness == .thin {
            defenseAsk += " The State's evidence is thin: \(CaseSoundness.evidence(c))."
        }
        var summary = "\(d.name), \(d.age), arrested this week on \(c.charges.isEmpty ? "a felony" : chargesPhrase(c)). \(record). \(money.short(against: scale.wantsSecured || violentOffense ? scale.secured : nil))"
        var flightRisk = flight
        var floor = 500
        var suggested = high
        // Back on the court's own order for arrest after missing court: the law requires a secured bond of at least
        // double the last secured bond, or $1,000, and rules out a promise, a custody release, or an unsecured bond
        // (G.S. 15A-534(d1)). A missed court date alone is no ground to hold without bond.
        if let missed = c.background?.missedCourt, let served = c.background?.servedOrder {
            let minimum = c.background?.ftaMinimumBond ?? 1_000
            floor = minimum
            suggested = max(high, minimum)
            flightRisk = min(0.7, flight + 0.15)
            unavailable = (unavailable ?? []).union([0, 1, 2])
            let missedWord = SentenceFormat.shortDate(missed)
            summary = "Back on your order for arrest: \(d.name) missed court on \(missedWord) (\(c.charges.isEmpty ? "the charges" : chargesPhrase(c))) and was picked up \(SentenceFormat.shortDate(served)). \(record). \(money.short(against: suggested))"
            stateAsk = "$\(suggested.formatted()) secured. Why: \(d.lastName) missed court, and the charge and record point to about that figure; G.S. 15A-534(d1) sets a floor of at least double the last secured bond, or $1,000, whichever is more: $\(minimum.formatted()) here."
            defenseAsk = Variety.pick(["\(d.lastName) says the missed date was not willful and has been in touch with counsel since; asks for the $\(minimum.formatted()) minimum.",
                                   "\(d.lastName) is back before the court and wants the case heard; asks for the $\(minimum.formatted()) minimum.",
                                   "\(d.lastName) says there was no intent to avoid the court; asks for the $\(minimum.formatted()) minimum.",
                                   "\(d.lastName) is ready to go forward on the case and asks the court to hold the bond at the $\(minimum.formatted()) minimum.",
                                   "\(d.lastName) understands the court's concern and asks for the $\(minimum.formatted()) minimum, with a firm reminder system."], rng: &rng)
            // The defense counters near the State's figure on a serious charge, not at the legal floor.
            if suggested > 5_000 {
                let counter = max(minimum, roundBond(Double(suggested) * Double.random(in: 0.55...0.7, using: &rng)))
                defenseAsk = defenseAsk.replacingOccurrences(of: "asks for the $\(minimum.formatted()) minimum", with: "asks for $\(counter.formatted()), well under the State's figure")
            }
            lawNote = (lawNote.map { $0 + " " } ?? "")
                + "Missed court: the law requires a secured bond of at least $\(minimum.formatted()) (G.S. 15A-534(d1)). A missed court date alone doesn't allow holding without bond."
        }
        return CalendarMatter(kind: .firstAppearance, personID: d.personID, personName: d.name, personAge: d.age, occupation: d.occupation,
                              docket: c.docket,
                              summary: summary,
                              stateAsk: stateAsk,
                              defenseAsk: defenseAsk,
                              // Every condition G.S. 15A-534(a) allows, with the judge setting any amount.
                              options: options,
                              lawNote: lawNote,
                              pendingCase: c, bond: BondFacts(moderate: moderate, high: high, canPost: canPost, flightRisk: flightRisk, danger: danger,
                                                              feeRate: money.feeRate, bondsman: money.bondsman,
                                                              ceiling: money.ceiling, reason: money.reason,
                                                              stateAsk: scale.wantsSecured || violentOffense ? high : moderate,
                                                              defenseAsk: Self.firstDollarAmount(defenseAsk)),
                              amountOptions: [2, 3, 4], amountRange: floor...max(500_000, high * 2, floor * 2), suggestedAmount: suggested,
                              suggestedAmounts: [2: moderate], unavailableOptions: unavailable,
                              victimVoice: voice?.text, victimWish: voice?.wish)
    }

    /// A jailed defendant asks to have the bond lowered (G.S. 15A-538). The judge sets the new amount.
    static func bondReductionMatter(for c: CourtCase, on date: Date? = nil, courtOrdered: Bool = false, rng: inout SeededRNG) -> CalendarMatter {
        let d = c.defendant
        var held = c.background.map { max($0.custodyDays, 1) } ?? rng.int(40...210)
        // No more days in jail than have passed since the arrest.
        if let date, let arrest = c.investigation?.facts?.arrest ?? c.investigation?.facts?.incident {
            let since = CourtCalendar.calendar.dateComponents([.day], from: CourtCalendar.calendar.startOfDay(for: arrest),
                                                             to: CourtCalendar.calendar.startOfDay(for: date)).day ?? held
            held = max(1, min(held, since))
        }
        let worstClass = c.charges.compactMap { $0.law.ncClass }.min { $0.severity < $1.severity }
        let priorFelonies = d.priors.filter { $0.ncClass.isFelony }.count
        let violent = c.category == .violent || c.category == .robbery
        let noBond = c.background?.bondStatus.hasPrefix("Held without bond") ?? false
        // The bond the defendant is actually held on, when the file says it.
        let current = Corrections.dollars(in: c.background?.bondStatus)
            ?? bondScale(worstClass, violent: violent, felonies: priorFelonies, ftas: 0, rng: &rng).secured
        var jailed = c
        if var bg = jailed.background {
            bg.custodyDays = held
            bg.onRelease = false
            bg.bondStatus = noBond
                ? "Held without bond under Iryna's Law; in custody for \(held) day\(held == 1 ? "" : "s")."
                : "Held on a $\(current.formatted()) secured bond; in custody for \(held) day\(held == 1 ? "" : "s")."
            jailed.background = bg
        }
        let employed = !d.occupation.lowercasedPhrase.contains("unemployed")
        // What the defendant told the court at the first hearing, when the court heard it.
        let ftas = missedCourtDates(c)
        let drawn = BailMoney.draw(employed: employed, local: true, ftas: ftas, rng: &rng)
        let cashOnHand = c.background?.canPost ?? drawn.cash
        // The same underwriting as at the first hearing, against the bond the defendant is held on now.
        let reUnderwriting = BondsmanUnderwriting.assess(
            BondsmanUnderwriting.inputs(for: c, local: true, employed: employed, ftas: ftas, ask: current, cash: cashOnHand), seed: c.seed)
        let money = BailMoney(cash: cashOnHand, feeRate: c.background?.bondsmanRate ?? reUnderwriting.feeRate,
                              bondsman: c.background?.bondsmanWilling ?? reUnderwriting.willing,
                              ceiling: c.background?.bondsmanCeiling ?? reUnderwriting.ceiling,
                              reason: c.background?.bondsmanReason ?? reUnderwriting.reason)
        let canPost = money.cash
        let felonies = d.priors.filter { $0.ncClass.isFelony }.count
        let flight = min(0.6, 0.06 + 0.12 * Double(ftas) + (employed ? 0 : 0.06) + 0.02 * Double(d.priors.count))
        let danger = min(0.5, 0.04 + (violent ? 0.08 : 0) + 0.05 * Double(felonies))
        let law = c.charges.first?.law.title.lowercased() ?? "the charge"
        // Iryna's Law limits release on a violent felony to a secured bond or house arrest.
        let violentOffense = c.charges.contains { $0.law.ncClass?.isFelony == true }
            && (violent || c.charges.contains { Corrections.soundsViolent($0.law.title) })
        let priorViolent = d.priors.contains { $0.ncClass.isFelony && Corrections.soundsViolent($0.offense) }
        let unavailable: Set<Int>? = violentOffense ? (priorViolent ? [0, 3, 4] : [3, 4]) : nil
        let record = (d.priors.isEmpty ? "No record" : "\(d.priors.count) prior\(d.priors.count == 1 ? "" : "s")")
            + (ftas > 0 ? ", \(ftas) missed court date\(ftas == 1 ? "" : "s")" : "") + "."
        let onHoldNoBond = (c.background?.bondStatus.hasPrefix("Held on a probation hold") ?? false) && Corrections.dollars(in: c.background?.bondStatus ?? "") == nil
        let heldText = onHoldNoBond ? "held \(held) day\(held == 1 ? "" : "s") on a probation hold, with no bond set on this charge" : noBond ? "held \(held) day\(held == 1 ? "" : "s") without bond" : "held \(held) day\(held == 1 ? "" : "s") on $\(current.formatted())"
        let opening = courtOrdered
            ? "Your bond review: \(d.name), \(heldText) on \(law)."
            : "\(d.name), \(heldText) on \(law), asks for \(noBond ? "conditions of release" : "a lower bond")."
        let wanted = money.canMake(current) ? nil : roundBond(Double(max(money.reach, 500)) * 0.8)
        let stateAsk = PartyPositions.stateOnReduction(PartyPositions.facts(for: c, ftas: ftas, noBond: noBond),
                                                       current: current, requested: wanted).line
        let defenseAsk: String
        if !noBond && money.canMake(current) {
            defenseAsk = "Can post the $\(current.formatted()) as it stands; asks to leave it."
        } else if money.reach == 0 {
            defenseAsk = rng.pick(["Can't pay anything; asks for a written promise.", "Asks for release to a pretrial program.", "Asks for release on a written promise; \(d.lastName) has nothing to post.", "Asks for release to a family member.", "Has no money to post; asks for release on conditions.", "Asks for a written promise to appear; \(d.lastName) can't pay a bond.", "Asks for release to a responsible relative.", "Asks the court to find a way to release \(d.lastName) without money.", "Asks for supervised release since there's nothing to post.", "Can't afford a bond and asks for a promise to appear."])
        } else {
            defenseAsk = "Asks for $\(roundBond(Double(money.reach) * 0.8).formatted()), within reach through \(money.bondsman ? "a bondsman" : "savings")."
        }
        return CalendarMatter(kind: .bondModification, personID: d.personID, personName: d.name, personAge: d.age, occupation: d.occupation,
                              docket: c.docket,
                              summary: "\(opening) \(record) \(money.short(against: noBond ? nil : current))",
                              stateAsk: stateAsk,
                              defenseAsk: defenseAsk,
                              options: ["Set a new secured bond of an amount you set",
                                        noBond ? "Keep \(d.lastName) held without bond" : "Leave the bond at $\(current.formatted())",
                                        "Set a new secured bond of an amount you set, with electronic house arrest",
                                        "Change to an unsecured bond of an amount you set",
                                        "Release on a written promise to appear"],
                              lawNote: violentOffense ? "Iryna's Law: release only on " + (priorViolent ? "house arrest (earlier violent conviction)." : "a secured bond or house arrest.") : nil,
                              pendingCase: jailed,
                              bond: BondFacts(moderate: current, high: current, canPost: canPost, flightRisk: flight, danger: danger,
                                              feeRate: money.feeRate, bondsman: money.bondsman, ceiling: money.ceiling, reason: money.reason),
                              amountOptions: [0, 2, 3], amountRange: 500...max(500_000, current * 2), suggestedAmount: max(500, min(current / 2, max(500, money.reach))),
                              suggestedAmounts: [3: max(500, current / 2)], unavailableOptions: unavailable)
    }

    /// A stay-away order broken by someone not on probation: a short hearing on criminal contempt (G.S. 5A-11, 5A-15),
    /// not a new trial. The court may jail the person up to 30 days or fine up to $500 (G.S. 5A-12).
    /// A defendant with a prior record is not described as having none.
    static func withRecord(_ text: String) -> String {
        text.replacingOccurrences(of: "has no prior record", with: "has only a minor record")
            .replacingOccurrences(of: "has no record", with: "has only a minor record")
            .replacingOccurrences(of: "'s clean record", with: "'s limited record")
    }

    /// The defense's answer to a violated stay-away order has to fit what the person is said to have done.
    static func contemptDefenses(for conduct: String) -> [String] {
        let text = conduct.lowercased()
        let common = ["Accepts responsibility; asks for a fine.", "My client acknowledges it was a mistake and has already moved out of town.",
                      "Didn't know the order still applied; asks for a warning.",
                      "My client has complied with every other term and asks the court to take that into account."]
        if text.contains("message") {
            return common + ["My client's phone was used by a family member; asks for a warning.",
                             "The other person called first; my client regrets answering and asks for a fine.",
                             "My client says the two were reconciling; I have advised that the order still applies.",
                             "The messages stopped once my client was told they were a problem; asks for a warning."]
        }
        if text.contains("workplace") {
            return common + ["My client's workplace and the protected person's workplace share a parking lot.",
                             "My client says the contact was brief and not meant to frighten anyone; asks for a warning.",
                             "My client had business at that building and did not know the protected person would be there; asks for a warning."]
        }
        if text.contains("parked") {
            return common + ["A relative gave my client the wrong address and my client went there not knowing it was covered.",
                             "My client says the car broke down on that street and was not watching the house; asks for a warning.",
                             "My client has a friend on that street and says the visits had nothing to do with the protected person."]
        }
        return common + ["My client denies the tire and says the note was left in anger, not to threaten; asks for a fine.",
                         "My client says someone else could have damaged the tire and asks for a hearing on that.",
                         "My client regrets the note and has had no other contact since; asks for a warning."]
    }

    static func contemptMatter(person: PersonRecord, order: StayAwayOrder, conduct: String, date: Date, rng: inout SeededRNG) -> CalendarMatter {
        let last = person.lastName
        return CalendarMatter(
            kind: .contempt, personID: person.id, personName: person.name, personAge: person.age(on: date), occupation: person.occupation,
            docket: order.docket + " (contempt)",
            summary: "\(person.name) is accused of violating the stay-away order protecting \(order.protectedName): \(last) \(conduct).",
            stateAsk: Variety.pick(Excuses.contemptState, rng: &rng),
            defenseAsk: Variety.pick(contemptDefenses(for: conduct), rng: &rng),
            options: ["Find willful contempt: 30 days in the county jail", "Find willful contempt: 10 days in the county jail",
                      "Find contempt: a $500 fine", "Not willful: warn \(last) and continue the order"])
    }

    /// Arraignment in superior court (G.S. 15A-941): the plea is entered and the court sets the trial date.
    /// A defendant arrested and brought before the court earlier offers to plead at arraignment.
    static func pleaMatter(for c: CourtCase) -> CalendarMatter {
        let law = c.charges.first?.law ?? LawLibrary.law("felonyLarceny")
        let m = CalendarMatter(kind: .quickPlea, personID: c.defendant.personID, personName: c.defendant.name, personAge: c.defendant.age,
                               occupation: c.defendant.occupation, docket: c.docket, summary: "", stateAsk: "", defenseAsk: "", options: [],
                               lawID: law.id)
        return bind(m, to: c)
    }

    /// How many weeks each side says it needs to get this case ready: a disorderly conduct charge needs a week or two,
    /// a mid-level felony a month or two, and the worst cases up to six months. More counts take longer.
    static func prepWeeks(for c: CourtCase) -> (state: Int, defense: Int) {
        var rng = SeededRNG(seed: c.seed ^ 0xA77A_1E55)
        let worst = c.charges.compactMap { $0.law.ncClass }.min { $0.severity < $1.severity }
        let (state, defense): (ClosedRange<Int>, ClosedRange<Int>)
        switch worst {
        case .A?, .B1?, .B2?: (state, defense) = (12...22, 16...26)
        case .C?: (state, defense) = (8...16, 10...20)
        case .D?, .E?: (state, defense) = (6...12, 8...14)
        case .F?, .G?: (state, defense) = (4...9, 6...11)
        case .H?, .I?: (state, defense) = (3...7, 4...9)
        case .misdA1?: (state, defense) = (2...5, 3...6)
        default: (state, defense) = (1...3, 2...4)
        }
        let extra = c.charges.count > 2 ? 1.25 : 1.0
        let s = Int((Double(rng.int(state)) * extra).rounded())
        let d = Int((Double(rng.int(defense)) * extra).rounded())
        return (s, d)
    }

    /// The defense moves to dismiss a case the State can't prove: its evidence is well short of what the charge requires.
    static func dismissalMatter(for c: CourtCase) -> CalendarMatter {
        let d = c.defendant
        var rng = SeededRNG(seed: c.seed ^ 0xD15_015)
        let charge = c.charges.first?.law.title.lowercased() ?? "the charge"
        let evidence = CaseSoundness.evidence(c)
        let concedes = rng.chance(0.3)
        return CalendarMatter(kind: .dismissalMotion, personID: d.personID, personName: d.name, personAge: d.age, occupation: d.occupation,
                              docket: c.docket,
                              summary: "\(d.name), \(d.age), moves to dismiss the \(charge) charge for insufficient evidence. The State's case is \(evidence).",
                              stateAsk: concedes ? "The State does not oppose dismissal. Its evidence does not reach the charge." : "Opposes. The State says \(evidence) \(CaseSoundness.be(c)) enough to go forward.",
                              defenseAsk: "Moves to dismiss. \(evidence.prefix(1).uppercased() + evidence.dropFirst()) \(CaseSoundness.be(c)) all the State has, and \(CaseSoundness.be(c) == "are" ? "they do" : "it does") not prove the charge.",
                              options: ["Grant the motion; dismiss the charge", "Deny the motion; the case goes on to a plea or trial"],
                              pendingCase: c)
    }

    static func arraignmentMatter(for c: CourtCase) -> CalendarMatter {
        let d = c.defendant
        let jailed = c.background?.isJailed ?? false
        let counts = c.charges.count
        let (stateWeeks, defenseWeeks) = prepWeeks(for: c)
        return CalendarMatter(kind: .arraignment, personID: d.personID, personName: d.name, personAge: d.age, occupation: d.occupation,
                              docket: c.docket,
                              summary: "\(d.name) pleads not guilty to \(counts) count\(counts == 1 ? "" : "s") (\(c.charges.isEmpty ? "the indictment" : chargesPhrase(c))). \(jailed ? "In custody." : "Out on bond.")",
                              stateAsk: "Ready in about \(stateWeeks) week\(stateWeeks == 1 ? "" : "s").",
                              defenseAsk: "Wants \(defenseWeeks) week\(defenseWeeks == 1 ? "" : "s") for discovery.",
                              options: ["Set the trial date now"],
                              pendingCase: c)
    }

    /// A convicted defendant asks the trial judge for a new trial on newly discovered evidence.
    static func reliefMatter(_ m: ReliefMotion, judgeLast: String) -> CalendarMatter {
        let hearing = m.hearingHeld == true
        let heardText = hearing
            ? (m.meritorious
                ? " Hearing: the witness held up on cross."
                : " Hearing: the witness contradicted the affidavit.")
            : ""
        var options = ["Grant: vacate the conviction and order a new trial", "Deny the motion"]
        if !hearing { options.insert("Hold an evidentiary hearing next week before ruling", at: 1) }
        return CalendarMatter(kind: .motionForRelief, personID: m.personID, personName: m.personName, personAge: m.retrial.defendant.age,
                              occupation: m.retrial.defendant.occupation, docket: m.docket,
                              summary: "\(m.personName), convicted of \(m.offense.lowercased()), asks for a new trial on new evidence: \(m.newEvidence)" + heardText,
                              stateAsk: "Opposes: could have been found before trial.",
                              defenseAsk: "New evidence that goes to the heart of the case.",
                              options: options, pendingCase: m.retrial, relief: m)
    }

    /// An officer brings a search warrant application to the judge between matters.
    static func warrantMatter(_ w: WarrantApplication, for c: CourtCase) -> CalendarMatter {
        CalendarMatter(kind: .searchWarrant, personID: c.defendant.personID, personName: c.defendant.name, personAge: c.defendant.age,
                       occupation: c.defendant.occupation, docket: "Pending investigation",
                       summary: "\(w.affiant) of the \(w.agency) asks you to sign a search warrant in the investigation of \(w.offense ?? "a crime"), with \(w.target) as the suspect. To be searched: \(w.place). Read the affidavit before you rule.",
                       stateAsk: w.flaw == .unsworn ? "The officer asks you to issue the warrant on the affidavit as submitted."
                                                    : "The officer swears to the affidavit before you (G.S. 15A-244).",
                       defenseAsk: "No one appears for the person to be searched; a warrant is issued ex parte.",
                       // Striking is only an option when the list of items has catch-all language to strike.
                       options: w.flaw == .overbroad
                        ? ["Sign the warrant as written", "Strike the catch-all language and sign the rest",
                           "Deny: the affidavit doesn't show probable cause"]
                        : (w.flaw == .unsworn
                           ? ["Put the officer under oath, then rule on the affidavit", "Sign the warrant without an oath",
                              "Deny: the affidavit was never sworn"]
                           : ["Sign the warrant as written", "Deny: the affidavit doesn't show probable cause"]),
                       pendingCase: c, warrant: w)
    }

    static func make(county: County, date: Date, docketSequence: Int, people: [PersonRecord], excluding: Set<UUID> = [],
                     seed: UInt64, takenNames: Set<String> = []) -> CalendarCall {
        var rng = SeededRNG(seed: seed)
        var used = Set(people.map(\.name)).union(takenNames)
        let year = Calendar.current.component(.year, from: date) % 100
        var sequence = docketSequence
        func docket(_ felony: Bool) -> String {
            sequence += rng.int(3...40)
            return String(format: "%02d %@ %06d", year, felony ? "CRS" : "CR", sequence)
        }

        var matters: [CalendarMatter] = []
        // Now and then the calendar carries a question about the judge's own conduct.
        if rng.chance(0.07) { matters.append(EthicsQuestions.matter(county: county, rng: &rng)) }
        // Jury selection is switched off until the game has jury trials (see GAME_IDEAS.md); every trial now is a bench trial.
        // if rng.chance(0.08) { matters.append(CourtProceedings.matter(part: .jury, county: county, rng: &rng)) }
        // Pleas come only from defendants already arrested and brought before the court (see GameState).

        // Capacity motions are rare: only now and then, and only for a defendant with a known mental health need.
        var others: [CalendarMatter.Kind] = rng.pick([.failureToAppear, .continuance, .bondModification], count: 2)
        if rng.chance(0.35) { others.append(.capacity) }
        for kind in others {
            let name = NameBank.person(using: &rng, excluding: &used)
            let age = rng.int(19...60)
            let law = LawLibrary.law(Variety.pick(placeholderLaws, rng: &rng))
            let d = docket(true)
            let occupation = NameBank.occupation(age: age, using: &rng)
            switch kind {
            case .failureToAppear:
                matters.append(CalendarMatter(
                    kind: kind, personID: UUID(), personName: name, personAge: age, occupation: occupation, docket: d,
                    summary: "\(name) didn't answer today's calendar call on \(law.title).",
                    stateAsk: Variety.pick(Excuses.missedCourtState, rng: &rng),
                    defenseAsk: Variety.pick(Excuses.missedCourtDefense, rng: &rng),
                    options: ["Issue an order for arrest and forfeit the bond", "Hold the matter open until the afternoon session",
                              "Continue the case three weeks and send a new notice"]))
            case .continuance:
                matters.append(CalendarMatter(
                    kind: kind, personID: UUID(), personName: name, personAge: age, occupation: occupation, docket: d,
                    summary: "The defense moves to continue the trial of \(name) on \(law.title). It would be the \(Variety.pick(["third", "fourth", "second", "fifth", "sixth"], rng: &rng)) continuance.",
                    stateAsk: rng.pick(fittingStateObjections(for: law) + ["No objection.", "No position; make it the last."]),
                    defenseAsk: Variety.pick(Excuses.continuanceDefense, rng: &rng),
                    options: ["Grant the continuance and pick the new trial date", "Deny; the case is ready for trial and you set the date"]))
            case .bondModification:
                matters.append(CalendarMatter(
                    kind: kind, personID: UUID(), personName: name, personAge: age, occupation: occupation, docket: d,
                    summary: "\(name), held \(rng.int(40...210)) days on a \(Variety.pick(["$25,000", "$50,000", "$75,000", "$20,000", "$30,000", "$35,000", "$40,000", "$60,000", "$100,000"], rng: &rng)) secured bond on \(law.title), asks the court to reduce it (G.S. 15A-534).",
                    stateAsk: Variety.pick(Excuses.bondReductionState, rng: &rng),
                    defenseAsk: Variety.pick(Excuses.bondReductionDefense, rng: &rng),
                    options: ["Reduce to an unsecured bond with electronic monitoring", "Leave the bond as set", "Reduce to a $5,000 secured bond"]))
            case .capacity:
                matters.append(CalendarMatter(
                    kind: kind, personID: UUID(), personName: name, personAge: age, occupation: occupation, docket: d,
                    summary: "The defense questions whether \(name) is capable of standing trial on \(law.title).",
                    stateAsk: Variety.pick(Excuses.capacityState, rng: &rng),
                    defenseAsk: Variety.pick(Excuses.capacityDefense, rng: &rng),
                    options: ["Order a forensic evaluation at Central Regional Hospital (about ten weeks)",
                              "Order a local screening evaluation (about three weeks)", "Find the defendant capable; the case is tried this week"]))
            default:
                break
            }
        }

        // A steady probationer asks to end probation early: only once at least half the term is served.
        // Only probation this court imposed: a term from another court goes back to that court.
        let probationers = people.filter { $0.status == .probation && ($0.probation?.imposedInThisCourt ?? false) && !excluding.contains($0.id) }
        let steady = probationers.filter { person in
            guard let term = person.probation, (term.violationRisk ?? 0.2) < 0.25,
                  !(person.violations ?? []).contains(where: { $0.docket == term.docket }),
                  term.tolledSince == nil, person.violations?.isEmpty != false,
                  // Already granted on payment in full, or turned down in the last six months: not back on the next calendar.
                  !(term.conditions ?? []).contains(where: { $0.hasPrefix("Probation terminates upon payment") }),
                  !person.appearances.contains(where: { $0.charges == "Motion to terminate probation early" && $0.date > (Calendar.current.date(byAdding: .month, value: -6, to: date) ?? date) }),
                  let start = ViolationHearings.probationStart(person, term) else { return false }
            // No new conviction since the term began: a new offense is not "full compliance".
            let startYear = Calendar.current.component(.year, from: start)
            if person.priors.contains(where: { $0.docket != term.docket && $0.year >= startYear }) { return false }
            let halfway = start.addingTimeInterval(term.ends.timeIntervalSince(start) / 2)
            return halfway <= date
        }
        if let person = steady.isEmpty ? nil : rng.pick(steady), let term = person.probation, rng.chance(0.5) {
            let owes = (term.monthlyObligation ?? 0) > 0
            let compliance = (term.supervised ?? true) ? "Officer reports full compliance." : "No new charges" + (owes ? "; a balance is still owed." : ".")
            matters.append(CalendarMatter(
                kind: .earlyTermination, personID: person.id, personName: person.name, personAge: person.age(on: date),
                occupation: person.occupation, docket: term.docket,
                summary: "\(person.name) asks to end probation early (\(term.offense)). \(compliance)",
                stateAsk: owes
                    ? Variety.pick(["No position.", "Opposes: money still owed.", "No objection once paid in full.", "No objection; the probation officer reports full compliance.", "Asks for a few more months; the State wants to see the last payment made.", "Defers to the probation officer's report.", "Opposes until the balance is paid.", "No objection if the remaining fines and fees are paid first.", "Wants proof of payment before the State agrees.", "Doesn't oppose, as long as the restitution is paid off.", "The State asks the court to confirm the balance is zero before ending anything.", "Asks that the order stay in place until the last payment clears."], rng: &rng)
                    : rng.pick(["No position.", "No objection.", "The State leaves it to the court.", "No objection to the request.", "No position either way.", "The State takes no position.", "Doesn't oppose it.", "Defers to the court."]),
                defenseAsk: Variety.pick(["A new job needs travel.", "Over half served, no violations.", "Wants to move closer to family.", "Has been on probation most of the term without a violation.", "Wants to start a business and the conditions get in the way.", "Is caring for a parent out of state.", "A job offer in another state depends on being off probation.", "A job in another county requires moving.", "Has paid everything owed and completed every condition.", "Has kept steady work and every appointment since sentencing.", "Wants to enroll in school out of the area.", "Is getting married and moving to a new town.", "Is the only caregiver for a sick relative and needs to travel.", "Has finished treatment and stayed clean."], rng: &rng),
                options: ["Grant: probation ends successfully (G.S. 15A-1342(b))",
                          owes ? "Grant once all money owed is paid" : "Grant; nothing is owed, so probation ends today",
                          "Deny: probation continues as ordered"],
                owesMoney: owes))
        }
        // A probation violation is never a calendar matter: every one is its own hearing, set on the docket by the weekly
        // violation check (GameState.makeViolationHearing), with the report, the probationer's explanation and the options.
        return CalendarCall(date: date, matters: matters)
    }

    /// What a probationer admits at the calendar call. Unsupervised probation has no office visits or drug screens.
    static func pvAdmissionConduct(supervised: Bool) -> String {
        supervised ? "missing two office visits and one drug screen" : "falling behind on court-ordered payments and not finishing the community service ordered"
    }

    struct Result {
        var lines: [String]
        var newPeople: [PersonRecord]
        var updates: [(UUID, (inout PersonRecord) -> Void)]
        var pending: [PendingEvent]
        /// For the career statistics: active and suspended sentences entered on pleas, and probation ended successfully today.
        var activeSentences = 0
        var suspendedSentences = 0
        var probationCompleted = 0
    }

    static func resolve(_ call: CalendarCall, choices: [UUID: Int], amounts: [UUID: Int] = [:], pleaTerms: [UUID: PleaTerms] = [:], judgeName: String, county: County) -> Result {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: call.date.timeIntervalSince1970.bitPattern) ^ UInt64(call.matters.count))
        var lines: [String] = []
        var newPeople: [PersonRecord] = []
        var updates: [(UUID, (inout PersonRecord) -> Void)] = []
        var pending: [PendingEvent] = []
        var activeSentences = 0, suspendedSentences = 0, probationCompleted = 0
        let date = call.date
        let year = Calendar.current.component(.year, from: date)
        let judgeLast = judgeName.components(separatedBy: " ").last ?? judgeName

        for m in call.matters {
            let choice = choices[m.id] ?? 0
            let option = m.optionText(choice, amount: amounts[m.id] ?? m.suggested(for: choice) ?? m.suggestedAmount)
            lines.append("\(m.docket) · \(m.personName) · \(m.kind.label): \(option).")
            switch m.kind {
            case .quickPlea:
                guard choice != 3, let lawID = m.lawID else { continue }
                let law = LawLibrary.law(lawID)
                let cls = law.ncClass ?? .misd1
                let birthYear = year - m.personAge
                var person = PersonRecord(id: m.personID, name: m.personName, birthYear: birthYear, occupation: m.occupation,
                                          background: BackgroundLines.pick(age: m.personAge, occupation: m.occupation, used: [],
                                                                           towns: county.towns, rng: &rng),
                                          priors: m.priors,
                                          propensity: m.priors.isEmpty ? 0.18 : 0.3)
                let termText = m.isFelony ? "\(m.activeTerm)–\(StructuredSentencing.maximum(forMinimum: m.activeTerm, cls: cls)) months" : "\(m.activeTerm) day\(m.activeTerm == 1 ? "" : "s")"
                let sentence: String
                var choice = choice
                if choice == 1 && [.A, .B1, .B2, .C, .D, .E].contains(cls) {
                    // A PJC isn't available for a Class A through E felony; the joint recommendation is entered instead.
                    lines.append("A prayer for judgment continued isn't available for a \(cls.shortLabel) felony; the joint recommendation was entered instead.")
                    choice = 0
                }
                // Days already spent in jail on this charge count against an active term (G.S. 15-196.1).
                let credit = m.pendingCase?.background?.custodyDays ?? 0
                switch choice {
                case 0:
                    // The terms the judge set: length, supervision, and each condition.
                    let chosen = pleaTerms[m.id] ?? m.suggestedTerms ?? PleaTerms()
                    let months = chosen.months
                    let supervised = chosen.supervised
                    let conditions = chosen.conditions
                    sentence = "\(termText) suspended, " + chosen.summary
                    // Terms out of proportion to the offense draw a challenge, and the worst ones are struck down.
                    let appealRisk = PleaAppealRisk.assess(chosen, agreed: m.suggestedTerms, law: law, category: m.pendingCase?.category,
                                                           hasVictim: m.pendingCase?.victimName != nil, isFelony: m.isFelony,
                                                           priors: m.pendingCase?.defendant.priors ?? m.priors, courtCase: m.pendingCase)
                    if appealRisk.value >= 0.4, rng.chance(appealRisk.value) {
                        let filed = Calendar.current.date(byAdding: .day, value: rng.int(14...40), to: date) ?? date
                        pending.append(PendingEvent(due: filed, news: NewsItem(date: filed, kind: .appeal,
                            headline: "\(m.personName) challenges probation terms set by Judge \(judgeLast)",
                            body: "\(m.personName)'s lawyer has asked the Court of Appeals to review the conditions Judge \(judgeLast) attached to a guilty plea in \(m.docket), calling them out of proportion to \(law.title.lowercasedPhrase)." + (appealRisk.reason.map { " " + $0 } ?? ""),
                            docket: m.docket)))
                        if appealRisk.value >= 0.6 {
                            let decided = Calendar.current.date(byAdding: .day, value: rng.int(60...150), to: filed) ?? filed
                            pending.append(PendingEvent(due: decided, news: NewsItem(date: decided, kind: .appeal,
                                headline: "Appeals court strikes conditions in \(m.personName) case",
                                body: "The Court of Appeals vacated the challenged conditions of probation in \(m.docket) and sent the case back to Judge \(judgeLast) for new terms, finding they bore no reasonable relation to the offense.",
                                docket: m.docket)))
                        }
                    }
                    person.status = .probation
                    person.probation = ProbationTerm(docket: m.docket, offense: law.title, isFelony: m.isFelony,
                                                     suspendedSentence: termText,
                                                     activeMonths: m.isFelony ? m.activeTerm : max(1, m.activeTerm / 30),
                                                     ends: Calendar.current.date(byAdding: .month, value: months, to: date) ?? date,
                                                     imposedInThisCourt: true, supervised: supervised, conditions: conditions,
                                                     monthlyObligation: 60, violationRisk: rng.chance(0.5) ? 0.2 : 0.12,
                                                     crvCount: 0, treatmentNeed: TreatmentNeed.none)
                    person.probation?.activeDays = m.isFelony ? nil : m.activeTerm
                    person.probation?.offenseClass = cls
                    person.probation?.starts = date
                case 1:
                    sentence = "Prayer for judgment continued"
                case 4:
                    // Special probation (G.S. 15A-1351): jail first, then supervised probation on the suspended term.
                    // Special probation may not exceed one-fourth of the maximum term (G.S. 15A-1351(a)).
                    let limit = m.isFelony ? StructuredSentencing.maximum(forMinimum: m.activeTerm, cls: cls) * 30 / 4 : m.activeTerm / 4
                    let days = max(1, min(splitDays(m.options.indices.contains(4) ? m.options[4] : ""), max(1, limit)))
                    // Probation begins when the defendant leaves the jail, and runs its 18 months from then.
                    let releaseOnSplit = Calendar.current.date(byAdding: .day, value: max(0, days - credit), to: date) ?? date
                    sentence = "\(termText) suspended; special probation with \(days) day\(days == 1 ? "" : "s") active, then 18 months supervised probation"
                    person.probation = ProbationTerm(docket: m.docket, offense: law.title, isFelony: m.isFelony,
                                                     suspendedSentence: termText,
                                                     activeMonths: m.isFelony ? m.activeTerm : max(1, m.activeTerm / 30),
                                                     ends: Calendar.current.date(byAdding: .month, value: 18, to: releaseOnSplit) ?? releaseOnSplit,
                                                     imposedInThisCourt: true, supervised: true, conditions: ["Special probation: \(days) day\(days == 1 ? "" : "s") in the county jail."],
                                                     monthlyObligation: 60, violationRisk: rng.chance(0.5) ? 0.18 : 0.1,
                                                     crvCount: 0, treatmentNeed: TreatmentNeed.none)
                    person.probation?.activeDays = m.isFelony ? nil : m.activeTerm
                    person.probation?.offenseClass = cls
                    person.probation?.starts = releaseOnSplit
                    person.probation?.splitDaysServed = days
                    let out = releaseOnSplit
                    if out > date {
                        person.status = .incarcerated
                        person.releaseDate = out
                        person.releaseNote = "Special probation: \(days) day\(days == 1 ? "" : "s") in the county jail, ordered on a plea at the calendar call. Probation follows release."
                    } else {
                        person.status = .probation
                    }
                default:
                    sentence = "\(termText) active" + (credit > 0 ? ", with credit for \(credit) day\(credit == 1 ? "" : "s") served" : "")
                    let full = Calendar.current.date(byAdding: m.isFelony ? .month : .day, value: m.activeTerm, to: date) ?? date
                    let release = Calendar.current.date(byAdding: .day, value: -credit, to: full) ?? full
                    if release <= date {
                        // The credit covers the whole term: released from the courtroom.
                        person.status = .free
                        person.releaseNote = "Pleaded guilty at the calendar call; \(termText) active, fully served by \(credit) day\(credit == 1 ? "" : "s") of pretrial credit."
                    } else {
                        person.status = .incarcerated
                        person.releaseDate = release
                        person.releaseNote = "Committed on a guilty plea at the calendar call: \(termText) active" + (credit > 0 ? ", less \(credit) day\(credit == 1 ? "" : "s") of credit." : ".")
                    }
                    if m.isFelony {
                        // Felony actives carry post-release supervision after release (G.S. 15A-1368.2).
                        let start = person.releaseDate ?? date
                        let months = StructuredSentencing.postReleaseMonths(for: cls)
                        let prs = PostReleaseTerm(docket: m.docket, offense: law.title,
                                                  ends: Calendar.current.date(byAdding: .month, value: months, to: start) ?? start,
                                                  supervisionMonths: months, remainingMonths: months)
                        if person.status == .incarcerated { person.pendingPostRelease = prs } else { person.postRelease = prs }
                    }
                }
                if choice == 0 || choice == 4 { suspendedSentences += 1 } else if choice != 1 { activeSentences += 1 }
                person.priors.append(PriorConviction(offense: law.title, ncClass: cls, year: year, county: county.name,
                                                     sentence: sentence, fromThisCourt: true, docket: m.docket,
                                                     sessionKey: Judgment.sessionKey(county: county, date: date)))
                person.appearances.append(PersonRecord.Appearance(docket: m.docket, date: date, charges: law.title,
                                                                  outcome: "Guilty plea at calendar call. \(sentence)"))
                newPeople.append(person)
            case .bondModification where m.pendingCase == nil && choice == 0 && rng.chance(0.2):
                pending.append(PendingEvent(due: Calendar.current.date(byAdding: .day, value: rng.int(20...90), to: date) ?? date,
                                            news: NewsItem(date: date, kind: .arrest,
                                                           headline: "Defendant released on reduced bond charged again",
                                                           body: "\(m.personName), whose bond Judge \(judgeLast) reduced at a calendar call, was arrested again this week, according to the Sheriff's Office.",
                                                           docket: m.docket)))
            case .failureToAppear where choice == 0:
                lines.append(m.options.first?.contains("forfeit") == true ? "Order for arrest issued; bond forfeiture entered (G.S. 15A-544.3)." : "Order for arrest issued.")
            case .earlyTermination:
                if choice == 2 {
                    // A denial is on the person's record, so the same request isn't back on the next calendar.
                    updates.append((m.personID, { person in
                        person.appearances.append(PersonRecord.Appearance(docket: m.docket, date: date, charges: "Motion to terminate probation early",
                                                                          outcome: "Denied: probation continues as ordered"))
                    }))
                    continue
                }
                if choice == 1 && m.owesMoney == true {
                    // Money is still owed: probation ends only once it is paid, within the next three months.
                    updates.append((m.personID, { person in
                        guard var term = person.probation else { return }
                        term.conditions = (term.conditions ?? []) + ["Probation terminates upon payment in full of all money owed."]
                        term.ends = min(term.ends, Calendar.current.date(byAdding: .month, value: 3, to: date) ?? term.ends)
                        person.probation = term
                        person.appearances.append(PersonRecord.Appearance(docket: term.docket, date: date, charges: "Motion to terminate probation early",
                                                                          outcome: "Granted on condition: probation ends once all money owed is paid"))
                    }))
                    continue
                }
                probationCompleted += 1
                let owesMoney = m.owesMoney == true
                updates.append((m.personID, { person in
                    guard let term = person.probation else { return }
                    person.probation = nil
                    // Someone mid-confinement (a quick dip or CRV) stays in custody until released; only the supervision ends.
                    if person.status != .incarcerated { person.status = .free }
                    person.propensity = max(0.03, person.propensity * 0.85)
                    person.appearances.append(PersonRecord.Appearance(docket: term.docket, date: date, charges: "Motion to terminate probation early",
                                                                      outcome: choice == 1 ? "Granted; nothing is owed: probation ended early"
                                                                                           : (owesMoney ? "Granted: probation ended early; the money still owed was docketed as a civil judgment"
                                                                                                        : "Granted: probation ended early")))
                }))
            case .expunction, .bondForfeiture, .drivingPrivilege:
                guard let p = m.petition else { continue }
                let r = Petitions.resolve(m, facts: p, choice: choice, date: date, judgeLast: judgeLast, rng: &rng)
                if p.newPerson == true {
                    var person = PersonRecord(id: m.personID, name: m.personName, birthYear: year - m.personAge, occupation: m.occupation,
                                              background: BackgroundLines.pick(age: m.personAge, occupation: m.occupation, used: [], towns: county.towns, rng: &rng),
                                              priors: m.priors, releaseDate: nil, probation: nil, propensity: p.risk ?? 0.2)
                    r.update(&person)
                    newPeople.append(person)
                } else {
                    updates.append((m.personID, r.update))
                }
                pending += r.later
            case .treatmentReview, .treatmentGraduation:
                guard let r = m.review else { continue }
                let ruling = TreatmentCourts.resolve(m, facts: r, choice: choice, date: date, judgeLast: judgeLast, rng: &rng)
                updates.append((m.personID, ruling.update))
                pending += ruling.later
                if ruling.endsProbation { probationCompleted += 1 }
            case .contempt:
                let days = choice == 0 ? 30 : (choice == 1 ? 10 : 0)
                updates.append((m.personID, { person in
                    if days > 0 {
                        // Contempt time follows a sentence the person is already serving; it never shortens it.
                        let serving = person.status == .incarcerated && (person.releaseDate ?? .distantPast) > date && person.releaseDate != .distantFuture
                        let startsOn = serving ? (person.releaseDate ?? date) : date
                        person.status = .incarcerated
                        if person.releaseDate != .distantFuture {
                            person.releaseDate = Calendar.current.date(byAdding: .day, value: days, to: startsOn)
                            person.releaseNote = "Criminal contempt: \(days) day\(days == 1 ? "" : "s") in the county jail for violating a stay-away order" + (serving ? ", to follow the sentence being served." : ".")
                        }
                    }
                    person.appearances.append(PersonRecord.Appearance(docket: m.docket, date: date, charges: "Criminal contempt (stay-away order)",
                                                                      outcome: option.trimmingTrailingPeriods))
                }))
            case .pvAdmission:
                updates.append((m.personID, { person in
                    guard var term = person.probation else { return }
                    switch choice {
                    case 1:
                        term.conditions = (term.conditions ?? []) + ["Obtain a substance abuse assessment and complete recommended treatment."]
                        term.violationRisk = max(0.05, (term.violationRisk ?? 0.2) - 0.06)
                    case 2:
                        // A quick dip: three days in the county jail, then back on probation (G.S. 15A-1343(a1)(3)).
                        term.violationRisk = max(0.05, (term.violationRisk ?? 0.2) - 0.03)
                        person.status = .incarcerated
                        person.releaseDate = Calendar.current.date(byAdding: .day, value: 3, to: date)
                        person.releaseNote = "Quick dip: three days in the county jail, ordered at the calendar call. Probation resumes on release."
                    case 3:
                        // Credit for earlier CRVs: a misdemeanor CRV never exceeds the suspended time left.
                        let days = ViolationHearings.crvDays(term)
                        guard days > 0 else { break }
                        term.crvCount = (term.crvCount ?? 0) + 1
                        term.crvDaysServed = term.crvCreditDays + days
                        person.status = .incarcerated
                        person.releaseDate = Calendar.current.date(byAdding: .day, value: days, to: date)
                        person.releaseNote = "Confinement in response to violation: \(days) day\(days == 1 ? "" : "s"), ordered at the calendar call. Probation resumes on release."
                    default:
                        break
                    }
                    person.probation = term
                    // The admission is a violation found by the court.
                    person.violations = (person.violations ?? []) + [SupervisionViolation(
                        docket: term.docket, date: date, kind: "Probation violation",
                        conduct: "Admitted the violation at the calendar call",
                        result: option.trimmingTrailingPeriods)]
                    person.appearances.append(PersonRecord.Appearance(docket: m.docket, date: date, charges: "Probation violation (admitted)",
                                                                      outcome: "Calendar call: \(option)"))
                }))
            default:
                break
            }
        }
        return Result(lines: lines, newPeople: newPeople, updates: updates, pending: pending,
                      activeSentences: activeSentences, suspendedSentences: suspendedSentences, probationCompleted: probationCompleted)
    }
}

extension CalendarMatter {
    /// Fields added since a calendar call was first saved decode as their defaults, so an older save still loads.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try c.decode(Kind.self, forKey: .kind)
        personID = try c.decodeIfPresent(UUID.self, forKey: .personID) ?? UUID()
        personName = try c.decodeIfPresent(String.self, forKey: .personName) ?? ""
        personAge = try c.decodeIfPresent(Int.self, forKey: .personAge) ?? 30
        occupation = try c.decodeIfPresent(String.self, forKey: .occupation) ?? ""
        docket = try c.decodeIfPresent(String.self, forKey: .docket) ?? ""
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        stateAsk = try c.decodeIfPresent(String.self, forKey: .stateAsk) ?? ""
        defenseAsk = try c.decodeIfPresent(String.self, forKey: .defenseAsk) ?? ""
        options = try c.decodeIfPresent([String].self, forKey: .options) ?? []
        lawID = try c.decodeIfPresent(String.self, forKey: .lawID)
        priors = try c.decodeIfPresent([PriorConviction].self, forKey: .priors) ?? []
        activeTerm = try c.decodeIfPresent(Int.self, forKey: .activeTerm) ?? 0
        isFelony = try c.decodeIfPresent(Bool.self, forKey: .isFelony) ?? false
        lawNote = try c.decodeIfPresent(String.self, forKey: .lawNote)
        owesMoney = try c.decodeIfPresent(Bool.self, forKey: .owesMoney)
        pendingCase = try c.decodeIfPresent(CourtCase.self, forKey: .pendingCase)
        warrant = try c.decodeIfPresent(WarrantApplication.self, forKey: .warrant)
        relief = try c.decodeIfPresent(ReliefMotion.self, forKey: .relief)
        colloquy = try c.decodeIfPresent(PleaColloquy.self, forKey: .colloquy)
        bond = try c.decodeIfPresent(BondFacts.self, forKey: .bond)
        amountOptions = try c.decodeIfPresent([Int].self, forKey: .amountOptions)
        amountRange = try c.decodeIfPresent(ClosedRange<Int>.self, forKey: .amountRange)
        suggestedAmount = try c.decodeIfPresent(Int.self, forKey: .suggestedAmount)
        unavailableOptions = try c.decodeIfPresent(Set<Int>.self, forKey: .unavailableOptions)
        petition = try c.decodeIfPresent(PetitionFacts.self, forKey: .petition)
        review = try c.decodeIfPresent(TreatmentReviewFacts.self, forKey: .review)
        suggestedAmounts = try c.decodeIfPresent([Int: Int].self, forKey: .suggestedAmounts)
        suggestedTerms = try c.decodeIfPresent(PleaTerms.self, forKey: .suggestedTerms)
    }
}

/// Near Thanksgiving and Christmas, a defendant charged with something non-violent who has a family at home may ask
/// to be there for it: out on bond for the holiday, or a sentence that doesn't put them in jail over it.
enum HolidayAsks {
    /// The holiday a call falls just before: within three weeks of Thanksgiving or Christmas.
    static func upcoming(after date: Date) -> (name: String, date: Date)? {
        let cal = CourtCalendar.calendar
        let year = cal.component(.year, from: date)
        var candidates: [(String, Date)] = []
        for (day, name) in CourtCalendar.holidays(in: year) where name == "Thanksgiving" { candidates.append(("Thanksgiving", day)) }
        if let christmas = cal.date(from: DateComponents(year: year, month: 12, day: 25)) { candidates.append(("Christmas", christmas)) }
        let start = cal.startOfDay(for: date)
        return candidates.first { pair in
            let days = cal.dateComponents([.day], from: start, to: cal.startOfDay(for: pair.1)).day ?? -1
            return days >= 1 && days <= 21
        }.map { (name: $0.0, date: $0.1) }
    }

    static func apply(_ call: inout CalendarCall) {
        guard let holiday = upcoming(after: call.date) else { return }
        for i in call.matters.indices {
            let m = call.matters[i]
            guard [.quickPlea, .bondModification, .firstAppearance].contains(m.kind), let c = m.pendingCase,
                  ![LawCategory.violent, .robbery, .family].contains(c.category),
                  !c.charges.contains(where: { Corrections.soundsViolent($0.law.title) }) else { continue }
            let profile = c.defendant.profile
            let kids = profile?.childCount ?? 0
            let married = profile?.married ?? false
            guard kids > 0 || married else { continue }
            var rng = SeededRNG(seed: c.seed ^ 0x401_1DA7)
            guard rng.chance(0.55) else { continue }
            let last = c.defendant.lastName
            let count = ["", "one", "two", "three", "four", "five"]
            let who = kids > 0 ? (kids == 1 ? "a child" : "\(kids < count.count ? count[kids] : "\(kids)") children") : "a spouse"
            let family = kids > 0 ? (kids == 1 ? "the child" : "the kids") : "the spouse"
            let days = CourtCalendar.calendar.dateComponents([.day], from: CourtCalendar.calendar.startOfDay(for: call.date),
                                                              to: holiday.date).day ?? 0
            let when = days <= 2 ? "in \(days) day\(days == 1 ? "" : "s")" : days <= 9 ? "next week" : days <= 16 ? "in two weeks" : "in three weeks"
            _ = family
            switch m.kind {
            case .quickPlea:
                call.matters[i].defenseAsk += " Wants to be home for \(holiday.name) (\(when))."
            default:
                call.matters[i].summary += " Has \(who); wants to be home for \(holiday.name) (\(when))."
            }
        }
    }
}

/// What the judge decided on one calendar-call or bond-hearing matter, kept so it can be looked back on.
struct CalendarRuling: Codable, Hashable, Identifiable {
    var id = UUID()
    var date: Date
    var kind: CalendarMatter.Kind
    var personName: String
    var docket: String
    var summary: String
    var ruling: String

    /// Which filter in Records shows it.
    enum Group: String, CaseIterable, Identifiable {
        case all, bond, pleas, probation, other
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: return "All"
            case .bond: return "Bond"
            case .pleas: return "Pleas"
            case .probation: return "Probation"
            case .other: return "Other"
            }
        }
    }

    var group: Group {
        switch kind {
        case .firstAppearance, .bondModification, .failureToAppear, .bondForfeiture: return .bond
        case .quickPlea, .arraignment, .dismissalMotion: return .pleas
        case .pvAdmission, .earlyTermination, .treatmentReview, .treatmentGraduation: return .probation
        default: return .other
        }
    }
}


extension CalendarCalls {
    /// What the State says when it objects to a continuance. Each reason is different, so the same line doesn't repeat.
    /// The State's reasons for objecting to a delay, limited to the ones that make sense for this charge: a ballistics
    /// report in an assault case, a lab in a drug case, a bank's records in an embezzlement.
    static func fittingStateObjections(for law: Law) -> [String] {
        let id = law.id
        func has(_ line: String, _ words: [String]) -> Bool { words.contains { line.lowercased().contains($0) } }
        return stateObjections.filter { line in
            if has(line, ["ballistics", "firearms expert"]) && id != "awdw" { return false }
            if has(line, ["fingerprint", "dna"]) && !["awdw", "feloniousBE", "felonyLarceny"].contains(id) { return false }
            if has(line, ["toxicology", "medical examiner", "autopsy"]) && id != "pwisd" { return false }
            if has(line, ["lineup"]) && !["awdw", "feloniousBE", "felonyLarceny"].contains(id) { return false }
            if has(line, ["bank records", "handwriting", "forensic accountant", "adjuster", "lost wages", "repair estimate"]) && !["embezzlement", "felonyLarceny"].contains(id) { return false }
            if has(line, ["victim", "physician who treated"]) && ["pwisd", "fleeing"].contains(id) { return false }
            if has(line, ["youth witness", "juvenile co-defendant", "gas station", "dash camera"]) && !["awdw", "feloniousBE", "felonyLarceny", "fleeing"].contains(id) { return false }
            return true
        }
    }

    /// The State's objection to a continuance, drawn only from reasons that could be true of this case: a victim line only
    /// when there is a victim, lab and records lines only when the file has that kind of evidence, and so on.
    static func fittingStateObjections(for c: CourtCase) -> [String] {
        guard let law = c.charges.first?.law else { return ["No objection, but the State wants a firm date on the calendar."] }
        let hasVictim = c.victimName != nil
        let kinds = Set(c.evidence.filter { $0.side == .prosecution }.map(\.kind))
        let forensic = kinds.contains(.forensic)
        let documents = kinds.contains(.document)
        let recorded = kinds.contains(.video) || kinds.contains(.digital)
        let roles = c.witnesses.map { $0.role.lowercased() }.joined(separator: " ")
        let titles = c.evidence.map { $0.title.lowercased() }.joined(separator: " ")
        let armed = ["weapon", "firearm", "gun", "discharg", "shoot"].contains { law.title.lowercased().contains($0) }
        let traffic = c.category == .traffic || ["fleeing", "recklessDriving", "dwi", "habitualDWI", "hitAndRun"].contains(law.id)
        func has(_ line: String, _ words: [String]) -> Bool { words.contains { line.lowercased().contains($0) } }
        return fittingStateObjections(for: law).filter { line in
            if has(line, ["victim", "her own", "victim's"]) && !hasVictim { return false }
            if has(line, ["medical examiner", "autopsy"]) && !(roles.contains("medical examiner") || titles.contains("autopsy")) { return false }
            if has(line, ["physician who treated", "medical records custodian"]) && !(hasVictim && (roles.contains("physician") || roles.contains("doctor") || roles.contains("nurse") || titles.contains("medical"))) { return false }
            if has(line, ["lab analyst", "dna", "fingerprint", "toxicology", "photographs haven't come back", "photo lineup"]) && !forensic { return false }
            if has(line, ["ballistics"]) && !(armed && forensic) { return false }
            if has(line, ["bank records", "handwriting", "adjuster", "repair estimate"]) && !documents { return false }
            if has(line, ["video", "dash camera", "911 recordings"]) && !recorded { return false }
            if has(line, ["youth witness", "juvenile co-defendant"]) { return false }
            if has(line, ["trooper who wrote the citation", "officer who made the stop"]) && !traffic { return false }
            if has(line, ["cooperating witness"]) && ![.drugs, .robbery].contains(c.category) { return false }
            return true
        }
    }


    /// What the State says to the defense's own reason for more time: a reason it can answer gets an answer; a hard personal
    /// reason (illness, a death, a trial elsewhere) draws no real objection. Otherwise the State gives a reason of its own.
    static func stateResponse(to defenseReason: String, for c: CourtCase, recent: [String], grantRate: Double? = nil, rng: inout SeededRNG) -> String {
        // The State knows how this judge has treated requests for more time lately.
        if let g = grantRate, rng.chance(0.4) {
            let line = g >= 0.75 ? "No objection. This court has granted most recent requests for more time."
                : (g <= 0.3 ? "Objects: this court has denied most recent requests for more time, and the State asks it to do the same here." : "")
            if !line.isEmpty && !recent.contains(line) { return line }
        }
        let r = defenseReason.lowercased()
        func has(_ words: [String]) -> Bool { words.contains { r.contains($0) } }
        var answers: [String] = []
        if has(["lab report", "retest", "needs an expert", "own expert", "bench notes"]) && c.evidence.contains(where: { $0.kind == .forensic }) { answers += ["Objects: the defense has had the lab report since discovery; an expert could have been retained months ago.", "The State doesn't object to a short continuance if the defense names its expert today."] }
        if has(["discovery", "pages of discovery", "late and"]) { answers += ["Objects: the State has produced everything the statute requires; the State asks the defense to say exactly what is missing.", "No objection to a short delay if the defense identifies the missing items today."] }
        if has(["video", "bodycam", "extraction", "900 pages", "enhanced"]) && c.evidence.contains(where: { $0.kind == .video || $0.kind == .digital }) { answers += ["Objects: the recordings were produced in discovery weeks ago.", "No objection to a short delay to review it, but the State asks for a firm date."] }
        if has(["murder trial", "medical leave", "death in the family", "surgery", "inpatient", "dying parent", "deployed", "lockdown"]) { answers += ["No objection given that; the State asks that it be the last one.", "The State doesn't oppose a short delay for that reason."] }
        if has(["plea talks"]) { answers += ["The State will keep talking, but not at the cost of a firm date.", "Objects: the State's offer has been on the table; it will not stall the case to keep it open."] }
        if has(["newly appointed", "hasn't met the client"]) { answers += ["Objects: new counsel can be ready for the date already set; the file is in good order.", "No objection to two weeks for new counsel, no more."] }
        if has(["interpreter"]) { answers += ["No objection; the State will help find an interpreter."] }
        if has(["new witness", "alibi", "investigator"]) { answers += ["Objects: the defense had months to find its witnesses; the State asks for the disclosure today.", "The State asks that any new witness be disclosed in writing this week."] }
        let freshAnswers = answers.filter { !recent.contains($0) }
        if !freshAnswers.isEmpty && rng.chance(0.65) { return rng.pick(freshAnswers) }
        let own = fittingStateObjections(for: c) + ["No objection.", "No position; make it the last."]
        let fresh = own.filter { !recent.contains($0) }
        return rng.pick(fresh.isEmpty ? own : fresh)
    }

    static let stateObjections: [String] = [
        "Objects: the victim has missed work three times for this case.",
        "Objects: the case is over a year old and the victim is tired of waiting.",
        "Objects: a key witness is leaving the county for a new job.",
        "Objects: the detective on the case is transferring to another agency next month.",
        "Objects: the State's lab analyst is on leave until the end of the month.",
        "Objects: a witness has a medical procedure scheduled and can't be subpoenaed in time.",
        "Objects: the State's expert is out of the country for three weeks.",
        "Objects: a civilian witness has moved and the State is still finding them.",
        "Objects: the defense has had the State's file for months.",
        "Objects: the officer who made the stop is on a training assignment.",
        "Objects: the State's photographs haven't come back from the lab.",
        "Objects: the victim is willing to testify this month and may not be next month.",
        "Objects: the State's only eyewitness changed phone numbers and hasn't answered.",
        "Objects: the medical examiner's report is in, but the State hasn't finished reviewing it.",
        "Objects: a deputy who saw the arrest has been reassigned to the coast.",
        "Objects: the victim has moved to another state and wants the case over with.",
        "Objects: the jail transport for the State's witness fell through last time.",
        "Objects: the defense is stalling, and the State's witnesses have already taken time off work.",
        "No objection, but the State wants a firm date on the calendar.",
        "No position; the State will be ready whichever way the court goes.",
        "Objects: the trooper who wrote the citation starts a two-week leave on the 15th.",
        "Objects: the State's medical records custodian is retiring and the file has to be re-certified.",
        "Objects: a fingerprint examiner is out with a broken wrist and the State's report is unsigned.",
        "Objects: the 911 recordings were sent to the wrong agency and must be requested again.",
        "Objects: the victim's mother is in the hospital and the State wants her on the stand.",
        "Objects: the State's ballistics comparison is waiting on a second test firing.",
        "Objects: the youth witness's school schedule conflicts with every date the court offered.",
        "Objects: the State's bank records subpoena came back with half the pages missing.",
        "Objects: the investigating deputy has been called to a federal grand jury in another district.",
        "Objects: the State's toxicology report is still pending at the state lab.",
        "Objects: the video from the gas station was overwritten and the State is reconstructing it from a phone.",
        "Objects: the detective's notes are in a box at the old sheriff's annex and haven't been pulled.",
        "Objects: the State's cooperating witness has been moved to another facility.",
        "Objects: the victim wants a lawyer of her own to advise her before she testifies.",
        "Objects: the physician who treated the victim is abroad until the spring.",
        "Objects: the State needs an interpreter for two witnesses and the court has none this month.",
        "Objects: the State's handwriting examiner needs the original document, which the bank still holds.",
        "Objects: the State's DNA results are due back next Tuesday.",
        "Objects: a juvenile co-defendant's case has to be resolved first.",
        "Objects: the victim's insurance adjuster has the only copy of the repair estimate.",
        "Objects: the arresting officer's dash camera was pulled for a repair, and the State must re-request it.",
        "Objects: the State's photo lineup administrator is in training until the end of the quarter.",
        "Objects: the autopsy photographs were redacted and the State is waiting on the redacted set.",
        "Objects: two of the State's witnesses are on a fishing trip that they'll be back from next week.",
        "Objects: a forensic accountant the State retained has resigned from the firm.",
        "Objects: the phone carrier's records took six weeks and the State only received the first half.",
        "Objects: the victim's employer has to confirm the lost wages and hasn't returned the State's calls.",
        "Objects: the State just found a second witness and needs time to interview them.",
        "Objects: the county's surveillance system was upgraded and the State can't pull the old footage yet.",
        "Objects: the victim's family moved out of state and the State is arranging remote testimony.",
        "Objects: the State's firearms expert is testifying in another county on the same date.",
        "Objects: the assistant DA who knows this file is starting a murder trial on the proposed dates.",
        "Objects: the State's chain-of-custody witness retired last month and a replacement has to be prepared.",
        "Objects: the evidence room flooded in the storm and the State is still inventorying what survived.",
        "Objects: a witness is in a residential treatment program and can't be released to testify until the 20th.",
        "Objects: the main civilian witness is serving on a jury in another county this month.",
        "Objects: the State is waiting on the co-defendant's plea before it decides how to try this one.",
        "Objects: the county hasn't approved the fee for the State's expert, and the expert won't commit without it.",
        "Objects: the State's lead witness is a military reservist on a two-week drill.",
        "Objects: a State witness is in custody in another county and the transport order hasn't been signed.",
        "Objects: the State's witness has a baby due the week the court offered.",
        "Objects: the transcript of the defendant's recorded statement is at the transcription service, due in ten days.",
        "Objects: the detective who interviewed the defendant has been out sick, and no one else can lay the foundation.",
        "Objects: the DA's office is down two prosecutors, and this case needs the one who is on leave.",
        "Objects: the State just got a supplemental report from the agency and needs to turn it over to the defense.",
        "Objects: a witness is recovering from surgery and the doctor has cleared the witness to testify only after next month.",
        "Objects: the State's witness doesn't have a ride to court and the victim advocate is arranging transportation.",
        "Objects: the officer who found the evidence is on parental leave.",
        "Objects: a subpoenaed record keeper says the company's files are being moved and can't be reached for three weeks.",
        "Objects: the weather closed the road to the witness's home and the State can't serve the subpoena.",
        "Objects: the defense never sent the State its witness list, and the State needs time to run them down.",
        "Objects: the State is waiting on the chief judge's ruling on a pending motion that controls how the case is tried.",
    ]
}


/// Every count in a case, grouped by offense: "seven counts of first-degree burglary and resisting a public officer".
func chargesPhrase(_ c: CourtCase) -> String {
    let words = ["", "", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
    var order: [String] = []
    var counts: [String: Int] = [:]
    for charge in c.charges {
        let title = charge.law.title.lowercasedPhrase
        if counts[title] == nil { order.append(title) }
        counts[title, default: 0] += 1
    }
    let parts = order.map { title -> String in
        let n = counts[title] ?? 1
        return n > 1 ? "\(n < words.count ? words[n] : String(n)) counts of \(title)" : title
    }
    switch parts.count {
    case 0: return "the charges"
    case 1: return parts[0]
    case 2: return "\(parts[0]) and \(parts[1])"
    default:
        // Two offenses by name, then a count of the rest, so a long list never repeats a phrase.
        let named = order.prefix(2).reduce(0) { $0 + (counts[$1] ?? 1) }
        let rest = c.charges.count - named
        return "\(parts[0]), \(parts[1]) and \(rest) more count\(rest == 1 ? "" : "s")"
    }
}
