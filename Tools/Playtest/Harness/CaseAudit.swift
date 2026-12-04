import Foundation

/// A full count of every kind of case the game can build: what the cases are, who is in them and how strong the State's side is.
@MainActor func caseAudit(reps: Int, out: String) {
    let game = GameState(); game.resetCareer(); game.startCareer(name: "Morgan Hale", start: Date())
    guard let county = game.county else { return }
    var L: [String] = []
    func head(_ s: String) { L.append(""); L.append("## " + s) }
    func pct(_ n: Int, _ of: Int) -> String { of == 0 ? "—" : String(format: "%.1f%%", Double(n) / Double(of) * 100) }
    func table(_ title: String, _ d: [String: Int], total: Int? = nil, top: Int = 60) {
        let sum = total ?? d.values.reduce(0, +)
        L.append("**\(title)** (n=\(sum))")
        for (k, v) in d.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }).prefix(top) { L.append("- \(k): \(v) (\(pct(v, sum)))") }
    }
    func bucket(_ n: Int, _ edges: [Int]) -> String {
        var lo = Int.min
        for e in edges { if n < e { return lo == Int.min ? "<\(e)" : "\(lo)–\(e - 1)" }; lo = e }
        return "\(lo)+"
    }

    // ---------- The template bank ----------
    let generic = CaseTemplates.all, stories = StoryCases.all, variants = StoryVariants.all, followups = FollowUpCases.all
    head("1. The bank of cases")
    L.append("- Generic templates (bond, plea, calendar-call cases): \(generic.count)")
    L.append("- Written stories (trial cases): \(stories.count); audited and allowed: \(StoryCases.audited.count)")
    L.append("- Alternate tellings of those stories: \(variants.count); follow-up cases: \(followups.count)")
    L.append("- Murder stories: \(stories.filter { CaseGenerator.isMurder($0) }.count) of \(stories.count)")
    func classLabel(_ t: CaseTemplate) -> String { LawLibrary.law(t.primaryLaw).ncClass.map { $0.isFelony ? "Felony \($0.rawValue)" : "Misdemeanor \($0.rawValue)" } ?? "No class (impaired driving)" }
    for (name, bank) in [("Generic templates", generic), ("Written stories", stories), ("Follow-ups", followups)] {
        head("1. \(name): what they are")
        table("By category", Dictionary(bank.map { ($0.category.rawValue, 1) }, uniquingKeysWith: +))
        table("By offense class", Dictionary(bank.map { (classLabel($0), 1) }, uniquingKeysWith: +))
        table("By main offense (top 40)", Dictionary(bank.map { (LawLibrary.law($0.primaryLaw).title, 1) }, uniquingKeysWith: +), top: 40)
        let withVictim = bank.filter(\.hasVictim).count, dies = bank.filter(\.victimDies).count
        L.append("- Cases with a victim: \(withVictim) (\(pct(withVictim, bank.count))); victim dies: \(dies) (\(pct(dies, bank.count)))")
        table("By weight tag (director)", Dictionary(bank.map { t in (CaseTags.of(t).first { $0.hasPrefix("weight:") } ?? "weight:?", 1) }, uniquingKeysWith: +))
        var themes: [String: Int] = [:]
        for t in bank { for tag in CaseTags.of(t) where tag.hasPrefix("theme:") { themes[tag, default: 0] += 1 } }
        table("Themes (a case can have several)", themes, total: bank.count)
        var moods: [String: Int] = [:]
        for t in bank { for m in t.moods { moods["\(m)", default: 0] += 1 } }
        table("Community moods the case can have", moods, total: bank.count)
        table("Defendant age range lower bound", Dictionary(bank.map { (bucket($0.ageRange.lowerBound, [18, 25, 35, 50, 65]), 1) }, uniquingKeysWith: +))
        let setJob = bank.filter { !$0.occupations.isEmpty }.count
        L.append("- Templates that fix the defendant's job: \(setJob) (\(pct(setJob, bank.count)))")
        let needsRecord = bank.filter { !CaseGenerator.recordNeeds($0).isNone }.count
        L.append("- Templates whose text states a record: \(needsRecord) (\(pct(needsRecord, bank.count)))")
    }

    // ---------- Built cases ----------
    var n = 0
    var sound = 0, thin = 0, weak = 0
    var soundBy: [String: [CaseSoundness: Int]] = [:]
    var soundByClass: [String: [CaseSoundness: Int]] = [:]
    var soundByBand: [String: [CaseSoundness: Int]] = [:]
    var singleByLaw: [String: Int] = [:]
    var chargeCount: [String: Int] = [:], felonyShare = 0, withVictim = 0, victimDied = 0
    var mainLaw: [String: Int] = [:], chargeLaws: [String: Int] = [:]
    var ageB: [String: Int] = [:], sexes: [String: Int] = [:], priorsB: [String: Int] = [:], occ: [String: Int] = [:]
    var felonyPriors = 0, withPriors = 0, employed = 0
    var evidenceState: [String: Int] = [:], evidenceDefense: [String: Int] = [:], witnessB: [String: Int] = [:], motionB: [String: Int] = [:]
    var strengthGap: [String: Int] = [:], origins: [String: Int] = [:], delays: [String: Int] = [:], media: [String: Int] = [:]
    var stance: [String: Int] = [:], bondStat: [String: Int] = [:]
    var victimAge: [String: Int] = [:], victimSex: [String: Int] = [:], victimFam: [String: Int] = [:], victimRel: [String: Int] = [:], victimOcc: [String: Int] = [:]
    var strengthSum = 0.0, thresholdSum = 0.0, weightedMurder = (0, 0, 0)
    var murderSound: [CaseSoundness: Int] = [:]
    for (i, t) in (generic + stories).enumerated() {
        let isStory = i >= generic.count
        if isStory && !StoryCases.audited.contains(where: { $0.key == t.key }) { continue }
        for rep in 0..<reps {
            var ctx = CaseGenerator.Context(county: county, judgeName: "Morgan Hale", date: game.currentDate, docketSequence: 9000 + i * 11 + rep, recentTemplateKeys: [])
            ctx.reservedNames = game.namesInPlay()
            var trng = SeededRNG(seed: UInt64(i) &* 7919 &+ UInt64(rep) &* 104729 &+ 77)
            let band: CaseGenerator.Band = [.strong, .close, .weak][rep % 3]
            let c = CaseGenerator.build(t, seed: UInt64(i + rep * 1000) &+ 11, band: band, context: ctx, rng: &trng)
            n += 1
            let s = CaseSoundness.of(c)
            switch s { case .sound: sound += 1; case .thin: thin += 1; case .weak: weak += 1 }
            let cat = c.category.rawValue
            soundBy[cat, default: [:]][s, default: 0] += 1
            let cls = c.charges.compactMap { $0.law.ncClass }.min { $0.severity < $1.severity }.map { $0.isFelony ? "Felony \($0.rawValue)" : "Misdemeanor \($0.rawValue)" } ?? "No class"
            soundByClass[cls, default: [:]][s, default: 0] += 1
            soundByBand[(isStory ? "story " : "generic ") + "\(band)", default: [:]][s, default: 0] += 1
            if c.charges.count == 1 { singleByLaw[c.charges[0].lawID, default: 0] += 1 }
            chargeCount["\(c.charges.count) charge\(c.charges.count == 1 ? "" : "s")", default: 0] += 1
            if c.charges.contains(where: { $0.law.ncClass?.isFelony == true }) { felonyShare += 1 }
            mainLaw[c.charges.first?.law.title ?? "?", default: 0] += 1
            for ch in c.charges { chargeLaws[ch.law.title, default: 0] += 1 }
            let d = c.defendant
            ageB[bucket(d.age, [18, 22, 26, 31, 41, 51, 61, 71]), default: 0] += 1
            sexes[NameBank.gender(of: d.name) == .female ? "female" : "male", default: 0] += 1
            priorsB[d.priors.isEmpty ? "no priors" : (d.priors.count <= 2 ? "1–2 priors" : (d.priors.count <= 5 ? "3–5 priors" : "6+ priors")), default: 0] += 1
            if !d.priors.isEmpty { withPriors += 1 }
            if d.priors.contains(where: { $0.ncClass.isFelony }) { felonyPriors += 1 }
            occ[d.occupation.lowercased(), default: 0] += 1
            if DefendantProfile.isWork(d.occupation) { employed += 1 }
            evidenceState[bucket(c.evidence.filter { $0.side == .prosecution }.count, [2, 3, 4, 5, 6, 8]), default: 0] += 1
            evidenceDefense[bucket(c.evidence.filter { $0.side == .defense }.count, [1, 2, 3, 4]), default: 0] += 1
            witnessB[bucket(c.witnesses.count, [2, 3, 4, 5, 6, 8]), default: 0] += 1
            motionB["\(min(4, c.motions.count)) motion\(c.motions.count == 1 ? "" : "s")", default: 0] += 1
            let strength = Judgment.stateStrength(c), threshold = c.charges.map(\.threshold).max() ?? 0
            strengthSum += Double(strength); thresholdSum += Double(threshold)
            strengthGap[String(format: "%+d", max(-6, min(6, strength - threshold))), default: 0] += 1
            origins["\(CaseFacts(c).origin)", default: 0] += 1
            if let f = c.investigation?.facts {
                let days = CourtCalendar.calendar.dateComponents([.day], from: f.incident, to: f.arrest).day ?? 0
                delays[bucket(days, [1, 2, 8, 31, 91]), default: 0] += 1
            }
            media["media \(c.mediaAttention)", default: 0] += 1
            if let bg = c.background {
                bondStat[bg.isJailed ? "held in jail" : "out on release", default: 0] += 1
                stance["\(bg.victimStance)", default: 0] += 1
            }
            if CaseGenerator.isMurder(t) {
                weightedMurder.0 += 1; murderSound[s, default: 0] += 1
            }
            if c.victimName != nil {
                withVictim += 1
                if Consequences.victimDied(c) { victimDied += 1 }
                if let v = VictimProfiles.make(c, county: county) {
                    victimAge[v.age.map { bucket($0, [13, 18, 25, 36, 51, 66, 81]) } ?? "not stated", default: 0] += 1
                    victimSex["\(v.gender)", default: 0] += 1
                    victimFam[String(v.family.split(separator: ",").first ?? "?").lowercased(), default: 0] += 1
                    victimRel[v.relationship.lowercased().replacingOccurrences(of: ".", with: ""), default: 0] += 1
                }
            }
        }
    }
    head("2. Built cases (every template built \(reps) times; \(n) cases)")
    L.append("- Cases with at least one felony charge: \(felonyShare) (\(pct(felonyShare, n)))")
    L.append("- Cases with a victim: \(withVictim) (\(pct(withVictim, n))); the victim died in \(victimDied) (\(pct(victimDied, n)) of all, \(pct(victimDied, withVictim)) of victim cases)")
    L.append("- Defendants with any prior conviction: \(withPriors) (\(pct(withPriors, n))); with a felony prior: \(felonyPriors) (\(pct(felonyPriors, n)))")
    L.append("- Defendants with a job (not unemployed, student or retired): \(employed) (\(pct(employed, n)))")
    L.append(String(format: "- Average State evidence weight %.1f against an average charge threshold %.1f", strengthSum / Double(max(1, n)), thresholdSum / Double(max(1, n))))
    head("3. How strong is the State's case? (sound = at or above the threshold, thin = one short, weak = two or more short)")
    L.append("- Sound: \(sound) (\(pct(sound, n)))   Thin: \(thin) (\(pct(thin, n)))   Weak: \(weak) (\(pct(weak, n)))")
    L.append("- Murder cases built: \(weightedMurder.0); sound \(murderSound[.sound] ?? 0), thin \(murderSound[.thin] ?? 0), weak \(murderSound[.weak] ?? 0)")
    func soundTable(_ title: String, _ d: [String: [CaseSoundness: Int]]) {
        L.append("**\(title)**")
        for (k, m) in d.sorted(by: { $0.value.values.reduce(0, +) > $1.value.values.reduce(0, +) }) {
            let t = m.values.reduce(0, +)
            L.append("- \(k): n=\(t); sound \(pct(m[.sound] ?? 0, t)), thin \(pct(m[.thin] ?? 0, t)), weak \(pct(m[.weak] ?? 0, t))")
        }
    }
    soundTable("By category", soundBy)
    soundTable("By most serious offense class", soundByClass)
    soundTable("By the strength band the generator was asked for", soundByBand)
    table("Evidence minus threshold (positive means the State clears it)", strengthGap)
    head("4. What a case contains")
    table("Charges per case", chargeCount)
    table("Main offense of single-charge cases", singleByLaw)
    table("Main offense (top 45)", mainLaw, top: 45)
    table("Every charge, counting all counts (top 45)", chargeLaws, total: chargeLaws.values.reduce(0, +), top: 45)
    table("State exhibits per case", evidenceState)
    table("Defense exhibits per case", evidenceDefense)
    table("Witnesses per case", witnessB)
    table("Motions per case", motionB)
    table("Media attention", media)
    table("How the case began", origins)
    table("Days from incident to arrest", delays)
    table("In custody at the bond stage", bondStat)
    table("Victim's stance toward the case", stance)
    head("5. The defendants")
    table("Age", ageB)
    table("Sex", sexes)
    table("Prior record", priorsB)
    table("Occupations (top 25)", occ, top: 25)
    head("6. The victims")
    table("Victim age", victimAge)
    table("Victim sex", victimSex)
    table("Victim's family line", victimFam, total: withVictim, top: 12)
    table("Victim's relationship to the defendant (top 15)", victimRel, total: withVictim, top: 15)
    try? L.joined(separator: "\n").write(toFile: out, atomically: true, encoding: .utf8)
    print("AUDIT: \(n) cases built; report \(out)")
}

/// How the director chose: every draw of the career, counted.
@MainActor func directorStats() {
    let drawn: [JournalEntry] = game.journalEntries.filter { $0.kind == .caseDrawn }
    let stories: [JournalEntry] = drawn.filter { !$0.flags.isEmpty }
    log("DIRSTAT total drawn \(drawn.count); written stories \(stories.count); generic or follow-up \(drawn.count - stories.count)")
    func share(_ n: Int, _ total: Int) -> Int { total == 0 ? 0 : Int((Double(n) / Double(total) * 100).rounded()) }
    func tally(_ title: String, _ items: [String], of total: Int) {
        var c: [String: Int] = [:]
        for i in items { c[i, default: 0] += 1 }
        let parts: [String] = c.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value) (\(share($0.value, total))%)" }
        log("DIRSTAT \(title): " + parts.joined(separator: "; "))
    }
    func flagValue(_ e: JournalEntry, _ prefix: String) -> String { e.flags.first { $0.hasPrefix(prefix) } ?? "?" }
    tally("genre of every draw", drawn.map { $0.category ?? "?" }, of: drawn.count)
    tally("weight of story draws", stories.map { flagValue($0, "weight:") }, of: stories.count)
    var themes: [String] = []
    for e in stories { themes += e.flags.filter { $0.hasPrefix("theme:") } }
    tally("themes of story draws", themes, of: stories.count)
    tally("victim in story draws", stories.map { $0.flags.contains("victim") ? "victim" : "no victim" }, of: stories.count)
    tally("death in story draws", stories.map { $0.flags.contains("death") ? "victim dies" : "no death" }, of: stories.count)
    var moods: [String] = []
    for e in stories { moods += e.flags.filter { $0.hasPrefix("mood:") } }
    tally("moods in story draws", moods, of: stories.count)
    var reasons: [String] = []
    for e in stories {
        let head: String = e.detail.components(separatedBy: " [").first ?? ""
        for r in head.components(separatedBy: ", ") where !r.isEmpty {
            reasons.append(r.first?.isNumber == true ? "a genre had run several times lately" : r)
        }
    }
    tally("reasons the director gave", reasons, of: stories.count)
    var keys: [String] = []
    for e in stories { if let k = e.detail.components(separatedBy: "[").last { keys.append(k.replacingOccurrences(of: "]", with: "")) } }
    var laws: [String] = []
    for k in keys { if let t = StoryCases.byKey[k] { laws.append(t.primaryLaw) } }
    let murders: Int = laws.filter { ["murder1", "murder2"].contains($0) }.count
    let homicides: Int = laws.filter { ["murder1", "murder2", "volManslaughter", "invManslaughter", "felonyDBV", "deathByDistribution"].contains($0) }.count
    log("DIRSTAT murder (first or second degree) \(murders) of \(drawn.count) draws (\(share(murders, drawn.count))%); all homicides \(homicides) (\(share(homicides, drawn.count))%)")
    tally("main offense of story draws (top)", laws, of: laws.count)
    log("DIRSTAT distinct stories drawn \(Set(keys).count) of \(StoryCases.audited.count) available; repeats \(keys.count - Set(keys).count)")
    var genreBank: [String: Int] = [:]
    var weightBank: [String: Int] = [:]
    for t in StoryCases.audited {
        genreBank[t.category.rawValue, default: 0] += 1
        weightBank[CaseTags.of(t).first { $0.hasPrefix("weight:") } ?? "?", default: 0] += 1
    }
    let total = StoryCases.audited.count
    log("DIRSTAT bank genre mix: " + genreBank.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value) (\(share($0.value, total))%)" }.joined(separator: "; "))
    log("DIRSTAT bank weight mix: " + weightBank.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value) (\(share($0.value, total))%)" }.joined(separator: "; "))
    let quarter = max(1, stories.count / 4)
    for q in 0..<4 {
        let slice: [JournalEntry] = Array(stories.dropFirst(q * quarter).prefix(quarter))
        let heavy = slice.filter { $0.flags.contains("weight:heavy") }.count
        let death = slice.filter { $0.flags.contains("death") }.count
        log("DIRSTAT quarter \(q + 1) of the career: \(slice.count) stories, heavy \(heavy), a death \(death)")
    }
}
