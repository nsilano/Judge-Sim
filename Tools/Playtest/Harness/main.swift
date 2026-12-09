import Foundation

// Plays a Judge Sim career headlessly: every matter on every court day, decided the way a judge with the chosen
// temperament would, with each screen's substance written to a transcript and contradictions flagged as they happen.
//
//   Playtest [weeks] [style] [transcript path]
//   style: lenient | harsh | mixed (default mixed)

let args = CommandLine.arguments

// MARK: - Scan: build every written case and check all of its text

/// Every string inside a value, found by walking its fields.
func strings(in value: Any, into out: inout [String], depth: Int = 0) {
    guard depth < 12 else { return }
    if let s = value as? String { out.append(s); return }
    for child in Mirror(reflecting: value).children { strings(in: child.value, into: &out, depth: depth + 1) }
}

let firstSet = Set(NameBank.firstNames), lastSet = Set(NameBank.lastNames)
let namePattern = try! NSRegularExpression(pattern: "\\b([A-Z][a-z]+) ([A-Z][a-z']+(?:-[A-Z][a-z]+)?)\\b")

/// Person names ("First Last") a text mentions, by the game's own name banks.
func names(in text: String) -> [String] {
    let ns = text as NSString
    return namePattern.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
        let first = ns.substring(with: m.range(at: 1)), last = ns.substring(with: m.range(at: 2))
        return firstSet.contains(first) && lastSet.contains(last) ? "\(first) \(last)" : nil
    }
}

/// Testimony and exhibits must agree with the case: nobody is named who isn't part of it, and a victim who died
/// doesn't take the stand.
@MainActor func consistency(_ c: CourtCase, template t: CaseTemplate, county: County) {
    var known = Set<String>([c.defendant.name, c.prosecutor, c.defenseAttorney] + c.witnesses.map(\.name) + [c.victimName].compactMap { $0 })
    known.formUnion([county.districtAttorney, county.chiefPublicDefender, county.clerk, county.sheriff, county.policeChief])
    known.formUnion(county.assistantDAs + county.assistantPDs + county.privateCounsel + county.troopers)
    known.formUnion(county.detectives.map(\.name) + county.officers.map(\.name))
    known.formUnion(Gazetteer.regulars(for: county).values)
    known.formUnion(t.extras.values.flatMap { $0 })
    // The case file itself is the record of who is involved.
    var fileText = [c.summary] + c.charges.map(\.specification)
    strings(in: c.background as Any, into: &fileText)
    strings(in: c.investigation as Any, into: &fileText)
    fileText += c.evidence.map { $0.title + ". " + $0.detail }
    for text in fileText { known.formUnion(names(in: text)) }
    let knownLast = Set(known.compactMap { $0.split(separator: " ").last.map(String.init) })
    var testimony: [String] = []
    for w in c.witnesses { strings(in: w, into: &testimony) }
    for text in testimony {
        for name in names(in: text) where !known.contains(name) {
            let last = String(name.split(separator: " ").last ?? "")
            if !knownLast.contains(last) { flag("\(t.key): \"\(name)\" is named in testimony or an exhibit but isn't part of the case — \"\(text.prefix(110))\"") }
        }
    }
    // Clock times, dates, and dollar amounts in testimony should come from the case file.
    let file = fileText.joined(separator: " ")
    func minutes(_ t: String) -> Int? {
        let parts = t.lowercased().replacingOccurrences(of: ".", with: "").split(whereSeparator: { $0 == ":" || $0 == " " })
        guard parts.count >= 3, var h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
        if parts[2].hasPrefix("p") && h != 12 { h += 12 }
        if parts[2].hasPrefix("a") && h == 12 { h = 0 }
        return h * 60 + m
    }
    func matches(_ pattern: String, _ text: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }
    let timeRE = #"\b\d{1,2}:\d{2} [ap]\.m\."#
    let fileTimes = matches(timeRE, file).compactMap(minutes)
    let months = "January|February|March|April|May|June|July|August|September|October|November|December"
    let fileDates = Set(matches("(\(months)) \\d{1,2}\\b", file))
    let money = #"\$[\d,]+"#
    let fileAmounts = matches(money, file).compactMap { Int($0.dropFirst().replacingOccurrences(of: ",", with: "")) }
    for text in testimony {
        if !fileTimes.isEmpty {
            for tm in matches(timeRE, text) {
                if let m = minutes(tm), !fileTimes.contains(where: { abs($0 - m) <= 120 || abs($0 - m) >= 1320 }) {
                    flag("\(t.key) [time]: testimony says \(tm), the file's times are \(matches(timeRE, file).prefix(4).joined(separator: ", ")) — \"\(text.prefix(100))\"")
                }
            }
        }
        if !fileDates.isEmpty {
            for d in matches("(\(months)) \\d{1,2}\\b", text) where !fileDates.contains(d) {
                flag("\(t.key) [date]: testimony says \(d), not a date in the file — \"\(text.prefix(100))\"")
            }
        }
        for a in matches(money, text) {
            guard let v = Int(a.dropFirst().replacingOccurrences(of: ",", with: "")), v >= 500, !fileAmounts.isEmpty else { continue }
            if !fileAmounts.contains(where: { abs(Double($0 - v)) <= Double(max($0, v)) * 0.15 }) && !fileAmounts.contains(where: { $0 > v * 2 }) {
                flag("\(t.key) [money]: testimony says \(a), the file's amounts are \(matches(money, file).prefix(4).joined(separator: ", ")) — \"\(text.prefix(100))\"")
            }
        }
    }
    if Consequences.victimDied(c), let v = c.victimName, c.witnesses.contains(where: { $0.name == v }) {
        flag("\(t.key): the victim died but \(v) testifies")
    }
    if c.witnesses.contains(where: { $0.name == c.defendant.name && $0.isDefendant != true }) {
        flag("\(t.key): the defendant is listed as an ordinary witness")
    }
}

@MainActor func scanAll() {
    let county = County.generate(seed: 42)
    var flagged = 0
    var total = 0
    var qa = 0
    let templates = Array(CaseTemplates.byKey.values).sorted { $0.key < $1.key }
    for t in templates {
        for seed in [UInt64(7), 99, 1234, 5150] {
            var rng = SeededRNG(seed: seed)
            let ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: Date(), docketSequence: 2000, recentTemplateKeys: [])
            let c = CaseGenerator.build(t, seed: seed, band: .strong, context: ctx, rng: &rng)
            var texts: [String] = []
            strings(in: c, into: &texts)
            total += texts.count
            consistency(c, template: t, county: county)
            datesAgree(c, where: t.key)
            bodyAndAge(c, age: t.story?.victim?.age, where: t.key)
            qa += texts.filter { $0.hasPrefix("\"") }.count
            for text in texts where text.count > 8 {
                let before = findings.count
                checkText(text, where: t.key)
                if findings.count > before { flagged += 1 }
            }
        }
    }
    // The news that follows each written case, filled the way the game fills it.
    var beatCount = 0
    for (key, beats) in StoryAftermath.beats {
        for beat in beats {
            beatCount += 1
            var text = (beat.headline + " " + beat.body).replacingOccurrences(of: "{D}", with: "Pat Doe").replacingOccurrences(of: "{DL}", with: "Doe")
                .replacingOccurrences(of: "{JUDGE}", with: "Hale").replacingOccurrences(of: "{V}", with: "Sam Roe").replacingOccurrences(of: "{VL}", with: "Roe")
            for (k, v) in Gender.male.tokens(for: "D") { text = text.replacingOccurrences(of: "{\(k)}", with: v) }
            for (k, v) in Gender.female.tokens(for: "V") { text = text.replacingOccurrences(of: "{\(k)}", with: v) }
            checkText(text, where: "aftermath \(key)")
        }
    }
    print("Scanned \(beatCount) news follow-ups.")
    chainCheck(county: county)
    print("Scanned \(templates.count) cases, \(total) text fields (\(qa) quoted answers). \(findings.count) flags.")
    for f in Set(findings).sorted() { print("- " + f) }
}

/// The same injury on the same side everywhere ("left arm" never becomes "right arm"), and the victim's age the
/// same wherever it's given.
func bodyAndAge(_ c: CourtCase, age victimAge: Int?, where key: String) {
    var texts: [String] = []
    strings(in: c, into: &texts)
    let all = texts.joined(separator: " \n ").lowercased()
    let parts = ["arm", "leg", "hand", "eye", "knee", "shoulder", "hip", "wrist", "ankle", "foot", "ear", "cheek", "temple", "side", "thigh", "forearm", "elbow", "ribs", "lung", "kidney", "humerus", "femur", "orbital"]
    for part in parts {
        let left = all.contains("left \(part)"), right = all.contains("right \(part)")
        if left && right {
            findings.append("\(key) [injury]: both 'left \(part)' and 'right \(part)' appear in the case")
        }
    }
    // The victim's age: "{V}, 15," in the text against the case's victim facts.
    if let v = c.victimName, let age = victimAge {
        let pattern = "\(v), "
        var search = c.summary[...]
        while let r = search.range(of: pattern) {
            let tail = search[r.upperBound...].prefix(4)
            let digits = tail.prefix { $0.isNumber }
            if let n = Int(digits), n != age, n < 120 {
                findings.append("\(key) [age]: the summary gives \(v) as \(n), the case facts say \(age)")
            }
            search = search[r.upperBound...]
        }
    }
}

/// A holiday or a weekday named in the summary has to match the incident date: "Halloween night" is October 31, and
/// "Friday night, October 3" has to fall on a Friday.
func datesAgree(_ c: CourtCase, where key: String) {
    guard let incident = c.investigation?.facts?.incident else { return }
    let cal = Calendar.current
    let m = cal.component(.month, from: incident), d = cal.component(.day, from: incident), wd = cal.component(.weekday, from: incident)
    let text = c.summary
    let holidays: [(String, Bool)] = [
        ("Halloween night", m == 10 && d == 31), ("On Halloween", m == 10 && d == 31), ("Christmas Eve", m == 12 && d == 24),
        ("Christmas morning", m == 12 && d == 25), ("Christmas Day", m == 12 && d == 25), ("New Year's Eve", m == 12 && d == 31),
        ("New Year's Day", m == 1 && d == 1), ("Fourth of July", m == 7 && d == 4), ("July 4th", m == 7 && d == 4),
        ("Valentine's Day", m == 2 && d == 14), ("Christmas parade", m == 12 && d <= 20),
        ("Thanksgiving", m == 11 && wd == 5 && (22...28).contains(d))]
    for (phrase, ok) in holidays where text.contains(phrase) && !ok {
        findings.append("\(key) [date]: the summary says \(phrase), but the incident is \(SentenceFormat.shortDate(incident))")
    }
    let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    let monthName = DateFormatter().monthSymbols[m - 1]
    for (i, name) in names.enumerated() where i + 1 != wd {
        for dateText in ["\(monthName) \(d)", "\(d) \(monthName)"] {
            guard let r = text.range(of: dateText) else { continue }
            let window = text[text.index(r.lowerBound, offsetBy: -min(80, text.distance(from: text.startIndex, to: r.lowerBound)))..<r.lowerBound]
            // Only the sentence the date is in.
            let before = window.split(separator: ".", omittingEmptySubsequences: false).last.map(String.init) ?? String(window)
            if before.contains(name) {
                findings.append("\(key) [date]: the summary puts \(name) next to \(dateText), which falls on a \(names[wd - 1])")
            }
        }
    }
}

/// Builds each written case, then each follow-up the news can bring back, for the same person, the way the game does,
/// and checks that the second case is about the same person and the right earlier case.
@MainActor func chainCheck(county: County) {
    var chains = 0
    var samples: [String] = []
    let cal = CourtCalendar.calendar
    for (key, beats) in StoryAftermath.beats.sorted(by: { $0.key < $1.key }) {
        for beat in beats where !beat.followUps.isEmpty {
            for seed in [UInt64(11), 202, 3003] {
                let start = cal.date(from: DateComponents(year: 2027, month: 3, day: 10)) ?? Date()
                let ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: start, docketSequence: 3000, recentTemplateKeys: [])
                guard let t = CaseTemplates.byKey[key] else { findings.append("chain \(key): no such written case"); continue }
                var trng = SeededRNG(seed: seed)
                let c = CaseGenerator.build(t, seed: seed, band: .strong, context: ctx, rng: &trng)
                guard c.templateKey == key else { findings.append("chain \(key): the original case itself came out as \(c.templateKey)"); continue }
                let d = c.defendant
                let person = PersonRecord(id: d.personID, name: d.name, birthYear: cal.component(.year, from: start) - d.age,
                                          occupation: d.occupation, background: d.background, priors: d.priors,
                                          releaseDate: nil, probation: nil, propensity: 0.5, profile: d.profile)
                let later = cal.date(byAdding: .day, value: 200, to: start) ?? start
                var next = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: later, docketSequence: 3100,
                                                 recentTemplateKeys: [key], returning: person, storySlot: false)
                next.forcedTemplateKeys = beat.followUps
                let carried = beat.sameVictim ? c.victimName : beat.victimRole.flatMap { role in c.witnesses.first { $0.role == role }?.name }
                next.victimOverride = carried
                next.priorOffense = c.charges.first?.law.title
                next.priorDate = start
                next.incidentDaysAgo = 60
                let f = CaseGenerator.generate(seed: seed &+ 1, context: next)
                chains += 1
                let tag = "chain \(key) -> \(f.templateKey)"
                if !beat.followUps.contains(f.templateKey) {
                    findings.append("\(tag): none of \(beat.followUps) fit a \(d.age)-year-old \(NameBank.gender(of: d.name)) defendant, so an unrelated case came instead")
                    continue
                }
                if f.defendant.name != d.name { findings.append("\(tag): defendant changed from \(d.name) to \(f.defendant.name)") }
                if f.defendant.personID != d.personID { findings.append("\(tag): defendant is a different person record") }
                if abs(f.defendant.age - d.age) > 1 { findings.append("\(tag): defendant was \(d.age), now \(f.defendant.age)") }
                var texts: [String] = []
                strings(in: f, into: &texts)
                let all = texts.joined(separator: "\n")
                if let prior = next.priorOffense, !all.lowercased().contains(prior.lowercased()) {
                    findings.append("\(tag): the follow-up never names the earlier offense (\(prior))")
                }
                if beat.victimRole != nil, f.victimName != carried {
                    findings.append("\(tag): the follow-up victim should be \(carried ?? "the original witness"), got \(f.victimName ?? "none")")
                }
                if let v = c.victimName {
                    if beat.sameVictim {
                        if f.victimName != v { findings.append("\(tag): should be the same victim \(v), got \(f.victimName ?? "none")") }
                    } else if all.contains(v) {
                        findings.append("\(tag): the earlier victim \(v) appears in a case about someone else")
                    }
                }
                // Anyone else from the first case (witnesses, officers) who turns up should be the same person in the same role.
                for w in c.witnesses where all.contains(w.name) && w.name != d.name && w.name != c.victimName {
                    if !f.witnesses.contains(where: { $0.name == w.name }) {
                        findings.append("\(tag): \(w.name) (\(w.role) in the first case) is mentioned but isn't part of the follow-up")
                    }
                }
                consistency(f, template: (FollowUpCases.all + CaseTemplates.all).first { $0.key == f.templateKey }!, county: county)
                for text in texts where text.count > 8 { checkText(text, where: tag) }
                if seed == 11 {
                    let first = c.summary.prefix(160)
                    samples.append("\(key) [\(d.name), \(d.age)]: \(first)...\n   -> \(f.templateKey) [\(f.defendant.name), \(f.defendant.age), victim \(f.victimName ?? "none")]: \(f.summary.prefix(260))...")
                }
            }
        }
    }
    print("Chained \(chains) original-to-follow-up cases.")
    try? samples.joined(separator: "\n\n").write(toFile: "/out/chains.txt", atomically: true, encoding: .utf8)
}

/// `Playtest loadsave <save file> <weeks> <transcript>` loads an older version's saved career first.
let loadSavePath: String? = args.count > 2 && args[1] == "loadsave" ? args[2] : nil
if let path = loadSavePath {
    guard let data = FileManager.default.contents(atPath: path) else { print("no save at \(path)"); exit(1) }
    UserDefaults.standard.set(data, forKey: SaveStore.legacyKey)
}
let shift = loadSavePath == nil ? 0 : 1
let weeks = args.count > 1 + 2 * shift ? Int(args[1 + 2 * shift]) ?? 8 : 8
let style = loadSavePath == nil && args.count > 2 ? args[2] : "mixed"
nonisolated(unsafe) var deadVictimNames = Set<String>()
let outPath: String = {
    if loadSavePath != nil { return args.count > 4 ? args[4] : "playtest.txt" }
    if args.count > 2 && args[1] == "stories" { return args[2] }
    return args.count > 3 ? args[3] : "playtest.txt"
}()

var rng = SeededRNG(seed: UInt64(Date().timeIntervalSince1970))
var transcript: [String] = []
var findings: [String] = []

func log(_ line: String = "") { transcript.append(line) }
func flag(_ line: String) {
    findings.append(line)
    transcript.append("!! FLAG: " + line)
}
func short(_ date: Date) -> String { SentenceFormat.shortDate(date) }
func days(_ from: Date, _ to: Date) -> Int { CourtCalendar.calendar.dateComponents([.day], from: from, to: to).day ?? 0 }

/// How readily this judge convicts and how hard it sentences.
let convictRate = style == "lenient" || style == "reckless" ? 0.5 : (style == "harsh" ? 0.85 : 0.68)

nonisolated(unsafe) var game: GameState!

var seenNews = 0
var seenNewsKeys = Set<String>()
var backlog: [String] = []
var heardKeys = Set<String>()
var sameNameFlagged = Set<String>()
var contemptHeard = 0
var petitionsHeard: [String: Int] = [:]
var incidentsSeen: [String: Int] = [:]
var continuedIDs: [String: Date] = [:]
var hearingDates: [UUID: Date] = [:]

// MARK: - Trials

/// Rules on the courtroom incidents at one point in the case, the way a player might; true when the ruling sent the
/// case to another date.
@MainActor func ruleOnIncidents(_ s: CaseSession, _ moment: CourtIncident.Moment, _ c: CourtCase) -> Bool {
    for incident in s.incidents(at: moment) where s.rulings.choice(for: incident) == nil {
        let o = rng.pick(incident.options)
        s.chooseIncident(incident, o)
        incidentsSeen[incident.kind.rawValue, default: 0] += 1
        log("  Incident: \(incident.title) -> \(o.label)\(o.error ? " [appealable error]" : "")")
        checkText(incident.title + ". " + incident.body + " " + o.label + ". " + o.result, where: "incident \(c.docket)")
        if o.effect == .removeWitness, let id = o.witnessID, s.courtCase.witnesses.contains(where: { $0.id == id }) {
            flag("\(c.docket): the witness ruled out for lack of an interpreter is still in the case")
        }
    }
    if let pending = s.incidentContinuance {
        let to = CourtCalendar.calendar.date(byAdding: .day, value: pending.option.days ?? 28, to: game.currentDate) ?? game.currentDate
        log("  Continued for the incident to about \(short(to))")
        continuedIDs[c.docket] = to
        game.continueMatter(c.id, to: to, reason: "\(pending.incident.title): \(pending.option.label.lowercased()).",
                            snapshot: pending.option.effect == .mistrial ? nil : s.snapshot)
        return true
    }
    return false
}

@MainActor func playTrial(_ c: CourtCase, resume: CaseSnapshot?) {
    guard let county = game.county else { return }
    let s = CaseSession(courtCase: c, judgeName: game.judgeName ?? "", county: county, resume: resume)
    let d = c.defendant
    heardKeys.insert(c.templateKey)
    if let facts = c.investigation?.facts {
        for (place, closedOn) in Gazetteer.living.closed where closedOn != .distantPast && closedOn < facts.incident && facts.place.contains(place)
            && !Gazetteer.places.contains(where: { $0.name != place && $0.name.contains(place) && facts.place.contains($0.name) && Gazetteer.living.closed[$0.name] == nil }) {
            flag("\(c.docket): the crime happened at \(place), which closed on \(short(closedOn)), before the incident on \(short(facts.incident))")
        }
        let held = c.background?.custodyDays ?? 0
        if held > days(facts.incident, c.sessionDate) + 2 {
            flag("\(c.docket): \(held) days of jail credit, but the incident was only \(days(facts.incident, c.sessionDate)) days ago")
        }
    }
    for w in c.witnesses where game.residents.contains(where: { $0.name == w.name && $0.deceased }) {
        flag("\(c.docket): \(w.name) testifies, but the county remembers that person as deceased")
    }
    if let person = game.person(c.defendant.personID), abs(person.age(on: c.sessionDate) - c.defendant.age) > 1 {
        flag("\(c.docket): \(c.defendant.name) is \(c.defendant.age) in the case but \(person.age(on: c.sessionDate)) by the record")
    }
    if resume != nil { log("  (resumed after a continuance)") }
    continuedIDs[c.docket] = nil
    for e in c.evidence where e.supplemental != nil { log("  NEW EVIDENCE: \(e.exhibit) \(e.title) (weight \(e.weight)): \(e.detail)") }
    log("TRIAL \(c.docket) · \(c.caption)")
    if game.holdsProbation(c.defendant.personID), game.probationHoldDockets.contains(c.docket), let bg = c.background, !bg.isJailed || bg.bondStatus.hasPrefix("Released") {
        flag("\(c.docket): \(c.defendant.name) is on a probation hold but the trial shows \(bg.isJailed ? "a release" : "no custody"): \(bg.bondStatus.prefix(80))")
    }
    log("  Charges: " + c.charges.map { $0.law.title }.joined(separator: "; "))
    log("  Defendant: \(d.name), \(d.age), \(d.occupation); priors: \(d.priors.count); \(c.background?.bondStatus ?? "")")
    log("  Record: " + (d.priors.isEmpty ? "none" : d.priors.map { "\($0.offense) (\($0.year), \($0.sentence))" }.joined(separator: "; ")))
    if let p = d.profile {
        log("  Profile: work: " + p.jobs.map { "\($0.title)\($0.employer.hasPrefix("since ") || $0.employer.hasPrefix("Held by") || $0.employer.hasPrefix("Self-employed") ? ", " : " at ")\($0.employer) \($0.years)" }.joined(separator: "; ") + " | education: \(p.education) | family: \(p.family) | home: \(p.residence) | income: \(p.income)")
    }
    let dossierEvents = game.log(docket: c.docket)
    if !dossierEvents.isEmpty { log("  Timeline: " + dossierEvents.map { "\(short($0.date)) \($0.text)" }.joined(separator: " | ")) }
    log("  TEMPLATE \(c.templateKey)")
    log("  Summary: \(c.summary)")
    checkText(c.summary + " " + c.charges.map { $0.law.title + ": " + $0.specification }.joined(separator: " "), where: "trial \(c.docket)")
    if s.continuanceMotionPending, let motion = s.continuanceMotion {
        // Half the time the motion is granted: the case goes over with the evidence the motion asked for.
        if rng.chance(0.5) && style != "reckless" {
            let to = CourtCalendar.calendar.date(byAdding: .day, value: motion.suggestedDays, to: game.currentDate) ?? game.currentDate
            log("  Continuance motion granted (\(motion.title)); evidence ordered: \(motion.request.label)")
            continuedIDs[c.docket] = to
            game.continueMatter(c.id, to: to, reason: motion.title, snapshot: nil, requests: [motion.request])
            return
        }
        s.denyContinuanceMotion(); log("  Continuance motion: denied")
    }
    if ruleOnIncidents(s, .beforeTrial, c) { return }
    if s.pleaPresented && rng.chance(0.6) {
        log("  Plea arrangement accepted: \(c.background?.arrangementTerms ?? "")")
        s.acceptPlea()
    } else {
        if s.pleaPresented { s.rejectPlea(); log("  Plea arrangement rejected") }
        s.advance() // briefing
        if s.stage == .motions {
            for m in c.motions { s.rulings.motions[m.id] = rng.chance(0.3) }
            s.advance()
        }
        if s.stage == .trial {
            for o in c.objections { s.rulings.objections[o.id] = rng.chance(0.5) }
            for ch in c.charges { s.rulings.halftime[ch.id] = rng.chance(0.1) ? .dismiss : .deny }
            s.adviseRightToTestify()
            for o in c.objections where s.rulings.objections[o.id] == nil { s.rulings.objections[o.id] = rng.chance(0.5) }
            if let ethics = c.ethics, let first = ethics.options.first { s.chooseEthics(first) }
            if ruleOnIncidents(s, .trial, c) { return }
            s.advance()
        }
        if s.stage == .verdict {
            for ch in s.courtCase.charges where s.rulings.verdicts[ch.id] == nil {
                let options = s.verdictOptions(ch)
                if options.contains(.insanity) && rng.chance(0.3) { s.rulings.verdicts[ch.id] = .insanity; log("  Verdict: not guilty by reason of insanity"); continue }
                let convict = rng.chance(convictRate)
                let pick: Verdict? = convict ? (options.contains(.lesser) && rng.chance(0.2) ? .lesser : options.first { $0.isConviction })
                                             : options.first { !$0.isConviction }
                // A lesser verdict goes through the same step the verdict screen takes: the court names the lesser offense.
                if pick == .lesser, let current = s.courtCase.charges.first(where: { $0.id == ch.id }),
                   current.lesserLawID == nil, let first = s.lesserOptions(current).first { s.chooseLesser(current, lawID: first.id) }
                s.rulings.verdicts[ch.id] = pick ?? options.first
            }
            log("  Verdicts: " + s.courtCase.charges.map { "\($0.law.title): \(s.rulings.verdicts[$0.id].map { "\($0)" } ?? "?")" }.joined(separator: "; "))
            s.advance()
        }
    }
    // Now and then the judge stops mid-trial and continues the case, the way a player might.
    if resume == nil && s.stage == .sentencing && rng.chance(0.06) {
        let to = CourtCalendar.calendar.date(byAdding: .day, value: 21, to: game.currentDate) ?? game.currentDate
        log("  Continued mid-trial to about \(short(to))")
        continuedIDs[c.docket] = to
        game.continueMatter(c.id, to: to, reason: "A witness is unavailable", snapshot: s.snapshot)
        return
    }
    if s.stage == .sentencing {
        _ = ruleOnIncidents(s, .sentencing, c)
        // The rarer forms of judgment, where the law allows them.
        if s.pjcAvailable && rng.chance(0.1) { s.rulings.special = .prayerForJudgment; log("  Form of judgment: PJC") }
        else if s.conditionalDischargeAvailable && rng.chance(0.15) { s.rulings.special = .conditionalDischarge; log("  Form of judgment: conditional discharge") }
        if s.needsHabitualDecision { s.setHabitual(rng.chance(0.6)) }
        // Protect the victim the way a judge often does: no contact as a condition, or a stand-alone stay-away order.
        if s.courtCase.victimName != nil && !Consequences.victimDied(s.courtCase) && !Consequences.victimIsChild(s.courtCase) {
            if rng.chance(0.5) { s.rulings.conditions.noContactVictim = true; log("  Condition: no contact with the victim") }
            if rng.chance(0.35) { s.rulings.stayAwayYears = rng.int(1...3); log("  Stay-away order: \(s.rulings.stayAwayYears) year\(s.rulings.stayAwayYears == 1 ? "" : "s")") }
        }
        for unit in s.units {
            var choice = Judgment.defaultChoice(for: unit)
            if unit.isDWI { choice.dwiLevel = rng.int(1...5); log("  DWI level \(choice.dwiLevel ?? 0)") }
            let allowed = unit.felonyCell?.dispositions ?? unit.misdemeanorCell?.dispositions ?? []
            let wantActive = style == "harsh" || (style == "mixed" && rng.chance(0.4))
            if !choice.lifeWithoutParole && !unit.isDWI {
                if wantActive, allowed.contains(.active) { choice.disposition = .active }
                else if allowed.contains(.community) { choice.disposition = .community }
                else if allowed.contains(.intermediate) { choice.disposition = .intermediate }
            }
            s.rulings.sentences[unit.id] = choice
        }
        // Treatment court for some of those who stay out.
        let bgText = s.courtCase.defendant.background.lowercased()
        let substanceLinked = s.courtCase.category == .drugs || ["addict", "substance", "drug", "alcohol", "sober", "relapse"].contains { bgText.contains($0) }
        if s.courtCase.defendant.background.isEmpty == false && (substanceLinked || TreatmentCourts.isVeteran(s.courtCase.defendant.background)) && rng.chance(0.3) {
            if TreatmentCourts.isVeteran(s.courtCase.defendant.background) { s.rulings.conditions.veteransTreatmentCourt = true; log("  Condition: Veterans Treatment Court") }
            else { s.rulings.conditions.drugTreatmentCourt = true; log("  Condition: Drug Treatment Court") }
        }
    }
    // Now and then the judge splits a suspended sentence with jail time up front (special probation).
    if s.stage == .sentencing, rng.chance(0.25), s.rulings.sentences.values.contains(where: { $0.disposition == .intermediate }) {
        s.rulings.conditions.specialProbationDays = 30
        log("  Condition: special probation, 30 days in jail")
    }
    for _ in 0..<8 where s.stage != .judgment {
        if s.pendingPleaDeparture != nil { s.informDefendantOfDeparture() }
        s.advance()
    }
    guard let outcome = s.outcome else {
        flag("\(c.docket): trial never reached a judgment (stuck at \(s.stage))")
        return
    }
    if s.rulings.conditions.specialProbationDays > 0 && outcome.convicted {
        let credit = s.courtCase.background?.custodyDays ?? 0
        let onProbation = outcome.judgments.contains { $0.lines.contains { $0.contains("Special probation") } }
        // The days only bind when a suspended sentence was actually imposed on a conviction; if the count they were set for
        // ended in an acquittal, nothing is suspended and no custody follows.
        let suspendedImposed = outcome.judgments.contains { $0.lines.contains { $0.lowercased().contains("suspended") } }
        if onProbation && suspendedImposed && credit < 30 && outcome.personStatus != .incarcerated {
            flag("\(c.docket): special probation of 30 days ordered (credit \(credit)), but the defendant is not in custody (status \(outcome.personStatus); judgments: " + outcome.judgments.flatMap { $0.lines }.joined(separator: " / ").prefix(700) + ")")
        }
    }
    for j in outcome.judgments { log("  [\(j.title)] " + j.lines.joined(separator: " | ")) }
    for r in outcome.reactions { log("  Reaction: \(r)") }
    log("  News: \(outcome.news.headline) — \(outcome.news.body)")
    for r in outcome.reactions { checkText(r, where: "reaction \(c.docket)") }
    // Time served must not read like a trip to prison.
    let released = outcome.judgments.contains { $0.lines.contains { $0.contains("credit satisfies") } }
    let newsText = (outcome.news.headline + " " + outcome.news.body + " " + outcome.reactions.joined(separator: " ")).lowercased()
    if released && outcome.custodyMonths == 0 && (newsText.contains("headed to prison") || newsText.contains("taken into custody") || newsText.contains("years? for this")) {
        flag("\(c.docket): jail credit satisfied the sentence, but the news or reactions describe going to prison")
    }
    if !outcome.convicted && (newsText.contains("sentenced") && !newsText.contains("not")) {
        flag("\(c.docket): acquittal/dismissal but news talks about a sentence")
    }
    game.complete(s.courtCase, outcome: outcome)
}

// MARK: - Violation hearings

@MainActor func playHearing(_ h: ViolationHearing) {
    guard let county = game.county else { return }
    log("HEARING \(h.probation.docket) · \(h.personName), \(h.personAge) · on probation for \(h.probation.offense)")
    for v in h.violations { log("  Violation: \(v)") }
    log("  Defense: \(h.defenseExplanation)")
    // A routine violation within 60 days of probation starting shouldn't happen.
    if let person = game.person(h.personID), let start = ViolationHearings.probationStart(person, h.probation),
       days(start, h.date) < 60, !h.newCriminalConduct {
        flag("\(h.personName) (\(h.probation.docket)): violation hearing \(days(start, h.date)) days after probation began")
    }
    if let person = game.person(h.personID), person.status != .probation, person.postRelease == nil, h.newCaseDocket == nil, !h.newCriminalConduct, h.probation.tolledSince == nil, !h.violations.contains(where: { $0.contains("in this court (") }) {
        flag("\(h.personName): violation hearing, but the person's status is \(person.status)")
    }
    if h.violations.contains(where: { $0.contains("arrears on court-ordered payments") }) && (h.probation.monthlyObligation ?? 0) == 0 {
        flag("\(h.personName): violation for unpaid payments, but the judgment ordered no monthly payments")
    }
    let s = HearingSession(hearing: h, judgeName: game.judgeName ?? "", county: county)
    s.rulings.finding = rng.chance(0.75) ? .established : (rng.chance(0.5) ? .excused : .notProven)
    var decisions: [HearingDecision] = [.continueAsIs, .modify, .quickDip, .crv]
    if s.canRevoke { decisions.append(.revoke) }
    if style == "harsh" { decisions = s.canRevoke ? [.revoke, .crv] : [.crv, .quickDip] }
    if style == "lenient" { decisions = [.continueAsIs, .modify] }
    if h.absconded || h.newCriminalConduct { decisions.removeAll { $0 == .crv || $0 == .quickDip }; if decisions.isEmpty { decisions = [.continueAsIs, .modify] } }
    // A violation based on a new case in this court also offers the hold until that case is decided.
    if let docket = h.newCaseDocket {
        log("  New case in this court: \(docket); tolled since \(h.probation.tolledSince.map { short($0) } ?? "NOT SET")")
        if h.probation.tolledSince == nil { flag("\(h.personName): violation on new case \(docket), but the probation clock was not stopped") }
        // The new case is undecided: no sentence is activated or served now, so revoking and confinement are not offered (HearingView).
        decisions.removeAll { $0 == .revoke || $0 == .crv || $0 == .quickDip }
        decisions += [.holdForNewCase, .holdForNewCase, .holdForNewCase]
        if style == "harsh" { decisions = [.holdForNewCase, .modify] }
        if style == "lenient" { decisions = [.continueAsIs, .holdForNewCase] }
        pvStats["new-case hearings", default: 0] += 1
    }
    s.rulings.decision = (s.rulings.finding == .established || s.rulings.decision == nil && h.newCaseDocket != nil) ? rng.pick(decisions) : .continueAsIs
    // The forced test: first hearings alternate between holding for the new case and revoking at once; the hearing held after the
    // new case is always a revocation, so both orders (revoke first, or sentence first then revoke) are exercised.
    if style == "revoke" || style == "revokehold" {
        s.rulings.finding = .established
        if h.newCaseDocket != nil { s.rulings.decision = .holdForNewCase }
        else if h.violations.contains(where: { $0.contains("in this court (") }) { s.rulings.decision = .revoke }
        else { s.rulings.decision = s.canRevoke ? .revoke : .crv }
        pvStats["forced \(s.rulings.decision.map { "\($0)" } ?? "?")", default: 0] += 1
    }
    if h.newCaseDocket != nil && s.rulings.decision == .continueAsIs && rng.chance(0.4) { s.rulings.decision = .holdForNewCase }
    s.finish()
    guard let outcome = s.outcome else { flag("\(h.personName): hearing produced no outcome"); return }
    log("  Ruling: \(s.rulings.finding.map { "\($0)" } ?? "?") / \(s.rulings.decision.map { "\($0)" } ?? "?")")
    for line in outcome.lines { log("  \(line)") }
    let wasServing = game.person(h.personID).flatMap { $0.status == .incarcerated ? $0.releaseDate : nil }
    game.completeHearing(h, outcome: outcome)
    if s.rulings.decision == .revoke, let earlier = wasServing, earlier > game.currentDate, earlier != .distantFuture, let after = game.person(h.personID)?.releaseDate {
        pvStats["revoked while already serving", default: 0] += 1
        if after <= earlier { flag("\(h.personName): probation revoked while serving a sentence, but the release date didn't move (\(short(earlier)) -> \(short(after)))") }
        else { pvStats["... consecutive release moved later", default: 0] += 1 }
    }
    if h.newCaseDocket != nil || h.probation.tolledSince != nil {
        let decision = s.rulings.decision
        pvStats["decision \(decision.map { "\($0)" } ?? "?")", default: 0] += 1
        if let p = game.person(h.personID) {
            let tolled = p.probation?.tolledSince != nil
            if decision == .holdForNewCase && !tolled { flag("\(h.personName): violation held for the new case, but the probation clock is running") }
            if decision != .holdForNewCase && tolled { flag("\(h.personName): ruled on the violation (\(decision.map { "\($0)" } ?? "?")), but the probation clock is still stopped") }
            if decision == .revoke && p.probation != nil { flag("\(h.personName): probation revoked but the term remains") }
        }
    }
}
nonisolated(unsafe) var pvStats: [String: Int] = [:]
nonisolated(unsafe) var revokeFlip = false

// MARK: - Calendar calls

@MainActor func playCalendar(_ call: CalendarCall) {
    let live = game.liveSurvey
    log("CALENDAR CALL · \(call.matters.count) matters · STANDING P\(live.prosecutors) D\(live.defenseBar) O\(live.overall) Pub\(live.publicApproval)")
    var choices: [UUID: Int] = [:]
    var dates: [UUID: Date] = [:]
    // A probation violation is always its own hearing, never a matter on a calendar call.
    for m in call.matters where m.kind == .treatmentReview && (m.review?.report ?? .clean) != .clean { flag("\(m.docket): a treatment court violation is on a calendar call, not its own hearing") }
    for m in call.matters where m.kind == .pvAdmission { flag("\(m.docket): a probation violation is on a calendar call, not its own hearing") }
    for m in call.matters {
        let allowed = m.options.indices.filter { !(m.unavailableOptions ?? []).contains($0) }
        let pick = allowed.isEmpty ? 0 : (style == "reckless" ? (m.kind == .failureToAppear ? 2 : allowed[0]) : rng.pick(allowed))
        // Capacity motions mostly get the hospital evaluation, so the hospital path is exercised.
        let capacityPick = m.kind == .capacity && allowed.contains(0) && rng.chance(0.7) ? 0 : pick
        choices[m.id] = m.kind == .capacity ? capacityPick : pick
        log("  \(m.kind.label) · \(m.docket) · \(m.personName): \(m.summary)")
        checkText(m.summary + " " + m.stateAsk + " " + m.defenseAsk, where: "calendar \(m.docket)")
        log("    State: \(m.stateAsk)")
        log("    Defense: \(m.defenseAsk)")
        log("    Ruling: \(m.options.indices.contains(pick) ? m.options[pick] : "-")")
        if m.kind == .counselWithdrawal && pick <= 1 {
            dates[m.id] = game.nextSittingDay(onOrAfter: CourtCalendar.calendar.date(byAdding: .day, value: rng.int(14...49), to: game.currentDate) ?? game.currentDate)
        }
        if m.kind == .continuance && pick == 0 {
            dates[m.id] = game.nextSittingDay(onOrAfter: CourtCalendar.calendar.date(byAdding: .day, value: 28, to: game.currentDate) ?? game.currentDate)
        }
        if m.kind == .arraignment && pick == 0 {
            dates[m.id] = game.nextSittingDay(onOrAfter: CourtCalendar.calendar.date(byAdding: .day, value: 35, to: game.currentDate) ?? game.currentDate)
        }
        if m.kind == .failureToAppear, let c = m.pendingCase, c.background?.bondStatus.hasPrefix("Held on a probation hold") == true {
            flag("\(m.docket): \(m.personName) failed to appear while held on a probation hold")
        }
        // A missed court date should be about a case that was due in court.
        if m.kind == .failureToAppear, let c = m.pendingCase,
           let set = game.scheduled.first(where: { if case .trial(let t) = $0.entry.matter { return t.id == c.id } else { return false } }),
           days(game.currentDate, set.date) > 14 {
            flag("\(m.docket): failure to appear on a case whose trial is \(days(game.currentDate, set.date)) days away")
        }
    }
    game.completeCalendar(call, choices: choices, dates: dates)
    for line in game.lastCalendarResults { log("  → \(line)") }
    // A petition's ruling shows up on the person's record, and a granted expunction clears the conviction.
    for m in call.matters where [.expunction, .bondForfeiture, .drivingPrivilege].contains(m.kind) {
        petitionsHeard[m.kind.label, default: 0] += 1
        guard let person = game.person(m.personID) else { flag("\(m.docket): petition for someone the court never recorded"); continue }
        if !person.appearances.contains(where: { $0.docket == m.docket }) { flag("\(m.docket): petition ruling missing from \(person.name)'s record") }
        if m.kind == .expunction, choices[m.id] == 0, let id = m.petition?.priorID, person.priors.contains(where: { $0.id == id }) {
            flag("\(m.docket): expunction granted but the conviction is still on \(person.name)'s record")
        }
    }
    for m in call.matters where m.kind == .counselWithdrawal { petitionsHeard[m.kind.label, default: 0] += 1 }
    for m in call.matters where m.kind == .treatmentReview || m.kind == .treatmentGraduation {
        petitionsHeard[m.kind.label, default: 0] += 1
        guard let person = game.person(m.personID) else { flag("\(m.docket): treatment review for someone with no record"); continue }
        if m.kind == .treatmentGraduation && choices[m.id] == 0 && person.probation != nil { flag("\(m.docket): graduated with probation ended, but \(person.name) is still on probation") }
        if m.kind == .treatmentReview && m.options.count == 4 && choices[m.id] == 3 {
            petitionsHeard["Treatment court terminations", default: 0] += 1
            if person.probation?.treatmentCourt != nil { flag("\(m.docket): terminated from treatment court but still in it") }
        }
    }
    // A contempt ruling has to take effect on the person: jail is jail, a finding of not willful leaves them free.
    for m in call.matters where m.kind == .contempt {
        contemptHeard += 1
        guard let person = game.person(m.personID) else { flag("\(m.docket): contempt hearing for someone with no record"); continue }
        let pick = choices[m.id] ?? 0
        if pick <= 1 && person.status != .incarcerated { flag("\(m.docket): contempt jail ordered, but \(person.name) is \(person.status)") }
        if pick >= 2 && person.status == .incarcerated && person.custodyDocket == m.docket { flag("\(m.docket): no jail ordered for contempt, but \(person.name) is held on it") }
    }
}

// MARK: - Text checks

/// Words repeated back to back ("Serious Injury with Intent to Kill Inflicting Serious Injury with Intent to Kill"),
/// unfilled tokens, and empty sentences.
func checkText(_ text: String, where place: String) {
    if text.contains("{") && text.contains("}") { flag("\(place): unfilled token \(text.components(separatedBy: "{").dropFirst().map { "{" + ($0.components(separatedBy: "}").first ?? "") + "}" }) in \"\(text.prefix(120))\"") }
    let words = text.split(separator: " ").map(String.init)
    if words.count >= 10 {
        // Three capitalized words in a row repeated ("Inflicting Serious Injury Inflicting Serious Injury") is a doubled title.
        for i in 0..<max(0, words.count - 5) where words[i].first?.isUppercase == true && words[i..<(i + 3)] == words[(i + 3)..<(i + 6)] {
            flag("\(place): repeated phrase \"\(words[i..<(i + 3)].joined(separator: " "))\""); return
        }
        for n in [6, 5, 4] {
            var i = 0
            while i + 2 * n <= words.count {
                if words[i..<(i + n)] == words[(i + n)..<(i + 2 * n)] || (i + 2 * n + 1 <= words.count && words[i..<(i + n)] == words[(i + n + 1)..<(i + 2 * n + 1)] && n >= 5) {
                    flag("\(place): repeated phrase \"\(words[i..<(i + n)].joined(separator: " "))\""); return
                }
                i += 1
            }
        }
    }
}

// MARK: - World checks after each day

@MainActor func checkWorld() {
    let now = game.currentDate
    // The game keeps only the latest stories, so track each one rather than counting.
    for item in game.news.filter({ !seenNewsKeys.contains($0.headline + "|" + short($0.date)) }).reversed() {
        seenNewsKeys.insert(item.headline + "|" + short(item.date))
        log("NEWS \(short(item.date)) · \(item.headline) — \(item.body)")
        if item.headline.contains("with no trial date"), let docket = item.docket {
            if let wait = game.awaiting.first(where: { $0.courtCase?.docket == docket }) {
                if days(max(wait.since, wait.earliest ?? wait.since), now) < 30 {
                    flag("\(docket): 'no trial date' story after only \(days(wait.since, now)) days on the list")
                }
            } else {
                flag("\(docket): 'no trial date' story, but the case isn't on the awaiting list")
            }
        }
        // A trial date announced in the past.
        if item.headline.hasPrefix("Trial date set"), let range = item.body.range(of: #"trial for \d{1,2} \w{3} \d{4}"#, options: .regularExpression) {
            let text = String(item.body[range]).replacingOccurrences(of: "trial for ", with: "")
            let f = DateFormatter(); f.dateFormat = "d MMM yyyy"; f.locale = Locale(identifier: "en_US")
            if let set = f.date(from: text), days(set, item.date) > 0 { flag("News on \(short(item.date)) announces a trial date already past: \(item.headline) (\(text))") }
        }
        checkText(item.headline + " — " + item.body, where: "news \(short(item.date))")
        let full = item.headline + " " + item.body
        // City police only work inside the city.
        if let r = full.range(of: #"Port Hollis Police Department (investigating|is asking)[^.]* in (Wexley|Cane Creek|Dunmore Mills|Bayard)"#, options: .regularExpression) {
            flag("City police outside the city: \(full[r].prefix(120))")
        }
        if full.lowercased().contains("murder") && full.contains("was released on bond") { flag("Murder arrest released on bond: \(item.headline)") }
        if item.headline.lowercased().contains("stretched thin") {
            let onProbation = game.people.filter { $0.status == .probation }.count
            if onProbation < 25 { flag("'Probation officers stretched thin' with only \(onProbation) on probation") }
        }
    }
    for order in game.arrestOrders where !order.served && order.servedOn > now {
        let entries = game.awaiting.map(\.entry) + game.scheduled.map(\.entry)
        for e in entries {
            if case .trial(let c) = e.matter, c.docket == order.docket, c.background?.bondStatus.hasPrefix("Arrested on the order") == true {
                flag("\(order.docket): order for arrest not yet served, but the case file says the defendant was arrested")
            }
        }
    }
    let cal = CourtCalendar.calendar
    for set in game.scheduled {
        let weekday = cal.component(.weekday, from: set.date)
        if !game.schedule.courtDays.contains(weekday) || CourtCalendar.holiday(on: set.date) != nil
            || game.schedule.timeOff.contains(CourtSchedule.key(set.date)) || game.schedule.closure(on: set.date) != nil {
            flag("\(set.entry.title) set on \(short(set.date)), a day court doesn't sit (\(CourtCalendar.holiday(on: set.date) ?? "weekday off or time off"))")
        }
    }
    // Two different people never share a full name.
    var ids: [String: Set<UUID>] = [:]
    func note(_ name: String, _ id: UUID) { ids[name, default: []].insert(id) }
    game.people.forEach { note($0.name, $0.id) }
    var cases: [CourtCase] = game.investigations.map(\.courtCase) + game.bondQueue.map(\.courtCase)
    for entry in (game.today?.entries ?? []) + game.scheduled.map(\.entry) + game.awaiting.map(\.entry) {
        if case .trial(let c) = entry.matter { cases.append(c) }
        if case .calendar(let call) = entry.matter { cases += call.matters.compactMap(\.pendingCase) }
    }
    cases.forEach { note($0.defendant.name, $0.defendant.personID) }
    for f in careerProfileAudit(game: game, now: now) where profileFlagsSeen.insert(f).inserted { flag(f) }
    for f in rosterAudit(game: game) where profileFlagsSeen.insert(f).inserted { flag(f) }
    for c in cases { if Consequences.victimDied(c), let v = c.victimName { deadVictimNames.insert(v) } }
    for c in cases { for f in profileAudit(c, county: game.county, now: now) where profileFlagsSeen.insert(c.docket + f).inserted { flag("\(c.docket) [\(c.templateKey)\(c.defendant.isReturning ? ", returning" : "")]: \(f)") } }
    for c in cases { for f in futureYearFindings(c, now: now) { flag("\(c.docket): \(f) | session \(short(c.sessionDate)), now \(short(now)), \(game.investigations.contains { $0.courtCase.docket == c.docket } ? "open investigation" : game.bondQueue.contains { $0.courtCase.docket == c.docket } ? "bond queue" : "docketed")") } }
    for c in cases {
        if let t = CaseTemplates.byKey[c.templateKey], t.story != nil, !CaseGenerator.recordNeedsMet(t, priors: c.defendant.priors) {
            flag("\(c.docket): the story says the defendant has a record but \(c.defendant.name) has \(c.defendant.priors.count) priors (\(c.templateKey))")
        }
    }
    for (name, set) in ids where set.count > 1 && !sameNameFlagged.contains(name) {
        sameNameFlagged.insert(name)
        flag("two different defendants are both named \(name)")
    }
    for appeal in game.appeals {
        // The verdict the appeal was taken from: the last trial on or before the day it was filed (a retrial after a
        // new trial is ordered is a different judgment).
        if let record = game.history.filter({ $0.docket == appeal.docket && $0.resolvedKind == "trial" && $0.date <= appeal.filed.addingTimeInterval(86_400) })
            .max(by: { $0.date < $1.date }),
           record.outcome.lowercased().contains("not guilty") || record.outcome.lowercased().contains("acquit"),
           !record.outcome.lowercased().replacingOccurrences(of: "not guilty", with: "").contains("guilty") {
            if !appeal.appellant.lowercased().contains("state") || !appeal.issue.lowercased().contains("suppress") {
                flag("\(appeal.docket): appeal by \(appeal.appellant) after an acquittal (\(record.outcome))")
            }
        }
    }
    // Nobody is arrested for a new crime while still serving a sentence.
    for item in game.bondQueue {
        if let p = game.person(item.courtCase.defendant.personID), p.status == .incarcerated, p.custodyDocket != nil,
           p.custodyDocket != item.courtCase.docket, let release = p.releaseDate, release > item.arrest.addingTimeInterval(86_400 * 3) {
            flag("\(item.courtCase.docket): \(p.name) is arrested on \(short(item.arrest)) while serving a sentence until \(short(release))")
        }
    }
    for item in game.bondQueue where days(item.arrest, now) > 10 {
        flag("\(item.courtCase.defendant.name): arrested \(days(item.arrest, now)) days ago and still waiting for a bond hearing")
    }
    for p in game.people where p.status == .probation {
        // A term stopped by a new arrest isn't running out; it is extended by the days lost when the violation is decided.
        if let term = p.probation, term.tolledSince == nil, days(term.ends, now) > 7, !game.probationHeldOpenForHearing(p.id) {
            flag("\(p.name): still on probation \(days(term.ends, now)) days after it was due to end (\(term.docket))")
        }
        if p.probation == nil { flag("\(p.name): status is probation but no probation term on file") }
    }
    for p in game.people where p.status == .incarcerated {
        if let release = p.releaseDate, days(release, now) > 3 {
            flag("\(p.name): still shown incarcerated \(days(release, now)) days after the release date")
        }
    }
}

if args.count > 1 && args[1] == "scan" {
    MainActor.assumeIsolated { scanAll() }
    exit(0)
}

// MARK: - Every written case, tried once

/// Years later than the career's date in a defendant's profile or record: nobody has been in custody, in school or at a job
/// "until 2027" when it is still 2026, and a person arrested today is not still serving an older sentence.
@MainActor func futureYearFindings(_ c: CourtCase, now: Date) -> [String] {
    let year = Calendar.current.component(.year, from: now)
    var out: [String] = []
    func years(in text: String) -> [Int] {
        text.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }.filter { (1900...2100).contains($0) }
    }
    if let profile = c.defendant.profile {
        let text = String(describing: profile).replacingOccurrences(of: "expected to graduate in [0-9]{4}", with: "", options: .regularExpression)
        for y in years(in: text) where y > year {
            let ns = text as NSString
            let r = ns.range(of: String(y))
            let from = max(0, r.location - 70), to = min(ns.length, r.location + 20)
            out.append("profile mentions \(y): " + ns.substring(with: NSRange(location: from, length: to - from)).replacingOccurrences(of: "\n", with: " "))
            break
        }
    }
    for p in c.defendant.priors where p.year > year { out.append("prior \(p.offense) dated \(p.year)") }
    // The age and job the story gives its defendant are the ones on the file.
    if let t = CaseTemplates.byKey[c.templateKey], t.story != nil {
        let facts = CaseGenerator.storyDefendantFacts(t)
        if let age = facts.age, c.defendant.age != age { out.append("the story says the defendant is \(age) but the file says \(c.defendant.age)") }
        if let job = facts.occupation, !c.defendant.occupation.lowercased().contains(job.lowercased()), t.occupations.isEmpty {
            out.append("the story says the defendant is \(job) but the file says \(c.defendant.occupation)")
        }
    }
    // Nobody works while in custody.
    if let profile = c.defendant.profile {
        func span(_ job: Job) -> (Int, Int)? {
            let parts = job.years.components(separatedBy: "–")
            guard parts.count >= 2, let a = Int(parts[0].prefix(4)) else { return nil }
            if parts[1].hasPrefix("present") { return (a, 9999) }
            guard let b = Int(parts[1].prefix(4)) else { return nil }
            return (a, b)
        }
        let terms = profile.jobs.filter { $0.title == "In custody" }.compactMap(span)
        for job in profile.jobs where job.title != "In custody" {
            if let (a, b) = span(job), terms.contains(where: { a < $0.1 && b > $0.0 }) { out.append("\(job.title) \(job.years) overlaps a term in custody [" + profile.jobs.map { "\($0.title) \($0.years)" }.joined(separator: "; ") + "]"); break }
        }
    }
    // Nobody is still serving an old sentence on the day of a new arrest.
    if let incident = c.investigation?.facts?.incident {
        let crimeYear = Calendar.current.component(.year, from: incident)
        for p in c.defendant.priors where !p.fromThisCourt {
            if let months = CaseGenerator.activeMonths(p.sentence), p.year + max(1, Int((Double(months) / 12).rounded(.up))) >= crimeYear {
                out.append("prior \(p.offense) (\(p.year), \(p.sentence)) would still be running at the crime in \(crimeYear)")
            }
        }
    }
    return out
}

/// Tries every written case in a fresh career, the ones a normal career rarely reaches included, with the same
/// checks as a career.
@MainActor func tryEveryStory() {
    game = GameState()
    game.resetCareer()
    game.startCareer(name: "Morgan Hale", start: Date())
    guard let county = game.county else { return }
    var tried = 0
    var roadside = 0
    // Every alternate telling is the same case as its story, and plays through the same checks.
    for v in StoryVariants.all { for p in StoryVariants.problems(v, base: CaseTemplates.byKey[v.key]) { flag(p) } }
    for (i, t) in (StoryCases.all + StoryVariants.all).enumerated() {
        var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 5000 + i * 10,
                                        recentTemplateKeys: [])
        // The same filter the game uses: a name the county remembers, the dead included, is never given to someone new.
        ctx.reservedNames = game.namesInPlay().union(game.residents.map(\.name))
        var trng = SeededRNG(seed: UInt64(i) &* 7919 &+ 17)
        let c = CaseGenerator.build(t, seed: UInt64(i) &+ 1, band: rng.chance(0.5) ? .strong : .close, context: ctx, rng: &trng)
        if (c.charges.first.map({ CaseOrigin.roadsideLaws.contains($0.law.id) }) ?? false), let f = c.investigation?.facts {
            roadside += 1
            let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: f.incident), to: Calendar.current.startOfDay(for: f.arrest)).day ?? 0
            if days != 0 && (c.charges.first.map({ CaseOrigin.impairedLaws.contains($0.law.id) }) ?? false) { flag("\(t.key): a drunk-driving case arrests \(days) days after the incident") }
            if CaseFacts(c).origin != .stop { flag("\(t.key): a roadside case is not treated as a traffic stop") }
        }
        for f in futureYearFindings(c, now: game.currentDate) { flag("\(t.key): \(f) (the career date is \(short(game.currentDate)))") }
        // The record the story gives itself must be the record the defendant has: "six prior DWI convictions" is six on file.
        for rep in 0..<8 {
            var rrng = SeededRNG(seed: UInt64(i) &* 104_729 &+ UInt64(rep) &* 7_919 &+ 3)
            let rctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 5000 + i * 10 + rep + 1,
                                             recentTemplateKeys: [])
            let rc = CaseGenerator.build(t, seed: UInt64(i + rep * 1_000) &+ 5, band: .close, context: rctx, rng: &rrng)
            if !CaseGenerator.recordNeedsMet(t, priors: rc.defendant.priors) {
                let n = CaseGenerator.recordNeeds(t)
                flag("\(t.key): the story says the defendant has a record (DWIs \(n.dwi), felony \(n.felony), any \(n.anyPrior)) but the defendant has \(rc.defendant.priors.count) priors")
                break
            }
        }
        log("")
        log("=== \(t.key) ===")
        FileHandle.standardError.write(Data("\(i) \(t.key)\n".utf8))
        playTrial(c, resume: nil)
        tried += 1
    }
    log("FINDINGS (\(findings.count))")
    for f in findings { log("- \(f)") }
    try? transcript.joined(separator: "\n").write(toFile: outPath, atomically: true, encoding: .utf8)
    print("Roadside cases checked: \(roadside)")
    for s in StoryCases.all.prefix(900) { let p = MainActor.assumeIsolated { StoryAuditor.problems(s) }; if !p.isEmpty && ProcessInfo.processInfo.environment["AUDIT_LIST"] != nil { print("AUDIT \(s.key): \(p.joined(separator: "; "))") } }
    print("STORY AUDITOR holds back \(MainActor.assumeIsolated { StoryAuditor.held(StoryCases.all) }) of \(StoryCases.all.count) written stories and \(MainActor.assumeIsolated { StoryAuditor.held(FollowUpCases.all) }) of \(FollowUpCases.all.count) follow-ups")
    print("Tried \(tried) written cases. \(findings.count) flags. Transcript: \(outPath)")
}

// MARK: - The career

@MainActor func runCareer() {
    RegexCache.tally = [:]
    game = GameState()
    if let savePath = loadSavePath {
        // An older version's saved career: it must load whole and keep playing.
        guard game.county != nil, game.judgeName != nil else { flag("the saved career at \(savePath) did not load"); finish(); return }
        log("LOADED older save: date \(short(game.currentDate)), people \(game.people.count), history \(game.history.count), scheduled \(game.scheduled.count), awaiting \(game.awaiting.count), news \(game.news.count)")
        if game.people.isEmpty || game.history.isEmpty { flag("the saved career loaded empty") }
    } else {
        game.resetCareer()
        game.startCareer(name: "Morgan Hale", start: Date())
    }
    log("CAREER START \(short(game.currentDate)) · style \(style) · \(weeks) weeks")

    let endDate = CourtCalendar.calendar.date(byAdding: .day, value: 7 * weeks, to: game.currentDate) ?? game.currentDate
    var guardDays = 0
    var previousHeld: [String: HeldCase] = [:]
    while game.currentDate < endDate && guardDays < weeks * 7 + 20 {
        guardDays += 1
        log("")
        log("=== \(short(game.currentDate)) ===")
        // A case held at the hospital or for a screening comes back to the list: it never just disappears.
        let nowHeld = Dictionary(uniqueKeysWithValues: game.heldCases.map { ($0.courtCase.docket, $0) })
        for (docket, item) in previousHeld where nowHeld[docket] == nil {
            let alive = (game.today?.entries ?? []).contains { if case .trial(let c) = $0.matter { return c.docket == docket }; return false }
                || game.scheduled.contains { if case .trial(let c) = $0.entry.matter { return c.docket == docket }; return false }
                || game.awaiting.contains { $0.courtCase?.docket == docket }
                || game.history.contains { $0.docket == docket }
            log("HELD CASE BACK: \(docket) \(item.courtCase.defendant.name) (\(item.atHospital ? "hospital" : "screening"), held since \(short(item.since)) until \(short(item.until))): \(alive ? "back on the list" : "MISSING")")
            if !alive { flag("\(docket): held case \(item.courtCase.defendant.name) came back from \(item.atHospital ? "the hospital" : "screening") and is on no list") }
        }
        for (docket, item) in nowHeld where previousHeld[docket] == nil { log("HELD CASE: \(docket) \(item.courtCase.defendant.name), \(item.atHospital ? "at the hospital" : "screening") until \(short(item.until))") }
        previousHeld = nowHeld
        if let today = game.today {
            for entry in today.entries where entry.isOpen {
                switch game.open(entry.id) {
                case .trial(let c, let resume)?: playTrial(c, resume: resume)
                case .hearing(let h)?: playHearing(h)
                case .calendar(let call)?: playCalendar(call)
                case nil: break
                }
            }
        }
        if CourtCalendar.calendar.component(.day, from: game.currentDate) <= 7 && CourtCalendar.calendar.component(.weekday, from: game.currentDate) == 2 {
            let furthest = game.scheduled.map(\.date).max().map { days(game.currentDate, $0) } ?? 0
            backlog.append("\(short(game.currentDate)): waiting \(game.awaiting.count), on calendars \(game.scheduled.count), furthest setting \(furthest) days out")
        }
        // Every quarter the judge books a week off; now and then a case is reassigned to clear the list.
        if guardDays % 90 == 45 {
            let start = CourtCalendar.calendar.date(byAdding: .day, value: 14, to: game.currentDate) ?? game.currentDate
            let end = CourtCalendar.calendar.date(byAdding: .day, value: 4, to: start) ?? start
            game.bookTimeOff(from: start, to: end)
            log("TIME OFF booked \(short(start))–\(short(end))")
        }
        if guardDays % 28 == 14 {
            let pending = game.trialsInPipeline
            if pending > 80 && (game.schedule.intake ?? .full) == .full { game.setIntake(.light); log("INTAKE set to light at \(pending) pending") }
            else if pending < 40 && (game.schedule.intake ?? .full) != .full { game.setIntake(.full); log("INTAKE back to full at \(pending) pending") }
        }
        if guardDays % 7 == 3, rng.chance(0.3), let first = game.awaiting.first {
            log("REASSIGNED \(first.courtCase?.docket ?? "?") to another judge")
            game.reassign(awaitingID: first.id)
        }
        game.acceptSuggestions(game.suggestedDates())
        // Close and reopen the app every four weeks: the saved game must come back exactly as it was.
        if guardDays % 28 == 0 {
            func print(_ g: GameState) -> String {
                "date \(short(g.currentDate)), people \(g.people.count), awaiting \(g.awaiting.count), scheduled \(g.scheduled.count), bond \(g.bondQueue.count), investigations \(g.investigations.count), history \(g.history.count), news \(g.news.count), orders \(g.arrestOrders.count), today \(g.today?.entries.count ?? -1)"
            }
            let before = print(game)
            // Closing the app moves it to the background, which finishes any save in progress.
            SaveStore.flush()
            game = GameState()
            let after = print(game)
            if before != after { flag("Reload changed the game: before [\(before)] after [\(after)]") }
        }
        Profile.measure("ADJOURN (whole)") { game.adjourn() }
        // Now and then the judge sets a bond review for someone held on a bond they can't post.
        if let held = game.jailRoster().first(where: { $0.kind == .pretrial && $0.caseID != nil }), let id = held.caseID,
           Int(game.currentDate.timeIntervalSince1970 / 86_400) % 9 == 0 {
            game.requestBondReview(caseID: id)
            log("BOND REVIEW SET for \(held.name) (\(held.status.detail))")
        }
        // Every other notice, the judge picks the lowest-risk people before the sheriff does.
        if let notice = game.corrections?.openNotice, notice.kind == .releases, notice.issued.timeIntervalSince1970.truncatingRemainder(dividingBy: 2 * 86_400) < 86_400 {
            let over = game.jailRoster().count - (game.corrections?.beds ?? 0)
            let picks = game.jailRoster().filter(\.canRelease).sorted { $0.risk < $1.risk }.prefix(max(1, over))
            game.orderEarlyRelease(Set(picks.map(\.personID)))
            log("JUDGE RELEASES \(picks.count) from jail (\(over) over)")
        }
        checkWorld()
    }

    let onProbation = game.people.filter { $0.status == .probation }.count
    log("")
    log("END \(short(game.currentDate)) · cases heard \(game.casesHeard) · on probation \(onProbation) · awaiting \(game.awaiting.count) · scheduled \(game.scheduled.count)")
    log("")
    let stories = Set(StoryCases.all.map(\.key))
    log("WRITTEN CASES HEARD: \(heardKeys.intersection(stories).count) of \(stories.count)")
    log("  never came up: " + stories.subtracting(heardKeys).sorted().joined(separator: ", "))
    // A trial continued to a date the run never reached hasn't failed to come back, and one reassigned to another
    // judge since the continuance is being tried elsewhere.
    let lost = continuedIDs.filter { $0.value.addingTimeInterval(21 * 86_400) < game.currentDate }
        .filter { item in !game.history.contains { $0.docket == item.key && $0.kind == "reassigned" } }
        // A charge the judge dismissed at a later hearing (no probable cause at a bond hearing, say) was resolved, not lost.
        .filter { item in !game.history.contains { $0.docket == item.key && $0.outcome.hasPrefix("Dismissed") } }
        // A case reset for a date after the run ended (after a missed court date and a new bond, say) is scheduled, not lost.
        .filter { item in
            !game.scheduled.contains { if case .trial(let c) = $0.entry.matter { return c.docket == item.key } else { return false } }
                && !game.awaiting.contains { $0.courtCase?.docket == item.key }
                // A defendant who is never found (an order for arrest that is never served) is not a lost trial.
                && !game.arrestOrders.contains { $0.docket == item.key && ($0.servedOn == .distantFuture || $0.servedOn > game.currentDate) }
        }
    if !lost.isEmpty {
        let where_ = lost.keys.sorted().map { docket -> String in
            let sched = game.scheduled.first { if case .trial(let c) = $0.entry.matter { return c.docket == docket } else { return false } }
            let wait = game.awaiting.first { $0.courtCase?.docket == docket }
            let hist = game.history.filter { $0.docket == docket }.map { "\($0.kind ?? "trial"):\($0.outcome)" }.joined(separator: " | ")
            return "\(docket) due \(short(lost[docket]!)); scheduled: \(sched.map { short($0.date) } ?? "no"); waiting: \(wait != nil); history: \(hist)"
        }
        flag("\(lost.count) trial(s) continued mid-trial never came back: " + where_.joined(separator: "; "))
    }
    let orders = game.people.flatMap { $0.stayAwayOrders ?? [] }
    log("COMMUNITY: standing \(game.stats.communityStanding ?? 0) | " + Community.townTalk(standing: game.stats.communityStanding ?? 0))
    let ao = game.arrestOrders
    let byHow = Dictionary(grouping: ao.filter { $0.served }, by: { $0.how ?? "served (old save)" }).map { "\($0.key) \($0.value.count)" }.sorted()
    log("ORDERS FOR ARREST: \(ao.count) issued, \(ao.filter(\.served).count) served, \(ao.filter { !$0.served && !$0.neverFound }.count) at large (to be caught), \(ao.filter(\.neverFound).count) never found, \(ao.filter(\.resolved).count) resolved | " + byHow.joined(separator: "; "))
    let stuck = ao.filter { $0.served && !$0.resolved && $0.heldCase != nil }
    if !stuck.isEmpty { flag("\(stuck.count) served order(s) whose case never reached the docket") }
    log("STAY-AWAY ORDERS: \(orders.count) issued, \(game.stats.orderViolations ?? 0) violations, \(contemptHeard) contempt hearings heard, \(game.showCauseQueue.count) waiting")
    log("PETITIONS: " + petitionsHeard.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
    log("INCIDENTS: " + incidentsSeen.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
    log("CLOSURES: " + Dictionary(grouping: (game.schedule.closures ?? [:]).values, by: { $0 }).map { "\($0.key) (\($0.value.count) days)" }.sorted().joined(separator: "; "))
    if let c = game.corrections {
        log("CORRECTIONS: beds \(c.beds), officers \(c.officers), peak \(c.peak), days over \(c.daysOver), notices \(c.notices.count) (\(c.notices.filter { $0.kind == .releases }.count) release), early releases \(c.releases.count) (rearrested \(c.releases.filter { $0.rearrested != nil }.count))")
        let monthly = Dictionary(grouping: c.log, by: { short($0.date).components(separatedBy: " ").first ?? "" })
        for day in c.log where CourtCalendar.calendar.component(.day, from: day.date) == 1 {
            log("  \(short(day.date)): jail \(day.jail)/\(day.beds) (pretrial \(day.pretrial), sentenced \(day.sentenced), awaiting bed \(day.awaitingBed)) prison \(day.prison) probation \(day.probation) PRS \(day.postRelease)")
        }
        _ = monthly
        let groups = Dictionary(grouping: game.dispositions, by: \.group)
        log("DISPOSITIONS: " + DispositionRecord.Group.allCases.map { g in
            let list = groups[g] ?? []
            return "\(g.rawValue) \(list.count) (rearrested \(list.filter { $0.rearrested != nil }.count))"
        }.joined(separator: ", "))
        let s = game.stats
        log("BONDS: \((s.bondKinds ?? [:]).sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")); not posted \(s.bondsNotPosted ?? 0)")
        let roster = game.jailRoster()
        for r in roster.prefix(8) { log("  ROSTER \(r.name) \(r.kindLabel) \(r.charge) risk \(String(format: "%.2f", r.risk)) bed \(r.bedDate.map(short) ?? "-")") }
    }
    let dockets = Array(Set(game.caseLog.map(\.docket))).sorted().prefix(4)
    for d in dockets {
        log("CASE LOG \(d)")
        for e in game.log(docket: d) { log("  \(short(e.date)) [\(e.kind.rawValue)] \(e.text)") }
    }
    log("BACKLOG BY MONTH")
    for b in backlog { log("  \(b)") }
    finish()
}

@MainActor func finish() {
    directorStats()
    // What the story director drew and why, newest last, with the genre mix.
    let drawn = game.journalEntries.filter { $0.kind == .caseDrawn }
    var mix: [String: Int] = [:]
    for e in drawn { mix[e.category ?? "?", default: 0] += 1 }
    log("DIRECTOR drew \(drawn.count) cases · genre mix: " + mix.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
    var weights: [String: Int] = [:]
    for e in drawn { weights[e.flags.first { $0.hasPrefix("weight:") } ?? "weight:?", default: 0] += 1 }
    log("DIRECTOR weight mix: " + weights.sorted { $0.value > $1.value }.map { "\($0.key.dropFirst(7)) \($0.value)" }.joined(separator: ", "))
    var run = 1, maxRun = 1
    for (previous, e) in zip(drawn, drawn.dropFirst()) {
        run = previous.category == e.category ? run + 1 : 1
        maxRun = max(maxRun, run)
    }
    let keys = drawn.compactMap { $0.detail.components(separatedBy: "[").last }
    log("DIRECTOR longest run of one genre: \(maxRun) · repeated stories: \(keys.count - Set(keys).count)")
    for e in drawn.suffix(12) { log("  DIRECTOR \(e.category ?? "?") · \(e.detail)") }

    // A few case timelines as the Records screen shows them (newest first), with clock times; flag any out of order.
    let dockets = Array(Set(game.caseLog.map(\.docket)).filter { !$0.isEmpty }).sorted().prefix(6)
    for docket in dockets {
        let events = game.log(docket: docket)
        log("TIMELINE \(docket)")
        for e in events.reversed() { log("  \(e.date.formatted(date: .abbreviated, time: .shortened)) · \(e.kind.rawValue) · \(e.text)") }
    }
    for docket in Set(game.caseLog.map(\.docket)) where !docket.isEmpty {
        let events = game.log(docket: docket)
        if let arrest = events.first(where: { $0.kind == .arrest }), let booked = events.first(where: { $0.kind == .jailIn }), booked.date < arrest.date {
            flag("\(docket): booked before the arrest")
        }
        if let crime = events.first(where: { $0.kind == .crime }), let arrest = events.first(where: { $0.kind == .arrest }), arrest.date < crime.date {
            flag("\(docket): arrested before the report")
        }
        // The timeline starts at the arrest and says what for; nothing about what was reported.
        if events.contains(where: { $0.text.hasPrefix("Reported to") || $0.text.contains("opens an investigation") }) {
            flag("\(docket): the timeline still shows a report or an investigation line")
        }
        if let a = events.first(where: { $0.kind == .arrest && $0.text.hasPrefix("Arrested by") }), !a.text.contains(" for ") {
            flag("\(docket): the arrest line doesn't say what for (\(a.text))")
        }
        if let bond = events.first(where: { $0.kind == .bond }), let booked = events.first(where: { $0.kind == .jailIn }), bond.date < booked.date {
            flag("\(docket): bond hearing before booking")
            for e in events.reversed() { log("    [debug] \(e.date.formatted(date: .abbreviated, time: .shortened)) · \(e.kind.rawValue) · \(e.text)") }
        }
    }
    var gaps: [Int] = []
    for docket in Set(game.caseLog.map(\.docket)) where !docket.isEmpty {
        let events = game.log(docket: docket)
        if let crime = events.first(where: { $0.kind == .crime }), let arrest = events.first(where: { $0.kind == .arrest }) {
            gaps.append(CourtCalendar.calendar.dateComponents([.day], from: CourtCalendar.calendar.startOfDay(for: crime.date), to: CourtCalendar.calendar.startOfDay(for: arrest.date)).day ?? 0)
        }
    }
    let buckets = [("same day", gaps.filter { $0 == 0 }.count), ("1-7 days", gaps.filter { (1...7).contains($0) }.count),
                   ("8-30 days", gaps.filter { (8...30).contains($0) }.count), ("31+ days", gaps.filter { $0 > 30 }.count)]
    log("REPORT-TO-ARREST " + buckets.map { "\($0.0): \($0.1)" }.joined(separator: " · "))
    // Who keeps coming back: how often chronic people return, how long between appearances, and whether each person's
    // history lines up (dates in order, none in the future, no two appearances on one day, none while in custody).
    do {
        let cal = CourtCalendar.calendar
        let people = game.people
        let chronic = people.filter(\.isChronic)
        func mean(_ xs: [Int]) -> String { xs.isEmpty ? "n/a" : String(format: "%.1f", Double(xs.reduce(0, +)) / Double(xs.count)) }
        let totalAppearances = people.reduce(0) { $0 + $1.appearances.count }
        let repeatAppearances = people.filter { $0.appearances.count >= 2 }.reduce(0) { $0 + $1.appearances.count }
        log("RECURRENCE people \(people.count) · chronic \(chronic.count) · appearances \(totalAppearances) · by people seen twice or more \(repeatAppearances) (\(totalAppearances > 0 ? repeatAppearances * 100 / totalAppearances : 0)%)")
        let trials = game.history.filter { $0.resolvedKind == "trial" }
        log("  trials with a defendant who had been before this court: \(trials.filter { $0.returningDefendant }.count) of \(trials.count)")
        log("  appearances per person: chronic \(mean(chronic.map { $0.appearances.count })) · others \(mean(people.filter { !$0.isChronic }.map { $0.appearances.count }))")
        log("  seen 3+ times: \(people.filter { $0.appearances.count >= 3 }.count) · 5+ times: \(people.filter { $0.appearances.count >= 5 }.count) · chronic never back: \(chronic.filter { $0.appearances.count <= 1 }.count)")
        var gapsDays: [Int] = []
        for person in people {
            let dates = person.appearances.map(\.date)
            if dates != dates.sorted() { findings.append("[recurrence] \(person.name): appearances are out of date order") }
            if let last = dates.max(), last > game.currentDate.addingTimeInterval(86_400) { findings.append("[recurrence] \(person.name): an appearance dated after today (\(short(last)))") }
            let days = Set(dates.map { cal.startOfDay(for: $0) })
            if days.count != dates.count, person.appearances.count > 1 {
                let docketsByDay = Dictionary(grouping: person.appearances, by: { cal.startOfDay(for: $0.date) }).filter { $0.value.count > 1 && Set($0.value.map { $0.docket.components(separatedBy: " (").first ?? $0.docket }).count > 1 }
                if !docketsByDay.isEmpty && !person.appearances.contains(where: { $0.charges.lowercased().contains("violation") }) {
                    findings.append("[recurrence] \(person.name): two different cases on one day")
                }
            }
            for (x, y) in zip(dates, dates.dropFirst()) { if let d = cal.dateComponents([.day], from: x, to: y).day { gapsDays.append(d) } }
        }
        let chronicGaps = chronic.flatMap { person -> [Int] in
            let dates = person.appearances.map(\.date).sorted()
            return zip(dates, dates.dropFirst()).compactMap { cal.dateComponents([.day], from: $0.0, to: $0.1).day }
        }.sorted()
        if !chronicGaps.isEmpty {
            log("  days between a chronic person's appearances: shortest \(chronicGaps.first!) · median \(chronicGaps[chronicGaps.count / 2]) · longest \(chronicGaps.last!)")
        }
        let jumps = people.filter { $0.priors.count >= 2 }.filter { p in
            guard let first = p.priors.map({ $0.ncClass.severity }).max(), let last = p.priors.last?.ncClass.severity else { return false }
            return last < first - 6
        }.count
        log("  people whose latest conviction is far more serious than their worst earlier ones: \(jumps)")
    }
    log("FINDINGS (\(findings.count))")
    for f in findings { log("- \(f)") }
    for v in deadVictimNames.sorted() { transcript.append("DEADVICTIM \(v)") }
    try? transcript.joined(separator: "\n").write(toFile: outPath, atomically: true, encoding: .utf8)
    // A stop ends in an arrest within the hour; a drunk-driving case never reads as a report and an investigation.
    var stopTimelines = 0
    for docket in Set(game.caseLog.map(\.docket)).filter({ !$0.isEmpty }).sorted() {
        let events = game.log(docket: docket)
        let drunk = events.contains { $0.text.contains("a drunk-driving incident") }
        if drunk && events.contains(where: { $0.text.hasPrefix("Reported to the") }) {
            flag("\(docket): a drunk-driving case logged as a report instead of a traffic stop"); print("TIMELINE FLAG \(docket): drunk-driving logged as a report: " + events.prefix(5).map { $0.text }.joined(separator: " | "))
        }
        if let stop = events.first(where: { $0.text.hasPrefix("Traffic stop by") }), let arrest = events.first(where: { $0.kind == .arrest }) {
            stopTimelines += 1
            let minutes = Int(arrest.date.timeIntervalSince(stop.date) / 60)
            if minutes < 5 || minutes > 90 { flag("\(docket): arrest \(minutes) minutes after the stop: " + events.prefix(6).map { "\($0.kind.rawValue) \($0.date) \($0.text.prefix(70))" }.joined(separator: " | ")); print("TIMELINE FLAG \(docket): \(minutes) min; " + events.prefix(5).map { "\($0.date) [\($0.kind.rawValue)] \($0.text)" }.joined(separator: " | ")) }
            if stopTimelines <= 3 { for e in events.prefix(4) { print("  STOP TIMELINE \(docket) \(e.date) [\(e.kind.rawValue)] \(e.text)") } }
        }
    }
    print("STOP TIMELINES: \(stopTimelines)")
    for f in findings { print("FINDING: \(f.prefix(300))") }
    let oldWording = game.caseLog.filter { $0.kind == .crime && $0.text.hasPrefix("Reported to the") && ["a police chase", "a traffic stop", "a drunk-driving incident", "a fatal crash", "a crash"].contains(where: { $0.hasSuffix(": " + $0 + ".") ? true : false } ) }
    _ = oldWording
    var leftover = 0, chases = 0, getsAway = 0
    for e in game.caseLog {
        if e.kind == .crime, e.text.hasPrefix("Reported to the"), ["a police chase.", "a traffic stop.", "a drunk-driving incident.", "a fatal crash.", "a crash."].contains(where: { e.text.hasSuffix(": " + $0) }) { leftover += 1 }
        if e.text.contains("pursues a driver") { chases += 1 }
        if e.text.hasPrefix("The driver gets away") { getsAway += 1 }
    }
    print("WORDING: \(leftover) lines still say a police-witnessed event was reported; \(chases) chase lines; \(getsAway) escaped-driver lines")
    if leftover > 0 { flag("\(leftover) timeline lines report something the police witnessed themselves") }
    SaveStore.flush()
    print("SAVE BYTES: \(SaveStore.currentBytes)")
    for (p, n) in (RegexCache.tally ?? [:]).sorted(by: { $0.value > $1.value }).prefix(8) { print("  REGEX \(n) x \(p.prefix(110))") }
    print("PROFILE  (regex searches: \(RegexCache.calls))"); for line in Profile.report().prefix(14) { print("  " + line) }
    if let first = game.calendarLog.filter({ $0.kind == .firstAppearance }).map(\.date).min() {
        let days = Calendar.current.dateComponents([.day], from: game.careerStart, to: first).day ?? -1
        let week1 = game.calendarLog.filter { $0.kind == .firstAppearance && $0.date < Calendar.current.date(byAdding: .day, value: 7, to: game.careerStart)! }.count
        print("FIRST BOND HEARING: day \(days) of the career; \(week1) heard in the first week")
    } else { print("FIRST BOND HEARING: none") }
    let bondRulings = game.memory.rulings.filter { $0.kind == .bond }
    print("MEMORY rulings=\(game.memory.rulings.count) bond=\(bondRulings.count) withWho=\(bondRulings.filter { $0.who != nil }.count) securedAsk=\(bondRulings.filter { $0.stateWantedSecured }.count) lenient=\(bondRulings.filter { $0.form <= 2 }.count) strict=\(bondRulings.filter { $0.form >= 4 }.count) fallouts=\(game.memory.fallouts?.count ?? 0) jailLoad=\(CalendarCalls.jailLoad) proceedings=\(game.calendarLog.filter { $0.kind == .pleaColloquy || $0.kind == .jurySelection }.count)")
    // Probation stopped by a new arrest must be waiting on a hearing, or on the new case (a hold), not forgotten.
    let waitingPersons = Set(game.scheduled.compactMap { entry -> UUID? in if case .hearing(let h) = entry.entry.matter { return h.personID } else { return nil } })
    for p in game.people where p.probation?.tolledSince != nil {
        let waiting = waitingPersons.contains(p.id) || (game.probationHoldDockets.contains { _ in true } && game.holdsProbation(p.id))
        let days = p.probation?.tolledSince.map { Calendar.current.dateComponents([.day], from: $0, to: game.currentDate).day ?? 0 } ?? 0
        if !waiting && days > 45 { flag("\(p.name): probation has been stopped for \(days) days with no hearing or hold waiting") }
    }
    pvStats["people now serving consecutive sentences"] = game.people.filter { ($0.releaseNote ?? "").hasPrefix("Consecutive to") }.count
    for (k, v) in pvStats.sorted(by: { $0.key < $1.key }) { print("PV \(k): \(v)") }
    for f in findings where f.contains("probation has been stopped") { print("LATE FLAG: \(f)") }
    print("Played \(weeks) weeks (\(style)). \(game.casesHeard) cases heard. \(findings.count) flags. Transcript: \(outPath)")
}

/// `Playtest dossier <start> <count>`: each written case as the game fills it in, for reading.
if args.count > 3 && args[1] == "dossier" {
    MainActor.assumeIsolated {
        let county = County.generate(seed: 42)
        let start = Int(args[2]) ?? 0, count = Int(args[3]) ?? 20
        for (i, t) in StoryCases.all.enumerated() where i >= start && i < start + count {
            var trng = SeededRNG(seed: UInt64(i) &+ 77)
            let ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: Date(), docketSequence: 4000 + i, recentTemplateKeys: [])
            let c = CaseGenerator.build(t, seed: UInt64(i) &+ 77, band: .close, context: ctx, rng: &trng)
            var out = ["##### \(i) \(t.key) | \(c.caption) | \(c.charges.map(\.law.title).joined(separator: "; "))"]
            out.append("D: \(c.defendant.name), \(c.defendant.age), \(c.defendant.occupation). V: \(c.victimName ?? "none")")
            if let f = c.investigation?.facts { out.append("Incident \(SentenceFormat.shortDate(f.incident)), arrest \(SentenceFormat.shortDate(f.arrest)), \(f.place)") }
            out.append("SUMMARY: " + c.summary)
            if let p = c.defendant.profile { out.append("DPROFILE: \(p.family) | \(p.residence) | \(p.education) | " + p.jobs.map { "\($0.title)\($0.employer.hasPrefix("since ") || $0.employer.hasPrefix("Held by") || $0.employer.hasPrefix("Self-employed") ? ", " : " at ")\($0.employer), \($0.years)\($0.current ? " (now)" : "")" }.joined(separator: "; ")) }
            if let v = VictimProfiles.make(c, county: county) { out.append("VICTIM: age \(v.age.map(String.init) ?? "?"), \(v.gender), \(v.deceased ? "deceased" : "living"); \(v.occupation); \(v.relationship); harm: \(v.harm.joined(separator: " | ")); impact: \(v.impactStatement ?? "-")") }
            for e in c.evidence { out.append("EV \(e.side == .prosecution ? "S" : "D") \(e.title): \(e.detail)") }
            for w in c.witnesses {
                out.append("W \(w.name) (\(w.role)):")
                for x in w.exchanges ?? [] { out.append("  Q \(x.question) A \(x.answer)") }
            }
            if let tl = c.investigation?.timeline { out.append("TIMELINE: " + tl.map { "\($0.when): \($0.what)" }.joined(separator: " / ")) }
            out.append("IMPACT: \(c.victimImpact ?? "-")")
            print(out.joined(separator: "\n"))
        }
    }
    exit(0)
}
/// `Playtest testimony <count> <path>`: generated (non-written) cases' witness examinations, one witness per block, for the repeat audit.
if args.count > 3 && args[1] == "testimony" {
    MainActor.assumeIsolated {
        let county = County.generate(seed: 42)
        let count = Int(args[2]) ?? 200
        var lines: [String] = []
        for i in 0..<count {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: Date(), docketSequence: 9000 + i, recentTemplateKeys: [])
            ctx.generic = true
            ctx.storySlot = false
            let c = CaseGenerator.generate(seed: UInt64(i) &* 7919 &+ 13, context: ctx)
            for w in c.witnesses {
                lines.append("### \(c.templateKey) | \(w.name) | \(w.role)")
                for x in w.exchanges ?? [] { lines.append("\(x.phase)\t\(x.question.replacingOccurrences(of: "\n", with: " "))\t\(x.answer.replacingOccurrences(of: "\n", with: " "))") }
            }
        }
        try? lines.joined(separator: "\n").write(toFile: args[3], atomically: true, encoding: .utf8)
        print("Wrote \(count) cases to \(args[3])")
    }
    exit(0)
}
/// `Playtest bank <path>`: one line per written case (story or follow-up) for the duplicate scanner.
if args.count > 2 && args[1] == "bank" {
    var lines: [String] = []
    func clean(_ s: String) -> String { s.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: " ") }
    for t in StoryCases.all + FollowUpCases.all {
        lines.append([t.key, t.primaryLaw, "\(t.category)", t.headlines.first ?? "", t.specification, t.summaries.first ?? "",
                      t.prosecutionWitnesses.first?.role ?? "", t.story?.howIdentified ?? ""].map(clean).joined(separator: "\t"))
    }
    try? lines.joined(separator: "\n").write(toFile: args[2], atomically: true, encoding: .utf8)
    print("Wrote \(lines.count) cases to \(args[2])")
    exit(0)
}
/// `Playtest tellings`: draws a story that has variants as if it had been heard 0, 1, 2 times, and prints which telling each draw gets.
if args.count > 1 && args[1] == "tellings" {
    MainActor.assumeIsolated {
        game = GameState()
        game.resetCareer()
        game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        var ok = true
        for (key, variants) in StoryVariants.byKey.sorted(by: { $0.key < $1.key }).prefix(3) {
            for heard in 0...(variants.count + 1) {
                var used = Set<String>()
                for t in StoryCases.all + FollowUpCases.all where t.key != key { used.insert("\(t.key)|x"); used.insert("\(t.key)|y"); used.insert("\(t.key)|z") }
                for n in 0..<heard { used.insert("\(key)|\(n)") }
                var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000,
                                                recentTemplateKeys: [], usedSignatures: used)
                ctx.allowMurder = true
                ctx.reservedNames = game.namesInPlay()
                let c = CaseGenerator.generate(seed: UInt64(heard) &+ 99, context: ctx)
                print("\(key) heard \(heard): drew \(c.templateKey) · \(c.headline)")
                if c.templateKey != key { ok = false }
            }
        }
        // Late in a career: every story heard once, so only stories with an unseen telling come up, each told a new way.
        var allUsed = Set<String>()
        for t in StoryCases.all + FollowUpCases.all { allUsed.insert("\(t.key)|x") }
        var late = 0, withVariant = 0, newTelling = 0
        for n in 0..<30 {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9100,
                                            recentTemplateKeys: [], usedSignatures: allUsed)
            ctx.allowMurder = true
            ctx.reservedNames = game.namesInPlay()
            let c = CaseGenerator.generate(seed: UInt64(n) &+ 500, context: ctx)
            late += 1
            if let base = StoryCases.byKey[c.templateKey], let v = StoryVariants.byKey[c.templateKey], !v.isEmpty {
                withVariant += 1
                if !base.headlines.contains(c.headline) { newTelling += 1 }
            }
        }
        print("late game: \(withVariant) of \(late) draws had a variant; \(newTelling) were told a new way")
        if withVariant != late || newTelling != late { ok = false }
        print(ok ? "tellings ok" : "tellings: the wrong story was drawn")
    }
    exit(0)
}
if args.count > 1 && args[1] == "stories" {
    MainActor.assumeIsolated { tryEveryStory() }
    exit(0)
}
if args.count > 1 && args[1] == "texts" {
    // Builds many cases (written stories and generated ones) and measures how names and pronouns read in everything a player sees.
    MainActor.assumeIsolated {
        let game = GameState()
        game.resetCareer()
        game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        var byLabel: [String: (passages: Int, repeats: Int, sentenceRepeats: Int)] = [:]
        var samples: [String: [String]] = [:]
        var pronounChecks = 0, pronounWrong = 0
        var wrongSamples: [String] = []
        func fullNames(_ text: String, _ name: String) -> Int { text.components(separatedBy: name).count - 1 }
        let maleWords: Set<String> = ["he", "him", "his", "himself"], femaleWords: Set<String> = ["she", "her", "hers", "herself"]
        for i in 0..<500 {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 10, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            let story = i % 2 == 0
            ctx.generic = !story
            ctx.storySlot = story
            let c = CaseGenerator.generate(seed: UInt64(i) &* 7919 &+ 13, context: ctx)
            let name = c.defendant.name
            let last = c.defendant.lastName
            let gender = NameBank.gender(of: name)
            let kind = story ? "story" : "generated"
            var parts: [(String, String)] = []
            parts.append(("summary", c.summary))
            parts.append(("opening", c.prosecutionOpening)); parts.append(("opening", c.defenseOpening))
            parts.append(("closing", c.prosecutionClosing)); parts.append(("closing", c.defenseClosing))
            if let v = c.victimImpact { parts.append(("victim impact", v)) }
            parts.append(("allocution", c.allocution))
            for w in c.witnesses { for t in w.direct + w.cross { parts.append(("testimony answer", t)) } }
            for e in c.evidence { parts.append(("evidence", e.detail)) }
            for (label, text) in parts {
                let key = kind + " " + label
                var entry = byLabel[key] ?? (0, 0, 0)
                entry.passages += 1
                let n = fullNames(text, name)
                if n >= 2 { entry.repeats += 1; var l = samples[key] ?? []; if l.count < 3 { l.append(String(text.prefix(240))); samples[key] = l } }
                for sentence in text.components(separatedBy: ". ") where fullNames(sentence, name) >= 2 { entry.sentenceRepeats += 1 }
                byLabel[key] = entry
                // pronouns in a sentence that names only the defendant should match the defendant's gender
                for sentence in text.components(separatedBy: ". ") where sentence.contains(last) && !sentence.contains(c.victimName ?? "\u{0}") {
                    let words = Set(sentence.lowercased().components(separatedBy: CharacterSet.letters.inverted))
                    let hasM = !words.isDisjoint(with: maleWords), hasF = !words.isDisjoint(with: femaleWords)
                    if hasM != hasF {
                        pronounChecks += 1
                        let wrong = (hasM && gender == .female) || (hasF && gender == .male)
                        if wrong { pronounWrong += 1; if wrongSamples.count < 8 { wrongSamples.append("\(kind) \(label) [\(name) is \(gender)] \(sentence.prefix(200))") } }
                    }
                }
            }
        }
        print("TEXTS by kind and passage (passages, with a full name twice, same full name twice in one sentence):")
        for (k, v) in byLabel.sorted(by: { $0.key < $1.key }) { print("  \(k): \(v.passages), \(v.repeats), \(v.sentenceRepeats)") }
        print("PRONOUNS: \(pronounWrong) of \(pronounChecks) sentences naming only the defendant use a pronoun that does not match the name's gender")
        for w in wrongSamples { print("WRONG " + w) }
        for (k, l) in samples.sorted(by: { $0.key < $1.key }).prefix(8) { for t in l.prefix(1) { print("SAMPLE [\(k)] " + t) } }
    }
    exit(0)
}
if args.count > 1 && args[1] == "variety" {
    MainActor.assumeIsolated {
        // 1. How evenly the picker spreads a pool, and that repeats stay possible.
        for (name, pool) in [("missed-court defense", Excuses.missedCourtDefense), ("missed-court State", Excuses.missedCourtState), ("continuance defense", Excuses.continuanceDefense)] {
            Variety.counts = [:]
            var rng = SeededRNG(seed: 99)
            let n = pool.count * 4
            for _ in 0..<n { _ = Variety.pick(pool, rng: &rng) }
            let used = pool.map { Variety.uses($0) }
            print("VARIETY \(name): \(pool.count) options, \(n) picks: unused \(used.filter { $0 == 0 }.count), most used \(used.max() ?? 0), repeats happened: \((used.max() ?? 0) > 1)")
            Variety.counts = [:]
            for _ in 0..<(pool.count) { _ = Variety.pick(pool, rng: &rng) }
            print("  after one pass of \(pool.count) picks: unused \(pool.map { Variety.uses($0) }.filter { $0 == 0 }.count) (a plain random pick leaves about \(Int(Double(pool.count) / 2.718)))")
        }
        // 2. Warrant applications across many cases: kinds, defects, and the text itself.
        Variety.counts = [:]
        let game = GameState()
        game.resetCareer()
        game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        var kinds: [String: Int] = [:], flaws: [String: Int] = [:], openers = Set<String>()
        var empty = 0, leaked = 0
        for i in 0..<600 {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 10, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            ctx.generic = true
            ctx.storySlot = false
            let c = CaseGenerator.generate(seed: UInt64(i) &* 104729 &+ 7, context: ctx)
            var rng = SeededRNG(seed: UInt64(i) &+ 5)
            for kind in SearchWarrants.fittingKinds(for: c) {
                let w = SearchWarrants.application(for: c, date: game.currentDate, kind: kind, rng: &rng)
                kinds[w.kind.rawValue, default: 0] += 1
                flaws[w.flaw.rawValue, default: 0] += 1
                openers.insert(String(w.affidavit.first?.prefix(40) ?? ""))
                if w.affidavit.count < 3 || w.place.isEmpty || w.items.isEmpty { empty += 1 }
                if (w.affidavit + [w.place]).contains(where: { $0.contains("\\(") || $0.contains("{") }) { leaked += 1 }
            }
        }
        print("WARRANTS kinds: \(kinds.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
        print("WARRANTS defects: \(flaws.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
        print("WARRANTS: \(openers.count) different opening forms in the applications; incomplete \(empty); text with a stray marker \(leaked)")
        print("VARIETY memory: \(Variety.summary)")
    }
    exit(0)
}
if args.count > 1 && args[1] == "roadside" {
    MainActor.assumeIsolated {
        let game = GameState()
        game.resetCareer()
        game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let cal = Calendar.current
        var bad = 0, total = 0
        for (i, t) in (StoryCases.all + StoryVariants.all).enumerated() {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 5000 + i * 10, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            var trng = SeededRNG(seed: UInt64(i) &* 7919 &+ 17)
            var brng = SeededRNG(seed: UInt64(i) &+ 99)
            let c = CaseGenerator.build(t, seed: UInt64(i) &+ 1, band: brng.chance(0.5) ? .strong : .close, context: ctx, rng: &trng)
            guard (c.charges.first.map({ CaseOrigin.roadsideLaws.contains($0.law.id) }) ?? false), let f = c.investigation?.facts else { continue }
            let impaired = (c.charges.first.map({ CaseOrigin.impairedLaws.contains($0.law.id) }) ?? false)
            total += 1
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: f.incident), to: cal.startOfDay(for: f.arrest)).day ?? 0
            let origin = CaseFacts(c).origin
            if (days != 0 && impaired) || origin != .stop {
                bad += 1
                print("\(t.key): incident \(f.incident) arrest \(f.arrest) (\(days) days) origin \(origin) laws \(c.charges.map { $0.law.id }) timeline \((c.investigation?.timeline ?? []).prefix(3).map { $0.when + " " + String($0.what.prefix(40)) })")
            }
        }
        print("roadside cases \(total), off \(bad)")
    }
    exit(0)
}
if args.count > 1 && args[1] == "records" {
    // Builds every written story many times and checks the defendant's record against what the story says about it.
    MainActor.assumeIsolated {
        let game = GameState()
        game.resetCareer()
        game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let reps = Int(args.count > 2 ? args[2] : "") ?? 40
        var builds = 0, withClaims = 0, bad = 0
        var habitual: [(String, Int, Int, Int)] = []
        for (i, t) in (StoryCases.all + StoryVariants.all).enumerated() {
            let needs = CaseGenerator.recordNeeds(t)
            if !needs.isNone { withClaims += 1 }
            var minDWI = 99, minAge = 99, minPriors = 99
            for rep in 0..<reps {
                var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 5000 + i * 10 + rep % 7,
                                                recentTemplateKeys: [])
                ctx.reservedNames = game.namesInPlay()
                var trng = SeededRNG(seed: UInt64(i) &* 7919 &+ UInt64(rep) &* 104729 &+ 99)
                let c = CaseGenerator.build(t, seed: UInt64(i + rep * 1000) &+ 7, band: .close, context: ctx, rng: &trng)
                builds += 1
                let dwis = c.defendant.priors.filter { $0.offense == "Driving While Impaired" }.count
                minDWI = min(minDWI, dwis); minAge = min(minAge, c.defendant.age); minPriors = min(minPriors, c.defendant.priors.count)
                if !CaseGenerator.recordNeedsMet(t, priors: c.defendant.priors) {
                    bad += 1
                    print("MISMATCH \(t.key) build \(rep): needs DWIs \(needs.dwi) felony \(needs.felony) any \(needs.anyPrior); defendant \(c.defendant.age) has \(c.defendant.priors.count) priors, \(dwis) DWIs")
                }
            }
            if needs.dwi > 0 { habitual.append((t.key, needs.dwi, minDWI, minAge)) }
        }
        for h in habitual { print("DWI story \(h.0): needs \(h.1), fewest DWIs in any build \(h.2), youngest defendant \(h.3)") }
        print("RECORDS: \(builds) builds of \(StoryCases.all.count + StoryVariants.all.count) written stories (\(withClaims) state a record); \(bad) contradict the story")
    }
    exit(0)
}

if args.count > 2 && args[1] == "profiles" {
    // Builds every written and generic case several times and audits the defendant's and victim's whole profile.
    MainActor.assumeIsolated { profileSweep(reps: Int(args.count > 3 ? args[3] : "") ?? 4, out: args[2]) }
    exit(0)
}
if args.count > 1 && args[1] == "priorsample" {
    MainActor.assumeIsolated {
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        var shown = 0
        for (i, t) in CaseTemplates.all.enumerated() where shown < 40 {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 7000 + i, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            var trng = SeededRNG(seed: UInt64(i) &* 31 &+ 11)
            let c = CaseGenerator.build(t, seed: UInt64(i) &+ 5, band: .close, context: ctx, rng: &trng)
            if c.defendant.priors.count >= 3 {
                print("\(c.defendant.name), \(c.defendant.age): " + c.defendant.priors.map { "\($0.offense) \($0.year)" }.joined(separator: "; "))
                shown += 1
            }
        }
    }
    exit(0)
}
if args.count > 1 && args[1] == "summarylen" {
    MainActor.assumeIsolated {
        var buckets: [String: Int] = [:]
        var short: [(Int, String, String)] = []
        for t in CaseTemplates.all + StoryCases.all + StoryVariants.all + FollowUpCases.all {
            for sm in t.summaries {
                let n = sm.split(separator: " ").count
                buckets[n < 30 ? "<30" : n < 45 ? "30-44" : n < 60 ? "45-59" : n < 80 ? "60-79" : "80+", default: 0] += 1
                if n < 45 { short.append((n, t.key, sm)) }
            }
        }
        print(buckets.sorted { $0.key < $1.key })
        for (n, k, sm) in short.sorted(by: { $0.0 < $1.0 }).prefix(12) { print(n, k, sm.prefix(160)) }
        print("templates with fewer than 45 words in any summary:", Set(short.map { $0.1 }).count)
    }
    exit(0)
}
if args.count > 1 && args[1] == "deadvoice" {
    // Every statement the court puts in a victim's mouth, for every case where the victim died: none may speak.
    MainActor.assumeIsolated {
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let speaks = try! NSRegularExpression(pattern: #"\b(says|asks|tells|wants|speaks|hopes|testif|is in the gallery|does not want|was told|was shown|took off work|drove|has been consulted|was consulted)\b"#)
        var hits = Set<String>(), n = 0, dead = 0
        for (i, t) in (CaseTemplates.all + StoryCases.all + StoryVariants.all + FollowUpCases.all).enumerated() {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            var trng = SeededRNG(seed: UInt64(i) &* 17 &+ 3)
            let c = CaseGenerator.build(t, seed: UInt64(i) &+ 9, band: .close, context: ctx, rng: &trng)
            n += 1
            guard Consequences.victimDied(c), let v = c.victimName else { continue }
            dead += 1
            for kind in [CalendarMatter.Kind.firstAppearance, .quickPlea, .continuance] {
                for seed in 0..<40 {
                    guard let st = VictimStatement.statement(for: c, kind: kind, seed: UInt64(seed)) else { continue }
                    let r = NSRange(st.text.startIndex..., in: st.text)
                    // The victim's own name as the subject of a speech verb.
                    if st.text.hasPrefix(v), speaks.firstMatch(in: st.text, range: r) != nil, !st.text.hasPrefix("\(v)'s family") { hits.insert(st.text) }
                }
            }
        }
        // The lines written after a ruling goes against the family, for a victim who died.
        for kind in [CalendarMatter.Kind.firstAppearance, .quickPlea, .continuance] {
            for seed in 0..<60 {
                var r = SeededRNG(seed: UInt64(seed))
                let line = VictimStatement.disappointment(victim: "Alan Royster", defendant: "Benavides", kind: kind, died: true, rng: &r)
                if line.hasPrefix("Alan Royster ") { hits.insert(line) }
            }
        }
        for h in hits.sorted() { print("DEAD SPEAKS: \(h)") }
        print("DEADVOICE: \(n) cases built, \(dead) with a dead victim, \(hits.count) statements where the victim speaks")
    }
    exit(0)
}
if args.count > 1 && args[1] == "strength" {
    MainActor.assumeIsolated {
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        var buckets: [String: [Int: Int]] = [:]
        for (i, t) in (CaseTemplates.all + StoryCases.all).enumerated() {
            for rep in 0..<3 {
                var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 5000 + i * 7 + rep, recentTemplateKeys: [])
                ctx.reservedNames = game.namesInPlay()
                var trng = SeededRNG(seed: UInt64(i) &* 7919 &+ UInt64(rep) &* 104729 &+ 5)
                let band: CaseGenerator.Band = [.strong, .close, .weak][rep % 3]
                let c = CaseGenerator.build(t, seed: UInt64(i + rep * 1000) &+ 3, band: band, context: ctx, rng: &trng)
                guard let worst = c.charges.max(by: { $0.threshold < $1.threshold }) else { continue }
                let gap = Judgment.stateStrength(c) - worst.threshold
                buckets["\(band)", default: [:]][max(-8, min(8, gap)), default: 0] += 1
            }
        }
        for (b, m) in buckets.sorted(by: { $0.key < $1.key }) { print(b, m.sorted(by: { $0.key < $1.key }).map { "\($0.key):\($0.value)" }.joined(separator: " ")) }
    }
    exit(0)
}
if args.count > 2 && args[1] == "audit" {
    MainActor.assumeIsolated { caseAudit(reps: Int(args.count > 3 ? args[3] : "") ?? 3, out: args[2]) }
    exit(0)
}
if args.count > 1 && args[1] == "bondguide" {
    MainActor.assumeIsolated {
        for r in BondGuide.rows { print("\(r.label): schedule \(BondGuide.money(r.schedule)); clean \(BondGuide.text(r.clean)); violent \(BondGuide.text(r.violent)); record \(BondGuide.text(r.withRecord)); unsecured \(r.unsecured.map(BondGuide.text) ?? "-"); e.g. \(r.examples.joined(separator: ", "))") }
    }
    exit(0)
}
if args.count > 1 && args[1] == "pronouns" {
    // Builds every written story and follow-up several times (names are random, so sexes vary) and prints each plain
    // he/she/him/his/her line whose sex does not match the defendant or victim this build drew.
    MainActor.assumeIsolated {
        let game = GameState()
        game.resetCareer()
        game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let male: Set<String> = ["he", "him", "his", "himself"], female: Set<String> = ["she", "her", "hers", "herself"]
        var seen = Set<String>()
        var nEx = 0, nBuilt = 0
        for (i, t) in (StoryCases.all + StoryVariants.all + FollowUpCases.all).enumerated() {
            for rep in 0..<6 {
                var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 5000 + i * 10 + rep, recentTemplateKeys: [])
                ctx.reservedNames = game.namesInPlay()
                var trng = SeededRNG(seed: UInt64(i) &* 7919 &+ UInt64(rep) &* 104729 &+ 17)
                let c = CaseGenerator.build(t, seed: UInt64(i + rep * 1000) &+ 1, band: .close, context: ctx, rng: &trng)
                nBuilt += 1
                let dg = NameBank.gender(of: c.defendant.name)
                let vg = c.victimName.map { NameBank.gender(of: $0) }
                for w in c.witnesses + [c.defendantTestimony].compactMap({ $0 }) {
                    for x in w.exchanges ?? [] {
                        nEx += 1
                        for (kind, text) in [("A", x.answer), ("Q", x.question)] {
                            let words = Set(text.lowercased().components(separatedBy: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz'").inverted))
                            let hasM = !words.isDisjoint(with: male), hasF = !words.isDisjoint(with: female)
                            guard hasM != hasF else { continue }
                            let pg = hasM ? "M" : "F"
                            print("PRON\t\(pg)\t\(t.key)\t\(w.role)\tD=\(dg)\tV=\(vg.map { "\($0)" } ?? "-")\t\(rep)\t\(kind == "Q" ? text : x.question)\t\(kind == "A" ? text : "")")
                        }
                    }
                }
            }
        }
        print("PRONOUN SCAN built \(nBuilt) exchanges \(nEx)")
    }
    exit(0)
}
if args.count > 3 && args[1] == "changed" {
    // Prints the full filled testimony of the listed stories (keys file), built twice each so the people's sexes vary.
    MainActor.assumeIsolated {
        let county = County.generate(seed: 42)
        let wanted = Set((try? String(contentsOfFile: args[2], encoding: .utf8))?.split(separator: "\n").map(String.init) ?? [])
        var out: [String] = []
        var seen = Set<String>()
        for (i, t) in (StoryCases.all + StoryVariants.all + FollowUpCases.all).enumerated() where wanted.contains(t.key) {
            for rep in 0..<2 {
                let id = t.key + "#" + String(rep) + "#" + String(i)
                if seen.contains(id) { continue }
                seen.insert(id)
                var trng = SeededRNG(seed: UInt64(i) &* 31 &+ UInt64(rep) &* 977 &+ 5)
                let ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: Date(), docketSequence: 7000 + i * 2 + rep, recentTemplateKeys: [])
                let c = CaseGenerator.build(t, seed: UInt64(i) &* 13 &+ UInt64(rep) &+ 3, band: .close, context: ctx, rng: &trng)
                let dg = NameBank.gender(of: c.defendant.name)
                let vname = c.victimName ?? "-"
                let vg = c.victimName.map { "\(NameBank.gender(of: $0))" } ?? "-"
                out.append("======== \(t.key) (build \(rep + 1))  DEFENDANT \(c.defendant.name) [\(dg)]  VICTIM \(vname) [\(vg)]")
                out.append("SUMMARY: \(c.summary)")
                out.append("DEFENDANT FILE: age \(c.defendant.age), \(c.defendant.occupation); record: " + (c.defendant.priors.isEmpty ? "none" : c.defendant.priors.map { "\($0.offense) (\($0.year), \($0.sentence))" }.joined(separator: "; ")))
                if let p = c.defendant.profile {
                    out.append("PROFILE: work: " + p.jobs.map { "\($0.title)\($0.employer.hasPrefix("since ") || $0.employer.hasPrefix("Held by") || $0.employer.hasPrefix("Self-employed") ? ", " : " at ")\($0.employer) \($0.years)" }.joined(separator: "; ") + " | education: \(p.education) | family: \(p.family) | home: \(p.residence) | income: \(p.income)")
                }
                for w in c.witnesses + [c.defendantTestimony].compactMap({ $0 }) {
                    out.append("--- \(w.role) (\(w.name))")
                    for x in w.exchanges ?? [] { out.append("Q: \(x.question.replacingOccurrences(of: "\n", with: " "))\nA: \(x.answer.replacingOccurrences(of: "\n", with: " "))") }
                }
            }
        }
        try? out.joined(separator: "\n").write(toFile: args[3], atomically: true, encoding: .utf8)
        print("Wrote \(seen.count) builds to \(args[3])")
    }
    exit(0)
}
@MainActor func profileSweep(reps: Int, out: String) {
    let game = GameState()
    game.resetCareer()
    game.startCareer(name: "Morgan Hale", start: Date())
    guard let county = game.county else { return }
    var lines: [String] = []
    var n = 0, flagged = 0
    var kinds: [String: Int] = [:]
    let step = Int(ProcessInfo.processInfo.environment["PROFILE_STEP"] ?? "") ?? 1
    for (i, t) in (StoryCases.all + StoryVariants.all + FollowUpCases.all + CaseTemplates.all).enumerated() {
        if i % step != 0 { continue }
        if let only = ProcessInfo.processInfo.environment["PROFILE_KEYS"], !only.split(separator: ",").contains(where: { $0 == t.key }) { continue }
        for rep in 0..<reps {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 5000 + i * 10 + rep, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            var trng = SeededRNG(seed: UInt64(i) &* 7919 &+ UInt64(rep) &* 104729 &+ 41)
            let c = CaseGenerator.build(t, seed: UInt64(i + rep * 1000) &+ 9, band: .close, context: ctx, rng: &trng)
            n += 1
            let found = profileAudit(c, county: county, now: game.currentDate)
            if !found.isEmpty, let p = c.defendant.profile {
                lines.append("   DBG occupations=\(t.occupations) facts=\(CaseGenerator.storyDefendantFacts(t)) employer=\(t.story?.employer ?? "-") ages=\(t.ageRange)")
                lines.append("   JOBS \(c.defendant.name) \(c.defendant.age): " + p.jobs.map { "\($0.title)@\($0.employer) \($0.years)" }.joined(separator: " | ") + " || priors: " + c.defendant.priors.map { "\($0.offense) \($0.year) \($0.sentence)" }.joined(separator: "; ") + " || edu: \(p.education)")
            }
            for f in found {
                flagged += 1
                let key = String(f.prefix(34))
                kinds[key, default: 0] += 1
                lines.append("\(t.key) | \(c.defendant.name) \(c.defendant.age) \(c.defendant.occupation) | \(f)")
            }
        }
    }
    lines.append("")
    for (k, v) in kinds.sorted(by: { $0.value > $1.value }) { lines.append("KIND \(v)\t\(k)") }
    try? lines.joined(separator: "\n").write(toFile: out, atomically: true, encoding: .utf8)
    print("PROFILE AUDIT: \(n) builds, \(flagged) contradictions. Transcript: \(out)")
}
MainActor.assumeIsolated { runCareer() }
if args.count > 1 && args[1] == "countaudit" {
    MainActor.assumeIsolated {
        let reps = args.count > 2 ? Int(args[2]) ?? 4 : 4
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let gunWords = ["gun", "pistol", "firearm", "handgun", "revolver", "rifle", "shotgun"]
        let rules: [(String, [String], [String])] = [
            // (words in the extra count/evidence, words the rest of the case must contain)
            ("handgun", gunWords, gunWords), ("pistol", gunWords, gunWords), ("firearm", gunWords, gunWords),
            ("marijuana", ["marijuana", "cannabis", "weed"], ["marijuana", "cannabis", "weed", "pot"]),
            ("pipe", ["pipe", "paraphernalia", "scale"], ["pipe", "paraphernalia", "scale", "drug"]),
            ("threatened to", ["threat", "kill", "warned", "shouted", "yelled", "swore"], ["threat", "kill", "warned", "shouted", "yelled", "swore", "vowed", "menac", "or else", "next time", "said he would", "said she would", "ransom", "unless"]),
            ("damaged", ["damag", "smash", "broke", "windshield", "window", "shatter", "slash", "vandal", "wreck", "dent"], ["damag", "smash", "broke", "windshield", "window", "shatter", "slash", "vandal", "wreck", "dent", "crash", "fire", "burn", "pried", "ripped", "torn", "keyed", "graffiti", "spray", "kicked in", "flat tire", "cut the", "smashed"]),
            ("dna", ["dna", "swab", "blood", "hair", "saliva", "sweat", "fingerprint", "forensic"], ["dna", "swab", "blood", "hair", "saliva", "sweat", "fingerprint", "forensic"]),
                        ("messages", ["message", "text", "email", "online", "social", "stalk", "harass"], ["message", "text", "email", "online", "social", "stalk", "harass"])
        ]
        let legalese = ["about the person", "aforesaid", "heedless", "pursuant", "instrument", "wantonly", "subterfuge", "in a manner", "herein", "thereof", "premises", "reasonable grounds", "consideration", "intent to defraud", "in a manner", "reasonable person"]
        var flags: [String] = []
        var specs: [String: Set<String>] = [:]
        var n = 0, multi = 0
        var singles: [String: Int] = [:]
        let all = CaseTemplates.all + StoryCases.all + StoryVariants.all + FollowUpCases.all
        for (i, t) in all.enumerated() {
            for r in 0..<(t.story == nil ? reps : 2) {
                var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 10 + r, recentTemplateKeys: [])
                ctx.reservedNames = game.namesInPlay()
                var trng = SeededRNG(seed: UInt64(i * 97 + r) &+ 13)
                let band: CaseGenerator.Band = [.strong, .close, .weak][r % 3]
                let c = CaseGenerator.build(t, seed: UInt64(i * 7 + r) &+ 3, band: band, context: ctx, rng: &trng)
                n += 1
                if c.charges.count > 1 { multi += 1 } else { singles["\(t.category.rawValue)|\(c.charges[0].lawID)", default: 0] += 1 }
                let base = ([c.summary, c.charges.first?.specification ?? ""] + c.evidence.filter { e in t.prosecutionEvidence.contains { $0.title == e.title } || t.defenseEvidence.contains { $0.title == e.title } }.flatMap { [$0.title, $0.detail] }).joined(separator: " ").lowercased()
                for ch in c.charges.dropFirst() {
                    specs[ch.lawID, default: []].insert(ch.specification)
                    let sp = ch.specification.lowercased()
                    for w in legalese where sp.contains(w) { flags.append("LEGALESE[\(w)] \(t.key): \(ch.specification)") }
                    for (trig, _, need) in rules where sp.contains(trig) && !need.contains(where: { base.contains($0) }) {
                        flags.append("UNSUPPORTED[\(trig)] \(t.key): \(ch.specification)")
                    }
                }
                let extraEv = c.evidence.filter { e in !t.prosecutionEvidence.contains { $0.title == e.title } && !t.defenseEvidence.contains { $0.title == e.title } }
                for e in extraEv {
                    let text = (e.title + " " + e.detail).lowercased()
                    for (trig, _, need) in rules where text.contains(trig) && !need.contains(where: { base.contains($0) }) {
                        flags.append("UNSUPPORTED-EVIDENCE[\(trig)] \(t.key): \(e.title) — \(e.detail)")
                    }
                }
                if args.count > 3 && c.charges.count > 1 && c.charges.count < 5 && (i * 7 + r) % 41 == 3 {
                    print("=== \(t.key)\n\(c.summary)")
                    for ch in c.charges { print("  Count \(ch.count): \(ch.specification)") }
                    for e in c.evidence { print("    [\(e.title)] \(e.detail)") }
                }
                let lawIDs = c.charges.map { $0.lawID }
                if Set(lawIDs).count != lawIDs.count { flags.append("DUPLICATE-LAW \(t.key): \(lawIDs)") }
            }
        }
        print("cases \(n), multi-count \(multi)")
        for f in Set(flags).sorted() { print(f) }
        print("--- distinct extra-count wordings: \(specs.values.reduce(0) { $0 + $1.count })")
        for (k, v) in specs.sorted(by: { $0.key < $1.key }) { for s in v.sorted().prefix(3) { print("\(k): \(s)") } }
        print("flags: \(Set(flags).count)")
        var byCat: [String: Int] = [:]
        for (k, v) in singles { byCat[String(k.split(separator: "|")[0]), default: 0] += v }
        print("SINGLES by category: \(byCat.sorted { $0.value > $1.value })")
        print("SINGLES top laws: \(singles.sorted { $0.value > $1.value }.prefix(25).map { "\($0.key)=\($0.value)" })")
    }
    exit(0)
}
if args.count > 1 && args[1] == "missingaudit" {
    MainActor.assumeIsolated {
        let reps = args.count > 2 ? Int(args[2]) ?? 2 : 2
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let assaults: Set<String> = ["simpleAssault", "assaultFemale", "awdw", "awdwisi", "awdwik", "awdwikisi", "aisi", "assaultLEO", "assaultGovOfficial", "strangulation", "habitualMisdAssault", "murder1", "murder2", "volManslaughter", "invManslaughter", "attemptedMurder1", "dangerousRobbery", "commonLawRobbery", "kidnapping1", "kidnapping2", "rape2", "sexualBattery", "felonyChildAbuse", "childAbuseMisd", "assaultPointingGun", "dischargingOccupied", "dvpoViolation", "patientNeglect", "felonyDBV", "seriousInjuryVehicle", "misdDBV"]
        let thefts: Set<String> = ["felonyLarceny", "misdLarceny", "larcenyMerchant", "larcenyFirearm", "possStolen", "dangerousRobbery", "commonLawRobbery", "burglary1", "burglary2", "feloniousBE", "breakingVehicle", "embezzlement", "embezzlement100k", "falsePretenses", "falsePretenses100k", "extortion", "exploitationElder", "identityTheft", "cardFraud", "insuranceFraud", "securitiesFraud", "forgery", "uttering", "prescriptionFraud", "bribery"]
        let drugs: Set<String> = ["possSchedII", "pwisd", "deliverSchedII", "saleSchedII", "traffickingCocaine", "traffickingOpioid", "traffickingOpioid28", "deathByDistribution", "prescriptionFraud", "maintainingDwelling", "possParaphernalia", "possMarijuana", "felonFirearm"]
        let dui: Set<String> = ["dwi", "habitualDWI", "felonyDBV", "misdDBV", "seriousInjuryVehicle", "boatingImpaired", "invManslaughter", "murder2"]
        let rules: [(String, String, Set<String>)] = [
            ("drunk-driving", #"blood alcohol|\bbac\b|breathalyzer|intoxilyzer|drove drunk|drunk driv|impaired driv|driving while impaired"#, dui),
            ("fled-police", #"\\bled (the )?(officers|deputies|troopers|police) on|high-speed chase|fled (in|from) (the )?(officers|deputies|troopers|police)|ran from (the )?(officer|deputy|trooper)|sped away from"#, Set(["fleeing", "resisting", "recklessDriving", "obstruction", "assaultLEO"])),
            ("theft", #"\bstole\b|stolen from|shoplift|without paying|walked out with|pocketed|took (the |a |an )?(cash|money|wallet|purse|phone|jewelry|tools|laptop)"#, thefts),
            ("pointed-gun", #"pointed (a |the |his |her )?(gun|pistol|handgun|rifle|shotgun)|brandish"#, Set(["assaultPointingGun", "awdw", "awdwisi", "awdwik", "dangerousRobbery", "murder1", "murder2", "attemptedMurder1", "kidnapping1", "kidnapping2", "volManslaughter", "dischargingOccupied", "awdwikisi"])),
            ("drugs", #"cocaine|heroin|fentanyl|methamphetamine|\bmeth\b|oxycodone|\bcrack\b|marijuana|\bpills\b|schedule ii|opioid"#, drugs.union(["patientNeglect", "murder2", "invManslaughter", "felonyDBV", "dwi"])),
            ("threat", #"threatened|threatening|threat to|said (he|she) would kill|promised to kill|death threat"#, Set(["communicatingThreats", "witnessIntimidation", "extortion", "stalking", "stalkingFelony", "stalkingCourtOrder", "cyberstalking", "massViolenceThreat", "dangerousRobbery", "commonLawRobbery", "kidnapping1", "kidnapping2", "dvpoViolation", "assaultPointingGun", "awdw", "assaultFemale", "simpleAssault", "murder1", "murder2", "attemptedMurder1", "interferingEmergency", "riot", "disorderly"])),
            ("assault", #"punched|slapped|choked|stabbed|shot (him|her|the|a|an|at)|beat (him|her|the)|struck (him|her|the)|hit (him|her|the)|kicked (him|her|the)|bit (him|her)"#, assaults),
            ("property-damage", #"smashed|slashed|vandaliz|spray-painted|keyed|set fire|broke (the |a )?(window|windshield|door)|shattered"#, Set(["injuryPersonalProperty", "injuryRealProperty", "arson1", "burningBuildings", "damagingComputers", "burglary1", "burglary2", "feloniousBE", "breakingVehicle", "dischargingOccupied", "hitAndRunProperty", "riot"]).union(assaults)),
            ("resisting", #"resisted arrest|resisting|fought (with )?(the )?(officer|deputy)|gave (a )?false name|lied to (the )?(officer|deputy|police)|refused to (show|give) (his|her)? ?(hands|id)"#, Set(["resisting", "obstruction", "falseReport", "assaultLEO", "fleeing", "impersonatingLEO", "perjury"])),
            ("break-in", #"broke in\b|broke into|kicked in the (front |back )?door|forced (open )?(the|a) (door|window|lock)|climbed (in|through) (a|the) window"#, Set(["burglary1", "burglary2", "feloniousBE", "breakingVehicle", "trespass2", "arson1", "burningBuildings"])),
            ("ran-off", #"\\band ran\\b|ran off|fled on foot|took off running|ran from"#, Set(["resisting", "fleeing", "hitAndRun", "hitAndRunProperty", "obstruction", "dangerousRobbery", "commonLawRobbery", "murder1", "murder2", "felonyLarceny", "misdLarceny", "larcenyMerchant", "burglary1", "burglary2", "feloniousBE", "falseReport", "kidnapping1", "kidnapping2"]).union(assaults).union(drugs)),
            ("destroyed-evidence", #"deleted (the )?(messages|texts|video|footage|files|photos)|destroyed (the )?(evidence|video|phone|records)|threw away (the )?(clothes|gun|phone|evidence)|burned (the )?(clothes|records|evidence)"#, ["obstruction", "perjury", "concealingDeath", "resisting", "witnessIntimidation", "falseReport", "arson1", "burningBuildings"]),
            ("push-grab", #"shoved|pushed (him|her|the|a)|grabbed (him|her|the)|spit (on|at)|slammed"#, assaults.union(["disorderly", "resisting", "riot", "sexualBattery", "stalking"])),
            ("unlicensed", #"unlicensed|never (had|held) a (driver'?s )?license|no (valid )?driver'?s license"#, ["dwlr", "dwlrImpaired", "habitualDWI", "fleeing", "falseReport"]),
            ("forgery", #"forged|counterfeit|fake (check|id|signature|prescription)|altered (a |the )?(check|prescription|document)"#, Set(["forgery", "uttering", "falsePretenses", "falsePretenses100k", "identityTheft", "cardFraud", "prescriptionFraud", "embezzlement", "embezzlement100k", "securitiesFraud", "insuranceFraud", "perjury"])),
            ("death", #"\bdied\b|killed|\bdeath\b|\bdead\b|fatal"#, Set(["murder1", "murder2", "volManslaughter", "invManslaughter", "felonyDBV", "misdDBV", "deathByDistribution", "patientNeglect", "concealingDeath", "arson1", "burningBuildings", "firefighterInjury", "felonyChildAbuse", "rape2", "kidnapping1", "attemptedMurder1", "dangerousRobbery", "hitAndRun", "boatingImpaired"])),
            ("left-scene", #"left the scene|drove away|hit-and-run|hit and run|fled the scene"#, Set(["hitAndRun", "hitAndRunProperty", "dwi", "felonyDBV", "misdDBV", "seriousInjuryVehicle", "fleeing", "resisting", "obstruction"])),
            ("revoked", #"license (was |had been )?(revoked|suspended)|driving (while )?(his|her)? ?license revoked|no (valid )?(driver'?s )?license"#, Set(["dwlr", "dwlrImpaired", "habitualDWI", "fleeing"])),
            ("concealed-gun", #"concealed (handgun|weapon|gun|pistol)|gun (in|under) (his|her) (waistband|jacket|coat)|carrying a (gun|pistol|handgun)"#, Set(["concealedWeapon", "felonFirearm", "assaultPointingGun", "awdw", "dangerousRobbery", "murder1", "murder2", "firearmStorage"])),
            ("animal", #"kicked the dog|beat (his|her|the) dog|starved|abandon(ed)? (the|his|her) (dog|horse|animals)"#, Set(["animalCruelty"])),
            ("trespass", #"trespass|refused to leave|ignored (the )?(no trespassing|ban)"#, Set(["trespass2", "burglary1", "burglary2", "feloniousBE", "disorderly", "resisting", "stalking", "assaultFemale", "simpleAssault"])),
            ("false-statement", #"lied under oath|false (report|statement|911)|made up a story|filed a false"#, Set(["perjury", "falseReport", "obstruction", "falsePretenses", "insuranceFraud", "interferingEmergency", "impersonatingLEO", "embezzlement"])),
        ]
        let all = CaseTemplates.all + StoryCases.all + StoryVariants.all + FollowUpCases.all
        var hits: [String: [String: String]] = [:]
        var checked = 0
        for (i, t) in all.enumerated() {
            for r in 0..<(t.story == nil ? reps : 2) {
                var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 10 + r, recentTemplateKeys: [])
                ctx.reservedNames = game.namesInPlay()
                var trng = SeededRNG(seed: UInt64(i * 97 + r) &+ 13)
                let band: CaseGenerator.Band = [.strong, .close, .weak][r % 3]
                let c = CaseGenerator.build(t, seed: UInt64(i * 7 + r) &+ 3, band: band, context: ctx, rng: &trng)
                checked += 1
                let text = c.summary.lowercased()
                let laws = Set(c.charges.map(\.lawID)).union(c.charges.compactMap(\.lesserLawID))
                for (name, pattern, accepted) in rules {
                    guard let range = text.range(of: pattern, options: .regularExpression) else { continue }
                    if laws.isDisjoint(with: accepted) {
                        let lo = text.index(range.lowerBound, offsetBy: -60, limitedBy: text.startIndex) ?? text.startIndex
                        let hi = text.index(range.upperBound, offsetBy: 60, limitedBy: text.endIndex) ?? text.endIndex
                        hits[name, default: [:]][t.key] = String(text[lo..<hi]).replacingOccurrences(of: "\n", with: " ") + "  => " + laws.sorted().joined(separator: ",")
                    }
                }
            }
        }
        print("checked \(checked) cases")
        for (name, keys) in hits.sorted(by: { $0.key < $1.key }) {
            print("=== \(name): \(keys.count) keys")
            for (k, v) in keys.sorted(by: { $0.key < $1.key }) { print("  \(k): \(v)") }
        }
    }
    exit(0)
}
if args.count > 1 && args[1] == "policeaudit" {
    MainActor.assumeIsolated {
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let all = CaseTemplates.all + StoryCases.all + StoryVariants.all + FollowUpCases.all
        var seen = Set<String>()
        for (i, t) in all.enumerated() where !seen.contains(t.key) {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 10, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            var trng = SeededRNG(seed: UInt64(i * 97) &+ 13)
            let c = CaseGenerator.build(t, seed: UInt64(i * 7) &+ 3, band: .close, context: ctx, rng: &trng)
            let text = c.summary.lowercased()
            let officer = text.range(of: #"\b(officer|deputy|deputies|trooper|police|patrol)\b"#, options: .regularExpression) != nil
            let act = text.range(of: #"\b(fled|flee|ran from|ran off|chase|drove off|sped away|stole (a|an|the) (car|truck|bus|van|vehicle|suv|motorcycle)|stolen (car|truck|bus|van|vehicle|suv)|resist|struck (the )?(officer|deputy|trooper)|dragged|rammed|took off)\b"#, options: .regularExpression) != nil
            if officer && act { seen.insert(t.key); print("\(c.charges.count)|\(t.key)|\(c.charges.map(\.lawID).joined(separator: ","))") }
        }
    }
    exit(0)
}
if args.count > 2 && args[1] == "dumpcases" {
    MainActor.assumeIsolated {
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let all = StoryCases.all + StoryVariants.all + FollowUpCases.all
        var out = ""
        for (i, t) in all.enumerated() {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 10, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            var trng = SeededRNG(seed: UInt64(i * 97) &+ 13)
            let c = CaseGenerator.build(t, seed: UInt64(i * 7) &+ 3, band: .close, context: ctx, rng: &trng)
            out += "## \(t.key) [\(t.primaryLaw)]\n\(c.summary)\n" + c.charges.map { "  - \($0.lawID): \($0.specification)" }.joined(separator: "\n") + "\n\n"
        }
        try? out.write(toFile: args[2], atomically: true, encoding: .utf8)
        print("wrote \(all.count)")
    }
    exit(0)
}
if args.count > 2 && args[1] == "countdebug" {
    MainActor.assumeIsolated {
        let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
        guard let county = game.county else { return }
        let all = CaseTemplates.all + StoryCases.all + StoryVariants.all + FollowUpCases.all
        for (i, t) in all.enumerated() where t.key == args[2] {
            for r in 0..<6 {
                var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 10 + r, recentTemplateKeys: [])
                ctx.reservedNames = game.namesInPlay()
                var trng = SeededRNG(seed: UInt64(i * 97 + r) &+ 13)
                let c = CaseGenerator.build(t, seed: UInt64(i * 7 + r) &+ 3, band: .close, context: ctx, rng: &trng)
                print(c.summary); for ch in c.charges { print("  \(ch.lawID): \(ch.specification)") }
            }
        }
    }
    exit(0)
}
