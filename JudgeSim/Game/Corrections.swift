import Foundation

/// Where a person in custody is held.
enum CustodyPlace: String, Codable {
    case jail, prison, hospital
}

extension PersonRecord {
    /// Jail for a misdemeanor term counted in days, a CRV, or a probation sanction; prison for a felony term;
    /// a state hospital after an insanity verdict. Nil for someone not in custody.
    var custodyPlace: CustodyPlace? {
        guard status == .incarcerated else { return nil }
        let note = releaseNote ?? ""
        if note.contains("not guilty by reason of insanity") || note.contains("Central Regional Hospital") { return .hospital }
        if releaseDate == .distantFuture { return .prison }
        let lower = note.lowercased()
        // North Carolina sends active felony sentences to state prison however short; misdemeanants serve in county
        // jails (longer terms through the Statewide Misdemeanant Confinement Program, still a county jail). A quick
        // dip is always local; a CRV follows the probation it came from.
        if lower.contains("quick dip") { return .jail }
        // Special probation (a split sentence) is served in the county jail as a condition of probation, even on a felony
        // (G.S. 15A-1351(a)): it is not a prison commitment and does not wait for a state bed.
        if lower.contains("special probation") { return .jail }
        // A short criminal-contempt term for violating a stay-away order is served in the county jail, whatever the docket.
        if lower.contains("criminal contempt") { return .jail }
        if let term = probation, custodyDocket?.hasPrefix(term.docket) == true, !lower.contains("revok"),
           (term.conditions ?? []).contains(where: { $0.lowercased().hasPrefix("special probation") }) { return .jail }
        let crv = lower.hasPrefix("confinement in response to violation") || lower.contains("period of confinement in response to violation")
        if crv { return (probation?.isFelony ?? false) ? .prison : .jail }
        // Any felony count in the case means prison: the sentences run together, and the felony controls.
        if let docket = custodyDocket?.replacingOccurrences(of: " (PV)", with: "") {
            let counts = priors.filter { $0.docket == docket || $0.docket == custodyDocket }
            if !counts.isEmpty { return counts.contains { $0.ncClass.isFelony } ? .prison : .jail }
        }
        if let term = probation, custodyDocket?.hasPrefix(term.docket) == true { return term.isFelony ? .prison : .jail }
        // No conviction on file to go by: a term counted in days is a jail term.
        let jail = note.contains(" days active") || (note.contains(" days") && !note.contains("months"))
        return jail ? .jail : .prison
    }

    /// A prison term still being served in the county jail while the person waits for a state bed.
    func awaitingStateBed(on date: Date) -> Bool {
        guard custodyPlace == .prison else { return false }
        guard let bed = stateBedDate, stateBedDocket == custodyDocket else { return true }
        return bed > date
    }

    /// Sleeps in the county jail tonight.
    func inCountyJail(on date: Date) -> Bool {
        custodyPlace == .jail || awaitingStateBed(on: date)
    }
}

/// One night's count, kept for the trend lines.
struct CorrectionsDay: Codable, Hashable {
    var date: Date
    var jail: Int
    var pretrial: Int
    var sentenced: Int
    var awaitingBed: Int
    var prison: Int
    var probation: Int
    var postRelease: Int
    var beds: Int
}

/// What the sheriff sends the judge when the jail fills.
struct SheriffNotice: Codable, Hashable, Identifiable {
    enum Kind: String, Codable { case nearCapacity, releases }
    var id = UUID()
    var kind: Kind
    var issued: Date
    /// When the sheriff starts releasing people, for a release notice.
    var deadline: Date?
    var population: Int
    var beds: Int
    var message: String
    var closed: Date? = nil
    var outcome: String? = nil

    var isOpen: Bool { closed == nil }
}

/// Someone let out of the jail early to ease crowding.
struct EarlyRelease: Codable, Hashable, Identifiable {
    var id = UUID()
    var personID: UUID
    var name: String
    var docket: String
    var charge: String
    var date: Date
    /// The judge chose this person; otherwise the sheriff did.
    var byJudge: Bool
    var pretrial: Bool
    /// Days left on the sentence, or days already held awaiting trial.
    var days: Int
    var rearrested: Date? = nil
}

/// What happened to a defendant at judgment, and whether the person was arrested again once free.
struct DispositionRecord: Codable, Hashable {
    enum Group: String, Codable, CaseIterable, Identifiable {
        case acquitted, noCustody, probation, jail, prison, early
        var id: String { rawValue }
        var label: String {
            switch self {
            case .acquitted: return "Acquitted or dismissed"
            case .noCustody: return "Fine or time served"
            case .probation: return "Probation"
            case .jail: return "Jail term"
            case .prison: return "Prison term"
            case .early: return "Released early"
            }
        }
    }
    var personID: UUID
    var docket: String
    var group: Group
    var date: Date
    /// When the person walked free: judgment day, or the end of a term.
    var freeFrom: Date?
    var rearrested: Date? = nil
}

/// The jail, prison, and probation picture for the county this judge sits in. It stays with the county.
struct CorrectionsState: Codable {
    var countyName: String
    var beds: Int
    var officers: Int
    var log: [CorrectionsDay] = []
    var lastDay: Date? = nil
    var daysOver = 0
    var yearDaysOver = 0
    var peak = 0
    var peakDate: Date? = nil
    var notices: [SheriffNotice] = []
    var releases: [EarlyRelease] = []
    var bedDays = 0
    var yearBedDays = 0
    /// Prison commitments from this court, for the wait for state beds.
    var prisonAdmissions: [Date] = []
    var budgetYear: Int? = nil

    var openNotice: SheriffNotice? { notices.last { $0.isOpen } }
}

/// Someone in the county jail tonight, as the sheriff's roster lists them.
struct JailInmate: Identifiable, Hashable {
    enum Kind: String { case pretrial, sentenced, awaitingBed }
    var id: UUID { personID }
    var personID: UUID
    var caseID: UUID?
    var name: String
    var age: Int
    var docket: String
    var charge: String
    var kind: Kind
    var since: Date?
    var releaseDate: Date?
    var bedDate: Date?
    var bond: String?
    var violent: Bool
    var felony: Bool
    var priors: Int
    var risk: Double
    var flags: [String]

    /// False for someone a judge ordered held without bond: the sheriff can't release them.
    var releasable = true
    /// Where the person's case stands: the trial date, or waiting to plead, and for a sentence what kind it is.
    var trialDate: Date? = nil
    var waitingToPlead = false
    var sanction = false
    var canPost: Int? = nil
    var reviewSet = false
    var bondsmanRate: Double? = nil
    var bondsmanWilling: Bool? = nil
    var bondsmanCeiling: Int? = nil
    var bondsmanReason: String? = nil

    /// Cash on hand and what a bondsman would write, when the bond hearing learned it.
    var money: BailMoney? { canPost.map { BailMoney(cash: $0, feeRate: bondsmanRate ?? 0.15, bondsman: bondsmanWilling ?? false, ceiling: bondsmanCeiling ?? 250_000, reason: bondsmanReason) } }

    var noBond: Bool { (bond ?? "").hasPrefix("Held without bond") }

    /// How far the bond is beyond what the defendant can make: the biggest gaps first on the review list.
    var shortfall: Int {
        if noBond { return Int.max / 2 }
        return (bondAmount ?? 0) - (money?.reach ?? 0)
    }
    var bondAmount: Int? { Corrections.dollars(in: bond) }

    /// A plain status at a glance, and the line under it.
    var status: (title: String, detail: String) {
        switch kind {
        case .pretrial:
            let title = noBond ? "Held without bond" : (bondAmount.map { "Can't post $\($0.formatted()) bond" } ?? "Held awaiting trial")
            let next = trialDate.map { "Trial set for \(SentenceFormat.shortDate($0))" }
                ?? (waitingToPlead ? "Waiting to plead at a calendar call" : "Awaiting a trial date")
            let held = since.map { "in jail since \(SentenceFormat.shortDate($0))" } ?? "in jail"
            let post = money.map { m in
                m.cash == 0 ? " · can't pay anything" : (m.bondsman ? " · can make a bond up to about $\(m.reach.formatted()) through a bondsman" : " · has about $\(m.cash.formatted()); no bail bondsman will take the case, so the whole bond must be paid up front")
            } ?? ""
            return (title, "\(next) · \(held)\(post)" + (reviewSet ? " · bond review set" : ""))
        case .sentenced:
            let out = releaseDate.map { "Out \(SentenceFormat.shortDate($0))" } ?? "Release date pending"
            return (sanction ? "Probation violation: short jail stay" : "Serving a jail sentence", out)
        case .awaitingBed:
            let bed = bedDate.map { "Transfer to state prison expected \(SentenceFormat.shortDate($0))" } ?? "Transfer date pending"
            let release = releaseDate == .distantFuture ? "life sentence" : (releaseDate.map { "prison release \(SentenceFormat.shortDate($0))" } ?? "")
            return ("Awaiting a state prison bed", release.isEmpty ? bed : "\(bed) · \(release)")
        }
    }

    var canRelease: Bool { kind != .awaitingBed && releasable }

    var kindLabel: String {
        switch kind {
        case .pretrial: return "Awaiting trial"
        case .sentenced: return "Serving a jail term"
        case .awaitingBed: return "Waiting for a state prison bed"
        }
    }

    var riskLabel: String { risk < 0.3 ? "Low risk" : (risk < 0.55 ? "Moderate risk" : "High risk") }
}

enum Corrections {
    /// Daily cost of a bed or a supervision day, in dollars.
    static let jailDayCost = 92
    static let prisonDayCost = 115
    static let probationDayCost = 9
    /// The caseload probation officers are meant to carry.
    static let caseloadPerOfficer = 60
    /// The sheriff warns at this share of capacity; releases start above capacity and stop at the floor.
    static let warnAt = 0.9
    static let releaseFloor = 0.95
    static let noticeDays = 10

    /// A jail sized for the court's docket: beds for an ordinary judge's share of cases, with room to spare.
    /// Grows at budget time with the number of cases the court hears, never with how many it locks up.
    static func beds(casesPerYear: Int) -> Int {
        max(14, Int((Double(casesPerYear) * 0.16).rounded()))
    }

    static func officers(casesPerYear: Int) -> Int {
        max(1, Int((Double(casesPerYear) * 0.7 / Double(caseloadPerOfficer)).rounded(.up)))
    }

    /// Days a prison commitment waits in the county jail for a state bed: it varies person to person, and runs longer
    /// when this court has sent many people to prison lately.
    static func stateBedWait(personID: UUID, docket: String, recentAdmissions: Int) -> Int {
        var hash: UInt64 = 1469598103934665603
        for byte in (personID.uuidString + docket).utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
        let base = 9 + Int(hash % 52)
        return base + min(40, 3 * max(0, recentAdmissions - 4))
    }

    /// How likely the person looks to be arrested again or to run, 0–1, from what the file shows: the charge and the record.
    static func risk(violent: Bool, felony: Bool, priors: Int, orders: Int, failures: Int, charge: String = "") -> Double {
        var r = 0.12 + 0.05 * Double(min(priors, 6)) + 0.09 * Double(min(failures, 3))
        if violent { r += 0.22 }
        if felony { r += 0.06 }
        if orders > 0 { r += 0.12 }
        // The gravest charges are never a moderate risk, whatever the record: murder and the top-class sex and kidnapping offenses read as high.
        let c = charge.lowercased()
        if c.contains("murder") && !c.contains("attempt") { r = max(r, c.contains("first") || c.contains("1st") ? 0.8 : 0.65) }
        else if c.contains("first-degree") || c.contains("first degree") { if c.contains("rape") || c.contains("sex") || c.contains("kidnap") || c.contains("arson") { r = max(r, 0.6) } }
        return min(0.95, max(0.03, r))
    }

    /// The bond in a bond line: the last dollar amount, e.g. 2500 from "Held on a $2,500 secured bond", or the doubled
    /// figure from "Released on a $5,000 bond; ... Bond doubled to $10,000".
    static func dollars(in text: String?) -> Int? {
        guard let text, let range = text.regexRange(of: #"\$[0-9,]+"#, options: [.regularExpression, .backwards]) else { return nil }
        return Int(text[range].dropFirst().replacingOccurrences(of: ",", with: ""))
    }

    static func money(_ dollars: Int) -> String {
        if dollars >= 1_000_000 { return String(format: "$%.1fM", Double(dollars) / 1_000_000) }
        if dollars >= 10_000 { return "$\(dollars / 1_000)K" }
        return "$\(dollars.formatted())"
    }
}

extension Corrections {
    /// Charges the sheriff treats as violent when deciding who can go.
    static func soundsViolent(_ charge: String) -> Bool {
        let c = charge.lowercased()
        return ["assault", "murder", "manslaughter", "robbery", "kidnapping", "rape", "sexual", "strangulation", "homicide",
                "firearm", "weapon", "arson", "stalking", "communicating threats", "child abuse", "domestic"].contains { c.contains($0) }
    }
}

/// One entry in a case's and a person's timeline: the crime, the investigation, the arrest, every night in and out
/// of the jail, the bond hearing, trial settings, the verdict, transfer to prison, and release.
struct LogEvent: Codable, Hashable, Identifiable {
    enum Kind: String, Codable {
        case crime, investigation, warrant, arrest, jailIn, jailOut, bond, trialSet, continued, court, verdict, prison, release, probation, early

        var icon: String {
            switch self {
            case .crime: return "exclamationmark.octagon.fill"
            case .investigation: return "magnifyingglass"
            case .warrant: return "doc.text.fill"
            case .arrest: return "light.beacon.max.fill"
            case .jailIn: return "lock.fill"
            case .jailOut: return "lock.open.fill"
            case .bond: return "dollarsign.circle.fill"
            case .trialSet: return "calendar.badge.clock"
            case .continued: return "arrow.uturn.right.circle"
            case .court: return "building.columns"
            case .verdict: return "hammer.fill"
            case .prison: return "bus.fill"
            case .release: return "door.left.hand.open"
            case .probation: return "person.badge.clock.fill"
            case .early: return "door.left.hand.open"
            }
        }
    }
    var id = UUID()
    var date: Date
    var personID: UUID?
    var name: String
    var docket: String
    var kind: Kind
    var text: String

    /// When in the day each kind of event usually happens, in minutes after midnight: arrests and bookings overnight,
    /// court business in the morning, verdicts in the afternoon.
    static func clockWindow(_ kind: Kind) -> ClosedRange<Int> {
        switch kind {
        case .crime: return 360...780
        case .investigation: return 780...900
        case .warrant: return 600...720
        // Arrests are logged before the morning's bond session: overnight and early-morning pickups.
        case .arrest: return 30...420
        case .jailIn: return 60...480
        case .bond: return 540...660
        case .trialSet: return 600...720
        case .continued: return 540...720
        case .court: return 600...900
        case .verdict: return 840...960
        case .prison: return 360...480
        case .release: return 480...600
        case .probation: return 600...720
        case .early: return 540...660
        case .jailOut: return 780...1020
        }
    }

    /// A clock time for an event logged with only a date. Events of one case on one day keep the order they
    /// happened in: each comes at least a few minutes after the one before it.
    static func timed(_ kind: Kind, on date: Date, after previous: Date?, seed: Int) -> Date {
        let cal = CourtCalendar.calendar
        let day = cal.startOfDay(for: date)
        guard date == day else { return date }
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: seed) &* 2_654_435_761 &+ 97)
        var minutes = rng.int(clockWindow(kind))
        if let previous, cal.isDate(previous, inSameDayAs: day) {
            let before = cal.dateComponents([.minute], from: day, to: previous).minute ?? 0
            if minutes <= before { minutes = min(23 * 60 + 58, before + rng.int(10...45)) }
        }
        return cal.date(byAdding: .minute, value: minutes, to: day) ?? date
    }
}

/// A stretch of time in custody, from the log.
struct CustodyStay: Identifiable, Hashable {
    var id: Date { start }
    var start: Date
    var end: Date?
    var reason: String
    var endReason: String?

    func days(through today: Date) -> Int {
        max(0, CourtCalendar.calendar.dateComponents([.day], from: CourtCalendar.calendar.startOfDay(for: start),
                                                      to: CourtCalendar.calendar.startOfDay(for: end ?? today)).day ?? 0)
    }

    /// Pairs each night in with the next night out, oldest first.
    static func stays(from events: [LogEvent]) -> [CustodyStay] {
        var stays: [CustodyStay] = []
        var open: CustodyStay?
        for e in events.sorted(by: { $0.date < $1.date }) {
            switch e.kind {
            case .jailIn where open == nil:
                open = CustodyStay(start: e.date, end: nil, reason: e.text)
            case .jailOut, .early:
                if var stay = open {
                    stay.end = e.date
                    stay.endReason = e.text
                    stays.append(stay)
                    open = nil
                }
            default:
                break
            }
        }
        if let open { stays.append(open) }
        return stays
    }
}


/// A defendant awaiting trial who is out on conditions of release.
struct OnReleaseDefendant: Identifiable, Hashable {
    var id: UUID { caseID }
    var caseID: UUID
    var personID: UUID
    var name: String
    var age: Int
    var docket: String
    var charge: String
    var conditions: String
    var since: Date?
    var trialDate: Date?
    var monitored: Bool { conditions.lowercased().contains("house arrest") || conditions.lowercased().contains("monitor") }

    func matches(_ query: String) -> Bool {
        name.lowercased().contains(query) || docket.lowercased().contains(query) || charge.lowercased().contains(query)
    }
}


/// Someone at Central Regional Hospital for a capacity evaluation or treatment to restore capacity. The days count as custody,
/// but the person is not in a county jail bed.
struct HospitalPatient: Identifiable {
    var id: UUID { personID }
    var personID: UUID
    var caseID: UUID
    var name: String
    var age: Int
    var docket: String
    var charge: String
    var since: Date
    var expectedBack: Date
    /// Found incapable and being treated, as opposed to the first evaluation.
    var treatment: Bool
    /// Still held on a bond that has not been posted (or held without bond); false once the bond was posted.
    var heldOnBond: Bool
    var bond: String
    var reviewSet: Bool
    /// The jail-roster line for someone held on a bond, for the bond review figures.
    var inmate: JailInmate?
}
