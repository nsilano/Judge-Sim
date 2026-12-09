import Foundation
import SwiftUI

struct CaseRecord: Identifiable, Codable, Hashable {
    var id = UUID()
    var docket: String
    var caption: String
    var headline: String
    var category: LawCategory
    var date: Date
    var defendantID: UUID
    var outcome: String
    var judgments: [String]
    var returningDefendant: Bool
    var appealStatus: String?
    /// "trial", "hearing", or "calendar" (optional for older saves).
    var kind: String?
    /// The appeal taken from this judgment, if any (optional for older saves).
    var appealID: UUID? = nil

    var resolvedKind: String {
        if let kind { return kind }
        return docket.contains("(PV)") ? "hearing" : "trial"
    }
}

/// A neutral tally of how a career has gone. No scoring; just the record.
struct CareerStats: Codable, Hashable {
    var belowPresumptive = 0
    var withinPresumptive = 0
    var abovePresumptive = 0
    var activeSentences = 0
    var suspendedSentences = 0
    var probationCompleted = 0
    var probationRevoked = 0
    var releasedFromPrison = 0
    var exonerations = 0
    /// People this court let go, by acquittal, dismissal, or probation, who were charged with a new crime (optional for older saves).
    var chargedAgainAfterRelease: Int? = nil
    /// Violations of stay-away orders this court entered.
    var orderViolations: Int? = nil
    /// Cases whose wait for a trial date made the news or did harm (optional for older saves).
    var delayedCases: Int? = nil
    /// How the public has taken the court's rulings in cases it followed: up when the outcome matched what it wanted,
    /// down when it didn't. Fades by half each New Year.
    var communityStanding: Int? = nil
    /// The running effect of recent rulings on each rating (optional for older saves).
    var ledger: StandingLedger? = nil
    /// Cases this judge handed to another judge.
    var delegated: Int? = nil
    // The judge's corrections record, which follows the judge from county to county (optional for older saves).
    /// Bond conditions set at bond hearings, by kind, and how many defendants couldn't post the bond.
    var bondKinds: [String: Int]? = nil
    var bondsNotPosted: Int? = nil
    /// Bed-days in jail and prison, and days on probation, that this judge's rulings account for.
    var jailBedDays: Int? = nil
    var prisonBedDays: Int? = nil
    var probationDays: Int? = nil
    /// Days the jail ran over capacity: the strain fades by half each New Year, the total stays.
    var crowdingStrain: Int? = nil
    var crowdedDays: Int? = nil
    /// People let out of the jail early to ease crowding, by whose choice.
    var earlyReleasesOrdered: Int? = nil
    var earlyReleasesBySheriff: Int? = nil
    var earlyReleaseRearrests: Int? = nil
}

/// What's on today's calendar.
enum DocketItem: Identifiable {
    case trial(CourtCase, CaseSnapshot?)
    case hearing(ViolationHearing)
    case calendar(CalendarCall)

    var id: UUID {
        switch self {
        case .trial(let c, _): return c.id
        case .hearing(let h): return h.id
        case .calendar(let call): return call.id
        }
    }
}

private struct SaveData: Codable {
    var judgeName: String?
    var county: County?
    var currentDate: Date
    var docketSequence: Int
    var history: [CaseRecord]
    var people: [PersonRecord]
    var news: [NewsItem]
    var pending: [PendingEvent]
    var currentCase: CourtCase?
    var currentHearing: ViolationHearing?
    var recentTemplates: [String]
    var usedSignatures: [String]?
    var seedBase: UInt64
    var currentCalendar: CalendarCall?
    var retrials: [CourtCase]?
    var stats: CareerStats?
    var today: CourtDay?
    var scheduled: [ScheduledMatter]?
    var openingMinutes: Int?
    var sessionEnds: Date?
    var digest: [NewsItem]?
    var appeals: [AppealTracker]?
    var recentLineKeys: [UInt64]?
    var careerStart: Date?
    var weekNumber: Int?
    var lightWeeks: Bool?
    var yearStartStats: CareerStats?
    var reputation: [BarSurvey]?
    var lastYearReviewed: Int?
    var unseated: Bool?
    var reliefQueue: [ReliefMotion]?
    var murderLastWeek: Bool?
    var reoffenseQueue: [Reoffense]?
    var freshAppeals: [UUID]?
    var arrestOrders: [ArrestOrder]?
    var calendarLog: [CalendarRuling]?
    var schedule: CourtSchedule?
    var awaiting: [AwaitingCase]?
    var weekTally: CourtDay.Tally?
    var mood: CourthouseMood?
    var investigations: [OpenInvestigation]?
    var placeHistory: [String: [String]]?
    var residents: [Resident]?
    var officerRecords: [String: OfficerRecord]?
    var lawyerRecords: [String: LawyerRecord]?
    var living: LivingCounty?
    /// People arrested in followed cases, held for a bond hearing at the next calendar call (optional for older saves).
    var bondQueue: [OpenInvestigation]? = nil
    /// Show-cause hearings waiting for the next short session (optional for older saves).
    var showCauseQueue: [CalendarMatter]? = nil
    /// The county jail, prison, and probation picture, and what became of each defendant (optional for older saves).
    var corrections: CorrectionsState? = nil
    var dispositions: [DispositionRecord]? = nil
    var arraignQueue: [PendingArraignment]? = nil
    var caseLog: [LogEvent]? = nil
    var bondReviews: [UUID]? = nil
    var heldCases: [HeldCase]? = nil
    var pendingRearrests: [PendingRearrest]? = nil
    /// Written cases that ended in a plea the judge accepted, by template key: each can be told again (optional for older saves).
    var pleaCredits: [String: Int]? = nil
    /// The judge's rulings as the lawyers have seen them (optional for older saves).
    var judgeMemory: JudgeMemory? = nil
    /// Which stock reasons and wordings have been used (optional for older saves).
    var varietyCounts: [String: Int]? = nil
    /// Probationers held in the jail on a probation hold until their violation is heard, by person id: the docket of the new case.
    var probationHolds: [String: String]? = nil
    /// Victims as first shown (age, work, record), so they stay the same person for the whole career (optional for older saves).
    var victimFacts: [String: StoredVictim]? = nil
}

/// The judge's world: one county, a calendar, everyone who has come through the courtroom, and the local news.
@MainActor
final class GameState: ObservableObject {
    @Published var judgeName: String?
    @Published var county: County? {
        didSet {
            guard let county else { return }
            LawyerStyle.assign(prosecutors: county.assistantDAs, defenders: county.assistantPDs + county.privateCounsel)
        }
    }
    @Published var currentDate = Date()
    @Published var history: [CaseRecord] = []
    @Published var people: [PersonRecord] = []
    @Published var news: [NewsItem] = []
    @Published private(set) var stats = CareerStats()
    /// Today's calendar in court.
    @Published private(set) var today: CourtDay?
    /// Matters continued to later dates.
    @Published private(set) var scheduled: [ScheduledMatter] = []
    /// The hour court opens each day, in minutes after midnight.
    @Published private(set) var openingMinutes = 9 * 60 + 30
    /// Every appeal taken from this court, pending or decided.
    @Published private(set) var appeals: [AppealTracker] = []
    /// What happened since the judge last sat: appeals decided, releases, new arrests.
    @Published private(set) var digest: [NewsItem] = []
    /// The last day of the current court week.
    private var sessionEnds = Date()
    /// A lighter docket each week: two trials and a hearing, for shorter sessions on the phone.
    @Published private(set) var lightWeeks = false
    /// Career standing: the bar's yearly survey of the judge, most recent first.
    @Published private(set) var reputation: [BarSurvey] = []
    /// Standing as of today, from the whole record so far. Moves with every ruling; the year-end survey is a snapshot of it.
    var liveSurvey: BarSurvey {
        Reputation.survey(year: CourtCalendar.calendar.component(.year, from: currentDate), stats: stats, appeals: appeals, history: history)
    }
    /// Set when the judge lost an election; the career can continue on emergency assignment.
    @Published private(set) var unseated = false
    /// Career statistics as of January 1, for the year in review.
    private var yearStartStats: CareerStats?
    private var lastYearReviewed: Int?
    /// Post-conviction motions waiting for the next calendar call.
    private var reliefQueue: [ReliefMotion] = []
    /// New cases against people this court already judged, waiting for a place on the calendar.
    private var reoffenseQueue: [Reoffense] = []
    /// Appeals the Court of Appeals decided since the judge last sat, newest last.
    @Published private(set) var freshAppeals: [UUID] = []
    /// Orders for arrest this court issued for failures to appear, newest first.
    @Published private(set) var arrestOrders: [ArrestOrder] = []
    /// Every calendar-call and bond-hearing ruling, newest first.
    @Published private(set) var calendarLog: [CalendarRuling] = []
    /// The county's jail, prison, and probation numbers as this court's rulings drive them.
    @Published private(set) var corrections: CorrectionsState?
    /// Defendants who have had a first appearance and wait to be arraigned, or to plead, at a calendar call.
    @Published private(set) var arraignQueue: [PendingArraignment] = []
    /// Every step of every case, for the timelines: crime, investigation, arrest, jail, bond, trial, prison, release.
    @Published private(set) var caseLog: [LogEvent] = []
    /// Cases the judge has set for a review of conditions of release at the next bond session.
    @Published private(set) var bondReviews: [UUID] = []
    /// Cases away for a capacity evaluation or treatment, back on the list when it's done.
    @Published private(set) var heldCases: [HeldCase] = []
    /// Defendants out on release who will be back in the jail on a set date.
    @Published private(set) var pendingRearrests: [PendingRearrest] = []
    private var pleaCredits: [String: Int] = [:]
    /// Probationers arrested on a new charge, held in the jail on a probation hold until the violation is heard (person id → new docket).
    private var probationHolds: [String: String] = [:]
    /// For the playtest harness: the dockets held on a probation hold, and whether a person is held.
    var probationHoldDockets: [String] { Array(probationHolds.values) }
    func holdsProbation(_ id: UUID) -> Bool { probationHolds[id.uuidString] != nil }
    /// What became of each defendant at judgment, and whether the person was arrested again once free.
    @Published private(set) var dispositions: [DispositionRecord] = []
    /// The judge's standing schedule: court days, daily limits, one-day changes and time off.
    @Published private(set) var schedule = CourtSchedule()
    /// Cases set for trial with no date yet; the judge picks each one's date.
    @Published private(set) var awaiting: [AwaitingCase] = []
    /// How this week's trials came out, for the week in review.
    private var weekTally = CourtDay.Tally()
    /// How the prosecutors and defenders feel about the judge.
    @Published private(set) var mood = CourthouseMood()
    /// How the judge has ruled on bonds, pleas and requests for more time, which the lawyers learn from.
    @Published private(set) var memory = JudgeMemory() { didSet { CalendarCalls.memory = memory } }
    /// Crimes the paper is following before anyone is charged; each becomes a case at the arrest.
    @Published private(set) var investigations: [OpenInvestigation] = []
    /// Arrested and held for a first bond hearing before the judge.
    @Published private(set) var bondQueue: [OpenInvestigation] = []
    /// Stay-away violations by people not on probation, waiting for a show-cause hearing.
    @Published private(set) var showCauseQueue: [CalendarMatter] = []
    /// The dockets that came out of each place on the county map, oldest first.
    @Published private(set) var placeHistory: [String: [String]] = [:]
    /// Victims and witnesses: everyone who has come through the court other than as a defendant.
    @Published private(set) var residents: [Resident] = []
    /// Officers' and lawyers' records before this judge, by name.
    @Published private(set) var officerRecords: [String: OfficerRecord] = [:]
    @Published private(set) var lawyerRecords: [String: LawyerRecord] = [:]
    /// What has happened to the county in this career: closings, openings, sales, hard times.
    @Published private(set) var living = LivingCounty()
    /// What happened in court since the paper last went out.
    private var happenings: [Happening] = []

    private func happened(_ h: Happening) {
        if case .scheduleChanged = h { happenings.removeAll { if case .scheduleChanged = $0 { return true } else { return false } } }
        happenings.append(h)
    }
    /// What the last calendar call decided, and where each case went, for the results screen.
    @Published private(set) var lastCalendarResults: [String] = []
    /// Whether last week's trial calendar had a murder case, so two murder weeks don't come back to back.
    private var murderLastWeek = false
    /// The Monday of the judge's first week on the bench.
    @Published private(set) var careerStart = Date()
    /// Which week on the bench the current calendar is, starting at 1. Weeks on leave don't count.
    @Published private(set) var weekNumber = 1
    // Kept only to bring forward a matter left open in an older save.
    private var currentCase: CourtCase?
    private var currentHearing: ViolationHearing?
    private var currentCalendar: CalendarCall?

    private var retrials: [CourtCase] = []
    private var pending: [PendingEvent] = []
    private var docketSequence = 1_000
    private var recentTemplates: [String] = []
    /// Fingerprints of testimony and argument the judge has read recently, so new cases steer away from them.
    private var recentLineKeys: [UInt64] = []
    private var usedSignatures: [String] = []
    /// Names given out this session before their case reaches a calendar (several cases are built in one pass).
    private var namesIssued: Set<String> = []
    /// Lawyers who took a job with the DA after withdrawing; they stop appearing for the defense.
    private var departedCounsel: Set<String> = []
    private var seedBase: UInt64 = UInt64.random(in: 1...UInt64.max / 2)

    init() {
        load()
    }

    var casesHeard: Int { history.filter { !["continuance", "reassigned"].contains($0.resolvedKind) }.count }
    var trialsHeard: Int { history.filter { $0.resolvedKind == "trial" }.count }
    var hearingsHeard: Int { history.filter { $0.resolvedKind == "hearing" }.count }

    /// The senior resident judge is the one with the longest continuous service in the district (G.S. 7A-41.1(a));
    /// the judges ahead of this one are assumed to have left the bench after about six years.
    var title: String {
        if emergencyJudge { return "Emergency Superior Court Judge" }
        let years = CourtCalendar.calendar.dateComponents([.year], from: careerStart, to: currentDate).year ?? 0
        return years >= 6 ? "Senior Resident Superior Court Judge" : "Resident Superior Court Judge"
    }

    /// After losing an election, a former judge can keep hearing cases on emergency assignment (G.S. 7A-52).
    var emergencyJudge: Bool { reputation.contains { $0.comments.contains(Self.unseatedMarker) } && !unseated }
    /// A judge who lost a race may run again four years later, from emergency assignment.
    func onBallot(in year: Int) -> Bool {
        if !emergencyJudge { return true }
        guard let lost = reputation.first(where: { $0.comments.contains(Self.unseatedMarker) })?.year else { return false }
        return year >= lost + 4
    }
    private static let unseatedMarker = "Lost reelection."

    /// The judge keeps sitting, on emergency assignment, after losing an election.
    func continueAsEmergencyJudge() {
        unseated = false
        save()
    }

    /// The rest of the paper: letters, columns, courthouse life, follow-ups, and the police log.
    private func localPages(weekOf monday: Date, publishing date: Date) {
        guard let county, let judgeName else { return }
        var rng = SeededRNG(seed: seedBase ^ UInt64(abs(Int(date.timeIntervalSince1970)) / 3_600) ^ 0x9E37)
        let start = CourtCalendar.monday(onOrBefore: monday)
        let waiting = scheduled.map(\.entry) + (today?.entries ?? [])
        let jailed = waiting.filter { entry in
            if case .trial(let c) = entry.matter { return c.background?.isJailed ?? false }
            return false
        }.count
        let sentenced = stats.belowPresumptive + stats.withinPresumptive + stats.abovePresumptive
        let ninetyDays = CourtCalendar.calendar.date(byAdding: .day, value: -90, to: date) ?? date
        let released = people.filter { person in
            person.status != .incarcerated && person.profile != nil
                && person.priors.contains { $0.fromThisCourt && $0.sentence.contains("active") }
                && (person.appearances.last?.date ?? date) < ninetyDays
                // Out of custody for a stretch of months, not weeks or years, and not back inside.
                && (person.lastReleased.map { $0 < ninetyDays && $0 > (CourtCalendar.calendar.date(byAdding: .day, value: -540, to: date) ?? date) } ?? false)
        }
        let snapshot = NewsDesk.WeekSnapshot(
            paper: county.newspaper, county: county, judge: lastName(judgeName), date: date,
            verdicts: news.filter { $0.kind == .verdict && $0.date >= start },
            jailedAwaitingTrial: jailed,
            inPrison: people.filter { $0.status == .incarcerated }.count,
            onProbation: people.filter { $0.status == .probation }.count,
            recentReleases: Array(released.shuffled(using: &rng).prefix(3)),
            reversals: appeals.filter(\.wasReversed).count,
            harshShare: sentenced < 4 ? 0 : Double(stats.abovePresumptive) / Double(sentenced),
            lenientShare: sentenced < 4 ? 0 : Double(stats.belowPresumptive) / Double(sentenced),
            recentHeadlines: Set(news.prefix(600).map(\.headline)),
            waiting: trialsInPipeline, oldestWaitDays: scheduled.map { CourtCalendar.calendar.dateComponents([.day], from: date, to: $0.date).day ?? 0 }.max() ?? 0)
        for item in NewsDesk.weekly(snapshot, rng: &rng) {
            // A new prosecutor joins the District Attorney's office: the courthouse roster gets the name, so the
            // new ADA appears under Courthouse names and starts trying cases.
            if item.headline == "New assistant district attorney sworn in",
               let name = item.body.components(separatedBy: ", a graduate").first, !name.isEmpty,
               var roster = self.county, !roster.assistantDAs.contains(name) {
                roster.assistantDAs.append(name)
                // The office stays about the same size: the longest-serving ADA moves on.
                if roster.assistantDAs.count > 6 { roster.assistantDAs.removeFirst() }
                self.county = roster
            }
            post(item)
        }
    }

    /// The bar survey at New Year's, the year in review, and every eighth November an election.
    private func yearlyEvents(from previous: Date, to next: Date) {
        guard let judgeName else { return }
        let cal = CourtCalendar.calendar
        let oldYear = cal.component(.year, from: previous)
        let newYear = cal.component(.year, from: next)
        let startYear = cal.component(.year, from: careerStart)
        let last = lastName(judgeName)

        // Election day: the first Tuesday after the first Monday in November.
        let electionDay = CourtCalendar.electionDay(in: newYear)
        let crossedElection = previous < electionDay && electionDay <= next
        // An emergency judge isn't on the ballot.
        if crossedElection, !unseated, onBallot(in: newYear), Reputation.isElectionYear(newYear, careerStartYear: startYear) {
            var survey = Reputation.survey(year: newYear, stats: stats, appeals: appeals, history: history)
            var rng = SeededRNG(seed: seedBase ^ UInt64(newYear))
            let share = Reputation.voteShare(survey, rng: &rng)
            let percent = Int((share * 100).rounded())
            let won = share >= 0.5
            post(NewsItem(date: electionDay, kind: .community,
                          headline: won ? "\(judgeName) wins reelection to the Superior Court bench" : "\(judgeName) unseated in Superior Court race",
                          body: won
                            ? "Voters returned Judge \(last) to the Hollis County Superior Court bench with \(percent) percent of the vote. " + (survey.affirmedPercent.map { "Supporters pointed to a record affirmed \($0) percent of the time on appeal." } ?? "")
                            : "Judge \(last) lost the Superior Court race with \(percent) percent of the vote. The challenger campaigned on the judge's sentencing record and the cases that came apart after trial."
                                + ((corrections?.yearDaysOver ?? 0) >= 15 ? " Campaign mailers cited the \(corrections?.yearDaysOver ?? 0) days this year the county jail held more people than it has beds." : ""),
                          prominence: 3))
            if !won {
                survey.comments.append(Self.unseatedMarker)
                reputation.insert(survey, at: 0)
                unseated = true
            } else if emergencyJudge {
                // Back on the bench by the voters' choice: the emergency assignment ends.
                for i in reputation.indices { reputation[i].comments.removeAll { $0 == Self.unseatedMarker } }
                post(NewsItem(date: electionDay, kind: .community, headline: "Judge \(last) returns to the Superior Court bench",
                              body: "Four years after losing the seat, Judge \(last) won it back, ending the emergency assignment.", prominence: 2))
            }
        }

        guard newYear > oldYear, lastYearReviewed != oldYear else { return }
        lastYearReviewed = oldYear
        // The term ends with the year: a judge who hasn't decided goes on emergency assignment.
        if unseated {
            unseated = false
            post(NewsItem(date: next, kind: .community, headline: "\(judgeName) to keep hearing cases on emergency assignment",
                          body: "Judge \(last)'s term ended December 31. The Chief Justice has commissioned the former judge to keep hearing cases in Hollis County on emergency assignment (G.S. 7A-52).",
                          prominence: 1))
        }
        var survey = Reputation.survey(year: oldYear, stats: stats, appeals: appeals, history: history)
        defer {
            stats.communityStanding = (stats.communityStanding ?? 0) / 2
            stats.crowdingStrain = (stats.crowdingStrain ?? 0) / 2
        }
        if let index = reputation.firstIndex(where: { $0.year == oldYear }) {
            // The election-year survey is already on file; bring it up to date and keep the election result.
            survey.comments += reputation[index].comments.filter { $0 == Self.unseatedMarker }
            reputation[index] = survey
        } else {
            reputation.insert(survey, at: 0)
        }
        post(NewsItem(date: next, kind: .community, headline: "Bar survey: lawyers rate Judge \(last)",
                      body: "In the Hollis County Bar's annual survey, lawyers who appeared before Judge \(last) rated the judge's legal soundness \(survey.overall) out of 100. On fairness to their side, prosecutors gave \(survey.prosecutors) and defense lawyers \(survey.defenseBar). A newspaper poll put public approval at \(survey.publicApproval) percent. " + survey.comments.joined(separator: " "),
                      prominence: 2))

        // The year in review.
        let base = yearStartStats ?? CareerStats()
        let inYear = history.filter { cal.component(.year, from: $0.date) == oldYear }
        let trials = inYear.filter { $0.resolvedKind == "trial" }.count
        let hearings = inYear.filter { $0.resolvedKind == "hearing" }.count
        let returning = inYear.filter { $0.resolvedKind == "trial" && $0.returningDefendant }.count
        let decided = appeals.filter { $0.decided.map { cal.component(.year, from: $0) == oldYear } ?? false }
        let reversed = decided.filter(\.wasReversed).count
        var lines = ["Judge \(last) heard \(trials) trial\(trials == 1 ? "" : "s") and \(hearings) violation hearing\(hearings == 1 ? "" : "s") in \(oldYear)."]
        let active = stats.activeSentences - base.activeSentences, suspended = stats.suspendedSentences - base.suspendedSentences
        // Convictions and acquittals, from the year's verdicts: the sentences are only the convictions.
        let yearVerdicts = journal.entries(seed: seedBase).filter { $0.kind == .verdict && cal.component(.year, from: $0.date) == oldYear }
        let convictions = yearVerdicts.filter { $0.flags.contains("convicted") }.count
        let notConvicted = yearVerdicts.count - convictions
        if !yearVerdicts.isEmpty {
            lines.append("\(convictions) conviction\(convictions == 1 ? "" : "s") (\(active) active sentence\(active == 1 ? "" : "s") and \(suspended) suspended) and \(notConvicted) acquittal\(notConvicted == 1 ? "" : "s") or dismissal\(notConvicted == 1 ? "" : "s").")
        } else if active + suspended > 0 { lines.append("\(active) active sentence\(active == 1 ? "" : "s") and \(suspended) suspended.") }
        if !decided.isEmpty { lines.append("The Court of Appeals decided \(decided.count) appeal\(decided.count == 1 ? "" : "s") from the court and reversed \(reversed).") }
        let released = stats.releasedFromPrison - base.releasedFromPrison
        let finished = stats.probationCompleted - base.probationCompleted
        // Revocations are counted from the year's violation hearings as well as the running tally.
        let revokedAtHearings = inYear.filter { $0.resolvedKind == "hearing" && $0.judgments.contains { $0.lowercased().contains("revoked") } }.count
        let revoked = max(stats.probationRevoked - base.probationRevoked, revokedAtHearings)
        if released > 0 { lines.append("\(released) \(released == 1 ? "person" : "people") sentenced here came home from prison.") }
        if finished + revoked > 0 { lines.append("\(finished) finished probation; \(revoked) had it revoked.") }
        if returning > 0 { lines.append("\(returning) defendant\(returning == 1 ? " was" : "s were") back in the courtroom a second time.") }
        // The people who kept coming back this year, and the ones with a record who stayed away.
        let yearOf: (PersonRecord.Appearance) -> Bool = { cal.component(.year, from: $0.date) == oldYear }
        let frequent = people.filter { $0.appearances.filter(yearOf).count >= 2 }
            .sorted { $0.appearances.filter(yearOf).count > $1.appearances.filter(yearOf).count }.prefix(2)
        for person in frequent {
            let n = person.appearances.filter(yearOf).count
            if let last = person.appearances.last(where: yearOf) {
                lines.append("\(person.name) was before the court \(n) times; most recently: \(last.outcome.lowercased()).")
            }
        }
        let stayedAway = people.filter { person in
            person.appearances.count >= 2 && person.status != .incarcerated
                && !person.appearances.contains(where: yearOf)
                && person.appearances.contains { cal.component(.year, from: $0.date) < oldYear }
        }.count
        if stayedAway > 0 { lines.append("\(stayedAway) \(stayedAway == 1 ? "person" : "people") with a record in this court stayed out of it all year.") }
        let exonerated = stats.exonerations - base.exonerations
        if exonerated > 0 { lines.append("\(exonerated) conviction\(exonerated == 1 ? " was" : "s were") later overturned as wrongful.") }
        let again = (stats.chargedAgainAfterRelease ?? 0) - (base.chargedAgainAfterRelease ?? 0)
        if again > 0 { lines.append("\(again) \(again == 1 ? "person" : "people") the court let go or sent home on probation \(again == 1 ? "was" : "were") charged with a new crime.") }
        let broken = (stats.orderViolations ?? 0) - (base.orderViolations ?? 0)
        if broken > 0 { lines.append("Stay-away orders from this court were violated \(broken) time\(broken == 1 ? "" : "s").") }
        // A year before the career began has nothing to report.
        if !lines.joined(separator: " ").contains("heard 0 trials and 0") {
            post(NewsItem(date: next, kind: .community, headline: "\(oldYear): a year on the bench", body: lines.joined(separator: " "), prominence: 2))
        }
        yearStartStats = stats
    }

    // MARK: Career

    func startCareer(name: String, start: Date) {
        Breadcrumbs.note("start career")
        judgeName = name
        county = County.generate(seed: seedBase)
        history = []
        people = []
        appeals = []
        calendarLog = []
        corrections = nil
        dispositions = []
        arraignQueue = []
        caseLog = []
        bondReviews = []
        heldCases = []
        pendingRearrests = []
        pleaCredits = [:]
        // Every career's county starts a little different.
        living = CountyLife.begin(seed: seedBase)
        Gazetteer.living = living
        let parts = CourtCalendar.calendar.dateComponents([.hour, .minute], from: start)
        openingMinutes = Self.courtOpening((parts.hour ?? 9) * 60 + (parts.minute ?? 30))
        currentDate = CourtCalendar.weekday(onOrAfter: start)
        careerStart = CourtCalendar.monday(onOrBefore: currentDate)
        weekNumber = 1
        var rng = SeededRNG(seed: seedBase)
        docketSequence = rng.int(1_200...4_800)
        sessionEnds = sessionFriday(for: currentDate)
        if let county {
            news = [NewsItem(date: currentDate, kind: .community,
                             headline: "\(name) sworn in as Resident Superior Court Judge",
                             body: "In a ceremony at the \(county.courthouse), \(name) took the oath of office as a Resident Superior Court Judge for \(county.name). District Attorney \(county.districtAttorney), Chief Public Defender \(county.chiefPublicDefender), Sheriff \(county.sheriff), and Clerk of Superior Court \(county.clerk) attended.")]
        }
        currentDate = nextSittingDay(onOrAfter: currentDate)
        // A new judge starts with nothing: no cases waiting, no one in the jail. Cases arrive as crimes happen and
        // arrests follow, starting at the first bond hearing.
        awaiting = []
        scheduled = []
        investigations = []
        bondQueue = []
        showCauseQueue = []
        arrestOrders = []
        reoffenseQueue = []
        retrials = []
        reliefQueue = []
        pending = []
        // A new career starts completely empty: no backlog, no arrests. Crimes happen, arrests follow, and the first bond
        // hearings trickle in over the first month; intake reaches its full pace by week eight.
        // The docket starts empty, but crimes are already happening: one the day before the swearing-in, so the first arrest
        // and the first bond hearing are days away, not weeks.
        if county != nil {
            var firstRNG = SeededRNG(seed: seedBase ^ 0xF1257)
            var firstUsed = Set<UUID>()
            openCrime(on: currentDate, story: false, allowMurder: false, knownDefendant: nil, rng: &firstRNG, excluding: &firstUsed)
        }
        // Day one starts with an empty docket.
        today = CourtDay(date: currentDate, clock: CourtCalendar.opening(on: currentDate, minutesAfterMidnight: openingMinutes),
                         kind: .trial, entries: [], sessionDay: 1)
        save()
    }

    // MARK: The day in court

    private func sessionFriday(for date: Date) -> Date {
        var day = CourtCalendar.calendar.startOfDay(for: date)
        while CourtCalendar.calendar.component(.weekday, from: day) != 6 { day = CourtCalendar.calendar.date(byAdding: .day, value: 1, to: day) ?? day }
        return day
    }

    /// Calendar weeks since the career began, counting any leave. Older saves didn't count weeks sat, so this stands in.
    private var calendarWeekNumber: Int {
        let start = CourtCalendar.monday(onOrBefore: careerStart)
        let current = CourtCalendar.monday(onOrBefore: today?.date ?? currentDate)
        let days = CourtCalendar.calendar.dateComponents([.day], from: start, to: current).day ?? 0
        return max(1, days / 7 + 1)
    }

    /// Court opens between 8 and 11 in the morning.
    static func courtOpening(_ minutes: Int) -> Int { min(11 * 60, max(8 * 60, minutes)) }

    /// Moves the courtroom clock forward. A court day can run late, but never past midnight; whatever isn't reached is
    /// carried to the next day with room when the judge adjourns.
    private func advanceClock(_ day: inout CourtDay, minutes: Int) {
        let cal = CourtCalendar.calendar
        day.clock = cal.date(byAdding: .minute, value: minutes, to: day.clock) ?? day.clock
        let lastMinute = cal.date(bySettingHour: 23, minute: 59, second: 0, of: day.date) ?? day.date
        day.clock = min(day.clock, lastMinute)
        currentDate = cal.startOfDay(for: day.date)
    }

    /// Leaving a matter without a continuance: whatever was saved from an earlier sitting is set aside, and the
    /// matter is heard from the start when it's called again.
    func startOver(_ matterID: UUID) {
        guard var day = today, let index = day.entries.firstIndex(where: { $0.matterID == matterID }) else { return }
        day.entries[index].resume = nil
        today = day
        save()
    }

    /// Takes served and resolved orders off the list; the ones still outstanding stay.
    func clearServedArrestOrders() {
        arrestOrders.removeAll { $0.served || $0.resolved }
        save()
    }

    /// Records an order for arrest the court signed, so its status can be followed until the case is heard.
    private func issueArrestOrder(for c: CourtCase, issued: Date, servedOn: Date, how: String? = nil, heldCase: CourtCase? = nil) {
        let bond = c.background.map { _ in "a doubled secured bond" } ?? "a secured bond"
        arrestOrders.insert(ArrestOrder(personID: c.defendant.personID, personName: c.defendant.name, docket: c.docket,
                                        offense: c.charges.first?.law.title ?? "the charges", issued: issued,
                                        servedOn: max(servedOn, issued), bond: bond, how: how, heldCase: heldCase), at: 0)
        if arrestOrders.count > 60 { arrestOrders.removeLast(arrestOrders.count - 60) }
    }

    /// Opens a matter on today's calendar.
    func open(_ entryID: UUID) -> DocketItem? {
        Breadcrumbs.note("open docket entry \(entryID.uuidString.prefix(8))")
        guard var day = today, let index = day.entries.firstIndex(where: { $0.id == entryID }) else { return nil }
        let entry = day.entries[index]
        guard entry.isOpen else { return nil }
        if entry.status == .inProgress && entry.resume == nil {
            // The matter was left without a continuance; the court's time on it is spent, and it is called again from the start.
            advanceClock(&day, minutes: 30)
        }
        day.entries[index].status = .inProgress
        // A matter is heard on the day it is called, including a trial resumed after a continuance.
        let heard = CourtCalendar.calendar.startOfDay(for: day.date)
        if entry.status == .pending {
            switch entry.matter {
            case .trial(var c):
                creditJailTime(&c, through: heard)
                c.sessionDate = heard
                day.entries[index].matter = .trial(c)
            case .hearing(var h):
                h.date = heard
                day.entries[index].matter = .hearing(h)
            case .calendar(var call):
                call.date = heard
                day.entries[index].matter = .calendar(call)
            }
        }
        today = day
        save()
        switch day.entries[index].matter {
        case .trial(let c): return .trial(c, entry.resume)
        case .hearing(let h): return .hearing(h)
        case .calendar(let call): return .calendar(call)
        }
    }

    /// Marks the matter done and moves the courtroom clock forward.
    private func finishEntry(matterID: UUID, outcome: String) {
        guard var day = today, let index = day.entries.firstIndex(where: { $0.matterID == matterID }) else { return }
        day.entries[index].status = .done
        day.entries[index].outcome = outcome
        advanceClock(&day, minutes: day.entries[index].estimatedMinutes)
        today = day
    }

    /// Continues a matter to a later date. A trial picks up exactly where it left off.
    func continueMatter(_ matterID: UUID, to date: Date, reason: String, snapshot: CaseSnapshot?, requests: [EvidenceRequest] = []) {
        guard var day = today, let index = day.entries.firstIndex(where: { $0.matterID == matterID }) else { return }
        let target = nextSittingDay(onOrAfter: max(date, nextCourtDate))
        var entry = day.entries[index]
        entry.status = .pending
        entry.resume = snapshot ?? entry.resume
        if case .trial(var c) = entry.matter, c.continuanceMotion != nil {
            // Any continuance disposes of a pending motion to continue.
            c.continuanceMotion = nil
            entry.matter = .trial(c)
        }
        // The ruling that sent the case to another date is done; a mistrial starts a new trial with none of them.
        if case .trial(var c) = entry.matter, let incidents = c.incidents, !incidents.isEmpty {
            if let r = snapshot?.rulings {
                c.incidents = incidents.filter { i in
                    guard let o = r.choice(for: i) else { return true }
                    return o.effect != .continueCase && o.effect != .mistrial
                }
            } else {
                c.incidents = []
            }
            entry.matter = .trial(c)
        }
        entry.continuances += 1
        entry.requests = requests.isEmpty ? nil : requests
        entry.requestDays = requests.isEmpty ? nil : max(1, CourtCalendar.calendar.dateComponents([.day], from: CourtCalendar.calendar.startOfDay(for: currentDate), to: CourtCalendar.calendar.startOfDay(for: target)).day ?? 1)
        entry.note = "Continued from \(SentenceFormat.shortDate(currentDate)): \(reason)"
            + (requests.isEmpty ? "" : " Follow-up ordered: \(requests.count) request\(requests.count == 1 ? "" : "s").")
        scheduled.append(ScheduledMatter(date: target, entry: entry))
        scheduled.sort { $0.date < $1.date }
        day.entries[index].status = .continued
        day.entries[index].outcome = "Continued to \(SentenceFormat.shortDate(target)). \(reason)"
        advanceClock(&day, minutes: 10)
        today = day
        if case .trial(let c) = entry.matter {
            history.insert(CaseRecord(docket: c.docket, caption: c.caption, headline: c.headline, category: c.category,
                                      date: currentDate, defendantID: c.defendant.personID,
                                      outcome: "Continued to \(SentenceFormat.shortDate(target))", judgments: [reason],
                                      returningDefendant: c.defendant.isReturning, appealStatus: nil, kind: "continuance"), at: 0)
        }
        save()
    }

    /// How this judge has sentenced the same offense before, from the people sentenced in this court: a plea or a sentencing
    /// is easier to rule on consistently with the record in front of you. Nil until there are at least two.
    func sentencingHistory(for law: Law) -> String? {
        let sentences = people.flatMap { $0.priors }.filter { $0.fromThisCourt && $0.offense == law.title }.map { $0.sentence.lowercased() }
        guard sentences.count >= 2 else { return nil }
        let pjc = sentences.filter { $0.contains("prayer for judgment") }.count
        let split = sentences.filter { $0.contains("special probation") }.count
        let active = sentences.filter { ($0.contains("active") || $0.contains("committed")) && !$0.contains("suspended") && !$0.contains("special probation") }.count
        let probation = sentences.filter { $0.contains("suspended") && !$0.contains("special probation") && !$0.contains("prayer for judgment") }.count
        var parts: [String] = []
        if probation > 0 { parts.append("\(probation) probation") }
        if split > 0 { parts.append("\(split) split with jail first") }
        if active > 0 { parts.append("\(active) active") }
        if pjc > 0 { parts.append("\(pjc) prayer for judgment") }
        guard !parts.isEmpty else { return nil }
        return "Your record on \(law.title.lowercased()): \(sentences.count) sentenced in your court (" + parts.joined(separator: ", ") + ")."
    }

    /// The next day the judge sits after today.
    var nextCourtDate: Date { nextSittingDay(after: today?.date ?? currentDate) }

    /// The first day on or after this date that the judge sits.
    /// While the world moves to the next sitting day, the docket on screen is the finished one: nothing is set on it.
    private var worldCursor: Date?

    func nextSittingDay(onOrAfter date: Date) -> Date {
        let cal = CourtCalendar.calendar
        var day = cal.startOfDay(for: date)
        for _ in 0..<500 {
            if schedule.sits(on: day) { return day }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
        }
        return CourtCalendar.weekday(onOrAfter: date)
    }

    func nextSittingDay(after date: Date) -> Date {
        nextSittingDay(onOrAfter: CourtCalendar.calendar.date(byAdding: .day, value: 1, to: CourtCalendar.calendar.startOfDay(for: date)) ?? date)
    }

    /// The trials a week takes, under the judge's usual schedule (at least one).
    var trialCap: Int { max(1, schedule.weeklyTrials) }

    func trialCap(forWeekOf date: Date) -> Int {
        let monday = CourtCalendar.monday(onOrBefore: date)
        return (0..<5).reduce(0) { total, offset in
            total + schedule.limit(on: CourtCalendar.calendar.date(byAdding: .day, value: offset, to: monday) ?? monday).trials
        }
    }

    /// The most matters on a calendar call.
    private var calendarCap: Int { lightWeeks ? 4 : 6 }

    /// Trials carried from a full day and waiting their turn.
    var trialBacklog: Int {
        scheduled.filter { $0.entry.carriedOver == true }.count
    }

    /// The holidays that close the courthouse during the current week.
    var holidaysThisWeek: [(Date, String)] {
        CourtCalendar.holidays(inWeekOf: CourtCalendar.monday(onOrBefore: today?.date ?? currentDate))
    }

    static func isMurder(_ c: CourtCase) -> Bool {
        c.charges.contains { $0.law.id.hasPrefix("murder") }
    }

    /// The next court day always opens as a criminal session.
    var nextCourtDayKind: (kind: CourtDay.Kind, newSession: Bool) { (.trial, true) }

    /// Closes today's court and opens the next day the judge sits. Whatever wasn't reached today goes to the next day
    /// with room. The world moves through every day in between: sentences run, appeals come down, new cases are filed.
    func adjourn() {
        Breadcrumbs.note("adjourn")
        guard let day = today else { return }
        freshAppeals = []
        let cal = CourtCalendar.calendar
        let next = nextCourtDate
        let seenBefore = Set(news.map(\.id))
        // Matters not reached today wait for the next day with room; none of it is anyone's fault.
        for entry in day.entries where entry.isOpen {
            var carried = entry
            carried.status = .pending
            carried.carriedOver = true
            if !(carried.note ?? "").contains("Not reached") {
                carried.note = ((carried.note ?? "") + " Not reached on \(SentenceFormat.shortDate(day.date)).").trimmingCharacters(in: .whitespaces)
            }
            place(carried, from: next)
        }
        let releasedBefore = stats.releasedFromPrison
        let completedBefore = stats.probationCompleted
        let appealsBefore = appeals.filter { !$0.isPending }.count
        // Walk the days between, so each day's events land on their own date.
        var cursor = cal.startOfDay(for: day.date)
        var leaveDays = 0
        while cursor < next {
            let previous = cursor
            cursor = cal.date(byAdding: .day, value: 1, to: cursor) ?? next
            // Only leave the judge booked counts: a storm closure or an assignment to another county is not leave.
            if schedule.timeOff.contains(CourtSchedule.key(cursor)) && CourtCalendar.isCourtDay(cursor) { leaveDays += 1 }
            let newWeek = !cal.isDate(CourtCalendar.monday(onOrBefore: previous), inSameDayAs: CourtCalendar.monday(onOrBefore: cursor))
            if newWeek {
                closeWeek(endingBefore: cursor)
            }
            worldCursor = cursor
            Profile.measure("advanceWorld") { advanceWorld(to: cursor, weekly: newWeek) }
            Profile.measure("resolveInvestigations") { resolveInvestigations(on: cursor) }
            Profile.measure("creditWaitingJailTime") { creditWaitingJailTime(through: cursor) }
            Profile.measure("yearlyEvents") { yearlyEvents(from: previous, to: cursor) }
            if newWeek { localPages(weekOf: previous, publishing: cursor) }
            if CourtCalendar.isCourtDay(cursor) {
                var rng = SeededRNG(seed: seedBase ^ UInt64(abs(Int(cursor.timeIntervalSince1970)) / 3_600) ^ 0x1A7E)
                Profile.measure("intake") { intake(on: cursor, rng: &rng) }
                // Someone arrested overnight is at the first appearance this morning, not a day later.
                Profile.measure("resolveInvestigations") { resolveInvestigations(on: cursor) }
                Profile.measure("reviewWaiting") { reviewWaiting(on: cursor, rng: &rng) }
                Profile.measure("publishDailyPaper") { publishDailyPaper(on: cursor, rng: &rng) }
            }
        }
        worldCursor = nil
        if leaveDays >= 3, let judgeName {
            var summary = ["Judge \(lastName(judgeName)) returned to the bench after \(leaveDays) court day\(leaveDays == 1 ? "" : "s") away."]
            let released = stats.releasedFromPrison - releasedBefore
            let completed = stats.probationCompleted - completedBefore
            let decided = appeals.filter { !$0.isPending }.count - appealsBefore
            if released > 0 { summary.append("\(released) \(released == 1 ? "person" : "people") you sentenced left custody.") }
            if completed > 0 { summary.append("\(completed) finished probation.") }
            if decided > 0 { summary.append("The Court of Appeals decided \(decided) appeal\(decided == 1 ? "" : "s") from your court.") }
            if awaiting.count > 0 { summary.append("\(awaiting.count) case\(awaiting.count == 1 ? " is" : "s are") waiting for a trial date.") }
            post(NewsItem(date: next, kind: .community, headline: "Judge \(lastName(judgeName)) back from leave", body: summary.joined(separator: " ")))
        }
        sessionEnds = next
        today = Profile.measure("buildDay") { buildDay(next, kind: .trial, sessionDay: 1) }
        digest = news.filter { !seenBefore.contains($0.id) }
        Profile.measure("save (adjourn)") { save() }
    }

    /// Everyone besides the defendant who took part in a trial goes into the court's memory: the victim, and each
    /// ordinary witness, with the town and job the case gave them.
    private func rememberParticipants(_ c: CourtCase) {
        let town = c.investigation?.facts?.town
        func remember(_ name: String, part: String, occupation: String? = nil, livesHere: Bool = false, died: Bool = false) {
            guard !name.isEmpty, !people.contains(where: { $0.name == name }) else { return }
            let role = Resident.Role(date: currentDate, docket: c.docket, caption: c.caption, part: part)
            if let i = residents.firstIndex(where: { $0.name == name }) {
                if !residents[i].roles.contains(where: { $0.docket == c.docket }) { residents[i].roles.append(role) }
                if residents[i].occupation == nil { residents[i].occupation = occupation }
                if residents[i].town == nil && livesHere { residents[i].town = town }
                if died { residents[i].deceased = true }
            } else {
                residents.append(Resident(name: name, town: livesHere ? town : nil, occupation: occupation, deceased: died, roles: [role]))
            }
        }
        if let victim = c.victimName, victim != "the complainant" {
            remember(victim, part: "Victim", livesHere: true, died: Consequences.victimDied(c))
        }
        for w in c.witnesses where w.lay == true && w.isDefendant != true && w.name != c.victimName {
            let side = w.calledBy == .prosecution ? "State's witness" : "Defense witness"
            remember(w.name, part: "\(side) (\(w.role.prefix(1).lowercased() + w.role.dropFirst()))",
                     occupation: Residents.isPlaceJob(w.role) ? w.role : nil, livesHere: w.role.lowercased().contains("neighbor"))
        }
    }

    /// What a finished trial adds to the officers' and lawyers' records, and the paper when an officer's searches keep
    /// getting thrown out.
    private func recordTrackRecords(_ c: CourtCase, outcome: CaseOutcome) {
        let convicted = outcome.convicted
        let suppressed = outcome.rulingNotes.contains { $0.title.hasPrefix("Motion to Suppress") && $0.yourRuling == "Granted" }
        for officer in [c.investigation?.facts?.lead, c.investigation?.facts?.firstOfficer].compactMap({ $0 }) where !officer.isEmpty {
            var r = officerRecords[officer] ?? OfficerRecord(name: officer)
            guard !r.cases.contains(c.caption) else { continue }
            r.cases.append(c.caption)
            if convicted { r.convictions += 1 } else { r.acquittals += 1 }
            // Suppression follows the lead investigator, whose search or interview it was.
            if suppressed && officer == c.investigation?.facts?.lead {
                r.suppressed.append(c.caption)
                if r.suppressed.count >= 2, let judgeName {
                    post(NewsItem(date: currentDate, kind: .community,
                                  headline: "Judge \(lastName(judgeName)) again throws out evidence from \(officer)",
                                  body: "For the \(r.suppressed.count == 2 ? "second" : "\(r.suppressed.count)th") time, Judge \(lastName(judgeName)) suppressed evidence gathered by \(officer), this time in \(c.caption). Defense lawyers say they will raise it in every case the officer works.",
                                  docket: c.docket, prominence: 1, section: "Courts"))
                }
            }
            officerRecords[officer] = r
        }
        for (name, prosecutor) in [(c.prosecutor, true), (c.defenseAttorney, false)] where !name.isEmpty {
            var r = lawyerRecords[name] ?? LawyerRecord(name: name, prosecutor: prosecutor)
            if convicted { r.convictions += 1 } else { r.acquittals += 1 }
            r.lastCaption = c.caption
            r.lastResult = convicted ? "conviction" : "acquittal"
            lawyerRecords[name] = r
        }
    }

    /// A case that names a store's or salon's owner makes that person the owner on the county's books, so the
    /// directory and the paper agree with what the case said.
    private func rememberOwners(_ c: CourtCase) {
        guard let scene = c.investigation?.facts?.place,
              let place = Gazetteer.livePlaces.sorted(by: { $0.name.count > $1.name.count }).first(where: { scene.contains($0.name) }) else { return }
        let owner = c.witnesses.first { w in
            let r = w.role.lowercased()
            return r.contains("owner") && !["homeowner", "car owner", "truck owner", "owner of the"].contains(where: r.contains)
        }
        guard let owner, living.owners[place.name] != owner.name else { return }
        living.owners[place.name] = owner.name
        Gazetteer.living = living
    }

    /// A new case knows its people's history: the defense crosses an officer on searches this court threw out, and
    /// the case file notes how its lawyers have done before this judge.
    private func applyTrackRecords(_ c: inout CourtCase, rng: inout SeededRNG) {
        for i in c.witnesses.indices where c.witnesses[i].calledBy == .prosecution {
            guard let r = officerRecords[c.witnesses[i].name], let last = r.suppressed.last else { continue }
            let (q, a) = TrackRecords.suppressionCross(last, count: r.suppressed.count, rng: &rng)
            var exchanges = c.witnesses[i].exchanges ?? []
            let at = exchanges.firstIndex { $0.phase == .redirect } ?? exchanges.count
            exchanges.insert(TestimonyExchange(phase: .cross, examiner: .defense, question: q, answer: a), at: at)
            c.witnesses[i].exchanges = exchanges
            c.witnesses[i].cross.append(a)
            // An officer whose work keeps getting thrown out carries less weight.
            if r.suppressed.count >= 2 { c.witnesses[i].weight = max(1, c.witnesses[i].weight - 1) }
        }
        for name in [c.prosecutor, c.defenseAttorney] {
            if let note = lawyerRecords[name].flatMap(TrackRecords.counselNote) { c.proceduralNotes.append(note) }
        }
    }

    /// Investigations that end in an arrest today: the paper names the defendant and the case comes to the court.
    private func resolveInvestigations(on date: Date) {
        guard let county, let judgeName else { return }
        let cal = CourtCalendar.calendar
        // Someone serving a sentence can't be picked up on a new warrant: the arrest waits for the release.
        for i in investigations.indices where cal.startOfDay(for: investigations[i].arrest) <= cal.startOfDay(for: date) {
            let item = investigations[i]
            if let p = person(item.courtCase.defendant.personID), p.status == .incarcerated, p.custodyDocket != nil,
               p.custodyDocket != item.courtCase.docket, let release = p.releaseDate, release > date.addingTimeInterval(86_400 * 2) {
                let arrest = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: release)) ?? release
                investigations[i].arrest = arrest
                investigations[i].ready = max(investigations[i].ready, cal.date(byAdding: .day, value: 49, to: arrest) ?? arrest)
            }
        }
        let due = investigations.filter { cal.startOfDay(for: $0.arrest) <= cal.startOfDay(for: date) }
        guard !due.isEmpty else { return }
        investigations.removeAll { item in due.contains { $0.id == item.id } }
        for item in due {
            var c = item.courtCase
            c.sessionDate = date
            // Someone already serving a sentence is charged where they are: no arrest, no bond hearing, straight to arraignment.
            if let inmate = person(c.defendant.personID), inmate.status == .incarcerated, (inmate.releaseDate ?? .distantPast) > date {
                if var bg = c.background {
                    bg.onRelease = false
                    bg.bondStatus = "In the \(county.name) jail serving a sentence; held on this charge as well."
                    c.background = bg
                }
                log(.arrest, c, on: item.arrest, "Charged with \(chargeList(c)) while in custody serving a sentence; no arrest was needed.")
                queueArraignment(c, note: item.note ?? "Charged while in custody.", on: date)
                continue
            }
            // Everyone arrested is held until the judge sets conditions of release at the next calendar call.
            if var bg = c.background {
                bg.onRelease = false
                bg.custodyDays = 1
                bg.custodyAtIntake = 0
                bg.bondStatus = "Held in the \(county.name) Detention Center since the arrest on \(SentenceFormat.shortDate(item.arrest)), awaiting a bond hearing."
                c.background = bg
            }
            // Arrested at the scene: the arrest comes minutes after the stop or the call, and the booking within the hour or two.
            var arrestAt = item.arrest
            var bookedAt = item.arrest
            if item.note?.hasPrefix("Arrested at the scene") == true,
               let first = caseLog.last(where: { $0.docket == c.docket && cal.isDate($0.date, inSameDayAs: item.arrest) })?.date {
                var trng = SeededRNG(seed: c.seed ^ 0xA77E_57ED)
                let stopped = CaseFacts(c).origin == .stop
                arrestAt = min(cal.date(byAdding: .minute, value: stopped ? trng.int(18...40) : trng.int(25...70), to: first) ?? first,
                               cal.date(byAdding: .minute, value: 23 * 60 + 50, to: cal.startOfDay(for: item.arrest)) ?? first)
                bookedAt = min(cal.date(byAdding: .minute, value: trng.int(40...85), to: arrestAt) ?? arrestAt,
                               cal.date(byAdding: .minute, value: 23 * 60 + 58, to: cal.startOfDay(for: item.arrest)) ?? arrestAt)
            }
            // Someone arrested at the stop already has the arrest in the log: only the booking is left, after the warrant.
            if caseLog.contains(where: { $0.docket == c.docket && $0.kind == .arrest && cal.isDate($0.date, inSameDayAs: item.arrest) }) {
                var brng = SeededRNG(seed: c.seed ^ 0xB00C_ED)
                let last = caseLog.last(where: { $0.docket == c.docket && cal.isDate($0.date, inSameDayAs: item.arrest) })?.date ?? item.arrest
                bookedAt = min(cal.date(byAdding: .minute, value: brng.int(25...50), to: last) ?? last,
                               cal.date(byAdding: .minute, value: 23 * 60 + 58, to: cal.startOfDay(for: item.arrest)) ?? last)
            } else {
                log(.arrest, c, on: arrestAt, "Arrested by the \(c.investigation?.facts?.agency ?? c.investigatingAgency) in \(item.town) for \(chargeList(c)).")
            }
            log(.jailIn, c, on: bookedAt, "Booked into the \(county.name) jail to await a bond hearing.")
            post(InvestigationArc.arrestNews(c, on: date, town: item.town, agency: c.investigation?.facts?.agency ?? c.investigatingAgency,
                                             judge: lastName(judgeName), county: county, followed: item.note == nil, bondHearing: true))
            var held = item
            held.courtCase = c
            bondQueue.append(held)
            var prng = SeededRNG(seed: c.seed ^ 0x9407_B47E)
            startProbationHold(for: c, on: min(date, item.arrest), rng: &prng)
        }
    }

    /// A probationer arrested on a new charge: the officer files a violation report, the probation clock stops that day, and
    /// the person is held on a probation hold, so a bond on the new charge doesn't free them (G.S. 15A-1345, 15A-1344).
    private func startProbationHold(for c: CourtCase, on date: Date, rng: inout SeededRNG) {
        guard let at = people.firstIndex(where: { $0.id == c.defendant.personID }), people[at].status == .probation,
              people[at].probation != nil, !violationHearingPending(for: people[at].id) else { return }
        people[at].probation?.tolledSince = date
        probationHolds[people[at].id.uuidString] = c.docket
        let offense = c.charges.map { $0.law.title.lowercasedPhrase }.joined(separator: " and ")
        fileViolationReport(people[at], text: "arrested on \(SentenceFormat.shortDate(date)) and charged with \(offense) in this court (\(c.docket)).",
                            contact: false,
                            note: "Probation violation report filed after the new arrest (\(c.docket)); the probation clock stopped on \(SentenceFormat.shortDate(date)).",
                            on: date, newCaseDocket: c.docket, rng: &rng)
    }

    /// Changes the new case wherever it is waiting: the arraignment list, the trial list, or the calendar.
    private func updateCase(docket: String, _ change: (inout CourtCase) -> Void) {
        for i in arraignQueue.indices where arraignQueue[i].courtCase.docket == docket { change(&arraignQueue[i].courtCase) }
        for i in awaiting.indices {
            if case .trial(var cc) = awaiting[i].entry.matter, cc.docket == docket { change(&cc); awaiting[i].entry.matter = .trial(cc) }
        }
        for i in scheduled.indices {
            if case .trial(var cc) = scheduled[i].entry.matter, cc.docket == docket { change(&cc); scheduled[i].entry.matter = .trial(cc) }
        }
        for i in heldCases.indices where heldCases[i].courtCase.docket == docket { change(&heldCases[i].courtCase) }
    }

    /// A case still marked as held on a probation hold after the hold ended (the case was between lists when the hold was lifted).
    private func releaseStaleHolds(on date: Date) {
        func fix(_ cc: inout CourtCase) {
            guard var bg = cc.background, bg.bondStatus.hasPrefix("Held on a probation hold"),
                  probationHolds[cc.defendant.personID.uuidString] != cc.docket else { return }
            let amount = Corrections.dollars(in: bg.bondStatus) ?? 0
            bg.onRelease = true
            bg.heldOnCourtBond = nil
            bg.bondStatus = (amount > 0 ? "Released on a $\(amount.formatted()) bond" : "Released on a written promise to appear") + " after the probation hold was lifted on \(SentenceFormat.shortDate(date))."
            cc.background = bg
        }
        for i in arraignQueue.indices { fix(&arraignQueue[i].courtCase) }
        for i in awaiting.indices { if case .trial(var cc) = awaiting[i].entry.matter { fix(&cc); awaiting[i].entry.matter = .trial(cc) } }
        for i in scheduled.indices { if case .trial(var cc) = scheduled[i].entry.matter { fix(&cc); scheduled[i].entry.matter = .trial(cc) } }
    }

    /// The hearing ended the hold (probation continued, modified, or ended): the new case goes back to its own bond.
    private func liftProbationHold(personID: UUID, on date: Date) {
        guard let docket = probationHolds.removeValue(forKey: personID.uuidString) else { return }
        let text = SentenceFormat.shortDate(date)
        updateCase(docket: docket) { cc in
            guard var bg = cc.background, bg.bondStatus.hasPrefix("Held on a probation hold") else { return }
            let amount = Corrections.dollars(in: bg.bondStatus) ?? 0
            bg.onRelease = true
            bg.heldOnCourtBond = nil
            bg.bondStatus = (amount > 0 ? "Released on a $\(amount.formatted()) bond" : "Released on a written promise to appear") + " after the probation hold was lifted on \(text)."
            cc.background = bg
        }
    }

    /// A release that went wrong, dated when it happened, so the lawyers can cite it afterward.
    private func recordFallout(_ c: CourtCase, kind: String, condition: String, on date: Date) {
        let worst = c.charges.compactMap { $0.law.ncClass }.min { $0.severity < $1.severity }
        let tier = JudgeMemory.tier(category: c.charges.first?.law.category ?? c.category, felony: worst?.isFelony ?? false)
        memory.recordFallout(Fallout(date: date, tier: tier, kind: kind, who: c.defendant.lastName, condition: condition))
    }

    /// What follows from how the judge handled a question about the judge's own conduct.
    private func applyEthics(_ m: CalendarMatter, choice: Int, on date: Date) -> String? {
        guard let county, let judgeName, let id = m.lawID, let scenario = EthicsQuestions.scenario(id: id, county: county) else { return nil }
        let rating = scenario.severity.indices.contains(choice) ? scenario.severity[choice] : 0
        var rng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(id) ^ UInt64(choice + 1) ^ UInt64(truncatingIfNeeded: Int(date.timeIntervalSince1970)))
        let last = lastName(judgeName)
        let sorePoint = scenario.stateAggrieved ? "the State" : "the defense bar"
        var line: String?
        switch rating {
        case 0:
            standing(.byTheBook, "Handled a conduct question by the Code — chambers", on: date)
            mood.adjust(prosecutors: 1, defenders: 1)
            line = "Handled by the Code of Judicial Conduct. Both sides noticed."
        case 1:
            standing(.publicReaction(-1), "A small lapse in judicial conduct — chambers", on: date)
            mood.adjust(prosecutors: scenario.stateAggrieved ? -2 : 0, defenders: scenario.stateAggrieved ? 0 : -2)
            line = "A small lapse. \(sorePoint.prefix(1).uppercased() + sorePoint.dropFirst()) noticed."
            if rng.chance(0.3) {
                let due = CourtCalendar.calendar.date(byAdding: .day, value: rng.int(14...35), to: date) ?? date
                pending.append(PendingEvent(due: due, news: NewsItem(date: due, kind: .community,
                    headline: "Lawyers question Judge \(last)'s handling of a conduct matter",
                    body: "Lawyers who practice before Judge \(last) said the judge's handling of a recent conduct question raised eyebrows at the courthouse. No complaint has been filed.", prominence: 1)))
            }
        default:
            standing(.publicReaction(-2), "A real problem in judicial conduct — chambers", on: date)
            mood.adjust(prosecutors: scenario.stateAggrieved ? -4 : -1, defenders: scenario.stateAggrieved ? -1 : -4)
            line = "A real problem under the Code of Judicial Conduct. It may not stay quiet."
            if rng.chance(0.45) {
                let due = CourtCalendar.calendar.date(byAdding: .day, value: rng.int(14...42), to: date) ?? date
                pending.append(PendingEvent(due: due, news: NewsItem(date: due, kind: .community,
                    headline: "Complaint filed against Judge \(last) with the Judicial Standards Commission",
                    body: "A complaint filed with the Judicial Standards Commission accuses Judge \(last) of violating the Code of Judicial Conduct. The commission does not comment on complaints. Judge \(last) said the judge would cooperate fully.", prominence: 2)))
            }
        }
        CourthouseMood.current = mood
        CalendarCalls.prosecutorEdge = mood.prosecutorEdge
        return line
    }

    /// What follows from how the judge handled a plea colloquy or jury selection: a clean record, a thin one, or an error
    /// that an appeals court may notice weeks later.
    private func applyProceeding(_ m: CalendarMatter, choice: Int, on date: Date) -> String? {
        guard let county, let judgeName, let id = m.lawID, let scenario = CourtProceedings.scenario(id: id, county: county),
              scenario.rating.indices.contains(choice), scenario.results.indices.contains(choice) else { return nil }
        let rating = scenario.rating[choice]
        var rng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(id) ^ UInt64(choice + 7) ^ UInt64(truncatingIfNeeded: Int(date.timeIntervalSince1970)))
        let part = m.kind == .pleaColloquy ? "a plea colloquy" : "jury selection"
        switch rating {
        case 0:
            standing(.byTheBook, "Handled \(part) by the book — \(m.docket)", on: date)
            mood.adjust(prosecutors: 1, defenders: 1)
        case 1:
            standing(.publicReaction(-1), "A thin record at \(part) — \(m.docket)", on: date)
        default:
            standing(.publicReaction(-2), "An error in \(part) — \(m.docket)", on: date)
            mood.adjust(prosecutors: -1, defenders: -1)
            if rng.chance(0.5) {
                let due = CourtCalendar.calendar.date(byAdding: .day, value: rng.int(21...70), to: date) ?? date
                let last = lastName(judgeName)
                pending.append(PendingEvent(due: due, news: NewsItem(date: due, kind: .appeal,
                    headline: scenario.appealHeadline + " (Judge \(last))", body: scenario.appealBody, prominence: 1)))
            }
        }
        CourthouseMood.current = mood
        CalendarCalls.prosecutorEdge = mood.prosecutorEdge
        return scenario.results[choice]
    }

    /// What follows from how the judge handled the question a real defendant's plea carried: the step taken, a thin record, or an
    /// error that comes back on this case.
    private func applyColloquy(_ m: CalendarMatter, _ w: PleaColloquy, handled: Bool, on date: Date) -> String? {
        guard let judgeName else { return nil }
        var rng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(m.docket + w.id) ^ UInt64(truncatingIfNeeded: Int(date.timeIntervalSince1970)))
        if handled {
            standing(.byTheBook, "Handled a plea colloquy by the book: \(m.personName), \(m.docket)", on: date)
            mood.adjust(prosecutors: 1, defenders: 1)
            CourthouseMood.current = mood
            CalendarCalls.prosecutorEdge = mood.prosecutorEdge
            return w.handledResult
        }
        if w.severity >= 2 {
            standing(.publicReaction(-2), "An error taking \(m.personName)'s plea: \(m.docket)", on: date)
            mood.adjust(prosecutors: -1, defenders: -1)
        } else {
            standing(.publicReaction(-1), "A thin record on \(m.personName)'s plea: \(m.docket)", on: date)
        }
        if rng.chance(w.severity >= 2 ? 0.6 : 0.25) {
            let due = CourtCalendar.calendar.date(byAdding: .day, value: rng.int(21...70), to: date) ?? date
            pending.append(PendingEvent(due: due, news: NewsItem(date: due, kind: .appeal,
                headline: w.appealHeadline + " (Judge \(lastName(judgeName)))", body: w.appealBody, docket: m.docket, prominence: 1)))
        }
        CourthouseMood.current = mood
        CalendarCalls.prosecutorEdge = mood.prosecutorEdge
        return w.skippedResult
    }

    /// A lawyer's request was granted or not, kept on the lawyer's record before this judge.
    private func noteAsk(_ name: String, prosecutor: Bool, won: Bool) {
        guard !name.isEmpty else { return }
        var r = lawyerRecords[name] ?? LawyerRecord(name: name, prosecutor: prosecutor)
        r.asks = (r.asks ?? 0) + 1
        if won { r.granted = (r.granted ?? 0) + 1 }
        lawyerRecords[name] = r
    }

    /// What the court knows about the two lawyers on a matter, from their style and from how often this judge has granted
    /// what they ask. Nothing when there is nothing to say.
    func counselLine(for m: CalendarMatter) -> String? {
        guard let c = m.pendingCase else { return nil }
        // One short line: how a lawyer has fared with this judge when there is a record of it, else the lawyer's style.
        var fromRecord: [String] = []
        var fromStyle: [String] = []
        for (name, prosecutor) in [(c.prosecutor, true), (c.defenseAttorney, false)] where !name.isEmpty {
            let who = prosecutor ? name : "Defense counsel " + (name.components(separatedBy: ",").first ?? name)
            if let d = LawyerStyle.of(name, prosecutor: prosecutor).descriptor { fromStyle.append("\(who) \(d)") }
            if let r = lawyerRecords[name], let asks = r.asks, asks >= 4, let granted = r.granted {
                let rate = Double(granted) / Double(asks)
                let side = prosecutor ? "the State asks" : "the defense asks"
                if rate >= 0.7 { fromRecord.append("\(who) usually gets what \(side) from you.") }
                else if rate <= 0.3 { fromRecord.append("\(who) rarely gets what \(side) from you.") }
            }
        }
        return (fromRecord + fromStyle).first
    }

    /// A probation violation is never a calendar matter. An older save may still hold one inside a calendar call; it is taken out,
    /// and the probationer's violation comes back as its own hearing through the weekly check.
    private func dropViolationMatters() {
        func isViolation(_ m: CalendarMatter) -> Bool {
            m.kind == .pvAdmission || (m.kind == .treatmentReview && (m.review?.report ?? .clean) != .clean)
        }
        var reopened: [UUID] = []
        func strip(_ entry: inout DocketEntry) {
            if case .calendar(var call) = entry.matter, call.matters.contains(where: isViolation) {
                reopened += call.matters.filter { $0.kind == .treatmentReview && isViolation($0) }.map(\.personID)
                call.matters.removeAll(where: isViolation)
                entry.matter = .calendar(call)
            }
        }
        for i in scheduled.indices { strip(&scheduled[i].entry) }
        if var day = today {
            for i in day.entries.indices { strip(&day.entries[i]) }
            today = day
        }
        // A treatment court report that was set to be heard on the calendar is due again, and comes back as a violation hearing.
        for id in reopened { if let i = people.firstIndex(where: { $0.id == id }) { people[i].probation?.courtReviewDue = currentDate } }
    }

    /// Courtroom staff the county didn't have when an older career began.
    private func ensureStaff() {
        guard var roster = county, roster.bailiff == nil || roster.courtReporter == nil else { return }
        var rng = SeededRNG(seed: seedBase ^ 0x57AFF)
        var used = Set<String>()
        for name in [roster.districtAttorney, roster.chiefPublicDefender, roster.clerk, roster.sheriff, roster.policeChief] { used.insert(name) }
        for list in [roster.assistantDAs, roster.assistantPDs, roster.privateCounsel, roster.troopers] { for name in list { used.insert(name) } }
        for member in roster.detectives { used.insert(member.name) }
        for member in roster.officers { used.insert(member.name) }
        if roster.bailiff == nil { roster.bailiff = NameBank.person(using: &rng, excluding: &used) }
        if roster.courtReporter == nil { roster.courtReporter = NameBank.person(using: &rng, excluding: &used) }
        county = roster
    }

    /// Something the courtroom staff mention at the start of a calendar call, now and then.
    func staffNote(for call: CalendarCall) -> String? {
        guard let county else { return nil }
        return CourtStaff.note(county: county, seed: SeededRNG.stableHash(call.id.uuidString))
    }

    /// Reasons the defense has given lately, so the same one doesn't come up week after week.
    private var recentContinuanceReasons: [String] = []
    /// What the State has said lately in answer, for the same reason.
    private var recentStateObjections: [String] = []

    /// Why the defense wants more time, fitted to the case and not one given lately.
    private func continuanceReason(for c: CourtCase, before: Int = 0, rng: inout SeededRNG) -> String {
        let jailed = c.background?.isJailed ?? false
        let forensic = c.evidence.contains { $0.kind == .forensic }
        let digital = c.evidence.contains { $0.kind == .digital || $0.kind == .video }
        let witnessed = c.witnesses.count > 3
        var pool = ["Stuck in a murder trial in another county.", "Newly appointed; hasn't met the client yet.",
                    "Lead counsel is out on medical leave.", "Still waiting on discovery the State promised a month ago.",
                    "The defense investigator just found a new witness.",
                    "A defense witness is deployed until next month.", "Counsel has a death in the family.",
                    "Plea talks are close; asks for two weeks to finish them.", "Needs an interpreter for the client's family witnesses.",
                    "Counsel's trial in another county ran over and isn't finished.", "Counsel is on parental leave until the end of the month.",
                    "Needs time to interview the State's lead detective and review the detective's notes.", "A defense character witness is in the hospital.",
                    "The State amended the charge last week and the defense has to re-prepare.",
                    "A storm knocked out counsel's office for three days, and the file is on the server.",
                    "The defense can't find its alibi witness, who has left the state.",
                    "Co-counsel is withdrawing and the new lawyer needs to get up to speed.",
                    "A motion to suppress should be heard before the trial date.",
                    "The State disclosed a statement late and the defense needs time to respond to it.",
                    "The defense expert is traveling and can't testify before the 20th.",
                    "Client wants to hire a private lawyer and needs a few weeks to arrange it.",
                    "Client is waiting on a mental health evaluation report.",
                    "Counsel has a surgery scheduled and can't try a case that week."]
        if c.victimName != nil { pool += ["Needs time to subpoena records from the victim's employer.", "Wants to interview the victim's neighbors, who weren't in the State's file."] }
        if forensic { pool += ["Lab report just arrived; needs an expert.", "Wants its own expert to retest the evidence.", "The State's analyst's bench notes arrived last week."] }
        if digital { pool += ["Four hours of new bodycam video to review.", "Phone extraction report just came in; 900 pages.", "The surveillance video has to be enhanced before it can be used."] }
        if witnessed { pool += ["Three State witnesses still haven't been interviewed.", "Two State witnesses have been hard to reach and the defense needs to talk to both."] }
        if !jailed { pool += ["Client is in inpatient treatment for 28 days.", "Client just had surgery and can't sit through a trial yet.",
                              "Client is out of state caring for a dying parent.", "Client is on a work contract out of the county until next month.",
                              "Client's family has an emergency and client asked for time to deal with it."] }
        else { pool += ["Can't get jail visits to prepare; the jail is on lockdown.", "Client was moved to another county's jail and is hard to reach.",
                        "The jail's video visitation has been down for two weeks."] }
        // The written pools add many more reasons; every one is fitted to what the case can actually support.
        pool += Excuses.continuanceDefense
        let retained = c.defenseAttorney.lowercased().contains("retained")
        func mentions(_ line: String, _ words: [String]) -> Bool { words.contains { line.lowercased().contains($0) } }
        pool = pool.filter { line in
            if mentions(line, ["newly appointed", "just appointed", "was just appointed", "hasn't met", "has not met"]) && (retained || before > 0) { return false }
            if mentions(line, ["appointed after", "funds for an independent expert"]) && retained { return false }
            if mentions(line, ["retained lawyer", "hire a private lawyer"]) && retained { return false }
            if jailed && mentions(line, ["inpatient", "had surgery", "just had surgery", "work contract", "caring for", "cooperating in a separate", "nursing mother"]) { return false }
            if mentions(line, ["depose the state"]) { return false }
            return true
        }
        let fresh = pool.filter { !recentContinuanceReasons.contains($0) }
        let pick = rng.pick(fresh.isEmpty ? pool : fresh)
        recentContinuanceReasons.append(pick)
        if recentContinuanceReasons.count > 8 { recentContinuanceReasons.removeFirst() }
        return pick
    }

    /// A crime happens: the paper reports it, investigators work it, and an arrest follows, at the scene or days to
    /// weeks later. The defendant is booked into the jail and comes before the court at the next bond hearing.
    /// Every new case reaches the court this way.
    private func openCrime(on date: Date, story: Bool, allowMurder: Bool, knownDefendant: Resident?, rng: inout SeededRNG,
                           excluding used: inout Set<UUID>, forcedDelay: Int? = nil) {
        let cal = CourtCalendar.calendar
        let today = cal.startOfDay(for: date)
        let incident = cal.date(byAdding: .day, value: -1, to: today) ?? today
        // Most crimes aren't solved on the spot. Some arrests come at the scene, more within days or weeks, and a fair
        // share only after months of work. (Traffic stops and search warrants still end in an arrest that day: the
        // investigation file keeps those.)
        let roll = rng.int(1...100)
        let delay: Int
        if let forcedDelay { delay = forcedDelay }
        // Early in a career arrests come quickly: most within days, so the first hearings come in the first week or two.
        else if calendarWeekNumber <= 3 { delay = roll <= 45 ? 0 : (roll <= 85 ? rng.int(1...3) : rng.int(4...7)) }
        else if roll <= (story ? 15 : 20) { delay = 0 }
        else if roll <= 45 { delay = rng.int(1...7) }
        else if roll <= 75 { delay = rng.int(8...30) }
        else { delay = rng.int(31...120) }
        let arrest = cal.date(byAdding: .day, value: delay, to: incident) ?? incident
        // The case is built as of its first possible trial day, so every entry in its file falls before it.
        let ready = cal.date(byAdding: .day, value: rng.int(35...56), to: arrest) ?? arrest
        let daysAgo = cal.dateComponents([.day], from: incident, to: ready).day ?? 40
        guard var c = generateCase(date: ready, rng: &rng, excluding: &used, storySlot: story, allowMurder: allowMurder, announce: false,
                                   generic: !story, incidentDaysAgo: daysAgo, arrestOn: arrest, residentDefendant: knownDefendant) else { return }
        if story && c.background?.arrangementPresented != true && rng.chance(0.15) {
            c.continuanceMotion = ContinuanceMotions.make(for: c, rng: &rng)
        }
        // A written case with dates of its own keeps them; it is never booked more than a day before it reaches the court.
        let facts = c.investigation?.facts
        let happened = facts.map { cal.startOfDay(for: $0.incident) } ?? incident
        let booked = max(facts.map { cal.startOfDay(for: $0.arrest) } ?? arrest, incident)
        let town = facts?.town ?? county?.seat ?? ""
        let followed = booked > happened
        let agencyName = facts?.agency ?? c.investigatingAgency
        if !followed && CaseFacts(c).origin == .stop {
            // A traffic stop: the officer pulls the car over and the arrest follows within the hour, the same day,
            // at the stop time the case file gives.
            let minutes = facts?.time.flatMap { Clock.minutes($0) } ?? rng.int(20 * 60...23 * 60)
            let stop = cal.date(byAdding: .minute, value: min(minutes, 23 * 60 + 30), to: happened) ?? happened
            let text = InvestigationArc.openingLine(for: c, agency: agencyName, town: town)
            log(.crime, c, on: stop, text)
        } else {
            log(.crime, c, on: happened, InvestigationArc.openingLine(for: c, agency: agencyName, town: town))
        }
        if followed { log(.investigation, c, on: happened, InvestigationArc.investigationLine(for: c, agency: agencyName)) }
        if followed {
            var beats = InvestigationArc.beats(for: c, incident: happened, arrest: booked, town: town,
                                               agency: facts?.agency ?? c.investigatingAgency, rng: &rng)
            // A smaller crime gets a line in the paper, not a running story.
            if !story { beats = Array(beats.prefix(1)) }
            pending.append(contentsOf: beats)
        }
        investigations.append(OpenInvestigation(courtCase: c, incident: happened, arrest: booked, town: town,
                                                offense: InvestigationArc.subject(c), ready: max(ready, booked),
                                                note: followed ? nil : "Arrested at the scene on \(SentenceFormat.shortDate(booked))."))
    }

    /// A defendant out on release goes back to the jail on the day the new arrest or the missed court date catches up.
    private func carryOutRearrests(on date: Date) {
        let cal = CourtCalendar.calendar
        let due = pendingRearrests.filter { $0.date <= cal.startOfDay(for: date) }
        guard !due.isEmpty else { return }
        pendingRearrests.removeAll { $0.date <= cal.startOfDay(for: date) }
        for r in due {
            // The arrest counts only if the case is still open: someone whose case has been disposed of is no longer out on this bond.
            var found: CourtCase?
            func look(_ c: CourtCase) { if c.id == r.caseID, found == nil { found = c } }
            for entry in scheduled.map(\.entry) + awaiting.map(\.entry) + (today?.entries ?? []) { if case .trial(let t) = entry.matter { look(t) } }
            arraignQueue.forEach { look($0.courtCase) }
            heldCases.forEach { look($0.courtCase) }
            guard let existing = found else { continue }
            let name = existing.defendant.name
            if r.arrestText.contains("new charge") {
                standing(r.followedState == true ? .rearrestedUnderConditions : .rearrestedOnRelease, "Arrested again while out on your bond — \(name)", on: r.date)
                if let headline = r.newsHeadline, let body = r.newsBody {
                    post(NewsItem(date: r.date, kind: .arrest, headline: headline, body: body, docket: existing.docket, prominence: 2))
                }
            }
            /// Puts the defendant back in the jail on this case, or out again the same day on a doubled bond they can make. Returns the note for the docket, or nil when nothing applies.
            func rejail(_ c: inout CourtCase) -> String? {
                guard c.id == r.caseID, var bg = c.background, !bg.isJailed else { return nil }
                // The missed court date comes first in the file: the order for arrest follows it.
                if r.arrestText.hasPrefix("Missed a court date") {
                    log(.court, c, on: cal.date(byAdding: .day, value: -3, to: r.date) ?? r.date,
                        "Failed to appear at a court date; an order for arrest was issued (G.S. 15A-305).")
                }
                if let bond = r.bond, let cash = bg.canPost,
                   BailMoney(cash: cash, feeRate: bg.bondsmanRate ?? 0.15, bondsman: bg.bondsmanWilling ?? false, ceiling: bg.bondsmanCeiling ?? 250_000).canMake(bond) {
                    let dbl = r.status.contains("Bond doubled") ? "doubled " : ""
                    bg.bondStatus = r.status + " Posted the \(dbl)bond the same day."
                    c.background = bg
                    log(.arrest, c, on: r.date, r.arrestText)
                    log(.jailIn, c, on: r.date, r.jailText)
                    log(.jailOut, c, on: r.date, "Posted the \(dbl)$\(bond.formatted()) bond and left the jail.")
                    return r.note + " Posted the \(dbl)bond."
                }
                bg.onRelease = false
                bg.heldOnCourtBond = true
                bg.custodyDays = max(1, bg.custodyDays)
                bg.bondStatus = r.status + " In custody since then."
                c.background = bg
                c.sessionDate = r.date
                log(.arrest, c, on: r.date, r.arrestText)
                log(.jailIn, c, on: r.date, r.jailText)
                return r.note
            }
            func jail(_ entry: inout DocketEntry) {
                guard case .trial(var c) = entry.matter, let note = rejail(&c) else { return }
                entry.matter = .trial(c)
                entry.note = ((entry.note ?? "") + " " + note).trimmingCharacters(in: .whitespaces)
            }
            for i in scheduled.indices { jail(&scheduled[i].entry) }
            for i in awaiting.indices { jail(&awaiting[i].entry) }
            if var day = today { for i in day.entries.indices { jail(&day.entries[i]) }; today = day }
            for i in arraignQueue.indices { _ = rejail(&arraignQueue[i].courtCase) }
            for i in heldCases.indices { _ = rejail(&heldCases[i].courtCase) }
        }
    }

    /// Takes a case off the calendar until a date; it returns to the list waiting for a trial date then.
    private func holdCase(_ c: CourtCase, until: Date, reason: String, note: String, on date: Date) {
        heldCases.removeAll { $0.courtCase.id == c.id }
        heldCases.append(HeldCase(courtCase: c, since: date, until: CourtCalendar.calendar.startOfDay(for: until), reason: reason, note: note))
    }

    /// Cases whose evaluation or treatment is done come back to the list, with the time that passed counted.
    private func returnHeldCases(on date: Date) {
        let cal = CourtCalendar.calendar
        for item in heldCases where item.until <= cal.startOfDay(for: date) {
            var c = item.courtCase
            var logged = item.note
            let daysBefore = c.background?.custodyDays ?? 0
            if item.atHospital {
                let days = max(0, cal.dateComponents([.day], from: cal.startOfDay(for: item.since), to: item.until).day ?? 0)
                // Held on a bond, the jail days already count; anyone else is credited for the days at the hospital (G.S. 15-196.1).
                if c.background?.isJailed == true { creditJailTime(&c, through: item.until) }
                else if days > 0, var bg = c.background { bg.custodyDays += days; c.background = bg }
                // The line states the days actually credited, so it agrees with the custody total.
                let credited = (c.background?.custodyDays ?? 0) - daysBefore
                if credited > 0 { logged += " The \(credited) day\(credited == 1 ? "" : "s") at the hospital count as time served." }
            } else {
                creditJailTime(&c, through: item.until)
            }
            c.sessionDate = item.until
            log(.court, c, on: item.until, logged)
            awaitCase(c, note: item.note, on: item.until, logIt: false)
        }
        heldCases.removeAll { $0.until <= cal.startOfDay(for: date) }
    }

    /// After a first appearance: a case that goes to trial joins the list waiting for a trial date; any other comes
    /// back at a calendar call a week or two later to plead.
    private func queueArraignment(_ c: CourtCase, note: String, on date: Date) {
        let cal = CourtCalendar.calendar
        let start = max(cal.startOfDay(for: date), cal.startOfDay(for: c.sessionDate))
        // After the bond hearing the case joins the list waiting for a trial date; the State needs a few weeks for
        // discovery before it can be tried. (Only a smaller case from an older save still comes back to plead.)
        let due = cal.date(byAdding: .day, value: 6 + Int(c.seed % 8), to: start) ?? start
        arraignQueue.removeAll { $0.courtCase.id == c.id }
        arraignQueue.append(PendingArraignment(courtCase: c, since: date, due: due, note: note))
    }

    /// A written case where a plea bargain is plausible: not a homicide, and not one the State would never offer.
    private func pleaFits(_ c: CourtCase) -> Bool {
        guard let law = c.charges.first?.law, let cls = law.ncClass else { return false }
        // A small case (a misdemeanor) is often pled out at the arraignment for community service or special conditions.
        return ![NCClass.A, .B1, .B2].contains(cls) && c.category != .family
    }

    /// A case built around an arrest the court already knows the date of: the incident comes before it, and the
    /// file's lab work and interviews finish before the first day it could be tried.
    private func freshCase(on date: Date, arrest: Date, incidentBefore: ClosedRange<Int>, categories: Set<LawCategory>? = nil,
                           generic: Bool = false, rng: inout SeededRNG, excluding used: inout Set<UUID>) -> CourtCase? {
        let cal = CourtCalendar.calendar
        let incident = cal.date(byAdding: .day, value: -rng.int(incidentBefore), to: min(arrest, date)) ?? date
        let ready = cal.date(byAdding: .day, value: rng.int(42...56), to: max(arrest, date)) ?? date
        let daysAgo = cal.dateComponents([.day], from: incident, to: ready).day ?? 30
        guard var c = generateCase(date: ready, rng: &rng, excluding: &used, storySlot: false, categories: categories,
                                   allowMurder: false, announce: false, generic: generic, incidentDaysAgo: daysAgo, arrestOn: arrest) else { return nil }
        c.sessionDate = cal.startOfDay(for: date)
        return c
    }

    /// A signed warrant is executed a day or so later; the arrest comes then, and the case lands on the waiting list.
    private func arrestOnWarrant(_ c: CourtCase, note: String, rng: inout SeededRNG) {
        let cal = CourtCalendar.calendar
        let impairedStop = c.charges.first.map { CaseOrigin.roadsideLaws.contains($0.law.id) } ?? false
        var warrantAt = currentDate
        if let facts = c.investigation?.facts {
            if impairedStop {
                // The stop and the arrest come first, within the hour; the warrant (a blood draw, or a search of the impounded vehicle) is signed after.
                var trng = SeededRNG(seed: c.seed ^ 0xB10_0D)
                let day = cal.startOfDay(for: facts.incident)
                let stopMinutes = min(facts.time.flatMap { Clock.minutes($0) } ?? trng.int(60...180), 21 * 60)
                let stop = cal.date(byAdding: .minute, value: stopMinutes, to: day) ?? day
                let arrestTime = cal.date(byAdding: .minute, value: trng.int(18...40), to: stop) ?? stop
                warrantAt = cal.date(byAdding: .minute, value: trng.int(30...80), to: arrestTime) ?? arrestTime
                log(.crime, c, on: stop, InvestigationArc.openingLine(for: c, agency: facts.agency, town: facts.town))
                log(.arrest, c, on: arrestTime, "Arrested by the \(facts.agency) in \(facts.town) for \(chargeList(c)).")
            } else {
                log(.crime, c, on: facts.incident, InvestigationArc.openingLine(for: c, agency: facts.agency, town: facts.town))
                log(.investigation, c, on: facts.incident, InvestigationArc.investigationLine(for: c, agency: facts.agency))
            }
        }
        log(.warrant, c, on: warrantAt, note.contains("another judge") ? "You denied the first search warrant; another judge signed a second one."
                                                                       : "Search warrant signed by Judge \(lastName(judgeName ?? "")).")
        guard let facts = c.investigation?.facts else {
            awaitCase(c, note: note, on: currentDate)
            return
        }
        // The arrest follows the warrant, never comes before it.
        let earliest = impairedStop ? cal.startOfDay(for: currentDate)
            : (cal.date(byAdding: .day, value: rng.int(1...3), to: cal.startOfDay(for: currentDate)) ?? currentDate)
        let arrest = max(cal.startOfDay(for: facts.arrest), earliest)
        let ready = cal.date(byAdding: .day, value: rng.int(49...63), to: arrest) ?? arrest
        investigations.append(OpenInvestigation(courtCase: c, incident: cal.startOfDay(for: facts.incident), arrest: arrest,
                                                town: facts.town, offense: InvestigationArc.subject(c), ready: ready, note: note))
    }

    /// The morning paper: what the court did yesterday, and the life of the county.
    private func publishDailyPaper(on date: Date, rng: inout SeededRNG) {
        guard let county, let judgeName else { return }
        let cal = CourtCalendar.calendar
        let snapshot = DailyNews.Snapshot(
            date: date, county: county, judge: lastName(judgeName), awaiting: awaiting.count,
            jailedWaiting: awaiting.filter { $0.courtCase?.background?.isJailed == true }.count,
            oldestWait: awaiting.map { cal.dateComponents([.day], from: $0.since, to: date).day ?? 0 }.max() ?? 0,
            trialsHeard: trialsHeard, leaveLeft: leaveLeft, recentHeadlines: Set(news.prefix(700).map(\.headline)))
        for item in DailyNews.items(snapshot, happenings: happenings, rng: &rng) { post(item) }
        happenings = []
    }

    /// The end of a court week: the week in review, the new week's number, and the holidays ahead.
    private func closeWeek(endingBefore start: Date) {
        let cal = CourtCalendar.calendar
        let monday = CourtCalendar.monday(onOrBefore: cal.date(byAdding: .day, value: -1, to: start) ?? start)
        let sat = (0..<5).contains { offset in schedule.sits(on: cal.date(byAdding: .day, value: offset, to: monday) ?? monday) }
        if sat {
            // The week's number is its place on the calendar since the career began, so a week away doesn't shift it.
            let days = cal.dateComponents([.day], from: CourtCalendar.monday(onOrBefore: careerStart), to: monday).day ?? 0
            let number = max(1, days / 7 + 1)
            post(NewsItem(date: sessionFriday(for: monday), kind: .community, headline: "Week \(number) in review",
                          body: weekInReview(monday: monday, week: number)))
            weekNumber = number + 1
        }
        weekTally = CourtDay.Tally()
        announceHolidays(weekOf: start)
    }

    /// Notice of the days the courthouse is closed in the week court opens.
    private func announceHolidays(weekOf start: Date) {
        for (date, name) in CourtCalendar.holidays(inWeekOf: CourtCalendar.monday(onOrBefore: start)) {
            post(NewsItem(date: start, kind: .community, headline: "Courthouse closed \(date.formatted(.dateTime.weekday(.wide))) for \(name)",
                          body: "The \(county?.courthouse ?? "courthouse") will be closed \(SentenceFormat.shortDate(date)) for \(name), a state court holiday. Matters set that day are heard the next day court is in session.",
                          prominence: 0))
        }
    }

    /// A short account of a court week, from the record.
    private func weekInReview(monday: Date, week: Int) -> String {
        let cal = CourtCalendar.calendar
        let end = cal.date(byAdding: .day, value: 7, to: monday) ?? monday
        let inWeek = history.filter { $0.date >= monday && $0.date < end }
        let trials = inWeek.filter { $0.resolvedKind == "trial" }.count
        let hearings = inWeek.filter { $0.resolvedKind == "hearing" }.count
        let calls = inWeek.filter { $0.resolvedKind == "calendar" }.count
        let continued = inWeek.filter { $0.resolvedKind == "continuance" }.count
        let tally = weekTally
        var parts: [String] = ["\(trials) trial\(trials == 1 ? "" : "s")"]
        if hearings > 0 { parts.append("\(hearings) violation hearing\(hearings == 1 ? "" : "s")") }
        if calls > 0 { parts.append("\(calls) calendar call\(calls == 1 ? "" : "s")") }
        var text = "Week \(week) on the bench (\(SentenceFormat.shortDate(monday)) – \(SentenceFormat.shortDate(sessionFriday(for: monday)))): " + parts.joined(separator: ", ") + "."
        var verdicts: [String] = []
        if tally.convictions > 0 { verdicts.append("\(tally.convictions) conviction\(tally.convictions == 1 ? "" : "s")") }
        if tally.withoutConviction > 0 { verdicts.append("\(tally.withoutConviction) ended without a conviction") }
        if tally.active > 0 { verdicts.append("\(tally.active) active prison sentence\(tally.active == 1 ? "" : "s")") }
        if !verdicts.isEmpty { text += " " + verdicts.joined(separator: ", ").capitalizedFirst + "." }
        if continued > 0 { text += " \(continued) matter\(continued == 1 ? " was" : "s were") continued." }
        if !awaiting.isEmpty { text += " \(awaiting.count) case\(awaiting.count == 1 ? " is" : "s are") waiting for a trial date." }
        return text
    }

    // MARK: Time off

    /// The day the judge would be back after booking off the next `weeks` weeks.
    func leaveReturnDate(weeks: Int) -> Date {
        let cal = CourtCalendar.calendar
        let monday = CourtCalendar.monday(onOrBefore: nextCourtDate)
        let back = cal.date(byAdding: .day, value: 7 * max(1, weeks), to: monday) ?? monday
        return nextSittingDay(onOrAfter: back)
    }

    /// The last day court sits this week.
    var lastCourtDayThisWeek: Date {
        let monday = CourtCalendar.monday(onOrBefore: today?.date ?? currentDate)
        let days = (0..<5).compactMap { CourtCalendar.calendar.date(byAdding: .day, value: $0, to: monday) }.filter { schedule.sits(on: $0) }
        return days.last ?? monday
    }

    /// Books the next `weeks` weeks off and adjourns. The world keeps moving while the judge is away.
    func takeLeave(weeks: Int) {
        guard let day = today else { return }
        let cal = CourtCalendar.calendar
        let start = cal.date(byAdding: .day, value: 1, to: day.date) ?? day.date
        let end = cal.date(byAdding: .day, value: -1, to: leaveReturnDate(weeks: weeks)) ?? start
        bookTimeOff(from: start, to: end)
        adjourn()
    }

    /// Starts following each appeal taken today, and puts any oral argument on the calendar. Returns the events
    /// tagged with the appeal they decide, ready to schedule.
    private func trackAppeals(_ events: [PendingEvent], docket: String, caption: String, personID: UUID, appellant: String, plea: Bool,
                              grounds: [String] = [], groundErrors: [Bool] = []) -> [PendingEvent] {
        var rng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(docket) ^ UInt64(appeals.count))
        let decisions = events.filter { $0.news.kind == .appeal && $0.news.docket == docket && !Appeals.isFollowUp($0) }
        guard let first = decisions.min(by: { $0.due < $1.due }) else { return events }
        let headline = first.news.headline
        let issue: String
        let byState = headline.contains("reinstates") || (first.news.body.contains("On appeal by the State"))
        if headline.contains("reinstates") {
            issue = "Whether the trial court erred in dismissing the charges for a speedy-trial violation"
        } else if docket.hasSuffix("(PV)") {
            issue = "Whether the court had authority to sanction the probationer as it did"
        } else if first.effect == .resentence || headline.contains("vacates sentence") || first.news.body.contains("remanded for resentencing") {
            issue = "Whether the sentence is authorized by North Carolina law"
        } else if plea {
            issue = "Sentencing issues following a plea (G.S. 15A-1444)"
        } else {
            issue = "The sufficiency of the evidence and the trial court's rulings on motions and objections"
        }
        var tracker = Appeals.tracker(for: first, caption: caption, personID: personID, filed: currentDate,
                                      appellant: byState ? "the State" : appellant, issue: issue, rng: &rng)
        tracker.docket = docket
        tracker.grounds = grounds.isEmpty ? nil : grounds
        tracker.groundErrors = groundErrors.isEmpty ? nil : groundErrors
        appeals.insert(tracker, at: 0)
        // The judgment appealed from was just entered.
        if let index = history.firstIndex(where: { $0.docket == docket && $0.resolvedKind != "continuance" }) {
            history[index].appealID = tracker.id
        }
        if let argument = tracker.argument {
            pending.append(PendingEvent(due: argument,
                                        news: NewsItem(date: argument, kind: .community,
                                                       headline: "Court of Appeals hears argument in \(caption)",
                                                       body: "A three-judge panel of the North Carolina Court of Appeals heard oral argument in Raleigh in the appeal from Judge \(lastName(judgeName ?? ""))'s judgment in \(caption). The issue: \(issue.prefix(1).lowercased() + issue.dropFirst()). A written opinion typically follows within a few months.",
                                                       docket: docket)))
        }
        // The decision and any word on a retrial belong to this appeal.
        return events.map { event in
            var event = event
            if event.news.kind == .appeal && event.news.docket == docket { event.appealID = tracker.id }
            return event
        }
    }

    /// Appeals taken before the tracker existed still have pending decisions; give each one a tracker.
    private func backfillAppeals() {
        var added = false
        for event in pending where event.news.kind == .appeal && !Appeals.isFollowUp(event) {
            guard let docket = event.news.docket, event.appealID == nil, !appeals.contains(where: { $0.docket == docket }) else { continue }
            let record = history.first { $0.docket == docket && $0.resolvedKind != "continuance" }
            let filed = record?.date ?? currentDate
            var rng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(docket))
            let byState = event.news.headline.contains("reinstates") || event.news.body.contains("On appeal by the State")
            let issue: String
            if event.news.headline.contains("reinstates") {
                issue = "Whether the trial court erred in dismissing the charges for a speedy-trial violation"
            } else if docket.hasSuffix("(PV)") {
                issue = "Whether the court had authority to sanction the probationer as it did"
            } else if event.effect == .resentence || event.news.body.contains("remanded for resentencing") {
                issue = "Whether the sentence is authorized by North Carolina law"
            } else {
                issue = "The sufficiency of the evidence and the trial court's rulings"
            }
            let tracker = Appeals.tracker(for: event, caption: record?.caption ?? "State v. \(docket)",
                                          personID: event.personID ?? record?.defendantID ?? UUID(), filed: filed,
                                          appellant: byState ? "the State" : "the defendant", issue: issue, rng: &rng)
            appeals.append(tracker)
            added = true
        }
        if added {
            appeals.sort { ($0.isPending ? 0 : 1, $1.filed) < ($1.isPending ? 0 : 1, $0.filed) }
            save()
        }
    }

    func clearDigest() {
        digest = []
        save()
    }

    func clearFreshAppeals() {
        freshAppeals = []
        save()
    }

    /// A probationer sentenced elsewhere whose supervision was transferred to this county.
    private func makeOutsideHearing(date: Date, rng: inout SeededRNG) -> ViolationHearing? {
        guard let county else { return nil }
        var used = namesInPlay()
        let name = NameBank.person(using: &rng, excluding: &used)
        namesIssued.insert(name)
        let age = rng.int(20...58)
        let year = CourtCalendar.calendar.component(.year, from: date)
        let seed = rng.pick(GenericPools.priorSeeds)
        var priors: [PriorConviction] = []
        // Adult convictions only: none before age 18.
        let earliest = max(2, min(12, age - 18))
        for _ in 0..<rng.int(0...3) {
            let p = rng.pick(GenericPools.priorSeeds)
            priors.append(PriorConviction(offense: p.offense, ncClass: p.ncClass, year: year - rng.int(2...earliest),
                                          county: rng.pick(GenericPools.otherCounties), sentence: rng.pick(p.sentences)))
        }
        let otherCounty = rng.pick(GenericPools.otherCounties)
        let felony = seed.ncClass.isFelony
        let months = felony ? rng.int(6...20) : rng.int(1...4)
        // Probation began some months ago and runs its full length from then.
        let served = rng.int(4...12)
        let left = felony ? rng.int(6...20) : rng.int(6...12)
        let sentenced = CourtCalendar.calendar.date(byAdding: .month, value: -served, to: date) ?? date
        let sentencedYear = CourtCalendar.calendar.component(.year, from: sentenced)
        let docket = String(format: "%02d %@ %06d", sentencedYear % 100, felony ? "CRS" : "CR", rng.int(1_000...90_000))
        let judge = "Judge " + (NameBank.person(using: &rng, excluding: &used).components(separatedBy: " ").last ?? "Ward")
        priors.append(PriorConviction(offense: seed.offense, ncClass: seed.ncClass, year: sentencedYear, county: otherCounty,
                                      sentence: felony ? "\(months) months suspended, \(served + left) months probation" : "\(months * 30) days suspended, \(served + left) months probation",
                                      docket: docket))
        let term = ProbationTerm(docket: docket, offense: seed.offense, isFelony: felony,
                                 suspendedSentence: felony ? "\(months)–\(StructuredSentencing.maximum(forMinimum: months, cls: seed.ncClass)) months" : "\(months * 30) days",
                                 activeMonths: months,
                                 ends: CourtCalendar.calendar.date(byAdding: .month, value: left, to: date) ?? date,
                                 imposedInThisCourt: false, supervised: true,
                                 conditions: rng.chance(0.5) ? ["Obtain a substance abuse assessment and complete recommended treatment."] : [],
                                 monthlyObligation: rng.int(1...4) * 40, violationRisk: 0.25, crvCount: rng.chance(0.2) ? 1 : 0,
                                 treatmentNeed: rng.chance(0.5) ? .substance : TreatmentNeed.none,
                                 origin: "Sentenced by \(judge) in \(otherCounty); supervision transferred to \(county.name) when the probationer moved here.")
        let person = PersonRecord(id: UUID(), name: name, birthYear: year - age, occupation: NameBank.occupation(age: age, using: &rng).capitalizedFirst,
                                  background: "Moved to \(rng.pick(county.towns)) after being placed on probation in \(otherCounty).", priors: priors,
                                  status: .probation, probation: term, propensity: rng.chance(0.5) ? 0.35 : 0.2)
        people.append(person)
        return ViolationHearings.make(person: person, county: county, date: date, seed: rng.next())
    }

    /// Builds the docket for one court day: what was set for it, and on the first day the judge sits each week,
    /// the administrative calendar call.
    private func buildDay(_ date: Date, kind: CourtDay.Kind, sessionDay: Int) -> CourtDay {
        var rng = SeededRNG(seed: seedBase &+ UInt64(abs(Int(date.timeIntervalSince1970)) / 60) &* 0x2545_F491)
        let cal = CourtCalendar.calendar
        let dayStart = cal.startOfDay(for: date)
        var entries: [DocketEntry] = []

        // Everything set for today, or for a day the court didn't sit.
        let due = scheduled.filter { cal.startOfDay(for: $0.date) <= dayStart }
        scheduled.removeAll { cal.startOfDay(for: $0.date) <= dayStart }
        for item in due {
            var entry = item.entry
            if case .hearing(var h) = entry.matter {
                // A continued hearing is heard, and any confinement runs, from the day it is actually held.
                h.date = date
                if let person = person(h.personID) {
                    h.personAge = person.age(on: date)
                    if let current = person.probation { h.probation = current }
                }
                entry.matter = .hearing(h)
            }
            if case .trial(var c) = entry.matter {
                creditJailTime(&c, through: date)
                // A trial the court itself couldn't reach costs neither side anything.
                if entry.carriedOver != true { applyDelayCosts(&c, entry: &entry, rng: &rng) }
                // On the calendar now; a later continuance is an ordinary one.
                entry.carriedOver = nil
                c.sessionDate = date
                refreshDefendant(&c)
                if let requests = entry.requests, !requests.isEmpty {
                    let added = SupplementalEvidence.gather(for: &c, requests: requests, days: entry.requestDays, rng: &rng)
                    entry.note = (entry.note ?? "") + (added.isEmpty ? "" : " Follow-up results: " + added.joined(separator: "; ") + ".")
                    entry.requests = nil
                    entry.requestDays = nil
                }
                entry.matter = .trial(c)
            }
            entries.append(entry)
        }

        // Anyone already on a calendar, or waiting for a date, isn't given a second matter.
        var usedPeople = peopleInPlay(plus: entries)

        if kind != .specialSetting && isFirstSittingDayOfWeek(date) {
            // The week's administrative calendar call opens the first day the judge sits.
            if let county {
                var call = CalendarCalls.make(county: county, date: date, docketSequence: docketSequence, people: people,
                                              excluding: usedPeople, seed: rng.next(), takenNames: namesInPlay(plus: entries))
                call.matters.forEach { namesIssued.insert($0.personName) }
                docketSequence += 200
                // Leave room on the calendar for the new arrest, a relief motion, and most weeks a warrant and an arraignment.
                // Fewer new matters while the new judge's courtroom is still filling up.
                let wantsWarrant = rng.chance(0.7 * max(0.3, caseloadRamp) * intakeFactor)
                // Defendants who had their first appearance come back to be arraigned or to plead.
                let dueArraignments = arraignQueue.filter { cal.startOfDay(for: $0.due) <= cal.startOfDay(for: date) }
                    .sorted { $0.due < $1.due }
                let reserved = 1 + (reliefQueue.isEmpty ? 0 : 1) + (wantsWarrant ? 1 : 0) + min(3, dueArraignments.count)
                let room = max(1, calendarCap - reserved)
                if call.matters.count > room {
                    // Probation matters stay (the person is waiting on them); the overflow of the rest goes to another session.
                    let probation: Set<CalendarMatter.Kind> = [.earlyTermination, .pvAdmission]
                    let kept = call.matters.filter { probation.contains($0.kind) }
                    let others = call.matters.filter { !probation.contains($0.kind) }
                    call.matters = kept + Array(others.prefix(max(0, room - kept.count)))
                }
                call.matters.forEach { usedPeople.insert($0.personID) }
                if let relief = reliefQueue.first { usedPeople.insert(relief.personID) }
                // Pleas, continuance motions, failures to appear, and capacity motions are about real cases:
                // what the court orders puts each one on an actual calendar.
                var claimed = Set<UUID>()
                var unbound: [UUID] = []
                var priorContinuances: [UUID: Int] = [:]
                for index in call.matters.indices
                where [.quickPlea, .continuance, .failureToAppear, .capacity, .bondModification].contains(call.matters[index].kind) {
                    let kind = call.matters[index].kind
                    if kind == .quickPlea {
                        // A plea offered at the calendar call is a short matter; no written story is spent on it.
                        if let c = generateCase(date: date, rng: &rng, excluding: &usedPeople, storySlot: false, allowMurder: false,
                                                announce: false, generic: true) {
                            call.matters[index] = CalendarCalls.bind(call.matters[index], to: c)
                        }
                        continue
                    }
                    // Motions, missed court dates and bond reviews are about cases already set for trial in this court,
                    // so they feed the trials you hear rather than adding new ones.
                    // A missed court date is about a case called at this calendar: one waiting for a trial date, or one
                    // set for trial in the next two weeks, never a trial months away. Someone charged with murder is
                    // held, not out on bond.
                    let soon = cal.date(byAdding: .day, value: 14, to: date) ?? date
                    let pool = scheduled.filter { $0.entry.resume == nil && (kind != .failureToAppear || $0.date <= soon) }.map(\.entry)
                        + awaiting.map(\.entry)
                    let waiting = pool.compactMap { entry -> CourtCase? in
                        guard case .trial(let c) = entry.matter, !claimed.contains(c.id),
                              c.templateKey.hasPrefix("story.") || kind == .capacity else { return nil }
                        // A defense asks to continue a case that has been around a while, and says truthfully which
                        // continuance it would be.
                        if kind == .continuance {
                            let incident = c.investigation?.facts?.incident ?? c.sessionDate
                            guard (cal.dateComponents([.day], from: incident, to: date).day ?? 0) >= 45 else { return nil }
                            priorContinuances[c.id] = entry.continuances
                        }
                        let jailed = c.background?.isJailed ?? false
                        switch kind {
                        // A defendant held without bond asks for a detention review, not a lower bond.
                        // A defendant who just had a bond motion heard doesn't file another for six weeks.
                        case .bondModification:
                            let recent = c.background?.lastBondMotion.map { (cal.dateComponents([.day], from: $0, to: date).day ?? 99) < 42 } ?? false
                            return jailed && !recent && !(c.background?.bondStatus.hasPrefix("Held without bond") ?? false) ? c : nil
                        // A defendant who just missed court isn't called again for the same thing within four weeks.
                        case .failureToAppear:
                            let justMissed = c.background?.missedCourt.map { (cal.dateComponents([.day], from: $0, to: date).day ?? 99) < 28 } ?? false
                            // Someone held on a probation hold is in the jail, not out on bond, so can't miss the call.
                            return jailed || justMissed || Self.isMurder(c) || probationHolds[c.defendant.personID.uuidString] != nil ? nil : c
                        // Only someone with a known mental health need, and never twice for the same case.
                        case .capacity:
                            let need = c.background?.treatmentNeed.mentalHealth ?? false
                            let raised = caseLog.contains { $0.docket == c.docket && $0.text.contains("evaluation") || $0.docket == c.docket && $0.text.contains("screening") }
                            return need && !raised ? c : nil
                        default: return c
                        }
                    }
                    guard var c = waiting.isEmpty ? nil : rng.pick(waiting) else {
                        unbound.append(call.matters[index].id)
                        continue
                    }
                    claimed.insert(c.id)
                    if kind == .bondModification {
                        call.matters[index] = CalendarCalls.bondReductionMatter(for: c, on: date, rng: &rng)
                    } else {
                        if kind == .failureToAppear, var bg = c.background {
                            // Only someone out on bond can fail to appear.
                            bg.onRelease = true
                            // Keep the bond the defendant is actually out on: the doubled bond and the forfeiture follow from it.
                            let kept = bg.bondStatus.isEmpty ? "Out on a secured bond" : bg.bondStatus
                            let priorMiss = bg.missedCourt != nil
                            bg.bondStatus = kept.contains("Did not answer the calendar call") ? kept : (kept.hasSuffix(".") ? kept : kept + ".") + " Did not answer the calendar call."
                            c.background = bg
                            // What each side says has to fit this defendant: the kind of release, an earlier miss, the victim, the
                            // defendant's sex and work. (The placeholder's lines were drawn before a defendant was known.)
                            let lowerKept = kept.lowercased()
                            let secured = lowerKept.contains("secured") && !lowerKept.contains("unsecured")
                            let unsecured = lowerKept.contains("unsecured")
                            let hasTrialDate = scheduled.contains { if case .trial(let t) = $0.entry.matter { return t.id == c.id } else { return false } }
                            let male = NameBank.gender(of: c.defendant.name) == .male
                            let job = c.defendant.occupation.lowercased()
                            func has(_ line: String, _ words: [String]) -> Bool { words.contains { line.lowercased().contains($0) } }
                            let stateLines = Excuses.missedCourtState.filter { line in
                                if !secured && has(line, ["forfeit", "surety"]) { return false }
                                if !secured && !unsecured && has(line, ["bond"]) && !has(line, ["no bond"]) { return false }
                                if has(line, ["second missed"]) && !priorMiss { return false }
                                if has(line, ["witnesses have been subpoenaed"]) && !hasTrialDate { return false }
                                if has(line, ["victim in the courtroom"]) && c.victimName == nil { return false }
                                return true
                            }
                            var ask = Variety.pick(stateLines, rng: &rng)
                            if priorMiss { ask = Variety.pick(["This is the second time the defendant has missed court on this case; the State asks for an order for arrest and a secured bond.",
                                                               "The defendant missed a setting before and was warned. The State asks for an order for arrest.",
                                                               "A repeat miss on the same case: the State asks for an order for arrest and no release without a secured bond."], rng: &rng) }
                            call.matters[index].stateAsk = ask
                            let defenseLines = Excuses.missedCourtDefense.filter { line in
                                if male && has(line, ["pregnan"]) { return false }
                                if has(line, ["drives a truck"]) && !has(job, ["driver", "truck", "haul"]) { return false }
                                if has(line, ["national guard"]) && !has(job, ["guard", "soldier", "military", "army", "veteran"]) { return false }
                                if has(line, ["offshore"]) && !has(job, ["welder", "deckhand", "fisher", "oil", "crew", "offshore", "boat", "captain", "dock", "construction", "mariner"]) { return false }
                                return true
                            }
                            call.matters[index].defenseAsk = Variety.pick(defenseLines, rng: &rng)
                            if !secured, call.matters[index].options.count > 0 {
                                call.matters[index].options[0] = unsecured ? "Issue an order for arrest and double the unsecured bond" : "Issue an order for arrest"
                            }
                        }
                        call.matters[index] = CalendarCalls.bind(call.matters[index], to: c)
                        // Where the case stands on this court's docket, so the motion is plainly about a case the judge has.
                        if kind == .capacity || kind == .continuance {
                            let setOn = scheduled.first { if case .trial(let t) = $0.entry.matter { return t.id == c.id } else { return false } }?.date
                            let since = awaiting.first { $0.courtCase?.id == c.id }?.since
                            let held = c.background?.isJailed == true ? " · in jail" : " · out on release"
                            if let setOn {
                                call.matters[index].summary += " Your docket: trial \(SentenceFormat.shortDate(setOn))" + held + "."
                            } else if let since {
                                call.matters[index].summary += " Your docket: awaiting a date since \(SentenceFormat.shortDate(since))" + held + "."
                            }
                        }
                        if kind == .capacity {
                            call.matters[index].defenseAsk = Variety.pick(Excuses.capacityDefense + [
                                "Client hears voices and can't follow what's happening.", "Client stopped taking medication in jail.",
                                "Client can't recall the charge from one day to the next.", "A recent head injury; client is confused.",
                                "Client thinks the trial is about something else entirely.", "Client won't speak to counsel at all.", "Client believes the case is part of a plot and won't discuss the facts.", "Client can't explain what a plea is after several meetings.", "A jail psychiatrist wrote that the client is not oriented to time.", "Client has a brain injury and can't hold a conversation for long.", "Client's family says dementia began last year.", "Client refuses to speak with counsel and calls the lawyer a government agent.", "Client has an intellectual disability and does not understand guilty and not guilty."], rng: &rng)
                        }
                        if kind == .continuance {
                            let grantRate = memory.continuanceGrantRate()
                            var defenseReason = continuanceReason(for: c, before: priorContinuances[c.id] ?? 0, rng: &rng)
                            if let grantRate, grantRate <= 0.3, !LawyerStyle.of(c.defenseAttorney, prosecutor: false).isStretched {
                                defenseReason = "Knows this court seldom grants delays. " + defenseReason
                            }
                            call.matters[index].defenseAsk = defenseReason
                            let stateLine = CalendarCalls.stateResponse(to: defenseReason, for: c, recent: recentStateObjections, grantRate: grantRate, rng: &rng)
                            call.matters[index].stateAsk = stateLine
                            recentStateObjections.append(stateLine)
                            if recentStateObjections.count > 12 { recentStateObjections.removeFirst() }
                            let ordinals = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth"]
                            let nth = ordinals[min(priorContinuances[c.id] ?? 0, ordinals.count - 1)]
                            for word in ordinals where word != nth {
                                call.matters[index].summary = call.matters[index].summary
                                    .replacingOccurrences(of: "be the \(word) continuance", with: "be the \(nth) continuance")
                            }
                        }
                        if kind == .failureToAppear {
                            let set = scheduled.first { if case .trial(let t) = $0.entry.matter { return t.id == c.id } else { return false } }
                            call.matters[index].summary += set.map { " Trial is still set for \(SentenceFormat.shortDate($0.date))." }
                                ?? " The case has no trial date yet; it was on today's calendar for setting."
                        }
                    }
                }
                // A motion with no case waiting for it isn't on the calendar this week.
                call.matters.removeAll { unbound.contains($0.id) }
                // New cases come in when the trial calendar has room for them.
                let roomForNew = trialsInPipeline < pipelineTarget
                // Arraignments and pleas: only defendants already arrested and brought before the court. A written case
                // is arraigned and set for trial; any other case is resolved by a plea. Any left over wait for next week.
                let arraignRoom = max(1, calendarCap - call.matters.count - (reliefQueue.isEmpty ? 0 : 1) - (wantsWarrant ? 1 : 0))
                for item in dueArraignments.prefix(min(4, arraignRoom)) {
                    var c = item.courtCase
                    // Jail time keeps counting while the defendant waits.
                    if var bg = c.background, bg.isJailed {
                        let since = cal.dateComponents([.day], from: cal.startOfDay(for: c.sessionDate), to: cal.startOfDay(for: date)).day ?? 0
                        let before = bg.custodyDays
                        bg.custodyDays = max(1, before + max(0, since))
                        bg.bondStatus = bg.bondStatus.replacingOccurrences(of: "for \(before) day\(before == 1 ? "" : "s")",
                                                                           with: "for \(bg.custodyDays) day\(bg.custodyDays == 1 ? "" : "s")")
                        c.background = bg
                        c.sessionDate = cal.startOfDay(for: date)
                    }
                    // Some defendants in written cases plead instead: a bargain the judge accepts or rejects. A plea the
                    // judge accepts frees that story to be told again, with new people and perhaps another telling.
                    let smallCase = !(c.charges.first?.law.ncClass?.isFelony ?? true)
                    let offersPlea = c.templateKey.hasPrefix("story.") && pleaFits(c) && rng.chance(smallCase ? 0.6 : 0.28)
                    // A case the State can't support gets a motion to dismiss, not a plea.
                    let weakCase = CaseSoundness.of(c) == .weak && rng.chance(0.75)
                    var matter = weakCase ? CalendarCalls.dismissalMatter(for: c)
                        : (c.templateKey.hasPrefix("story.") && !offersPlea ? CalendarCalls.arraignmentMatter(for: c) : CalendarCalls.pleaMatter(for: c))
                    if matter.kind == .quickPlea, let status = c.background?.bondStatus { matter.summary += " " + status }
                    if matter.kind == .quickPlea, let law = c.charges.first?.law, let record = sentencingHistory(for: law) { matter.summary += " " + record }
                    call.matters.append(matter)
                    usedPeople.insert(c.defendant.personID)
                    arraignQueue.removeAll { $0.id == item.id }
                }
                // Motions for appropriate relief in cases tried here come back to this judge.
                if !reliefQueue.isEmpty, let judgeName {
                    let relief = reliefQueue.removeFirst()
                    call.matters.insert(CalendarCalls.reliefMatter(relief, judgeLast: lastName(judgeName)), at: 0)
                }
                // Most weeks an officer brings a search warrant application.
                if wantsWarrant && roomForNew {
                    let kind = rng.pick([WarrantApplication.Kind.residenceDrugs, .storageStolen, .phoneRecords, .bloodDraw, .bankRecords, .digitalAccounts, .dnaSample, .residenceWeapons, .vehicleSearch, .medicalRecords])
                    // Nobody is arrested yet: the crime is under investigation, and the warrant, if signed, is executed in a day or three.
                    // A blood-draw warrant is sought within hours of the stop: the driver is already under arrest, the same day.
                    let execution = kind == .bloodDraw ? date : (cal.date(byAdding: .day, value: rng.int(1...3), to: date) ?? date)
                    // A blood-draw warrant belongs to a drunk-driving case, so draw until the main charge is one.
                    var made: CourtCase?
                    for _ in 0..<(kind == .bloodDraw ? 8 : 1) {
                        let candidate = freshCase(on: date, arrest: execution, incidentBefore: kind == .bloodDraw ? 0...0 : 5...30, categories: kind.categories, rng: &rng, excluding: &usedPeople)
                        if kind != .bloodDraw || candidate?.charges.first.map({ CaseOrigin.impairedLaws.contains($0.law.id) }) == true { made = candidate; break }
                    }
                    if var c = made, SearchWarrants.warrantFits(c, kind: kind) {
                        // Not arrested yet. Whether the defendant will be held or bonded out after the arrest is kept
                        // in onRelease until then.
                        if var bg = c.background {
                            bg.onRelease = bg.custodyDays == 0
                            bg.custodyDays = 0
                            bg.bondStatus = "Not yet arrested."
                            c.background = bg
                        }
                        let w = SearchWarrants.application(for: c, date: date, kind: kind, rng: &rng)
                        call.matters.insert(CalendarCalls.warrantMatter(w, for: c), at: min(1, call.matters.count))
                    }
                }
                // Petitions: an expunction, a bonding company's motion, a driving privilege after a DWI.
                call.matters += petitionMatters(on: date, excluding: usedPeople, rng: &rng)
                call.matters += treatmentCourtMatters(on: date, excluding: usedPeople, rng: &rng)
                let onThisCall = Set(call.matters.map(\.personID) + call.matters.compactMap { $0.pendingCase?.defendant.personID })
                // Every pending defendant is "in play"; only the ones already on this calendar are off limits.
                if let m = counselWithdrawal(on: date, excluding: onThisCall, rng: &rng) { call.matters.append(m) }
                call.matters.forEach { usedPeople.insert($0.personID) }
                HolidayAsks.apply(&call)
                if !call.matters.isEmpty { entries.insert(DocketEntry(matter: .calendar(call)), at: 0) }
            }
        }

        // First appearances: anyone arrested and held since the last court day gets a bond hearing, a separate short
        // session from the week's calendar call. Most weeks there's also a fresh arrest the paper didn't follow.
        if kind != .specialSetting {
            let cal = CourtCalendar.calendar
            var bondCall = CalendarCall(date: date, matters: [], bondSession: true)
            for item in bondQueue {
                var c = item.courtCase
                let days = max(1, cal.dateComponents([.day], from: cal.startOfDay(for: item.arrest), to: cal.startOfDay(for: date)).day ?? 1)
                if var bg = c.background {
                    bg.custodyDays = days
                    bg.bondStatus = "Held since the arrest on \(SentenceFormat.shortDate(item.arrest)) pending this bond hearing; in custody for \(days) day\(days == 1 ? "" : "s")."
                    c.background = bg
                }
                var matter = CalendarCalls.bondMatter(for: c, rng: &rng)
                matter.summary = matter.summary.replacingOccurrences(of: "arrested this week", with: "arrested on \(SentenceFormat.shortDate(item.arrest))")
                // How the arrest came about is in the case timeline; the card says only what's being decided.
                if let note = item.note, note.contains("order for arrest"), !matter.summary.hasPrefix("Back on your order") {
                    matter.summary = "Back on your order for arrest. " + matter.summary
                }
                bondCall.matters.append(matter)
                usedPeople.insert(c.defendant.personID)
            }
            bondQueue = []
            // Reviews of conditions of release the judge ordered from the jail roster.
            if !bondReviews.isEmpty {
                let pending = scheduled.map(\.entry) + awaiting.map(\.entry)
                for id in bondReviews {
                    // A defendant at the hospital can have conditions of release reviewed too.
                    let atHospital = heldCases.first { $0.atHospital && $0.courtCase.id == id }?.courtCase
                    // Anyone the jail roster lists can have a review set: waiting to plead, on a calendar, or on a screening hold, as well as on the trial docket.
                    guard let c = heldForTrial().first(where: { $0.id == id }) ?? pending.compactMap({ entry -> CourtCase? in
                        if case .trial(let t) = entry.matter, t.id == id { return t } else { return nil }
                    }).first ?? atHospital, c.background?.isJailed == true,
                          !bondCall.matters.contains(where: { $0.personID == c.defendant.personID }) else { continue }
                    bondCall.matters.append(CalendarCalls.bondReductionMatter(for: c, on: date, courtOrdered: true, rng: &rng))
                    usedPeople.insert(c.defendant.personID)
                }
                bondReviews = []
            }
            for matter in showCauseQueue where !usedPeople.contains(matter.personID) {
                bondCall.matters.append(matter)
                usedPeople.insert(matter.personID)
            }
            showCauseQueue.removeAll { m in bondCall.matters.contains { $0.id == m.id } }
            if !bondCall.matters.isEmpty {
                HolidayAsks.apply(&bondCall)
                entries.insert(DocketEntry(matter: .calendar(bondCall)), at: 0)
            }
        }
        return CourtDay(date: date, clock: CourtCalendar.opening(on: date, minutesAfterMidnight: openingMinutes),
                        kind: kind, entries: entries, sessionDay: sessionDay)
    }

    /// Names of people who are defendants somewhere in the county right now: on a docket, in a queue, or on record.
    func defendantNamesInPlay() -> Set<String> {
        var names = Set(people.map(\.name))
        arraignQueue.forEach { names.insert($0.courtCase.defendant.name) }
        bondQueue.forEach { names.insert($0.courtCase.defendant.name) }
        investigations.forEach { names.insert($0.courtCase.defendant.name) }
        heldCases.forEach { names.insert($0.courtCase.defendant.name) }
        for entry in (today?.entries ?? []) + scheduled.map(\.entry) + awaiting.map(\.entry) {
            switch entry.matter {
            case .trial(let c): names.insert(c.defendant.name)
            case .hearing(let h): names.insert(h.personName)
            case .calendar(let call):
                for m in call.matters {
                    names.insert(m.personName)
                    if let c = m.pendingCase { names.insert(c.defendant.name) }
                }
            }
        }
        return names
    }

    /// Everyone with a matter on a calendar or waiting for a trial date.
    /// Every name already given to someone in this county: no new person ever gets one of them. Shared last names
    /// or first names are fine; two different people never have the same full name.
    func namesInPlay(plus extra: [DocketEntry] = []) -> Set<String> {
        var names = Set(people.map(\.name)).union(residents.map(\.name)).union(living.owners.values).union(officerRecords.keys)
        if let county { names.formUnion(Gazetteer.regulars(for: county).values) }
        func add(_ c: CourtCase) {
            names.insert(c.defendant.name)
            if let v = c.victimName { names.insert(v) }
            c.witnesses.forEach { names.insert($0.name) }
        }
        arraignQueue.forEach { add($0.courtCase) }
        bondQueue.forEach { add($0.courtCase) }
        for entry in extra + (today?.entries ?? []) + scheduled.map(\.entry) + awaiting.map(\.entry) {
            switch entry.matter {
            case .trial(let c): add(c)
            case .hearing(let h): names.insert(h.personName)
            case .calendar(let call):
                for m in call.matters {
                    names.insert(m.personName)
                    if let c = m.pendingCase { add(c) }
                }
            }
        }
        investigations.forEach { add($0.courtCase) }
        bondQueue.forEach { add($0.courtCase) }
        heldCases.forEach { add($0.courtCase) }
        // Someone wanted on an order for arrest is still that person: no new defendant takes the name.
        for order in arrestOrders where !order.served { names.insert(order.personName); if let held = order.heldCase { add(held) } }
        retrials.forEach { add($0) }
        if let call = currentCalendar { for m in call.matters { names.insert(m.personName); if let c = m.pendingCase { add(c) } } }
        return names.union(namesIssued)
    }

    private func peopleInPlay(plus extra: [DocketEntry] = []) -> Set<UUID> {
        var used = Set<UUID>()
        for entry in extra + (today?.entries ?? []) + scheduled.map(\.entry) + awaiting.map(\.entry) {
            switch entry.matter {
            case .trial(let c): used.insert(c.defendant.personID)
            case .hearing(let h): used.insert(h.personID)
            case .calendar(let call): call.matters.forEach { used.insert($0.personID) }
            }
        }
        investigations.forEach { used.insert($0.courtCase.defendant.personID) }
        bondQueue.forEach { used.insert($0.courtCase.defendant.personID) }
        arraignQueue.forEach { used.insert($0.courtCase.defendant.personID) }
        heldCases.forEach { used.insert($0.courtCase.defendant.personID) }
        return used
    }

    /// The first day of its week the judge sits.
    private func isFirstSittingDayOfWeek(_ date: Date) -> Bool {
        guard schedule.sits(on: date) else { return false }
        let cal = CourtCalendar.calendar
        var day = CourtCalendar.monday(onOrBefore: date)
        while day < cal.startOfDay(for: date) {
            if schedule.sits(on: day) { return false }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? date
        }
        return true
    }

    // MARK: The judge's calendar

    /// Trials on a calendar or waiting for a date.
    var trialsInPipeline: Int {
        awaiting.count + investigations.count + bondQueue.count + scheduled.filter { if case .trial = $0.entry.matter { return true } else { return false } }.count
    }

    /// How many trials the court keeps in the pipeline: about two weeks of the judge's own schedule.
    /// A new judge's courtroom starts quiet and fills over the first couple of months: a quarter of the full
    /// caseload the first week, rising each week to all of it by week ten.
    var caseloadRamp: Double { min(1, 0.3 + Double(calendarWeekNumber - 1) * 0.1) }

    var pipelineTarget: Int { max(3, Int((Double(max(6, 3 * schedule.weeklyTrials + 3)) * caseloadRamp * caseloadPressure).rounded())) }

    /// The share of new cases the judge has asked for.
    var intakeFactor: Double { (schedule.intake ?? .full).factor }

    /// Asks the chief judge to send more or fewer new cases.
    func setIntake(_ level: CourtSchedule.Intake) {
        guard level != (schedule.intake ?? .full), let judgeName else { return }
        let before = schedule.intake ?? .full
        schedule.intake = level
        let fewer = level.factor < before.factor
        post(NewsItem(date: currentDate, kind: .community,
                      headline: fewer ? "Judge \(lastName(judgeName)) asks for fewer new cases" : "Judge \(lastName(judgeName)) takes on more new cases",
                      body: fewer
                        ? "Citing \(trialsInPipeline) trials already waiting, Judge \(lastName(judgeName)) asked the chief judge to send " + (level == .closed ? "no new cases for now" : "fewer new felony cases") + ". Visiting judges will pick up the rest."
                        : "Judge \(lastName(judgeName)) told the chief judge the court can take " + (level == .full ? "its full share of new cases again." : "more new cases."),
                      prominence: 1, section: "Courts"))
        save()
    }

    /// Past the first months, arrests don't wait on the court: the county sends more cases than one judge can hear, a
    /// little more each month, until the docket is truly backed up (about double after a year).
    var caseloadPressure: Double { min(2.2, 1 + Double(max(0, calendarWeekNumber - 10)) * 0.025) }

    /// Trials and hearings set for a day, today's docket included.
    func counts(on date: Date) -> (trials: Int, hearings: Int) {
        let cal = CourtCalendar.calendar
        var list = scheduled.filter { cal.isDate($0.date, inSameDayAs: date) }.map(\.entry)
        if let day = today, cal.isDate(day.date, inSameDayAs: date) { list += day.entries }
        let trials = list.filter { if case .trial = $0.matter { return true } else { return false } }.count
        let hearings = list.filter { if case .hearing = $0.matter { return true } else { return false } }.count
        return (trials, hearings)
    }

    /// Whether a day has room for one more matter of this kind under the judge's limits.
    func hasRoom(on date: Date, for entry: DocketEntry, extraTrials: Int = 0) -> Bool {
        let limit = schedule.limit(on: date)
        let n = counts(on: date)
        switch entry.matter {
        case .trial: return n.trials + extraTrials < limit.trials
        case .hearing: return n.hearings < limit.hearings
        case .calendar: return schedule.sits(on: date)
        }
    }

    /// The first day from this date the judge sits with room for the matter. A schedule with no room anywhere
    /// falls back to the next day the judge sits.
    func openDay(for entry: DocketEntry, from date: Date) -> Date {
        var day = nextSittingDay(onOrAfter: date)
        for _ in 0..<260 {
            if hasRoom(on: day, for: entry) { return day }
            day = nextSittingDay(after: day)
        }
        return nextSittingDay(onOrAfter: date)
    }

    /// Puts a matter on the first day with room.
    private func place(_ entry: DocketEntry, from date: Date) {
        scheduled.append(ScheduledMatter(date: openDay(for: entry, from: date), entry: entry))
        scheduled.sort { $0.date < $1.date }
    }

    /// A case set for trial with no date yet; the judge chooses it.
    /// The judge picked the trial day. Too soon for either side to be ready, and a motion to continue or an incident follows.
    private func setTrialDay(_ c: CourtCase, picked: Date, callDate: Date, note: String, rng: inout SeededRNG) {
            // The judge picks the day. Too soon, and the defense asks for more time.
            var setCase = c
            setCase.background?.arraigned = true
            let days = CourtCalendar.calendar.dateComponents([.day], from: callDate, to: picked).day ?? 35
            let defenseDays = CalendarCalls.prepWeeks(for: c).defense * 7
            if days < Int(Double(defenseDays) * 0.6) && rng.chance(0.6) {
                if c.templateKey.hasPrefix("story.") {
                    setCase.incidents = (setCase.incidents ?? []) + [Incidents.unpreparedCounsel(setCase, had: max(1, days), needed: defenseDays,
                        reason: "You set this \(c.charges.count)-count case for trial \(days) day\(days == 1 ? "" : "s") after the arraignment.")]
                } else {
                    setCase.continuanceMotion = ContinuanceMotions.make(for: setCase, preferring: .defense, rng: &rng)
                }
            }
            // Too little time for the State's own lab work, records, or witnesses: it asks for more time.
            let stateDays = CalendarCalls.prepWeeks(for: c).state * 7
            if setCase.continuanceMotion == nil, days < Int(Double(stateDays) * 0.6), rng.chance(0.6) {
                setCase.continuanceMotion = ContinuanceMotions.make(for: setCase, preferring: .prosecution, rng: &rng)
            }
            awaitCase(setCase, note: "\(note)", on: callDate)
            if let id = awaiting.last?.id { setTrialDate(id, to: picked) }

    }

    private func awaitCase(_ c: CourtCase, note: String, on date: Date, earliest: Date? = nil, reason: String? = nil,
                           continuances: Int = 0, logIt: Bool = true) {
        if logIt {
            log(note.lowercased().contains("continued") ? .continued : .court, c, on: date,
                note.lowercased().contains("trial date") ? note : note + " Waiting for a trial date.")
        }
        var entry = DocketEntry(matter: .trial(c), note: note)
        entry.continuances = continuances
        let cal = CourtCalendar.calendar
        let first = earliest.map { cal.startOfDay(for: $0) }
        awaiting.removeAll { $0.courtCase?.id == c.id }
        var item = AwaitingCase(entry: entry, since: cal.startOfDay(for: date),
                                earliest: first.flatMap { $0 > cal.startOfDay(for: date) ? $0 : nil }, earliestReason: reason)
        // Some dates won't work for someone the trial needs.
        var rng = SeededRNG(seed: c.seed ^ 0xC0F1_1C75)
        if rng.chance(0.35) {
            var reasons = ["The lead detective is testifying in federal court in Raleigh",
                           "Defense counsel is in a murder trial in Pitt County",
                           "The State's laboratory analyst is on leave",
                           "A key witness is out of state for work",
                           "Defense counsel has a long-planned family surgery"]
            if c.victimName != nil { reasons.append("The victim has a scheduled surgery and can't travel") }
            var conflicts: [String: String] = [:]
            for _ in 0..<rng.int(1...3) {
                let day = nextSittingDay(onOrAfter: cal.date(byAdding: .day, value: rng.int(7...45), to: date) ?? date)
                conflicts[CourtSchedule.key(day)] = rng.pick(reasons)
            }
            item.conflicts = conflicts
        }
        awaiting.append(item)
    }

    /// How urgently a waiting case needs its date.
    func urgency(of item: AwaitingCase) -> Urgency {
        guard let c = item.courtCase else { return Urgency(level: .routine, score: 0, reasons: []) }
        var u = Urgency.of(c, entry: item.entry, since: item.since, today: today?.date ?? currentDate)
        if let reason = item.priorityReason {
            u.level = max(u.level, .soon)
            u.score += 8
            u.reasons.insert("The DA's office asked for a priority setting: \(reason)", at: 0)
        }
        return u
    }

    /// Waiting cases, most urgent first.
    var awaitingByUrgency: [AwaitingCase] {
        awaiting.map { ($0, urgency(of: $0)) }
            .sorted { ($0.1.level, $0.1.score) > ($1.1.level, $1.1.score) }
            .map(\.0)
    }

    /// Sets a waiting case for trial on a day the judge chooses (or the next day the judge sits after it).
    func setTrialDate(_ id: UUID, to date: Date) {
        guard let index = awaiting.firstIndex(where: { $0.id == id }) else { return }
        var item = awaiting.remove(at: index)
        let cal = CourtCalendar.calendar
        let todayDate = max(today.map { cal.startOfDay(for: $0.date) } ?? cal.startOfDay(for: currentDate), worldCursor.map { cal.startOfDay(for: $0) } ?? .distantPast)
        let day = nextSittingDay(onOrAfter: max(cal.startOfDay(for: date), todayDate))
        item.entry.note = ((item.entry.note ?? "") + " Set for trial on \(SentenceFormat.shortDate(day)).").trimmingCharacters(in: .whitespaces)
        if case .trial(let c) = item.entry.matter { log(.trialSet, c, on: todayDate, "Trial set for \(SentenceFormat.shortDate(day)).") }
        // Setting a trial over someone's known conflict costs goodwill with that side.
        if let conflict = item.conflicts?[CourtSchedule.key(day)] {
            item.entry.note = (item.entry.note ?? "") + " Set over a known conflict: \(conflict.prefix(1).lowercased() + String(conflict.dropFirst()))."
            if conflict.contains("Defense counsel") { mood.adjust(prosecutors: 0, defenders: -2) } else { mood.adjust(prosecutors: -2, defenders: 0) }
            CourthouseMood.current = mood
            CalendarCalls.prosecutorEdge = mood.prosecutorEdge
        }
        // The DA's office notices when its priority request is honored.
        if let asked = item.priorityRequested, (cal.dateComponents([.day], from: asked, to: todayDate).day ?? 99) <= 30 {
            mood.adjust(prosecutors: 1, defenders: 0)
            CourthouseMood.current = mood
            CalendarCalls.prosecutorEdge = mood.prosecutorEdge
        }
        if var docket = today, cal.isDate(docket.date, inSameDayAs: day), case .trial(var c) = item.entry.matter {
            creditJailTime(&c, through: day)
            c.sessionDate = day
            refreshDefendant(&c)
            item.entry.matter = .trial(c)
            docket.entries.append(item.entry)
            today = docket
        } else {
            scheduled.append(ScheduledMatter(date: day, entry: item.entry))
            scheduled.sort { $0.date < $1.date }
        }
        if let c = item.courtCase {
            happened(.trialDateSet(caption: c.caption, defendant: c.defendant.name, date: day,
                                   jailed: c.background?.isJailed == true, prominent: c.mediaAttention >= 2))
        }
        save()
    }

    /// The charge is dismissed: the case ends with no conviction, the defendant is free, and the paper reports it.
    /// The new case of a probationer on a probation hold is over (judgment, dismissal): the violation is heard right after it.
    private func endNewCaseHold(_ courtCase: CourtCase, convicted: Bool) {
        endNewCaseHold(personID: courtCase.defendant.personID, docket: courtCase.docket,
                       offense: courtCase.charges.map { $0.law.title.lowercasedPhrase }.joined(separator: " and "), seed: courtCase.seed, convicted: convicted)
    }

    private func endNewCaseHold(personID: UUID, docket: String, offense: String, seed: UInt64, convicted: Bool) {
        let holdKey = personID.uuidString
        guard probationHolds[holdKey] == docket else { return }
        probationHolds[holdKey] = nil
        // Only an older probation can be violated by this case: the probation this very judgment imposed cannot, and one already revoked is gone.
        guard let person = people.first(where: { $0.id == personID }), let old = person.probation, old.docket != docket, old.tolledSince != nil else { return }
        let when = SentenceFormat.shortDate(currentDate)
        let text = !convicted
            ? "the new case in this court (\(docket)) ended on \(when) without a conviction, but the State relies on the conduct itself, which the court need only be reasonably satisfied happened."
            : "convicted of \(offense) in this court (\(docket)) on \(when)."
        var vrng = SeededRNG(seed: seed ^ 0xFA11_0DE)
        // A violation hearing already waiting on this person covers it; a second one is not filed.
        if violationHearingPending(for: person.id) { return }
        fileViolationReport(person, text: text, contact: false,
                            note: "Probation violation set right after the new case (\(docket)) was decided.",
                            on: currentDate, rng: &vrng)
    }

    private func dismissCase(_ c: CourtCase, on date: Date, why: String) {
        endNewCaseHold(c, convicted: false)
        log(.court, c, on: date, why)
        history.insert(CaseRecord(docket: c.docket, caption: c.caption, headline: c.headline, category: c.category, date: date,
                                  defendantID: c.defendant.personID, outcome: "Dismissed: the State's evidence did not reach the charge.",
                                  judgments: [], returningDefendant: c.defendant.isReturning, kind: "hearing"), at: 0)
        post(NewsItem(date: date, kind: .community, headline: "Charge against \(c.defendant.name) dismissed",
                      body: "Judge \(lastName(judgeName ?? "")) dismissed the \(c.charges.first?.law.title.lowercased() ?? "charge") against \(c.defendant.name) in \(c.docket), finding the State's evidence did not support it.",
                      docket: c.docket, prominence: 1))
    }

    /// Whether a trial day is already set for this docket (today's docket or a later one).
    func hasTrialDate(docket: String) -> Bool {
        let all = scheduled.map(\.entry) + (today?.entries ?? [])
        return all.contains { entry in
            if case .trial(let c) = entry.matter { return c.docket == docket }
            return false
        }
    }

    /// The clerk sets every case still waiting for a trial date on the first day with room, most urgent first, so no case sits
    /// without a date: the judge picks the day when ruling, and the clerk covers the rest.
    func clerkSetsWaitingTrials() {
        guard !awaiting.isEmpty else { return }
        acceptSuggestions(suggestedDates())
    }

    /// A trial set for a date goes back to the list of cases waiting for one.
    func unschedule(_ scheduledID: UUID) {
        guard let index = scheduled.firstIndex(where: { $0.id == scheduledID }), case .trial = scheduled[index].entry.matter else { return }
        let item = scheduled.remove(at: index)
        awaiting.append(AwaitingCase(entry: item.entry, since: today?.date ?? currentDate))
        save()
    }

    /// Dates for every waiting case, most urgent first, on the first days with room after each case is ready.
    func suggestedDates() -> [(id: UUID, date: Date)] {
        var extra: [Date: Int] = [:]
        var out: [(id: UUID, date: Date)] = []
        let start = nextSittingDay(onOrAfter: max(today?.date ?? currentDate, worldCursor ?? .distantPast))
        for item in awaitingByUrgency {
            var day = nextSittingDay(onOrAfter: max(start, item.earliest ?? start))
            var found: Date?
            for _ in 0..<260 {
                if hasRoom(on: day, for: item.entry, extraTrials: extra[day] ?? 0) { found = day; break }
                day = nextSittingDay(after: day)
            }
            guard let found else { continue }
            extra[found, default: 0] += 1
            out.append((item.id, found))
        }
        return out
    }

    func acceptSuggestions(_ list: [(id: UUID, date: Date)]) {
        for item in list { setTrialDate(item.id, to: item.date) }
    }

    // MARK: Handing a case to another judge

    /// A waiting case goes to another judge. It's tried there; the result comes back in the paper.
    func reassign(awaitingID: UUID) {
        guard let index = awaiting.firstIndex(where: { $0.id == awaitingID }), let c = awaiting[index].courtCase else { return }
        awaiting.remove(at: index)
        handOff(c)
    }

    /// A trial already set for a date goes to another judge.
    func reassign(scheduledID: UUID) {
        guard let index = scheduled.firstIndex(where: { $0.id == scheduledID }), case .trial(let c) = scheduled[index].entry.matter else { return }
        scheduled.remove(at: index)
        handOff(c)
    }

    /// What a reassigned case's outcome does to the person's file: the appearance, the conviction if there was one,
    /// and release from custody (the case left this court's jail count when it was reassigned).
    private func applyReassignedOutcome(_ out: ReassignedOutcome, personID: UUID, on date: Date, rng: inout SeededRNG) {
        guard let county else { return }
        let year = CourtCalendar.calendar.component(.year, from: date)
        if !people.contains(where: { $0.id == personID }) {
            people.append(PersonRecord(id: personID, name: out.name, birthYear: year - out.age, occupation: out.occupation,
                                      background: BackgroundLines.pick(age: out.age, occupation: out.occupation, used: [],
                                                                       towns: county.towns, rng: &rng),
                                      priors: [], propensity: 0.25))
        }
        guard let index = people.firstIndex(where: { $0.id == personID }) else { return }
        people[index].appearances.append(PersonRecord.Appearance(docket: out.docket, date: date, charges: out.offense, outcome: out.outcome))
        if out.convicted {
            people[index].priors.append(PriorConviction(offense: out.offense, ncClass: out.ncClass ?? .misd1, year: year, county: county.name,
                                                       sentence: "Sentenced by \(out.judge) after the case was reassigned", fromThisCourt: false,
                                                       docket: out.docket, sessionKey: nil))
        }
        if people[index].status == .incarcerated && people[index].custodyDocket == out.docket {
            releaseFromCustody(index, on: date, announce: false, rng: &rng)
        }
    }

    private func handOff(_ c: CourtCase) {
        let date = today?.date ?? currentDate
        var rng = SeededRNG(seed: c.seed ^ 0xDE1E_6A7E)
        let other = "Judge " + rng.pick(NameBank.lastNames.filter { !(judgeName ?? "").hasSuffix($0) })
        stats.delegated = (stats.delegated ?? 0) + 1
        // The player never reads a written story that went to another judge, so it can be told again with new people.
        if c.templateKey.hasPrefix("story.") { pleaCredits[c.templateKey, default: 0] += 1 }
        happened(.reassigned(caption: c.caption, defendant: c.defendant.name, toJudge: other))
        history.insert(CaseRecord(docket: c.docket, caption: c.caption, headline: c.headline, category: c.category, date: date,
                                  defendantID: c.defendant.personID, outcome: "Reassigned to \(other)",
                                  judgments: ["Reassigned to \(other) to relieve the court's calendar."],
                                  returningDefendant: c.defendant.isReturning, appealStatus: nil, kind: "reassigned"), at: 0)
        // The other judge hears it on the evidence; a strong case usually ends in a conviction, a weak one usually doesn't.
        let strength = Judgment.properStrength(c)
        let threshold = c.charges.first?.threshold ?? 5
        let proven = strength >= threshold
        let plea = proven && rng.chance(0.45)
        let convicted = plea || (proven ? rng.chance(0.85) : rng.chance(0.2))
        let offense = c.charges.first?.law.title.lowercased() ?? "the charges"
        let when = CourtCalendar.calendar.date(byAdding: .day, value: rng.int(14...60), to: date) ?? date
        let body: String
        let headline: String
        if plea {
            headline = "\(c.defendant.name) pleads guilty before \(other)"
            body = "\(c.defendant.name) pleaded guilty to \(offense) before \(other), who took the case when it was reassigned from Judge \(lastName(judgeName ?? ""))'s calendar."
        } else if convicted {
            headline = "\(other) convicts \(c.defendant.name) of \(offense)"
            body = "In a bench trial, \(other) found \(c.defendant.name) guilty of \(offense). The case was reassigned from Judge \(lastName(judgeName ?? ""))'s calendar to ease a heavy docket."
        } else {
            headline = "\(c.defendant.name) acquitted before \(other)"
            body = "\(other) found \(c.defendant.name) not guilty of \(offense), saying the State's evidence fell short. The case had been reassigned from Judge \(lastName(judgeName ?? ""))'s calendar."
        }
        var event = PendingEvent(due: when, news: NewsItem(date: when, kind: .verdict, headline: headline, body: body, docket: c.docket, prominence: 1),
                                 personID: c.defendant.personID)
        // The outcome goes on the defendant's record when it happens, and the person leaves custody with it.
        event.reassigned = ReassignedOutcome(docket: c.docket, name: c.defendant.name, age: c.defendant.age, occupation: c.defendant.occupation,
                                             offense: c.charges.first?.law.title ?? "the charges", ncClass: c.charges.first?.law.ncClass,
                                             convicted: convicted, outcome: plea ? "Pleaded guilty before \(other)" : convicted ? "Convicted before \(other)" : "Acquitted before \(other)",
                                             judge: other)
        pending.append(event)
        save()
    }

    // MARK: Schedule changes

    func setCourtDay(_ weekday: Int, sits: Bool) {
        // The court always sits at least one day a week.
        if !sits && schedule.courtDays.subtracting([weekday]).isEmpty { return }
        if sits { schedule.courtDays.insert(weekday) } else { schedule.courtDays.remove(weekday) }
        reflow()
        happened(.scheduleChanged(weeklyTrials: schedule.weeklyTrials))
        save()
    }

    func setWeekdayLimit(_ weekday: Int, _ limit: DayLimit) {
        var trials = max(0, min(4, limit.trials)), hearings = max(0, min(4, limit.hearings))
        // The court always takes at least one trial and one hearing a week.
        let others = schedule.courtDays.subtracting([weekday]).map { schedule.limits[$0] ?? .closed }
        if schedule.courtDays.contains(weekday) {
            if trials == 0 && others.allSatisfy({ $0.trials == 0 }) { trials = 1 }
            if hearings == 0 && others.allSatisfy({ $0.hearings == 0 }) { hearings = 1 }
        }
        schedule.limits[weekday] = DayLimit(trials: trials, hearings: hearings)
        happened(.scheduleChanged(weeklyTrials: schedule.weeklyTrials))
        save()
    }

    /// A one-day change to what the court takes; nil goes back to the weekday's usual limit.
    func setDayLimit(_ date: Date, _ limit: DayLimit?) {
        let key = CourtSchedule.key(date)
        if let limit { schedule.overrides[key] = DayLimit(trials: max(0, min(4, limit.trials)), hearings: max(0, min(4, limit.hearings))) }
        else { schedule.overrides[key] = nil }
        save()
    }

    func applyTemplate(_ template: CourtSchedule.Template) {
        schedule.limits = template.limits
        lightWeeks = template == .light
        happened(.scheduleChanged(weeklyTrials: schedule.weeklyTrials))
        save()
    }

    func setLightWeeks(_ on: Bool) {
        applyTemplate(on ? .light : .standard)
    }

    /// Books days off. Anything set on them moves to the first day with room after the last day off.
    func bookTimeOff(from start: Date, to end: Date) {
        let cal = CourtCalendar.calendar
        let todayDate = cal.startOfDay(for: today?.date ?? currentDate)
        var day = max(cal.startOfDay(for: start), cal.date(byAdding: .day, value: 1, to: todayDate) ?? todayDate)
        var last = cal.startOfDay(for: end)
        guard day <= last else { return }
        // Court days of leave can't go past the year's allowance; days the court doesn't sit cost nothing.
        var remaining = leaveLeft
        while day <= last {
            let counts = CourtCalendar.isCourtDay(day) && schedule.courtDays.contains(CourtSchedule.weekday(day))
                && !schedule.timeOff.contains(CourtSchedule.key(day))
            if counts {
                if remaining <= 0 { last = cal.date(byAdding: .day, value: -1, to: day) ?? last; break }
                remaining -= 1
            }
            schedule.timeOff.insert(CourtSchedule.key(day))
            day = cal.date(byAdding: .day, value: 1, to: day) ?? last
        }
        reflow(note: "Reset while the court is on leave")
        let booked = stride(from: 0, through: cal.dateComponents([.day], from: cal.startOfDay(for: start), to: last).day ?? 0, by: 1)
            .compactMap { cal.date(byAdding: .day, value: $0, to: cal.startOfDay(for: start)) }
            .filter { CourtCalendar.isCourtDay($0) && schedule.courtDays.contains(CourtSchedule.weekday($0)) }.count
        if booked > 0 { happened(.timeOffBooked(from: max(cal.startOfDay(for: start), todayDate), to: last, days: booked)) }
        save()
    }

    func cancelTimeOff(_ date: Date) {
        schedule.timeOff.remove(CourtSchedule.key(date))
        save()
    }

    /// Court days of leave left this year.
    var leaveLeft: Int {
        let year = CourtCalendar.calendar.component(.year, from: today?.date ?? currentDate)
        return schedule.leavePerYear - schedule.leaveUsed(in: year)
    }

    /// Moves anything set on a day the court no longer sits to the next day with room.
    private func reflow(note: String = "Moved: the court isn't sitting that day") {
        let moving = scheduled.filter { !schedule.sits(on: $0.date) }
        guard !moving.isEmpty else { return }
        scheduled.removeAll { !schedule.sits(on: $0.date) }
        for item in moving {
            var entry = item.entry
            entry.carriedOver = true
            entry.note = ((entry.note ?? "") + " \(note) (\(SentenceFormat.shortDate(item.date))).").trimmingCharacters(in: .whitespaces)
            place(entry, from: item.date)
        }
    }

    // MARK: New cases and the cost of waiting

    /// What comes in on a court day: new indictments when the docket has room, people this court judged before charged
    /// again, cases back from the Court of Appeals, and probation violations.
    private func intake(on date: Date, rng: inout SeededRNG) {
        let cal = CourtCalendar.calendar
        var used = peopleInPlay()
        // Cases back from the Court of Appeals wait for a new trial date.
        while !retrials.isEmpty {
            var retrial = retrials.removeFirst()
            retrial.id = UUID()
            creditVacatedTime(&retrial, through: date)
            retrial.sessionDate = date
            refreshDefendant(&retrial)
            if var bg = retrial.background, let person = person(retrial.defendant.personID) {
                bg.onRelease = person.status != .incarcerated
                retrial.background = bg
            }
            awaitCase(retrial, note: "Returned from the Court of Appeals for a new trial.", on: date)
            used.insert(retrial.defendant.personID)
        }
        // Now and then someone this court has judged is arrested on something new.
        let quiet = cal.date(byAdding: .day, value: -120, to: date) ?? date
        let candidates = people.filter { person in
            person.status != .incarcerated && person.propensity >= (person.isChronic ? 0.12 : 0.25) && !used.contains(person.id)
                && (person.appearances.last?.date ?? .distantFuture) < quiet && person.age(on: date) < 75
                && (person.lastReleased ?? .distantPast) < (cal.date(byAdding: .day, value: -75, to: date) ?? date)
                && !reoffenseQueue.contains { $0.personID == person.id }
        }
        // Thin supervision on an overloaded probation office lets more people drift back into trouble.
        let overload = probationOverload
        // The arrest, then the new case: shared by the ordinary drift back and by the people who are always in and out.
        func queueReoffense(_ person: PersonRecord, partner: PersonRecord? = nil) {
            guard !reoffenseQueue.contains(where: { $0.personID == person.id }),
                  let prior = person.priors.last(where: { $0.fromThisCourt && $0.docket != nil && !($0.docket ?? "").hasSuffix("(PV)") }),
                  let entered = person.appearances.last(where: { $0.docket == prior.docket && !$0.charges.lowercased().contains("violation") })
                      ?? person.appearances.last(where: { $0.docket == prior.docket }) else { return }
            let incident = cal.date(byAdding: .day, value: -rng.int(30...70), to: date) ?? date
            // Now and then the person is back over the same victim as before, when that case had one.
            // Only when the earlier case was about a relationship with that person (domestic violence, stalking, threats, a
            // protective order); a victim who just happened to be there doesn't turn up again.
            let offense = prior.offense.lowercased()
            let aboutThePerson = (person.stayAwayOrders ?? []).contains { $0.docket == prior.docket }
                || ["domestic", "female", "stalking", "harass", "threat", "protective", "child abuse", "strangulation", "communicating"].contains { offense.contains($0) }
            // A victim who died in the earlier case can't be the victim of a new one.
            let priorVictimDied = ["manslaughter", "murder", "homicide", "death", "suicide", "died"].contains { offense.contains($0) }
            let sameVictim = aboutThePerson && !priorVictimDied
                ? person.appearances.last(where: { $0.docket == prior.docket })?.victim
                    .flatMap { name in residents.contains(where: { $0.name == name && $0.deceased }) ? nil : (rng.chance(0.45) ? name : nil) }
                : nil
            stats.chargedAgainAfterRelease = (stats.chargedAgainAfterRelease ?? 0) + 1
            standing(.reoffendedAfterRuling, "Charged again after your sentence — \(person.name)", on: date)
            noteRearrest(person.id, on: incident)
            let fitting = FollowUpCases.newCharges(forPrior: prior.offense).filter { FollowUpCases.fits($0, age: person.age(on: date)) }
            reoffenseQueue.append(Reoffense(personID: person.id, templateKeys: (fitting.isEmpty ? FollowUpCases.newCharges(forPrior: prior.offense) : fitting).shuffled(using: &rng),
                                            victimName: sameVictim, incident: incident,
                                            note: "Back in your court: you sentenced \(person.name) for \(prior.offense.lowercasedPhrase) on \(SentenceFormat.shortDate(entered.date))."
                                                + (partner.map { " Arrested around the same time as \($0.name), who also has a case before you." } ?? ""),
                                            priorOffense: prior.offense, priorDate: entered.date))
        }
        if rng.chance(0.12 + (overload > 1 ? min(0.04, (overload - 1) * 0.05) : 0)), !candidates.isEmpty {
            let probationers = candidates.filter { $0.status == .probation }
            let chronic = candidates.filter(\.isChronic)
            queueReoffense(rng.pick(!chronic.isEmpty && rng.chance(0.6) ? chronic : (overload > 1 && !probationers.isEmpty && rng.chance(0.5) ? probationers : candidates)))
        }
        // Some people are always in and out of court: each chronic person has a small chance every week of being arrested
        // again, a few months apart, so the more of them there are the more often one comes back; at most one a court day.
        let chronicQuiet = cal.date(byAdding: .day, value: -60, to: date) ?? date
        let chronicReleased = cal.date(byAdding: .day, value: -40, to: date) ?? date
        let chronicPool = people.filter { person in
            person.isChronic && person.status != .incarcerated && !used.contains(person.id) && person.age(on: date) < 75
                && person.priors.contains(where: { $0.fromThisCourt && $0.docket != nil })
                && (person.appearances.last?.date ?? .distantFuture) < chronicQuiet
                && (person.lastReleased ?? .distantPast) < chronicReleased
                && !reoffenseQueue.contains { $0.personID == person.id }
        }
        if !returningShareHigh, let again = chronicPool.first(where: { rng.chance(0.08 * $0.quietFactor(on: date)) }) {
            queueReoffense(again)
            // People who run together are arrested together: an associate may turn up in court the same week.
            if let friend = again.associate.flatMap({ id in people.first { $0.id == id } }), friend.status != .incarcerated,
               !used.contains(friend.id), chronicPool.contains(where: { $0.id == friend.id }), rng.chance(0.4) {
                queueReoffense(friend, partner: again)
            }
        }
        // Chronic people fall in with each other: now and then two of them become associates.
        if let loner = chronicPool.first(where: { $0.associate == nil && rng.chance(0.02) }) {
            let mates = people.filter { $0.id != loner.id && $0.isChronic && $0.associate == nil && $0.status != .incarcerated
                && abs($0.age(on: date) - loner.age(on: date)) <= 12 }
            if !mates.isEmpty, let i = people.firstIndex(where: { $0.id == loner.id }) {
                let mate = rng.pick(mates)
                people[i].associate = mate.id
                if let j = people.firstIndex(where: { $0.id == mate.id }) { people[j].associate = loner.id }
            }
        }
        // A town that keeps producing arrests of people with a record here gets noticed: more patrols, a word from the sheriff.
        let since = cal.date(byAdding: .day, value: -120, to: date) ?? date
        for town in Gazetteer.towns {
            let recent = people.filter { person in
                (person.profile?.residence ?? "").contains(town.name) && person.appearances.count >= 2 && (person.appearances.last?.date ?? .distantPast) >= since
            }
            // Looked at once a year per town, in a week fixed for that town, so it can't repeat when old news falls away.
            let slot = (town.name.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) & 0xffff } % 50) + 1
            guard recent.count >= 12, cal.component(.weekOfYear, from: date) == slot else { continue }
            let headline = "\(town.name): sheriff adds patrols after a run of arrests (\(cal.component(.year, from: date)))"
            guard !news.contains(where: { $0.headline == headline }) else { continue }
            post(NewsItem(date: date, kind: .community, headline: headline,
                          body: "The Sheriff's Office says \(recent.count) \(town.name) residents have been back before Hollis County Superior Court since \(SentenceFormat.shortDate(since)). Deputies will add evening patrols and meet with business owners this month.",
                          prominence: 1))
        }
        // And the ones who get out: after a year with no new case, the county notes it.
        let yearAgo = cal.date(byAdding: .day, value: -365, to: date) ?? date
        let yearAndAMonth = cal.date(byAdding: .day, value: -400, to: date) ?? date
        for person in people where person.appearances.count >= 4 && person.status == .free && person.probation == nil {
            guard let first = person.appearances.first, let last = person.appearances.last,
                  last.date <= yearAgo, last.date >= yearAndAMonth else { continue }
            let headline = "\(person.lastName): a year without a new case"
            guard !news.contains(where: { $0.headline == headline && $0.body.hasPrefix(person.name) }) else { continue }
            post(NewsItem(date: date, kind: .community, headline: headline,
                          body: "\(person.name), \(person.age(on: date)), appeared before Hollis County Superior Court \(person.appearances.count) times between \(SentenceFormat.shortDate(first.date)) and \(SentenceFormat.shortDate(last.date)). The court has not seen \(person.lastName) on a new charge since.",
                          docket: last.docket, prominence: 1))
        }
        // The county notices the names it keeps seeing: a short item when someone's time in this court gets long.
        for person in people where [5, 9].contains(person.appearances.count) {
            guard let first = person.appearances.first, let last = person.appearances.last else { continue }
            let headline = "\(person.lastName): \(person.appearances.count) appearances in Hollis County Superior Court"
            guard !news.contains(where: { $0.headline == headline && $0.body.hasPrefix(person.name) }), last.date <= date,
                  date.timeIntervalSince(last.date) < 21 * 86_400 else { continue }
            post(NewsItem(date: date, kind: .community, headline: headline,
                          body: "\(person.name), \(person.age(on: date)), has now appeared before Hollis County Superior Court \(person.appearances.count) times, going back to \(SentenceFormat.shortDate(first.date)). The most recent matter was \(last.charges.lowercased()) on \(SentenceFormat.shortDate(last.date)).",
                          docket: last.docket, prominence: 1))
        }
        // Cases that come back because of what this court decided.
        var couldNotBuild: [Reoffense] = []
        while let index = reoffenseQueue.firstIndex(where: { !used.contains($0.personID) }) {
            let followUp = reoffenseQueue.remove(at: index)
            // Everything in the queue follows an arrest that already happened, so a later stint in custody doesn't
            // make the charge go away; the case is heard with the defendant brought over from the jail.
            guard let person = person(followUp.personID) else { couldNotBuild.append(followUp); continue }
            // A follow-up that couldn't be built today waits for another day instead of being lost.
            let regenerated = generateCase(date: date, rng: &rng, excluding: &used, storySlot: false, followUp: followUp)
            if regenerated == nil { couldNotBuild.append(followUp); continue }
            if var c = regenerated {
                // A follow-up that says the person took a new job changes what the file shows as their work.
                let lowered = c.summary.lowercased()
                if lowered.contains(" took a job") {
                    let job = lowered.contains("warehouse") ? "Warehouse worker" : lowered.contains("cashier") ? "Cashier"
                        : lowered.contains("diner") ? "Server" : lowered.contains("facility") ? "Care aide" : "Recently hired employee"
                    c.defendant.occupation = job
                    if let pi = people.firstIndex(where: { $0.id == followUp.personID }) { people[pi].occupation = job }
                    // The file's work history shows the new job: the old stretch (or being out of work) ends this year.
                    if var p = c.defendant.profile {
                        let year = cal.component(.year, from: date)
                        for i in p.jobs.indices where p.jobs[i].current && p.jobs[i].title != "In custody" {
                            let from = Int(p.jobs[i].years.prefix(4)) ?? year
                            p.jobs[i].current = false
                            p.jobs[i].years = "\(min(from, year))–\(year)"
                        }
                        let employer = job == "Warehouse worker" ? "Harborview Distribution Center" : job == "Cashier" ? "Wexley Grocery" : job == "Server" ? "Pell Avenue Diner" : job == "Care aide" ? "Cane Creek Home Care" : "Hollis Staffing Services"
                        p.jobs.insert(Job(title: job, employer: employer, years: "\(year)–present", current: true), at: 0)
                        p.income = "Reported income about $\(job == "Care aide" ? "24,000" : "28,000") a year."
                        c.defendant.profile = p
                    }
                }
                if person.status == .incarcerated, var bg = c.background {
                    bg.onRelease = false
                    c.background = bg
                }
                // The grand jury's indictment brings an order for arrest: the defendant is booked into the jail and comes
                // before the court for conditions of release. Someone already in custody goes straight to arraignment.
                c.sessionDate = cal.startOfDay(for: date)
                if person.status == .incarcerated {
                    if var bg = c.background {
                        bg.bondStatus = "In the \(county?.name ?? "county") jail serving a sentence; held on this charge as well."
                        c.background = bg
                    }
                    queueArraignment(c, note: followUp.note, on: date)
                } else {
                    let booked = cal.startOfDay(for: date)
                    if var bg = c.background {
                        bg.onRelease = false
                        bg.custodyDays = 1
                        bg.custodyAtIntake = 0
                        bg.bondStatus = "Held in the \(county?.name ?? "county") jail since the arrest on the indictment on \(SentenceFormat.shortDate(booked)), awaiting a bond hearing."
                        c.background = bg
                    }
                    c.investigation?.facts?.arrest = booked
                    let facts = c.investigation?.facts
                    log(.crime, c, on: facts?.incident ?? followUp.incident, "Reported to police: \(InvestigationArc.subject(c)).")
                    log(.arrest, c, on: booked, "Arrested on the grand jury's indictment for \(chargeList(c)).")
                    log(.jailIn, c, on: booked, "Booked into the \(county?.name ?? "county") jail to await a bond hearing.")
                    bondQueue.append(OpenInvestigation(courtCase: c, incident: facts?.incident ?? followUp.incident, arrest: booked,
                                                       town: facts?.town ?? county?.seat ?? "", offense: InvestigationArc.subject(c),
                                                       ready: cal.date(byAdding: .day, value: 42, to: booked) ?? booked,
                                                       note: followUp.note + " Arrested on the indictment on \(SentenceFormat.shortDate(booked))."))
                }
                // An arrest while on probation is also a violation: the officer files a report on the same conduct.
                if person.status == .probation, person.probation != nil, !hasHearingSet(for: person.id) {
                    let offense = (c.charges.first?.law.title ?? "a new offense").lowercased()
                    fileViolationReport(person, text: "arrested and charged with \(offense). The charge is pending before this court in \(c.docket); the officer will offer the underlying facts.",
                                        contact: false, note: "Violation report filed after \(person.lastName)'s arrest in \(c.docket).", on: date, rng: &rng)
                }
            }
        }
        reoffenseQueue.append(contentsOf: couldNotBuild)
        // New indictments, when the court's docket has room for them.
        // Cases keep coming even when the court is full; a backed-up court just has more of them waiting.
        let underTarget = trialsInPipeline < pipelineTarget
        // Over target, arrivals slow but don't stop, and they pick up as the county's pressure grows: a few extra
        // cases a week by the end of the first year, enough that the list outruns the calendar.
        let overflow = caseloadPressure > 1.05 ? min(0.85, 0.25 + 0.5 * (caseloadPressure - 1)) : 0
        // In the first two weeks a crime happens most days, so the first arrests, and the first bond hearings, aren't weeks away.
        let arrivals = calendarWeekNumber <= 2 ? 0.85 : 0.75 * max(0.3, caseloadRamp)
        if trialsInPipeline < pipelineTarget * 4, rng.chance(intakeFactor),
           (underTarget && rng.chance(arrivals)) || (!underTarget && rng.chance(overflow)) {
            let murderWaiting = (awaiting.map(\.entry) + scheduled.map(\.entry)).filter { entry in
                if case .trial(let c) = entry.matter { return Self.isMurder(c) } else { return false }
            }.count >= 2
            // Now and then someone the court knows from an earlier case (a witness, a victim) is the one charged.
            let knownPool = residents.filter { !$0.deceased && $0.occupation == nil }
            let knownDefendant = rng.chance(0.06) && !knownPool.isEmpty ? knownPool[rng.int(0...(knownPool.count - 1))] : nil
            openCrime(on: date, story: true, allowMurder: !murderWaiting, knownDefendant: knownDefendant, rng: &rng, excluding: &used)
        }
        // Now and then the DA's office asks that a waiting case be set first.
        if rng.chance(0.08), let index = awaiting.indices.filter({ awaiting[$0].priorityRequested == nil && awaiting[$0].courtCase != nil }).randomElement(using: &rng),
           let c = awaiting[index].courtCase {
            var reasons = ["a witness is about to deploy with the National Guard", "the State's key witness is moving out of state",
                           "the investigating officer is retiring", "the State's expert is leaving for a federal job",
                           "a deputy who saw the arrest has been transferred to the coast", "the State's lab analyst has a surgery date",
                           "the civilian witness has no phone and the State is driving out to find them", "the State's photos are still at the lab",
                           "the lead prosecutor on the file is about to go on leave", "a witness is in a treatment program that ends next month",
                           "the evidence custodian is retiring and has to testify before leaving", "the State's expert has a court date in another state next month",
                           "the key records have to be certified by a company that is closing", "a witness is a student who will be away for the summer"]
            if c.victimName != nil { reasons += ["the victim's family is asking every week", "the victim is elderly and in poor health"] }
            if c.background?.isJailed == true { reasons.append("the defendant has been held a long time and the office wants it tried") }
            awaiting[index].priorityRequested = date
            awaiting[index].priorityReason = rng.pick(reasons)
        }
        // Probation violations are short matters: each goes on the next day with room for a hearing.
        if rng.chance(lightWeeks ? 0.15 : 0.3), let hearing = makeViolationHearing(date: date, excluding: &used, rng: &rng) {
            place(DocketEntry(matter: .hearing(hearing)), from: nextSittingDay(after: date))
        }
    }

    /// Cases left waiting cost something: jail time runs, defense lawyers file, the paper notices, and a victim the
    /// court hasn't protected can be hurt again. Each cost lands once.
    private func reviewWaiting(on date: Date, rng: inout SeededRNG) {
        let cal = CourtCalendar.calendar
        let judge = lastName(judgeName ?? "")
        for index in awaiting.indices {
            guard let c = awaiting[index].courtCase else { continue }
            let waited = cal.dateComponents([.day], from: awaiting[index].since, to: date).day ?? 0
            // Days the judge could have set it: from when it reached the list, or when it was ready, whichever is later.
            let readySince = max(awaiting[index].since, awaiting[index].earliest ?? awaiting[index].since)
            let settable = max(0, cal.dateComponents([.day], from: readySince, to: date).day ?? 0)
            let jailed = c.background?.isJailed ?? false
            let held = jailed ? (c.background?.custodyDays ?? 0) + max(0, cal.dateComponents([.day], from: cal.startOfDay(for: c.sessionDate), to: date).day ?? 0) : 0
            func once(_ key: String, _ action: () -> Void) {
                guard !awaiting[index].warnings.contains(key) else { return }
                awaiting[index].warnings.append(key)
                action()
            }
            // The paper and the defense only blame the court once the case has sat ready on its list for a while.
            if jailed && held >= 120 && settable >= 30 {
                once("jail120") {
                    stats.delayedCases = (stats.delayedCases ?? 0) + 1
                    standing(.caseDelayed, "A case sat too long waiting for a date — \(c.defendant.name)", on: date)
                    post(NewsItem(date: date, kind: .community, headline: "\(c.defendant.name) held \(held) day\(held == 1 ? "" : "s") with no trial date",
                                  body: "\(c.defendant.name) has been in the Hollis County jail for \(held) day\(held == 1 ? "" : "s") on \(c.charges.first?.law.title.lowercased() ?? "the charges"), and the case has been ready for trial for \(settable) day\(settable == 1 ? "" : "s") with no date from Judge \(judge). Defense lawyers say the wait is becoming a constitutional problem.",
                                  docket: c.docket, prominence: 1))
                }
            }
            if jailed && held >= 240 && settable >= 60 {
                once("jail240") {
                    let note = "The defense has moved to dismiss for violation of the right to a speedy trial: \(c.defendant.lastName) has been held \(held) day\(held == 1 ? "" : "s") awaiting trial (Barker v. Wingo; N.C. Const. art. I, § 18)."
                    awaiting[index].entry.note = ((awaiting[index].entry.note ?? "") + " " + note).trimmingCharacters(in: .whitespaces)
                    if case .trial(var tc) = awaiting[index].entry.matter {
                        tc.proceduralNotes.append(note)
                        awaiting[index].entry.matter = .trial(tc)
                    }
                    post(NewsItem(date: date, kind: .community, headline: "Lawyers for \(c.defendant.name) seek dismissal over delay",
                                  body: "After \(held) day\(held == 1 ? "" : "s") in jail without a trial, \(c.defendant.name)'s lawyers asked Judge \(judge) to dismiss the charges for violation of the right to a speedy trial.",
                                  docket: c.docket, prominence: 2))
                }
            }
            if !jailed && Consequences.stateWantsOrder(c) && waited >= 21, let victim = c.victimName,
               !awaiting[index].warnings.contains("incident"), rng.chance(0.03) {
                once("incident") {
                    let note = "New incident reported while the case waited for a trial date: \(victim) told deputies \(c.defendant.lastName) came to \(victim)'s home again."
                    awaiting[index].entry.note = ((awaiting[index].entry.note ?? "") + " " + note).trimmingCharacters(in: .whitespaces)
                    stats.delayedCases = (stats.delayedCases ?? 0) + 1
                    standing(.caseDelayed, "A case sat too long waiting for a date — \(c.defendant.name)", on: date)
                    post(NewsItem(date: date, kind: .arrest, headline: "\(victim) reports new contact from \(c.defendant.name) as case waits",
                                  body: "\(victim) told deputies that \(c.defendant.name), who is free while charges are pending in Hollis County Superior Court, came to \(victim)'s home this week. The case has waited \(waited) day\(waited == 1 ? "" : "s") for a trial date before Judge \(judge).",
                                  docket: c.docket, prominence: 2))
                }
            }
            if let asked = awaiting[index].priorityRequested, (cal.dateComponents([.day], from: asked, to: date).day ?? 0) >= 30 {
                once("priorityIgnored") {
                    mood.adjust(prosecutors: -3, defenders: 0)
                    CourthouseMood.current = mood
                    CalendarCalls.prosecutorEdge = mood.prosecutorEdge
                    awaiting[index].entry.note = ((awaiting[index].entry.note ?? "") + " The DA's office has complained that its request for a priority setting was ignored.").trimmingCharacters(in: .whitespaces)
                }
            }
            if settable >= 180 {
                once("halfYear") {
                    stats.delayedCases = (stats.delayedCases ?? 0) + 1
                    standing(.caseDelayed, "A case sat too long waiting for a date — \(c.defendant.name)", on: date)
                    post(NewsItem(date: date, kind: .community, headline: "Six months on, no trial date in \(c.caption)",
                                  body: "The case against \(c.defendant.name) has waited \(waited) day\(waited == 1 ? "" : "s") for a trial date in Hollis County Superior Court." + (c.victimName.map { " \($0)'s family says the wait has been hard." } ?? ""),
                                  docket: c.docket, prominence: 1))
                }
            }
        }
    }

    /// The day-by-day loop for matters that are waiting (for a date, or on a later day's calendar): a jailed defendant
    /// gets that day's credit, and every file reads as of today, so nothing the judge opens is stale.
    private func creditWaitingJailTime(through date: Date) {
        let day = CourtCalendar.calendar.startOfDay(for: date)
        func credit(_ entry: inout DocketEntry) {
            switch entry.matter {
            case .trial(var c):
                // Jail credit for the day, then the case file moves to today: age, record, custody count.
                creditJailTime(&c, through: day)
                c.sessionDate = max(c.sessionDate, day)
                refreshDefendant(&c)
                entry.matter = .trial(c)
            case .hearing(var h):
                if let person = person(h.personID) { h.personAge = person.age(on: day) }
                entry.matter = .hearing(h)
            case .calendar:
                break
            }
        }
        for i in awaiting.indices { credit(&awaiting[i].entry) }
        for i in scheduled.indices { credit(&scheduled[i].entry) }
    }

    /// Days in custody can't run longer than the days since booking: the number a file was written with is capped by
    /// the booking on the court's own log.
    private func clampedCustodyDays(_ days: Int, for c: CourtCase, on date: Date) -> Int {
        let entries = caseLog.filter { $0.docket == c.docket && ($0.kind == .jailIn || $0.kind == .jailOut || $0.kind == .early) }
        guard !entries.isEmpty, entries.contains(where: { $0.kind == .jailIn }) else { return max(1, days) }
        let cal = CourtCalendar.calendar
        // Every stint in the jail on this case counts, not only the latest one: the days before a release and re-arrest still earn credit.
        var possible = 0
        var start: Date?
        for e in entries {
            if e.kind == .jailIn, start == nil { start = e.date }
            else if e.kind != .jailIn, let from = start {
                possible += max(0, cal.dateComponents([.day], from: cal.startOfDay(for: from), to: cal.startOfDay(for: e.date)).day ?? 0)
                start = nil
            }
        }
        if let from = start { possible += (cal.dateComponents([.day], from: cal.startOfDay(for: from), to: cal.startOfDay(for: date)).day ?? 0) + 1 }
        return max(1, min(days, max(1, possible)))
    }

    /// A defendant held in jail earns credit for every day the case waits to be heard (G.S. 15-196.1).
    private func creditJailTime(_ c: inout CourtCase, through date: Date) {
        guard var background = c.background, background.isJailed else { return }
        let cal = CourtCalendar.calendar
        let waited = cal.dateComponents([.day], from: cal.startOfDay(for: c.sessionDate), to: cal.startOfDay(for: date)).day ?? 0
        guard waited != 0 else { return }
        let before = background.custodyDays
        // A trial moved up to an earlier date than the file was written for takes the credit back with it.
        background.custodyDays = clampedCustodyDays(max(1, background.custodyDays + waited), for: c, on: date)
        let after = background.custodyDays
        background.bondStatus = background.bondStatus.regexReplacing(of: "for \(before) days?\\b", with: "for \(after) day\(after == 1 ? "" : "s")")
        c.background = background
    }

    /// Time spent in custody on a judgment the Court of Appeals vacated counts toward any sentence on retrial
    /// (G.S. 15-196.1): from the original trial until the person was released, or until today if still held on it.
    private func creditVacatedTime(_ c: inout CourtCase, through date: Date) {
        guard var background = c.background, let person = person(c.defendant.personID) else { return }
        let cal = CourtCalendar.calendar
        let heldThroughRetrial = person.status == .incarcerated && person.custodyDocket == c.docket
        let judged = person.appearances.last(where: { $0.docket == c.docket })?.date
        let wasActive = heldThroughRetrial
            || history.contains { $0.docket == c.docket && $0.resolvedKind == "trial" && $0.judgments.contains { $0.contains("active") || $0.contains("Life") } }
        guard wasActive else { return }
        // Held from the judgment until the actual release on it, or the appeal decision, whichever came first.
        let start = judged ?? c.sessionDate
        let decided = appeals.last(where: { $0.docket == c.docket })?.decided
        var end = heldThroughRetrial ? date : min(date, decided ?? date)
        if !heldThroughRetrial, let out = person.lastReleased, out > start { end = min(end, out) }
        let served = max(0, cal.dateComponents([.day], from: cal.startOfDay(for: start), to: cal.startOfDay(for: end)).day ?? 0)
        guard served > 0 else { return }
        background.custodyDays += served
        c.background = background
        c.proceduralNotes.append("Credit for \(served) day\(served == 1 ? "" : "s") in custody on the vacated judgment is added to pretrial confinement (G.S. 15-196.1).")
    }

    /// Delay has a price. Each time a trial is put off, witnesses drift, the victim's family loses patience,
    /// and a jailed defendant's lawyer builds a speedy-trial record.
    private func applyDelayCosts(_ c: inout CourtCase, entry: inout DocketEntry, rng: inout SeededRNG) {
        let times = entry.continuances
        guard times > 0 else { return }
        let jailed = c.background?.isJailed ?? false
        let started = (entry.resume?.stage ?? 0) >= CaseSession.Stage.trial.rawValue
        var notes: [String] = []
        // From the second continuance on, an ordinary State witness may no longer be available.
        if times >= 2, !started, !c.templateKey.hasPrefix("story."), rng.chance(0.2 + 0.1 * Double(min(times, 4))) {
            let candidates = c.witnesses.filter { $0.calledBy == .prosecution && $0.lay == true && $0.name != c.victimName && $0.isDefendant != true }
            if c.witnesses.filter({ $0.calledBy == .prosecution }).count > 1, let gone = candidates.first {
                c.witnesses.removeAll { $0.id == gone.id }
                c.objections.removeAll { $0.witnessID == gone.id }
                notes.append("\(gone.name) (\(gone.role.lowercased())) has moved out of state and can't be found for trial; the State proceeds without that testimony.")
            }
        }
        if times >= 2, let victim = c.victimName, rng.chance(0.6) {
            post(NewsItem(date: c.sessionDate, kind: .community,
                          headline: "After \(times) delays, \(c.defendant.lastName) case is finally called",
                          body: "The case against \(c.defendant.name) in Hollis County Superior Court had been continued \(times) times before it was called this week. \(victim)'s family told reporters they took days off work for every setting. \"We just want it over,\" a relative said.",
                          docket: c.docket, prominence: 1))
            notes.append("\(victim)'s family has written to the court about the delays.")
        }
        if times >= 2 && jailed {
            notes.append("Defense counsel objects to further delay for the record: \(c.defendant.lastName) has been held \(c.background?.custodyDays ?? 0) days awaiting trial (Barker v. Wingo; N.C. Const. art. I, § 18).")
        }
        if !notes.isEmpty {
            entry.note = (entry.note ?? "") + " " + notes.joined(separator: " ")
            c.proceduralNotes.append(contentsOf: notes)
        }
    }

    /// Puts the cases behind the calendar call's rulings on a real calendar: this week, a later week, or (after an
    /// order for arrest or a capacity evaluation) whenever the defendant can be brought to court.
    private func scheduleCalendarCases(_ call: CalendarCall, choices: [UUID: Int], amounts: [UUID: Int], dates: [UUID: Date] = [:], pleaTerms: [UUID: PleaTerms] = [:]) {
        var rng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(call.id.uuidString))
        let heard = SentenceFormat.shortDate(call.date)
        func later(weeks: Int) -> Date {
            // The first day court sits that week: Tuesday when Monday is a holiday.
            CourtCalendar.weekday(onOrAfter: CourtCalendar.monday(onOrAfter: CourtCalendar.calendar.date(byAdding: .day, value: 7 * weeks, to: call.date) ?? call.date))
        }
        /// The trial date the judge had already set for the case being ruled on; a ruling keeps it when it still works.
        var setDate: Date?
        /// Puts the case back on the date the judge set, if it falls on or after `from`. Returns whether it did.
        func keepDate(_ c: CourtCase, note: String, continuances: Int, from: Date) -> Bool {
            guard let setDate, CourtCalendar.calendar.startOfDay(for: setDate) >= CourtCalendar.calendar.startOfDay(for: from) else { return false }
            var entry = DocketEntry(matter: .trial(c), note: note + " The trial stays set for \(SentenceFormat.shortDate(setDate)).")
            entry.continuances = continuances
            scheduled.append(ScheduledMatter(date: setDate, entry: entry))
            scheduled.sort { $0.date < $1.date }
            return true
        }
        func schedule(_ c: CourtCase, _ weeks: Int, _ note: String, _ continuances: Int) {
            setFor(c, weeks: weeks, note: note, continuances: continuances)
        }
        /// Continuances the case being ruled on already had: a ruling never takes the count back to zero.
        var carriedContinuances = 0
        /// Set for trial: the case keeps its trial date if that still works; otherwise it joins the list waiting for the
        /// judge to give it a date, ready from the week given.
        func setFor(_ c: CourtCase, weeks: Int, note: String, continuances requested: Int = 0) {
            let continuances = max(requested, carriedContinuances)
            let ready = later(weeks: weeks)
            if keepDate(c, note: note, continuances: continuances, from: ready) { return }
            awaitCase(c, note: note, on: call.date, earliest: ready,
                      reason: weeks <= 2 ? "The parties need time to prepare" : "Discovery is still being exchanged",
                      continuances: continuances)
        }
        /// An order for arrest plays out: most people are picked up within weeks, some turn themselves in, some run and
        /// are caught months later, often out of state, and a few are never found. The case waits for the arrest.
        func orderForArrest(_ c: CourtCase, missed: String, note: String) {
            log(.warrant, c, on: call.date, "\(missed). Order for arrest issued.")
            var held = c
            if var bg = held.background {
                // The bond the defendant was out on sets the floor for the next one: double a secured bond, or $1,000.
                let old = bg.bondStatus
                let secured = old.range(of: "unsecured", options: .caseInsensitive) == nil && old.range(of: "secured", options: .caseInsensitive) != nil
                let lastSecured = secured ? old.regexRange(of: #"\$[0-9,]+"#, options: .regularExpression)
                    .flatMap { Int(old[$0].dropFirst().replacingOccurrences(of: ",", with: "")) } : nil
                bg.missedCourt = call.date
                bg.ftaMinimumBond = max(1_000, (lastSecured ?? 0) * 2)
                bg.onRelease = false
                bg.custodyDays = max(1, bg.custodyDays)
                bg.bondStatus = "\(missed); order for arrest outstanding. Once served, held on a doubled secured bond."
                held.background = bg
            }
            let cal = CourtCalendar.calendar
            let roll = rng.int(1...100)
            if roll <= 80 {
                let surrendered = roll > 65
                let weeksOut = surrendered ? rng.int(1...3) : rng.int(2...5)
                let arrested = cal.date(byAdding: .day, value: max(1, 7 * weeksOut - rng.int(3...6)), to: call.date) ?? call.date
                let how = surrendered ? "Turned in at the Hollis County jail"
                    : Variety.pick(["Arrested at home by deputies", "Arrested at work by deputies", "Picked up by deputies on a traffic stop",
                                "Arrested by deputies at a relative's house", "Picked up by deputies at a gas station", "Arrested at a relative's house after a tip", "Stopped at a traffic checkpoint and arrested", "Turned in at the jail with a lawyer", "Arrested at a motel by deputies", "Taken into custody at a hospital after treatment"], rng: &rng)
                // The case waits with the order; once served, the defendant comes before the court on bond.
                issueArrestOrder(for: c, issued: call.date, servedOn: arrested, how: how, heldCase: held)
            } else if roll <= 95 {
                let found = cal.date(byAdding: .day, value: rng.int(45...270), to: call.date) ?? call.date
                let how = Variety.pick(["Arrested in South Carolina and returned to Hollis County", "Found in Virginia and extradited",
                                    "Arrested on a traffic stop two counties over", "Caught by the U.S. Marshals fugitive task force",
                                    "Arrested in Georgia on the warrant and returned", "Located in Tennessee and returned on a fugitive warrant", "Found working under another name in Florida", "Arrested by marshals at a relative's home in Virginia", "Picked up in Texas on a traffic stop and extradited"], rng: &rng)
                issueArrestOrder(for: c, issued: call.date, servedOn: found, how: how, heldCase: held)
            } else {
                issueArrestOrder(for: c, issued: call.date, servedOn: .distantFuture, heldCase: held)
                // A defendant who is never found never comes back for trial: the written story was never heard.
                if c.templateKey.hasPrefix("story.") { pleaCredits[c.templateKey, default: 0] += 1 }
            }
        }
        /// To be tried now: today, if the day has room under the judge's limits, or the next day that does.
        func thisWeek(_ c: CourtCase, note: String, continuances requested: Int = 0) {
            let continuances = max(requested, carriedContinuances)
            if keepDate(c, note: note.replacingOccurrences(of: "; the case is tried this week", with: "")
                            .replacingOccurrences(of: "; tried this week", with: ""), continuances: continuances, from: call.date) { return }
            var entry = DocketEntry(matter: .trial(c), note: note)
            entry.continuances = continuances
            if var day = today, hasRoom(on: day.date, for: entry) {
                var c = c
                c.sessionDate = day.date
                entry.matter = .trial(c)
                day.entries.append(entry)
                today = day
            } else {
                entry.note = note.replacingOccurrences(of: "tried this week", with: "set for the next day with room")
                place(entry, from: nextCourtDate)
            }
        }
        for m in call.matters {
            // A matter carried over from an earlier day is dropped when its case has since been tried.
            guard let c = m.pendingCase, !history.contains(where: { $0.docket == c.docket && ($0.kind == nil || $0.kind == "trial" || $0.kind == "reassigned") }) else { continue }
            let choice = choices[m.id] ?? 0
            // A case already set for trial, or waiting for a date, is taken off its old setting; the ruling sets the new one,
            // keeping the judge's date when it still works.
            setDate = scheduled.first { item in if case .trial(let t) = item.entry.matter { return t.id == c.id } else { return false } }?.date
            let previousSetting = scheduled.first { item in if case .trial(let t) = item.entry.matter { return t.id == c.id } else { return false } }
            let previousWait = awaiting.first { $0.courtCase?.id == c.id }
            carriedContinuances = previousSetting?.entry.continuances ?? previousWait?.entry.continuances ?? 0
            scheduled.removeAll { item in if case .trial(let t) = item.entry.matter { return t.id == c.id } else { return false } }
            awaiting.removeAll { $0.courtCase?.id == c.id }
            /// A ruling on bond changes nothing about the trial: the case goes back exactly where it was, its trial date
            /// or its place on the waiting list kept, with the new bond in the file.
            func backInPlace(_ updated: CourtCase, _ weeks: Int, _ note: String, _ n: Int) {
                var c = updated
                c.background?.lastBondMotion = call.date
                if var setting = previousSetting {
                    setting.entry.matter = .trial(c)
                    setting.entry.note = Self.latestBondNote(((setting.entry.note ?? "") + " " + note).trimmingCharacters(in: .whitespaces))
                    scheduled.append(setting)
                    scheduled.sort { $0.date < $1.date }
                } else if var waiting = previousWait {
                    waiting.entry.matter = .trial(c)
                    waiting.entry.note = Self.latestBondNote(((waiting.entry.note ?? "") + " " + note).trimmingCharacters(in: .whitespaces))
                    awaiting.append(waiting)
                } else {
                    setFor(c, weeks: weeks, note: note, continuances: n)
                }
            }
            switch m.kind {
            case .quickPlea where choice != 3 && c.templateKey.hasPrefix("story."):
                // The plea ends this written case without a trial; the story can be told again with new people.
                pleaCredits[c.templateKey, default: 0] += 1
                log(.court, c, on: call.date, "Pleaded guilty at the calendar call; judgment entered: " + (choice == 0 ? "suspended sentence, " + (pleaTerms[m.id] ?? m.suggestedTerms ?? PleaTerms()).summary : (m.options.indices.contains(choice) ? m.options[choice] : "sentence imposed")) + ".")
            case .dismissalMotion:
                if choice == 0 {
                    dismissCase(c, on: call.date, why: "Motion to dismiss granted at the calendar call on \(heard): the State's evidence did not reach the charge.")
                    standing(.dismissedWeakCase, "Dismissed a case the State couldn't prove — \(c.defendant.name)", on: call.date)
                } else {
                    standing(.deniedWeakDismissal, "Denied dismissal of a case the State couldn't prove — \(c.defendant.name)", on: call.date)
                    if c.templateKey.hasPrefix("story.") {
                        var tried = c
                        tried.background?.arraigned = true
                        setFor(tried, weeks: 4, note: "Motion to dismiss denied at the calendar call on \(heard); set for trial.")
                    }
                }
            case .quickPlea where choice == 3:
                // Only written cases are tried before you; a rejected calendar-call plea goes to another session.
                if c.templateKey.hasPrefix("story.") {
                    var tried = c
                    tried.background?.arraigned = true
                    if let picked = dates[m.id] {
                        setTrialDay(tried, picked: picked, callDate: call.date, note: "Plea rejected at the calendar call on \(heard).", rng: &rng)
                    } else {
                        setFor(tried, weeks: 2, note: "Plea rejected at the calendar call on \(heard); set for trial.")
                    }
                }
            case .continuance:
                // The motion says which continuance it would be: the "third" means two came before.
                let before = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh"].firstIndex { m.summary.contains("be the \($0) continuance") } ?? max(1, carriedContinuances)
                if choice == 0 {
                    if before + 1 >= 3 { standing(.repeatedContinuance, "Granted a \(["", "first", "second", "third", "fourth", "fifth", "sixth"][min(6, before + 1)]) continuance — \(c.defendant.name)", on: call.date) }
                    let note = "Continued at the calendar call on \(heard) on the defense's motion."
                    if let picked = dates[m.id] {
                        // The judge picked the new trial day.
                        awaitCase(c, note: note, on: call.date, continuances: before + 1)
                        if let id = awaiting.last?.id { setTrialDate(id, to: picked) }
                    } else {
                        setFor(c, weeks: 4, note: note, continuances: before + 1)
                    }
                } else {
                    standing(.continuanceDenied, "Denied a continuance — \(c.defendant.name)", on: call.date)
                    // Denied: the trial date stands; with none yet, the case is ready now and waits for the judge to set one.
                    let note = "Motion to continue denied at the calendar call on \(heard); ready for trial."
                    if !keepDate(c, note: note, continuances: before, from: call.date) {
                        if let picked = dates[m.id] {
                            // No trial day is set yet: the judge picks one right now.
                            setTrialDay(c, picked: picked, callDate: call.date, note: note, rng: &rng)
                            continue
                        }
                        awaitCase(c, note: note, on: call.date, continuances: before)
                    }
                }
            case .counselWithdrawal:
                if choice <= 1 {
                    var fresh = c
                    let old = c.defenseAttorney.components(separatedBy: ", ").first ?? c.defenseAttorney
                    let retained = c.defenseAttorney.contains("retained")
                    // A hired lawyer is replaced by another hired one, or by the public defender; an appointed one by
                    // another public defender or a private lawyer Indigent Defense Services appoints.
                    let usePD = retained ? choice == 1 : choice == 0
                    if m.summary.contains("accepted a job with the District Attorney") { departedCounsel.insert(old) }
                    let pool = ((usePD ? county?.assistantPDs : county?.privateCounsel) ?? []).filter { !departedCounsel.contains($0) }
                    if let next = pool.filter({ $0 != old }).randomElement(using: &rng) {
                        fresh.defenseAttorney = next + (usePD ? ", Assistant Public Defender" : (retained ? ", retained counsel" : ", appointed counsel"))
                    }
                    let newName = fresh.defenseAttorney.components(separatedBy: ", ").first ?? fresh.defenseAttorney
                    let needs = (m.options.indices.contains(choice) && m.options[choice].contains("six weeks")) ? 6 : 3
                    let replaced = fresh.defenseAttorney != c.defenseAttorney
                    let note = replaced ? "\(old) allowed to withdraw at the calendar call on \(heard); \(newName) \(retained && choice == 0 ? "hired" : "appointed")."
                                        : "\(old)'s motion to withdraw was heard on \(heard), but no other lawyer was available to take the case, so \(old) stays as counsel of record."
                    if let picked = dates[m.id] {
                        // The judge picked the trial day. Too soon for the new lawyer, and the new lawyer asks for more time.
                        let days = CourtCalendar.calendar.dateComponents([.day], from: call.date, to: picked).day ?? 0
                        if days < 7 * needs - 7 {
                            // Too soon for the new lawyer: it will come up when the trial is called.
                            fresh.incidents = (fresh.incidents ?? []) + [Incidents.unpreparedCounsel(fresh, had: max(1, days), needed: 7 * needs,
                                reason: "New counsel came into the case on \(heard), when you allowed \(old) to withdraw.")]
                        }
                        awaitCase(fresh, note: note, on: call.date)
                        if let id = awaiting.last?.id { setTrialDate(id, to: picked) }
                    } else {
                        setFor(fresh, weeks: needs, note: note)
                    }
                } else {
                    // A real conflict comes back when the trial is called.
                    var kept = c
                    if m.petition?.eligible == true {
                        kept.incidents = (kept.incidents ?? []) + [Incidents.conflictedCounsel(kept, reason: m.petition?.reason ?? "")]
                    }
                    let note = "Motion to withdraw denied at the calendar call on \(heard)."
                    if !keepDate(kept, note: note, continuances: 0, from: call.date) {
                        awaitCase(kept, note: note, on: call.date)
                    }
                }
            case .failureToAppear:
                switch choice {
                case 0:
                    standing(.ftaOrderForArrest, "Order for arrest after a missed court date — \(c.defendant.name)", on: call.date)
                    orderForArrest(c, missed: "Failed to appear at the calendar call on \(heard)",
                                   note: "Order for arrest issued at the calendar call on \(heard) after a failure to appear.")
                case 1:
                    if rng.chance(0.6) {
                        var appeared = c
                        if var bg = appeared.background {
                            bg.bondStatus = "Out on bond; missed the morning calendar call on \(heard) but appeared that afternoon."
                            bg.missedCourt = call.date
                            appeared.background = bg
                        }
                        // The missed call is cured; the case goes on as it was. It keeps the trial date the judge already set, or
                        // waits to be given one at a later calendar call.
                        let note = "Missed the morning call on \(heard) but appeared that afternoon; the failure to appear was cured."
                        if !keepDate(appeared, note: note, continuances: carriedContinuances, from: call.date) {
                            awaitCase(appeared, note: note, on: call.date, earliest: later(weeks: 1),
                                      reason: "The defendant missed the morning call and appeared that afternoon", continuances: carriedContinuances)
                        }
                    } else {
                        orderForArrest(c, missed: "Never appeared on \(heard)",
                                       note: "Never appeared on \(heard); order for arrest issued after the calendar call.")
                    }
                default:
                    standing(.ftaExcused, "Excused a missed court date — \(c.defendant.name)", on: call.date)
                    var excused = c
                    excused.background?.missedCourt = call.date
                    setFor(excused, weeks: 3, note: "Continued at the calendar call on \(heard) after a failure to appear; new notice sent.", continuances: 1)
                }
            case .firstAppearance, .bondModification:
                guard let bond = m.bond else { continue }
                // Probable cause: on a case the State can't support, the judge may find none and dismiss.
                if m.kind == .firstAppearance, m.options.indices.contains(choice), m.options[choice].hasPrefix("Find no probable cause") {
                    dismissCase(c, on: call.date, why: "Bond hearing: no probable cause found; the charge was dismissed and the defendant released.")
                    standing(.dismissedWeakCase, "Found no probable cause on a case the State couldn't support — \(c.defendant.name)", on: call.date)
                    continue
                }
                if m.kind == .firstAppearance, choice >= 3, CaseSoundness.of(c) == .weak {
                    standing(.probableCauseOnWeakCase, "Set a bond on a case the State couldn't support — \(c.defendant.name)", on: call.date)
                }
                // A bond hearing saved before every bond type took an amount had four options: promise, a fixed
                // unsecured bond, secured, secured with house arrest.
                var choice = choice
                if m.kind == .firstAppearance && m.options.count == 4 { choice = [0, 2, 3, 4][min(choice, 3)] }
                let picked = amounts[m.id] ?? (m.options.count == 4 && choice == 2 ? bond.moderate : nil) ?? m.suggested(for: choice) ?? bond.moderate
                // Never below the least the law allows for this defendant (a failure to appear sets a floor).
                let set = max(picked, m.amountRange?.lowerBound ?? 0)
                // Only a secured bond has to be posted; a promise, custody release, or unsecured bond releases the
                // defendant on signing.
                let amount: Int
                let monitored: Bool
                var watch: Double? = nil
                let condition: String
                if m.kind == .firstAppearance {
                    amount = choice >= 3 ? set : 0
                    monitored = choice == 4
                    if choice == 1 { watch = 0.7 }
                    condition = ["a written promise to appear", "the condition that a designated person take custody",
                                 "a $\(set.formatted()) unsecured bond", "a $\(set.formatted()) secured bond",
                                 "a $\(set.formatted()) secured bond with electronic house arrest"][min(choice, 4)]
                } else {
                    amount = choice == 1 ? bond.moderate : (choice == 0 || choice == 2 ? set : 0)
                    monitored = choice == 2
                    condition = ["a new $\(set.formatted()) secured bond", "the $\(bond.moderate.formatted()) secured bond left in place",
                                 "a new $\(set.formatted()) secured bond with electronic house arrest", "a $\(set.formatted()) unsecured bond",
                                 "a written promise to appear"][min(choice, 4)]
                }
                // After a first appearance the case goes on to arraignment; a case already arraigned (a defendant
                // back on an order for arrest, or a bond review) waits for its trial date.
                let firstUp = m.kind == .firstAppearance && c.background?.arraigned != true
                func arraign(_ c: CourtCase, _ weeks: Int, _ note: String, _ n: Int) { queueArraignment(c, note: note, on: call.date) }
                // A review that keeps a defendant held without bond changes nothing but the record.
                if m.kind == .bondModification && choice == 1 && (c.background?.bondStatus.hasPrefix("Held without bond") ?? false) {
                    log(.bond, c, on: call.date, "Bond review: kept held without bond.")
                    backInPlace(c, rng.int(5...8), "Kept held without bond at a review on \(heard).", 0)
                    continue
                }
                // Iryna's Law: the judge holds the defendant without bond.
                if m.kind == .firstAppearance && choice == 5 && m.options.count > 5 {
                    var held = c
                    if var bg = held.background {
                        bg.canPost = bond.canPost
                        bg.bondsmanRate = bond.feeRate
                        bg.bondsmanWilling = bond.bondsman
                        bg.bondsmanCeiling = bond.ceiling
                        bg.bondsmanReason = bond.reason
                        bg.stateBondAsk = bond.stateAsk ?? bg.stateBondAsk
                        bg.lastBondMotion = call.date
                        bg.custodyDays = clampedCustodyDays(bg.custodyDays, for: c, on: call.date)
                        bg.onRelease = false
                        bg.heldOnCourtBond = true
                        bg.bondStatus = "Held without bond since \(heard) under Iryna's Law (G.S. 15A-533(b)): the court found no condition of release would reasonably assure the public's safety. In custody for \(bg.custodyDays) day\(bg.custodyDays == 1 ? "" : "s")."
                        held.background = bg
                    }
                    log(.bond, c, on: call.date, "Bond hearing: held without bond under Iryna's Law.")
                    standing(.heldWithoutBond, "Held without bond — \(c.defendant.name), \(c.charges.first?.law.title.lowercased() ?? "")", on: call.date)
                    var kinds = stats.bondKinds ?? [:]
                    kinds["Held without bond", default: 0] += 1
                    stats.bondKinds = kinds
                    (firstUp ? arraign : schedule)(held, rng.int(5...8), "Held without bond since \(heard) under Iryna's Law.", 0)
                    continue
                }
                // A probationer arrested on a new charge stays in the jail on the probation hold whatever bond is set on it.
                if m.kind == .firstAppearance || m.kind == .bondModification, probationHolds[c.defendant.personID.uuidString] == c.docket {
                    var held = c
                    if var bg = held.background {
                        bg.canPost = bond.canPost
                        bg.bondsmanRate = bond.feeRate
                        bg.bondsmanWilling = bond.bondsman
                        bg.bondsmanCeiling = bond.ceiling
                        bg.bondsmanReason = bond.reason
                        bg.stateBondAsk = bond.stateAsk ?? bg.stateBondAsk
                        bg.lastBondMotion = call.date
                        bg.custodyDays = max(1, clampedCustodyDays(bg.custodyDays, for: c, on: call.date))
                        bg.onRelease = false
                        bg.heldOnCourtBond = true
                        let holdSince: String = {
                            // The hold runs from the arrest that stopped the probation clock, however many bond reviews follow.
                            if let stopped = people.first(where: { $0.id == c.defendant.personID })?.probation?.tolledSince {
                                return SentenceFormat.shortDate(stopped)
                            }
                            // A later bond review keeps the date the hold began.
                            let prefix = "Held on a probation hold since "
                            if bg.bondStatus.hasPrefix(prefix), let colon = bg.bondStatus.firstIndex(of: ":") {
                                return String(bg.bondStatus[bg.bondStatus.index(bg.bondStatus.startIndex, offsetBy: prefix.count)..<colon])
                            }
                            return heard
                        }()
                        bg.bondStatus = "Held on a probation hold since \(holdSince): " + (amount > 0 ? "the court set a $\(amount.formatted()) bond on this charge, but it" : "the court would have released on a written promise to appear, but that") + " doesn't free a probationer while the violation is pending. In custody for \(bg.custodyDays) day\(bg.custodyDays == 1 ? "" : "s")."
                        held.background = bg
                    }
                    log(.bond, c, on: call.date, "Bond hearing: held on a probation hold while the probation violation is pending.")
                    (m.kind == .bondModification ? backInPlace : (firstUp ? arraign : schedule))(held, rng.int(5...8), "Held on a probation hold pending the violation hearing.", 0)
                    continue
                }
                decideRelease(c, bond: bond, amount: amount, monitored: monitored, condition: condition, heard: heard, date: call.date,
                              rng: &rng, schedule: m.kind == .bondModification ? backInPlace : (firstUp ? arraign : schedule), watch: watch)
            case .arraignment:
                if choice == 0, let picked = dates[m.id] {
                    setTrialDay(c, picked: picked, callDate: call.date, note: "Arraigned on \(heard); pleaded not guilty.", rng: &rng)
                } else {
                    var arraigned = c
                    arraigned.background?.arraigned = true
                    setFor(arraigned, weeks: 5, note: "Arraigned on \(heard); pleaded not guilty. Trial date to be set.")
                }
            case .motionForRelief:
                guard let relief = m.relief else { continue }
                let options = m.options
                let picked = options.indices.contains(choice) ? options[choice] : ""
                if picked.hasPrefix("Hold an evidentiary hearing") {
                    var heardMotion = relief
                    heardMotion.hearingHeld = true
                    reliefQueue.append(heardMotion)
                } else if picked.hasPrefix("Grant") {
                    vacateForNewTrial(relief, on: call.date, rng: &rng)
                    // The new trial starts from today: time served on the vacated judgment is credited, and no
                    // jail days accrue for the years between the trials.
                    var retrial = relief.retrial
                    retrial.sessionDate = call.date
                    if var bg = retrial.background {
                        // Only someone who was in custody on the vacated judgment is "released"; a probationer stays out.
                        let wasInCustody = bg.isJailed
                        bg.onRelease = true
                        bg.bondStatus = wasInCustody ? "Released when the conviction was vacated on \(heard); awaiting the new trial."
                                                     : "Out of custody when the conviction was vacated on \(heard); awaiting the new trial."
                        retrial.background = bg
                    }
                    creditVacatedTime(&retrial, through: call.date)
                    setFor(retrial, weeks: rng.int(4...8), note: "New trial ordered on your grant of a motion for appropriate relief on \(heard).")
                } else if relief.meritorious {
                    // The innocence commission may still take it up, and the record will show the denial.
                    let judge = lastName(judgeName ?? "")
                    for index in pending.indices where pending[index].vacatesDocket == relief.docket && pending[index].news.kind == .exoneration {
                        pending[index].news.body += " Judge \(judge) had denied a motion for a new trial based on the same evidence."
                    }
                }
            case .searchWarrant:
                guard let w = m.warrant else { continue }
                // Without catch-all language there are two choices: sign (0) or deny (1, the same as 2 below).
                let choice = m.options.count == 2 && choice == 1 ? 2 : choice
                let judge = lastName(judgeName ?? "")
                if choice == 2 {
                    if w.probableCause && rng.chance(0.5) {
                        // A sound application, denied: the detectives build more and come back to another judge.
                        let rebuilt = SearchWarrants.executed(WarrantApplication(kind: w.kind, affiant: w.affiant, agency: w.agency,
                                                                                 applied: call.date, target: w.target, place: w.place,
                                                                                 items: w.items, affidavit: w.affidavit, flaw: .none, offense: w.offense),
                                                              on: c, limited: true, signedBy: rng.pick(NameBank.lastNames), byThisJudge: false)
                        arrestOnWarrant(rebuilt, note: "You denied the first warrant application on \(heard); detectives added surveillance and another judge signed a second one.", rng: &rng)
                    } else if w.probableCause {
                        post(NewsItem(date: call.date, kind: .community, headline: "Investigation stalls after warrant denied",
                                      body: "Detectives with the \(w.agency) say an investigation in \(c.investigation?.facts?.town ?? "the county") has stalled after Judge \(judge) declined to sign a search warrant.",
                                      prominence: 1))
                    }
                    continue
                }
                var warrant = w
                if w.flaw == .unsworn && choice == 0 {
                    // Sworn before the court, the affidavit stands or falls on what it says.
                    var affidavit = w.affidavit
                    if let last = affidavit.last, let end = last.range(of: "asks the court to issue a warrant.") {
                        affidavit[affidavit.count - 1] = String(last[..<end.upperBound]) + " Sworn and subscribed before the court."
                    }
                    warrant = WarrantApplication(kind: w.kind, affiant: w.affiant, agency: w.agency, applied: w.applied, target: w.target,
                                                 place: w.place, items: w.items, affidavit: affidavit, flaw: .none, offense: w.offense)
                }
                let executed = SearchWarrants.executed(warrant, on: c, limited: choice == 1 && w.flaw != .unsworn, signedBy: judge)
                arrestOnWarrant(executed, note: "Arrested when the search warrant you signed on \(heard) was executed.", rng: &rng)
            case .capacity:
                switch choice {
                case 0:
                    // The case leaves the calendar until the hospital reports, about ten weeks out.
                    let cal = CourtCalendar.calendar
                    let found = cal.date(byAdding: .day, value: 7 * rng.int(9...11), to: call.date) ?? call.date
                    // A misdemeanor with a few weeks of exposure can't be held up for a ten-week evaluation: the charge is dismissed
                    // without prejudice (G.S. 15A-1008) rather than leaving the defendant in the hospital longer than any sentence.
                    let misdemeanorDays = c.charges.compactMap { charge in charge.law.ncClass.flatMap { $0.isFelony ? nil : StructuredSentencing.misdemeanorCell($0, level: 3)?.maxDays } }
                    let stay = cal.dateComponents([.day], from: call.date, to: found).day ?? 70
                    if misdemeanorDays.count == c.charges.count, misdemeanorDays.reduce(0, +) < stay {
                        dismissCase(c, on: call.date, why: "Capacity motion: the most the defendant could serve on \(c.charges.count == 1 ? "this misdemeanor" : "these misdemeanors") is \(misdemeanorDays.reduce(0, +)) days, less than the weeks a forensic evaluation takes. The charge was dismissed without prejudice (G.S. 15A-1008) and the defendant released.")
                        break
                    }
                    log(.court, c, on: call.date, "Forensic evaluation ordered at Central Regional Hospital (G.S. 15A-1002). The defendant is taken to the hospital, which counts as custody for time served (G.S. 15-196.1), and is off the jail roster until discharge; the case is off the calendar until the report.")
                    if rng.chance(0.25) {
                        pending.append(PendingEvent(due: found, news: NewsItem(
                            date: found, kind: .community, headline: "\(c.defendant.name) found incapable to proceed",
                            body: "After an evaluation at Central Regional Hospital, \(c.defendant.name) was found incapable of proceeding to trial on \(c.charges.first?.law.title.lowercased() ?? "the charge"). The case is on hold while treatment to restore capacity continues (G.S. 15A-1002).",
                            docket: c.docket)))
                        let restored = cal.date(byAdding: .day, value: 7 * rng.int(14...22), to: found) ?? found
                        holdCase(c, until: restored, reason: "Evaluation, then treatment to restore capacity at Central Regional Hospital",
                                 note: "Found incapable on \(SentenceFormat.shortDate(found)); capacity restored after treatment at Central Regional Hospital. Ready for trial.",
                                 on: call.date)
                    } else {
                        holdCase(c, until: found, reason: "Forensic evaluation at Central Regional Hospital",
                                 note: "Central Regional Hospital found the defendant capable to proceed on \(SentenceFormat.shortDate(found)). Ready for trial.",
                                 on: call.date)
                    }
                case 1:
                    let back = CourtCalendar.calendar.date(byAdding: .day, value: rng.int(18...25), to: call.date) ?? call.date
                    log(.court, c, on: call.date, "Local capacity screening ordered; the case is off the calendar until the report.")
                    holdCase(c, until: back, reason: "Local capacity screening",
                             note: "The local screening found the defendant capable to proceed on \(SentenceFormat.shortDate(back)). Ready for trial.",
                             on: call.date)
                default:
                    thisWeek(c, note: "Found capable at the calendar call; the case is tried this week.")
                }
            default:
                break
            }
        }
        scheduled.sort { $0.date < $1.date }
    }

    /// Motions for a new trial on a docket whose conviction is already gone: still to be filed, or waiting to be heard.
    private func dropRelief(for docket: String) {
        pending.removeAll { $0.reliefMotion?.docket == docket }
        reliefQueue.removeAll { $0.docket == docket }
    }

    /// A conviction vacated for a new trial: it comes off the record, and the person is released if held on it.
    private func vacateForNewTrial(_ relief: ReliefMotion, on date: Date, rng: inout SeededRNG) {
        defer { syncProfileCustody(on: currentDate) }
        pending.removeAll { $0.vacatesDocket == relief.docket && $0.news.kind == .exoneration }
        // The appeal's own new trial, if one is coming, would try the case twice.
        pending.removeAll { $0.news.docket == relief.docket && $0.retrial != nil }
        // A pending appeal from the vacated judgment is moot.
        if let a = appeals.firstIndex(where: { $0.docket == relief.docket && $0.isPending }) {
            let trackerID = appeals[a].id
            appeals[a].decided = date
            appeals[a].result = "Dismissed as moot"
            appeals[a].opinion = "The appeal was dismissed as moot after the trial court vacated the judgment and ordered a new trial."
            pending.removeAll { $0.appealID == trackerID || ($0.news.docket == relief.docket && ($0.news.kind == .appeal || $0.news.headline.hasPrefix("Court of Appeals hears argument"))) }
            if let h = history.firstIndex(where: { $0.appealID == trackerID }) { history[h].appealStatus = "Appeal dismissed as moot" }
        }
        // A violation hearing on probation from the vacated judgment has nothing left to hear.
        func onVacatedProbation(_ entry: DocketEntry) -> Bool {
            if case .hearing(let h) = entry.matter { return h.personID == relief.personID && h.probation.docket == relief.docket }
            return false
        }
        scheduled.removeAll { onVacatedProbation($0.entry) }
        if var day = today { day.entries.removeAll { $0.isOpen && onVacatedProbation($0) }; today = day }
        guard let index = people.firstIndex(where: { $0.id == relief.personID }) else { return }
        people[index].stayAwayOrders?.removeAll { $0.docket == relief.docket }
        people[index].removePriors { $0.docket == relief.docket }
        if people[index].probation?.docket == relief.docket {
            // Another docket's probation that was merged into the term keeps running.
            if var kept = people[index].probation, let other = kept.alsoDockets?.first {
                kept.docket = other
                kept.alsoDockets = Array((kept.alsoDockets ?? []).dropFirst())
                people[index].probation = kept
            } else { people[index].probation = nil }
        } else if var kept = people[index].probation, kept.alsoDockets?.contains(relief.docket) == true {
            kept.alsoDockets = kept.alsoDockets?.filter { $0 != relief.docket }
            people[index].probation = kept
        }
        if people[index].pendingPostRelease?.docket == relief.docket { people[index].pendingPostRelease = nil }
        if people[index].postRelease?.docket == relief.docket { people[index].postRelease = nil }
        let held = people[index].custodyDocket
        if people[index].status == .incarcerated && (held == nil || held == relief.docket || held == relief.docket + " (PV)") {
            releaseFromCustody(index, on: date, announce: false, rng: &rng)
        } else if people[index].status == .probation && people[index].probation == nil {
            people[index].status = .free
        }
        post(NewsItem(date: date, kind: .community, headline: "Judge orders new trial for \(relief.personName)",
                      body: "Citing newly discovered evidence, Judge \(lastName(judgeName ?? "")) vacated the conviction of \(relief.personName) for \(relief.offense.lowercased()) and ordered a new trial.",
                      docket: relief.docket, prominence: 2))
    }

    /// What follows from conditions of release: a defendant who can post goes home, and may miss court or be
    /// arrested again; one who can't sits in jail until trial, and that time counts.
    private func decideRelease(_ c: CourtCase, bond: BondFacts, amount: Int, monitored: Bool, condition: String, heard: String,
                               date: Date, rng: inout SeededRNG, schedule: (CourtCase, Int, String, Int) -> Void, watch supervision: Double? = nil) {
        var held = c
        guard var bg = held.background else { schedule(c, rng.int(5...8), "Set for trial on \(heard).", 0); return }
        // The order for arrest has been answered; the next bond hearing on this case is an ordinary one.
        bg.servedOrder = nil
        bg.canPost = bond.canPost
        bg.bondsmanRate = bond.feeRate
        bg.bondsmanWilling = bond.bondsman
        bg.bondsmanCeiling = bond.ceiling
        bg.bondsmanReason = bond.reason
        bg.stateBondAsk = bond.stateAsk ?? bg.stateBondAsk
        // A bond motion has now been heard; the next one isn't filed for six weeks.
        bg.lastBondMotion = date
        let kind = condition.contains("promise") ? "Written promise" : (condition.contains("custody of") || condition.hasPrefix("release to") || condition.contains("designated")) ? "Custody release"
            : condition.contains("unsecured") ? "Unsecured bond" : condition.contains("house arrest") ? "Secured bond with house arrest" : "Secured bond"
        var kinds = stats.bondKinds ?? [:]
        kinds[kind, default: 0] += 1
        stats.bondKinds = kinds
        let money = bond.money
        let charge = c.charges.first?.law
        let violentFelony = c.charges.contains { Corrections.soundsViolent($0.law.title) && ($0.law.ncClass?.isFelony ?? false) }
        let minor = !c.charges.contains { Corrections.soundsViolent($0.law.title) }
            && !c.charges.contains { [.A, .B1, .B2, .C, .D, .E, .F, .G].contains($0.law.ncClass ?? .I) }
        let who = "\(c.defendant.name), \(charge?.title.lowercased() ?? "the charges")"
        // The ruling is weighed against what each side asked: at or above the State's figure, or monitored, the judge did what the State
        // wanted; between the two asks, the judge split it; the defense gets no complaint when the bond is what it asked for.
        let stateFigure = bond.stateAsk ?? bond.high
        let defenseFigure = bond.defenseAsk
        let followedState = amount > 0 && (monitored || amount >= Int(Double(stateFigure) * 0.85))
        // Where the bond sits between what the two sides asked decides who gains and who loses: the middle is neutral, the State's
        // figure pleases the State and costs with the defense bar, the defense's figure does the opposite. A small gap between the asks
        // means little was at stake, so the swing shrinks with it.
        var bondPositionRule: (StandingRule, String)?
        if let d = defenseFigure, stateFigure != d {
            let lo = Double(min(d, stateFigure)), hi = Double(max(d, stateFigure))
            let position = (Double(amount) - lo) / (hi - lo)
            let s = max(-1.25, min(1.25, (position - 0.5) * 2)) * (stateFigure > d ? 1 : -1)
            let weight = min(1.0, (hi - lo) / max(1.0, 0.3 * hi))
            if abs(s) >= 0.15, weight * abs(s) >= 0.1 {
                // How far toward the State's figure the ruling went: all the way is "what it asked", not just "closer".
                let towardState = stateFigure > d ? position : 1 - position
                let line: String
                if towardState >= 0.9 { line = "Gave the State what it asked on bond — \(who)" }
                else if towardState <= 0.1 { line = "Gave the defense what it asked on bond — \(who)" }
                else { line = s > 0 ? "Set the bond closer to the State's ask — \(who)" : "Set the bond closer to the defense's ask — \(who)" }
                bondPositionRule = (.bondPosition(s * weight), line)
            }
        }
        if money.canMake(amount) {
            if violentFelony {
                let rule: StandingRule = amount == 0 ? .releasedViolentNoMoney
                    : (followedState ? .releasedViolentFollowingState : (monitored ? .releasedViolentMonitored : .releasedViolentOnBond))
                standing(rule, "Released on \(kind.lowercased()) — \(who)", on: date)
            } else if amount == 0 {
                standing(.releasedLowRisk, "Released on \(kind.lowercased()) — \(who)", on: date)
            }
            if let (rule, why) = bondPositionRule { standing(rule, why, on: date) }
            let viaBondsman = money.throughBondsman(amount)
            log(.bond, c, on: date, condition.hasPrefix("release to") ? "Bond hearing: released to" + condition.dropFirst("release to".count) + "." : "Bond hearing: released on \(condition).")
            if c.background?.isJailed == true {
                log(.jailOut, c, on: date, viaBondsman ? "Posted bond through a bail bondsman (a $\(money.fee(on: amount).formatted()) fee) and left the jail."
                    : (amount == 0 ? "Signed the release order and left the jail." : "Posted bond and left the jail."))
            }
            // The days already spent in jail stay as credit; the clock stops while the defendant is out.
            bg.onRelease = true
            bg.heldOnCourtBond = false
            bg.bondStatus = "Released on \(condition) on \(heard)" + (viaBondsman ? ", posted through a bail bondsman for a $\(money.fee(on: amount).formatted()) fee." : ".")
            held.background = bg
            // House arrest makes running and new arrests less likely.
            let watch = supervision ?? (monitored ? 0.4 : 1.0)
            let cal = CourtCalendar.calendar
            if rng.chance(bond.danger * watch) {
                let weeksOut = rng.int(1...3)
                let arrested = cal.date(byAdding: .day, value: 7 * weeksOut, to: date) ?? date
                let rearrestHeadline = NewsDesk.rearrestHeadline(c.defendant.name, rng: &rng)
                let rearrestBody = "\(c.defendant.name), released on \(condition) by Judge \(lastName(judgeName ?? "")), was arrested again this week, according to the \(county?.sheriffsOffice ?? "Sheriff's Office"). The new charge is pending in district court."
                recordFallout(c, kind: "rearrest", condition: condition, on: arrested)
                // Out until the new arrest; the case goes on as usual meanwhile.
                pendingRearrests.append(PendingRearrest(caseID: c.id, date: cal.startOfDay(for: arrested),
                    status: "Released on \(condition), then arrested on a new charge on \(SentenceFormat.shortDate(arrested)); bond revoked.",
                    arrestText: "Arrested on a new charge while out on bond; bond revoked.", jailText: "Back in the jail, held on the revoked bond.",
                    note: "Bond revoked after a new arrest while on release.", followedState: followedState,
                    newsHeadline: rearrestHeadline, newsBody: rearrestBody))
                schedule(held, rng.int(5...8), "On release since \(heard).", 0)
            } else if rng.chance(bond.flightRisk * watch) {
                let weeksOut = rng.int(3...6)
                let arrested = cal.date(byAdding: .day, value: 7 * weeksOut, to: date) ?? date
                // A failure to appear doubles the bond (G.S. 15A-544.3; local bond policy).
                let doubled = max(1_000, amount * 2)
                recordFallout(c, kind: "missed court", condition: condition, on: arrested)
                // Out until the missed court date catches up with the defendant; the case goes on as usual meanwhile.
                pendingRearrests.append(PendingRearrest(caseID: c.id, date: cal.startOfDay(for: arrested),
                    status: "Released on \(condition); missed a court date and was arrested on an order for arrest on \(SentenceFormat.shortDate(arrested)). \(amount > 0 ? "Bond doubled to" : "Bond set at") $\(doubled.formatted()) secured.",
                    arrestText: "Missed a court date; arrested on an order for arrest. \(amount > 0 ? "Bond doubled to" : "Bond set at") $\(doubled.formatted()).", jailText: "Back in the jail on the \(amount > 0 ? "doubled" : "new") bond.",
                    note: "Missed a court date after release; arrested on an order for arrest.", bond: doubled))
                schedule(held, rng.int(5...8), "On release since \(heard).", 0)
            } else {
                schedule(held, rng.int(5...8), "On release since \(heard).", 0)
            }
        } else {
            log(.bond, c, on: date, "Bond hearing: \(condition); couldn't post it. Held in the jail.")
            bg.custodyDays = clampedCustodyDays(bg.custodyDays, for: c, on: date)
            bg.onRelease = false
            bg.heldOnCourtBond = true
            stats.bondsNotPosted = (stats.bondsNotPosted ?? 0) + 1
            if violentFelony {
                standing(.heldViolent, "Held on a bond they couldn't post — \(who)", on: date)
            } else if minor {
                // A bond at or below what the defense itself asked is not a complaint; one between the asks is a small one; only a bond
                // at or above the State's figure that the defendant can't make counts as holding someone for being poor.
                if let d = defenseFigure, amount <= d {
                    // The defense got what it asked for.
                } else if bond.flightRisk >= 0.3 || bond.danger >= 0.2 {
                    // A real flight or safety risk justifies a bond the defendant can't make.
                } else if amount >= stateFigure {
                    standing(.heldOnUnaffordableBond, "Held on a bond they couldn't post — \(who)", on: date)
                }
            }
            if let (rule, why) = bondPositionRule { standing(rule, why, on: date) }
            bg.bondStatus = "Held on \(condition) set on \(heard); unable to post it. In custody for \(bg.custodyDays) day\(bg.custodyDays == 1 ? "" : "s")."
            held.background = bg
            // A defendant already held keeps the original custody date; the review only changes the bond.
            let wasHeld = c.background?.isJailed == true && c.background?.onRelease != true
            let since = wasHeld ? (caseLog.last { $0.docket == c.docket && $0.kind == .jailIn }.map { SentenceFormat.shortDate($0.date) } ?? heard) : heard
            schedule(held, rng.int(5...8), wasHeld ? "In custody since \(since): couldn't post \(condition) (bond reviewed \(heard))."
                                                 : "In custody since \(heard): couldn't post \(condition).", 0)
        }
    }

    /// How many times a matter on this week's calendar has already been continued.
    func continuances(of matterID: UUID) -> Int {
        today?.entries.first { $0.matterID == matterID }?.continuances ?? 0
    }

    /// Brings a defendant's record up to date before a case is heard again.
    private func refreshDefendant(_ c: inout CourtCase) {
        guard let person = person(c.defendant.personID) else { return }
        c.defendant.priors = person.priors
        c.defendant.probation = person.status == .probation ? person.probation : nil
        c.defendant.postRelease = person.status == .incarcerated ? nil : person.postRelease
        c.defendant.violations = person.violations
        c.defendant.history = person.appearances
        c.defendant.age = person.age(on: c.sessionDate)
    }

    func completeCalendar(_ call: CalendarCall, choices: [UUID: Int], amounts: [UUID: Int] = [:], dates: [UUID: Date] = [:], pleaTerms: [UUID: PleaTerms] = [:]) {
        defer { syncProfileCustody(on: currentDate) }
        Breadcrumbs.note("calendar call, \(call.matters.count) matters")
        // The record of what was decided, for the Calendar tab in Records.
        var reactionLines: [String] = []
        for m in call.matters {
            let choice = choices[m.id] ?? 0
            var ruling = m.options.indices.contains(choice) ? m.options[choice] : "Ruled on"
            if let amount = amounts[m.id] ?? m.suggested(for: choice) {
                ruling = ruling.replacingOccurrences(of: "an amount you set", with: "$\(amount.formatted())")
            }
            if m.kind == .quickPlea, choice == 0 { ruling = "Accept the plea; suspended sentence, " + (pleaTerms[m.id] ?? m.suggestedTerms ?? PleaTerms()).summary }
            calendarLog.insert(CalendarRuling(date: call.date, kind: m.kind, personName: m.personName, docket: m.docket,
                                              summary: m.summary, ruling: ruling), at: 0)
            if m.kind == .ethics, let line = applyEthics(m, choice: choice, on: call.date) { reactionLines.append("Judicial conduct: " + line) }
            if m.kind == .quickPlea, let wrinkle = m.colloquy, choice != 3,
               let line = applyColloquy(m, wrinkle, handled: pleaTerms[m.id]?.colloquyHandled == true, on: call.date) {
                reactionLines.append("Plea colloquy: " + line)
            }
            if m.kind == .pleaColloquy || m.kind == .jurySelection, let line = applyProceeding(m, choice: choice, on: call.date) {
                reactionLines.append((m.kind == .pleaColloquy ? "Plea colloquy: " : "Jury selection: ") + line)
            }
            // The family's reaction when a ruling goes against what the victim asked for.
            if let wish = m.victimWish, let c = m.pendingCase, let victim = c.victimName,
               let satisfied = VictimStatement.satisfied(wish: wish, kind: m.kind, choice: choice), !satisfied {
                var vrng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(m.docket + "victim"))
                reactionLines.append(VictimStatement.disappointment(victim: victim, defendant: c.defendant.lastName, kind: m.kind, died: Consequences.victimDied(c), rng: &vrng))
                if vrng.chance(0.3) { standing(.publicReaction(-1), "A victim's family left disappointed — \(c.defendant.lastName)", on: call.date) }
            }
            // The lawyers remember how the judge ruled, and whose request was granted.
            if let entry = JudgeMemory.entry(for: m, choice: choice, amount: amounts[m.id], on: call.date) {
                memory.record(entry)
                if let c = m.pendingCase {
                    noteAsk(c.prosecutor, prosecutor: true, won: entry.stateWon)
                    noteAsk(c.defenseAttorney, prosecutor: false, won: entry.defenseWon)
                }
            }
        }
        if calendarLog.count > 600 { calendarLog.removeLast(calendarLog.count - 600) }
        guard let county, let judgeName, stillOpen(call.id) else { return }
        let result = CalendarCalls.resolve(call, choices: choices, amounts: amounts, pleaTerms: pleaTerms, judgeName: judgeName, county: county)
        if !call.isBondSession { happened(.calendarCall(matters: call.matters.count)) }
        for newcomer in result.newPeople {
            // A returning defendant who pleads keeps one record.
            if let index = people.firstIndex(where: { $0.id == newcomer.id }) {
                people[index].priors.append(contentsOf: newcomer.priors.filter { prior in !people[index].priors.contains { $0.docket == prior.docket && $0.offense == prior.offense } })
                people[index].appearances.append(contentsOf: newcomer.appearances)
                // A plea that ends in probation never wipes out a commitment the person is already serving.
                let servingTime = people[index].status == .incarcerated && (people[index].releaseDate ?? .distantPast) > currentDate
                if (newcomer.status != .free || people[index].status == .free) && !(servingTime && newcomer.status != .incarcerated) {
                    people[index].status = newcomer.status
                    people[index].releaseDate = newcomer.releaseDate ?? people[index].releaseDate
                    people[index].releaseNote = newcomer.releaseNote ?? people[index].releaseNote
                }
                if var term = newcomer.probation {
                    // A stopped term held for this very case stays the person's probation until its violation is heard right after.
                    if let earlier = people[index].probation, earlier.docket != term.docket, earlier.tolledSince != nil,
                       let holdDocket = probationHolds[newcomer.id.uuidString], newcomer.appearances.contains(where: { $0.docket == holdDocket }) {
                        var kept = earlier
                        kept.ends = max(kept.ends, term.ends)
                        kept.suspendedSentence += "; also placed on probation in \(holdDocket) (\(term.suspendedSentence))"
                        kept.conditions = Array(Set((kept.conditions ?? []) + (term.conditions ?? []))).sorted()
                        kept.supervised = (kept.supervised ?? true) || (term.supervised ?? true)
                        kept.activeMonths = max(kept.activeMonths, term.activeMonths)
                        term = kept
                    } else if let earlier = people[index].probation, earlier.docket != term.docket {
                        term.ends = max(term.ends, earlier.ends)
                        term.suspendedSentence += "; also on probation in \(earlier.docket) (\(earlier.suspendedSentence))"
                        term.conditions = Array(Set((term.conditions ?? []) + (earlier.conditions ?? []))).sorted()
                        term.supervised = (term.supervised ?? true) || (earlier.supervised ?? true)
                        term.activeMonths = max(term.activeMonths, earlier.activeMonths)
                        term.alsoDockets = Array(Set((term.alsoDockets ?? []) + (earlier.alsoDockets ?? []) + [earlier.docket])).sorted()
                    }
                    people[index].probation = term
                }
                if let prs = newcomer.pendingPostRelease { people[index].pendingPostRelease = prs }
                if let prs = newcomer.postRelease { people[index].postRelease = prs }
            } else {
                people.append(newcomer)
            }
        }
        // A plea that decides the case a probation hold was waiting on ends that hold and files the violation.
        for newcomer in result.newPeople {
            guard let holdDocket = probationHolds[newcomer.id.uuidString],
                  let appearance = newcomer.appearances.first(where: { $0.docket == holdDocket }) else { continue }
            endNewCaseHold(personID: newcomer.id, docket: holdDocket, offense: appearance.charges.lowercased(),
                           seed: SeededRNG.stableHash(holdDocket), convicted: true)
        }
        // Someone the judge terminates from treatment court goes to a violation hearing on the probation.
        for m in call.matters where m.kind == .treatmentReview && m.options.count == 4 && choices[m.id] == 3 {
            guard let person = people.first(where: { $0.id == m.personID }), person.probation != nil, !hasHearingSet(for: person.id) else { continue }
            var vrng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(m.docket + "tc"))
            fileViolationReport(person, text: "terminated from \(m.review?.program ?? "treatment court") for repeated setbacks: \(m.summary)",
                                contact: false, note: "Violation report filed after termination from \(m.review?.program ?? "treatment court").",
                                on: call.date, rng: &vrng)
        }
        for (id, update) in result.updates {
            if let index = people.firstIndex(where: { $0.id == id }) {
                let wasHeld = people[index].status == .incarcerated
                update(&people[index])
                // A CRV ordered at the calendar call is now the commitment in effect.
                if !wasHeld && people[index].status == .incarcerated { people[index].custodyDocket = people[index].appearances.last?.docket }
            }
        }
        // A plea is a conviction: the person's file keeps the profile this case showed, and a licensed trade answers to its board.
        for m in call.matters where m.kind == .quickPlea && choices[m.id] != 3 {
            guard let index = people.firstIndex(where: { $0.id == m.personID }), let c = m.pendingCase else { continue }
            if people[index].profile == nil, let profile = c.defendant.profile {
                people[index].profile = profile
                people[index].profileVersion = (people[index].profileVersion ?? 0) + 1
            }
            let entered = choices[m.id] != 1
            applyProfessionalConsequences(personIndex: index, courtCase: c, felony: m.isFelony, entered: entered)
        }
        for newcomer in result.newPeople where newcomer.status == .incarcerated {
            if let index = people.firstIndex(where: { $0.id == newcomer.id }) {
                people[index].custodyDocket = newcomer.appearances.last?.docket
            }
        }
        pending.append(contentsOf: result.pending)
        scheduleCalendarCases(call, choices: choices, amounts: amounts, dates: dates, pleaTerms: pleaTerms)
        clerkSetsWaitingTrials()
        stats.activeSentences += result.activeSentences
        stats.suspendedSentences += result.suspendedSentences
        stats.probationCompleted += result.probationCompleted
        // Where each case went: tried this week, or set for a later date.
        var placed: [String] = []
        for m in call.matters where m.pendingCase != nil {
            if m.kind == .quickPlea, choices[m.id] == 3, m.pendingCase?.templateKey.hasPrefix("story.") != true {
                placed.append("\(m.personName): plea rejected; set for trial before another judge in a later session.")
            } else if let entry = today?.entries.first(where: { if case .trial(let c) = $0.matter { return c.defendant.personID == m.personID } else { return false } }), entry.isOpen {
                placed.append("\(m.personName): on today's docket.")
            } else if let set = scheduled.first(where: { if case .trial(let c) = $0.entry.matter { return c.defendant.personID == m.personID } else { return false } }) {
                placed.append("\(m.personName): set for trial on \(SentenceFormat.shortDate(set.date)).")
            } else if let wait = awaiting.first(where: { $0.courtCase?.defendant.personID == m.personID }) {
                placed.append("\(m.personName): waiting for you to set a trial date" + (wait.earliest.map { "; ready from \(SentenceFormat.shortDate($0))" } ?? "") + ".")
            }
        }
        lastCalendarResults = result.lines + reactionLines + (placed.isEmpty ? [] : ["Where the cases went:"] + placed)
        history.insert(CaseRecord(docket: call.isBondSession ? "Bond hearings" : "Calendar call",
                                  caption: call.isBondSession ? call.sessionTitle : "Administrative calendar call",
                                  headline: "\(call.matters.count) matters", category: .procedure, date: currentDate,
                                  defendantID: UUID(), outcome: "\(call.matters.count) matters handled", judgments: result.lines,
                                  returningDefendant: false, appealStatus: nil, kind: "calendar"), at: 0)
        let pleas = result.newPeople.count
        if !call.isBondSession {
        if call.matters.count >= 5 {
        post(NewsItem(date: currentDate, kind: .community,
                      headline: "Judge \(lastName(judgeName)) works through crowded calendar",
                      body: "At an administrative session of Hollis County Superior Court, Judge \(lastName(judgeName)) handled \(call.matters.count) matters" + (pleas > 0 ? ", including \(pleas) guilty plea\(pleas == 1 ? "" : "s")." : "."),
                      prominence: 1))
        }
        }
        finishEntry(matterID: call.id, outcome: "\(call.matters.count) matters handled")
        save()
    }

    private func makeViolationHearing(date: Date, excluding used: inout Set<UUID>, rng: inout SeededRNG) -> ViolationHearing? {
        guard let county else { return nil }
        let recentCutoff = CourtCalendar.calendar.date(byAdding: .day, value: -45, to: date) ?? date
        // Nobody racks up violations in their first two months: there has to be time to miss visits, fail screens, or fall behind.
        let settledCutoff = CourtCalendar.calendar.date(byAdding: .day, value: -60, to: date) ?? date
        let candidates = people.filter { person in
            // Only a supervised probationer has an officer to file a violation report.
            person.status == .probation
                && (person.probation?.imposedInThisCourt ?? false)
                && (person.probation.flatMap { ViolationHearings.probationStart(person, $0) } ?? .distantPast) < settledCutoff
                && (person.lastReleased ?? .distantPast) < settledCutoff
                && (person.probation?.supervised ?? true)
                && person.probation?.tolledSince == nil
                && (person.appearances.last?.date ?? .distantPast) < recentCutoff
                && !used.contains(person.id)
        }
        // Who breaks probation follows who they are: a first offender usually keeps the conditions; someone with a long
        // record and a pull toward trouble usually doesn't.
        let risks = candidates.map { person -> Double in
            let base = person.probation?.violationRisk ?? 0.15
            let others = person.priors.filter { $0.docket == nil || $0.docket != person.probation?.docket }
            let felonies = others.filter { $0.ncClass.isFelony }.count
            let record: Double
            switch others.count {
            case 0: record = 0.25
            case 1...2: record = 0.8
            case 3...5: record = 1.4
            default: record = 1.9
            }
            return base * (record + 0.15 * Double(min(3, felonies))) * (0.6 + person.propensity * 1.4)
        }
        let total = risks.reduce(0, +)
        // Officers carrying too many cases catch fewer violations.
        guard total > 0, rng.chance(min(0.7, total * 0.5 / max(1, probationOverload))) else { return nil }
        var target = Double.random(in: 0..<total, using: &rng)
        var chosen = candidates[candidates.count - 1]
        for (person, risk) in zip(candidates, risks) {
            target -= risk
            if target <= 0 { chosen = person; break }
        }
        used.insert(chosen.id)
        return ViolationHearings.make(person: chosen, county: county, date: date, seed: rng.next())
    }

    func completeHearing(_ hearing: ViolationHearing, outcome: HearingOutcome) {
        defer { syncProfileCustody(on: currentDate) }
        guard stillOpen(hearing.id) else { return }
        happened(.hearingHeld(name: hearing.personName, revoked: outcome.status == .incarcerated))
        let appearance = PersonRecord.Appearance(docket: hearing.probation.docket + " (PV)", date: currentDate,
                                                 charges: "Probation violation", outcome: outcome.appearance)
        if let index = people.firstIndex(where: { $0.id == hearing.personID }) {
            // Probation revoked for someone already serving a sentence: the activated sentence runs after it (G.S. 15A-1354(a)).
            var releaseDate = outcome.releaseDate
            var releaseNote = outcome.releaseDate == nil ? nil : outcome.lines.first
            let before = people[index]
            if outcome.status == .incarcerated, outcome.probation == nil, before.status == .incarcerated,
               let earlier = before.releaseDate, earlier > currentDate, earlier != .distantFuture, let activated = outcome.releaseDate {
                releaseDate = earlier.addingTimeInterval(activated.timeIntervalSince(currentDate))
                releaseNote = "Consecutive to the sentence being served in \(before.custodyDocket ?? "the other case"); the activated sentence follows it."
            }
            // A hearing that doesn't revoke never frees someone who is serving another sentence (a plea imposed at the calendar call, say).
            let servingOther = before.status == .incarcerated && outcome.status != .incarcerated
                && (before.releaseDate ?? .distantPast) > currentDate && before.releaseDate != .distantFuture
            if servingOther {
                people[index].status = before.status
                people[index].releaseDate = before.releaseDate
                people[index].releaseNote = before.releaseNote
            } else {
                people[index].status = outcome.status
                people[index].releaseDate = releaseDate
                people[index].releaseNote = releaseNote
                people[index].custodyDocket = outcome.status == .incarcerated ? appearance.docket : nil
            }
            // Probation that was stopped by a new arrest resumes, extended by the days lost, unless the violation is still being held.
            var resumed = outcome.probation
            if var term = resumed, let since = term.tolledSince, !outcome.holdForNewCase {
                let lost = max(0, CourtCalendar.calendar.dateComponents([.day], from: since, to: currentDate).day ?? 0)
                term.ends = CourtCalendar.calendar.date(byAdding: .day, value: lost, to: term.ends) ?? term.ends
                term.tolledSince = nil
                resumed = term
            }
            people[index].probation = resumed
            people[index].propensity = min(0.85, max(0.03, people[index].propensity + outcome.propensityChange))
            if let violation = outcome.violation { people[index].violations = (people[index].violations ?? []) + [violation] }
            // A revoked conditional discharge enters the conviction; an activated felony term carries supervision after release.
            people[index].addPriors(outcome.newPriors)
            if let prs = outcome.pendingPostRelease { people[index].pendingPostRelease = prs }
            people[index].appearances.append(appearance)
            // Held for the new case, or serving a revoked sentence: the hold stays until that case is decided. Anything else ends it.
            let servingRevoked = outcome.status == .incarcerated && outcome.probation == nil
            if !outcome.holdForNewCase && !servingRevoked { liftProbationHold(personID: hearing.personID, on: currentDate) }
            // Someone sent to jail by the hearing is booked in: the case timeline shows the stay begin as well as end.
            if outcome.status == .incarcerated {
                log(.jailIn, personID: hearing.personID, name: hearing.personName, docket: appearance.docket, on: currentDate,
                    "Booked into the \(county?.name ?? "county") jail on the order from the probation violation hearing.")
            }
        }
        history.insert(CaseRecord(docket: hearing.probation.docket + " (PV)", caption: "Probation violation: \(hearing.personName)",
                                  headline: "Probation violation hearing", category: .procedure, date: currentDate,
                                  defendantID: hearing.personID, outcome: outcome.appearance, judgments: outcome.lines,
                                  returningDefendant: true,
                                  appealStatus: outcome.pending.contains(where: { $0.news.kind == .appeal }) ? "Appeal pending" : nil,
                                  kind: "hearing"), at: 0)
        if outcome.status == .incarcerated && outcome.probation == nil { stats.probationRevoked += 1 }
        var item = outcome.news
        item.date = currentDate
        post(item)
        pending.append(contentsOf: trackAppeals(outcome.pending, docket: hearing.probation.docket + " (PV)",
                                                caption: "State v. \(hearing.personName) (probation violation)",
                                                personID: hearing.personID, appellant: "the probationer", plea: false,
                                                grounds: outcome.lines.filter { $0.hasPrefix("Note:") }.map { String($0.dropFirst(6)) },
                                                groundErrors: outcome.lines.filter { $0.hasPrefix("Note:") }.map { _ in true }))
        finishEntry(matterID: hearing.id, outcome: outcome.appearance)
        save()
    }

    /// A new case for the calendar.
    private func generateCase(date: Date, rng: inout SeededRNG, excluding used: inout Set<UUID>, storySlot: Bool = true,
                              categories: Set<LawCategory>? = nil, allowMurder: Bool = true, announce: Bool = true,
                              followUp: Reoffense? = nil, generic: Bool = false, incidentDaysAgo: Int? = nil,
                              arrestOn: Date? = nil, residentDefendant: Resident? = nil) -> CourtCase? {
        guard let county, let judgeName else { return nil }
        // A written case brings its own defendant; returning defendants come back through calendar matters and follow-ups.
        var returning = followUp.flatMap { person($0.personID) } ?? (storySlot && followUp == nil ? callbackDefendant(rng: &rng, date: date) : pickReturningDefendant(rng: &rng, date: date))
        if followUp == nil, let person = returning, used.contains(person.id) { returning = nil }
        var context = CaseGenerator.Context(county: county, judgeName: judgeName, date: date,
                                            docketSequence: docketSequence, recentTemplateKeys: recentTemplates,
                                            usedSignatures: Set(usedSignatures), returning: returning,
                                            usedBackgrounds: Set(people.map(\.background)), storySlot: followUp == nil && storySlot,
                                            categories: categories, allowMurder: allowMurder)
        context.generic = generic
        var heard: [String: Int] = [:]
        for signature in usedSignatures { if let bar = signature.firstIndex(of: "|") { heard[String(signature[..<bar]), default: 0] += 1 } }
        context.tellingCounts = heard
        // A story that ended in an accepted plea counts as unheard again; its next telling is still the next one.
        for (key, credit) in pleaCredits { if let n = heard[key] { heard[key] = max(0, n - credit) } }
        context.heardCounts = heard
        context.departedCounsel = departedCounsel
        context.incidentDaysAgo = incidentDaysAgo
        context.arrestOn = arrestOn
        // Names the county already knows; new people never share them.
        var reserved = Set(residents.map(\.name)).union(living.owners.values).union(officerRecords.keys)
        reserved.formUnion(Gazetteer.regulars(for: county).values)
        // Everyone already in the world, past defendants included: a new person never shares a full name with them.
        // (A returning defendant or a former witness charged later keeps their own name; that's the same person.)
        Profile.measure("gen: namesInPlay") { reserved.formUnion(namesInPlay()) }
        context.reservedNames = reserved
        // A resident charged now must not already be a defendant elsewhere in the county (two arrests the same week could
        // both pick the same resident, or the resident may already be on the docket as someone else's case).
        let defendantsInPlay = Profile.measure("gen: defendantNamesInPlay") { defendantNamesInPlay() }
        context.residentDefendant = residentDefendant.flatMap { defendantsInPlay.contains($0.name) ? nil : $0 }.map { ResidentRef(name: $0.name, town: $0.town, occupation: $0.occupation, lastCaption: nil) }
        context.residents = residents.filter { !$0.deceased }.map { r in
            ResidentRef(name: r.name, town: r.town, occupation: r.occupation,
                        lastCaption: r.roles.last(where: { $0.part != "Victim" })?.caption)
        }
        if followUp == nil { context.director = Profile.measure("gen: directorSnapshot") { directorSnapshot() } }
        if let followUp {
            context.forcedTemplateKeys = followUp.templateKeys
            context.victimOverride = followUp.victimName
            context.incidentDaysAgo = CourtCalendar.calendar.dateComponents([.day], from: followUp.incident, to: date).day
            context.priorOffense = followUp.priorOffense
            context.priorDate = followUp.priorDate
            context.avoidTemplateKeys = Set(people.first { $0.id == followUp.personID }?.followUpKeys ?? [])
        } else if let r = returning, let since = [r.appearances.last?.date, r.releaseDate].compactMap({ $0 }).max() {
            // A new offense by someone with a history comes after their last court date and any time they served.
            let avail = CourtCalendar.calendar.dateComponents([.day], from: since, to: date).day ?? 0
            context.incidentDaysAgo = max(10, min(context.incidentDaysAgo ?? rng.int(150...330), avail - 7))
        }
        let announce = announce && followUp == nil
        // Draw a few candidates, cut lines that don't fit, and keep the one that holds together and reads newest.
        let recent = Set(recentLineKeys)
        var best: (score: Int, value: CourtCase)?
        for _ in 0..<4 {
            var candidate = Profile.measure("gen: generate") { CaseGenerator.generate(seed: rng.next(), context: context) }
            let report = Profile.measure("gen: audit") { CaseAuditor.audit(&candidate) }
            let keys = Profile.measure("gen: lineKeys") { CaseAuditor.lineKeys(candidate) }
            let repeats = keys.filter { recent.contains($0) }.count
            // Take the first draw that holds together and is mostly fresh; scoring on anything else would
            // favor the same few kinds of case over and over.
            let score = report.fatal.count * 1_000 + repeats
            if best == nil || score < best!.score { best = (score, candidate) }
            if report.fatal.isEmpty && repeats * 4 <= max(4, keys.count) { break }
        }
        guard var newCase = best?.value else { return nil }
        if let followUp, let at = people.firstIndex(where: { $0.id == followUp.personID }) {
            people[at].followUpKeys = (people[at].followUpKeys ?? []) + [newCase.templateKey]
        }
        // Someone this judge ruled on earlier is back before the court: the paper recalls the decision, once.
        if let person = returning, followUp == nil {
            let entries = Profile.measure("gen: journal.entries") { journal.entries(seed: seedBase) }
            // Only a ruling worth recalling: a lenient one, or someone held without bond.
            if !entries.contains(where: { $0.kind == .callback && $0.name == person.name }),
               let past = entries.last(where: { $0.name == person.name && ($0.kind == .heldWithoutBond || $0.flags.contains { Self.lenientFlags.contains($0) }) }),
               (30...300).contains(CourtCalendar.calendar.dateComponents([.day], from: past.date, to: date).day ?? 0) {
                let decision = past.detail.components(separatedBy: " — ").first ?? past.detail
                let charge = newCase.charges.first?.law.title.lowercasedPhrase ?? "a new charge"
                post(NewsItem(date: min(date, currentDate), kind: .community,
                              headline: "\(person.name), before this court in \(past.date.formatted(.dateTime.month(.wide).year())), charged again",
                              body: "\(person.name) was before Judge \(lastName(judgeName)) on \(SentenceFormat.shortDate(past.date)): \(decision.lowercased()). \(person.name) now faces a charge of \(charge).",
                              docket: newCase.docket, prominence: 1, section: "Courts"))
                journal.record(JournalEntry(date: date, kind: .callback, name: person.name, docket: newCase.docket, category: nil,
                                            detail: decision, flags: ["callback"]), seed: seedBase)
            }
        }
        // What the director drew, and why, goes in the journal for the next draw to read.
        let drawnTemplate = StoryCases.byKey[newCase.templateKey]
        journal.record(JournalEntry(date: date, kind: .caseDrawn, name: newCase.defendant.name, docket: newCase.docket,
                                    category: newCase.category.rawValue,
                                    detail: (drawnTemplate.flatMap { context.director?.score($0).why.joined(separator: ", ") } ?? "") + " [\(newCase.templateKey)]",
                                    flags: Array(drawnTemplate.map(CaseTags.of) ?? [])), seed: seedBase)
        applyTrackRecords(&newCase, rng: &rng)
        // Now and then something happens in the courtroom that needs a ruling on the spot.
        if newCase.incidents == nil && !generic { newCase.incidents = Incidents.make(for: newCase, rng: &rng) }
        rememberOwners(newCase)
        recentLineKeys.append(contentsOf: CaseAuditor.lineKeys(newCase))
        if recentLineKeys.count > 2_500 { recentLineKeys.removeFirst(recentLineKeys.count - 2_500) }
        used.insert(newCase.defendant.personID)
        namesIssued.insert(newCase.defendant.name)
        if let v = newCase.victimName { namesIssued.insert(v) }
        newCase.witnesses.forEach { namesIssued.insert($0.name) }
        docketSequence += rng.int(30...420)
        recentTemplates.append(newCase.templateKey)
        if let signature = newCase.scenarioSignature { usedSignatures.append(signature) }
        // Written stories stay on the list for good so none repeats; older generated scenarios age off.
        let generated = usedSignatures.filter { !$0.hasPrefix("story.") }
        if generated.count > 1_500 {
            let drop = Set(generated.prefix(generated.count - 1_500))
            usedSignatures.removeAll { drop.contains($0) && !$0.hasPrefix("story.") }
        }
        if recentTemplates.count > 160 { recentTemplates.removeFirst(recentTemplates.count - 160) }

        // Calendar-call matters and warrant cases aren't trials set before this judge; no "charged again" story for them.
        if let returning, announce {
            let lead = returning.status == .probation ? "while on probation" : returning.postRelease != nil ? "while on post-release supervision" : "again"
            post(NewsItem(date: date, kind: .arrest,
                          headline: NewsDesk.chargedAgainHeadline(returning.name, lead: lead, rng: &rng),
                          body: "\(returning.name), \(returning.age(on: date)), who has previously appeared in Hollis County Superior Court, has been charged with \(newCase.charges.first?.law.title.lowercased() ?? "a new offense"). The case is set for trial before Judge \(lastName(judgeName)).",
                          docket: newCase.docket))
        }
        return newCase
    }

    /// Appointed counsel asks to get off a case set for trial here: too many files, a new job with the DA, a grievance,
    /// a conflict just discovered. A real conflict requires letting counsel go; a caseload is the court's call.
    private func counselWithdrawal(on date: Date, excluding used: Set<UUID>, rng: inout SeededRNG) -> CalendarMatter? {
        guard rng.chance(min(0.3, 0.12 * caseloadPressure)) else { return nil }
        let pool = (scheduled.filter { $0.entry.resume == nil && $0.date > date }.map(\.entry) + awaiting.map(\.entry)).compactMap { e -> CourtCase? in
            guard case .trial(let c) = e.matter, c.templateKey.hasPrefix("story."), !used.contains(c.defendant.personID),
                  !(c.incidents ?? []).contains(where: { $0.title.contains("renews the motion to withdraw") }) else { return nil }
            return c
        }
        guard let c = pool.isEmpty ? nil : rng.pick(pool) else { return nil }
        let counsel = c.defenseAttorney.components(separatedBy: ", ").first ?? c.defenseAttorney, d = c.defendant
        let retained = c.defenseAttorney.contains("retained")
        // How long the lawyer has had the case: complaints about silence can't reach back before the arrest.
        let sinceArrest = c.investigation?.facts.map { CourtCalendar.calendar.dateComponents([.day], from: $0.arrest, to: date).day ?? 90 } ?? 90
        let silent = sinceArrest >= 60 ? "in two months" : (sinceArrest >= 28 ? "in over a month" : "since the arraignment")
        let unpaid = sinceArrest >= 120 ? "in four months" : (sinceArrest >= 60 ? "in two months" : "since being retained")
        let grounds: [(String, Bool, String)] = [
            (retained ? "\(counsel) says \(d.lastName) hasn't paid the fee \(unpaid) and has stopped returning calls." : "\(counsel) is carrying \(rng.int(140...190)) open felony files and says this one can't be prepared properly in time.", false,
             "A heavy caseload is for the court to weigh; it isn't a conflict that requires withdrawal."),
            ("\(counsel) has accepted a job with the District Attorney's office starting next month.", true,
             "A defense lawyer joining the prosecutor's office has a conflict; withdrawal is required."),
            ("\(d.name) has filed a State Bar grievance against \(counsel), and \(counsel) says they no longer speak.", true,
             "A complete breakdown in communication, with a pending grievance, is good cause for new counsel."),
            ("\(counsel) represented one of the State's witnesses in an earlier case and only just learned it.", true,
             "Prior representation of a State witness is a conflict of interest; withdrawal should be allowed."),
            ("\(d.name) says \(counsel) hasn't met with them \(silent); \(counsel) says \(d.lastName) won't take calls.", false,
             "A disagreement over contact or strategy isn't good cause for new appointed counsel by itself."),
            ("\(counsel) is being appointed as a magistrate next month and will not be in private practice by the trial date.", true,
             "A lawyer who will leave practice before the trial date cannot see the case through; withdrawal and a replacement are warranted."),
            ("\(counsel) is the co-defendant's former lawyer and has just realized the two clients' interests now conflict.", true,
             "A concurrent or former-client conflict between co-defendants requires separate counsel."),
            ("\(counsel) is scheduled for surgery next week and will be out for at least two months.", true,
             "A long, unavoidable absence before trial is good cause to substitute counsel."),
            ("\(d.name) wants a different lawyer because \(counsel) advised taking the State's plea offer and \(d.lastName) refuses to consider it.", false,
             "A defendant's disagreement over a plea recommendation is not by itself good cause to replace counsel."),
            ("\(counsel)'s firm has just taken on the alleged victim as a client in an unrelated matter.", true,
             "Representing the complaining witness in another matter creates a conflict that requires withdrawal.")]
        let g = rng.pick(grounds)
        return CalendarMatter(
            kind: .counselWithdrawal, personID: d.personID, personName: d.name, personAge: d.age, occupation: d.occupation, docket: c.docket,
            summary: "\(counsel), \(d.name)'s lawyer, moves to withdraw. \(g.0)",
            stateAsk: Variety.pick(["Objects to any delay.", "No position.", "New lawyer should be ready by the trial date.", "No position; asks that the trial date hold.", "Objects if it delays the trial more than a month.", "The State asks that new counsel be named today.", "No objection to withdrawal if new counsel is appointed today.", "Asks that the trial date not move because of this.", "Takes no position, provided the court finds replacement counsel quickly.", "Opposes any continuance that results from the change.", "Will agree to a short extension if new counsel is ready.", "Wants the defendant to have a lawyer, but not at the expense of another long delay."], rng: &rng),
            defenseAsk: rng.pick(["Counsel says there is no way to represent this client properly under these circumstances.", "Asks to be let out of the case and replaced with new counsel.", "There has been a breakdown in the relationship and counsel can't go on.", "Counsel has a conflict that came up this week.", "The client has asked counsel to withdraw.", "Counsel is leaving the practice at the end of the month.", "The client hasn't paid and hasn't been in touch.", "Counsel took a job with another office and can't continue.", "Counsel is seriously ill and can't try the case.", "Counsel was just elected to a judgeship and has to leave the practice.", "The client and counsel disagree about how to proceed, and the disagreement can't be fixed.", "Counsel is moving out of state.", "Counsel has accepted a position that doesn't allow private cases.", "Counsel's workload no longer allows a proper defense in this case."]),
            options: retained
                ? ["Allow withdrawal; give \(d.lastName) time to hire a new lawyer (about six weeks)",
                   "Allow withdrawal; appoint the public defender if \(d.lastName) can't afford one (about three weeks)",
                   "Deny: \(counsel) stays on the case"]
                : ["Allow withdrawal; appoint the next lawyer on the list (about six weeks to get ready)",
                   "Allow withdrawal; ask Indigent Defense Services for a private lawyer (about three weeks)",
                   "Deny: \(counsel) stays on the case"],
            lawID: "rightToCounsel", pendingCase: c,
            petition: PetitionFacts(eligible: g.1, reason: g.2))
    }

    /// Treatment court participants due for a review (every six weeks or so) report to the judge at the calendar call.
    private func treatmentCourtMatters(on date: Date, excluding used: Set<UUID>, rng: inout SeededRNG) -> [CalendarMatter] {
        let cal = CourtCalendar.calendar
        let horizon = cal.date(byAdding: .day, value: 6, to: date) ?? date
        var out: [CalendarMatter] = []
        for index in people.indices where people[index].status == .probation && !used.contains(people[index].id) {
            guard let term = people[index].probation, term.treatmentCourt != nil, term.courtGraduated != true,
                  term.tolledSince == nil, probationHolds[people[index].id.uuidString] == nil else { continue }
            if term.courtReviewDue == nil {
                let start = term.starts ?? people[index].appearances.last?.date ?? date
                people[index].probation?.courtReviewDue = cal.date(byAdding: .day, value: 42, to: start)
                people[index].probation?.courtPhase = 1
            }
            guard let due = people[index].probation?.courtReviewDue, due <= horizon, out.count < 3,
                  let current = people[index].probation,
                  let m = TreatmentCourts.reviewMatter(people[index], term: current, date: date, rng: &rng) else { continue }
            // A positive or missed screen, or missed sessions, is a violation: it is heard as its own violation hearing, never as a
            // matter on the calendar call. Only good news (advancing a phase, graduating) is a calendar matter.
            if let report = m.review?.report, report != .clean {
                guard !hasHearingSet(for: people[index].id) else { continue }
                people[index].probation?.courtStrikes = (current.courtStrikes ?? 0) + 1
                people[index].probation?.courtReviewDue = cal.date(byAdding: .day, value: 28, to: date)
                var vrng = SeededRNG(seed: seedBase ^ SeededRNG.stableHash(m.docket + "tcv" + SentenceFormat.shortDate(date)))
                fileViolationReport(people[index], text: m.summary, contact: false,
                                    note: "Treatment court violation: \(m.summary)", on: date, rng: &vrng)
                continue
            }
            out.append(m)
        }
        return out
    }

    /// This week's petitions, mostly from people the court already knows: someone with an old conviction asking to
    /// clear it, a bonding company after a missed court date, someone convicted of DWI asking to drive to work.
    /// Bond forfeitures and driving privileges only for people the court already knows; an expunction can come from
    /// anyone with an old record.
    private func petitionMatters(on date: Date, excluding used: Set<UUID>, rng: inout SeededRNG) -> [CalendarMatter] {
        guard let county else { return [] }
        let cal = CourtCalendar.calendar
        let year = cal.component(.year, from: date)
        var out: [CalendarMatter] = []
        var taken = used
        var names = namesInPlay()
        // An expunction petitioner the court hasn't seen: someone with an old record and nothing since.
        func fresh(age: ClosedRange<Int>) -> (UUID, String, Int, String) {
            let avoid = names
            let name = NameBank.person(using: &rng, excluding: &names, avoiding: avoid)
            namesIssued.insert(name)
            let years = rng.int(age)
            return (UUID(), name, years, NameBank.occupation(age: years, using: &rng).capitalizedFirst)
        }
        func docket() -> String {
            docketSequence += rng.int(20...200)
            return "\(year % 100) CRS \(String(format: "%06d", docketSequence))"
        }

        if rng.chance(0.35) {
            // Someone with an old conviction and nothing since.
            let known = people.filter { p in
                p.status == .free && p.probation == nil && !taken.contains(p.id) && !p.priors.isEmpty
                    && (p.appearances.last.map { (cal.dateComponents([.year], from: $0.date, to: date).year ?? 0) >= 1 } ?? true)
            }
            if let p = known.isEmpty || rng.chance(0.5) ? nil : rng.pick(known) {
                docketSequence += 10
                if let m = Petitions.expunctionMatter(personID: p.id, name: p.name, age: p.age(on: date), occupation: p.occupation, priors: p.priors,
                                                      year: year, newPerson: false, docketSequence: docketSequence, rng: &rng) {
                    out.append(m); taken.insert(p.id)
                    docketSequence += 1   // the next criminal file never takes this number
                }
            } else {
                let (id, name, age, job) = fresh(age: 24...60)
                let offenses: [(String, NCClass, String)] = [
                    ("Misdemeanor Larceny", .misd1, "45 days suspended, 12 months probation"), ("Possession of Marijuana", .misd1, "Fine and costs"),
                    ("Worthless Check", .misd2, "Fine and restitution"), ("Possession of Stolen Goods", .H, "6 to 17 months suspended"),
                    ("Breaking or Entering a Motor Vehicle", .I, "4 to 14 months suspended"), ("Simple Assault", .misd2, "30 days suspended"),
                    ("Driving While Impaired", .misd1, "Level 5"), ("Obtaining Property by False Pretenses", .H, "6 to 17 months suspended"),
                    ("Assault with a Deadly Weapon", .misdA1, "60 days suspended")]
                var priors: [PriorConviction] = []
                let first = rng.pick(offenses)
                priors.append(PriorConviction(offense: first.0, ncClass: first.1, year: year - rng.int(3...16), county: Variety.pick(["Hollis", "Robeson", "Brunswick", "Onslow", "Pender", "Columbus", "Bladen", "Duplin", "Sampson", "New Hanover", "Cumberland"], rng: &rng), sentence: first.2))
                if rng.chance(0.25) {
                    let second = rng.pick(offenses)
                    priors.append(PriorConviction(offense: second.0, ncClass: second.1, year: year - rng.int(8...22), county: "Hollis", sentence: second.2))
                }
                docketSequence += 10
                if let m = Petitions.expunctionMatter(personID: id, name: name, age: max(age, 18 + (year - priors.map(\.year).min()!)), occupation: job,
                                                      priors: priors, year: year, newPerson: true, docketSequence: docketSequence, rng: &rng) {
                    out.append(m)
                    docketSequence += 1
                }
            }
        }
        if rng.chance(0.25) {
            // A missed court date on a bond: someone with an order for arrest, or a case the court hasn't seen.
            let missed = people.filter { p in !taken.contains(p.id) && p.appearances.contains { $0.charges.lowercased().contains("failure to appear") || $0.outcome.lowercased().contains("order for arrest") } }
            if let p = missed.isEmpty ? nil : rng.pick(missed) {
                let d = p.appearances.last(where: { $0.outcome.lowercased().contains("order for arrest") })?.docket ?? p.appearances.last?.docket ?? docket()
                out.append(Petitions.forfeitureMatter(personID: p.id, name: p.name, age: p.age(on: date), occupation: p.occupation,
                                                      docket: d.replacingOccurrences(of: " (forfeiture)", with: ""), date: date, newPerson: false, rng: &rng))
                taken.insert(p.id)
            }
        }
        if rng.chance(0.25) {
            // A DWI conviction in the past year.
            let drivers = people.compactMap { p -> (PersonRecord, PersonRecord.Appearance)? in
                guard p.status != .incarcerated, !taken.contains(p.id),
                      let a = p.appearances.last(where: { $0.charges.contains("Driving While Impaired") && !$0.outcome.lowercased().contains("not guilty") }),
                      (cal.dateComponents([.day], from: a.date, to: date).day ?? 999) <= 365,
                      !p.appearances.contains(where: { $0.charges.contains("limited driving privilege") && $0.docket.hasPrefix(a.docket) }) else { return nil }
                return (p, a)
            }
            if let (p, a) = drivers.isEmpty ? nil : rng.pick(drivers) {
                let level = a.outcome.regexRange(of: "Level [1-5]", options: .regularExpression).flatMap { Int(a.outcome[$0].suffix(1)) }
                out.append(Petitions.privilegeMatter(personID: p.id, name: p.name, age: p.age(on: date), occupation: p.occupation, docket: a.docket,
                                                     level: level, convicted: a.date, date: date, propensity: p.propensity, newPerson: false,
                                                     knownBAC: a.bac,
                                                     priorDWI: p.priors.contains { $0.docket != a.docket && $0.offense.lowercased().contains("impaired") },
                                                     rng: &rng))
                taken.insert(p.id)
            }
        }
        return Array(out.prefix(2))
    }

    /// The journal flags for rulings that put someone back on the street early or lightly.
    private static let lenientFlags: Set<String> = ["lenientViolentSentence", "mercyNonviolent", "probationViolent", "releasedViolentNoMoney",
                                                    "releasedViolentOnBond", "releasedViolentMonitored", "releasedLowRisk",
                                                    "earlyReleaseViolent", "earlyReleaseNonviolent"]

    /// A callback: someone the judge's own lenient ruling put back on the street, now charged again in a new written
    /// case. The more such rulings, the likelier it is; the paper recalls the earlier decision when the case arrives.
    private func callbackDefendant(rng: inout SeededRNG, date: Date) -> PersonRecord? {
        let entries = journal.entries(seed: seedBase)
        let cutoff = CourtCalendar.calendar.date(byAdding: .day, value: -45, to: date) ?? date
        let recalled = Set(entries.filter { $0.kind == .callback }.map(\.name))
        let names = Set(entries.filter { $0.date <= cutoff && $0.flags.contains { Self.lenientFlags.contains($0) } }.map(\.name)).subtracting(recalled)
        guard !names.isEmpty, rng.chance(min(0.1, 0.02 + 0.008 * Double(names.count))) else { return nil }
        let eligible = people.filter { person in
            names.contains(person.name) && person.status != .incarcerated && person.age(on: date) < 75
                && (person.appearances.last?.date ?? .distantPast) < cutoff
        }
        return eligible.isEmpty ? nil : rng.pick(eligible)
    }

    /// Whether people who have been before this court already take about a third of the recent trials: past that, fewer
    /// of them come back until the docket evens out.
    private var returningShareHigh: Bool {
        let recent = history.filter { $0.resolvedKind == "trial" }.prefix(40)
        guard recent.count >= 20 else { return false }
        return Double(recent.filter { $0.returningDefendant }.count) / Double(recent.count) > 0.27
    }

    private func pickReturningDefendant(rng: inout SeededRNG, date: Date) -> PersonRecord? {
        if returningShareHigh { return nil }
        let recentCutoff = CourtCalendar.calendar.date(byAdding: .day, value: -30, to: date) ?? date
        let eligible = people.filter { person in
            person.status != .incarcerated
                && (person.appearances.last?.date ?? .distantPast) < recentCutoff
                && person.age(on: date) < 75
        }
        // People the judge's own lenient rulings put back on the street (a release, a light sentence, probation for a
        // violent felony) are likelier to come back than others: the playthrough's decisions have consequences.
        let lenient = Self.lenientFlags
        let ruledOn = Set(journal.entries(seed: seedBase).filter { $0.flags.contains { lenient.contains($0) } }.map(\.name))
        func weight(_ p: PersonRecord) -> Double { p.propensity * (ruledOn.contains(p.name) ? 2.5 : 1) * (1 + 0.4 * Double(min(3, p.appearances.count))) * p.returnWeight }
        let total = eligible.reduce(0) { $0 + weight($1) }
        guard total > 0, rng.chance(min(0.5, total * (ruledOn.isEmpty ? 0.2 : 0.26))) else { return nil }
        var target = Double.random(in: 0..<total, using: &rng)
        for person in eligible {
            target -= weight(person)
            if target <= 0 { return person }
        }
        return eligible.last
    }

    /// A matter can be decided once: a second tap, or a sheet reopened after the fact, changes nothing.
    private func stillOpen(_ matterID: UUID) -> Bool {
        guard let entry = today?.entries.first(where: { $0.matterID == matterID }) else { return true }
        return entry.isOpen
    }

    func complete(_ courtCase: CourtCase, outcome: CaseOutcome, perjuryReferrals: [Witness] = []) {
        defer { syncProfileCustody(on: currentDate) }
        Breadcrumbs.note("complete case \(courtCase.docket), convicted \(outcome.convicted)")
        guard stillOpen(courtCase.id) else { return }
        // Testimony the judge sent to the district attorney: the DA's decision, and what comes of it, arrive later.
        if !perjuryReferrals.isEmpty, let judgeName {
            for witness in perjuryReferrals {
                happened(.perjuryReferral(name: witness.name))
                pending += Perjury.events(for: witness, in: courtCase, convicted: outcome.convicted,
                                          judgeLast: lastName(judgeName), date: currentDate)
            }
        }
        for i in arrestOrders.indices where arrestOrders[i].docket == courtCase.docket {
            arrestOrders[i].served = true
            arrestOrders[i].resolved = true
        }
        let d = courtCase.defendant
        let judgmentText = outcome.judgments.map { ([$0.title] + $0.lines).joined(separator: " · ") }
            + [outcome.habitualNote, outcome.probationHearing].compactMap { $0 }
            + [outcome.stayAwayOrder.map { $0.fromProbation == true
                ? "Condition of probation: no contact with \($0.protectedName) or \($0.protectedName)'s family until \(SentenceFormat.shortDate($0.expires))."
                : "Stay-away order: no contact with \($0.protectedName), and stay away from \($0.protectedName)'s home, work, and school, until \(SentenceFormat.shortDate($0.expires))." }].compactMap { $0 }
        // A retrial of the same case doesn't make the defendant a returning one.
        let retried = history.contains { $0.docket == courtCase.docket && $0.resolvedKind == "trial" }
        if retried {
            // What was coming from the first judgment, a later exoneration or a motion for a new trial, ends with this one.
            pending.removeAll { $0.news.docket == courtCase.docket && ($0.news.kind == .exoneration || $0.reliefMotion != nil) }
            reliefQueue.removeAll { $0.docket == courtCase.docket }
        }

        history.insert(CaseRecord(docket: courtCase.docket, caption: courtCase.caption, headline: courtCase.headline,
                                  category: courtCase.category, date: currentDate, defendantID: d.personID,
                                  outcome: outcome.appearanceSummary, judgments: judgmentText,
                                  returningDefendant: d.isReturning && !retried,
                                  appealStatus: outcome.appealNotice == nil && !outcome.pending.contains(where: { $0.news.kind == .appeal && $0.news.docket == courtCase.docket }) ? nil : "Appeal pending",
                                  kind: "trial"), at: 0)
        rememberParticipants(courtCase)
        recordTrackRecords(courtCase, outcome: outcome)
        // The place it happened remembers it; a place that keeps coming up makes the paper.
        if let scene = courtCase.investigation?.facts?.place,
           let place = Gazetteer.places.sorted(by: { $0.name.count > $1.name.count }).first(where: { scene.contains($0.name) }) {
            var dockets = placeHistory[place.name] ?? []
            if !dockets.contains(courtCase.docket) { dockets.append(courtCase.docket) }
            placeHistory[place.name] = dockets
            if dockets.count >= 2, let judgeName {
                let ordinals = ["", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
                let nth = dockets.count < ordinals.count ? ordinals[dockets.count] : "\(dockets.count)th"
                post(NewsItem(date: currentDate, kind: .community,
                              headline: "Another case out of \(place.name)",
                              body: "\(courtCase.caption) is the \(nth) case from \(place.described) to reach Judge \(lastName(judgeName))'s courtroom. "
                                + (place.kind == .bar || place.kind == .club ? "Neighbors on \(place.street) say the late nights there have gotten worse." : "Regulars say they're tired of seeing it in the paper."),
                              docket: courtCase.docket, prominence: 0, section: "Local"))
            }
        }
        let violentCase = courtCase.charges.contains { Corrections.soundsViolent($0.law.title) }
        let felonyCase = courtCase.charges.contains { $0.law.ncClass?.isFelony ?? false }
        let who = "\(courtCase.defendant.name), \(courtCase.charges.first?.law.title.lowercased() ?? "the charges")"
        if let position = outcome.sentencePosition {
            switch position {
            case .below:
                stats.belowPresumptive += 1
                standing(violentCase ? .lenientViolentSentence : .mercyNonviolent, "Sentenced below the range — \(who)")
            case .within:
                stats.withinPresumptive += 1
                standing(.byTheBook, "Sentenced within the range — \(who)")
            case .above:
                stats.abovePresumptive += 1
                standing(violentCase ? .toughViolent : .harshNonviolent, "Sentenced above the range — \(who)")
            }
        }
        let activeImposed = outcome.custodyMonths > 0
            || outcome.newPriors.contains { $0.sentence.hasSuffix(" active") || $0.sentence.hasPrefix("Life") }
        journal.record(JournalEntry(date: currentDate, kind: .verdict, name: courtCase.defendant.name, docket: courtCase.docket,
                                    category: courtCase.category.rawValue, detail: outcome.convicted ? "Convicted" : "Not convicted",
                                    flags: [outcome.convicted ? "convicted" : "acquitted"]
                                        + (activeImposed ? ["active"] : (outcome.newProbation != nil && outcome.convicted ? ["probation"] : []))
                                        + (violentCase ? ["violent"] : [])), seed: seedBase)
        // What counts is what the defendant was convicted of, not only what was charged.
        let convictedOffenses = outcome.newPriors.filter { $0.docket == courtCase.docket }.map(\.offense) + [outcome.newProbation?.offense].compactMap { $0 }
        let convictedViolent = convictedOffenses.isEmpty ? violentCase : convictedOffenses.contains { Corrections.soundsViolent($0) }
        if outcome.convicted && convictedViolent { standing(.convictedViolent, "Conviction in a violent case — \(who)") }
        if let arrested = courtCase.investigation?.facts?.arrest,
           (CourtCalendar.calendar.dateComponents([.day], from: arrested, to: currentDate).day ?? 999) <= 120 {
            standing(.swiftJustice, "Case decided within four months of the arrest — \(who)")
        }
        if outcome.stayAwayOrder != nil { standing(.victimProtected, "Ordered to stay away from the victim — \(who)") }
        if activeImposed { stats.activeSentences += 1 } else if outcome.newProbation != nil && outcome.convicted {
            stats.suspendedSentences += 1
            if let term = outcome.newProbation, term.isFelony, convictedViolent, Corrections.soundsViolent(term.offense) || felonyCase && convictedOffenses.isEmpty { standing(.probationViolent, "Probation for a violent felony — \(who)") }
        }
        if var day = today {
            var tally = day.tally ?? CourtDay.Tally()
            if outcome.convicted { tally.convictions += 1 } else { tally.withoutConviction += 1 }
            if activeImposed { tally.active += 1 }
            let nameBefore = mood.name
            defer {
                happened(.verdictEntered(trialsHeard: trialsHeard, convicted: outcome.convicted))
                if mood.name != nameBefore { happened(.reputation(mood.name)) }
            }
            if outcome.convicted { weekTally.convictions += 1 } else { weekTally.withoutConviction += 1 }
            if activeImposed { weekTally.active += 1 }
            // The lawyers remember: acquittals and light sentences sit badly with the State, prison terms with the defense.
            if !outcome.convicted { mood.adjust(prosecutors: outcome.dismissed ? -4 : -3, defenders: 2) }
            else if activeImposed { mood.adjust(prosecutors: 2, defenders: -2) }
            else { mood.adjust(prosecutors: -1, defenders: 1) }
            switch outcome.sentencePosition {
            case .above?: mood.adjust(prosecutors: 1, defenders: -2)
            case .below?: mood.adjust(prosecutors: -2, defenders: 1)
            default: break
            }
            // Both sides respect a judge whose rulings hold up.
            let unsound = outcome.rulingNotes.filter { !$0.sound }.count
            if unsound == 0 && !outcome.rulingNotes.isEmpty { mood.adjust(prosecutors: 1, defenders: 1) }
            else if unsound >= 2 { mood.adjust(prosecutors: -1, defenders: -1) }
            CalendarCalls.prosecutorEdge = mood.prosecutorEdge
            CourthouseMood.current = mood
            day.tally = tally
            today = day
        }
        // Only the probation revocation counts here; a post-release supervision revocation reads "... revoked. The defendant is returned".
        if courtCase.defendant.probation != nil && outcome.probationHearing?.contains("revoked. The suspended sentence") == true { stats.probationRevoked += 1 }

        // Update the person's record
        let appearance = PersonRecord.Appearance(docket: courtCase.docket, date: currentDate,
                                                 charges: courtCase.charges.map { $0.law.title }.joined(separator: ", "),
                                                 outcome: outcome.appearanceSummary, victim: courtCase.victimName,
                                                 bac: Petitions.bac(in: ([courtCase.summary] + courtCase.evidence.map(\.detail)).joined(separator: " ")))
        if let index = people.firstIndex(where: { $0.id == d.personID }) {
            let before = people[index]
            people[index].addPriors(outcome.newPriors)
            applyProfessionalConsequences(personIndex: index, courtCase: courtCase, outcome: outcome)
            // Custody and supervision from other dockets carry on. Today's judgment adds to them; it never cuts them short.
            let heldElsewhere = before.status == .incarcerated && before.custodyDocket != courtCase.docket
                && (before.releaseDate ?? .distantPast) > currentDate
            let todaysRelease = outcome.personStatus == .incarcerated ? (outcome.releaseDate ?? .distantPast) : .distantPast
            // A new sentence imposed on someone already serving a revoked probation sentence runs after it, unless the court orders
            // otherwise (G.S. 15A-1354(a)): the release date is the old one plus the new term.
            let consecutive = heldElsewhere && (before.custodyDocket ?? "").hasSuffix("(PV)") && todaysRelease > currentDate
            let keepsEarlierCommitment = heldElsewhere && !consecutive && (before.releaseDate ?? .distantPast) >= todaysRelease
            if consecutive, let earlierRelease = before.releaseDate {
                people[index].releaseDate = earlierRelease.addingTimeInterval(todaysRelease.timeIntervalSince(currentDate))
                people[index].releaseNote = "Consecutive to the sentence activated when probation was revoked in \(before.custodyDocket ?? "the earlier case")."
            } else if !keepsEarlierCommitment {
                people[index].status = outcome.personStatus
                people[index].releaseDate = outcome.releaseDate
                people[index].releaseNote = outcome.releaseBasis
                people[index].custodyDocket = outcome.personStatus == .incarcerated ? courtCase.docket : nil
            }

            // Probation the case didn't know about (on another docket) continues alongside any new term.
            var probation = outcome.newProbation
            if d.probation == nil, let earlier = before.probation, earlier.docket != courtCase.docket {
                if var merged = probation {
                    merged.ends = max(merged.ends, earlier.ends)
                    merged.suspendedSentence += "; also on probation in \(earlier.docket) (\(earlier.suspendedSentence))"
                    merged.conditions = Array(Set((merged.conditions ?? []) + (earlier.conditions ?? []))).sorted()
                    merged.supervised = (merged.supervised ?? true) || (earlier.supervised ?? true)
                    merged.activeMonths = max(merged.activeMonths, earlier.activeMonths)
                    probation = merged
                } else {
                    probation = earlier
                }
            }
            // A probationer held for this new case keeps the old, stopped term until its violation is heard right after this case:
            // a new term from this judgment joins it rather than replacing it.
            if probationHolds[d.personID.uuidString] == courtCase.docket, var kept = before.probation, kept.docket != courtCase.docket, kept.tolledSince != nil {
                if let new = outcome.newProbation, outcome.convicted {
                    kept.ends = max(kept.ends, new.ends)
                    kept.suspendedSentence += "; also placed on probation in \(courtCase.docket) (\(new.suspendedSentence))"
                    kept.conditions = Array(Set((kept.conditions ?? []) + (new.conditions ?? []))).sorted()
                    kept.supervised = (kept.supervised ?? true) || (new.supervised ?? true)
                    kept.activeMonths = max(kept.activeMonths, new.activeMonths)
                }
                probation = kept
            }
            people[index].probation = probation
            if people[index].status == .free && probation != nil { people[index].status = .probation }

            // A new prison term ends supervision on an old one; otherwise supervision the case didn't touch carries on.
            let newPrisonTerm = outcome.newPriors.contains { $0.sentence.hasSuffix(" active") || $0.sentence.hasPrefix("Life") }
            if newPrisonTerm {
                people[index].postRelease = nil
            } else if d.postRelease != nil || before.postRelease?.docket == courtCase.docket {
                people[index].postRelease = outcome.continuedPostRelease
            }
            if !outcome.violations.isEmpty { people[index].violations = (people[index].violations ?? []) + outcome.violations }
            if keepsEarlierCommitment {
                people[index].pendingPostRelease = before.pendingPostRelease ?? outcome.newPostRelease
            } else {
                people[index].pendingPostRelease = outcome.newPostRelease ?? (outcome.personStatus == .incarcerated ? before.pendingPostRelease : nil)
            }
            // Life imprisonment: no probation or supervision will follow.
            if people[index].releaseDate == .distantFuture {
                people[index].probation = nil
                people[index].postRelease = nil
                people[index].pendingPostRelease = nil
            }

            people[index].propensity = (people[index].propensity + outcome.propensity) / 2 + 0.05
            people[index].appearances.append(appearance)
            // A case built before the file last changed carries an older profile: the newer one stands.
            let stale = d.profileVersion != nil && (people[index].profileVersion ?? 0) > (d.profileVersion ?? 0)
            if var profile = d.profile, !stale {
                people[index].profileVersion = (people[index].profileVersion ?? 0) + 1
                if let old = people[index].profile { profile = DefendantProfiles.keepingTerms(of: old, in: profile) }
                // A residence the story gives only for its own scene ("at the beach for a weekend", "three miles from the crash site") is not where
                // the person lives once the case is over: their file says a home in the county.
                if CaseTemplates.byKey[courtCase.templateKey]?.story?.residence != nil, let towns = county?.towns, !towns.isEmpty {
                    let town = towns[abs(Int(d.personID.uuid.0) &+ Int(d.personID.uuid.1) &* 3 &+ Int(d.personID.uuid.2) &* 5) % towns.count]
                    if !towns.contains(where: { profile.residence.contains($0) }) { profile.residence = "Rents a home in \(town)." }
                }
                // The case's copy of the profile was drawn before the board acted: a revoked or suspended license still ends the work.
                if people[index].licenseAction != nil { DefendantProfiles.applyLicense(&profile, person: people[index]) }
                people[index].profile = profile
            }
            // A returning defendant who has found work since: that job is their work now.
            if !stale, let job = d.profile?.currentJob, DefendantProfile.isWork(d.occupation), d.occupation.lowercased() == job.title.lowercased(),
               people[index].licenseAction == nil, people[index].occupation.lowercased() != d.occupation.lowercased() {
                people[index].occupation = d.occupation
            }
            // A high school student who has aged out is something else now, and the file keeps that.
            if !stale, people[index].occupation.lowercased().hasPrefix("high school"), !d.occupation.lowercased().hasPrefix("high school") { people[index].occupation = d.occupation }
            // Out of work is what the person is now, whatever the old file said.
            if !stale, d.occupation.lowercased().hasPrefix("unemployed"), !people[index].occupation.lowercased().hasPrefix("unemployed") { people[index].occupation = d.occupation }
        } else {
            let birthYear = CourtCalendar.calendar.component(.year, from: currentDate) - d.age
            people.append(PersonRecord(id: d.personID, name: d.name, birthYear: birthYear, occupation: d.occupation,
                                       background: d.background, priors: d.priors + outcome.newPriors.filter { n in !d.priors.contains { $0.offense == n.offense && $0.year == n.year && $0.docket == n.docket && $0.sentence == n.sentence } },
                                       status: outcome.personStatus, releaseDate: outcome.releaseDate,
                                       probation: outcome.newProbation, propensity: outcome.propensity,
                                       appearances: [appearance], releaseNote: outcome.releaseBasis,
                                       pendingPostRelease: outcome.newPostRelease,
                                       custodyDocket: outcome.personStatus == .incarcerated ? courtCase.docket : nil,
                                       profile: d.profile))
            // A first-time defendant who is convicted answers to their board too.
            applyProfessionalConsequences(personIndex: people.count - 1, courtCase: courtCase, outcome: outcome)
        }
        endNewCaseHold(courtCase, convicted: !outcome.newPriors.isEmpty)
        // The verdict and what it means for custody, on the case's and the person's timeline.
        log(.verdict, courtCase, on: currentDate, outcome.appearanceSummary)
        if let p = people.first(where: { $0.id == d.personID }) {
            let wasHeld = courtCase.background?.isJailed == true
            if p.status == .incarcerated && p.custodyDocket == courtCase.docket {
                let place = p.custodyPlace == .prison ? "a prison term; held in the county jail until the state has a bed"
                    : (p.custodyPlace == .hospital ? "commitment to a state hospital" : "a jail sentence")
                log(wasHeld ? .court : .jailIn, courtCase, on: currentDate, wasHeld ? "Stays in custody to serve \(place)." : "Taken into custody to serve \(place).")
            } else if wasHeld && p.status != .incarcerated {
                log(.jailOut, courtCase, on: currentDate, p.status == .probation ? "Released from the jail to begin probation." : "Released from the jail after judgment.")
            }
            if p.status == .probation && p.probation?.docket == courtCase.docket {
                log(.probation, courtCase, on: currentDate, "Probation begins; ends \(SentenceFormat.shortDate(p.probation?.ends ?? currentDate)).")
            }
        }
        // What the judgment did with the defendant, to follow later.
        if let index = people.firstIndex(where: { $0.id == d.personID }) {
            let p = people[index]
            var group: DispositionRecord.Group?
            if p.status == .incarcerated && p.custodyDocket == courtCase.docket {
                group = p.custodyPlace == .jail ? .jail : (p.custodyPlace == .prison ? .prison : nil)
            } else if !outcome.convicted {
                group = .acquitted
            } else {
                group = outcome.newProbation != nil ? .probation : .noCustody
            }
            if let group {
                let free = group == .jail || group == .prison ? nil : currentDate
                dispositions.append(DispositionRecord(personID: d.personID, docket: courtCase.docket, group: group, date: currentDate, freeFrom: free))
                if dispositions.count > 6_000 { dispositions.removeFirst(dispositions.count - 6_000) }
                if group == .prison { corrections?.prisonAdmissions.append(currentDate) }
            }
        }
        // The stay-away order protecting the victim goes on the person's record, where the world can test it.
        if let order = outcome.stayAwayOrder, let index = people.firstIndex(where: { $0.id == d.personID }) {
            people[index].stayAwayOrders = (people[index].stayAwayOrders ?? []) + [order]
        }
        // Credit already satisfied the prison term: post-release supervision starts today.
        if let index = people.firstIndex(where: { $0.id == d.personID }), people[index].status != .incarcerated,
           var prs = people[index].pendingPostRelease {
            prs.ends = CourtCalendar.calendar.date(byAdding: .month, value: prs.supervisionMonths, to: currentDate) ?? currentDate
            people[index].postRelease = prs
            people[index].pendingPostRelease = nil
        }

        var verdictNews = outcome.news
        verdictNews.date = currentDate
        post(verdictNews)
        // The community takes the ruling the way it felt going in, and remembers.
        let reaction = Community.reaction(courtCase, convicted: outcome.convicted, active: activeImposed, position: outcome.sentencePosition,
                                          judgeLast: judgeName.map(lastName) ?? "the judge", date: currentDate)
        if let news = reaction.news {
            standing(.publicReaction(reaction.delta), (reaction.delta < 0 ? "The public disliked your ruling — " : "The public approved of your ruling — ") + courtCase.caption)
            post(news)
        }
        let appellant = (outcome.appealNotice ?? "").contains("The State") ? "the State" : "the defendant"
        pending.append(contentsOf: trackAppeals(outcome.pending, docket: courtCase.docket, caption: courtCase.caption, personID: d.personID,
                                                appellant: appellant, plea: outcome.verdictLines.contains { $0.verdictLabel.contains("plea") || $0.verdictLabel.contains("No contest") },
                                                grounds: outcome.appealGrounds, groundErrors: outcome.appealGroundErrors))
        finishEntry(matterID: courtCase.id, outcome: outcome.appearanceSummary)
        save()
    }

    func resetCareer() {
        judgeName = nil
        county = nil
        currentDate = Date()
        history = []
        people = []
        news = []
        pending = []
        currentCase = nil
        currentHearing = nil
        currentCalendar = nil
        today = nil
        scheduled = []
        digest = []
        appeals = []
        retrials = []
        stats = CareerStats()
        recentTemplates = []
        recentLineKeys = []
        usedSignatures = []
        weekNumber = 1
        reputation = []
        unseated = false
        reliefQueue = []
        murderLastWeek = false
        reoffenseQueue = []
        arrestOrders = []
        calendarLog = []
        freshAppeals = []
        schedule = CourtSchedule()
        awaiting = []
        weekTally = CourtDay.Tally()
        mood = CourthouseMood()
        investigations = []
        bondQueue = []
        showCauseQueue = []
        corrections = nil
        dispositions = []
        arraignQueue = []
        caseLog = []
        bondReviews = []
        heldCases = []
        pendingRearrests = []
        placeHistory = [:]
        residents = []
        officerRecords = [:]
        lawyerRecords = [:]
        memory = JudgeMemory()
        Variety.counts = [:]
        VictimMemory.known = [:]
        Variety.picks = 0
        living = LivingCounty()
        Gazetteer.living = living
        CalendarCalls.prosecutorEdge = 0
        CourthouseMood.current = mood
        careerStart = Date()
        docketSequence = 0
        sessionEnds = Date()
        lightWeeks = false
        yearStartStats = nil
        lastYearReviewed = nil
        journal.erase(seed: seedBase)
        seedBase = UInt64.random(in: 1...UInt64.max / 2)
        save()
    }

    func person(_ id: UUID) -> PersonRecord? {
        people.first { $0.id == id }
    }

    // MARK: Time

    /// A defendant who went into custody on another matter isn't "out on bond" on the cases still waiting.
    private func syncPendingCustody(on date: Date) {
        let inCustody = Set(people.filter { $0.status == .incarcerated && ($0.releaseDate ?? .distantPast) > date }.map(\.id))
        guard !inCustody.isEmpty else { return }
        func fix(_ c: inout CourtCase) -> Bool {
            guard inCustody.contains(c.defendant.personID), var bg = c.background, bg.onRelease == true else { return false }
            bg.onRelease = false
            bg.bondStatus = "Now in custody on another matter; the conditions on this charge are unchanged."
            c.background = bg
            return true
        }
        for i in scheduled.indices {
            if case .trial(var c) = scheduled[i].entry.matter, fix(&c) { scheduled[i].entry.matter = .trial(c) }
        }
        for i in awaiting.indices {
            if case .trial(var c) = awaiting[i].entry.matter, fix(&c) { awaiting[i].entry.matter = .trial(c) }
        }
    }

    /// Moves the world forward to a new date: appeals come down, sentences end, probation finishes.
    private func advanceWorld(to date: Date, weekly: Bool = true) {
        var rng = SeededRNG(seed: seedBase ^ UInt64(abs(Int(date.timeIntervalSince1970)) / 86_400))
        currentDate = date
        syncPendingCustody(on: date)

        // Orders for arrest served since the last court day.
        for i in arrestOrders.indices where !arrestOrders[i].served && arrestOrders[i].servedOn <= date {
            arrestOrders[i].served = true
            let order = arrestOrders[i]
            // Someone already in custody can't be picked up on the order; it simply merges into the time being served.
            if let held = person(order.personID), held.status == .incarcerated, (held.releaseDate ?? .distantPast) > order.servedOn {
                // The case the order was held for still comes before the court: it goes to a bond hearing like any other.
                if var c = order.heldCase {
                    if var bg = c.background {
                        bg.servedOrder = order.servedOn
                        bg.arraigned = true
                        bg.onRelease = false
                        bg.bondStatus = "Already in custody when the order for arrest issued \(SentenceFormat.shortDate(order.issued)) after a failure to appear; held pending a bond hearing."
                        c.background = bg
                    }
                    c.sessionDate = order.servedOn
                    let town = c.investigation?.facts?.town ?? county?.seat ?? ""
                    bondQueue.append(OpenInvestigation(courtCase: c, incident: c.investigation?.facts?.incident ?? order.issued,
                                                       arrest: order.servedOn, town: town, offense: order.offense, ready: order.servedOn,
                                                       note: "Already in custody; the order for arrest issued \(SentenceFormat.shortDate(order.issued)) after a failure to appear was served on the jail."))
                    arrestOrders[i].heldCase = nil
                }
                continue
            }
            log(.arrest, personID: order.personID, name: order.personName, docket: order.docket, on: order.servedOn,
                "\(order.how ?? "Arrested") on the order for arrest.")
            log(.jailIn, personID: order.personID, name: order.personName, docket: order.docket, on: order.servedOn,
                "Booked into the jail on \(order.bond).")
            post(NewsItem(date: order.servedOn, kind: .arrest,
                          headline: order.heldCase != nil ? "\(order.personName), wanted since \(SentenceFormat.shortDate(order.issued)), back in custody"
                              : "\(order.personName) arrested on order for failing to appear",
                          body: (order.how.map { "\($0). " } ?? "") + "Deputies served an order for arrest on \(order.personName), who missed a court date in Hollis County Superior Court on a charge of \(order.offense.lowercasedPhrase). \(order.personName.components(separatedBy: " ").last ?? order.personName) is held until a bond hearing.",
                          docket: order.docket, prominence: 1))
            // The case file catches up: the defendant is now in custody on the order.
            let served = SentenceFormat.shortDate(order.servedOn)
            func update(_ entry: inout DocketEntry) {
                guard case .trial(var c) = entry.matter, c.docket == order.docket, var bg = c.background else { return }
                bg.bondStatus = "Arrested on the order for arrest on \(served) after failing to appear on \(SentenceFormat.shortDate(order.issued)); held on \(order.bond)."
                c.background = bg
                entry.matter = .trial(c)
                entry.note = ((entry.note ?? "") + " Served \(served); in custody.").trimmingCharacters(in: .whitespaces)
            }
            for j in awaiting.indices { update(&awaiting[j].entry) }
            for j in scheduled.indices { update(&scheduled[j].entry) }
            // Once served, the defendant comes before the court at the next bond hearing; after the judge sets
            // conditions, the case waits for a trial date like any other.
            if var c = order.heldCase {
                if var bg = c.background {
                    bg.servedOrder = order.servedOn
                    bg.arraigned = true
                    bg.onRelease = false
                    bg.bondStatus = "\(order.how ?? "Arrested on the order for arrest") on \(served) after failing to appear on \(SentenceFormat.shortDate(order.issued)); held pending a bond hearing."
                    c.background = bg
                }
                c.sessionDate = order.servedOn
                let town = c.investigation?.facts?.town ?? county?.seat ?? ""
                bondQueue.append(OpenInvestigation(courtCase: c, incident: c.investigation?.facts?.incident ?? order.issued,
                                                   arrest: order.servedOn, town: town, offense: order.offense, ready: order.servedOn,
                                                   note: "\(order.how ?? "Arrested") on \(served) on the order for arrest issued \(SentenceFormat.shortDate(order.issued)) after a failure to appear."))
                arrestOrders[i].heldCase = nil
            }
        }

        // Scheduled events
        let due = pending.filter { $0.due <= currentDate }.sorted { $0.due < $1.due }
        pending.removeAll { $0.due <= currentDate }
        for event in due {
            // Nobody is arrested for something new while locked up: news of a new arrest, and the case it would bring,
            // fall away for a person in custody when the day comes.
            // A court-order violation was already an arrest (saves from before it went straight to the docket), so it stays.
            let alreadyArrested = event.reoffense?.note.hasPrefix("Charged with violating") ?? false
            if event.effect == .none, !alreadyArrested, event.reoffense != nil || event.news.kind == .arrest,
               let personID = event.personID, person(personID)?.status == .incarcerated {
                // The indictment that would follow an arrest that never happened goes too.
                if event.reoffense == nil {
                    pending.removeAll { $0.personID == personID && $0.reoffense.map { CourtCalendar.isSameDay($0.incident, event.due) } == true }
                }
                // A written follow-up for someone still serving a sentence isn't lost: it comes up after the release.
                if event.reoffense != nil, let release = person(personID)?.releaseDate, release != .distantFuture {
                    var later = event
                    later.due = CourtCalendar.calendar.date(byAdding: .day, value: 45, to: max(release, currentDate)) ?? release
                    // The new offense happens after the release, not inside the time being served.
                    if let old = later.reoffense, old.incident < release {
                        later.reoffense?.incident = CourtCalendar.calendar.date(byAdding: .day, value: 14, to: max(release, currentDate)) ?? release
                    }
                    pending.append(later)
                }
                continue
            }
            var item = event.news
            item.date = event.due
            post(item)
            if let retrial = event.retrial { retrials.append(retrial) }
            // A conviction set aside takes its stay-away order and any pending motion for a new trial with it.
            let setAside = event.retrial != nil || item.kind == .exoneration || (event.effect == .releasePerson && event.vacatesDocket != nil)
                || (event.appealReversed && (event.effect == .releasePerson || item.headline.contains("new trial")))
            if setAside, let docket = event.vacatesDocket ?? item.docket {
                dropRelief(for: docket)
                if let personID = event.personID, let index = people.firstIndex(where: { $0.id == personID }) {
                    people[index].stayAwayOrders?.removeAll { $0.docket == docket }
                }
            }
            if let personID = event.personID, event.reoffense != nil || item.kind == .arrest {
                noteRearrest(personID, on: event.due)
            }
            if let followUp = event.reoffense {
                reoffenseQueue.append(followUp)
                if followUp.note.hasPrefix("You ") {
                    stats.chargedAgainAfterRelease = (stats.chargedAgainAfterRelease ?? 0) + 1
                    standing(.reoffendedAfterRuling, "Charged again after you let them go" + (event.personID.flatMap { id in people.first { $0.id == id }?.name }.map { " — \($0)" } ?? ""), on: event.due)
                }
            }
            if let relief = event.reliefMotion { reliefQueue.append(relief) }
            if item.kind == .exoneration {
                stats.exonerations += 1
                standing(.exoneration, "A conviction from your court fell apart", on: event.due)
            }
            if let out = event.reassigned, let personID = event.personID { applyReassignedOutcome(out, personID: personID, on: event.due, rng: &rng) }
            if let personID = event.personID, let index = people.firstIndex(where: { $0.id == personID }) {
                switch event.effect {
                case .releasePerson:
                    var custodyFromThisCase = true
                    if let docket = event.vacatesDocket {
                        people[index].removePriors { $0.docket == docket || $0.docket == docket + " (PV)" }
                        if people[index].probation?.docket == docket { people[index].probation = nil }
                        // Supervision after release from the vacated sentence goes with it.
                        if people[index].postRelease?.docket == docket { people[index].postRelease = nil }
                        if people[index].pendingPostRelease?.docket == docket { people[index].pendingPostRelease = nil }
                        // Custody imposed later in another case continues.
                        if let held = people[index].custodyDocket {
                            custodyFromThisCase = held == docket || held == docket + " (PV)"
                        } else {
                            let lastDocket = people[index].appearances.last?.docket
                            custodyFromThisCase = lastDocket == nil || lastDocket == docket || lastDocket == docket + " (PV)"
                        }
                    } else {
                        people[index].probation = nil
                    }
                    if people[index].status != .incarcerated {
                        people[index].status = people[index].probation == nil ? .free : .probation
                    } else if custodyFromThisCase {
                        // The decision itself is the news.
                        releaseFromCustody(index, on: event.due, announce: false, rng: &rng)
                    }
                case .raisePropensity:
                    people[index].propensity = min(0.85, people[index].propensity + 0.15)
                case .resentence:
                    // Resentencing on remand can only shorten the term the appeal attacked.
                    let heldOnThisDocket = people[index].custodyDocket.map { $0 == event.news.docket } ?? true
                    if let restoreOriginal = event.restoreProbation {
                        // A term stopped by a new arrest comes back running again, extended by the days it was stopped.
                        var restore = restoreOriginal
                        if let since = restore.tolledSince {
                            let lost = max(0, CourtCalendar.calendar.dateComponents([.day], from: since, to: event.due).day ?? 0)
                            restore.ends = CourtCalendar.calendar.date(byAdding: .day, value: lost, to: restore.ends) ?? restore.ends
                            restore.tolledSince = nil
                        }
                        // A probation order vacated on appeal: the violation comes off the record and probation stands as it
                        // was before the order, including any CRV it counted.
                        if let id = event.removesViolationID { people[index].violations?.removeAll { $0.id == id } }
                        // What the vacated revocation added goes with it: a judgment entered on a conditional discharge,
                        // and supervision that would follow the activated term.
                        if restore.conditionalDischarge == true {
                            people[index].removePriors { $0.docket == restore.docket && $0.sentence.contains("after a conditional discharge was revoked") }
                        }
                        if people[index].pendingPostRelease?.docket == restore.docket { people[index].pendingPostRelease = nil }
                        // Probation whose term has since run out isn't brought back; it's simply over.
                        guard restore.ends > currentDate else {
                            if people[index].status == .incarcerated && heldOnThisDocket {
                                releaseFromCustody(index, on: event.due, announce: false, rng: &rng)
                            }
                            people[index].probation = nil
                            if people[index].status != .incarcerated { people[index].status = .free }
                            break
                        }
                        people[index].probation = restore
                        if people[index].status == .incarcerated && heldOnThisDocket {
                            people[index].releaseDate = nil
                            people[index].releaseNote = nil
                            people[index].custodyDocket = nil
                            people[index].status = .probation
                        } else if people[index].status != .incarcerated {
                            people[index].status = .probation
                        }
                    } else if people[index].status == .incarcerated, heldOnThisDocket, let newRelease = event.newReleaseDate {
                        if newRelease <= currentDate {
                            releaseFromCustody(index, on: event.due, announce: true, rng: &rng)
                        } else if newRelease < (people[index].releaseDate ?? .distantFuture) {
                            people[index].releaseDate = newRelease
                        }
                    }
                case .lengthen:
                    // Resentenced upward on the State's appeal: the lawful term runs from the original judgment.
                    guard let lawful = event.newReleaseDate, lawful > currentDate, let docket = event.news.docket else { break }
                    if people[index].status == .incarcerated {
                        if people[index].custodyDocket == docket || people[index].custodyDocket == nil {
                            people[index].releaseDate = max(people[index].releaseDate ?? lawful, lawful)
                        }
                    } else {
                        if people[index].probation?.docket == docket { people[index].probation = nil }
                        people[index].status = .incarcerated
                        people[index].releaseDate = lawful
                        people[index].custodyDocket = docket
                        people[index].releaseNote = "Resentenced on remand after the State's appeal; committed to serve the lawful term."
                        people[index].appearances.append(PersonRecord.Appearance(docket: docket, date: event.due, charges: "Resentencing on remand",
                                                                                 outcome: "Committed: the Court of Appeals vacated the original sentence as unauthorized"))
                    }
                case .none:
                    break
                }
            }
            if event.news.kind == .appeal, let docket = event.news.docket {
                let followUp = Appeals.isFollowUp(event)
                // Older saves didn't tag events with their appeal: match the docket, preferring the appeal this decision was set for.
                let tracked = event.appealID.flatMap { id in appeals.firstIndex { $0.id == id } }
                    ?? appeals.firstIndex { $0.docket == docket && $0.isPending == !followUp && $0.decisionDue == event.due }
                    ?? appeals.firstIndex { $0.docket == docket && $0.isPending == !followUp }
                    ?? appeals.firstIndex { $0.docket == docket }
                if let index = tracked {
                    if appeals[index].decided == nil && !followUp {
                        appeals[index].decided = event.due
                        appeals[index].result = Appeals.status(for: event)
                        appeals[index].opinion = event.news.body
                        appeals[index].holdings = Appeals.holdings(for: appeals[index], reversed: appeals[index].wasReversed)
                        freshAppeals.append(appeals[index].id)
                        if appeals[index].wasReversed {
                            standing(.reversed, "Reversed on appeal — \(appeals[index].caption)", on: event.due)
                        } else if !appeals[index].isMoot && appeals[index].result != "Appeal dismissed" {
                            standing(.affirmed, "Affirmed on appeal — \(appeals[index].caption)", on: event.due)
                        }
                    } else {
                        appeals[index].followUps.append("\(SentenceFormat.shortDate(event.due)): \(event.news.headline)")
                        if followUp { appeals[index].result = Appeals.status(for: event) }
                    }
                }
                let appealID = tracked.map { appeals[$0].id }
                let record = history.firstIndex { appealID != nil && $0.appealID == appealID }
                    ?? history.lastIndex { $0.docket == docket && $0.appealStatus == "Appeal pending" }
                    ?? history.firstIndex { $0.docket == docket && $0.resolvedKind != "continuance" }
                if let record { history[record].appealStatus = Appeals.status(for: event) }
            }
        }

        // Stay-away orders are tested a week at a time.
        if weekly { checkStayAwayOrders(rng: &rng) }
        returnHeldCases(on: date)
        carryOutRearrests(on: date)
        updateCorrections(on: date, rng: &rng)
        standingDay(on: date, rng: &rng)
        if weekly { weatherAndAssignments(on: date, rng: &rng) }
        // The county changes week to week.
        if weekly {
            if let item = CountyLife.week(&living, on: date, placeHistory: placeHistory, rng: &rng) { post(item) }
            Gazetteer.living = living
        }

        // Sentences expire
        releaseStaleHolds(on: currentDate)
        for index in people.indices {
            if let prs = people[index].postRelease, prs.ends <= currentDate { people[index].postRelease = nil }
            let person = people[index]
            switch person.status {
            case .incarcerated:
                if let release = person.releaseDate, release <= currentDate {
                    releaseFromCustody(index, on: release, announce: true, rng: &rng)
                }
            case .probation:
                // A clock stopped by a new arrest that nothing is waiting on (no hearing, no hold) starts again, extended by the days lost.
                if let since = person.probation?.tolledSince, probationHolds[person.id.uuidString] == nil, !violationHearingPending(for: person.id),
                   (CourtCalendar.calendar.dateComponents([.day], from: since, to: currentDate).day ?? 0) > 21 {
                    let lost = CourtCalendar.calendar.dateComponents([.day], from: since, to: currentDate).day ?? 0
                    people[index].probation?.ends = CourtCalendar.calendar.date(byAdding: .day, value: lost, to: person.probation?.ends ?? currentDate) ?? currentDate
                    people[index].probation?.tolledSince = nil
                    continue
                }
                // Probation stays open while a violation hearing on it is still to be heard.
                if let probation = person.probation, probation.ends <= currentDate, probation.tolledSince == nil, !violationHearingPending(for: person.id) {
                    // A term held open for a violation hearing ends the day the hearing is done, not on its old end date.
                    let finished = max(probation.ends, currentDate)
                    log(.probation, personID: person.id, name: person.name, docket: probation.docket, on: finished, "Completed probation.")
                    people[index].status = .free
                    people[index].probation = nil
                    stats.probationCompleted += 1
                    if probation.imposedInThisCourt {
                        standing(probation.treatmentCourt != nil ? .treatmentGraduate : .probationCompleted,
                                 (probation.treatmentCourt != nil ? "Graduated from treatment court — " : "Finished probation without trouble — ") + person.name,
                                 on: finished)
                    }
                    if let program = probation.treatmentCourt, probation.courtGraduated != true {
                        post(NewsItem(date: finished, kind: .community,
                                      headline: "\(person.name) graduates from Hollis County \(program)",
                                      body: "\(person.name) was among the graduates honored this week. \"I didn't think I'd make it,\" \(person.lastName) told the gathering. The program's coordinator credited the team of judges, treatment providers, and probation officers.",
                                      docket: probation.docket, prominence: 2))
                    } else if probation.imposedInThisCourt && rng.chance(0.3) {
                        post(NewsItem(date: finished, kind: .community,
                                      headline: NewsDesk.probationDoneHeadline(person.name, last: person.lastName, rng: &rng),
                                      body: "\(person.name) completed probation in \(probation.docket) this week, closing the case.",
                                      docket: probation.docket))
                    }
                }
            case .free:
                break
            }
        }
        syncProfileCustody(on: date)
        clerkSetsWaitingTrials()
    }

    /// What the profile says about custody follows the person: someone sent to prison stops working and has a term in custody that
    /// is still running; someone released has a finished term and, without a job, is out of work since release.
    private func syncProfileCustody(on date: Date) {
        let cal = CourtCalendar.calendar
        let year = cal.component(.year, from: date)
        for index in people.indices {
            people[index].dedupePriors()
            guard var profile = people[index].profile else { continue }
            let person = people[index]
            // A suspended license comes back when the suspension runs out: the job it ended is open to them again.
            if let action = person.licenseAction, !action.revoked, let until = action.until, until <= date, person.status != .incarcerated {
                people[index].licenseAction = nil
                if let ended = profile.jobs.first(where: { $0.years.contains("(license suspended)") }), !profile.jobs.contains(where: { $0.current && $0.title != "Unemployed" && $0.title != "In custody" }) {
                    for i in profile.jobs.indices where profile.jobs[i].current && profile.jobs[i].title == "Unemployed" {
                        profile.jobs[i].current = false
                        profile.jobs[i].years = "\(Int(profile.jobs[i].years.prefix(4)) ?? year)–\(year)"
                    }
                    profile.jobs.insert(Job(title: ended.title, employer: ended.employer, years: "\(year)–present", current: true), at: 0)
                    profile.income = "Reported income about $30,000 a year."
                    if people[index].occupation.lowercased().hasPrefix("unemployed") { people[index].occupation = ended.title }
                    people[index].profile = profile
                    people[index].profileVersion = (people[index].profileVersion ?? 0) + 1
                }
            }
            let ongoing = profile.jobs.firstIndex { $0.title == "In custody" && $0.current }
            if person.status == .incarcerated {
                guard ongoing == nil else { continue }
                // Pretrial jail and short jail terms are not time in state prison: the work history is left alone.
                let sentence = person.appearances.last { a in let t = a.outcome.lowercased(); return t.contains("active") || t.contains("imprisonment") || t.contains("revoked") || t.contains("crv") || t.contains("prison") }
                guard let sentence, ["month", "prison", "life"].contains(where: sentence.outcome.lowercased().contains), !sentence.outcome.lowercased().contains("days active") else { continue }
                // The term started the year of the sentence; jobs end there.
                let start = person.appearances.last { a in let t = a.outcome.lowercased(); return t.contains("active") || t.contains("imprisonment") || t.contains("revoked") || t.contains("crv") }
                    .map { cal.component(.year, from: $0.date) } ?? year
                for i in profile.jobs.indices where profile.jobs[i].current && profile.jobs[i].title != "In custody" && profile.jobs[i].title != "Unemployed" {
                    let from = Int(profile.jobs[i].years.prefix(4)) ?? start
                    profile.jobs[i].current = false
                    profile.jobs[i].years = "\(min(from, start))–\(start) (lost the job when incarcerated)"
                }
                profile.jobs.removeAll { $0.title == "Unemployed" && $0.current }
                profile.jobs.insert(Job(title: "In custody", employer: "Held by the N.C. Department of Adult Correction", years: "\(start)–present", current: true), at: 0)
                DefendantProfiles.reconcileIncome(&profile)
                people[index].profile = profile
                people[index].profileVersion = (people[index].profileVersion ?? 0) + 1
            } else if let i = ongoing {
                let start = Int(profile.jobs[i].years.prefix(4)) ?? year
                let end = max(start, year)
                profile.jobs[i].current = false
                profile.jobs[i].years = "\(start)–\(end)"
                if !profile.jobs.contains(where: { $0.current && $0.title != "In custody" }) {
                    profile.jobs.insert(Job(title: "Unemployed", employer: "since release from custody", years: "\(end)–present", current: true), at: 0)
                    DefendantProfiles.reconcileIncome(&profile)
                    if DefendantProfile.isWork(person.occupation) { people[index].occupation = "Unemployed former " + person.occupation.lowercasedPhrase }
                }
                profile.jobs = DefendantProfiles.clearOfCustody(profile.jobs)
                people[index].profile = profile
                people[index].profileVersion = (people[index].profileVersion ?? 0) + 1
            }
        }
    }

    /// For the playtest harness: a violation report is waiting to be heard, which holds probation open past its end date.
    func probationHeldOpenForHearing(_ personID: UUID) -> Bool { violationHearingPending(for: personID) || hasHearingSet(for: personID) }

    /// Whether a violation hearing for this person is already on the calendar.
    private func hasHearingSet(for personID: UUID) -> Bool {
        let entries = (today?.entries ?? []) + scheduled.map(\.entry)
        return entries.contains { if case .hearing(let h) = $0.matter { return h.personID == personID } else { return false } }
    }

    /// The probation officer reports a new arrest; the hearing goes on the next day the judge sits.
    private func fileViolationReport(_ person: PersonRecord, text: String, contact: Bool, note: String, on date: Date,
                                     newCaseDocket: String? = nil, rng: inout SeededRNG) {
        guard let county, let hearing = ViolationHearings.make(person: person, county: county, date: date, seed: rng.next(),
                                                               newCharge: (text: text, contact: contact), newCaseDocket: newCaseDocket) else { return }
        place(DocketEntry(matter: .hearing(hearing), note: note), from: nextSittingDay(after: date))
    }

    /// Each week, anyone free under a stay-away order this court entered may break it. A violation is news, and
    /// the new charge comes back to this courtroom.
    // MARK: - Storms and assignments

    /// Once a week: a hurricane (August through October) or an ice storm (January and February) may close the
    /// courthouse, and once each half-year the Chief Justice assigns the judge to a week of court in a neighboring
    /// county. Nothing is heard here on those days; whatever was set moves to the next days with room.
    private func weatherAndAssignments(on date: Date, rng: inout SeededRNG) {
        guard let judgeName else { return }
        let cal = CourtCalendar.calendar
        let month = cal.component(.month, from: date)
        let year = cal.component(.year, from: date)
        let judgeLast = lastName(judgeName)
        let closures = schedule.closures ?? [:]
        func near(_ word: String, days: Int) -> Bool {
            closures.contains { key, reason in
                reason.contains(word) && (CourtSchedule.date(key).map { abs(cal.dateComponents([.day], from: $0, to: date).day ?? 999) <= days } ?? false)
            }
        }
        /// The next `count` days the court would otherwise sit, from `start`.
        func sittingDays(from start: Date, count: Int, within: Int = 10) -> [Date] {
            var out: [Date] = []
            var day = cal.startOfDay(for: start)
            for _ in 0..<within where out.count < count {
                if schedule.sits(on: day) { out.append(day) }
                day = cal.date(byAdding: .day, value: 1, to: day) ?? day
            }
            return out
        }
        func close(_ days: [Date], _ reason: String) {
            var all = schedule.closures ?? [:]
            for d in days { all[CourtSchedule.key(d)] = reason }
            schedule.closures = all
            reflow(note: reason)
        }
        let span = { (days: [Date]) -> String in
            days.count == 1 ? SentenceFormat.shortDate(days[0]) : "\(SentenceFormat.shortDate(days.first!)) through \(SentenceFormat.shortDate(days.last!))"
        }

        if (8...10).contains(month) && !near("Hurricane", days: 60) && rng.chance(0.07) {
            let name = Variety.pick(["Arlene", "Bertha", "Colin", "Dorian", "Earl", "Florence", "Gaston", "Hermine", "Isaias", "Josephine", "Kyle", "Leah"], rng: &rng)
            let landfall = cal.date(byAdding: .day, value: rng.int(3...5), to: date) ?? date
            let days = sittingDays(from: landfall, count: rng.int(2...4))
            if !days.isEmpty {
                close(days, "Courthouse closed: Hurricane \(name)")
                let town = Variety.pick(["Port Hollis", "Harbor Point", "Bayard"], rng: &rng)
                post(NewsItem(date: date, kind: .community, headline: "Hurricane \(name) on track for the Hollis County coast",
                              body: "Forecasters expect Hurricane \(name) to come ashore near \(town) on \(SentenceFormat.shortDate(landfall)). The clerk of court says the courthouse will close \(span(days)), and every case set those days will be reset. The sheriff says the jail will stay staffed through the storm.",
                              prominence: 2))
                pending.append(PendingEvent(due: landfall, news: NewsItem(date: landfall, kind: .community,
                    headline: "Hurricane \(name) floods \(town) waterfront",
                    body: "Storm surge pushed water three feet deep onto Water Street, and thousands are without power across the county. Deputies moved inmates from the jail's ground floor overnight. The courthouse is closed.")))
                if let back = days.last.flatMap({ cal.date(byAdding: .day, value: 1, to: $0) }) {
                    pending.append(PendingEvent(due: back, news: NewsItem(date: back, kind: .community,
                        headline: "Courthouse reopens after Hurricane \(name)",
                        body: "The clerk's office says cases set during the closure have been moved to the next open days on Judge \(judgeLast)'s calendar. Defendants held in the jail waited \(days.count) more court day\(days.count == 1 ? "" : "s") for their hearings. Some witnesses are still displaced.")))
                }
            }
        }

        if (month == 1 || month == 2) && !near("ice", days: 40) && rng.chance(0.03) {
            let days = sittingDays(from: cal.date(byAdding: .day, value: 1, to: date) ?? date, count: 1)
            if !days.isEmpty {
                close(days, "Courthouse closed: ice on the roads")
                post(NewsItem(date: date, kind: .community, headline: "Ice storm closes courthouse",
                              body: "Freezing rain coated roads across Hollis County overnight. The courthouse is closed \(span(days)); cases set that day will be reset by the clerk."))
            }
        }

        let halfStart = month <= 6 ? 1 : 7
        let assigned = closures.contains { key, reason in
            reason.hasPrefix("Holding court in") && (CourtSchedule.date(key).map {
                cal.component(.year, from: $0) == year && (halfStart..<(halfStart + 6)).contains(cal.component(.month, from: $0)) } ?? false)
        }
        if !assigned && (month == halfStart || month == halfStart + 1) && rng.chance(0.3) {
            let other = Variety.pick(["Pender", "Columbus", "Bladen", "Brunswick", "Robeson", "Onslow", "Duplin", "Sampson", "Jones", "Carteret", "New Hanover"], rng: &rng)
            let start = CourtCalendar.monday(onOrAfter: cal.date(byAdding: .day, value: 21, to: date) ?? date)
            let days = sittingDays(from: start, count: 5, within: 5)
            if !days.isEmpty {
                close(days, "Holding court in \(other) County")
                post(NewsItem(date: date, kind: .community, headline: "Judge \(judgeLast) assigned to a week of court in \(other) County",
                              body: "The Chief Justice has assigned Judge \(judgeName) to hold a one-week criminal session in \(other) County, \(span(days)), to help with a backlog of felony cases there. Superior court judges in North Carolina rotate among counties. Cases set in Hollis County that week will be moved."))
                if let end = days.last {
                    let cleared = rng.int(9...18)
                    pending.append(PendingEvent(due: end, news: NewsItem(date: end, kind: .community,
                        headline: "Judge \(judgeLast) clears \(cleared) cases in \(other) County session",
                        body: "In a week holding court in \(other) County, Judge \(judgeLast) took \(cleared) pleas and tried two cases, the \(other) County clerk said. The judge returns to the Hollis County calendar next week.")))
                }
            }
        }
    }

    private func checkStayAwayOrders(rng: inout SeededRNG) {
        guard let judgeName else { return }
        for index in people.indices where people[index].status != .incarcerated {
            guard var orders = people[index].stayAwayOrders, !orders.isEmpty else { continue }
            // Someone already facing a new case isn't arrested on another violation before it's heard.
            let personID = people[index].id
            if reoffenseQueue.contains(where: { $0.personID == personID }) || pending.contains(where: { $0.reoffense?.personID == personID })
                || showCauseQueue.contains(where: { $0.personID == personID }) { continue }
            // A new order isn't tested in its first month.
            let settled = CourtCalendar.calendar.date(byAdding: .day, value: -30, to: currentDate) ?? currentDate
            for o in orders.indices where orders[o].issued < settled && orders[o].expires > currentDate {
                // Tested weekly: a typical person under an order has about a one-in-four chance of breaking it in
                // the first year (a bit more in domestic cases, more for someone with a long record).
                let risk = (orders[o].domestic ? 0.007 : 0.005) * (0.5 + people[index].propensity * 2.5)
                guard rng.chance(min(0.025, risk)) else { continue }
                orders[o].violations += 1
                stats.orderViolations = (stats.orderViolations ?? 0) + 1
                let person = people[index], order = orders[o]
                // The case comes first, so the news describes the same violation the trial will be about.
                let kinds = Consequences.violationTemplates(domestic: order.domestic)
                // Only a case written for this person (age, and the defendant's sex where the case fixes it), so the
                // trial is the same violation the paper reports.
                let sex = NameBank.gender(of: person.name)
                let fitting = kinds.filter { key in
                    FollowUpCases.fits(key, age: person.age(on: currentDate))
                        && (FollowUpCases.all.first { $0.key == key }?.requiredGenders["D"].map { $0 == sex } ?? true)
                }
                let key = rng.pick(fitting.isEmpty ? kinds : fitting)
                let what: String
                var incident = currentDate
                switch key {
                case "story.followup.workplaceVisit": what = "showed up at \(order.protectedName)'s workplace and followed \(order.protectedName) to the parking lot"
                case "story.followup.newNumber": what = "sent \(order.protectedName) dozens of messages from a new number"
                case "story.followup.parkingLotWatch": what = "was found parked outside \(order.protectedName)'s home night after night"
                default:
                    what = "left notes on \(order.protectedName)'s car and slashed a tire"
                    incident = CourtCalendar.calendar.date(byAdding: .day, value: -20, to: currentDate) ?? currentDate
                }
                post(NewsItem(date: currentDate, kind: .arrest,
                              headline: "\(person.name) arrested for violating court order protecting \(order.protectedName)",
                              body: "Deputies say \(person.name) \(what), in violation of the \(order.label) Judge \(lastName(judgeName)) imposed in \(order.docket) on \(SentenceFormat.shortDate(order.issued)). \(person.status == .probation && person.probation != nil ? "\(person.lastName), who is on probation, is being held for a probation violation hearing before Judge \(lastName(judgeName))." : "\(person.lastName) has been ordered to appear before Judge \(lastName(judgeName)) to show cause why \(person.lastName) should not be held in contempt.")",
                              docket: order.docket, prominence: 2))
                // On probation, the violation goes back to the judge who set the conditions as a violation hearing,
                // where the judge hears the officer and the probationer and can revoke; there's no separate trial.
                if person.status == .probation, person.probation != nil {
                    if !hasHearingSet(for: person.id) {
                        fileViolationReport(person, text: "arrested for violating the \(order.label) protecting \(order.protectedName) (\(order.docket)): \(person.lastName) \(what). The State proceeds on it at this hearing rather than as a separate prosecution.",
                                            contact: true, note: "Violation report filed after \(person.lastName)'s arrest for violating the \(order.label) in \(order.docket).",
                                            on: currentDate, rng: &rng)
                    }
                    break
                }
                // Not on probation: a short hearing on contempt of the court's order, not a new trial.
                var mrng = SeededRNG(seed: rng.next())
                showCauseQueue.append(CalendarCalls.contemptMatter(person: person, order: order, conduct: what, date: currentDate, rng: &mrng))
                break
            }
            people[index].stayAwayOrders = orders
        }
    }

    /// Releases a person whose custody has ended: post-release supervision starts, probation begins or resumes, and the
    /// release is counted. A hospital commitment after an insanity verdict isn't a sentence, so it isn't counted as one.
    private func releaseFromCustody(_ index: Int, on release: Date, announce: Bool, rng: inout SeededRNG) {
        defer { syncProfileCustody(on: currentDate) }
        let person = people[index]
        let hospital = person.releaseNote?.contains("not guilty by reason of insanity") ?? false
        // County jail, not prison: a CRV, a quick dip, a probation sanction, or a misdemeanor term counted in days.
        let note = person.releaseNote ?? ""
        // A revocation also carries the "(PV)" docket but activates the sentence, so the note decides.
        let lowerNote = note.lowercased()
        // A revocation's credit for earlier CRV time mentions the phrase too, so only the order itself counts.
        let sanction = lowerNote.contains("quick dip") || lowerNote.hasPrefix("confinement in response to violation")
            || lowerNote.contains("period of confinement in response to violation")
        let jail = sanction || person.custodyPlace == .jail
        people[index].releaseDate = nil
        people[index].releaseNote = nil
        people[index].custodyDocket = nil
        people[index].lastReleased = release
        let place = person.custodyPlace == .prison ? "state prison" : (person.custodyPlace == .hospital ? "the state hospital" : "the county jail")
        log(.jailOut, personID: person.id, name: person.name, docket: person.custodyDocket ?? person.appearances.last?.docket ?? "",
            on: release, "Released from \(place)" + (person.probation.map { $0.ends > release ? "; returns to probation." : "." } ?? (person.pendingPostRelease != nil ? "; begins post-release supervision." : ".")))
        people[index].stateBedDate = nil
        people[index].stateBedDocket = nil
        if let d = dispositions.lastIndex(where: { $0.personID == person.id && $0.freeFrom == nil }) { dispositions[d].freeFrom = release }
        if var prs = person.pendingPostRelease {
            prs.ends = CourtCalendar.calendar.date(byAdding: .month, value: prs.supervisionMonths, to: release) ?? release
            people[index].postRelease = prs
            people[index].pendingPostRelease = nil
        }
        if let probation = person.probation, probation.ends > currentDate {
            people[index].status = .probation
        } else {
            // Probation that ran out during a CRV or quick dip is finished, not revoked.
            if person.probation != nil && sanction { stats.probationCompleted += 1 }
            people[index].status = .free
            people[index].probation = nil
        }
        // A leftover probation hold (an older save revoked during one) can't keep someone in custody who has walked out.
        if probationHolds[person.id.uuidString] != nil { liftProbationHold(personID: person.id, on: release) }
        if !hospital && !jail { stats.releasedFromPrison += 1 }
        // A few days on a probation sanction isn't news.
        guard announce, !sanction, rng.chance(0.4) else { return }
        // Someone still held on another case didn't walk out of the jail this week.
        let heldOnAnother = awaiting.contains { $0.courtCase?.defendant.personID == person.id && ($0.courtCase?.background?.isJailed ?? false) }
        guard !heldOnAnother else { return }
        let docket = person.custodyDocket ?? person.appearances.last?.docket
        if hospital {
            post(NewsItem(date: release, kind: .community,
                          headline: "\(person.name) released from state hospital",
                          body: "\(person.name), \(person.age(on: currentDate)), was released from a state psychiatric hospital this week after a hearing found that \(person.lastName) is no longer mentally ill or dangerous to others. \(person.lastName) had been committed after a verdict of not guilty by reason of insanity in Hollis County Superior Court.",
                          docket: docket, prominence: 1))
            return
        }
        var body = "\(person.name), \(person.age(on: currentDate)), sentenced in Hollis County Superior Court, was released this week"
        if people[index].status == .probation {
            body += person.probationResumesOnRelease ? " and returns to \(person.probationKind) probation." : " and begins a term of \(person.probationKind) probation."
        } else if people[index].postRelease != nil {
            body += " and begins post-release supervision."
        } else {
            body += "."
        }
        post(NewsItem(date: release, kind: .community,
                      headline: NewsDesk.releaseHeadline(person.name, last: person.lastName, jail: jail, rng: &rng),
                      body: body + " " + NewsDesk.releaseColor(person.lastName, town: rng.pick(county?.towns ?? ["Port Hollis"]), jail: jail, rng: &rng),
                      docket: docket, prominence: 1))
    }

    /// Whether a probation violation hearing for this person is still waiting on the calendar.
    private func violationHearingPending(for personID: UUID) -> Bool {
        let waiting = scheduled.map(\.entry) + (today?.entries.filter(\.isOpen) ?? [])
        return waiting.contains { entry in
            if case .hearing(let h) = entry.matter { return h.personID == personID }
            return false
        }
    }

    private func post(_ item: NewsItem) {
        var item = item
        // The paper began with this judge's first week; earlier investigations are reported from then.
        if item.date < careerStart { item.date = careerStart }
        if let first = item.headline.first, first.isLowercase { item.headline = item.headline.prefix(1).uppercased() + item.headline.dropFirst() }
        // The same filler item doesn't run twice within two months.
        if item.docket == nil, item.kind == .community,
           news.contains(where: { $0.docket == nil && $0.headline == item.headline && abs($0.date.timeIntervalSince(item.date)) < 60 * 86_400 }) { return }
        // Every story has a writer and a page.
        if item.byline == nil || item.section == nil {
            let (reporter, section) = NewsDesk.desk(for: item.kind)
            if item.byline == nil && !item.headline.hasPrefix("Week ") { item.byline = NewsDesk.byline(reporter, paper: county?.newspaper ?? "Ledger") }
            if item.section == nil { item.section = item.headline.hasPrefix("Week ") ? "Your court" : section }
        }
        // The paper reads newest first, whatever order the stories were filed in.
        let index = news.firstIndex { $0.date <= item.date } ?? news.count
        news.insert(item, at: index)
        if news.count > 500 { news.removeLast(news.count - 500) }
    }

    private func lastName(_ name: String) -> String {
        name.components(separatedBy: " ").last ?? name
    }

    // MARK: Case log

    private func log(_ kind: LogEvent.Kind, _ c: CourtCase, on date: Date, _ text: String) {
        log(kind, personID: c.defendant.personID, name: c.defendant.name, docket: c.docket, on: date, text)
    }

    private func log(_ kind: LogEvent.Kind, personID: UUID?, name: String, docket: String, on date: Date, _ text: String) {
        let cal = CourtCalendar.calendar
        let previous = caseLog.last { $0.docket == docket && cal.isDate($0.date, inSameDayAs: date) }?.date
        let when = LogEvent.timed(kind, on: date, after: previous, seed: caseLog.count &+ text.count)
        caseLog.append(LogEvent(date: when, personID: personID, name: name, docket: docket, kind: kind, text: text))
        if caseLog.count > 15_000 { trimCaseLog() }
    }

    /// The log keeps the timelines of cases still open: the oldest entries to go belong to cases already decided.
    private func trimCaseLog() {
        let decided = Set(history.map(\.docket))
        // A docket with anything logged in the past year is still live, whatever the history holds for it (a bond review or a
        // hearing is recorded under the case's docket before the case ends), so its timeline starts where it began.
        let cutoff = (caseLog.last?.date ?? currentDate).addingTimeInterval(-365 * 86_400)
        var live = Set<String>()
        for event in caseLog where event.date >= cutoff { live.insert(event.docket) }
        var excess = caseLog.count - 13_000
        var kept: [LogEvent] = []
        kept.reserveCapacity(caseLog.count)
        for event in caseLog {
            if excess > 0, event.docket.isEmpty || (decided.contains(event.docket) && !live.contains(event.docket)) { excess -= 1; continue }
            kept.append(event)
        }
        caseLog = kept
        // Only if every old case is still open does the oldest history have to go.
        if caseLog.count > 15_000 { caseLog.removeFirst(caseLog.count - 15_000) }
    }

    /// A case note says where the defendant stands on bond once: each new bond ruling replaces the line before it.
    static func latestBondNote(_ note: String) -> String {
        let pattern = #"(In custody since|Still in custody|On release since|Kept held without bond|Held without bond since)[^.]*\.(\s|$)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return note }
        let ns = note as NSString
        let matches = regex.matches(in: note, range: NSRange(location: 0, length: ns.length))
        guard matches.count > 1, let first = matches.first, let last = matches.last else { return note }
        var latest = ns.substring(with: last.range)
        // Still held all along: the custody date is the first one, and the later lines were bond reviews.
        let opening = ns.substring(with: first.range)
        if opening.hasPrefix("In custody since"), latest.hasPrefix("In custody since"), !latest.contains("bond reviewed"),
           let firstDate = opening.dropFirst("In custody since ".count).split(separator: ":").first,
           let lastDate = latest.dropFirst("In custody since ".count).split(separator: ":").first, firstDate != lastDate {
            latest = latest.replacingOccurrences(of: "In custody since \(lastDate):", with: "In custody since \(firstDate):")
            latest = latest.trimmingCharacters(in: .whitespaces)
            if latest.hasSuffix(".") { latest = String(latest.dropLast()) + " (bond reviewed \(lastDate))." }
        }
        var out = note
        for m in matches.reversed() {
            out = (out as NSString).replacingCharacters(in: m.range, with: "")
        }
        out = out.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
        return (out.isEmpty ? "" : out + " ") + latest.trimmingCharacters(in: .whitespaces)
    }

    /// The county's crime rate as the paper reports it, in percent of residents touched by reported crime in a year.
    /// It starts at the state average and moves with what the people this court let go do afterward: new arrests of
    /// people released in the last six months push it up, and a low reoffense rate pulls it down.
    func crimeRate(on date: Date) -> (rate: Double, rearrests: Int, reoffense: Double?) {
        let cal = CourtCalendar.calendar
        let since = cal.date(byAdding: .day, value: -180, to: date) ?? date
        let yearAgo = cal.date(byAdding: .day, value: -365, to: date) ?? date
        let recent = dispositions.filter { r in r.rearrested.map { $0 > since && $0 <= date } ?? false }.count
            + (corrections?.releases.filter { r in r.rearrested.map { $0 > since && $0 <= date } ?? false }.count ?? 0)
        let freed = dispositions.filter { r in (r.freeFrom.map { $0 > yearAgo && $0 <= date }) ?? false }
        let again = freed.filter { r in r.rearrested.map { $0 <= date } ?? false }.count
        let share = freed.count < 5 ? nil : Double(again) / Double(freed.count)
        let rate = 3.0 + 0.08 * Double(recent) + 2.0 * ((share ?? 0.25) - 0.25)
        return (min(9.9, max(1.5, rate)), recent, share)
    }

    /// Older saves wrote "Reported to the Patrol in Cane Creek: a police chase." for something the officers were part of
    /// themselves. The wording is brought up to date once; a line already in the new wording is left alone.
    private static func modernizedLog(_ events: [LogEvent]) -> [LogEvent] {
        guard let regex = try? NSRegularExpression(pattern: #"^Reported to the (.+) in (.+): (a police chase|a traffic stop|a drunk-driving incident|a fatal crash|a crash)\.$"#) else { return events }
        var out = events
        var chases: [String: String] = [:]   // docket: agency
        for i in out.indices where out[i].kind == .crime {
            let text = out[i].text
            let range = NSRange(location: 0, length: text.utf16.count)
            guard let m = regex.firstMatch(in: text, range: range),
                  let agencyR = Range(m.range(at: 1), in: text), let townR = Range(m.range(at: 2), in: text),
                  let whatR = Range(m.range(at: 3), in: text) else { continue }
            let agency = String(text[agencyR]), town = String(text[townR]), what = String(text[whatR])
            switch what {
            case "a police chase":
                out[i].text = "The \(agency) pursues a driver in \(town): a police chase."
                chases[out[i].docket] = agency
            case "a traffic stop": out[i].text = "Traffic stop by the \(agency) in \(town)."
            case "a drunk-driving incident": out[i].text = "Traffic stop by the \(agency) in \(town): a drunk-driving incident."
            case "a fatal crash": out[i].text = "The \(agency) responds to a fatal crash in \(town)."
            default: out[i].text = "The \(agency) responds to a crash in \(town)."
            }
        }
        for i in out.indices where out[i].kind == .investigation {
            if let agency = chases[out[i].docket], out[i].text == "\(agency) opens an investigation." {
                out[i].text = "The driver gets away; the \(agency) opens an investigation."
            }
        }
        return out
    }

    /// An older save's log kept dates only: give each event a time, keeping the order events of a case were logged in.
    private static func timedLog(_ events: [LogEvent]) -> [LogEvent] {
        let cal = CourtCalendar.calendar
        var lastByDocket: [String: Date] = [:]
        var out: [LogEvent] = []
        out.reserveCapacity(events.count)
        for (index, var e) in events.enumerated() {
            let previous = lastByDocket[e.docket].flatMap { cal.isDate($0, inSameDayAs: e.date) ? $0 : nil }
            e.date = LogEvent.timed(e.kind, on: e.date, after: previous, seed: index &+ e.text.count)
            lastByDocket[e.docket] = e.date
            out.append(e)
        }
        return out
    }

    /// A person's whole timeline, oldest first.
    func log(for personID: UUID) -> [LogEvent] {
        caseLog.filter { $0.personID == personID }.sorted { $0.date < $1.date }
    }

    /// What a conviction does to a licensed or certified job: a felony conviction revokes it, a misdemeanor that goes to the heart of the
    /// work suspends it for a year, and a conditional discharge or a prayer for judgment (no conviction entered) leaves it alone. The
    /// person loses the job and, when it is revoked, is barred from that work. The board's action is on the timeline and in the paper.
    private func applyProfessionalConsequences(personIndex index: Int, courtCase: CourtCase, outcome: CaseOutcome) {
        guard outcome.convicted else { return }
        let entered = !outcome.judgments.contains { $0.title.hasPrefix("Prayer for judgment") || $0.title.hasPrefix("Conditional discharge") }
        let felony = outcome.newPriors.contains { $0.ncClass.isFelony }
        applyProfessionalConsequences(personIndex: index, courtCase: courtCase, felony: felony, entered: entered)
    }

    /// The same consequences for a conviction by plea at a calendar call (a plea is a conviction; a prayer for judgment is not one).
    private func applyProfessionalConsequences(personIndex index: Int, courtCase: CourtCase, felony: Bool, entered: Bool) {
        let person = people[index]
        // Someone out of work isn't working the trade; the board has nothing to take from this job.
        guard !person.occupation.lowercased().hasPrefix("unemployed"), !person.occupation.lowercased().hasPrefix("retired") else { return }
        guard person.licenseAction == nil, let trade = StoryProfiler.trade(for: person.occupation) else { return }
        let impaired = courtCase.charges.contains { CaseOrigin.impairedLaws.contains($0.law.id) }
        guard let result = StoryProfiler.consequence(trade: trade, category: courtCase.category, felony: felony, convictionEntered: entered, impaired: impaired) else { return }
        let until = result.revoked ? nil : CourtCalendar.calendar.date(byAdding: .month, value: result.months, to: currentDate)
        people[index].licenseAction = LicenseAction(trade: trade.title, authority: trade.authority, revoked: result.revoked, date: currentDate, until: until, occupation: person.occupation)
        if result.revoked && !person.occupation.lowercased().hasPrefix("former") { people[index].occupation = "Former " + person.occupation.lowercasedPhrase }
        if var stored = people[index].profile { DefendantProfiles.applyLicense(&stored, person: people[index]); people[index].profile = stored; people[index].profileVersion = (people[index].profileVersion ?? 0) + 1 }
        let name = person.name
        let line = result.revoked
            ? "\(trade.authority.prefix(1).uppercased() + trade.authority.dropFirst()) revoked \(name)'s \(trade.title) credential, so \(NameBank.gender(of: name) == .female ? "she" : "he") may not work as a \(trade.title) in North Carolina."
            : "\(trade.authority.prefix(1).uppercased() + trade.authority.dropFirst()) suspended \(name)'s \(trade.title) credential for \(result.months) months."
        log(.court, courtCase, on: currentDate, "Professional consequences: " + line)
        post(NewsItem(date: currentDate, kind: .community,
                      headline: result.revoked ? "\(name) loses \(trade.title) credential after conviction" : "\(name)'s \(trade.title) credential suspended after conviction",
                      body: line + " The action followed \(name)'s conviction in \(courtCase.docket).", docket: courtCase.docket, prominence: 1))
    }

    /// A case's timeline by docket, oldest first.
    /// The timeline starts at the arrest: what was reported, and the investigation before it, are kept in the log (the arrest
    /// and booking times are worked out from them) but never shown, because the report's wording could not always match the case.
    func log(docket: String) -> [LogEvent] {
        var events = caseLog.filter { $0.docket == docket && $0.kind != .crime && $0.kind != .investigation }.sorted { $0.date < $1.date }
        // An arrest line saved by an older career says where but not what for: the charges are added from the case.
        if events.contains(where: { $0.kind == .arrest && $0.text.hasPrefix("Arrested") && !$0.text.contains(" for ") && $0.text.hasSuffix(".") }) {
            let charges = chargesText(forDocket: docket)
            if let charges {
                for i in events.indices where events[i].kind == .arrest && events[i].text.hasPrefix("Arrested by the ") && !events[i].text.contains(" for ") {
                    events[i].text = String(events[i].text.dropLast()) + " for \(charges)."
                }
            }
        }
        return events
    }

    /// The charges of a case still on the books, or the charges its people were last before the court on.
    private func chargesText(forDocket docket: String) -> String? {
        var cases: [CourtCase] = investigations.map(\.courtCase) + bondQueue.map(\.courtCase) + arraignQueue.map(\.courtCase)
        for entry in awaiting.map(\.entry) + scheduled.map(\.entry) {
            if case .trial(let c) = entry.matter { cases.append(c) }
        }
        if let c = cases.first(where: { $0.docket == docket }) { return chargeList(c) }
        for person in people {
            if let appearance = person.appearances.last(where: { $0.docket == docket && !$0.charges.isEmpty }) {
                return appearance.charges.lowercasedPhrase
            }
        }
        return nil
    }

    /// The charges, in words: "second-degree trespass", "driving while impaired and open container", "robbery, assault and 2 more".
    func chargeList(_ c: CourtCase) -> String {
        var order: [String] = []
        var counts: [String: Int] = [:]
        for ch in c.charges {
            let t = ch.law.title.lowercasedPhrase
            if counts[t] == nil { order.append(t) }
            counts[t, default: 0] += 1
        }
        let titles = order.map { (counts[$0] ?? 1) > 1 ? "\($0) (\(counts[$0] ?? 1) counts)" : $0 }
        switch titles.count {
        case 0: return "the charges"
        case 1: return titles[0]
        case 2: return "\(titles[0]) and \(titles[1])"
        default: return "\(titles[0]), \(titles[1]) and \(titles.count - 2) more"
        }
    }

    // MARK: Corrections

    /// Supervised probationers this court placed, per officer, against the caseload officers are meant to carry.
    var probationOverload: Double {
        guard let state = corrections else { return 0 }
        let count = people.filter { $0.status == .probation && ($0.probation?.imposedInThisCourt ?? false) && ($0.probation?.supervised ?? true) }.count
        return Double(count) / Double(max(1, state.officers * Corrections.caseloadPerOfficer))
    }

    /// Cases this court heard in the past year: a young court counts what it expects to hear.
    private func casesHeardLastYear(on date: Date) -> Int {
        let cal = CourtCalendar.calendar
        let yearAgo = cal.date(byAdding: .year, value: -1, to: date) ?? date
        let heard = history.filter { $0.date > yearAgo && ($0.resolvedKind == "trial" || $0.resolvedKind == "hearing") }.count
        let span = cal.dateComponents([.day], from: max(careerStart, yearAgo), to: date).day ?? 365
        guard span >= 120 else { return max(180, heard * 365 / max(span, 1)) }
        return heard * 365 / min(max(span, 1), 365)
    }

    /// Defendants waiting for trial in the jail because this judge set a bond they couldn't post, one case per person.
    private func heldForTrial() -> [CourtCase] {
        var seen = Set<UUID>()
        var held: [CourtCase] = []
        let entries = (today?.entries.filter(\.isOpen) ?? []) + scheduled.map(\.entry) + awaiting.map(\.entry)
        var cases = entries.compactMap { entry -> CourtCase? in
            if case .trial(let c) = entry.matter { return c } else { return nil }
        }
        // A defendant whose case is on a calendar call (today's or a later one), or set for a bond motion, is still in the jail:
        // the roster doesn't lose anyone because a hearing is coming up.
        for entry in entries {
            if case .calendar(let call) = entry.matter { cases += call.matters.compactMap(\.pendingCase) }
        }
        if let call = currentCalendar { cases += call.matters.compactMap(\.pendingCase) }
        if let tried = currentCase { cases.append(tried) }
        cases += arraignQueue.map(\.courtCase)
        // At the hospital for an evaluation, the defendant is not in a jail bed; the hospital roster lists them.
        cases += heldCases.filter { !$0.atHospital }.map(\.courtCase)
        for c in cases {
            guard let bg = c.background, bg.isJailed, bg.heldOnCourtBond == true,
                  person(c.defendant.personID)?.status != .incarcerated, seen.insert(c.defendant.personID).inserted else { continue }
            held.append(c)
        }
        return held
    }

    /// A defendant held on a bond (or without one) for trial, as the jail roster lists them.
    private func pretrialInmate(_ c: CourtCase, on date: Date) -> JailInmate {
        let d = c.defendant
        let charge = c.charges.first?.law.title ?? "Unknown charge"
        let violent = [LawCategory.violent, .robbery, .family].contains(c.category) || Corrections.soundsViolent(charge)
        let felony = c.charges.contains { $0.law.ncClass?.isFelony ?? false }
        let orders = person(d.personID)?.activeOrders(on: date).count ?? 0
        let failures = d.priors.filter { $0.offense.lowercased().contains("failure to appear") }.count
        let days = max(1, c.background?.custodyDays ?? 1)
        // The night the defendant was booked, as the log has it; otherwise counted back from the days held.
        let since = caseLog.last { $0.docket == c.docket && $0.kind == .jailIn }.map { CourtCalendar.calendar.startOfDay(for: $0.date) }
            ?? CourtCalendar.calendar.date(byAdding: .day, value: -days, to: date)
        var flags: [String] = []
        if violent { flags.append("Violent charge") }
        if felony { flags.append("Felony charge") }
        if orders > 0 { flags.append("Stay-away order in force") }
        if !d.priors.isEmpty { flags.append("\(d.priors.count) prior conviction\(d.priors.count == 1 ? "" : "s")") }
        if c.background?.bondStatus.hasPrefix("Held without bond") == true { flags.append("Held without bond") }
        if probationHolds[d.personID.uuidString] != nil { flags.append("Probation hold") }
        if failures > 0 { flags.append("\(failures) earlier failure\(failures == 1 ? "" : "s") to appear") }
        return JailInmate(personID: d.personID, caseID: c.id, name: d.name, age: d.age, docket: c.docket, charge: charge,
                                 kind: .pretrial, since: since, releaseDate: nil, bedDate: nil, bond: c.background?.bondStatus,
                                 violent: violent, felony: felony, priors: d.priors.count,
                                 risk: Corrections.risk(violent: violent, felony: felony, priors: d.priors.count, orders: orders, failures: failures, charge: charge),
                                 flags: flags, releasable: !(c.background?.bondStatus.hasPrefix("Held without bond") ?? false)
                                    && probationHolds[d.personID.uuidString] == nil
                                    && !c.charges.contains { charge in charge.law.ncClass.map { [NCClass.A, .B1, .B2, .C].contains($0) } ?? false },
                                 trialDate: scheduled.first { if case .trial(let t) = $0.entry.matter { return t.id == c.id } else { return false } }?.date,
                                 waitingToPlead: arraignQueue.contains { $0.courtCase.id == c.id },
                                 canPost: c.background?.canPost, reviewSet: bondReviews.contains(c.id),
                                 bondsmanRate: c.background?.bondsmanRate, bondsmanWilling: c.background?.bondsmanWilling,
                                 bondsmanCeiling: c.background?.bondsmanCeiling, bondsmanReason: c.background?.bondsmanReason)
    }

    /// Everyone at Central Regional Hospital for an evaluation or treatment: still in custody on the case, but not in a jail bed.
    func hospitalRoster() -> [HospitalPatient] {
        let date = currentDate
        return heldCases.filter(\.atHospital).map { item in
            let c = item.courtCase
            let held = c.background?.isJailed == true
            return HospitalPatient(personID: c.defendant.personID, caseID: c.id, name: c.defendant.name, age: c.defendant.age,
                                   docket: c.docket, charge: c.charges.first?.law.title ?? "Unknown charge",
                                   since: item.since, expectedBack: item.until, treatment: item.reason.hasPrefix("Evaluation, then treatment"),
                                   heldOnBond: held, bond: c.background?.bondStatus ?? "", reviewSet: bondReviews.contains(c.id),
                                   inmate: held ? pretrialInmate(c, on: date) : nil)
        }.sorted { $0.expectedBack < $1.expectedBack }
    }

    /// Everyone in the county jail tonight because of this court: sentenced, waiting for a prison bed, or held for trial.
    func jailRoster() -> [JailInmate] {
        let date = currentDate
        var roster: [JailInmate] = []
        var seen = Set<UUID>()
        for p in people where p.inCountyJail(on: date) {
            seen.insert(p.id)
            let docket = p.custodyDocket ?? p.appearances.last?.docket ?? ""
            let appearance = p.appearances.last { $0.docket == docket } ?? p.appearances.last
            let charge = appearance?.charges.components(separatedBy: ", ").first ?? "Unknown charge"
            let felony = p.priors.last { $0.docket == docket }?.ncClass.isFelony ?? (p.custodyPlace == .prison)
            let violent = Corrections.soundsViolent(appearance?.charges ?? charge)
            let orders = p.activeOrders(on: date).count
            let failures = (p.violations?.count ?? 0) + p.priors.filter { $0.offense.lowercased().contains("failure to appear") }.count
            var flags: [String] = []
            if violent { flags.append("Violent charge") }
            if orders > 0 { flags.append("Stay-away order in force") }
            if p.priors.count > 1 { flags.append("\(p.priors.count) convictions on record") }
            if failures > 0 { flags.append("\(failures) supervision violation\(failures == 1 ? "" : "s") or missed court date\(failures == 1 ? "" : "s")") }
            let awaiting = p.awaitingStateBed(on: date)
            let note = (p.releaseNote ?? "").lowercased()
            let sanction = note.contains("quick dip") || note.contains("confinement in response to violation")
            roster.append(JailInmate(personID: p.id, caseID: nil, name: p.name, age: p.age(on: date), docket: docket, charge: charge,
                                     kind: awaiting ? .awaitingBed : .sentenced, since: appearance?.date, releaseDate: p.releaseDate,
                                     bedDate: p.stateBedDocket == p.custodyDocket ? p.stateBedDate : nil, bond: nil,
                                     violent: violent, felony: felony, priors: p.priors.count,
                                     risk: Corrections.risk(violent: violent, felony: felony, priors: p.priors.count, orders: orders, failures: failures, charge: charge),
                                     flags: flags, sanction: sanction))
        }
        for c in heldForTrial() where !seen.contains(c.defendant.personID) {
            roster.append(pretrialInmate(c, on: date))
        }
        return roster
    }

    /// A new county starts its own jail and probation office; the judge's record goes along.
    private func ensureCorrections(on date: Date) {
        guard let county, corrections?.countyName != county.name else { return }
        let cases = casesHeardLastYear(on: date)
        corrections = CorrectionsState(countyName: county.name, beds: Corrections.beds(casesPerYear: cases),
                                       officers: Corrections.officers(casesPerYear: cases),
                                       budgetYear: CourtCalendar.calendar.component(.year, from: date))
    }

    /// Counts the jail, prison, and probation each day, assigns state prison beds, and runs the sheriff's notices.
    private func updateCorrections(on date: Date, rng: inout SeededRNG) {
        guard let county else { return }
        let cal = CourtCalendar.calendar
        let year = cal.component(.year, from: date)
        ensureCorrections(on: date)
        guard var state = corrections else { return }
        if let last = state.lastDay, cal.isDate(last, inSameDayAs: date) { return }

        // The county budget grows the jail and the probation office with the court's caseload, never shrinks them.
        if let budget = state.budgetYear, year > budget {
            let cases = casesHeardLastYear(on: date)
            let beds = max(state.beds, Corrections.beds(casesPerYear: cases))
            let officers = max(state.officers, Corrections.officers(casesPerYear: cases))
            if beds > state.beds || officers > state.officers {
                var parts: [String] = []
                if beds > state.beds { parts.append("\(beds - state.beds) jail bed\(beds - state.beds == 1 ? "" : "s")") }
                if officers > state.officers { parts.append("\(officers - state.officers) probation officer\(officers - state.officers == 1 ? "" : "s")") }
                post(NewsItem(date: date, kind: .community, headline: "County budget adds \(parts.joined(separator: " and "))",
                              body: "The \(county.name) commissioners' new budget adds \(parts.joined(separator: " and ")) to keep pace with the Superior Court's caseload. The jail now has \(beds) beds for the court's defendants, and \(officers) officer\(officers == 1 ? "" : "s") supervise the court's probationers.",
                              prominence: 1))
            }
            state.beds = beds
            state.officers = officers
            state.budgetYear = year
            state.yearDaysOver = 0
            state.yearBedDays = 0
        }

        // A prison commitment waits in the county jail until the state has a bed.
        let recentCutoff = cal.date(byAdding: .day, value: -60, to: date) ?? date
        let yearCutoff = cal.date(byAdding: .day, value: -365, to: date) ?? date
        state.prisonAdmissions.removeAll { $0 < yearCutoff }
        let recent = state.prisonAdmissions.filter { $0 >= recentCutoff }.count
        for i in people.indices where people[i].custodyPlace == .prison {
            guard people[i].stateBedDate == nil || people[i].stateBedDocket != people[i].custodyDocket else { continue }
            let docket = people[i].custodyDocket ?? ""
            let committed = people[i].appearances.last { $0.docket == docket }?.date ?? date
            let wait = Corrections.stateBedWait(personID: people[i].id, docket: docket, recentAdmissions: recent)
            people[i].stateBedDate = cal.date(byAdding: .day, value: wait, to: cal.startOfDay(for: committed))
            people[i].stateBedDocket = people[i].custodyDocket
        }

        // Each commitment's move to a state prison bed goes on the record once.
        for i in people.indices where people[i].custodyPlace == .prison && !people[i].awaitingStateBed(on: date)
            && people[i].transferredDocket != people[i].custodyDocket {
            people[i].transferredDocket = people[i].custodyDocket
            let p = people[i]
            log(.prison, personID: p.id, name: p.name, docket: p.custodyDocket ?? "", on: p.stateBedDate ?? date,
                "Transferred from the county jail to state prison.")
        }
        let inJail = people.filter { $0.inCountyJail(on: date) }
        let awaitingBed = inJail.filter { $0.awaitingStateBed(on: date) }.count
        let pretrial = heldForTrial().count
        let jail = inJail.count + pretrial
        let prison = people.filter { $0.custodyPlace == .prison && !$0.awaitingStateBed(on: date) }.count
        let probation = people.filter { $0.status == .probation && ($0.probation?.imposedInThisCourt ?? false) && ($0.probation?.supervised ?? true) }.count
        let postRelease = people.filter { $0.status != .incarcerated && $0.postRelease != nil }.count

        stats.jailBedDays = (stats.jailBedDays ?? 0) + jail
        stats.prisonBedDays = (stats.prisonBedDays ?? 0) + prison
        stats.probationDays = (stats.probationDays ?? 0) + probation
        state.bedDays += jail
        state.yearBedDays += jail
        if jail > state.beds {
            state.daysOver += 1
            state.yearDaysOver += 1
            // People waiting on the state for a prison bed are the state's backlog, not the county's: only the rest
            // of the jail strains the judge's standing.
            if jail - awaitingBed > state.beds { stats.crowdingStrain = (stats.crowdingStrain ?? 0) + 1 }
            stats.crowdedDays = (stats.crowdedDays ?? 0) + 1
        }
        // An overloaded probation office strains the county too, at half the weight of a full jail.
        if Double(probation) > Double(state.officers * Corrections.caseloadPerOfficer) && state.log.count % 2 == 0 {
            stats.crowdingStrain = (stats.crowdingStrain ?? 0) + 1
        }
        if jail > state.peak {
            state.peak = jail
            state.peakDate = date
        }
        state.log.append(CorrectionsDay(date: date, jail: jail, pretrial: pretrial, sentenced: inJail.count - awaitingBed,
                                        awaitingBed: awaitingBed, prison: prison, probation: probation, postRelease: postRelease, beds: state.beds))
        if state.log.count > 1_100 { state.log.removeFirst(state.log.count - 1_100) }
        state.lastDay = date
        corrections = state
        CalendarCalls.jailLoad = state.beds > 0 ? Double(jail - awaitingBed) / Double(state.beds) : 0
        sheriffNotices(jail: jail, on: date, rng: &rng)
    }

    /// The sheriff writes when the jail nears capacity, gives notice before releasing anyone, and then releases
    /// the people the judge hasn't already let go.
    private func sheriffNotices(jail: Int, on date: Date, rng: inout SeededRNG) {
        guard let county, let state = corrections else { return }
        // People waiting on the state for a prison bed are the state's backlog, not the county's: the jail the sheriff
        // counts against its beds leaves them out, the same as the crowding strain does.
        let awaitingBed = people.filter { $0.inCountyJail(on: date) && $0.awaitingStateBed(on: date) }.count
        let cal = CourtCalendar.calendar
        let beds = state.beds
        let ratio = Double(jail) / Double(max(1, beds))
        let sheriff = "Sheriff \(county.sheriff)"
        let shortDate = SentenceFormat.shortDate(date)
        if let index = state.notices.lastIndex(where: \.isOpen) {
            let notice = state.notices[index]
            switch notice.kind {
            case .nearCapacity:
                if jail - awaitingBed > beds {
                    corrections?.notices[index].closed = date
                    corrections?.notices[index].outcome = "The jail went over capacity on \(shortDate)."
                } else if ratio < Corrections.warnAt - 0.08 {
                    corrections?.notices[index].closed = date
                    corrections?.notices[index].outcome = "The count fell back to \(jail) of \(beds) beds by \(shortDate)."
                }
            case .releases:
                let ordered = state.releases.filter { $0.byJudge && $0.date >= notice.issued }.count
                let floor = Int(Double(beds) * Corrections.releaseFloor)
                let due = notice.deadline.map { date >= $0 } ?? true
                // The notice stands until the jail has some room again, or until the deadline finds it within capacity.
                if jail - awaitingBed <= floor || (due && jail - awaitingBed <= beds) {
                    standing(.jailRecovered, "The jail is back under capacity without early releases", on: date)
                    corrections?.notices[index].closed = date
                    corrections?.notices[index].outcome = ordered > 0
                        ? "Back under capacity on \(shortDate) after you ordered \(ordered) release\(ordered == 1 ? "" : "s"). The sheriff released no one."
                        : "Back under capacity on \(shortDate). The sheriff released no one."
                } else if due {
                    let released = sheriffReleases(rng: &rng)
                    corrections?.notices[index].closed = date
                    corrections?.notices[index].outcome = "The sheriff released \(released) \(released == 1 ? "person" : "people") on \(shortDate)"
                        + (ordered > 0 ? ", after you ordered \(ordered) release\(ordered == 1 ? "" : "s")." : ".")
                    if released > 0 {
                        standing(.sheriffReleased, "The sheriff released \(released) from the crowded jail", on: date)
                        post(NewsItem(date: date, kind: .community, headline: "Sheriff releases \(released) early from crowded \(county.name) jail",
                                      body: "\(sheriff) released \(released) \(released == 1 ? "inmate" : "inmates") early this week to bring the jail back under capacity. The jail held \(jail) of the Superior Court's defendants in space for \(beds). \"I gave the court notice,\" the sheriff said. \"We can't stack people in the hallways.\"",
                                      prominence: 2))
                    }
                }
            }
        }
        guard corrections?.openNotice == nil else { return }
        let lastRelease = state.notices.last { $0.kind == .releases }
        let recentRelease = lastRelease.map { date.timeIntervalSince($0.closed ?? $0.issued) < 7 * 86_400 } ?? false
        if jail - awaitingBed > beds && !recentRelease {
            let deadline = cal.date(byAdding: .day, value: Corrections.noticeDays, to: date) ?? date
            corrections?.notices.append(SheriffNotice(kind: .releases, issued: date, deadline: deadline, population: jail, beds: beds,
                message: "Judge, the jail is holding \(jail) of your defendants in space for \(beds). Unless the count comes down, I'll begin releasing inmates on \(SentenceFormat.shortDate(deadline)), starting with those whose charges and records concern me least. You may choose who goes first from the jail roster. No one held for the State's prisons can be released."))
            // The paper writes about the first notice in a while, not every one.
            let newsworthy = lastRelease.map { date.timeIntervalSince($0.issued) > 45 * 86_400 } ?? true
            if newsworthy {
            standing(.jailNotice, "The sheriff warned the jail is over capacity", on: date)
            post(NewsItem(date: date, kind: .community, headline: "\(county.name) jail over capacity; sheriff warns of early releases",
                          body: "The \(county.name) jail is holding \(jail) Superior Court defendants in space for \(beds), and \(sheriff) has notified Judge \(lastName(judgeName ?? "")) that early releases will begin in \(Corrections.noticeDays) days if the count doesn't come down.",
                          prominence: 2))
            }
        } else if ratio >= Corrections.warnAt {
            let lastWarning = state.notices.last { $0.kind == .nearCapacity }?.issued ?? .distantPast
            guard date.timeIntervalSince(lastWarning) > 21 * 86_400 else { return }
            corrections?.notices.append(SheriffNotice(kind: .nearCapacity, issued: date, population: jail, beds: beds,
                message: "Judge, a heads-up: the jail is holding \(jail) of your defendants in space for \(beds). If it goes over, I'll have to give notice of early releases."))
        }
        if (corrections?.notices.count ?? 0) > 80 { corrections?.notices.removeFirst() }
    }

    /// The sheriff picks who goes: the lowest-risk people on the roster, judged by their charges and records, until
    /// the jail is a little under capacity.
    private func sheriffReleases(rng: inout SeededRNG) -> Int {
        guard let state = corrections else { return 0 }
        let target = Int(Double(state.beds) * Corrections.releaseFloor)
        let roster = jailRoster()
        var count = roster.filter { $0.kind != .awaitingBed }.count
        var released = 0
        // The sheriff reads the same file the judge does, but not always the same way.
        let candidates = roster.filter(\.canRelease).map { ($0, $0.risk + Double(rng.int(-8...8)) / 100) }.sorted { $0.1 < $1.1 }
        for (inmate, _) in candidates where count > target {
            releaseEarly(inmate, byJudge: false, rng: &rng)
            count -= 1
            released += 1
        }
        return released
    }

    /// Defendants waiting for trial who are out on conditions of release, newest release first.
    func outOnBond() -> [OnReleaseDefendant] {
        var seen = Set<UUID>()
        var out: [OnReleaseDefendant] = []
        let entries = (today?.entries.filter(\.isOpen) ?? []) + scheduled.map(\.entry) + awaiting.map(\.entry)
        var cases = entries.compactMap { entry -> CourtCase? in
            if case .trial(let c) = entry.matter { return c } else { return nil }
        }
        cases += arraignQueue.map(\.courtCase)
        for c in cases {
            guard let bg = c.background, !bg.isJailed, bg.bondStatus != "Not yet arrested.", seen.insert(c.id).inserted,
                  person(c.defendant.personID)?.status != .incarcerated else { continue }
            let since = caseLog.last { $0.docket == c.docket && ($0.kind == .jailOut || $0.kind == .early || $0.kind == .bond) }.map { CourtCalendar.calendar.startOfDay(for: $0.date) }
            out.append(OnReleaseDefendant(caseID: c.id, personID: c.defendant.personID, name: c.defendant.name, age: c.defendant.age,
                                          docket: c.docket, charge: c.charges.first?.law.title ?? "",
                                          conditions: bg.bondStatus, since: since,
                                          trialDate: scheduled.first { if case .trial(let t) = $0.entry.matter { return t.id == c.id } else { return false } }?.date))
        }
        return out.sorted { ($0.since ?? .distantPast) > ($1.since ?? .distantPast) }
    }

    /// Sets a review of a jailed defendant's conditions of release for the next bond session.
    func requestBondReview(caseID: UUID) {
        guard !bondReviews.contains(caseID) else { return }
        bondReviews.append(caseID)
        if let c = (scheduled.map(\.entry) + awaiting.map(\.entry)).compactMap({ entry -> CourtCase? in
            if case .trial(let t) = entry.matter, t.id == caseID { return t } else { return nil }
        }).first ?? heldCases.first(where: { $0.courtCase.id == caseID })?.courtCase {
            log(.court, c, on: currentDate, "The court set a review of conditions of release for the next bond session.")
        }
        save()
    }

    func bondReviewPending(_ caseID: UUID) -> Bool { bondReviews.contains(caseID) }

    /// The judge's own picks from the jail roster while the sheriff's notice is open.
    func orderEarlyRelease(_ personIDs: Set<UUID>) {
        guard !personIDs.isEmpty, let county else { return }
        var rng = SeededRNG(seed: seedBase ^ UInt64(abs(Int(currentDate.timeIntervalSince1970)) / 86_400) ^ 0xE41A)
        let picked = jailRoster().filter { personIDs.contains($0.personID) && $0.canRelease }
        for inmate in picked { releaseEarly(inmate, byJudge: true, rng: &rng) }
        guard !picked.isEmpty else { return }
        let judge = lastName(judgeName ?? "")
        post(NewsItem(date: currentDate, kind: .community,
                      headline: "Judge \(judge) orders \(picked.count) released from crowded jail",
                      body: "Facing the sheriff's notice that the \(county.name) jail was over capacity, Judge \(judge) ordered \(picked.count) \(picked.count == 1 ? "defendant" : "defendants") released early. The judge chose them from the jail roster.",
                      prominence: 1))
        // The count drops tonight; a notice the releases satisfied closes now.
        // People waiting for a state bed do not count toward the jail's crowding.
        let jail = jailRoster().filter { $0.kind != .awaitingBed }.count
        if let index = corrections?.notices.lastIndex(where: { $0.isOpen && $0.kind == .releases }),
           jail <= Int(Double(corrections?.beds ?? 0) * Corrections.releaseFloor) {
            corrections?.notices[index].closed = currentDate
            corrections?.notices[index].outcome = "Back under capacity on \(SentenceFormat.shortDate(currentDate)) after you ordered \(picked.count) release\(picked.count == 1 ? "" : "s"). The sheriff released no one."
        }
        save()
    }

    private func releaseEarly(_ inmate: JailInmate, byJudge: Bool, rng: inout SeededRNG) {
        defer { syncProfileCustody(on: currentDate) }
        let date = currentDate
        if byJudge && inmate.kind != .awaitingBed {
            let violent = Corrections.soundsViolent(inmate.charge)
            standing(violent ? .earlyReleaseViolent : .earlyReleaseNonviolent,
                     "Released early from the jail — \(inmate.name), \(inmate.charge.lowercased())", on: date)
        }
        let cal = CourtCalendar.calendar
        let shortDate = SentenceFormat.shortDate(date)
        let judge = lastName(judgeName ?? "")
        var days = 0
        switch inmate.kind {
        case .awaitingBed:
            return
        case .sentenced:
            guard let index = people.firstIndex(where: { $0.id == inmate.personID }), people[index].inCountyJail(on: date) else { return }
            if let end = people[index].releaseDate, end != .distantFuture {
                days = max(0, cal.dateComponents([.day], from: date, to: end).day ?? 0)
            }
            releaseFromCustody(index, on: date, announce: false, rng: &rng)
            people[index].appearances.append(PersonRecord.Appearance(docket: inmate.docket, date: date, charges: "Early release from the county jail",
                outcome: byJudge ? "Released early on your order to ease jail crowding, with \(days) day\(days == 1 ? "" : "s") left to serve"
                                 : "Released early by the sheriff to ease jail crowding, with \(days) day\(days == 1 ? "" : "s") left to serve"))
        case .pretrial:
            guard let caseID = inmate.caseID else { return }
            let reason = byJudge ? "on Judge \(judge)'s order to ease jail crowding" : "by the sheriff to ease jail crowding"
            func freeCase(_ c: inout CourtCase) {
                guard c.id == caseID else { return }
                // The days held up to today are counted before the release is written.
                creditJailTime(&c, through: date)
                guard var bg = c.background else { return }
                days = bg.custodyDays
                bg.onRelease = true
                bg.heldOnCourtBond = false
                bg.bondStatus = "Released on a written promise to appear on \(shortDate) \(reason), after \(bg.custodyDays) day\(bg.custodyDays == 1 ? "" : "s") in custody."
                c.background = bg
            }
            func freeCall(_ call: inout CalendarCall) {
                for k in call.matters.indices {
                    guard var pending = call.matters[k].pendingCase else { continue }
                    freeCase(&pending)
                    call.matters[k].pendingCase = pending
                }
            }
            func free(_ entry: inout DocketEntry) {
                if case .calendar(var call) = entry.matter { freeCall(&call); entry.matter = .calendar(call); return }
                guard case .trial(var c) = entry.matter, c.id == caseID else { return }
                freeCase(&c)
                entry.matter = .trial(c)
            }
            for i in arraignQueue.indices { freeCase(&arraignQueue[i].courtCase) }
            for i in heldCases.indices { freeCase(&heldCases[i].courtCase) }
            if var tried = currentCase { freeCase(&tried); currentCase = tried }
            if var call = currentCalendar { freeCall(&call); currentCalendar = call }
            if var day = today {
                for i in day.entries.indices { free(&day.entries[i]) }
                today = day
            }
            for i in scheduled.indices { free(&scheduled[i].entry) }
            for i in awaiting.indices { free(&awaiting[i].entry) }
        }
        if inmate.kind == .pretrial {
            log(.early, personID: inmate.personID, name: inmate.name, docket: inmate.docket, on: date,
                byJudge ? "Released early on your order to ease jail crowding; out on a written promise to appear." : "Released early by the sheriff to ease jail crowding; out on a written promise to appear.")
        } else {
            log(.early, personID: inmate.personID, name: inmate.name, docket: inmate.docket, on: date,
                byJudge ? "Released early on your order to ease jail crowding, \(days) days short of the term." : "Released early by the sheriff to ease jail crowding, \(days) days short of the term.")
        }
        corrections?.releases.append(EarlyRelease(personID: inmate.personID, name: inmate.name, docket: inmate.docket, charge: inmate.charge,
                                                  date: date, byJudge: byJudge, pretrial: inmate.kind == .pretrial, days: days))
        if (corrections?.releases.count ?? 0) > 400 { corrections?.releases.removeFirst() }
        dispositions.append(DispositionRecord(personID: inmate.personID, docket: inmate.docket, group: .early, date: date, freeFrom: date))
        if byJudge { stats.earlyReleasesOrdered = (stats.earlyReleasesOrdered ?? 0) + 1 }
        else { stats.earlyReleasesBySheriff = (stats.earlyReleasesBySheriff ?? 0) + 1 }

        // Some of the people let out early are arrested again: more often the riskier ones.
        let propensity = person(inmate.personID)?.propensity ?? 0.3
        guard rng.chance(min(0.55, 0.04 + inmate.risk * 0.3 + propensity * 0.3)) else { return }
        let incident = cal.date(byAdding: .day, value: rng.int(25...200), to: date) ?? date
        let last = inmate.name.components(separatedBy: " ").last ?? inmate.name
        let by = byJudge ? "on Judge \(judge)'s order" : "by the sheriff"
        pending.append(PendingEvent(due: incident, news: NewsItem(
            date: incident, kind: .arrest, headline: "\(last), released early from crowded jail, charged again",
            body: "\(inmate.name), released early from the \(county?.name ?? "county") jail on \(shortDate) \(by) to ease crowding, is accused of a new offense committed since the release, according to the \(county?.sheriffsOffice ?? "Sheriff's Office"). A grand jury has not yet acted.",
            docket: inmate.docket, prominence: 2), personID: inmate.personID))
        // Someone already judged here comes back to this court on the new charge.
        guard inmate.kind == .sentenced, let p = person(inmate.personID) else { return }
        let toCourt = cal.date(byAdding: .day, value: rng.int(56...100), to: incident) ?? incident
        let fitting = FollowUpCases.newCharges.filter { FollowUpCases.fits($0, age: p.age(on: incident)) }
        let note = byJudge ? "You ordered \(inmate.name) released early from the crowded jail on \(shortDate)."
                           : "The sheriff released \(inmate.name) early from your over-capacity jail on \(shortDate)."
        pending.append(PendingEvent(due: toCourt, news: NewsItem(
            date: toCourt, kind: .arrest, headline: "\(inmate.name) indicted; case returns to Judge \(judge)",
            body: "A \(county?.name ?? "county") grand jury returned an indictment against \(inmate.name), released early from the jail last year. The case is set before Judge \(judge).",
            docket: inmate.docket), personID: inmate.personID,
            reoffense: Reoffense(personID: inmate.personID, templateKeys: (fitting.isEmpty ? FollowUpCases.newCharges : fitting).shuffled(using: &rng),
                                 victimName: nil, incident: incident, note: note, priorOffense: inmate.charge, priorDate: p.appearances.last?.date ?? date)))
    }

    /// Moves the judge's standing by one of the rules in StandingRule, and keeps the reason for the Standing card.
    func standing(_ rule: StandingRule, _ reason: String, on date: Date? = nil) {
        var ledger = stats.ledger ?? StandingLedger()
        var shift = rule.shift(on: date ?? currentDate, reason)
        if let key = StandingLedger.decisionKey(reason) {
            shift.publicApproval = ledger.limitPublic(shift.publicApproval, key: key, on: shift.date)
        }
        ledger.apply(shift)
        stats.ledger = ledger
        journal.record(JournalEntry(date: shift.date, kind: rule.journalKind, name: StandingLedger.decisionKey(reason) ?? "", docket: "",
                                    category: nil, detail: String(reason.prefix(140)),
                                    flags: [String(String(describing: rule).prefix { $0 != "(" })]), seed: seedBase)
    }

    /// The day's turn of standing: recent rulings fade a little, a crowded jail wears on the county, and when the court
    /// has lost every quarter, the paper starts covering what its rulings are costing the county.
    private func standingDay(on date: Date, rng: inout SeededRNG) {
        let cal0 = CourtCalendar.calendar
        var ledger = stats.ledger ?? StandingLedger()
        ledger.fade()
        if let state = corrections, let day = state.log.last, day.jail - day.awaitingBed > state.beds {
            ledger.apply(StandingRule.jailOverCapacityDay.shift(on: date, "Jail over capacity"), record: false)
        }
        // A month without anything the public held against the court: people notice the quiet.
        let lastSore = ledger.recent.first { $0.publicApproval < 0 }?.date ?? careerStart
        let since = max(lastSore, ledger.lastQuietCredit ?? careerStart)
        if (cal0.dateComponents([.day], from: since, to: date).day ?? 0) >= 30 {
            ledger.apply(StandingRule.quietMonth.shift(on: date, "A month with no complaints from the public"))
            ledger.lastQuietCredit = date
        }
        journalDigest(on: date, ledger: &ledger, rng: &rng)
        stats.ledger = ledger
        guard let county, let judgeName else { return }
        let live = liveSurvey
        let ratings = [live.prosecutors, live.defenseBar, live.overall, live.publicApproval]
        let judge = lastName(judgeName)
        if ratings.allSatisfy({ $0 < StandingCoverage.lowMark }) {
            let gap = ledger.lastCoverage.map { CourtCalendar.calendar.dateComponents([.day], from: $0, to: date).day ?? 0 } ?? .max
            guard gap >= StandingCoverage.daysBetween else { return }
            // The story is about whatever has hurt the court most in recent weeks.
            var byTopic: [StandingTopic: Double] = [:]
            for s in ledger.recent.prefix(20) { byTopic[s.topic, default: 0] += s.publicApproval + s.prosecutors + s.defense + s.overall }
            if let state = corrections, let day = state.log.last, day.jail - day.awaitingBed > state.beds { byTopic[.crowding, default: 0] -= 6 }
            let topic = byTopic.min { $0.value < $1.value }?.key ?? .release
            let example = ledger.recent.first { $0.topic == topic && $0.reason.contains(" — ") }?.reason.components(separatedBy: " — ").last
            let jail = corrections.flatMap { state in state.log.last.map { (held: $0.jail, beds: state.beds) } }
            let story = StandingCoverage.story(topic: topic, judge: judge, county: county.name.replacingOccurrences(of: " County", with: ""),
                                               example: example, jail: jail, rng: &rng)
            post(NewsItem(date: date, kind: .community, headline: story.headline, body: story.body, prominence: 2))
            ledger.lastCoverage = date
            ledger.covering = true
        } else if ledger.covering && ratings.allSatisfy({ $0 >= StandingCoverage.recoveredMark }) {
            let story = StandingCoverage.turnaround(judge: judge, county: county.name.replacingOccurrences(of: " County", with: ""))
            post(NewsItem(date: date, kind: .community, headline: story.headline, body: story.body, prominence: 1))
            ledger.covering = false
        }
        stats.ledger = ledger
    }

    /// A new arrest of someone this court let go: counted against the disposition that freed the person.
    private func noteRearrest(_ personID: UUID, on date: Date) {
        // The arrest and the indictment that follows are one new case, counted once.
        let sameCase = dispositions.contains { $0.personID == personID && ($0.rearrested.map { abs($0.timeIntervalSince(date)) < 150 * 86_400 } ?? false) }
        if !sameCase, let index = dispositions.lastIndex(where: { $0.personID == personID && $0.rearrested == nil && ($0.freeFrom ?? .distantFuture) <= date }) {
            dispositions[index].rearrested = date
        }
        if let index = corrections?.releases.lastIndex(where: { $0.personID == personID && $0.rearrested == nil && $0.date <= date }) {
            corrections?.releases[index].rearrested = date
            stats.earlyReleaseRearrests = (stats.earlyReleaseRearrests ?? 0) + 1
            let name = people.first { $0.id == personID }?.name
            if corrections?.releases[index].byJudge ?? false {
                standing(.rearrestedAfterEarlyRelease, "Arrested again after you released them early" + (name.map { " — \($0)" } ?? ""), on: date)
            } else {
                standing(.reoffendedAfterRuling, "Arrested again after the sheriff's early release" + (name.map { " — \($0)" } ?? ""), on: date)
            }
        }
    }

    // MARK: Persistence

    // MARK: The career journal and the story director

    /// Every three months or so the paper recaps the judge's record, from the journal: cases decided, people held
    /// or released, and one named decision with what came of it. The recap only states what the journal holds.
    private func journalDigest(on date: Date, ledger: inout StandingLedger, rng: inout SeededRNG) {
        let cal = CourtCalendar.calendar
        if let last = ledger.lastDigest, (cal.dateComponents([.day], from: last, to: date).day ?? 0) < 91 { return }
        guard let judgeName else { return }
        let entries = journal.entries(seed: seedBase)
        let since = cal.date(byAdding: .day, value: -91, to: date) ?? date
        let recent = entries.filter { $0.date > since }
        let verdicts = recent.filter { $0.kind == .verdict }
        guard verdicts.count >= 4 else { return }
        let convicted = verdicts.filter { $0.flags.contains("convicted") }.count
        let held = recent.filter { $0.kind == .heldWithoutBond }
        let violentReleases = recent.filter { $0.kind == .bondRelease && $0.flags.contains { $0.hasPrefix("releasedViolent") } }
        let returned = violentReleases.compactMap { release in
            entries.first { $0.kind == .reoffense && $0.name == release.name && $0.date >= release.date }.map { (release, $0) }
        }
        let last = lastName(judgeName)
        var body = "In the last three months Judge \(last) decided \(verdicts.count) case\(verdicts.count == 1 ? "" : "s"): \(convicted) conviction\(convicted == 1 ? "" : "s") and \(verdicts.count - convicted) acquittal\(verdicts.count - convicted == 1 ? "" : "s") or dismissal\(verdicts.count - convicted == 1 ? "" : "s")."
        if !held.isEmpty { body += " \(held.count) \(held.count == 1 ? "defendant was" : "defendants were") held without bond." }
        if !violentReleases.isEmpty {
            body += " \(violentReleases.count) charged with violent felonies \(violentReleases.count == 1 ? "was" : "were") released before trial; \(returned.count) \(returned.count == 1 ? "has" : "have") been arrested again."
        }
        if let (release, again) = returned.first {
            body += " \(release.name), released on \(SentenceFormat.shortDate(release.date)), was arrested again on \(SentenceFormat.shortDate(again.date))."
        } else if let example = held.last {
            body += " \(example.name) was held without bond on \(SentenceFormat.shortDate(example.date))."
        }
        let headlines = ["Judge \(last)'s quarter in court, by the numbers", "A look back at Judge \(last)'s recent rulings",
                         "Courthouse tally: what Judge \(last) decided this season"]
        ledger.lastDigest = date
        post(NewsItem(date: date, kind: .community, headline: rng.pick(headlines), body: body, prominence: 1, section: "Courts"))
    }

    /// Every decision of this career, kept in its own file.
    let journal = DecisionJournal()
    var journalEntries: [JournalEntry] { journal.entries(seed: seedBase) }

    /// The playthrough as the story director reads it: the court's books and the journal, in one snapshot.
    private func directorSnapshot() -> DirectorSnapshot {
        let entries = journal.entries(seed: seedBase)
        let cal = CourtCalendar.calendar
        let cutoff = cal.date(byAdding: .day, value: -90, to: currentDate) ?? currentDate
        var snap = DirectorSnapshot()
        snap.week = weekNumber
        snap.jail = corrections?.log.last?.jail ?? 0
        snap.beds = corrections?.beds ?? 0
        snap.awaiting = awaiting.count
        snap.pipelineTarget = Double(pipelineTarget)
        snap.drawn = entries.reversed().filter { $0.kind == .caseDrawn }.prefix(14).map { Set($0.flags) }
        let verdicts = entries.reversed().filter { $0.kind == .verdict }
        snap.verdicts = verdicts.prefix(12).map { $0.flags.contains("convicted") }
        let sentenced = verdicts.prefix(20).filter { $0.flags.contains("convicted") }
        snap.activeShare = sentenced.count < 5 ? nil : Double(sentenced.filter { $0.flags.contains("active") }.count) / Double(sentenced.count)
        snap.reoffenses90 = entries.filter { $0.kind == .reoffense && $0.date > cutoff }.count
        snap.violentReleases90 = entries.filter { $0.kind == .bondRelease && $0.date > cutoff && $0.flags.contains { $0.hasPrefix("releasedViolent") } }.count
        return snap
    }

    private func save() {
        let data = SaveData(judgeName: judgeName, county: county, currentDate: currentDate, docketSequence: docketSequence,
                            history: history, people: people, news: news, pending: pending,
                            currentCase: currentCase, currentHearing: currentHearing, recentTemplates: recentTemplates,
                            usedSignatures: usedSignatures, seedBase: seedBase,
                            currentCalendar: currentCalendar, retrials: retrials, stats: stats,
                            today: today, scheduled: scheduled, openingMinutes: openingMinutes, sessionEnds: sessionEnds,
                            digest: digest, appeals: appeals, recentLineKeys: recentLineKeys, careerStart: careerStart,
                            weekNumber: weekNumber, lightWeeks: lightWeeks, yearStartStats: yearStartStats,
                            reputation: reputation, lastYearReviewed: lastYearReviewed, unseated: unseated,
                            reliefQueue: reliefQueue, murderLastWeek: murderLastWeek, reoffenseQueue: reoffenseQueue,
                            freshAppeals: freshAppeals, arrestOrders: arrestOrders, calendarLog: calendarLog, schedule: schedule, awaiting: awaiting,
                            weekTally: weekTally, mood: mood, investigations: investigations, placeHistory: placeHistory, residents: residents,
                            officerRecords: officerRecords, lawyerRecords: lawyerRecords, living: living, bondQueue: bondQueue,
                            showCauseQueue: showCauseQueue, corrections: corrections, dispositions: dispositions, arraignQueue: arraignQueue, caseLog: caseLog, bondReviews: bondReviews, heldCases: heldCases, pendingRearrests: pendingRearrests, pleaCredits: pleaCredits, judgeMemory: memory, varietyCounts: Variety.counts, probationHolds: probationHolds, victimFacts: VictimMemory.known)
        SaveStore.saveInBackground(data)
    }

    private func load() {
        // Before a new build touches the career, keep it as it was.
        SaveStore.backUpBeforeUpdate(build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0")
        // The newest copy that can be read wins; one that can't is kept aside, never deleted, and the next copy is tried.
        var loaded: SaveData?
        let copies = SaveStore.candidates()
        for (label, raw) in copies {
            do {
                loaded = try JSONDecoder().decode(SaveData.self, from: raw)
                if label != copies.first?.label { NSLog("JudgeSim: restored the career from %@", label) }
                break
            } catch {
                SaveStore.keepUnreadable(raw, from: label)
                NSLog("JudgeSim: the career in %@ could not be read and was kept aside: %@", label, String(describing: error))
            }
        }
        guard let data = loaded else { return }
        judgeName = data.judgeName
        county = data.county
        currentDate = data.currentDate
        docketSequence = data.docketSequence
        history = data.history
        people = data.people
        news = data.news
        // Older saves announced new ADAs without adding them to the roster; add the ones the paper reported.
        if var roster = county {
            for item in news.reversed() where item.headline == "New assistant district attorney sworn in" {
                if let name = item.body.components(separatedBy: ", a graduate").first, !name.isEmpty, !roster.assistantDAs.contains(name) {
                    roster.assistantDAs.append(name)
                    if roster.assistantDAs.count > 6 { roster.assistantDAs.removeFirst() }
                }
            }
            county = roster
        }
        pending = data.pending
        currentCase = data.currentCase
        currentHearing = data.currentHearing
        recentTemplates = data.recentTemplates
        usedSignatures = data.usedSignatures ?? []
        seedBase = data.seedBase
        currentCalendar = data.currentCalendar
        retrials = data.retrials ?? []
        stats = data.stats ?? CareerStats()
        scheduled = data.scheduled ?? []
        digest = data.digest ?? []
        appeals = data.appeals ?? []
        recentLineKeys = data.recentLineKeys ?? []
        openingMinutes = Self.courtOpening(data.openingMinutes ?? openingMinutes)
        sessionEnds = data.sessionEnds ?? sessionFriday(for: currentDate)
        today = data.today
        // Older saves didn't record the first week; the earliest record stands in for it.
        careerStart = data.careerStart ?? CourtCalendar.monday(onOrBefore: ([currentDate] + history.map(\.date) + news.map(\.date)).min() ?? currentDate)
        weekNumber = data.weekNumber ?? calendarWeekNumber
        lightWeeks = data.lightWeeks ?? false
        reputation = data.reputation ?? []
        unseated = data.unseated ?? false
        yearStartStats = data.yearStartStats
        lastYearReviewed = data.lastYearReviewed
        reliefQueue = data.reliefQueue ?? []
        murderLastWeek = data.murderLastWeek ?? false
        reoffenseQueue = data.reoffenseQueue ?? []
        arrestOrders = data.arrestOrders ?? []
        calendarLog = data.calendarLog ?? []
        freshAppeals = data.freshAppeals ?? []
        schedule = data.schedule ?? CourtSchedule()
        awaiting = data.awaiting ?? []
        weekTally = data.weekTally ?? CourtDay.Tally()
        mood = data.mood ?? CourthouseMood()
        investigations = data.investigations ?? []
        bondQueue = data.bondQueue ?? []
        showCauseQueue = data.showCauseQueue ?? []
        corrections = data.corrections
        dispositions = data.dispositions ?? []
        arraignQueue = data.arraignQueue ?? []
        caseLog = Self.modernizedLog(Self.timedLog(data.caseLog ?? []))
        // Recent family names carry over between sessions, so a restart doesn't bring the same surnames right back.
        NameBank.recentSurnames = Array(people.suffix(600).compactMap { $0.name.components(separatedBy: " ").last })
        // Older saves piled a new bond line onto a case's note at every review; keep only the latest.
        for i in scheduled.indices { scheduled[i].entry.note = scheduled[i].entry.note.map(Self.latestBondNote) }
        for i in awaiting.indices { awaiting[i].entry.note = awaiting[i].entry.note.map(Self.latestBondNote) }
        bondReviews = data.bondReviews ?? []
        heldCases = data.heldCases ?? []
        // Bond hearings and bond motions still waiting on the calendar from an older build get today's short wording.
        if var day = today {
            for e in day.entries.indices where day.entries[e].isOpen {
                guard case .calendar(var call) = day.entries[e].matter else { continue }
                for m in call.matters.indices {
                    let old = call.matters[m]
                    guard let c = old.pendingCase, old.summary.count > 260 else { continue }
                    var rng = SeededRNG(seed: c.seed ^ 0x5407)
                    var fresh: CalendarMatter
                    switch old.kind {
                    case .firstAppearance: fresh = CalendarCalls.bondMatter(for: c, rng: &rng)
                    case .bondModification: fresh = CalendarCalls.bondReductionMatter(for: c, on: day.date, rng: &rng)
                    default: continue
                    }
                    fresh.id = old.id
                    // Keep the arrest date the old card gave.
                    let when = old.summary.regexRange(of: #"arrested on [A-Z][a-z]+ \d{1,2}, \d{4}"#, options: .regularExpression).map { String(old.summary[$0]) }
                    fresh.summary = fresh.summary.replacingOccurrences(of: "arrested this week", with: when ?? "arrested recently")
                    call.matters[m] = fresh
                }
                day.entries[e].matter = .calendar(call)
            }
            today = day
        }
        pendingRearrests = data.pendingRearrests ?? []
        pleaCredits = data.pleaCredits ?? [:]
        // Everyone held in the jail on a case waiting in this court is on the roster and the bed count, whatever path
        // put them there (older saves only marked the bonds set at a hearing).
        func markHeld(_ entry: inout DocketEntry) {
            guard case .trial(var c) = entry.matter, var bg = c.background, bg.isJailed,
                  bg.bondStatus != "Not yet arrested." else { return }
            // Held on a bond the defendant can plainly make: the bond gets posted.
            // A bond the court already ruled the defendant couldn't post stays unposted; only older files get this fix.
            if bg.heldOnCourtBond != true, !bg.bondStatus.hasPrefix("Held without bond"), let amount = Corrections.dollars(in: bg.bondStatus), let cash = bg.canPost,
               BailMoney(cash: cash, feeRate: bg.bondsmanRate ?? 0.15, bondsman: bg.bondsmanWilling ?? false, ceiling: bg.bondsmanCeiling ?? 250_000).canMake(amount) {
                bg.onRelease = true
                bg.heldOnCourtBond = false
                bg.bondStatus += " Posted the $\(amount.formatted()) bond."
                c.background = bg
                entry.matter = .trial(c)
                log(.jailOut, c, on: currentDate, "Posted the $\(amount.formatted()) bond and left the jail.")
                return
            }
            guard bg.heldOnCourtBond == nil else { return }
            bg.heldOnCourtBond = true
            c.background = bg
            entry.matter = .trial(c)
        }
        for i in scheduled.indices { markHeld(&scheduled[i].entry) }
        for i in awaiting.indices { markHeld(&awaiting[i].entry) }
        ensureCorrections(on: currentDate)
        placeHistory = data.placeHistory ?? [:]
        residents = data.residents ?? []
        officerRecords = data.officerRecords ?? [:]
        lawyerRecords = data.lawyerRecords ?? [:]
        memory = data.judgeMemory ?? JudgeMemory()
        Variety.counts = data.varietyCounts ?? [:]
        probationHolds = data.probationHolds ?? [:]
        VictimMemory.known = data.victimFacts ?? [:]
        if let day = data.corrections?.log.last, day.beds > 0 { CalendarCalls.jailLoad = Double(day.jail - day.awaitingBed) / Double(day.beds) }
        ensureStaff()
        dropViolationMatters()
        living = data.living ?? CountyLife.begin(seed: seedBase)
        Gazetteer.living = living
        CalendarCalls.prosecutorEdge = mood.prosecutorEdge
        CourthouseMood.current = mood
        // Runs only after every field is restored: it may save, and an earlier save would drop today's calendar.
        backfillAppeals()
        if today == nil && judgeName != nil {
            // An older save: start the calendar today, keeping any matter left open.
            currentDate = CourtCalendar.weekday(onOrAfter: currentDate)
            sessionEnds = sessionFriday(for: currentDate)
            var day = buildDay(currentDate, kind: .trial, sessionDay: 1)
            if let currentCase { day.entries.insert(DocketEntry(matter: .trial(currentCase)), at: 0) }
            if let currentHearing { day.entries.insert(DocketEntry(matter: .hearing(currentHearing)), at: 0) }
            if let currentCalendar { day.entries.insert(DocketEntry(matter: .calendar(currentCalendar)), at: 0) }
            currentCase = nil
            currentHearing = nil
            currentCalendar = nil
            today = day
            save()
        }
    }
}

// MARK: - Court calendar planner

/// One matter on the court calendar, with where it is projected to fall.
struct PlannedMatter: Identifiable {
    enum Kind { case calendarCall, trial, hearing }
    enum Source {
        /// On today's docket.
        case today(entryID: UUID, matterID: UUID)
        /// Set for a later day.
        case scheduled(UUID)
        /// Not yet on the calendar, but every court week has one.
        case expected
    }

    let id: String
    let kind: Kind
    let source: Source
    let title: String
    let subtitle: String
    let minutes: Int
    var notes: [String]
    var courtCase: CourtCase?
    var done = false
    var outcome: String?
    /// Set past the day's limit.
    var carriesOver = false
    var start: Date?
    var day: Date?

    var canContinue: Bool {
        guard kind != .calendarCall, !done else { return false }
        if case .expected = source { return false }
        return true
    }
}

/// Something else on the calendar: a holiday, an appeal, a release, an election.
struct CalendarEvent: Identifiable {
    enum Kind { case holiday, appeal, release, probation, election, year }
    let id = UUID()
    let date: Date
    let kind: Kind
    let title: String
    let detail: String

    var icon: String {
        switch kind {
        case .holiday: return "flag.fill"
        case .appeal: return "building.columns"
        case .release: return "door.left.hand.open"
        case .probation: return "checkmark.seal"
        case .election: return "checkmark.rectangle.stack.fill"
        case .year: return "chart.bar.doc.horizontal"
        }
    }
}

/// A court week as it stands now: what is set for each day, and how full each day is against the judge's limits.
struct WeekPlan: Identifiable {
    var id: Date { monday }
    let monday: Date
    /// The days the judge sits this week.
    let courtDays: [Date]
    let holidays: [(Date, String)]
    let isCurrent: Bool
    /// The trials the week takes under the judge's limits.
    let cap: Int
    var matters: [PlannedMatter]
    /// Trial seats still open on the days ahead, for cases waiting for a date.
    var openSeats: Int
    var minutesByDay: [Date: Int]
    /// Courtroom minutes in a day, from opening to the last call at 4:30.
    let dayCapacity: Int
    /// Each day's limit.
    let limits: [Date: DayLimit]
    /// Days the judge booked off.
    let daysOff: [Date]

    var trialsSet: Int { matters.filter { $0.kind == .trial && !$0.carriesOver }.count }
    /// Matters set past a day's limit.
    var carryingOver: Int { matters.filter(\.carriesOver).count }
    var plannedMinutes: Int { minutesByDay.values.reduce(0, +) }
    var capacity: Int { dayCapacity * max(1, courtDays.count) }

    func matters(on day: Date) -> [PlannedMatter] {
        matters.filter { $0.day.map { CourtCalendar.isSameDay($0, day) } ?? false }
    }

    func load(on day: Date) -> Double {
        Double(minutesByDay[CourtCalendar.calendar.startOfDay(for: day)] ?? 0) / Double(max(1, dayCapacity))
    }

    func limit(on day: Date) -> DayLimit { limits[CourtCalendar.calendar.startOfDay(for: day)] ?? .closed }

    func isOff(_ day: Date) -> Bool { daysOff.contains { CourtCalendar.isSameDay($0, day) } }
}

extension GameState {

    /// Courtroom minutes from opening to the last call at 4:30.
    var courtMinutesPerDay: Int { max(60, 16 * 60 + 30 - openingMinutes) }

    /// This week and the weeks after it, as the calendar stands now.
    func weekPlans(count: Int = 12) -> [WeekPlan] {
        guard let day = today else { return [] }
        let cal = CourtCalendar.calendar
        let first = CourtCalendar.monday(onOrBefore: day.date)
        return (0..<count).compactMap { offset in
            guard let monday = cal.date(byAdding: .day, value: 7 * offset, to: first) else { return nil }
            return weekPlan(monday: monday, today: day)
        }
    }

    private func planned(_ entry: DocketEntry, source: PlannedMatter.Source) -> PlannedMatter {
        var notes: [String] = []
        var courtCase: CourtCase?
        let kind: PlannedMatter.Kind
        switch entry.matter {
        case .trial(let c):
            kind = .trial
            courtCase = c
            if let bg = c.background, bg.isJailed { notes.append("Defendant held in jail \(bg.custodyDays) day\(bg.custodyDays == 1 ? "" : "s") awaiting trial") }
            if Self.isMurder(c) { notes.append("Murder trial") }
            if c.background?.arrangementPresented == true { notes.append("A plea arrangement is expected; a shorter hearing") }
            if c.continuanceMotion != nil { notes.append("A party will move to continue when it is called") }
            if c.defendant.isReturning { notes.append("You've seen this defendant before") }
            if let victim = c.victimName { notes.append("Victim: \(victim)") }
        case .hearing(let h):
            kind = .hearing
            notes.append("\(h.personName), on probation for \(h.probation.offense.lowercasedPhrase)")
        case .calendar(let call):
            kind = .calendarCall
            let pleas = call.matters.filter { $0.kind == .quickPlea }.count
            notes.append("\(call.matters.count) short matters" + (pleas > 0 ? ", \(pleas) with a plea" : ""))
        }
        if entry.continuances > 0 { notes.append("Continued \(entry.continuances == 1 ? "once" : "\(entry.continuances) times")") }
        if entry.carriedOver == true { notes.append("Moved from a full or closed day") }
        if let requests = entry.requests, !requests.isEmpty {
            notes.append("Follow-up evidence ordered: \(requests.count) request\(requests.count == 1 ? "" : "s")")
        }
        if entry.resume != nil { notes.append("Picks up where it left off") }
        let id: String
        switch source {
        case .today(let entryID, _): id = entryID.uuidString
        case .scheduled(let sid): id = sid.uuidString
        case .expected: id = UUID().uuidString
        }
        return PlannedMatter(id: id, kind: kind, source: source, title: entry.title, subtitle: entry.subtitle,
                             minutes: entry.estimatedMinutes, notes: notes, courtCase: courtCase,
                             done: !entry.isOpen, outcome: entry.isOpen ? nil : entry.outcome)
    }

    /// One day's matters in the order they're heard, with projected start times. Anything past the day's limits is marked.
    private func lay(_ matters: inout [PlannedMatter], on day: Date, from start: Date, limit: DayLimit) -> Int {
        let cal = CourtCalendar.calendar
        var clock = start
        var minutes = 0
        var trials = 0, hearings = 0
        for index in matters.indices where !matters[index].done {
            matters[index].day = cal.startOfDay(for: day)
            switch matters[index].kind {
            case .trial:
                trials += 1
                if trials > limit.trials {
                    matters[index].carriesOver = true
                    matters[index].notes.insert("Over your limit of \(limit.trials) trial\(limit.trials == 1 ? "" : "s") for this day", at: 0)
                }
            case .hearing:
                hearings += 1
                if hearings > limit.hearings {
                    matters[index].carriesOver = true
                    matters[index].notes.insert("Over your limit of \(limit.hearings) hearing\(limit.hearings == 1 ? "" : "s") for this day", at: 0)
                }
            case .calendarCall:
                break
            }
            matters[index].start = clock
            minutes += matters[index].minutes
            clock = cal.date(byAdding: .minute, value: matters[index].minutes, to: clock) ?? clock
        }
        return minutes
    }

    private func weekPlan(monday: Date, today day: CourtDay) -> WeekPlan {
        let cal = CourtCalendar.calendar
        let todayStart = cal.startOfDay(for: day.date)
        let weekdays = (0..<5).compactMap { cal.date(byAdding: .day, value: $0, to: monday) }
        let sitting = weekdays.filter { schedule.sits(on: $0) }
        var limits: [Date: DayLimit] = [:]
        for d in weekdays { limits[d] = schedule.limit(on: d) }
        var all: [PlannedMatter] = []
        var minutes: [Date: Int] = [:]
        var openSeats = 0
        let isCurrent = cal.isDate(monday, inSameDayAs: CourtCalendar.monday(onOrBefore: todayStart))
        for d in weekdays {
            let limit = limits[d] ?? .closed
            var matters: [PlannedMatter] = []
            if cal.isDate(d, inSameDayAs: todayStart) {
                matters = day.entries.map { planned($0, source: .today(entryID: $0.id, matterID: $0.matterID)) }
                let spent = max(0, cal.dateComponents([.minute], from: CourtCalendar.opening(on: d, minutesAfterMidnight: openingMinutes), to: day.clock).minute ?? 0)
                minutes[d] = spent + lay(&matters, on: d, from: max(day.clock, CourtCalendar.opening(on: d, minutesAfterMidnight: openingMinutes)), limit: limit)
                // Done matters show on today too.
                for index in matters.indices where matters[index].done { matters[index].day = d }
            } else if d > todayStart {
                if isFirstSittingDayOfWeek(d) {
                    let expected = lightWeeks ? 4 : 6
                    matters.append(PlannedMatter(id: "call-\(d.timeIntervalSince1970)", kind: .calendarCall, source: .expected,
                                                 title: "Administrative calendar call", subtitle: "Pleas, bond hearings, motions and arraignments",
                                                 minutes: 20 * expected,
                                                 notes: ["The week's short matters are set when the day opens; usually \(expected - 2)–\(expected)"]))
                }
                // Hearings after trials, the way the day is called: jailed defendants and resumed trials first.
                let set = scheduled.filter { cal.isDate($0.date, inSameDayAs: d) }
                let trials = set.filter { if case .trial = $0.entry.matter { return true } else { return false } }
                    .sorted { lhs, rhs in
                        func rank(_ s: ScheduledMatter) -> Int {
                            if s.entry.resume != nil { return 0 }
                            if case .trial(let c) = s.entry.matter, c.background?.isJailed == true { return 1 }
                            return 2
                        }
                        return rank(lhs) < rank(rhs)
                    }
                matters += trials.map { planned($0.entry, source: .scheduled($0.id)) }
                matters += set.filter { if case .hearing = $0.entry.matter { return true } else { return false } }
                    .map { planned($0.entry, source: .scheduled($0.id)) }
                minutes[d] = lay(&matters, on: d, from: CourtCalendar.opening(on: d, minutesAfterMidnight: openingMinutes), limit: limit)
                if schedule.sits(on: d) { openSeats += max(0, limit.trials - trials.count) }
            }
            all += matters
        }
        let off = weekdays.filter { schedule.isOff($0) }
        return WeekPlan(monday: monday, courtDays: sitting, holidays: CourtCalendar.holidays(inWeekOf: monday), isCurrent: isCurrent,
                        cap: sitting.reduce(0) { $0 + (limits[$1]?.trials ?? 0) }, matters: all, openSeats: openSeats,
                        minutesByDay: minutes, dayCapacity: courtMinutesPerDay, limits: limits, daysOff: off)
    }

    /// Everything else on the calendar between two dates.
    func calendarEvents(from start: Date, to end: Date) -> [CalendarEvent] {
        let cal = CourtCalendar.calendar
        func inRange(_ d: Date) -> Bool { d >= cal.startOfDay(for: start) && d <= end }
        var events: [CalendarEvent] = []
        let years = Set([cal.component(.year, from: start), cal.component(.year, from: end)])
        for year in years.sorted() {
            for (date, name) in CourtCalendar.holidays(in: year) where inRange(date) {
                events.append(CalendarEvent(date: date, kind: .holiday, title: name, detail: "State court holiday. The courthouse is closed."))
            }
            let election = CourtCalendar.electionDay(in: year)
            if inRange(election), !unseated, onBallot(in: year),
               Reputation.isElectionYear(year, careerStartYear: cal.component(.year, from: careerStart)) {
                events.append(CalendarEvent(date: election, kind: .election, title: "Election Day",
                                            detail: "Your seat on the Superior Court bench is on the ballot."))
            }
            if let newYear = cal.date(from: DateComponents(year: year, month: 1, day: 1)), inRange(newYear) {
                events.append(CalendarEvent(date: newYear, kind: .year, title: "Year in review",
                                            detail: "The bar survey of your court and the year in review come out."))
            }
        }
        for appeal in appeals where appeal.isPending {
            if inRange(appeal.briefsDue) {
                events.append(CalendarEvent(date: appeal.briefsDue, kind: .appeal, title: "Briefs due: \(appeal.caption)",
                                            detail: "\(appeal.docket) · Appeal by \(appeal.appellant)"))
            }
            if let argument = appeal.argument, inRange(argument) {
                events.append(CalendarEvent(date: argument, kind: .appeal, title: "Oral argument: \(appeal.caption)",
                                            detail: "\(appeal.docket) · Court of Appeals, Raleigh"))
            }
            if inRange(appeal.decisionDue) {
                events.append(CalendarEvent(date: appeal.decisionDue, kind: .appeal, title: "Decision expected: \(appeal.caption)",
                                            detail: "\(appeal.docket) · \(appeal.issue)"))
            }
        }
        for person in people {
            if person.status == .incarcerated, let release = person.releaseDate, inRange(release) {
                events.append(CalendarEvent(date: release, kind: .release, title: "\(person.name) due for release",
                                            detail: person.releaseNote ?? "Projected release from custody."))
            }
            if person.status == .probation, let term = person.probation, inRange(term.ends) {
                events.append(CalendarEvent(date: term.ends, kind: .probation, title: "\(person.name)'s probation ends",
                                            detail: "\(term.docket) · \(term.offense)"))
            }
        }
        return events.sorted { $0.date < $1.date }
    }

    /// Moves a matter to another day because the calendar is too full. The court's own reset costs neither side anything.
    func resetForCongestion(_ matter: PlannedMatter, to date: Date) {
        let target = nextSittingDay(onOrAfter: max(date, nextCourtDate))
        let note = "Reset by the court to \(SentenceFormat.shortDate(target)): the calendar was too full."
        switch matter.source {
        case .scheduled(let id):
            guard let index = scheduled.firstIndex(where: { $0.id == id }) else { return }
            scheduled[index].date = target
            if matter.kind == .trial { happened(.moved(caption: matter.title, to: target)) }
            scheduled[index].entry.carriedOver = true
            scheduled[index].entry.note = ((scheduled[index].entry.note ?? "") + " " + note).trimmingCharacters(in: .whitespaces)
            scheduled.sort { $0.date < $1.date }
            save()
        case .today(_, let matterID):
            continueMatter(matterID, to: target, reason: "The court's calendar was too full.", snapshot: nil)
            if let index = scheduled.lastIndex(where: { $0.entry.matterID == matterID }) {
                scheduled[index].entry.carriedOver = true
                save()
            }
        case .expected:
            break
        }
    }
}
