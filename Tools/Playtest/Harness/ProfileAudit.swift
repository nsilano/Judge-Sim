import Foundation

/// Every fact about the defendant and the victim that the file, the profile, the record and the testimony each state,
/// checked against each other. Returns one line per contradiction.
@MainActor func profileAudit(_ c: CourtCase, county: County?, now: Date) -> [String] {
    var out: [String] = []
    let d = c.defendant
    let cal = Calendar.current
    let nowYear = cal.component(.year, from: now)
    let sessionYear = cal.component(.year, from: c.sessionDate)
    let incidentYear = c.investigation?.facts.map { cal.component(.year, from: $0.incident) } ?? sessionYear
    let birthYear = sessionYear - d.age
    let occ = d.occupation.lowercased()

    func span(_ job: Job) -> (Int, Int)? {
        let parts = job.years.components(separatedBy: "–")
        guard parts.count >= 2, let a = Int(parts[0].prefix(4)) else { return nil }
        if parts[1].hasPrefix("present") { return (a, 9999) }
        guard let b = Int(parts[1].prefix(4)) else { return nil }
        return (a, b)
    }

    // ---- Defendant: age, record ----
    if d.age < 16 || d.age > 95 { out.append("defendant age \(d.age) is outside anything a court would see") }
    if occ.hasPrefix("retired") && d.age < 58 { out.append("retired at \(d.age)") }
    if occ.contains("high school") && d.age > 19 { out.append("a \(d.age)-year-old high school student") }
    var seen = Set<String>()
    for p in d.priors {
        if p.year < birthYear + 17 && !p.fromThisCourt && d.history.isEmpty { out.append("prior \(p.offense) in \(p.year) when the defendant (born \(birthYear)) was \(p.year - birthYear), under 17 (docket \(p.docket ?? "-"), session \(sessionYear), history \(d.history.count), all priors: " + d.priors.map { "\($0.offense) \($0.year)" }.joined(separator: "; ") + ")") }
        if p.year > sessionYear { out.append("prior \(p.offense) dated \(p.year), after the hearing year \(sessionYear)") }
        let key = "\(p.offense)|\(p.year)|\(p.county)|\(p.sentence)|\(p.docket ?? "-")"
        if !seen.insert(key).inserted { out.append("prior \(p.offense) \(p.year) is listed twice") }
        if p.sentence.isEmpty || p.county.isEmpty { out.append("prior \(p.offense) \(p.year) has no \(p.sentence.isEmpty ? "sentence" : "county")") }
    }
    let bg = d.background.lowercased()
    if d.priors.isEmpty && (bg.contains("prior conviction") || bg.contains("has been convicted") || bg.contains("record of")) { out.append("background speaks of a record but the defendant has none: \(d.background)") }
    if !d.priors.isEmpty && (bg.contains("no prior") || bg.contains("never been in trouble") || bg.contains("first offense") || bg.contains("clean record")) { out.append("background says no record but the defendant has \(d.priors.count) priors: \(d.background)") }
    if let story = CaseTemplates.byKey[c.templateKey], story.story != nil, !CaseGenerator.recordNeedsMet(story, priors: d.priors) {
        out.append("the story's own record claim isn't met (\(d.priors.count) priors)")
    }
    // A licensed trade with a felony conviction on the record is a person who could not hold it.
    if let trade = StoryProfiler.trade(for: d.occupation), (trade.lawEnforcement || trade.healthcare || trade.trust), d.priors.contains(where: { $0.ncClass.isFelony && !$0.sentence.lowercased().contains("prayer") && !$0.sentence.lowercased().contains("conditional") }),
       !(d.profile?.jobs.contains(where: { $0.title == "Unemployed" }) ?? false), DefendantProfile.isWork(d.occupation), c.templateKey.hasPrefix("story.") == false {
        out.append("works as \(trade.title) (\(d.occupation)) with a felony on the record")
    }

    // ---- Defendant: profile ----
    if let p = d.profile {
        let jobs = p.jobs
        let custody = jobs.filter { $0.title == "In custody" }
        let work = jobs.filter { $0.title != "In custody" && $0.title != "Unemployed" }
        if jobs.filter({ $0.current && $0.title != "In custody" && $0.title != "Unemployed" }).count > 2 { out.append("more than two current jobs") }
        for j in jobs {
            guard let (a, b) = span(j) else { out.append("job span unreadable: \(j.title) \(j.years)"); continue }
            if a > b { out.append("\(j.title) \(j.years) ends before it starts") }
            if a < birthYear + 14 { out.append("\(j.title) \(j.years) began at age \(a - birthYear)") }
            if a > nowYear || (b != 9999 && b > nowYear) { out.append("\(j.title) \(j.years) is in the future (now \(nowYear))") }
            if j.current != (b == 9999) { out.append("\(j.title) \(j.years): current flag \(j.current) disagrees with the years") }
            if j.employer.trimmingCharacters(in: .whitespaces).isEmpty { out.append("\(j.title) has no employer") }
        }
        // Past work is in order, newest first, and one stretch of work doesn't repeat the one next to it.
        let spans = work.compactMap { j in span(j).map { (j, $0) } }
        for k in 0..<max(0, spans.count - 1) {
            let (x, sx) = spans[k], (y, sy) = spans[k + 1]
            let between = custody.contains { t in span(t).map { $0.0 < sx.1 && $0.1 > sy.0 } ?? false }
            if x.title == y.title && x.employer == y.employer && !x.title.lowercased().contains("weekend") && !between && !x.years.contains("(license") && !y.years.contains("(license") { out.append("same job twice in a row: \(x.title) at \(x.employer) \(x.years) and \(y.years)") }
            if !x.current && !y.current && sx.0 < sy.0 && !(x.title.lowercased().contains("weekend") || y.title.lowercased().contains("weekend") || x.title.lowercased().contains("part-time") || y.title.lowercased().contains("part-time")) {
                out.append("jobs out of order: \(x.title) \(x.years) listed above \(y.title) \(y.years)")
            }
        }
        // Full-time jobs (those not weekend/part-time/side) don't overlap by more than a year.
        let main = spans.filter { !$0.0.title.lowercased().contains("weekend") && !$0.0.title.lowercased().contains("part-time") && !$0.0.title.lowercased().contains("side") && !$0.0.employer.lowercased().contains("self-employed") }
        for i in 0..<main.count { for k in (i + 1)..<main.count where k < main.count {
            let (x, sx) = main[i], (y, sy) = main[k]
            let overlap = min(sx.1, sy.1, nowYear) - max(sx.0, sy.0)
            if overlap > 1 { out.append("two full-time jobs overlap \(overlap) years: \(x.title) \(x.years) and \(y.title) \(y.years)") }
        } }
        // Custody terms: each one is a prior's sentence, and each active prior has one.
        for t in custody {
            guard let (a, b) = span(t) else { continue }
            if a >= sessionYear - 1 { continue } // a jail stay this year or last is this court's own work
            if d.history.contains(where: { h in let y = cal.component(.year, from: h.date); return y == a || y == a - 1 }) { continue } // jailed while the case was pending
            if !d.priors.contains(where: { pr in
                guard let months = CaseGenerator.activeMonths(pr.sentence) else { return false }
                return abs(pr.year - a) <= 1 || (pr.year <= a && pr.year + max(1, months / 12 + 1) >= a)
            }) && !d.history.contains(where: { h in cal.component(.year, from: h.date) >= a - 1 && cal.component(.year, from: h.date) <= a && ["active", "imprison", "prison", "revoked", "crv", "custody", "violation found", "jail", "confine"].contains(where: h.outcome.lowercased().contains) }) { out.append("custody \(a)–\(b) has no prior sentence behind it (priors: " + d.priors.map { "\($0.offense) \($0.year) \($0.sentence)" }.joined(separator: "; ") + "; history: " + d.history.map { "\($0.docket) \(cal.component(.year, from: $0.date)) \($0.outcome.prefix(50))" }.joined(separator: "; ") + ")") }
            if b > nowYear && b != 9999 { out.append("custody until \(b) but it is \(nowYear)") }
        }
        for pr in d.priors where !pr.fromThisCourt {
            if let months = CaseGenerator.activeMonths(pr.sentence), months >= 12, pr.year + months / 12 <= nowYear,
               !custody.contains(where: { span($0).map { abs($0.0 - pr.year) <= 1 || ($0.0 >= pr.year && $0.0 <= pr.year + 1) } ?? false }),
               !jobs.contains(where: { $0.title == "In custody" }) {
                out.append("prior \(pr.offense) \(pr.year) (\(pr.sentence)) has no custody term in the work history")
            }
        }
        // The job now is the job on the file.
        if DefendantProfile.isWork(d.occupation) && !occ.contains("former") {
            let words = Set(occ.split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count > 3 })
            let recent = jobs.filter { $0.title != "In custody" && $0.title != "Unemployed" }
            let fits = { (j: Job) -> Bool in
                let tw = Set(j.title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count > 3 })
                return !words.isDisjoint(with: tw) || occ.contains(j.title.lowercased()) || j.title.lowercased().contains(occ)
            }
            if !recent.contains(where: { fits($0) }) {
                if !occ.contains("self-employed") { out.append("occupation is \(d.occupation) but the work history has no such job (\(recent.prefix(2).map { $0.title }.joined(separator: ", ")))") }
            } else if !recent.contains(where: { $0.current && fits($0) }) && !recent.contains(where: { $0.years.contains("(fired)") || $0.years.contains("(closed)") || $0.years.contains("(retired)") || $0.years.contains("(license") || $0.years.contains("(lost") || $0.years.contains("(let go") }) {
                out.append("occupation is \(d.occupation) but the job that fits it is not current (jobs: " + jobs.prefix(4).map { "\($0.title) \($0.years)" }.joined(separator: " | ") + ")")
            }
        } else if occ.hasPrefix("unemployed") || occ.hasPrefix("retired") {
            if let cur = p.currentJob, !(cur.title.lowercased().contains("part-time") || cur.title.lowercased().contains("weekend") || cur.title.lowercased().contains("side")) {
                out.append("occupation is \(d.occupation) but a current job is \(cur.title) at \(cur.employer) (jobs: " + jobs.prefix(3).map { "\($0.title) \($0.years)" }.joined(separator: " | ") + ")")
            }
        }
        // Education against the age and the work.
        let edu = p.education.lowercased()
        let yearsInEdu = edu.replacingOccurrences(of: "expected to graduate in [0-9]{4}", with: "", options: .regularExpression).components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }.filter { (1900...2100).contains($0) }
        for y in yearsInEdu where y > nowYear { out.append("education year \(y) is in the future") }
        for y in yearsInEdu where y - birthYear < 14 { out.append("education year \(y) at age \(y - birthYear)") }
        if edu.contains("bachelor") && d.age < 21 { out.append("a bachelor's degree at \(d.age)") }
        if edu.contains("master") && d.age < 23 { out.append("a master's degree at \(d.age)") }
        let needsDegree = ["physician", "doctor", "lawyer", "attorney", "pharmacist", "dentist", "professor", "judge"]
        if needsDegree.contains(where: occ.contains) && !(edu.contains("doctor") || edu.contains("juris") || edu.contains("j.d.") || edu.contains("law") || edu.contains("medical") || edu.contains("pharm") || edu.contains("dental") || edu.contains("ph.d")) && DefendantProfile.isWork(d.occupation) {
            out.append("\(d.occupation) with only: \(p.education)")
        }
        if (occ.contains("teacher") || occ.contains("engineer") || occ.contains("accountant") || occ.contains("registered nurse")) && !(edu.contains("bachelor") || edu.contains("bsn") || edu.contains("nursing") || edu.contains("master") || edu.contains("doctor") || edu.contains("degree")) && DefendantProfile.isWork(d.occupation) && !occ.contains("former") && !occ.hasPrefix("self-described") {
            out.append("\(d.occupation) with only: \(p.education)")
        }
        // Family against the age.
        if p.childCount > 0 && d.age < 18 { out.append("a \(d.age)-year-old with \(p.childCount) children") }
        if p.childCount >= 4 && d.age < 23 { out.append("\(p.childCount) children at \(d.age)") }
        if p.family.contains("Widowed") && d.age < 24 && !p.familyIsVictim && !d.isReturning { out.append("widowed at \(d.age)") }
        if (p.married || p.family.contains("Divorced") || p.family.contains("Separated")) && d.age < 18 { out.append("\(p.status) at \(d.age)") }
        if p.income.contains("$"), let m = p.income.regexRange(of: #"\$([0-9,]+)"#, options: .regularExpression) {
            let amount = Int(p.income[m].filter { $0.isNumber }) ?? 0
            if (occ.hasPrefix("unemployed") || p.currentJob == nil) && !jobs.contains(where: { $0.years.contains("(fired)") || $0.years.contains("(closed)") }) && amount > 30_000 && !occ.hasPrefix("retired") && !(occ.contains("student")) { out.append("no current job but income \(p.income) (jobs: " + jobs.prefix(4).map { "\($0.title) \($0.years)" }.joined(separator: " | ") + ")") }
            if p.currentJob != nil && amount < 3_000 && !occ.contains("student") { out.append("employed (\(p.currentJob!.title)) but income \(p.income)") }
        }
        // Where they live.
        if let county, !county.towns.contains(where: { p.residence.contains($0) }) && !(CaseTemplates.byKey[c.templateKey]?.story?.residence != nil) && !p.residence.contains("Staying with a relative") && !p.residence.contains("Hollis County") && !["student housing", "dormitory", "campus", "off-campus"].contains(where: { p.residence.lowercased().contains($0) }) && !p.residence.lowercased().contains("homeless") && !p.residence.lowercased().contains("shelter") && !p.residence.lowercased().contains("jail") {
            out.append("residence names no town of the county: \(p.residence)")
        }
        if p.residence.contains("Owns") && d.age < 20 { out.append("owns a home at \(d.age)") }

        // ---- The defendant's own words against the file ----
        for w in [c.defendantTestimony].compactMap({ $0 }) {
            for x in w.exchanges ?? [] {
                let a = x.answer
                if let m = a.regexRange(of: #"\bI'?m (\d{2})\b|\b(\d{2}) years old\b"#, options: .regularExpression) {
                    let n = Int(a[m].filter { $0.isNumber }) ?? 0
                    if n != 0 && abs(n - d.age) > 1 && !x.question.lowercased().contains("child") && !a.lowercased().contains("child") { out.append("defendant testifies to age \(n), the file says \(d.age): \"\(a.prefix(110))\"") }
                }
                if let m = a.regexRange(of: #"\b(\d) (kids|children)\b"#, options: .regularExpression), a.lowercased().contains("my") {
                    let n = Int(a[m].prefix(1)) ?? 0
                    if n != p.childCount && !a.lowercased().contains("her ") && !a.lowercased().contains("his ") { out.append("defendant testifies to \(n) children, the profile says \(p.childCount): \"\(a.prefix(110))\"") }
                }
            }
        }
    }

    // ---- Victim ----
    guard let v = VictimProfiles.make(c, county: county) else { return out }
    let died = Consequences.victimDied(c)
    if v.deceased != died { out.append("victim deceased flag \(v.deceased) but the case says \(died)") }
    if v.name == d.name { out.append("victim and defendant are both \(v.name)") }
    if let age = v.age {
        if age < 0 || age > 105 { out.append("victim age \(age)") }
        let job = v.occupation.lowercased()
        if age < 6 && !(job.contains("not yet") || job.contains("not stated") || job.contains("child") || job.contains("toddler") || job.contains("infant") || job.contains("baby") || job.contains("month-old")) { out.append("a \(age)-year-old victim whose work is \(v.occupation)") }
        if age >= 6 && age < 18 && !(job.contains("student") || job.contains("school") || job.contains("not stated")) && !job.contains("part-time") { out.append("a \(age)-year-old victim whose work is \(v.occupation)") }
        if age < 16 && v.family.contains("child") && (v.family.hasPrefix("Married") || v.family.hasPrefix("Divorced") || v.family.hasPrefix("Widowed")) { out.append("a \(age)-year-old victim with a family line: \(v.family)") }
        if age >= 18 && (job.contains("not yet in school") || job.hasPrefix("student at a hollis county school")) { out.append("an adult victim (\(age)) listed as \(v.occupation)") }
        if job.hasPrefix("retired") && age < 58 { out.append("a retired \(age)-year-old victim") }
        if age < 18 && v.record != "No criminal record." && !v.record.lowercased().contains("juvenile") { out.append("a \(age)-year-old victim with a record: \(v.record)") }
        if age < 24 && (v.family.contains("Widowed") || v.family.contains("3 children")) { out.append("a \(age)-year-old victim: \(v.family)") }
        if age >= 18 && age < 70 && v.residence.contains("years at the same address"), let m = v.residence.regexRange(of: #"\d+ years"#, options: .regularExpression) {
            let n = Int(v.residence[m].prefix { $0.isNumber }) ?? 0
            if n > age { out.append("victim aged \(age) has lived \(n) years at one address") }
        }
        // The victim's age against the case's own words.
        let stated = VictimProfiles.statedAge(c.summary, name: v.name, last: v.name.components(separatedBy: " ").last ?? v.name)
        if let stated, stated != age { out.append("the file says the victim is \(stated); the profile shows \(age)") }
        if died, !v.residence.hasPrefix("Lived") { out.append("deceased victim: \"\(v.residence)\"") }
        if !died, !v.residence.hasPrefix("Lives") { out.append("living victim: \"\(v.residence)\"") }
        // Testimony: the victim's own statement of age.
        for w in c.witnesses where w.name == v.name {
            for x in w.exchanges ?? [] {
                if let m = x.answer.regexRange(of: #"\bI'?m (\d{2})\b|\bI am (\d{2})\b|\b(\d{2}) years old\b"#, options: .regularExpression) {
                    let n = Int(x.answer[m].filter { $0.isNumber }) ?? 0
                    if n != 0 && abs(n - age) > 1 && !x.answer.lowercased().contains("child") && !x.answer.lowercased().contains("son") && !x.answer.lowercased().contains("daughter") { out.append("victim testifies to age \(n), the profile shows \(age): \"\(x.answer.prefix(100))\"") }
                }
            }
        }
    }
    if died {
        for line in v.harm where !line.hasPrefix("Restitution") && (line.lowercased().contains("returned to work") || line.lowercased().contains("recovering") || line.lowercased().contains("counseling") && !line.lowercased().contains("family")) {
            out.append("deceased victim harm line: \(line)")
        }
        if v.testified.hasPrefix("Testifies") { out.append("deceased victim \"\(v.testified)\"") }
        if let imp = v.impactStatement, imp.hasPrefix(v.name + ":") || imp.hasPrefix(v.name.components(separatedBy: " ").first.map { $0 + ":" } ?? "~") { out.append("deceased victim's impact statement is first person: \(imp.prefix(90))") }
    } else if v.testified.hasPrefix("Deceased") { out.append("living victim marked deceased") }
    // How the victim and the defendant are related, against the defendant's own family line.
    let rel = v.relationship.lowercased()
    if let p = d.profile {
        if rel.hasPrefix("married") || rel.contains("spouse") || rel.contains("wife") || rel.contains("husband") {
            if !(p.married || p.family.contains("victim in this case") || p.family.contains("Separated") || p.family.contains("Divorced") || p.family.contains("Widowed") || p.partnered) { out.append("victim is the defendant's spouse (\(v.relationship)) but the defendant's family is \(p.family)") }
        }
        if p.familyIsVictim && !(rel.contains("defendant") || rel.contains("family") || rel.contains("mother") || rel.contains("father") || rel.contains("son") || rel.contains("daughter") || rel.contains("wife") || rel.contains("husband") || rel.contains("sister") || rel.contains("brother") || rel.contains("relative") || rel.contains("partner") || rel.contains("married") || rel.contains("ex") || rel.contains("child") || rel.contains("niece") || rel.contains("nephew") || rel.contains("grand") || rel.contains("girlfriend") || rel.contains("boyfriend")) {
            out.append("defendant's family line says the victim is family (\(p.family)) but the victim's relationship is \"\(v.relationship)\"")
        }
        if rel.hasPrefix("married to the defendant") && !v.family.hasPrefix("Married to the defendant") { out.append("relationship says married to the defendant, family says \(v.family)") }
    }
    if let age = v.age {
        if rel.contains("defendant's child") || rel.contains("defendant's son") || rel.contains("defendant's daughter") || rel.contains("the defendant's young") {
            if age > d.age - 14 { out.append("victim (\(age)) is the defendant's child but the defendant is \(d.age)") }
        }
        if rel.contains("defendant's mother") || rel.contains("defendant's father") || rel.contains("defendant's parent") {
            if age < d.age + 14 { out.append("victim (\(age)) is the defendant's parent but the defendant is \(d.age)") }
        }
        if rel.contains("defendant's grandmother") || rel.contains("defendant's grandfather") { if age < d.age + 30 { out.append("victim (\(age)) is the defendant's grandparent but the defendant is \(d.age)") } }
    }
    // Victim memory is stable: the same case at a later date shows the same person, a year older at most.
    if let first = v.age, !v.name.isEmpty {
        if let again = VictimProfiles.make(c, county: county), again.age != first || again.occupation != v.occupation || again.record != v.record {
            out.append("the victim's profile changes between two looks (\(first)/\(again.age ?? -1), \(v.occupation)/\(again.occupation))")
        }
    }
    return out
}

// MARK: - Across a career

struct ProfileSnapshot {
    var name: String
    var birthYear: Int
    var education: String
    var pastJobs: Set<String>
    var kids: Int
    var priors: Set<String>
    var cleared: Int
}
@MainActor var profileSnapshots: [UUID: ProfileSnapshot] = [:]
@MainActor var victimSnapshots: [String: Int] = [:]
@MainActor var profileFlagsSeen = Set<String>()

/// What the game said about each person the first time must still be true every time after: past jobs, schooling, children,
/// the rap sheet, the victims' ages. Runs on every scan of a career.
@MainActor func careerProfileAudit(game: GameState, now: Date) -> [String] {
    var out: [String] = []
    let cal = CourtCalendar.calendar
    for p in game.people {
        guard let profile = p.profile else { continue }
        let past = Set(profile.jobs.filter { !$0.current && $0.title != "Unemployed" }.map { "\($0.title)|\($0.employer)|\($0.years.prefix(4))" })
        let priors = Set(p.priors.map { "\($0.offense)|\($0.year)" })
        if let before = profileSnapshots[p.id] {
            if before.name != p.name { out.append("\(before.name) is now named \(p.name)") }
            if before.birthYear != p.birthYear { out.append("\(p.name): birth year changed \(before.birthYear) → \(p.birthYear)") }
            let enrolled = before.education.contains("Currently") || before.education.contains("expected")
            if !enrolled && before.education != profile.education { out.append("\(p.name): education changed from \"\(before.education)\" to \"\(profile.education)\"") }
            for gone in before.pastJobs.subtracting(past) {
                // A job later ended by a license action or custody keeps its start; only a vanished start is a change.
                let start = gone.components(separatedBy: "|").last ?? ""
                let stillThere = profile.jobs.contains { gone.hasPrefix("\($0.title)|\($0.employer)|") && $0.years.hasPrefix(start) } || profile.jobs.contains { gone.hasPrefix("\($0.title)|\($0.employer)|") }
                let coveredByCustody = profile.jobs.contains { j in guard j.title == "In custody", let a = Int(j.years.prefix(4)), let tail = j.years.components(separatedBy: "–").last else { return false }; let b = tail.hasPrefix("present") ? 9999 : (Int(tail.prefix(4)) ?? 0); let st = Int(start) ?? 0; return a <= st && b >= st }
                if !stillThere && !coveredByCustody { out.append("\(p.name): past job \(gone.replacingOccurrences(of: "|", with: ", ")) disappeared from the profile; now: " + profile.jobs.map { "\($0.title) \($0.years)" }.joined(separator: " | ") + "; status \(p.status.rawValue), release \(p.releaseDate.map { short($0) } ?? "-"), last: \(p.appearances.last.map { "\($0.docket) \(short($0.date)) \($0.outcome.prefix(60))" } ?? "-")") }
            }
            if profile.childCount < before.kids && !profile.family.contains("Foster") { out.append("\(p.name): children went from \(before.kids) to \(profile.childCount) (\(profile.family))") }
            let explained = (p.clearedPriors ?? 0) > before.cleared
            for gone in before.priors.subtracting(priors) where !explained { out.append("\(p.name): prior \(gone.replacingOccurrences(of: "|", with: " ")) vanished from the record; now has: " + p.priors.map { "\($0.offense) \($0.year) \($0.docket ?? "-")" }.joined(separator: "; ") + "; history: " + game.history.filter { $0.defendantID == p.id }.map { "\($0.docket) \($0.outcome.prefix(40)) \($0.appealStatus ?? "")" }.joined(separator: "; ")) }
        }
        profileSnapshots[p.id] = ProfileSnapshot(name: p.name, birthYear: p.birthYear, education: profile.education, pastJobs: past.union(profileSnapshots[p.id]?.pastJobs ?? []).filter { key in profile.jobs.contains { key.hasPrefix("\($0.title)|\($0.employer)|") } }, kids: max(profile.childCount, profileSnapshots[p.id]?.kids ?? 0), priors: priors, cleared: p.clearedPriors ?? 0)
        // The record, the status and the work agree.
        if p.status == .incarcerated, profile.currentJob != nil, (p.appearances.last { a in let t = a.outcome.lowercased(); return t.contains("active") || t.contains("prison") || t.contains("revoked") || t.contains("crv") || t.contains("imprisonment") }.map { a in let t = a.outcome.lowercased(); return (t.contains("month") || t.contains("prison")) && !t.contains("days active") } ?? false), !(profile.jobs.first?.title == "In custody") { out.append("\(p.name) is in custody but the profile shows a current job: \(profile.currentJob!.title) (last: \(p.appearances.last.map { "\($0.docket) \($0.outcome.prefix(90))" } ?? "-"); jobs: " + profile.jobs.prefix(3).map { "\($0.title) \($0.years)" }.joined(separator: " | ") + ")") }
        if p.status != .incarcerated, profile.jobs.contains(where: { $0.title == "In custody" && $0.current }) { out.append("\(p.name) is free but the profile says in custody now") }
        if let action = p.licenseAction {
            if action.revoked && !p.occupation.lowercased().contains("former") && StoryProfiler.trade(for: p.occupation)?.title == action.trade { out.append("\(p.name): \(action.trade) revoked but the occupation is still \(p.occupation)") }
            if action.revoked, profile.jobs.contains(where: { $0.current && $0.title != "Unemployed" && $0.title != "In custody" && StoryProfiler.trade(for: $0.title)?.title == action.trade }) {
                out.append("\(p.name): works as \(action.trade) after the credential was revoked")
            }
        }
        for appearance in p.appearances where appearance.date > now.addingTimeInterval(86_400 * 400) { out.append("\(p.name): appearance \(appearance.docket) dated \(short(appearance.date)), far in the future") }
        if p.appearances.map(\.date) != p.appearances.map(\.date).sorted() { out.append("\(p.name): appearances are not in date order") }
        for prior in p.priors where prior.fromThisCourt {
            if let docket = prior.docket, !p.appearances.contains(where: { $0.docket == docket }) { out.append("\(p.name): prior from this court (\(docket)) has no appearance") }
        }
        let year = cal.component(.year, from: now)
        if p.birthYear > year - 14 { out.append("\(p.name): born \(p.birthYear)") }
    }
    return out
}

/// Everyone the court is holding in the jail on a bond they couldn't post is on the sheriff's roster, whatever hearing they are waiting on.
@MainActor func rosterAudit(game: GameState) -> [String] {
    var out: [String] = []
    var cases: [CourtCase] = []
    for entry in (game.today?.entries ?? []) + game.scheduled.map(\.entry) + game.awaiting.map(\.entry) {
        if case .trial(let c) = entry.matter { cases.append(c) }
        if case .calendar(let call) = entry.matter { cases += call.matters.compactMap(\.pendingCase) }
    }
    let onRoster = Set(game.jailRoster().map(\.personID))
    for c in cases {
        guard let bg = c.background, bg.isJailed, bg.heldOnCourtBond == true, game.person(c.defendant.personID)?.status != .incarcerated else { continue }
        if !onRoster.contains(c.defendant.personID) { out.append("\(c.defendant.name) is held in the jail on \(c.docket) but is missing from the jail roster") }
    }
    return out
}
