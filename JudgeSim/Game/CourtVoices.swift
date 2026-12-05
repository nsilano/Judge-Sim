import Foundation

/// What a victim or the victim's family says at a hearing, by kind of case and kind of hearing. It's said, never counted:
/// the card shows what was said, and what the court does with it shows up afterward.
enum VictimStatement {
    /// The victim's pronouns, so a statement names the victim once and then says he, she or they.
    struct Pronouns { let he: String; let him: String; let his: String; let isVerb: String; let hasVerb: String }
    static func pronouns(for name: String) -> Pronouns {
        let first = name.components(separatedBy: " ").first ?? ""
        let isPerson = NameBank.firstNames.contains(first) || NameBank.femaleFirstNames.contains(first)
        if !isPerson { return Pronouns(he: "they", him: "them", his: "their", isVerb: "are", hasVerb: "have") }
        return NameBank.gender(of: name) == .female ? Pronouns(he: "she", him: "her", his: "her", isVerb: "is", hasVerb: "has")
                                                    : Pronouns(he: "he", him: "him", his: "his", isVerb: "is", hasVerb: "has")
    }

    /// The statement and what the victim wants ("custody", "nocontact", "lenient", "active", "agree", "restitution", "deny").
    static func statement(for c: CourtCase, kind: CalendarMatter.Kind, seed: UInt64) -> (text: String, wish: String)? {
        guard let victim = c.victimName, !victim.isEmpty else { return nil }
        var rng = SeededRNG(seed: seed ^ 0x71C7)
        guard rng.chance(0.55) else { return nil }
        let d = c.defendant.lastName
        let p = pronouns(for: victim)
        let violent = [LawCategory.violent, .robbery].contains(c.category)
        let family = c.category == .family
        // A victim who died cannot speak: it is the family that is heard.
        if Consequences.victimDied(c) {
            switch kind {
            case .firstAppearance:
                return rng.pick([
                    ("\(victim)'s family fills the second row. A relative asks that \(d) be kept in custody until trial.", "custody"),
                    ("\(victim)'s family sits in the second row. A relative asks for a no-contact condition covering the family if \(d) is released.", "nocontact"),
                    ("A relative of \(victim) tells the court the family has not slept since the death and asks that \(d) stay in custody until trial.", "custody"),
                    ("A relative of \(victim) says the family does not want to see \(d) in the neighborhood and asks for a stay-away condition if \(d) is released.", "nocontact"),
                    ("A relative of \(victim) asks only to be told right away if \(d) is released, and for an order that \(d) have no contact with the family.", "nocontact")])
            case .quickPlea:
                return rng.pick([
                    ("A relative of \(victim) was told about the plea and asks the court to make sure the sentence reflects the life that was lost.", "active"),
                    ("\(victim)'s family has been consulted and agrees with the State's recommendation.", "agree"),
                    ("A relative of \(victim) asks to be heard and says the plea does not feel like enough for what the family lost.", "active"),
                    ("A relative of \(victim) says the family can accept the plea if \(d) stays away from them.", "agree")])
            case .continuance:
                return rng.pick([
                    ("A relative of \(victim) asks the court not to delay again; every reset reopens the loss for the family.", "deny"),
                    ("\(victim)'s family took time off work for this date and asks that it go forward.", "deny"),
                    ("A relative of \(victim) drove a long way to be here and asks the court not to send everyone home again.", "deny")])
            default:
                return nil
            }
        }
        switch kind {
        case .firstAppearance:
            if violent || family {
                return rng.pick([
                    ("\(victim) is in the gallery and asks the court to keep \(d) in custody until trial.", "custody"),
                    ("\(victim)'s family sits in the second row. A relative asks for a no-contact condition if \(d) is released.", "nocontact"),
                    ("\(victim) says it is hard to sleep with \(d) out and asks the court to take that into account.", "custody"),
                    ("\(victim) does not want to be in the same room as \(d) and asks for a stay-away condition.", "nocontact"),
                    ("\(victim) tells the court that \(d) knows where \(p.he) \(p.isVerb == "are" ? "live and work" : "lives and works"), and asks that any release keep \(d) far from both.", "nocontact"),
                    ("A friend of \(victim) speaks for \(p.him), who could not face the courtroom, and asks that \(d) stay in custody until trial.", "custody"),
                    ("\(victim) says the days since the incident have been spent changing locks and routines, and asks the court to weigh that.", "custody"),
                    ("\(victim) asks only to be told right away if \(d) is released, and for an order that \(d) have no contact.", "nocontact")])
            }
            return rng.pick([
                ("\(victim) asks only that \(d) be ordered to stay away from the property and make it right.", "nocontact"),
                ("\(victim) says the loss was serious but does not want \(d) held on a bond \(d) can't pay.", "lenient"),
                ("\(victim) asks the court to make sure \(d) understands this was not a prank.", "custody"),
                ("\(victim) says the repair bills are the smaller problem and asks that \(d) be required to show up and answer for it.", "custody"),
                ("\(victim) does not want \(d) jailed but wants it on the record that the damage was real, and asks for a stay-away order.", "nocontact"),
                ("\(victim) says \(p.he) \(p.isVerb) still shaken and asks the court to keep \(d) from the property.", "nocontact"),
                ("\(victim) says \(d) already apologized in the hallway and that \(p.he) \(p.isVerb == "are" ? "hope" : "hopes") the court will not make this harder than it has to be.", "lenient")])
        case .quickPlea:
            return rng.pick([
                ("\(victim) was told about the plea and asks the court to make sure the sentence reflects what happened.", "active"),
                ("\(victim) has been consulted and agrees with the State's recommendation.", "agree"),
                ("\(victim) wants restitution above all and says jail time matters less.", "restitution"),
                ("\(victim) asks to be heard and says the plea does not feel like enough.", "active"),
                ("\(victim) tells the court that the plea leaves out part of what happened and asks that the sentence not treat it as a small case.", "active"),
                ("\(victim) says the family can live with the plea if the restitution is paid in full and on a schedule the court enforces.", "restitution"),
                ("\(victim) was shown the plea terms this morning and says \(p.he) \(p.isVerb) willing to accept them if \(d) stays away.", "agree"),
                ("\(victim) says \(p.he) \(p.isVerb == "are" ? "only want" : "only wants") the case to end and that a quick resolution matters more than the exact sentence.", "agree")])
        case .continuance:
            return rng.pick([
                ("\(victim) asks the court not to delay again; the case has hung over \(p.him) for months.", "deny"),
                ("\(victim) took off work for this date and asks that it go forward.", "deny"),
                ("\(victim) says \(p.he) \(p.hasVerb) rearranged childcare twice for this date and asks the court to hold it.", "deny"),
                ("\(victim) tells the court that each reset keeps the memory fresh and asks that the case be heard as scheduled.", "deny"),
                ("\(victim) drove two hours to be here and asks the court not to send everyone home again.", "deny")])
        default:
            return nil
        }
    }

    /// Whether the ruling went the way the victim asked. nil when there is nothing to compare.
    static func satisfied(wish: String, kind: CalendarMatter.Kind, choice: Int) -> Bool? {
        switch (kind, wish) {
        case (.firstAppearance, "custody"): return choice >= 3
        case (.firstAppearance, "nocontact"): return choice >= 3
        case (.firstAppearance, "lenient"): return choice <= 3
        case (.quickPlea, "active"): return choice == 2 || choice == 4
        case (.quickPlea, "agree"): return choice != 3
        case (.quickPlea, "restitution"): return choice == 0 || choice == 1
        case (.continuance, "deny"): return choice == 1
        default: return nil
        }
    }

    /// What the family says leaving the courtroom after a ruling that went against them.
    static func disappointment(victim: String, defendant: String, kind: CalendarMatter.Kind, died: Bool = false, rng: inout SeededRNG) -> String {
        let p = pronouns(for: victim)
        // A victim who died is not in the room: it is the family who leave disappointed.
        if died {
            switch kind {
            case .firstAppearance:
                return rng.pick(["\(victim)'s family left the courtroom without speaking after \(defendant) was released.",
                                 "A relative of \(victim) told the clerk afterward that the family is afraid of what happens when \(defendant) gets home.",
                                 "A relative of \(victim) stood in the hallway and said quietly that nothing about the release felt safe.",
                                 "A relative of \(victim) asked the deputy at the door how far from the family's house \(defendant) is allowed to go.",
                                 "A relative of \(victim) wrote down the conditions of release on the back of an envelope and read them twice before leaving.",
                                 "A relative of \(victim) told the clerk the family would be calling the sheriff's office every day to check on the order.",
                                 "\(victim)'s family sat in the gallery for several minutes after the room emptied before getting up to leave.",
                                 "A relative of \(victim) asked the bailiff whether the family would be told when \(defendant) was let out, and was told to ask the clerk."])
            case .quickPlea:
                return rng.pick(["A relative of \(victim) shook \(p.his == "her" ? "her" : "their") head at the sentence and left before the next case was called.",
                                 "\(victim)'s family met in the hallway and agreed they would write to the District Attorney about how the plea was handled.",
                                 "A relative of \(victim) told the victim advocate that the plea felt like it was decided without anyone asking what the loss meant.",
                                 "A relative of \(victim) said the family had expected a longer sentence and left without waiting for the paperwork.",
                                 "\(victim)'s family said afterward that the plea did not feel like justice.",
                                 "\(victim)'s family stayed in the gallery through the next two cases, looking at \(defendant)'s empty seat."])
            default:
                return rng.pick(["\(victim)'s family left the courtroom visibly frustrated by another delay.",
                                 "A relative of \(victim) asked the clerk how many more times the case would be reset and was told the court could not say.",
                                 "A relative of \(victim) said in the hallway that every new date means another day off work and another night without sleep.",
                                 "\(victim)'s family sat through the whole continuance without speaking, then left together.",
                                 "A relative of \(victim) told the prosecutor that waiting was the hardest part and asked to be called the moment a date is firm."])
            }
        }
        switch kind {
        case .firstAppearance:
            return rng.pick(["\(victim)'s family left the courtroom without speaking after \(defendant) was released.",
                             "\(victim) told the clerk afterward that \(p.he) \(p.isVerb) afraid of what happens when \(defendant) gets home.",
                             "\(victim) stood in the hallway with a relative and said quietly that nothing about the release felt safe.",
                             "\(victim) asked the deputy at the door how far from the house \(defendant) is allowed to go.",
                             "\(victim) wrote down the conditions of release on the back of an envelope and read them twice before leaving.",
                             "A relative of \(victim) told the clerk the family would be calling the sheriff's office every day to check on the order.",
                             "\(victim) sat in the gallery for several minutes after the room emptied before getting up to leave.",
                             "\(victim) told the victim advocate in the hall that going home tonight would mean checking every lock twice.", "\(victim) asked the bailiff whether anyone would be told when \(defendant) was let out, and was told to ask the clerk.", "\(victim)'s family sat in the hallway for several minutes after \(defendant)'s bond was set, saying nothing.", "\(victim) left the courtroom in tears after the release conditions were read.", "\(victim)'s family asked a victim advocate whether the order would really keep \(defendant) away.", "\(victim) walked out quickly and did not stop to talk to the prosecutor.", "A relative of \(victim) said the family had hoped \(defendant) would be held until trial."])
        case .quickPlea:
            return rng.pick(["\(victim) shook \(p.his) head at the sentence and left before the next case was called.",
                             "\(victim) gripped the back of the bench in front of \(p.him) while the sentence was read and said nothing afterward.",
                             "\(victim)'s family met in the hallway and agreed they would write to the District Attorney about how the plea was handled.",
                             "\(victim) told the victim advocate that the plea felt like it was decided without anyone asking what the loss meant.",
                             "A relative of \(victim) said the family had expected a longer sentence and left without waiting for the paperwork.",
                             "\(victim) thanked the prosecutor for trying but could not hide that the result was not what \(p.he) \(p.hasVerb) hoped for.",
                             "\(victim) stayed in the gallery through the next two cases, looking at \(defendant)'s empty seat.",
                             "\(victim)'s family said afterward that the plea did not feel like justice.", "\(victim) left the courtroom quietly while the next defendant was brought in, saying nothing to the prosecutor.", "\(victim)'s family said afterward they had expected a trial and felt shut out of the plea.", "\(victim) asked the prosecutor why the plea was offered, and the prosecutor explained the evidence problems in the hallway.", "A relative of \(victim) said it all happened too fast for anyone to understand what was being decided.", "\(victim) stood in the hallway for a long time after the plea was entered.", "\(victim)'s family told the advocate that the sentence did not match what they had been through."])
        default:
            return rng.pick(["\(victim) left the courtroom visibly frustrated by another delay.",
                             "\(victim) asked the clerk how many more times the case would be reset and was told the court could not say.",
                             "\(victim) said in the hallway that every new date means another day off work and another night without sleep.",
                             "\(victim)'s family sat through the whole continuance without speaking, then left together.",
                             "\(victim) told the prosecutor that waiting was the hardest part and asked to be called the moment a date is firm.",
                             "\(victim) folded the notice of the new date and put it away without a word."])
        }
    }
}

/// Questions about the judge's own conduct under the North Carolina Code of Judicial Conduct. Each has an option that is
/// plainly right, one that is a small lapse, and one that is a real problem; what comes of the choice shows up later.
enum EthicsQuestions {
    struct Scenario {
        var id: String
        var summary: String
        var note: String
        var options: [String]
        /// How each option rates: 0 right, 1 a small lapse, 2 a real problem.
        var severity: [Int]
        /// Which side hears about it if it goes wrong: true the State, false the defense.
        var stateAggrieved: Bool
    }

    static func matter(county: County, rng: inout SeededRNG) -> CalendarMatter {
        let defense = rng.pick(county.assistantPDs + county.privateCounsel).components(separatedBy: ",").first ?? "a defense lawyer"
        let prosecutor = rng.pick(county.assistantDAs)
        let scenario = scenarios(defense: defense, prosecutor: prosecutor, clerk: county.clerk, newspaper: county.newspaper).randomElement(using: &rng)!
        return CalendarMatter(kind: .ethics, personID: UUID(), personName: "Judicial conduct", personAge: 0, occupation: "", docket: "Chambers",
                              summary: scenario.summary, stateAsk: "", defenseAsk: "", options: scenario.options, lawID: scenario.id, lawNote: scenario.note)
    }

    static func scenario(id: String, county: County) -> Scenario? {
        scenarios(defense: "", prosecutor: "", clerk: county.clerk, newspaper: county.newspaper).first { $0.id == id }
    }

    private static func scenarios(defense: String, prosecutor: String, clerk: String, newspaper: String) -> [Scenario] {
        [
            Scenario(id: "ethics.exParte",
                     summary: "Before court, defense counsel \(defense) catches you in the hallway to talk about the merits of a pending case. The prosecutor is not there.",
                     note: "Canon 3A(4): a judge may not consider ex parte communications about a pending matter.",
                     options: ["Stop the conversation and disclose it on the record to the State", "Listen briefly and say nothing about it", "Hear the whole argument; it is only a continuance"],
                     severity: [0, 1, 2], stateAggrieved: true),
            Scenario(id: "ethics.neighbor",
                     summary: "A witness the State plans to call in next month's trial turns out to be a neighbor you have known for years.",
                     note: "Canon 3C: a judge must disqualify when impartiality might reasonably be questioned. The parties may waive after disclosure.",
                     options: ["Disclose it on the record and offer to step aside", "Disclose it and continue if both sides waive", "Say nothing; it is only a witness"],
                     severity: [0, 0, 2], stateAggrieved: false),
            Scenario(id: "ethics.gift",
                     summary: "A gift basket arrives at chambers from prosecutor \(prosecutor), with a note thanking you for your \"fair rulings.\"",
                     note: "Canon 4D: a judge may not accept a gift from a lawyer likely to appear before the court.",
                     options: ["Return it with a polite note", "Donate it to a charity and tell the defense bar", "Keep it"],
                     severity: [0, 0, 1], stateAggrieved: false),
            Scenario(id: "ethics.campaign",
                     summary: "A lawyer who appears before you every week offers a contribution to your next campaign.",
                     note: "Canon 7: a judge may not solicit funds personally, and contributions from lawyers who appear before the judge invite questions.",
                     options: ["Decline, and ask the committee to refuse it", "Let the committee accept it and disclose it on the record in the lawyer's cases", "Accept it and say nothing"],
                     severity: [0, 1, 2], stateAggrieved: false),
            Scenario(id: "ethics.press",
                     summary: "A reporter from \(newspaper) asks you to comment on a case still pending in your court.",
                     note: "Canon 3A(6): a judge may not make a public comment on a pending matter that might affect its outcome.",
                     options: ["Decline to comment on a pending case", "Say something general about how bail works", "Discuss the case; the public deserves to know"],
                     severity: [0, 1, 2], stateAggrieved: true),
            Scenario(id: "ethics.clerk",
                     summary: "Clerk \(clerk) mentions that the lawyer on a pending motion has called three times to ask when you will rule.",
                     note: "Canon 3A(4) and 3B: communications about a pending matter should go through the court, with the other side informed.",
                     options: ["Tell the clerk to answer only with the court's schedule, and tell both sides", "Tell the clerk to say you will rule soon", "Tell the clerk to let the lawyer know which way you are leaning"],
                     severity: [0, 1, 2], stateAggrieved: false)
        ]
    }
}
