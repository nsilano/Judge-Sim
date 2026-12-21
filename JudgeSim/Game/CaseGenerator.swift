import Foundation

/// Builds a fresh case from a template, the county's standing cast, and (sometimes) a returning defendant.
enum CaseGenerator {

    struct Context {
        let county: County
        let judgeName: String
        let date: Date
        let docketSequence: Int
        let recentTemplateKeys: [String]
        /// Scenario signatures already heard in this career, so no exact scenario repeats.
        var usedSignatures: Set<String> = []
        /// How many times each template has been heard, counted from every signature ever used (a set would merge two
        /// tellings that share a headline and extras).
        var heardCounts: [String: Int]? = nil
        /// Every time each template has been told, pleas included: the next telling is chosen from this.
        var tellingCounts: [String: Int]? = nil
        var returning: PersonRecord?
        /// Backgrounds already given to people in this career, so each new defendant gets a fresh one.
        var usedBackgrounds: Set<String> = []
        /// A trial slot (true) or a calendar-call matter (false). Both are written stories; a trial slot takes an
        /// unheard one first.
        var storySlot = true
        /// A short calendar-call matter that never comes to trial before this judge, so no written story is spent on it.
        var generic = false
        /// Only cases of these kinds, e.g. a drug case for a search warrant the judge signed.
        var categories: Set<LawCategory>? = nil
        /// False when the week already has a murder trial, or had one last week.
        var allowMurder = true
        /// A follow-up case: what kind it is, the victim it involves, and how long ago it happened.
        var forcedTemplateKeys: [String]? = nil
        /// Follow-up cases this defendant has had already; none of them comes again for the same person.
        var avoidTemplateKeys: Set<String> = []
        var victimOverride: String? = nil
        var incidentDaysAgo: Int? = nil
        /// The day of the arrest, when the court already knows it (a warrant executed, a first appearance).
        var arrestOn: Date? = nil
        /// Victims and witnesses from earlier cases, who may turn up again.
        var residents: [ResidentRef] = []
        /// What the playthrough looks like now; when set, the story director picks the next written case from it.
        var director: DirectorSnapshot? = nil
        /// Someone the court knows from an earlier case, now charged in this one (used when the written case allows them).
        var residentDefendant: ResidentRef? = nil
        /// Everyone the county already knows by name (residents, owners, regulars, officers): a new face never shares a name.
        var reservedNames: Set<String> = []
        /// Defense lawyers who have left for the District Attorney's office and no longer appear for defendants.
        var departedCounsel: Set<String> = []
        /// The earlier case a written follow-up refers to.
        var priorOffense: String? = nil
        var priorDate: Date? = nil
    }

    /// A person charged again is likelier to be charged with something like their last offense than with something far
    /// worse: a reckless driver comes back for driving, a thief for theft, and murder is for people with a violent record.
    /// A story with two written statements, one admitting and one denying: the defendant who did it admits it and the one who
    /// didn't denies it, whatever the order the author wrote them in.
    static func allocutionFitting(_ options: [String], guilty: Bool, rng: inout SeededRNG) -> String {
        guard options.count > 1 else { return options.first ?? "" }
        func denies(_ text: String) -> Bool {
            let lower = text.lowercased()
            return ["i didn't", "i did not", "wasn't me", "it wasn't", "not guilty", "innocent", "i never took", "i never did", "i never touched", "i never went"].contains { lower.contains($0) }
        }
        let fitting = options.filter { denies($0) != guilty }
        return rng.pick(fitting.isEmpty ? options : fitting)
    }

    static func narrowedForReoffense(_ templates: [CaseTemplate], person: PersonRecord, rng: inout SeededRNG) -> [CaseTemplate] {
        let text = (person.priors.last?.offense ?? "").lowercased()
        func has(_ words: [String]) -> Bool { words.contains { text.contains($0) } }
        var category: LawCategory?
        if has(["controlled", "cocaine", "heroin", "marijuana", "drug", "trafficking", "paraphernalia", "fentanyl", "opioid", "opium"]) { category = .drugs }
        else if has(["driving", "dwi", "fleeing", "reckless", "speed", "hit and run", "license", "vehicle"]) { category = .traffic }
        else if has(["larceny", "theft", "burglary", "breaking", "stolen", "arson", "trespass", "injury to"]) { category = .property }
        else if has(["fraud", "forgery", "embezzle", "false pretense"]) { category = .whiteCollar }
        else if has(["assault", "battery", "murder", "manslaughter", "threat"]) { category = .violent }
        var out = templates
        // Killings are for people whose record is already violent; nobody jumps to one from a lesser offense.
        func isKilling(_ t: CaseTemplate) -> Bool {
            isMurder(t) || t.primaryLaw.contains("anslaughter") || t.primaryLaw.hasSuffix("DBV") || t.primaryLaw.hasPrefix("deathBy")
        }
        if (category != .violent && !has(["robbery", "kidnap"])) || !rng.chance(0.15) {
            let gentler = out.filter { !isKilling($0) }
            if !gentler.isEmpty { out = gentler }
        }
        if let category, rng.chance(0.7) {
            let related = out.filter { $0.category == category }
            if !related.isEmpty { out = related }
        }
        // Some people keep doing the same thing; some drift toward worse. How far a new charge may rise above the
        // person's worst conviction depends on who they are (fixed per person) and, for the drifters, how long the record is.
        let worst = person.priors.map { $0.ncClass.severity }.min()
        if let worst {
            let roll = person.styleRoll
            let steps = roll < 45 ? 1 : roll < 80 ? 2 : 3
            let reach = steps == 1 ? 1 : steps + min(2, max(0, person.priors.count - 1) / 2)
            func severity(_ t: CaseTemplate) -> Int? { LawLibrary.lawIfPresent(t.primaryLaw)?.ncClass?.severity }
            let notFarWorse = out.filter { (severity($0) ?? worst) >= worst - reach }
            if !notFarWorse.isEmpty { out = notFarWorse }
            // The escalators sometimes come back for something at least as serious as before.
            if steps == 3, rng.chance(0.4 + 0.1 * Double(min(3, person.priors.count))) {
                let atLeast = out.filter { (severity($0) ?? worst) <= worst }
                if !atLeast.isEmpty { out = atLeast }
            }
        }
        return out
    }

    /// How much a written case has in it: exhibits, testimony, objections and timeline entries together.
    static func lengthScore(_ t: CaseTemplate) -> Int {
        var score: Int = t.prosecutionEvidence.count
        score += t.defenseEvidence.count
        for witness in t.prosecutionWitnesses { score += witness.exam.count }
        for witness in t.defenseWitnesses { score += witness.exam.count }
        if let story = t.story {
            score += story.defendantExam.count
            score += story.objections.count
            score += story.timeline.count
        }
        return score
    }

    /// The scores that divide written cases into thirds: short, medium and long.
    static let lengthCuts: (Int, Int) = {
        let scores = StoryCases.all.map(lengthScore).sorted()
        guard scores.count >= 3 else { return (0, 0) }
        return (scores[scores.count / 3], scores[scores.count * 2 / 3])
    }()

    /// 0 for a short case, 1 for a medium one, 2 for a long one.
    static func lengthClass(_ t: CaseTemplate) -> Int {
        let score = lengthScore(t)
        return score < lengthCuts.0 ? 0 : score < lengthCuts.1 ? 1 : 2
    }

    static func isMurder(_ template: CaseTemplate) -> Bool { template.primaryLaw.hasPrefix("murder") }
    /// Embezzlement, with or without a dollar threshold in the name of the charge.
    static func isEmbezzlement(_ template: CaseTemplate) -> Bool { template.primaryLaw.hasPrefix("embezzlement") }

    /// A written case that is about the weather or the season ("an ice storm", "a 95-degree day", "archery season") happens in
    /// that part of the year, even when its author did not pin the date.
    static func inferredSeason(_ t: CaseTemplate) -> StoryDate? {
        guard t.story != nil else { return nil }
        let text = (t.summaries + [t.specification] + (t.prosecutionWitnesses + t.defenseWitnesses).flatMap { $0.exam.flatMap { $0.questions + $0.answers } }).joined(separator: " ").lowercased()
        let table: [([String], [Int])] = [
            (["ice storm", "snowstorm", "winter storm", "frostbit", "hypotherm", "black ice", "below freezing", "bitter cold", "cold snap", "snowball", "snowbank"], [12, 1, 2]),
            (["95-degree", "95 degree", "90-degree", "sweltering", "heat wave", "heat index", "heatstroke", "hot car", "sunburn", "swimming pool", "pool party"], [6, 7, 8]),
            (["archery season", "bow season", "bowhunter", "bow hunter"], [9, 10]),
            (["halloween", "trick-or-treat"], [10]), (["valentine"], [2]),
            (["easter"], [3, 4]), (["ninety-six degrees", "ninety-five degrees", "ninety degrees", "triple digits", "a very hot day", "heat advisory"], [6, 7, 8]),
            (["into the cold", "freezing night"], [12, 1, 2]),
            (["deer stand"], [10, 11, 12]), (["prom night", "prom after", "prom dance", "prom dress"], [4, 5])]
        for (words, months) in table where words.contains(where: { text.contains($0) }) { return .months(months) }
        return nil
    }

    /// The hour a written case gives for what happened: its own setting, the first clock time on the day of the
    /// incident in its timeline, or the first in its summary. Stories that use {TIME} leave it to the draw.
    static func storyTime(_ t: CaseTemplate) -> String? {
        guard let story = t.story else { return nil }
        if let time = story.time { return time }
        if t.summaries.contains(where: { $0.contains("{TIME}") }) { return nil }
        let pattern = "\\b(1[0-2]|[1-9])(:[0-5][0-9])? [ap]\\.m\\."
        func first(_ text: String) -> String? {
            guard let range = text.regexRange(of: pattern, options: .regularExpression) else { return nil }
            let found = String(text[range])
            // "4 p.m." reads as "4:00 p.m." so the clock matches the draw's format.
            return found.contains(":") ? found : found.replacingOccurrences(of: " ", with: ":00 ")
        }
        for entry in story.timeline where entry.0 == 0 { if let time = first(entry.1) { return time } }
        for summary in t.summaries { if let time = first(summary) { return time } }
        // No clock time given: a story that says it happened "that afternoon" or "overnight" keeps to that part of the day.
        let spread = t.key.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) % 9973 }
        let parts: [(String, [String])] = [("afternoon", ["1:30 p.m.", "2:45 p.m.", "4:10 p.m."]), ("midday", ["12:15 p.m."]), ("at noon", ["12:05 p.m."]),
                                           ("at dusk", ["5:45 p.m."]), ("at sunset", ["5:50 p.m."]), ("nightfall", ["6:20 p.m."]), ("lunch hour", ["12:20 p.m."]),
                                           ("broad daylight", ["1:10 p.m.", "3:25 p.m."]), ("the sun was out", ["2:10 p.m."]),
                                           ("evening", ["6:30 p.m.", "7:45 p.m."]), ("overnight", ["1:20 a.m.", "2:40 a.m."]), ("at midnight", ["12:10 a.m."]), ("at dawn", ["6:15 a.m."])]
        let text = (story.timeline.filter { $0.0 == 0 }.map(\.1) + t.summaries.prefix(1)).joined(separator: " ").lowercased()
        for (word, times) in parts where text.contains(word) { return times[spread % times.count] }
        return nil
    }

    /// How strong the State's case should be, so that the evidence doesn't always point one way.
    enum Band {
        case strong, close, weak
    }

    static func generate(seed: UInt64, context: Context) -> CourtCase {
        var rng = SeededRNG(seed: seed)
        var pool = CaseTemplates.all
        // How many times each template has been heard, counted once rather than per template.
        var useCounts: [String: Int] = [:]
        if let counts = context.heardCounts {
            useCounts = counts
        } else {
            for signature in context.usedSignatures {
                if let bar = signature.firstIndex(of: "|") { useCounts[String(signature[..<bar]), default: 0] += 1 }
            }
        }
        // Written cases come up first, until each has been heard once.
        // Alternate tellings wait until every written case has been heard in this career: until then each story is told
        // as written, and only after all of them are used up do the retellings start.
        let originalsUsed = StoryCases.audited.filter { context.allowMurder || !isMurder($0) }.allSatisfy { (useCounts[$0.key] ?? 0) >= 1 }
        // Now and then, about one draw in twenty, a story that has been heard before may come back told another way even
        // early on; it stays rare until the whole bank is used up.
        // At the very start of a career the odds are higher (about one in three), so a restart does not read the same even when the
        // same story comes up: its alternate tellings are different words.
        let earlyRetelling = rng.chance(useCounts.values.reduce(0, +) < 60 ? 0.3 : 0.05)
        func tellingCount(_ key: String) -> Int { originalsUsed || earlyRetelling ? (context.tellingCounts?[key] ?? useCounts[key] ?? 0) : 0 }
        // A follow-up to an earlier case: one of the kinds named, fitted to the person.
        if let keys = context.forcedTemplateKeys {
            let sex = context.returning.map { NameBank.gender(of: $0.name) }
            let age = context.returning.map { $0.age(on: context.date) }
            // The story auditor: a follow-up that is still a skeleton is not put in front of the player.
            let named = keys.compactMap { key in (FollowUpCases.all + CaseTemplates.all).first { $0.key == key } }.filter { StoryAuditor.passes($0) }.filter { t in
                sex.map { (t.requiredGenders["D"] ?? $0) == $0 } ?? true
            }.filter { t in age.map { FollowUpCases.fits(t.key, age: $0) } ?? true }
            .filter { t in context.returning.map { Self.recordNeedsMet(t, priors: $0.priors) && Self.storyFitsPerson(t, person: $0, on: context.date) } ?? true }
            // Keep the same victim when the case allows that person; otherwise any of the kinds named.
            let keepsVictim = named.filter { t in
                context.victimOverride.map { _ in t.hasVictim } ?? true
            }
            var fitting = keepsVictim.isEmpty ? named : keepsVictim
            // Now and then the new charge is not one of the hand-picked follow-ups but whatever fits this person's
            // record and style: a step up, a related charge, the kind of thing their history points toward.
            if context.victimOverride == nil, let person = context.returning, rng.chance(0.2) {
                let wide = CaseTemplates.all.filter { t in
                    sex.map { (t.requiredGenders["D"] ?? $0) == $0 } ?? true
                }.filter { t in age.map { FollowUpCases.fits(t.key, age: $0) } ?? true }
                let extra = Self.narrowedForReoffense(wide, person: person, rng: &rng)
                if !extra.isEmpty { fitting = [rng.pick(extra)] }
            }
            // Never a scene this person has already been through.
            let freshForPerson = fitting.filter { !context.avoidTemplateKeys.contains($0.key) }
            if !freshForPerson.isEmpty { fitting = freshForPerson }
            // Not one heard lately, and the ones heard least first, so the same follow-up doesn't come twice in a row.
            let notLately = fitting.filter { !context.recentTemplateKeys.contains($0.key) }
            if !notLately.isEmpty { fitting = notLately }
            if let leastHeard = fitting.map({ useCounts[$0.key] ?? 0 }).min() { fitting = fitting.filter { (useCounts[$0.key] ?? 0) == leastHeard } }
            if let template = fitting.first(where: { _ in rng.chance(0.6) }) ?? fitting.first {
                return build(StoryVariants.telling(of: template, heard: tellingCount(template.key)), seed: seed, band: rng.chance(0.6) ? .strong : .close, context: context, rng: &rng)
            }
        }
        var unheardStories = StoryCases.audited.filter { useCounts[$0.key] == nil }
        if !context.allowMurder { unheardStories.removeAll(where: isMurder) }
        // Every case that can come to trial here is a written one, calendar-call matters included.
        // Unheard stories come first; once all have been heard, the ones heard least come back with new people.
        if !context.generic {
            var all = StoryCases.audited
            if !context.allowMurder { all.removeAll(where: isMurder) }
            if let wanted = context.categories {
                let narrowed = all.filter { wanted.contains($0.category) }
                if !narrowed.isEmpty { all = narrowed }
            }
            var storyContext = context
            if let person = context.returning {
                // A returning defendant only in a story that can be about them; otherwise the story brings its own.
                let hasFelony = person.priors.contains { $0.ncClass.isFelony }
                let age = person.age(on: context.date)
                let sex = NameBank.gender(of: person.name)
                let fitting = all.filter { template in
                    template.occupations.isEmpty && (template.requiredGenders["D"] ?? sex) == sex
                        && (!template.requiresFelonyPrior || hasFelony) && template.forcedPriorOffenses.isEmpty
                        && Self.recordNeedsMet(template, priors: person.priors) && Self.storyFitsPerson(template, person: person, on: context.date)
                        && age >= template.ageRange.lowerBound - 3 && age <= template.ageRange.upperBound + 8
                }
                if fitting.isEmpty { storyContext.returning = nil } else { all = Self.narrowedForReoffense(fitting, person: person, rng: &rng) }
            }
            // A kind of case or a returning defendant narrows the choice only while it has an unheard story: once the narrowed
            // list is used up, an unheard story of any kind comes before one is told twice.
            if !originalsUsed && (all.map { useCounts[$0.key] ?? 0 }.min() ?? 0) >= 1 {
                var unheardAnywhere = StoryCases.audited.filter { (useCounts[$0.key] ?? 0) == 0 }
                if !context.allowMurder { unheardAnywhere.removeAll(where: isMurder) }
                if context.returning == nil || storyContext.returning == nil, !unheardAnywhere.isEmpty { all = unheardAnywhere }
            }
            let fewest = all.map { useCounts[$0.key] ?? 0 }.min() ?? 0
            var candidates = all.filter { (useCounts[$0.key] ?? 0) == fewest }
            // Once every written case has been heard, the ones that still have a telling this judge hasn't seen come first.
            // Before that, no story is retold: the unheard ones always come first.
            func hasUnseenTelling(_ t: CaseTemplate) -> Bool {
                let heard = useCounts[t.key] ?? 0
                return heard > 0 && heard <= (StoryVariants.byKey[t.key]?.count ?? 0)
            }
            if fewest >= 1 {
                let retellable = candidates.filter(hasUnseenTelling)
                if !retellable.isEmpty { candidates = retellable }
            }
            // The bench shouldn't get a run of long trials, or a run of short ones: after two long cases in a row the next is
            // shorter, and after three short ones the next is longer. Nothing is left out; it only changes the order.
            let recentClasses = context.recentTemplateKeys.suffix(3).compactMap { key in StoryCases.all.first { $0.key == key }.map(lengthClass) }
            if recentClasses.count >= 2, recentClasses.suffix(2).allSatisfy({ $0 == 2 }) {
                let lighter = candidates.filter { lengthClass($0) < 2 }
                if !lighter.isEmpty { candidates = lighter }
            } else if recentClasses.count >= 3, recentClasses.allSatisfy({ $0 == 0 }) {
                let heavier = candidates.filter { lengthClass($0) > 0 }
                if !heavier.isEmpty { candidates = heavier }
            }
            // Once the written cases have all been heard, the ones heard longest ago come back first.
            let notRecentStories = candidates.filter { !context.recentTemplateKeys.contains($0.key) }
            if !notRecentStories.isEmpty { candidates = notRecentStories }
            else if let oldest = candidates.map({ context.recentTemplateKeys.lastIndex(of: $0.key) ?? -1 }).min() {
                candidates = candidates.filter { (context.recentTemplateKeys.lastIndex(of: $0.key) ?? -1) == oldest }
            }
            // The same kind of charge shouldn't run in a streak: nothing with the same main offense as the last few cases
            // while another kind is on offer, and the stalking family (stalking, cyberstalking, a violated order) waits far longer.
            func lawGroup(_ key: String) -> String? {
                guard let law = (StoryCases.all.first { $0.key == key } ?? CaseTemplates.all.first { $0.key == key })?.primaryLaw else { return nil }
                return ["stalking", "cyberstalking", "stalkingCourtOrder", "dvpoViolation"].contains(law) ? "stalkingFamily" : law
            }
            let recentGroups = context.recentTemplateKeys.suffix(25).compactMap(lawGroup)
            let nearGroups = Set(recentGroups.suffix(5))
            let varied = candidates.filter { c in
                guard let g = lawGroup(c.key) else { return true }
                return g == "stalkingFamily" ? !recentGroups.contains(g) : !nearGroups.contains(g)
            }
            if !varied.isEmpty { candidates = varied }
            // Homicides are about one case in nine: when one is due, the least-heard homicide comes (told another way once
            // every one has been heard), and every other draw is a different kind of case.
            var murderDue = false
            if context.allowMurder, context.returning == nil, rng.chance(0.25) {
                let murders = all.filter(isMurder)
                if let least = murders.map({ useCounts[$0.key] ?? 0 }).min() {
                    let fresh = murders.filter { (useCounts[$0.key] ?? 0) == least && !context.recentTemplateKeys.contains($0.key) }
                    if !fresh.isEmpty { candidates = fresh; murderDue = true }
                }
            }
            // One genre at a time is not allowed to run: the draw first picks a kind of crime (weighted toward vehicle,
            // robbery, drug and weapon cases, and away from whatever has come up lately), then a story of that kind.
            if !murderDue {
                let pool = candidates.filter { !isMurder($0) }
                if !pool.isEmpty { candidates = pool }
                func genre(_ key: String) -> LawCategory? { (StoryCases.all.first { $0.key == key } ?? CaseTemplates.all.first { $0.key == key })?.category }
                let recent = context.recentTemplateKeys.suffix(14).compactMap(genre)
                let kinds = Array(Set(candidates.map(\.category)))
                if kinds.count > 1 {
                    let base: [LawCategory: Double] = [.traffic: 2.4, .robbery: 1.6, .drugs: 1.5, .publicOrder: 1.3, .violent: 1.4,
                                                       .family: 1.2, .cyber: 1.1, .property: 0.8, .whiteCollar: 0.8]
                    let weights = kinds.map { kind -> Double in
                        let lately = recent.filter { $0 == kind }.count
                        var w = (base[kind] ?? 1.0) / pow(1 + Double(lately), 2)
                        if recent.suffix(2).contains(kind) { w *= 0.05 }
                        return max(0.01, w)
                    }
                    var roll = Double.random(in: 0..<weights.reduce(0, +), using: &rng)
                    var chosen = kinds[0]
                    for (kind, weight) in zip(kinds, weights) { roll -= weight; if roll <= 0 { chosen = kind; break } }
                    candidates = candidates.filter { $0.category == chosen }
                }
                // Then a main offense, each offense counted once however many stories it has, so the commonest charges
                // (misdemeanor larceny, false pretenses) don't crowd out the rest, and not one that ran in the last few cases.
                let recentLaws = context.recentTemplateKeys.suffix(20).compactMap(lawGroup)
                let laws = Array(Set(candidates.map { lawGroup($0.key) ?? $0.primaryLaw }))
                if laws.count > 1 {
                    let weights = laws.map { law -> Double in
                        let stories = Double(candidates.filter { (lawGroup($0.key) ?? $0.primaryLaw) == law }.count)
                        let lately = Double(recentLaws.filter { $0 == law }.count)
                        return max(0.01, stories.squareRoot() / pow(1 + lately, 2.5))
                    }
                    var roll = Double.random(in: 0..<weights.reduce(0, +), using: &rng)
                    var chosenLaw = laws[0]
                    for (law, weight) in zip(laws, weights) { roll -= weight; if roll <= 0 { chosenLaw = law; break } }
                    candidates = candidates.filter { (lawGroup($0.key) ?? $0.primaryLaw) == chosenLaw }
                }
            }
            if !candidates.isEmpty {
                var pool = candidates
                // Early in a career a random slice of the bank is on offer, so a restart doesn't open with the same
                // cases: the director only chooses among the slice.
                let totalHeard = useCounts.values.reduce(0, +)
                if totalHeard < 150 && pool.count > 60 {
                    pool = rng.pick(pool, count: max(40, pool.count / 4))
                }
                // The director's weights favor the same few best-fitting stories every time; with nothing yet on the career's record
                // there is nothing to fit, so the first stories are a plain random draw.
                var story = totalHeard < 40 ? rng.pick(pool) : (context.director?.pick(from: pool, using: &rng) ?? rng.pick(pool))
                // Embezzlement comes up about a third as often as other cases: there are many of them.
                if isEmbezzlement(story) && rng.chance(0.65) {
                    let alternatives = candidates.filter { !isEmbezzlement($0) && !isMurder($0) }
                    if !alternatives.isEmpty { story = rng.pick(alternatives) }
                }
                return build(StoryVariants.telling(of: story, heard: murderDue ? (useCounts[story.key] ?? 0) : tellingCount(story.key)), seed: seed, band: .close, context: storyContext, rng: &rng)
            }
        }
        // A written case is heard once per career, and only with a new defendant, whose history it describes.
        if context.returning == nil && context.storySlot { pool += unheardStories }
        if let person = context.returning {
            let hasFelony = person.priors.contains { $0.ncClass.isFelony }
            let age = person.age(on: context.date)
            let sex = NameBank.gender(of: person.name)
            let fitting = pool.filter { template in
                template.occupations.isEmpty
                    && (template.requiredGenders["D"] ?? sex) == sex
                    && (!template.requiresFelonyPrior || hasFelony)
                    && template.forcedPriorOffenses.isEmpty
                    && Self.recordNeedsMet(template, priors: person.priors) && Self.storyFitsPerson(template, person: person, on: context.date)
                    && age >= template.ageRange.lowerBound - 3 && age <= template.ageRange.upperBound + 8
            }
            if !fitting.isEmpty { pool = Self.narrowedForReoffense(fitting, person: person, rng: &rng) }
        }

        if !context.allowMurder {
            let narrowed = pool.filter { !isMurder($0) }
            if !narrowed.isEmpty { pool = narrowed }
        }
        if let wanted = context.categories {
            let narrowed = pool.filter { wanted.contains($0.category) && $0.story == nil }
            if !narrowed.isEmpty { pool = narrowed }
        }
        // Serious felonies come up most; low-level cases still appear, but rarely.
        func weight(_ template: CaseTemplate) -> Double {
            if isMurder(template) { return 2 }
            switch LawLibrary.law(template.primaryLaw).ncClass {
            case .A?, .B1?, .B2?, .C?, .D?, .E?: return 5
            case .F?, .G?: return 3.5
            case .H?: return 2
            case .I?: return 1
            default: return 0.6
            }
        }
        // Rotate through the kinds of cases in proportion to their weight before any repeats.
        func uses(_ template: CaseTemplate) -> Int { useCounts[template.key] ?? 0 }
        func score(_ template: CaseTemplate) -> Double { Double(uses(template) + 1) / weight(template) }
        let lowest = pool.map(score).min() ?? 0
        var choices = pool.filter { score($0) <= lowest + 0.0001 }
        let notRecent = choices.filter { !context.recentTemplateKeys.contains($0.key) }
        if !notRecent.isEmpty { choices = notRecent }
        var template = rng.pick(choices)
        if isEmbezzlement(template) && rng.chance(0.65) {
            let alternatives = choices.filter { !isEmbezzlement($0) }
            if !alternatives.isEmpty { template = rng.pick(alternatives) }
        }
        template = StoryVariants.telling(of: template, heard: tellingCount(template.key))

        let roll = Double.random(in: 0..<1, using: &rng)
        // Some cases are clear one way or the other; about half sit on the line.
        let band: Band = roll < 0.32 ? .strong : (roll < 0.82 ? .close : .weak)

        // Never repeat an exact scenario (same template, set-up, headline, and details).
        var fallback: CourtCase?
        var unheard: CourtCase?
        for _ in 0..<60 {
            let candidate = build(template, seed: seed, band: band, context: context, rng: &rng)
            let fresh = !context.usedSignatures.contains(candidate.scenarioSignature ?? "")
            if fresh && (matches(candidate, band: band) || template.story != nil) { return candidate }
            if fresh && unheard == nil { unheard = candidate }
            if fallback == nil { fallback = candidate }
        }
        return unheard ?? fallback!
    }

    private static func matches(_ courtCase: CourtCase, band: Band) -> Bool {
        guard let primary = courtCase.charges.first else { return true }
        let s = Judgment.properStrength(courtCase)
        let floor = primary.lesserLawID == nil ? primary.threshold : primary.lesserThreshold
        switch band {
        case .strong: return s >= primary.threshold + 3
        case .close: return s >= min(floor, primary.threshold - 1) && s <= primary.threshold + 1
        case .weak: return s <= floor - 3
        }
    }

    // MARK: - Assembly

    static func build(_ t: CaseTemplate, seed: UInt64, band: Band, context: Context, rng: inout SeededRNG) -> CourtCase {
        let county = context.county
        let currentYear = Calendar.current.component(.year, from: context.date)

        var used = Set<String>()
        let castNames: [String] = [[county.districtAttorney, county.chiefPublicDefender, county.clerk, county.sheriff, county.policeChief],
                                   county.assistantDAs, county.assistantPDs, county.privateCounsel,
                                   county.detectives.map(\.name), county.officers.map(\.name), county.troopers].flatMap { $0 }
        for name in castNames {
            used.insert(name)
            used.insert(lastName(name))
        }

        // Defendant
        var defendant: Defendant
        if let person = context.returning {
            used.insert(person.name)
            used.insert(person.lastName)
            // A convicted officer doesn't keep the badge: a conviction from this court ends a law enforcement career.
            let lostBadge = CaseComplexity.isLawEnforcement(person.occupation) && !person.priors.isEmpty
                && !person.occupation.lowercased().hasPrefix("former") && !person.occupation.lowercased().contains("retired")
            // A student grows up: a "high school student" of twenty is in college or at work.
            let years = person.age(on: context.date)
            var occupationNow = lostBadge ? "Former " + person.occupation.lowercasedPhrase : person.occupation
            if occupationNow.lowercased().hasPrefix("high school"), years >= 19 {
                occupationNow = years <= 22 && person.styleRoll % 2 == 0 ? "College student" : ["Warehouse worker", "Retail associate", "Line cook", "Delivery driver"][person.styleRoll % 4]
            }
            defendant = Defendant(personID: person.id, name: person.name, age: person.age(on: context.date),
                                  occupation: occupationNow,
                                  background: person.background, priors: person.priors,
                                  probation: person.status == .probation ? person.probation : nil,
                                  history: person.appearances,
                                  postRelease: person.status == .incarcerated ? nil : person.postRelease,
                                  violations: person.violations)
        } else {
            // Now and then the person charged is someone the court already knows: a former witness, or a victim.
            let known = context.residentDefendant.flatMap { r in
                (t.requiredGenders["D"].map { NameBank.gender(of: r.name) == $0 } ?? true) && r.occupation == nil && !used.contains(r.name) ? r.name : nil
            }
            let drawn = NameBank.person(using: &rng, excluding: &used, gender: t.requiredGenders["D"], avoiding: context.reservedNames)
            let name = known ?? drawn
            if known != nil { used.insert(name); used.insert(lastName(name)) }
            // A defendant the story says has several DWIs has been driving long enough to have them.
            let storyNeeds = Self.recordNeeds(t)
            let storyFacts = Self.storyDefendantFacts(t)
            var age = storyFacts.age ?? max(rng.int(t.ageRange), storyNeeds.dwi >= 3 ? min(65, 20 + storyNeeds.dwi * 2) : 0)
            // A record starts at eighteen (juvenile court before that), so a defendant with a record the story names is at least nineteen.
            if storyFacts.age == nil, !t.forcedPriorOffenses.isEmpty || !storyNeeds.isNone { age = max(age, 19) }
            // A story that names the defendant's job needs a defendant old enough to hold it.
            if let job = storyFacts.occupation?.lowercased(), storyFacts.age == nil, t.occupations.isEmpty {
                if job.contains("bartender") { age = max(age, 21) }
                if job.contains("hygienist") { age = max(age, 23) }
                if ["teacher", "nurse", "pharmacist", "lawyer", "attorney", "engineer", "accountant", "manager", "dentist", "financial", "contractor", "paramedic", "pastor", "professor"].contains(where: job.contains) { age = max(age, 25) }
                if job.contains("rideshare") { age = max(age, 21) }
            }
            var occupation = t.occupations.isEmpty ? (storyFacts.occupation ?? NameBank.occupation(age: age, using: &rng)) : rng.pick(t.occupations)
            // A case set at the defendant's workplace has a defendant who works there.
            if t.occupations.isEmpty, t.story?.employer != nil, !DefendantProfile.isWork(occupation) || occupation.lowercased().contains("student") {
                occupation = rng.pick(NameBank.occupations.filter { DefendantProfile.isWork($0) && !$0.lowercased().contains("student") && !$0.lowercased().contains("retired") })
            }
            // Nobody under about fifty-eight is retired.
            if occupation.lowercased().hasPrefix("retired") && age < 58 { occupation = rng.pick(NameBank.occupations.filter { !$0.lowercased().hasPrefix("retired") }) }
            // A college student is young; an older defendant works for a living.
            if t.occupations.isEmpty, storyFacts.occupation == nil, age > 30, occupation.lowercased().contains("student") { occupation = rng.pick(NameBank.occupations.filter { !$0.lowercased().contains("student") }) }
            // A licensed hygienist has finished a program; a teenager hasn't.
            if t.occupations.isEmpty, storyFacts.occupation == nil, age < 23, occupation.lowercased().contains("hygienist") { occupation = rng.pick(NameBank.occupations.filter { !$0.lowercased().contains("hygienist") && !$0.lowercased().contains("student") }) }
            // A bartender has to be 21 in North Carolina.
            if t.occupations.isEmpty, storyFacts.occupation == nil, age < 21, occupation.lowercased().contains("bartender") { occupation = rng.pick(NameBank.occupations.filter { !$0.lowercased().contains("bartender") && !$0.lowercased().contains("student") }) }
            // A career that needs a degree or years of training isn't held at eighteen: someone that young works a job that fits their age.
            // Ride-share apps take drivers from 21, and a barber needs a license.
            if t.occupations.isEmpty && storyFacts.occupation == nil && (age < 21 && occupation.lowercased().contains("rideshare") || age < 19 && occupation.lowercased().contains("barber")) {
                occupation = rng.pick(NameBank.occupations.filter { !$0.lowercased().contains("rideshare") && !$0.lowercased().contains("barber") && !$0.lowercased().contains("software") && !$0.lowercased().contains("manager") && !$0.lowercased().contains("hygienist") && !$0.lowercased().contains("bartender") })
            }
            if t.occupations.isEmpty && storyFacts.occupation == nil && age < 25 {
                let training = ["software", "engineer", "account", "cpa", "teacher", "pharmac", "lawyer", "attorney", "architect", "physician", "doctor", "nurse practitioner",
                                "registered nurse", "financial advisor", "underwriter", "manager", "director", "executive", "pastor", "inspector", "sergeant", "foreman",
                                "contractor", "owner", "dentist", "paralegal", "therapist", "adjuster", "investigator", "administrator", "supervisor"]
                if training.contains(where: { occupation.lowercased().contains($0) }) {
                    occupation = rng.pick(NameBank.occupations.filter { job in
                        let l = job.lowercased()
                        return !training.contains(where: { l.contains($0) }) && !(age < 23 && l.contains("hygienist")) && !(age < 21 && (l.contains("bartender") || l.contains("rideshare"))) && !(age < 19 && l.contains("barber"))
                    })
                }
            }
            // Foremen, owners and managers have worked their way up: a defendant in such a job is at least twenty-five.
            if storyFacts.age == nil, ["foreman", "owner", "manager", "director", "supervisor", "sergeant"].contains(where: occupation.lowercased().contains) { age = max(age, 25) }
            // A story that needs a felony on the record isn't about a licensed nurse, hygienist or the like.
            if t.occupations.isEmpty, storyFacts.occupation == nil, storyNeeds.felony || !t.forcedPriorOffenses.isEmpty,
               let trade = StoryProfiler.trade(for: occupation), trade.lawEnforcement || trade.healthcare || trade.trust {
                occupation = rng.pick(NameBank.occupations.filter { StoryProfiler.trade(for: $0) == nil && !$0.lowercased().contains("software") && !$0.lowercased().contains("manager") && !$0.lowercased().contains("hygienist") && (age >= 21 || !$0.lowercased().contains("bartender") && !$0.lowercased().contains("rideshare")) })
            }
            // Written cases describe the defendant's record themselves; most say there is none. A serving officer
            // has none at all: a criminal record bars certification (12 NCAC 09B .0101).
            let officer = CaseComplexity.isLawEnforcement(occupation)
            // A written case whose text says the defendant has no record keeps it clean; any other defendant's record is drawn.
            // School staff and others a criminal record would keep from the job are drawn without one.
            let staffLower = occupation.lowercased()
            let recordBars = ["teacher", "coach", "school", "media coordinator", "counselor", "principal", "librarian", "day care", "daycare"].contains { staffLower.contains($0) }
            var priors = officer || recordBars || Self.storyClaimsCleanRecord(t) ? [] : randomPriors(age: age, year: currentYear, county: county, rng: &rng)
            for entry in t.forcedPriorOffenses where !officer {
                // "Offense@N" pins the conviction to about N years ago; otherwise any year since the defendant turned 17 (at most 20 back).
                let parts = entry.components(separatedBy: "@")
                let name = parts[0]
                guard let seed = GenericPools.priorSeeds.first(where: { $0.offense == name }) else { continue }
                let earliest = currentYear - max(1, min(age - 18, 20))
                let year: Int
                if parts.count > 1, let yearsAgo = Int(parts[1].trimmingCharacters(in: .whitespaces)) {
                    year = max(currentYear - max(1, age - 18), currentYear - max(1, yearsAgo))
                } else {
                    year = rng.int(earliest...(currentYear - 1))
                }
                priors.append(PriorConviction(offense: seed.offense, ncClass: seed.ncClass,
                                              year: year,
                                              county: rng.chance(0.6) ? county.name : rng.pick(GenericPools.otherCounties),
                                              sentence: rng.pick(seed.sentences)))
            }
            // The record the story gives itself: the DWIs it counts, the felony it names, any record it mentions.
            if !officer && !storyNeeds.isNone {
                let earliest = currentYear - max(1, min(age - 18, 20))
                var dwiCount = priors.filter { $0.offense == "Driving While Impaired" }.count
                var step = 0
                while dwiCount < storyNeeds.dwi, let seed = GenericPools.priorSeeds.first(where: { $0.offense == "Driving While Impaired" }) {
                    let span = max(1, (currentYear - 1) - earliest)
                    priors.append(PriorConviction(offense: seed.offense, ncClass: seed.ncClass, year: earliest + (step * 3) % (span + 1),
                                                  county: rng.chance(0.6) ? county.name : rng.pick(GenericPools.otherCounties),
                                                  sentence: rng.pick(seed.sentences)))
                    dwiCount += 1; step += 1
                }
                if storyNeeds.felony && !priors.contains(where: { $0.ncClass.isFelony }), let seed = GenericPools.priorSeeds.first(where: { $0.offense == "Felony Larceny" }) {
                    priors.append(PriorConviction(offense: seed.offense, ncClass: seed.ncClass, year: rng.int(earliest...(currentYear - 1)),
                                                  county: rng.pick(GenericPools.otherCounties), sentence: rng.pick(seed.sentences)))
                }
                if storyNeeds.anyPrior && priors.isEmpty, let seed = GenericPools.priorSeeds.first(where: { $0.offense == "Misdemeanor Larceny" }) {
                    priors.append(PriorConviction(offense: seed.offense, ncClass: seed.ncClass, year: rng.int(earliest...(currentYear - 1)),
                                                  county: rng.pick(GenericPools.otherCounties), sentence: rng.pick(seed.sentences)))
                }
            }
            priors.sort { $0.year < $1.year }
            if t.requiresFelonyPrior && !officer && !priors.contains(where: { $0.ncClass.isFelony }) {
                priors.insert(PriorConviction(offense: "Possession of Stolen Goods", ncClass: .H, year: max(currentYear - max(1, age - 18), currentYear - 12),
                                              county: rng.pick(GenericPools.otherCounties),
                                              sentence: "6–17 months active"), at: 0)
            }
            // A written case's defendant gets the background the story gives, or a plain one; a random life story
            // could contradict what the case says (military service, a divorce, a layoff, a prison GED).
            let backgroundLine = t.story.map { story in
                story.background ?? Variety.pick(["Grew up in {HOOD}.", "Has lived in {HOOD} for most of the last decade.",
                                              "Raised in {HOOD}.", "Moved to {HOOD} as a teenager and stayed.", "Born and raised in {HOOD}.", "Has called {HOOD} home since childhood.", "Moved to {HOOD} for work and has stayed ever since.", "Has spent nearly all of adult life in {HOOD}.", "Settled in {HOOD} in early adulthood after growing up in a neighboring county.", "Has lived in {HOOD} on and off for years.", "Came to {HOOD} as a child and finished school there."], rng: &rng)
            } ?? BackgroundLines.pick(age: age, occupation: occupation, used: context.usedBackgrounds, towns: county.towns, rng: &rng)
            let background = TextFiller(values: ["HOOD": rng.pick(county.towns)])(backgroundLine)
            // An age set after the job was drawn (a record needs adulthood) still has to fit the job.
            if t.occupations.isEmpty, storyFacts.occupation == nil,
               (occupation.lowercased().contains("high school") && age >= 19) || NameBank.minimumAge(for: occupation) > age {
                occupation = NameBank.occupation(age: age, using: &rng)
            }
            defendant = Defendant(personID: UUID(), name: name, age: age, occupation: occupation.capitalizedFirst,
                                  background: background, priors: priors, probation: nil, history: [])
        }

        // A follow-up case can involve the same victim, if the story allows that person.
        // (A follow-up keeps the earlier victim whatever sex the template's own draw would have asked for; the pronouns follow the victim.)
        let sameVictim = context.victimOverride.flatMap { name in
            t.key.hasPrefix("story.followup.") || (t.requiredGenders["V"].map { $0 == NameBank.gender(of: name) } ?? true) ? name : nil
        }
        let knownNames = Set(context.residents.map(\.name)).union(context.reservedNames)
        // A couple written as a couple is a man and a woman nearly every time; the story leaves the sexes open only so each telling can swap them.
        var victimSex = t.requiredGenders["V"]
        if victimSex == nil, KinshipGender.isRomanticPair(t), rng.chance(0.95) {
            let defendantSex = t.requiredGenders["D"] ?? NameBank.gender(of: defendant.name)
            victimSex = defendantSex == .male ? .female : .male
        }
        var drawnVictim = NameBank.person(using: &rng, excluding: &used, gender: victimSex, avoiding: knownNames)
        // A family member who shares the surname never also shares the first name: that is one person's name twice.
        var redraws = 0
        while t.story?.sameSurname == true, (drawnVictim.split(separator: " ").first.map(String.init) ?? "") == (defendant.name.split(separator: " ").first.map(String.init) ?? ""), redraws < 8 {
            drawnVictim = NameBank.person(using: &rng, excluding: &used, gender: victimSex, avoiding: knownNames); redraws += 1
        }
        // A parent, child, or sibling the story says shares the family name has the defendant's last name.
        let familyVictim = t.story?.sameSurname == true
            ? String(drawnVictim.split(separator: " ").first ?? "") + " " + defendant.lastName : drawnVictim
        // A story whose victim is a business, church, or school ("{V}, a bakery") gets that kind of name, not a person's.
        let storyAllText = t.story == nil ? "" : (t.summaries + [t.specification] + (t.prosecutionWitnesses + t.defenseWitnesses).flatMap { $0.exam.flatMap { $0.questions + $0.answers } }).joined(separator: " ")
        let orgPattern = "\\{V\\}, an? (small |local )?(bakery|bar|restaurant|hotel|motel|school district|school|pharmacy|company|bank|credit union|store|hardware store|church|laundromat|farm supply store|tire shop|jewelry store|diner|cafe|market|dealership|salon|gym|clinic|warehouse|bodega)(?=[,.;:]| (with|had|was|is|that|which|on|in|at|where|has|whose|owned|located|and|after|during|for|found|lost)\\b)"
        let victimIsOrganization = t.hasVictim && sameVictim == nil && !storyAllText.isEmpty
            && storyAllText.regexRange(of: orgPattern, options: .regularExpression) != nil
            && !storyAllText.contains("{V.") && !storyAllText.contains("{VL}") && !storyAllText.contains("{VF}")
        let organizationName = victimIsOrganization
            ? NameBank.organization(church: storyAllText.contains("{V}, a church"), using: &rng, excluding: &used) : nil
        let victimName = t.hasVictim ? (organizationName ?? sameVictim ?? familyVictim) : nil
        var drawnAlternate = NameBank.person(using: &rng, excluding: &used, gender: t.requiredGenders["ALT"], avoiding: knownNames)
        // A relative who shares the defendant's family name never shares the defendant's first name too.
        var altTries = 0
        while t.story?.altSameSurname == true, altTries < 25,
              drawnAlternate.split(separator: " ").first == defendant.name.split(separator: " ").first
                || drawnAlternate.split(separator: " ").first == drawnVictim.split(separator: " ").first {
            drawnAlternate = NameBank.person(using: &rng, excluding: &used, gender: t.requiredGenders["ALT"], avoiding: knownNames)
            altTries += 1
        }
        let alternate = t.story?.altSameSurname == true
            ? String(drawnAlternate.split(separator: " ").first ?? "") + " " + defendant.lastName : drawnAlternate
        let setting = CaseSetting.of(category: t.category, key: t.key)
        // Highway crashes and impaired driving are worked by the Highway Patrol.
        let trooperName = rng.pick(county.troopers)
        // A written case worked by deputies gets the Sheriff's Office, not the city police or the Patrol.
        let storyText = (t.story == nil ? [] : t.summaries + (t.prosecutionWitnesses + t.defenseWitnesses).map(\.role)).joined(separator: " ").lowercased()
        let sheriffs = storyText.contains("deput") || storyText.contains("sheriff")
        let sheriffDetectives = county.detectives.filter { $0.agency.contains("Sheriff") }
        let sheriffOfficers = county.officers.filter { $0.agency.contains("Sheriff") }
        var detective = setting == .road && !sheriffs
            ? CastMember(name: trooperName, title: ["Trooper", "Master Trooper", "Sergeant", "Trooper First Class", "First Sergeant", "Lieutenant"][Int(SeededRNG.stableHash(trooperName) % 6)], agency: "N.C. State Highway Patrol")
            : rng.pick(sheriffs && !sheriffDetectives.isEmpty ? sheriffDetectives : county.detectives)
        var officer = setting == .road && !sheriffs && rng.chance(0.5)
            ? CastMember(name: NameBank.person(using: &rng, excluding: &used, avoiding: context.reservedNames), title: "Trooper", agency: "N.C. State Highway Patrol")
            : rng.pick(sheriffs && !sheriffOfficers.isEmpty ? sheriffOfficers : county.officers)
        // The day it happened, fixed once so every report, witness, and exhibit agrees.
        // A written case's file can run long past the incident (a cold case solved years later), so the incident
        // sits far enough back that every entry in it still comes before trial.
        let lastEntry = t.story?.timeline.map(\.0).max() ?? 0
        let minDays = max(150, lastEntry + 45)
        // A speedy-trial motion needs a case that has actually waited a long time.
        let speedySeed: MotionSeed? = t.story == nil && context.incidentDaysAgo == nil && rng.chance(0.07) ? rng.pick(GenericPools.speedyTrialSeeds) : nil
        let daysBack = context.incidentDaysAgo.map { max(1, $0) } ?? (speedySeed != nil ? rng.int(560...900) : rng.int(150...330) + (minDays - 150))
        var incident = Calendar.current.date(byAdding: .day, value: -daysBack, to: context.date) ?? context.date
        if context.incidentDaysAgo == nil, let pinned = (t.story?.when ?? Self.inferredSeason(t))?.incident(before: context.date, minDays: minDays, using: &rng) { incident = pinned }
        // A story that names the day of the week for its date ("On Friday, {DATE}") or says it was on a weekend happens on one.
        do {
            let text = t.summaries.joined(separator: " ")
            let cal = Calendar.current
            let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
            var wanted: Set<Int>? = nil
            for (i, name) in names.enumerated() where text.contains("\(name), {DATE}") { wanted = [i + 1] }
            if wanted == nil, text.contains("on a weekend") || text.contains("over the weekend") { wanted = [1, 7] }
            if let wanted {
                for back in 0..<7 {
                    if let day = cal.date(byAdding: .day, value: -back, to: incident), wanted.contains(cal.component(.weekday, from: day)) { incident = day; break }
                }
            }
        }
        let prosecutor = rng.pick(county.assistantDAs)
        let usePublicDefender = rng.chance(0.6)
        let stillDefending: ([String]) -> [String] = { list in let kept = list.filter { !context.departedCounsel.contains($0) }; return kept.isEmpty ? list : kept }
        let defenseLawyer = usePublicDefender ? rng.pick(stillDefending(county.assistantPDs)) : rng.pick(stillDefending(county.privateCounsel))

        // The town comes first, and the street is one of that town's.
        // Towns going through a hard stretch (layoffs, a building boom) see more of the cases that come with it.
        let weights = county.towns.map { Gazetteer.living.weight(town: $0, category: t.category.rawValue, on: context.date) }
        var roll = Double(rng.int(0...999)) / 1000 * weights.reduce(0, +)
        var hood = county.towns.last ?? county.seat
        for (town, w) in zip(county.towns, weights) {
            if roll < w { hood = town; break }
            roll -= w
        }
        let street = Gazetteer.street(in: hood, rng: &rng)
        // Nobody is in prison on an old sentence on the day of a new crime: every active prior ended before the year it happened.
        if context.returning == nil && !CaseComplexity.isLawEnforcement(defendant.occupation) {
            let crimeYear = Calendar.current.component(.year, from: incident)
            Self.releaseBeforeArrest(&defendant.priors, byYear: crimeYear, earliest: max(currentYear - defendant.age + 18, crimeYear - max(1, min(defendant.age - 18, 20))), rng: &rng)
        }
        // Someone working in a licensed, trusted trade has no felony on the sheet: the board would not have licensed or kept them.
        if context.returning == nil, !recordNeeds(t).felony, DefendantProfile.isWork(defendant.occupation),
           let trade = StoryProfiler.trade(for: defendant.occupation), trade.lawEnforcement || trade.healthcare || trade.trust || trade.title == "professional driver" || trade.title == "security guard" {
            let forced = Set(t.forcedPriorOffenses.map { $0.components(separatedBy: "@")[0] })
            let drives = trade.title == "professional driver" || trade.title == "security guard"
            let withoutFelonies = defendant.priors.filter { (!$0.ncClass.isFelony && !(drives && ($0.offense == "Driving While Impaired" || $0.offense.hasPrefix("PWISD") || $0.offense.contains("Assault")))) || forced.contains($0.offense) }
            if recordNeedsMet(t, priors: withoutFelonies) { defendant.priors = withoutFelonies }
        }
        do { // The same conviction (offense, year, county) is on a sheet once.
            var seenPriors = Set<String>()
            let keepDWIs = recordNeeds(t).dwi > 0
            for k in defendant.priors.indices {
                let p = defendant.priors[k]
                if keepDWIs, p.offense == "Driving While Impaired", seenPriors.contains("\(p.offense)|\(p.year)|\(p.county)|\(p.sentence)") {
                    // Counted DWIs stay counted: a repeat on the same day in the same county becomes a different county's.
                    defendant.priors[k].county = GenericPools.otherCounties.first { c in !seenPriors.contains("\(p.offense)|\(p.year)|\(c)|\(p.sentence)") } ?? p.county
                }
                let q = defendant.priors[k]
                seenPriors.insert("\(q.offense)|\(q.year)|\(q.county)|\(q.sentence)")
            }
            seenPriors.removeAll()
            defendant.priors = defendant.priors.filter { (keepDWIs && $0.offense == "Driving While Impaired") || seenPriors.insert("\($0.offense)|\($0.year)").inserted }
        }
        var values: [String: String] = [
            "D": defendant.name,
            "DL": defendant.lastName,
            // First names, for the people who'd use them: family, friends, a partner.
            "DF": String(defendant.name.split(separator: " ").first ?? ""),
            "DA": "\(defendant.age)",
            "DO": defendant.occupation.lowercasedPhrase,
            "DET": detective.display,
            "OFF": officer.display,
            "TROOPER": setting == .road ? detective.display : "Trooper \(trooperName)",
            "ALT": alternate,
            "PROS": prosecutor,
            "DEF": defenseLawyer,
            "ELECTEDDA": county.districtAttorney,
            "SHERIFF": county.sheriff,
            "JUDGE": lastName(context.judgeName),
            "STREET": street,
            "TIME": storyTime(t) ?? rng.pick(NameBank.times),
            "DATE": CaseDates.day(incident),
            "HOOD": hood,
            "CITY": county.seat,
            "V": victimName ?? "the complainant",
            "VL": victimName.map(lastName) ?? "the complainant",
            "VF": victimName.map { String($0.split(separator: " ").first ?? "") } ?? "the complainant",
            // A follow-up case names the earlier one in this court.
            "PRIOR": context.priorOffense?.lowercasedPhrase ?? "a prior offense",
            "PRIORDATE": context.priorDate.map { $0.formatted(.dateTime.month(.wide).year()) } ?? "an earlier term"
        ]
        for key in t.extras.keys.sorted() {
            // A place that has closed in this career doesn't host new cases, when there's another choice.
            if let options = t.extras[key] {
                let open = options.filter { Gazetteer.living.closed[$0] == nil }
                values[key] = rng.pick(open.isEmpty ? options : open)
            }
        }
        // A case set at a place on the county map happens in that place's town, on its street.
        // Where it happened comes first (the bar, the store, the pharmacy), not a company or a church that's only mentioned.
        let sites = ["BAR", "CLUB", "SHOP", "STORE", "STORE2", "PHARM", "LOT", "FAC", "PAWN", "REST", "GYM", "SPA", "BANK", "GROCER",
                     "COMPLEX", "BIZ", "SCHOOL", "CHURCH", "POST", "CH"]
        if let known = sites.filter({ t.extras[$0] != nil }).compactMap({ values[$0].flatMap(Gazetteer.place(named:)) }).first {
            values["HOOD"] = known.town
            values["STREET"] = known.street
        }
        // City police work inside the city; anywhere else in the county, it's the Sheriff's Office.
        let storyLower = storyAllText.lowercased()
        let storySaysDeputies = (storyLower.contains("deputy") || storyLower.contains("deputies") || storyLower.contains("sheriff"))
            && !storyLower.contains("police")
        if (values["HOOD"] ?? hood) != county.seat || storySaysDeputies {
            if detective.agency.contains("Police"), !sheriffDetectives.isEmpty {
                detective = rng.pick(sheriffDetectives)
                values["DET"] = detective.display
            }
            if officer.agency.contains("Police"), !sheriffOfficers.isEmpty {
                officer = rng.pick(sheriffOfficers)
                values["OFF"] = officer.display
            }
        }
        // Real places in the case's own town for {PLACE.BAR}, {PLACE.GASSTATION} and the rest.
        values.merge(Gazetteer.tokens(town: values["HOOD"] ?? hood, rng: &rng)) { a, _ in a }
        values.merge(NameBank.gender(of: defendant.name).tokens(for: "D")) { a, _ in a }
        values.merge(NameBank.gender(of: victimName ?? "").tokens(for: "V")) { a, _ in a }
        values.merge(NameBank.gender(of: alternate).tokens(for: "ALT")) { a, _ in a }
        // The case's officers and detectives get pronouns too: {OFF.him}, {DET.he}, {TROOPER.his}.
        for key in ["OFF", "DET", "TROOPER"] {
            guard let display = values[key] else { continue }
            let titles: Set<String> = ["Deputy", "Investigator", "Detective", "Trooper", "Officer", "Sgt.", "Sergeant", "Lt.", "Lieutenant", "Cpl.", "Corporal", "Capt.", "Captain", "Sheriff", "Agent"]
            let first = display.components(separatedBy: " ").drop { titles.contains($0) }.joined(separator: " ")
            values.merge(NameBank.gender(of: first).tokens(for: key)) { a, _ in a }
        }
        let fill = TextFiller(values: values)

        // Charges. A written case is the same story every time, but how much proof it takes varies, so some
        // stories are strong for the State and some are thin, and the motion to dismiss is a real decision.
        // A mix: about 4 in 10 are clearly proven, 4 in 10 are hard calls, and 2 in 10 are clearly too thin to convict.
        // (A lower threshold is a stronger case for the State; the hidden truth follows the strength.)
        let shift = t.story != nil ? rng.pick([-4, -3, -3, -2, 0, 0, 0, 1, 3, 4]) : 0
        let primaryThreshold = max(1, t.threshold + shift)
        // Stalking after a stalking conviction is a felony (G.S. 14-277.3A(d)); the plain offense is its lesser.
        let repeatStalker = t.primaryLaw == "stalking" && (context.priorOffense?.lowercased().contains("stalking") ?? false)
        // The summary the player will read, chosen now so every extra count can be checked against it.
        let summaryIndex = rng.int(0...(t.summaries.count - 1))
        let filledFacts = fill(t.summaries[summaryIndex]) + " " + fill(t.specification)
        var charges = [Charge(count: 1, lawID: repeatStalker ? "stalkingFelony" : t.primaryLaw, lesserLawID: repeatStalker ? "stalking" : t.lesserLaw,
                              specification: fill(t.specification), threshold: primaryThreshold,
                              lesserThreshold: max(1, t.lesserThreshold + shift))]
        // The same offense may be charged once for each victim, so only an identical count is skipped.
        for extra in t.secondary where !charges.contains(where: { $0.lawID == extra.lawID && $0.specification == fill(extra.specification) }) && rng.chance(extra.chance)
            && (t.story != nil || CompanionCharges.supports(extra.lawID, primary: t.primaryLaw, text: filledFacts, hasVictim: t.hasVictim)) {
            let threshold = extra.threshold == 0 ? primaryThreshold : max(1, extra.threshold + shift)
            charges.append(Charge(count: charges.count + 1, lawID: extra.lawID, lesserLawID: nil,
                                  specification: fill(extra.specification), threshold: threshold,
                                  lesserThreshold: threshold))
        }
        // Extra counts the facts support
        let addOns = CaseComplexity.pickAddOns(for: t, hasFelonyPrior: defendant.priors.contains { $0.ncClass.isFelony },
                                               existing: Set(charges.map(\.lawID)),
                                               lawEnforcement: CaseComplexity.isLawEnforcement(defendant.occupation),
                                               filledFacts: filledFacts, rng: &rng).filter { _ in t.story == nil }

        // Sometimes the State indicts a whole series of incidents: a big case with 7 to 9 counts.
        var seriesCount = 0
        var seriesVictims: [(index: Int, name: String, when: String)] = []
        let seriesCategories: Set<LawCategory> = [.property, .drugs, .whiteCollar, .cyber]
        if t.story == nil && seriesCategories.contains(t.category) && rng.chance(0.22) {
            let target = rng.int(7...9)
            let extraIncidents = max(2, target - charges.count - addOns.count)
            seriesCount = extraIncidents + 1
            charges[0].specification += " (Incident 1 of \(seriesCount).)"
            var day = incident
            let separateVictims = t.hasVictim && organizationName == nil && sameVictim == nil
            for index in 2...seriesCount {
                day = Calendar.current.date(byAdding: .day, value: rng.int(9...40), to: day) ?? day
                let when = day.formatted(.dateTime.month(.wide).day().year())
                let threshold = max(3, t.threshold + rng.int(-1...1))
                let lesserThreshold = max(3, t.lesserThreshold + rng.int(-1...1))
                // Each incident is its own offense on its own date, and a burglary or theft series has its own victim.
                var incidentValues = values
                incidentValues["DATE"] = CaseDates.day(day)
                if separateVictims {
                    let other = NameBank.person(using: &rng, excluding: &used, gender: t.requiredGenders["V"], avoiding: knownNames)
                    incidentValues["V"] = other
                    incidentValues["VL"] = lastName(other)
                    incidentValues["VF"] = String(other.split(separator: " ").first ?? "")
                    for (key, value) in NameBank.gender(of: other).tokens(for: "V") { incidentValues[key] = value }
                    seriesVictims.append((index: index, name: other, when: when))
                }
                var text = TextFiller(values: incidentValues)(t.specification)
                if !t.specification.contains("{DATE}") {
                    text = (text.hasSuffix(".") ? String(text.dropLast()) : text) + ", on or about \(when)."
                }
                charges.append(Charge(count: charges.count + 1, lawID: t.primaryLaw, lesserLawID: t.lesserLaw,
                                      specification: text + " (Incident \(index) of \(seriesCount).)",
                                      threshold: threshold, lesserThreshold: lesserThreshold))
            }
        }
        for addOn in addOns {
            let threshold = max(3, t.threshold + addOn.thresholdDelta)
            charges.append(Charge(count: charges.count + 1, lawID: addOn.lawID, lesserLawID: nil,
                                  specification: fill(addOn.specification), threshold: threshold, lesserThreshold: threshold))
        }
        // Nearly every indictment has a second count: about one case in twenty is a single charge.
        if charges.count == 1, !rng.chance(0.015),
           let companion = CompanionCharges.pick(for: charges[0].lawID, category: t.category, hasVictim: t.hasVictim,
                                                 text: filledFacts, felon: defendant.priors.contains { $0.ncClass.isFelony } && !CaseComplexity.isLawEnforcement(defendant.occupation), variety: rng.int(0...999)),
           companion.lawID != charges[0].lawID {
            let threshold = max(1, primaryThreshold + companion.delta)
            charges.append(Charge(count: 2, lawID: companion.lawID, lesserLawID: nil, specification: fill(companion.specification),
                                  threshold: threshold, lesserThreshold: threshold))
        }
        // Where the story supports no second count, one is written into the case: the count, the sentence that states it, and an exhibit.
        var grounded: GroundedCharges.Pick? = nil
        if charges.count == 1, rng.chance(0.95),
           let extra = GroundedCharges.pick(law: charges[0].lawID, category: t.category, hasVictim: t.hasVictim, victimDies: t.victimDies, text: filledFacts, rng: &rng) {
            grounded = extra
            let threshold = max(1, primaryThreshold + extra.delta)
            charges.append(Charge(count: 2, lawID: extra.lawID, lesserLawID: nil, specification: fill(extra.specification), threshold: threshold, lesserThreshold: threshold))
        }
        // Every act the case says the defendant committed in front of the police is charged.
        for extra in PoliceCharges.extras(text: filledFacts, existing: Set(charges.map(\.lawID))) {
            let threshold = max(1, primaryThreshold + extra.delta)
            charges.append(Charge(count: charges.count + 1, lawID: extra.lawID, lesserLawID: nil, specification: fill(extra.specification),
                                  threshold: threshold, lesserThreshold: threshold))
        }
        let isFelonyCase = charges.contains { $0.law.ncClass?.isFelony ?? false }
        let court: CourtKind = isFelonyCase ? .felony : .misdemeanorAppeal

        // Evidence
        let prosecutionCount = t.story != nil ? t.prosecutionEvidence.count : min(t.prosecutionEvidence.count, band == .weak ? rng.int(2...3) : (band == .strong ? rng.int(4...5) : rng.int(3...4)))
        let defenseCount = t.story != nil ? t.defenseEvidence.count : min(t.defenseEvidence.count, band == .weak ? rng.int(2...3) : (band == .strong ? rng.int(0...1) : 2))
        var prosecutionSeeds = rng.pick(t.prosecutionEvidence, count: prosecutionCount) + addOns.map(\.evidence) + (grounded.map { [$0.evidence] } ?? [])
        var defenseSeeds = rng.pick(t.defenseEvidence, count: defenseCount)
        if seriesCount > 0 {
            prosecutionSeeds.append(EvidenceSeed(.document, 2, "Pattern Chart",
                                                 "A chart the lead investigator prepared, linking \(seriesCount) separate incidents to {DL} by date, method, and location\(seriesVictims.isEmpty ? "" : "; the other victims include " + seriesVictims.prefix(4).map(\.name).joined(separator: ", ")). Some links are stronger than others."))
            defenseSeeds.append(EvidenceSeed(.document, 2, "Gaps in the Pattern",
                                             "For several of the \(seriesCount) incidents, the State has no witness, no video, and no physical evidence tying {DL} to that date."))
        }
        if band == .close && t.story == nil {
            // A case on the line pulls both ways: something real for each side.
            for complication in CaseComplexity.pickComplications(for: t, filledFacts: filledFacts, rng: &rng) {
                if complication.side == .prosecution { prosecutionSeeds.append(complication.evidence) } else { defenseSeeds.append(complication.evidence) }
            }
        }

        var evidence: [Evidence] = []
        var searchable: [(UUID, EvidenceKind, SearchPlace)] = []
        var statements: [UUID] = []
        for (index, item) in prosecutionSeeds.enumerated() {
            let exhibit = Evidence(exhibit: "State's Exhibit \(index + 1)", title: fill(item.title), detail: fill(item.detail),
                                   side: .prosecution, kind: item.kind, weight: item.weight)
            evidence.append(exhibit)
            switch item.acquisition {
            case .search: searchable.append((exhibit.id, item.kind, SearchPlace.infer(exhibit.title + " " + exhibit.detail, kind: item.kind)))
            case .statement: statements.append(exhibit.id)
            case .none: break
            }
        }
        for (index, item) in defenseSeeds.enumerated() {
            evidence.append(Evidence(exhibit: "Defendant's Exhibit \(index + 1)", title: fill(item.title),
                                     detail: fill(item.detail), side: .defense, kind: item.kind, weight: item.weight))
        }

        // Witnesses
        let regulars = Gazetteer.regulars(for: county)
        var witnesses: [Witness] = []
        if t.story != nil {
            // A written case calls every witness, in order, exactly as written.
            // A business, church, or school can't take the stand under its own name: its owner or head is a person.
            let victimSeed = organizationName == nil ? victimWitnessIndex(in: t) : nil
            for (index, rawWritten) in t.prosecutionWitnesses.enumerated() {
                let written = organizationName != nil && rawWritten.name == "{V}"
                    ? WitnessSeed(name: nil, role: rawWritten.role, direct: rawWritten.direct, cross: rawWritten.cross, weight: rawWritten.weight, lay: rawWritten.lay, exam: rawWritten.exam)
                    : rawWritten
                // The witness the story's own words name as the victim ("teller {V}", "{V}'s boat") is the victim.
                let item = index == victimSeed
                    ? WitnessSeed(name: "{V}", role: written.role, direct: written.direct, cross: written.cross, weight: written.weight, lay: written.lay, exam: written.exam)
                    : written
                witnesses.append(makeWitness(item, side: .prosecution, fill: fill, rng: &rng, used: &used, impeach: false, regulars: regulars, residents: context.residents, hood: values["HOOD"] ?? hood, reserved: context.reservedNames))
            }
            for item in t.defenseWitnesses {
                witnesses.append(makeWitness(item, side: .defense, fill: fill, rng: &rng, used: &used, impeach: false, regulars: regulars, residents: context.residents, hood: values["HOOD"] ?? hood, reserved: context.reservedNames))
            }
        }
        let prosecutionWitnessCount = t.story != nil ? 0 : min(t.prosecutionWitnesses.count, rng.int(1...2))
        for item in rng.pick(t.prosecutionWitnesses, count: prosecutionWitnessCount) {
            witnesses.append(makeWitness(item, side: .prosecution, fill: fill, rng: &rng, used: &used, regulars: regulars,
                                         residents: context.residents, hood: values["HOOD"] ?? hood, reserved: context.reservedNames))
        }
        // The other victims in a series are part of the case: two or three of them take the stand.
        for victim in seriesVictims.prefix(rng.int(2...3)) {
            let seed = WitnessSeed(name: victim.name, role: "Victim, Incident \(victim.index)",
                                   direct: ["\"The incident I'm here about happened on \(victim.when), and I reported it to the sheriff's office as soon as I discovered it.\"",
                                            "\"Things were taken or damaged that I had worked hard for, and I have had to replace some of them out of my own pocket.\"",
                                            "\"I had never met the defendant before the deputy told me who had been charged.\""],
                                   cross: ["\"I didn't see who did it. I can only tell the court what I found afterward.\"",
                                           "\"I learned the name of the person charged from the deputies, not from anything I saw myself.\""],
                                   weight: 2, lay: true)
            witnesses.append(makeWitness(seed, side: .prosecution, fill: fill, rng: &rng, used: &used, regulars: regulars,
                                         residents: context.residents, hood: values["HOOD"] ?? hood, reserved: context.reservedNames))
        }
        if t.story == nil && !t.defenseWitnesses.isEmpty && (band != .strong || rng.chance(0.3)) {
            witnesses.append(makeWitness(rng.pick(t.defenseWitnesses), side: .defense, fill: fill, rng: &rng, used: &used, regulars: regulars,
                                         residents: context.residents, hood: values["HOOD"] ?? hood, reserved: context.reservedNames))
        }

        // The investigation file and fact sheet come first: every generated witness reads from them.
        var profiledDefendant = defendant
        let deathLaws: Set<String> = ["murder1", "murder2", "volManslaughter", "invManslaughter", "felonyDBV", "misdDBV", "deathByDistribution"]
        var written: [String] = t.summaries
        if let g = grounded { written.append(fill(g.fact)) }
        written += t.prosecutionEvidence.map(\.detail)
        written += t.defenseEvidence.map(\.detail)
        for seed in t.prosecutionWitnesses + t.defenseWitnesses {
            written += seed.direct
            written += seed.cross
            for line in seed.exam { written += line.answers }
        }
        written += t.prosecutionTheory
        written += t.defenseTheory
        written += t.mitigating
        written += t.victimImpacts
        written.append(t.specification)
        written += t.secondary.map(\.specification)
        let writtenText = written.joined(separator: " ")
        var voice: [String] = t.allocutions
        for line in t.story?.defendantExam ?? [] { voice += line.answers }
        let defendantVoice = voice.joined(separator: " ")
        let familyFacts = FamilyFacts.from(caseText: writtenText, defendantVoice: defendantVoice, victimDied: t.victimDies)
        let profileYear = min(currentYear, Calendar.current.component(.year, from: incident))
        if let person = context.returning, let stored = person.profile {
            profiledDefendant.profile = DefendantProfiles.continued(stored, person: person, family: familyFacts, on: min(context.date, incident))
            profiledDefendant.profileVersion = person.profileVersion ?? 0
        } else {
            // The profile is as of the arrest, not of the later day the case is heard: nobody has a job "since 2027" in December 2026,
            // or has served a term "until 2027" before that year has come.
            var profileSubject = defendant
            profileSubject.age = max(16, defendant.age - (currentYear - profileYear))
            let archetype = StoryProfiler.archetype(category: t.category, lawID: t.primaryLaw, occupation: defendant.occupation, priors: defendant.priors)
            let resume: DefendantProfiles.ResumeStyle = switch archetype {
            case .careerCriminal: .career
            case .professional, .whiteCollar: .steady
            case .firstOffender: .short
            case .ordinary: .standard
            }
            profiledDefendant.profile = DefendantProfiles.make(for: profileSubject, county: county, year: profileYear, family: familyFacts, resume: resume)
        }
        // The workplace and school the story names are the ones on the profile.
        if var profile = profiledDefendant.profile, let story = t.story {
            if let place = story.employer.map({ fill($0) }) {
                if context.returning != nil && !profile.jobs.contains(where: { $0.current && $0.employer == place }) || !profile.jobs.contains(where: { $0.current && $0.title != "Unemployed" }) {
                    if context.returning == nil && !DefendantProfile.isWork(defendant.occupation) {
                        // Out of work now: the place the story names is where they worked until recently.
                        let end = profileYear
                        let at = profile.jobs.first?.title == "Unemployed" ? 1 : 0
                        profile.jobs.insert(Job(title: "Employee", employer: place, years: "\(max(end - 1, currentYear - defendant.age + 18))–\(end)", current: false), at: min(at, profile.jobs.count))
                    } else {
                    // A returning defendant who has since found work there.
                    for i in profile.jobs.indices where profile.jobs[i].current { profile.jobs[i].current = false; profile.jobs[i].years = profile.jobs[i].years.replacingOccurrences(of: "present", with: "\(profileYear)") }
                    let lowerPlace = place.lowercased()
                    let newTitle = lowerPlace.contains("warehouse") || lowerPlace.contains("distribution") || lowerPlace.contains("freight") ? "Warehouse worker"
                        : lowerPlace.contains("diner") || lowerPlace.contains("restaurant") || lowerPlace.contains("grill") || lowerPlace.contains("tavern") ? "Server" : "Employee"
                    profile.jobs.insert(Job(title: newTitle, employer: place, years: "\(profileYear)–present", current: true), at: 0)
                    if profile.income.lowercased().contains("no reported") { profile.income = "Reported income about $26,000 a year." }
                    if context.returning != nil, newTitle != "Employee" { profiledDefendant.occupation = newTitle }
                    }
                }
                // The main job, not a weekend side job that started later.
                let side = { (j: Job) in j.title.hasPrefix("weekend ") || j.title.hasPrefix("part-time ") }
                if let i = profile.jobs.firstIndex(where: { $0.current && $0.title != "Unemployed" && !side($0) })
                    ?? profile.jobs.firstIndex(where: { $0.current && $0.title != "Unemployed" }) {
                    profile.jobs[i].employer = place
                    if story.employmentEnded {
                        profile.jobs[i].current = false
                        profile.jobs[i].years = profile.jobs[i].years.replacingOccurrences(of: "present", with: "\(profileYear)" + (profile.jobs[i].title.lowercased().contains("owner") ? " (closed)" : " (fired)"))
                    }
                }
            }
            if let school = story.school.map({ fill($0) }) { profile.education = "Currently enrolled at \(school)." }
            // Someone back in court keeps the family on file: a story can add to it but not rewrite it.
            if let family = story.family.map({ fill($0) }), context.returning == nil { profile.family = family }
            // A victim the story calls the defendant's spouse makes the defendant married, or widowed when the victim died.
            let victimRelation = (story.victim?.relationship ?? "").lowercased()
            if victimRelation.hasPrefix("married to") || victimRelation.hasPrefix("the defendant's wife") || victimRelation.hasPrefix("the defendant's husband") || victimRelation.hasPrefix("the defendant's spouse") {
                if !(profile.family.hasPrefix("Married") || profile.family.hasPrefix("Separated") || profile.family.hasPrefix("Widowed") || profile.family.contains("victim in this case")) {
                    let rest = profile.family.firstIndex(of: ",").map { String(profile.family[$0...]) } ?? "."
                    profile.family = (t.victimDies ? "Widowed" : "Married") + rest
                }
            }
            if let residence = story.residence.map({ fill($0) }), context.returning == nil {
                profile.residence = residence
            } else {
                // A neighbor in a dispute lives next door. (A home the story names as the scene is set per case.)
                let raw = t.summaries.joined(separator: " ")
                let neighbor = (story.victim?.relationship ?? "").lowercased().regexRange(of: #"\bneighbor\b(?!'s)"#, options: .regularExpression) != nil
                    || raw.regexRange(of: #"(lives|lived|living) next door|\{DL\}'s neighbor|\{D\.his\} neighbor|next-door neighbor"#, options: .regularExpression) != nil
                if neighbor && t.hasVictim {
                    let sameBuilding = (story.victim?.relationship ?? "").lowercased().contains("same")
                    profile.residence = fill(sameBuilding ? "Lives in the same building as {V}, on {STREET} in {HOOD}."
                                                          : "Lives on {STREET} in {HOOD}, next door to {V}.")
                }
            }
            // The job the defendant lost or left, at the place the story names.
            if let place = story.formerEmployer.map({ fill($0) }),
               let i = profile.jobs.firstIndex(where: { !$0.current && $0.title != "In custody" }) {
                profile.jobs[i].employer = place
            }
            // A retired career the story dates ("a deputy since before the killings") ends where it ended and starts that many years earlier.
            // With no job now, the years the story gives belong to the career that ended: retired, or lost.
            if let years = story.yearsAtJob, !profile.jobs.contains(where: { $0.current && $0.title != "Unemployed" }),
               let i = profile.jobs.firstIndex(where: { !$0.current && $0.title != "In custody" }),
               let endText = profile.jobs[i].years.components(separatedBy: "–").last, let end = Int(endText.prefix(4)) {
                let start = max(end - years, currentYear - defendant.age + 18)
                let suffix = endText.dropFirst(4)
                profile.jobs[i].years = "\(start)–\(end)\(suffix)"
                let kept = profile.jobs[i]
                profile.jobs.removeAll { job in job != kept && !job.current && job.title != "In custody" && (Int(job.years.prefix(4)) ?? 0) >= start }
                // An earlier job ends before the career the story dates began.
                for j in profile.jobs.indices where profile.jobs[j] != kept && !profile.jobs[j].current && profile.jobs[j].title != "In custody" {
                    let parts = profile.jobs[j].years.components(separatedBy: "–")
                    if parts.count == 2, let first = Int(parts[0]), let last = Int(parts[1].prefix(4)), last > start, first < start {
                        profile.jobs[j].years = "\(first)–\(start)"
                    }
                }
            }
            if let years = story.yearsAtJob, let i = profile.jobs.firstIndex(where: { $0.current && $0.title != "Unemployed" && !$0.title.hasPrefix("weekend ") && !$0.title.hasPrefix("part-time ") }) {
                let start = max(currentYear - years, currentYear - defendant.age + 18)
                profile.jobs[i].years = "\(start)–present"
                // Earlier jobs end before this one began.
                profile.jobs.removeAll { job in !job.current && job.title != "In custody" && (Int(job.years.prefix(4)) ?? 0) >= start }
                for j in profile.jobs.indices where !profile.jobs[j].current && profile.jobs[j].title != "In custody" {
                    let parts = profile.jobs[j].years.components(separatedBy: "–")
                    if parts.count == 2, let first = Int(parts[0]), let end = Int(parts[1].prefix(4)), end > start {
                        profile.jobs[j].years = "\(first)–\(start)"
                    }
                }
            }
            // The job the story gives can't overlap a term in custody either.
            profile.jobs = DefendantProfiles.clearOfCustody(DefendantProfiles.mergeRepeated(profile.jobs))
            profiledDefendant.profile = profile
        }
        // A student who has aged into work has the job on file.
        if context.returning != nil, var p = profiledDefendant.profile, DefendantProfile.isWork(profiledDefendant.occupation), !profiledDefendant.occupation.lowercased().contains("former"),
           !p.jobs.contains(where: { $0.title != "In custody" && $0.title != "Unemployed" }), !profiledDefendant.occupation.lowercased().hasPrefix("unemployed") {
            let job = profiledDefendant.occupation
            let employer = ["retail": "Marlowe Boulevard Home Goods", "warehouse": "Tidewater Freight Logistics", "line cook": "The Brickyard Grill", "delivery": "Coastal Courier Services"]
                .first { job.lowercased().contains($0.key) }?.value ?? "Hollis Staffing Services"
            let year = Calendar.current.component(.year, from: context.date)
            p.jobs.insert(Job(title: job, employer: employer, years: "\(year - 1)–present", current: true), at: 0)
            if p.income.lowercased().contains("no reported") || p.income.lowercased().contains("student") { p.income = "Reported income about $24,000 a year." }
            profiledDefendant.profile = p
        }
        // The file's occupation is the work the profile shows: someone whose job ended is out of work, or works what they have now.
        if context.returning != nil, let p = profiledDefendant.profile, DefendantProfile.isWork(profiledDefendant.occupation), !profiledDefendant.occupation.lowercased().contains("former") {
            let occ = profiledDefendant.occupation.lowercased()
            let words = Set(occ.split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count > 3 })
            func fits(_ j: Job) -> Bool {
                let tw = Set(j.title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count > 3 })
                return !words.isDisjoint(with: tw) || occ.contains(j.title.lowercased()) || j.title.lowercased().contains(occ)
            }
            let work = p.jobs.filter { $0.title != "In custody" && $0.title != "Unemployed" }
            let ended = work.contains { fits($0) && ($0.years.contains("(fired)") || $0.years.contains("(closed)") || $0.years.contains("(retired)") || $0.years.contains("(license")) }
            if !work.contains(where: { $0.current && fits($0) }) && !ended && !work.isEmpty && !occ.contains("self-employed") {
                if let cur = p.currentJob {
                    var title = cur.title
                    for prefix in ["weekend ", "part-time ", "Part-time ", "Weekend "] where title.hasPrefix(prefix) { title = String(title.dropFirst(prefix.count)) }
                    profiledDefendant.occupation = title.capitalizedFirst
                } else {
                    profiledDefendant.occupation = "Unemployed former " + profiledDefendant.occupation.lowercasedPhrase
                }
            }
        }
        let factParts: [[String]] = [t.summaries.map { fill($0) }, charges.map(\.specification),
                                     evidence.map { $0.title + ". " + $0.detail }, witnesses.flatMap { $0.direct + $0.cross }]
        let factText = factParts.flatMap { $0 }.joined(separator: " ")
        let facts = CaseFacts(key: t.key, category: t.category, hasVictim: t.hasVictim, text: factText,
                              laws: [t.primaryLaw], readsStopFromText: t.story != nil)
        var (investigation, gaps) = Investigations.make(t: t, facts: facts, values: values, incident: incident, sessionDate: context.date,
                                                        detective: detective, officer: officer, evidence: evidence,
                                                        defendant: profiledDefendant, charges: charges, victimName: victimName,
                                                        year: currentYear, arrestOn: context.arrestOn, rng: &rng)
        let sheet = investigation.facts ?? CaseFactSheet(setting: setting, incident: incident, time: values["TIME"],
                                                         place: values["STREET"] ?? "", street: values["STREET"] ?? "",
                                                         town: values["HOOD"] ?? county.seat, arrivalTime: nil, assigned: incident,
                                                         arrest: incident, interview: nil, labSubmitted: nil, labReturned: nil,
                                                         agency: detective.agency, lead: detective.display, firstOfficer: officer.display)
        let testimonyContext = Testimony.Context(facts: facts, sheet: sheet, report: investigation, gaps: gaps, evidence: evidence,
                                                 charges: charges, defendant: profiledDefendant,
                                                 // A business or church is not a person: the officer deals with someone who speaks for it.
                                                 victim: victimName.flatMap { name in NameBank.businessNames.contains(name) || NameBank.churchNames.contains(name) ? nil : name },
                                                 values: values.merging(victimName.flatMap { name in NameBank.businessNames.contains(name) || NameBank.churchNames.contains(name) ? ["BIZ": name] : nil } ?? [:]) { current, _ in current },
                                                 defenseTheory: fill(rng.pick(t.defenseTheory)))
        for index in witnesses.indices where witnesses[index].exchanges == nil {
            witnesses[index].exchanges = Testimony.examination(for: witnesses[index], isVictim: witnesses[index].name == victimName,
                                                               ctx: testimonyContext, impeachment: nil,
                                                               timingSlip: witnesses[index].lay == true && rng.chance(0.3), rng: &rng)
        }
        let roles = witnesses.map { $0.role.lowercased() }
        var added: [Witness] = []
        if t.story == nil && !roles.contains(where: { $0.contains("detective") || $0.contains("investigator") || $0.contains("agent") || $0.contains("trooper") }) {
            added.append(Testimony.leadInvestigator(name: detective.display, agency: detective.agency, ctx: testimonyContext,
                                                    madeTheStop: facts.origin == .stop && rng.chance(0.5), rng: &rng))
        }
        // A follow-up's file names the first officer, so that officer is always seated as a witness.
        let isFollowUp = t.key.hasPrefix("story.followup.")
        if (t.story == nil || isFollowUp) && setting != .paper && !roles.contains(where: { $0.contains("officer") || $0.contains("deputy") }) && (isFollowUp || rng.chance(0.65)) {
            added.append(Testimony.firstOfficer(name: officer.display, agency: officer.agency, ctx: testimonyContext, rng: &rng))
        }
        if t.story == nil && !roles.contains(where: { $0.contains("analyst") || $0.contains("examiner") || $0.contains("scientist") || $0.contains("chemist") }) {
            let names = (0..<3).map { _ in NameBank.person(using: &rng, excluding: &used, avoiding: context.reservedNames) }
            added += Testimony.analysts(ctx: testimonyContext, names: names, rng: &rng)
        }
        if t.story == nil && rng.chance(0.55) {
            added.append(Testimony.characterWitness(name: NameBank.person(using: &rng, excluding: &used, avoiding: context.reservedNames), ctx: testimonyContext, rng: &rng))
        }
        // State witnesses first, then the defense's.
        witnesses = added.filter { $0.calledBy == .prosecution } + witnesses.filter { $0.calledBy == .prosecution }
            + witnesses.filter { $0.calledBy == .defense } + added.filter { $0.calledBy == .defense }
        investigation.interviews = witnesses.filter { $0.isDefendant != true && !$0.role.contains("State Crime Laboratory") }
            .map { "\($0.name), \($0.role.lowercased())" } + [investigation.interviews.last ?? ""]

        // Objections, built from each witness and the facts of this case
        var objections: [Objection] = []
        if let story = t.story {
            for (index, seed) in story.objections where witnesses.indices.contains(index) {
                objections.append(Objection(witnessID: witnesses[index].id, question: fill(seed.question), answer: fill(seed.answer),
                                            raisedBy: seed.raisedBy, grounds: seed.grounds, shouldSustain: seed.shouldSustain,
                                            appellateNote: fill(seed.explanation), doctrineID: seed.doctrineID, weightIfAdmitted: seed.weight))
            }
            investigation.timeline = story.timeline.map { offset, what in
                InvestigationReport.Entry(when: CaseDates.dayYear(CaseDates.add(offset, to: incident)), what: fill(what))
            }
            // The written file says when the arrest happened; the fact sheet follows it.
            // The defendant's arrest, not someone else's ("a man arrested with methamphetamine names the clerk"), and
            // never before the crime itself.
            let isImpaired = ([t.primaryLaw] + (t.lesserLaw.map { [$0] } ?? [])).contains { CaseOrigin.impairedLaws.contains($0) }
            let arrests = story.timeline.filter { $0.0 >= 0 && ($0.1.lowercased().contains("arrested")
                || $0.1.regexRange(of: #"turns? (himself|herself|themselves|themself) in|turned (himself|herself) in|surrenders"#, options: .regularExpression) != nil
                // On the road the arrest comes at the stop; a later "charged" line is the paperwork, not the arrest.
                || (!isImpaired && $0.1.lowercased().contains("charged") && $0.1.contains("{D"))) }
            // An entry naming no one ("Arrested at work.") is the defendant's; one naming someone else is not.
            if let offset = (arrests.first { $0.1.contains("{D") } ?? arrests.first { !$0.1.contains("{") })?.0 {
                investigation.facts?.arrest = CaseDates.add(offset, to: incident)
            }
            investigation.howIdentified = fill(story.howIdentified)
            investigation.notDone = story.notDone.map { fill($0) }
        } else {
            for witness in witnesses where rng.chance(0.55) {
                if let objection = ObjectionEngine.make(for: witness, ctx: testimonyContext, rng: &rng) { objections.append(objection) }
            }
        }

        // Motions
        var motions: [Motion] = []
        if t.story == nil && !searchable.isEmpty && rng.chance(0.6) {
            let target = rng.pick(searchable)
            let fitting = GenericPools.suppressSearchSeeds.filter {
                ($0.kinds.isEmpty || $0.kinds.contains(target.1)) && ($0.places.isEmpty || $0.places.contains(target.2))
            }
            let wantGrant = rng.chance(0.45)
            let preferred = fitting.filter { $0.shouldGrant == wantGrant }
            let pool = preferred.isEmpty ? fitting : preferred
            if !pool.isEmpty {
                let option = rng.pick(pool)
                let title = evidence.first { $0.id == target.0 }?.title ?? "the evidence"
                motions.append(makeMotion(option, target: target.0, targetTitle: title, fill: fill))
            }
        }
        if t.story == nil && !statements.isEmpty && rng.chance(0.55) {
            let target = rng.pick(statements)
            let option = rng.pick(GenericPools.suppressStatementSeeds)
            let title = evidence.first { $0.id == target }?.title ?? "the statement"
            motions.append(makeMotion(option, target: target, targetTitle: title, fill: fill))
        }
        // An eyewitness identification the defense attacks.
        if t.story == nil, rng.chance(0.6),
           let id = evidence.first(where: { $0.side == .prosecution && ["lineup", "identif", "show-up", "photo array"].contains(where: $0.title.lowercased().contains) }) {
            // A lineup motion argues about a lineup; a show-up motion about a show-up.
            let title = id.title.lowercased()
            let showUp = title.contains("show-up")
            let lineup = title.contains("lineup") || title.contains("photo array")
            let seeds = GenericPools.identificationSeeds.filter { seed in
                let isShowUp = seed.facts.contains("detained") || seed.facts.contains("drove the witness past")
                return showUp ? isShowUp : (lineup ? !isShowUp : true)
            }
            motions.append(makeMotion(rng.pick(seeds.isEmpty ? GenericPools.identificationSeeds : seeds), target: id.id, targetTitle: id.title, fill: fill))
        }
        // Other acts the State wants to use.
        if t.story == nil, rng.chance(0.5),
           let prior = evidence.first(where: { $0.side == .prosecution && ["prior", "previous", "earlier", "history"].contains(where: $0.title.lowercased().contains) }) {
            // Each fact pattern needs what it talks about: a victim to threaten, or a break-in on the record.
            let brokeIn = defendant.priors.contains { ["break", "burglary"].contains(where: $0.offense.lowercased().contains) }
            let seeds = GenericPools.priorActsSeeds.filter { seed in
                if seed.facts.contains("{V}") { return t.hasVictim }
                if seed.facts.contains("break-in") { return brokeIn }
                return true
            }
            motions.append(makeMotion(rng.pick(seeds), target: prior.id, targetTitle: prior.title, fill: fill))
        }
        // Now and then, a count on a defective indictment.
        if t.story == nil, charges.count > 1, rng.chance(0.12), let count = charges.dropFirst().randomElement(using: &rng) {
            let countFill = TextFiller(values: values.merging(["COUNT": "\(count.count)"]) { a, _ in a })
            // The owner-allegation defect only arises on a larceny count.
            let law = count.lawID.lowercased()
            let takes = law.contains("larceny") || law.contains("robbery") || law.contains("embezzle")
            let seeds = GenericPools.indictmentSeeds.filter { seed in
                if seed.facts.contains("Dollar Mart") { return law.contains("larceny") && !t.hasVictim }
                if seed.facts.contains("permanently deprive") { return takes }
                if seed.facts.contains("victim's") { return t.hasVictim }
                return true
            }
            var motion = makeMotion(rng.pick(seeds), target: nil, targetTitle: nil, fill: countFill)
            motion.targetChargeID = count.id
            motions.append(motion)
        }
        if let speedySeed {
            // The delay the motion argues about is the real time from arrest to this session.
            let delayMonths = max(1, CaseDates.days(from: sheet.arrest, to: context.date) / 30)
            let delayFill = TextFiller(values: values.merging(["DELAY": "\(delayMonths)",
                                                               "DEFDELAY": "\(max(1, delayMonths * 3 / 4))"]) { a, _ in a })
            motions.append(makeMotion(speedySeed, target: nil, targetTitle: nil, fill: delayFill))
        }

        // Time in jail can't be longer than the time since the arrest.
        let maxCustodyDays = max(0, CaseDates.days(from: investigation.facts?.arrest ?? sheet.arrest, to: context.date))

        // Status and procedural posture
        let priorFelonies = Judgment.distinctFelonySessions(defendant.priors)
        let habitual = isFelonyCase && priorFelonies >= 3 && t.primaryLaw != "murder1" && rng.chance(0.65)
        var notes: [String] = []
        if isFelonyCase {
            if t.primaryLaw == "murder1" {
                notes.append("The State has declared this a non-capital case, so a jury may be waived. Bench trials for first-degree murder are rare in North Carolina; the defense requested one and you consented after hearing from the State.")
            }
            notes.append("The defendant waived the right to trial by jury in writing (N.C. Const. art. I, § 24). After hearing from the State, you consented on the record.")
        } else {
            notes.append("The defendant was convicted in Hollis County District Court and appealed for a trial de novo in Superior Court, then waived a jury. You hear the case fresh; the district court's verdict carries no weight.")
        }
        if habitual {
            notes.append("The defendant has also been indicted as a habitual felon (G.S. 14-7.1), based on \(priorFelonies) prior felony convictions. If you convict on a felony, you will decide that status before sentencing.")
        }
        if let probation = defendant.probation {
            notes.append("When this offense allegedly occurred, the defendant was on probation in \(probation.docket) (\(probation.offense)), with a suspended sentence of \(probation.suspendedSentence). A probation violation report alleging a new criminal offense has been filed.")
        }

        // Factors, twists, community mood
        let aggravatingCount = rng.int(1...2)
        let mitigatingCount = rng.int(1...2)
        let hasPriors = !defendant.priors.isEmpty
        let aboutRecord: (String) -> Bool = { text in
            let l = text.lowercased()
            return l.contains("record") || l.hasPrefix("prior") || l.hasPrefix("no prior") || l.contains("first offense") || l.contains("first-time")
                || l.contains("no incidents")
        }
        let aggravatingPool = t.aggravating.filter { hasPriors || !aboutRecord($0) }
        let mitigatingPool = t.mitigating.filter { !hasPriors || !aboutRecord($0) }
        var aggravating = fill(rng.pick(aggravatingPool.isEmpty ? t.aggravating : aggravatingPool, count: aggravatingCount))
        var mitigating = fill(rng.pick(mitigatingPool.isEmpty && !hasPriors ? t.mitigating : mitigatingPool, count: mitigatingCount))
        if !hasPriors {
            aggravating.removeAll(where: aboutRecord)
            if !mitigating.contains(where: aboutRecord) {
                mitigating.append("The defendant has no prior criminal record")
            }
        } else {
            mitigating.removeAll(where: aboutRecord)
        }
        if DefendantProfile.isWork(defendant.occupation) && profiledDefendant.profile?.currentJob != nil && rng.chance(0.5) {
            mitigating.append("The defendant has a positive employment history and is gainfully employed")
        }
        var mood = rng.pick(t.moods)
        var media = rng.int(1...2)
        var doctrines = t.doctrines
        var twistText: String?
        var twistKey: String?
        var chosenTwist: TwistSeed?
        let jailedDays = min(110, maxCustodyDays)
        let jailedTime = jailedDays >= 60 ? "\(jailedDays / 30) months" : "\(jailedDays) day\(jailedDays == 1 ? "" : "s")"
        let twistPool = GenericPools.twists.filter { $0.ages.contains(defendant.age) && ($0.key != "jailed" || jailedDays >= 45) }
        if t.story == nil, rng.chance(0.5), !twistPool.isEmpty {
            let twist = rng.pick(twistPool)
            twistKey = twist.key
            chosenTwist = twist
            // A twist about the defendant's family is part of the family record.
            if twist.key == "caregiver", var profile = profiledDefendant.profile {
                profile.family = "Single, 3 children. Their other parent died last year."
                profiledDefendant.profile = profile
            }
            twistText = fill(twist.text).replacingOccurrences(of: "{JAILTIME}", with: jailedTime)
            if let m = twist.mitigating { mitigating.append(fill(m).replacingOccurrences(of: "{JAILTIME}", with: jailedTime)) }
            if let a = twist.aggravating { aggravating.append(fill(a)) }
            if let m = twist.mood { mood = m }
            media += twist.mediaBoost
            if let d = twist.doctrine { doctrines.append(d) }
        }
        if defendant.isReturning { media += 1 }
        media = min(3, max(1, media))
        doctrines.append(contentsOf: ["burdenOfProof", "juryWaiver", isFelonyCase ? "punishmentChart" : "misdemeanorSentencing", "aggravatingFactors"])

        // Ethics dilemma
        var ethics: EthicsEvent?
        if rng.chance(0.3) {
            var event = rng.pick(GenericPools.ethicsEvents(hasVictim: t.hasVictim, retainedCounsel: !usePublicDefender))
            event.body = fill(event.body)
            event.options = event.options.map { option in
                var o = option
                o.label = fill(o.label)
                o.result = fill(o.result)
                o.laterHeadline = o.laterHeadline.map { fill($0) }
                return o
            }
            ethics = event
        }

        // The hidden truth. Suppressed evidence still counts here: the truth doesn't care about the exclusionary rule.
        let rawStrength = evidence.reduce(0) { $0 + ($1.side == .prosecution ? $1.weight : -$1.weight) }
            + witnesses.reduce(0) { $0 + ($1.calledBy == .prosecution ? $1.weight : -$1.weight) }
        var guiltProbability = 0.5 + Double(rawStrength - primaryThreshold) * 0.08
        if let person = context.returning { guiltProbability += (person.propensity - 0.3) * 0.3 }
        guiltProbability = min(0.93, max(0.1, guiltProbability))
        let actuallyGuilty = rng.chance(guiltProbability)
        let truth = HiddenTruth(actuallyGuilty: actuallyGuilty,
                                revelation: fill(rng.pick(actuallyGuilty ? t.guiltyTruths : t.innocentTruths)))

        let headlineIndex = rng.int(0...(t.headlines.count - 1))
        let extrasSignature = t.extras.keys.sorted().compactMap { values[$0] }.joined(separator: ",")
        let addOnSignature = addOns.map(\.lawID).joined(separator: ",") + (seriesCount > 0 ? ",x\(seriesCount)" : "")
        let signature = "\(t.key)|s\(summaryIndex)|h\(headlineIndex)|\(extrasSignature)" + (addOnSignature.isEmpty ? "" : "|+\(addOnSignature)")

        // A docket number takes its year from the arrest (the filing), not from the day the case is first ready for trial.
        let docketYear = context.arrestOn.map { Calendar.current.component(.year, from: $0) } ?? currentYear
        let yy = String(format: "%02d", docketYear % 100)
        let docket = "\(yy) \(isFelonyCase ? "CRS" : "CR") \(String(format: "%06d", context.docketSequence))"

        // What the defendant would say on the stand
        let strongestState = evidence.filter { $0.side == .prosecution }.max { $0.weight < $1.weight }
        let testimonyHolds = !actuallyGuilty || rng.chance(0.2)
        let testimony = Witness(
            name: defendant.name, role: "Defendant, testifying in their own defense", calledBy: .defense,
            direct: ["\(defendant.lastName) gives their account, consistent with the defense theory: " + fill(rng.pick(t.defenseTheory)),
                     Variety.pick(["\"I want the court to hear it from me.\"",
                               "\"I've waited a long time to tell my side.\"",
                               "\"I'm not going to pretend I'm perfect. But I didn't do what they say.\"", "\"I've never been in a courtroom like this, and I'm going to tell it the way I remember it.\"", "\"I'm nervous, but I'm going to tell the truth, because that's all I've got.\"", "\"Everybody else has told you what they think happened. I was there, and I'm going to tell you what I saw.\"", "\"I know how it looks. I'd ask you to hear all of it before you decide.\"", "\"My lawyer told me to answer plain and not guess. That's what I'm going to do.\"", "\"I've had a long time to think about that day, and I've gone over it more times than I can count.\"", "\"I'm not here to blame anybody. I just want to explain my part.\""], rng: &rng)],
            cross: testimonyHolds
                ? ["On cross, \(defendant.lastName) stays calm and consistent, and concedes only small details."]
                : ["On cross, \(defendant.lastName) has no explanation for \(strongestState.map { "\"\($0.title)\"" } ?? "the State's evidence") and contradicts an earlier statement."],
            weight: testimonyHolds ? 2 : -2,
            lay: true, isDefendant: true)
        var fullTestimony = testimony
        fullTestimony.exchanges = Testimony.withoutRepeats(Testimony.defendant(testimony, ctx: testimonyContext, holds: testimonyHolds,
                                                                               sessionDate: context.date, rng: &rng))
        if let story = t.story {
            fullTestimony.exchanges = story.defendantExam.map { line in
                TestimonyExchange(phase: line.phase, examiner: line.phase == .cross ? .prosecution : .defense,
                                  question: fill(line.question(0)), answer: fill(line.answer(0)))
            }
            fullTestimony.exchanges = fullTestimony.exchanges.map(Testimony.withoutRepeats)
        }
        if let objection = t.story == nil && rng.chance(0.4) ? ObjectionEngine.make(for: fullTestimony, ctx: testimonyContext, rng: &rng) : nil {
            objections.append(objection)
        }

        var impactBase: String? = nil
        if !t.victimImpacts.isEmpty {
            // Family speaking about their own person says the first name: "Debra was the best person in that family."
            let raw = rng.pick(t.victimImpacts)
            let family = #"^\{(VL|DL)\}'s (parent|parents|mother|father|sibling|brother|sister|son|daughter|children|family|partner|spouse|wife|husband|girlfriend|boyfriend|grandmother|grandfather|niece|nephew|aunt|uncle)\b"#
            var base: String
            if let m = raw.regexRange(of: family, options: .regularExpression), let colon = raw.regexRange(of: ": \"") {
                let token = raw[m].hasPrefix("{VL}") ? "{VL}" : "{DL}"
                let first = token == "{VL}" ? "{VF}" : "{DF}"
                base = fill(String(raw[..<colon.upperBound]) + raw[colon.upperBound...].replacingOccurrences(of: token, with: first))
            } else {
                base = fill(raw)
            }
            // A statement with no speaker named is the victim's own, or the family's when the victim died.
            if base.hasPrefix("\""), t.hasVictim {
                base = (t.victimDies ? fill("{VL}") + "'s family: " : fill("{V}") + ": ") + base
            }
            impactBase = base
        }
        var background = makeBackground(t, defendant: defendant, charges: charges, values: values, mood: mood,
                                        publicDefender: usePublicDefender, mitigating: mitigating,
                                        isFelony: isFelonyCase, habitual: habitual, maxCustodyDays: maxCustodyDays,
                                        suppressionMotion: motions.contains { [MotionKind.suppressSearch, .suppressStatement, .suppressIdentification].contains($0.kind) },
                                        rng: &rng)
        // A statement asking for mercy means the family wants leniency, whatever else was drawn.
        let victimAgeForVoice = t.story?.victim?.age ?? VictimProfiles.statedAge(t.summaries.map { fill($0) }.joined(separator: " "),
                                                                              name: fill("{V}"), last: fill("{VL}"))
        // The stance follows what the statement itself says: mercy when it asks for mercy, punishment when it demands it.
        if !t.hasVictim && impactBase != nil && VictimVoice.asksMercy(impactBase) {
            background.victimStance = .wantsLeniency
            background.victimStanceDetail = "The one statement in the file asks the court not to send the defendant to prison."
        }
        if t.hasVictim && VictimVoice.asksHarsh(impactBase) && !VictimVoice.asksMercy(impactBase) && background.victimStance == .wantsLeniency {
            background.victimStance = .wantsMaximum
            background.victimStanceDetail = VictimVoice.position(stance: .wantsMaximum, victim: fill("{VL}"), defendant: fill("{DL}"),
                                                                 category: t.category, died: t.victimDies,
                                                                 child: victimAgeForVoice.map { $0 < 16 } ?? false,
                                                                 restitutionBasis: background.restitutionBasis,
                                                                 cls: LawLibrary.lawIfPresent(t.primaryLaw)?.ncClass,
                                                                 young: victimAgeForVoice.map { $0 < 30 } ?? false, rng: &rng)
        }
        if t.hasVictim && VictimVoice.asksMercy(impactBase) && background.victimStance != .wantsLeniency {
            background.victimStance = .wantsLeniency
            background.victimStanceDetail = VictimVoice.position(stance: .wantsLeniency, victim: fill("{VL}"), defendant: fill("{DL}"),
                                                                 category: t.category, died: t.victimDies,
                                                                 child: victimAgeForVoice.map { $0 < 16 } ?? false,
                                                                 restitutionBasis: background.restitutionBasis,
                                                                 cls: LawLibrary.lawIfPresent(t.primaryLaw)?.ncClass,
                                                                 young: victimAgeForVoice.map { $0 < 30 } ?? false, rng: &rng)
        }
        let victimImpact = impactBase.map { VictimVoice.impact($0, stance: background.victimStance, defendant: fill("{DL}"),
                                                                died: t.victimDies, rng: &rng) }
        if let twist = chosenTwist {
            if twist.trialOnly && background.arrangementPresented == true {
                twistText = nil
                if let a = twist.aggravating { aggravating.removeAll { $0 == fill(a) } }
            }
            if twistKey == "jailed" {
                background.custodyDays = jailedDays
                background.bondStatus = "Held in the Hollis County jail on a $5,000 secured bond for \(jailedDays) day\(jailedDays == 1 ? "" : "s")."
            }
            if twistKey == "rehab" && background.custodyDays > 0 {
                background.custodyDays = 0
                background.bondStatus = "Released on a secured bond. Has made every court date."
            }
        }
        background.custodyAtIntake = background.custodyDays

        var built = CourtCase(
            seed: seed,
            templateKey: t.key,
            docket: docket,
            court: court,
            sessionDate: context.date,
            headline: fill(t.headlines[headlineIndex]),
            category: t.category,
            summary: fill(t.summaries[summaryIndex]) + (grounded.map { " " + fill($0.fact) } ?? "") + (seriesCount > 0 ? seriesSummary(count: seriesCount, victims: seriesVictims.map(\.name), defendant: defendant) : ""),
            defendant: profiledDefendant,
            victimName: victimName,
            charges: charges,
            habitualIndicted: habitual,
            proceduralNotes: notes,
            motions: motions,
            prosecutor: "ADA \(prosecutor)",
            defenseAttorney: usePublicDefender ? "\(defenseLawyer), Assistant Public Defender" : "\(defenseLawyer), retained counsel",
            investigatingAgency: detective.agency,
            // The lawyers speak to the judge they have: what the courthouse thinks of this judge colors how they open and close.
            prosecutionOpening: Reputation.opening(fill(t.story?.prosecutionOpening ?? rng.pick(t.prosecutionTheory)), side: .prosecution, seed: seed) + (grounded.map { " " + fill($0.fact) } ?? ""),
            defenseOpening: Reputation.opening(fill(t.story?.defenseOpening ?? rng.pick(t.defenseTheory)), side: .defense, seed: seed),
            // Without a written closing, one is built from the evidence when it's delivered (Allocutions.closing).
            prosecutionClosing: t.story.map { Reputation.closing(fill($0.prosecutionClosing), side: .prosecution, seed: seed) } ?? "",
            defenseClosing: t.story.map { Reputation.closing(fill($0.defenseClosing), side: .defense, seed: seed) } ?? "",
            evidence: evidence,
            witnesses: witnesses,
            objections: objections,
            aggravating: aggravating,
            mitigating: mitigating,
            // A family asking for mercy doesn't also ask the judge to be tough.
            victimImpact: victimImpact.map { background.victimStance == .wantsLeniency ? $0 : Reputation.insideQuote($0, CourthouseMood.current.familyPlea(seed: seed)) },
            // Cases without a written statement get one built from their facts when the defendant speaks (Allocutions).
            allocution: t.allocutions.isEmpty ? "" : Reputation.insideQuote(fill(Self.allocutionFitting(t.allocutions, guilty: actuallyGuilty, rng: &rng)), CourthouseMood.current.defendantPlea(seed: seed)),
            twist: twistText,
            ethics: ethics,
            mood: mood,
            mediaAttention: media,
            truth: truth,
            relatedDoctrines: doctrines,
            background: background,
            scenarioSignature: signature,
            defendantTestimony: fullTestimony,
            investigation: investigation
        )
        // The victim the file describes is who the profile says: a spouse or ex-spouse victim makes the defendant married or divorced
        // (or widowed), and the victim's age and work are fixed here, the first time the game builds them.
        if built.victimName != nil, var profile = built.defendant.profile,
           let relation = VictimProfiles.make(built, county: county)?.relationship.lowercased() {
            let family = profile.family
            let open = family.contains("victim in this case")
            let rest = family.firstIndex(of: ",").map { String(family[$0...]) } ?? "."
            if relation.hasPrefix("married to the defendant"), !(family.hasPrefix("Married") || family.hasPrefix("Separated") || family.hasPrefix("Widowed") || open) {
                profile.family = (Consequences.victimDied(built) ? "Widowed" : "Married") + rest
            } else if relation.contains("ex-wife") || relation.contains("ex-husband") || relation.contains("former spouse"),
                      !(family.hasPrefix("Divorced") || family.hasPrefix("Separated") || family.hasPrefix("Married") || family.hasPrefix("Widowed") || open) {
                profile.family = "Divorced" + rest
            }
            built.defendant.profile = profile
        }
        return built
    }

    // MARK: - Background known to counsel

    /// The first dollar figure in a text, e.g. "$14,000" or "$2.3 million".
    private static func firstDollarAmount(in text: String) -> Int? {
        guard let range = text.regexRange(of: "\\$[0-9][0-9,]*(\\.[0-9]+)?( million)?", options: .regularExpression) else { return nil }
        let value = dollars(in: String(text[range]))
        return value.map { max(100, $0) }
    }

    private static func dollars(in text: String?) -> Int? {
        guard let text else { return nil }
        let lower = text.lowercased()
        let digits = lower.filter { $0.isNumber || $0 == "." }
        guard let value = Double(digits) else { return nil }
        if lower.contains("million") { return Int(value * 1_000_000) }
        return Int(value)
    }

    private static func makeBackground(_ t: CaseTemplate, defendant: Defendant, charges: [Charge], values: [String: String],
                                       mood: PublicMood, publicDefender: Bool, mitigating: [String], isFelony: Bool,
                                       habitual: Bool, maxCustodyDays: Int, suppressionMotion: Bool = false,
                                       rng: inout SeededRNG) -> CaseBackground {
        let fill = TextFiller(values: values)
        let primary = charges[0]

        // What the punishment chart allows for a class at this defendant's record level, so no deal promises
        // a sentence the court couldn't lawfully impose. Nil when the chart doesn't govern (e.g. impaired driving).
        let record = PriorRecord(priors: defendant.priors, onSupervision: defendant.underSupervision)
        func allowed(_ cls: NCClass?) -> [Disposition]? {
            guard let cls else { return nil }
            if cls.isFelony { return StructuredSentencing.felonyCell(cls, level: record.felonyLevel)?.dispositions ?? [.active] }
            return StructuredSentencing.misdemeanorCell(cls, level: record.misdemeanorLevel)?.dispositions
        }
        func canSuspend(_ cls: NCClass?) -> Bool {
            allowed(cls).map { $0.contains(.community) || $0.contains(.intermediate) } ?? true
        }
        /// Class A has no ranges at all, only life or death.
        func hasRanges(_ cls: NCClass?) -> Bool {
            guard let cls, cls.isFelony else { return true }
            return StructuredSentencing.felonyCell(cls, level: record.felonyLevel) != nil
        }

        // Plea negotiations
        var pleaOffer: String?
        var pleaRejection: String?
        var offerClass: NCClass?
        if rng.chance(0.65) {
            offerClass = primary.lesserLaw?.ncClass ?? primary.law.ncClass
            if let lesser = primary.lesserLaw, let cls = lesser.ncClass {
                pleaOffer = rng.pick([
                    "Plead guilty to \(lesser.title) (\(cls.shortLabel)), remaining charges dismissed, sentencing in the court's discretion.",
                    cls.isFelony
                        ? "Plead guilty to \(lesser.title) (\(cls.shortLabel)) with a sentence at the bottom of the presumptive range."
                        : "Plead guilty to \(lesser.title) (\(cls.shortLabel)) with a sentence at the low end of the authorized range."
                ])
            } else if isFelony {
                var offers = ["Plead guilty as charged, remaining charges dismissed, sentencing in the court's discretion."]
                if hasRanges(primary.law.ncClass) { offers.append("Plead guilty as charged with a mitigated-range sentence, remaining charges dismissed.") }
                if canSuspend(primary.law.ncClass) { offers.append("Plead guilty as charged; the State would not oppose a suspended sentence.") }
                pleaOffer = rng.pick(offers)
            } else {
                pleaOffer = "Plead guilty and receive a prayer for judgment continued on payment of costs."
            }
            // The reason has to fit the offer, the motions, and the client.
            var reasons = ["My client maintains their innocence, Judge. They won't plead to something they didn't do.",
                           "My client was worried about immigration consequences of any conviction."]
            let pjc = pleaOffer?.contains("prayer for judgment") ?? false
            if (offerClass?.isFelony ?? false) && !defendant.priors.contains(where: { $0.ncClass.isFelony }) {
                reasons.append("Even the reduced charge carried a felony record, and that would end my client's career.")
            }
            if suppressionMotion {
                reasons.append("We think the suppression issue is strong, and my client wanted it decided.")
            }
            if !pjc && (offerClass?.isFelony ?? false) {
                reasons.append("The offer still left an active sentence on the table, and my client couldn't accept that.")
            }
            if pjc { reasons.append("Even a prayer for judgment is a conviction on the record, and my client wanted a trial.") }
            pleaRejection = rng.pick(reasons)
        }

        // Custody
        // The bond fits the charge: the same draw as before, scaled to the most serious count's class. The most serious
        // charges almost always mean jail until trial; a murder charge is usually held without bond.
        let worstClass = charges.compactMap { $0.law.ncClass }.min { $0.severity < $1.severity }
        let gravest = [NCClass.A, .B1, .B2].contains(worstClass ?? .misd1)
        let serious = gravest || [NCClass.C, .D].contains(worstClass ?? .misd1)
        let inCustody = rng.chance(gravest ? 0.9 : (serious ? 0.7 : 0.45)) && maxCustodyDays > 0
        // Time held before the case reaches this court: weeks to a few months, never already a speedy-trial problem.
        let custodyDays = inCustody ? min(rng.int(14...(gravest ? 110 : 90)), maxCustodyDays) : 0
        let bondFactor = rng.pick([0.5, 0.75, 1.0, 1.5, 2.0])
        let bond = "$" + CalendarCalls.roundBond(Double(CalendarCalls.bondBase(worstClass)) * bondFactor).formatted()
        let bondStatus = inCustody
            ? (gravest && rng.chance(0.6)
                ? "Held without bond in the Hollis County jail for \(custodyDays) day\(custodyDays == 1 ? "" : "s")."
                : "Held in the Hollis County jail on a \(bond) secured bond for \(custodyDays) day\(custodyDays == 1 ? "" : "s").")
            : rng.pick(["Released on a \(bond) secured bond. Has made every court date.",
                        serious ? "Released on a \(bond) secured bond with electronic monitoring." : "Released on a written promise to appear, with electronic monitoring.",
                        "Released on a \(bond) secured bond; missed one court date early on, then was re-released."])

        // Restitution
        var restitution = 0
        var basis: String?
        switch t.key {
        case "storeRobbery":
            restitution = dollars(in: values["AMT"]) ?? 400; basis = "cash taken from the register"
        case "burglary":
            restitution = rng.int(3...16) * 1_000; basis = "unrecovered property and window repair"
        case "embezzlement", "elderScam":
            restitution = dollars(in: values["AMT"]) ?? 50_000; basis = "funds taken"
        case "ponzi":
            restitution = dollars(in: values["AMT"]) ?? 5_000_000; basis = "investor losses"
        case "insuranceArson":
            restitution = 640_000; basis = "insurer's payout exposure and the firefighter's medical bills"
        case "ransomware":
            restitution = rng.int(8...25) * 100_000; basis = "the hospital's recovery costs"
        case "barFight", "abusedSpouse", "poisoning", "drunkCrash", "overdose":
            restitution = rng.int(7...16) * 1_000; basis = "funeral expenses"
        case "protestAssault", "policeForce":
            restitution = rng.int(12...70) * 1_000; basis = "medical bills"
        case "imageLeak", "stalking", "stalkingFelony":
            restitution = rng.int(2...9) * 500; basis = "counseling costs and lost wages"
        case "story.homeInvasion":
            // The cash is stated; the guns and jewelry were never recovered, except the one pawned rifle.
            restitution = 3_000 + rng.int(9...16) * 1_000; basis = "the $3,000 in cash plus the jewelry and guns that were never recovered"
        default:
            break
        }
        // Every other case with someone who lost money or was hurt: the State asks for what it can document.
        if restitution == 0 && (t.story != nil || rng.chance(0.85)) {
            // Each count states its own amount; together they are the loss (a card count and a check count are
            // different money). Anything already repaid, per the evidence, comes off.
            let counts = ([fill(t.specification)] + t.secondary.map { fill($0.specification) }).compactMap { firstDollarAmount(in: $0) }
            let refunded = (t.prosecutionEvidence + t.defenseEvidence).map { fill($0.detail) }.compactMap { detail -> Int? in
                guard let r = detail.regexRange(of: #"(refunded|repaid|paid back) \$[0-9,]+"#, options: .regularExpression) else { return nil }
                return firstDollarAmount(in: String(detail[r]))
            }.reduce(0, +)
            // A count that names no amount: the loss is the largest figure the case itself gives.
            let loose = ([t.summaries.first ?? ""] + t.prosecutionEvidence.map(\.detail)).map { fill($0) }.compactMap { firstDollarAmount(in: $0) }
            let stated: Int? = counts.isEmpty ? loose.max() : max(0, Array(Set(counts)).reduce(0, +) - refunded)
            // Without a stated loss, small offenses ask for small sums.
            let petty: Bool = { switch LawLibrary.law(t.primaryLaw).ncClass { case .misdA1?, .misd1?, .misd2?, .misd3?, .I?, .H?: return true; default: return false } }()
            let died = t.victimDies
            switch t.category {
            case .property:
                restitution = stated ?? rng.int(6...30) * 100; basis = Variety.pick(["unrecovered property and repairs", "the value of what was taken and the damage to the door", "replacement costs the owner documented", "stolen property and the cost of repairs", "the damaged lock and the items taken", "repair of the broken window and the missing items", "the replacement value of the stolen items", "the insurance deductible and the losses the policy didn't cover", "what the owner was never able to recover"], rng: &rng)
            case .robbery:
                restitution = stated ?? rng.int(3...25) * 100; basis = Variety.pick(["cash and property taken", "the stolen money and a replaced phone", "what was taken and the victim's lost wages", "the money taken and a replaced wallet and cards", "cash taken and the cost of replacing stolen keys and ID", "the stolen property and time lost from work", "stolen cash and a broken phone screen", "property taken in the robbery", "the victim's stolen belongings"], rng: &rng)
            case .whiteCollar, .cyber:
                restitution = stated ?? (petty ? rng.int(3...20) * 100 : rng.int(4...90) * 1_000); basis = Variety.pick(["money taken", "documented losses", "the victims' losses, per the bank records", "the amounts withdrawn without authorization", "funds that were never returned", "the victims' documented out-of-pocket losses", "money taken and the bank fees that followed", "the losses shown on the account statements", "unpaid sums, per the records"], rng: &rng)
            case .violent, .family, .traffic:
                let contactless = ["stalking", "stalkingFelony", "stalkingCourtOrder", "cyberstalking", "communicatingThreats", "witnessIntimidation",
                                   "dvpoViolation", "assaultPointingGun"].contains(t.primaryLaw)
                if died {
                    restitution = rng.int(7...18) * 1_000; basis = "funeral and burial expenses"
                } else if contactless {
                    if rng.chance(0.5) { restitution = rng.int(3...20) * 100; basis = Variety.pick(["counseling costs", "new locks and a security camera", "counseling and a changed phone number", "counseling and a safety system", "a replaced phone and new locks", "the cost of moving", "security upgrades at the home", "counseling sessions the victim paid for", "therapy costs"], rng: &rng) }
                } else if t.hasVictim {
                    // A minor offense asks for a minor sum: an irritated eye is not a $5,000 medical bill.
                    restitution = (petty ? rng.int(3...15) : rng.int(8...90)) * 100 * (t.category == .traffic ? 4 : 1)
                    basis = t.category == .traffic ? rng.pick(["medical bills and vehicle damage", "the victim's medical bills", "the other driver's medical bills and car repairs", "ambulance transport and vehicle damage", "the emergency room bill and the damage to the car", "repair costs and treatment for injuries", "medical expenses and a rental car", "the victim's hospital bill and towing"])
                        : Variety.pick(["medical bills", "emergency room and follow-up care", "medical bills and lost wages", "counseling and medical costs", "hospital bills and missed work", "treatment costs and time off work", "dental work and medical bills", "ambulance and emergency room charges", "surgery and physical therapy", "medical expenses and lost income"], rng: &rng)
                }
            default:
                break
            }
        }
        // No victim, no restitution: nobody lost anything to repay.
        if !t.hasVictim { restitution = 0; basis = nil }
        // A written case that says what the victim lost says it exactly; 0 means nothing to repay.
        if let told = t.story?.victim, let amount = told.restitution {
            restitution = amount; basis = amount > 0 ? told.restitutionBasis : nil
        }

        // A written case with no medical exhibit has no medical bills to repay: the basis says what could be lost.
        if t.story != nil, t.story?.victim?.restitution == nil, restitution > 0, let b = basis?.lowercased() {
            let medicalWords = ["medical", "hospital", "surgery", "therapy", "ambulance", "emergency room", "treatment", "counseling", "dental"]
            let injuryEvidence = t.prosecutionEvidence.contains { e in ["medical", "hospital", "emergency", "surgical", "injur", "x-ray", "autopsy", "wound", "photos of", "dental"].contains { e.title.lowercased().contains($0) } }
            if medicalWords.contains(where: b.contains), !injuryEvidence {
                basis = [.property, .whiteCollar, .cyber].contains(t.category) ? "the replacement and repair costs the owner documented" : "the victim's documented out-of-pocket costs"
            }
        }
        // Victim stance
        let stance: VictimStance
        let stanceDetail: String
        if t.hasVictim {
            // A family that has lost someone does not ask the court for leniency unless the story itself is a mercy killing.
            let lethal = ["murder1", "murder2", "volManslaughter", "invManslaughter", "felonyDBV", "deathByDistribution", "seriousInjuryVehicle"].contains(t.primaryLaw)
                && !t.summaries.contains { $0.lowercased().contains("mercy") }
            switch mood {
            case .sympathetic:
                stance = rng.chance(0.6) && !lethal ? .wantsLeniency : .wantsAccountability
            case .wantsConviction:
                stance = rng.chance(0.6) ? .wantsMaximum : .wantsAccountability
            default:
                stance = rng.pick(lethal ? [.wantsMaximum, .wantsAccountability] : [.wantsMaximum, .wantsAccountability, .wantsLeniency])
            }
            // The victim's age, as the story gives it or as the summary states it ("{V}, 14,").
            let victimAge = t.story?.victim?.age ?? VictimProfiles.statedAge(t.summaries.map { fill($0) }.joined(separator: " "),
                                                                          name: fill("{V}"), last: fill("{VL}"))
            let child = victimAge.map { $0 < 16 } ?? false
            stanceDetail = VictimVoice.position(stance: stance, victim: fill("{VL}"), defendant: fill("{DL}"), category: t.category,
                                                died: t.victimDies, child: child, restitutionBasis: basis,
                                                cls: LawLibrary.lawIfPresent(t.primaryLaw)?.ncClass, young: victimAge.map { $0 < 30 } ?? false, rng: &rng)
        } else if t.story != nil && !t.victimImpacts.isEmpty {
            // No single named victim, but people were hurt, and their statements are in the file.
            stance = .wantsAccountability
            stanceDetail = t.victimImpacts.count == 1 ? VictimVoice.singlePosition(rng: &rng) : VictimVoice.groupPosition(rng: &rng)
        } else {
            stance = .none
            stanceDetail = "There's no individual victim in this case, Judge."
        }

        // Treatment
        let need: TreatmentNeed
        if t.category == .drugs || t.key == "drunkCrash" {
            need = rng.chance(0.75) ? (rng.chance(0.2) ? .both : .substance) : .none
        } else if defendant.background.lowercased().contains("depression") || defendant.background.lowercased().contains("ptsd") {
            need = rng.chance(0.7) ? .mentalHealth : .both
        } else {
            let roll = Double.random(in: 0..<1, using: &rng)
            need = roll < 0.22 ? .substance : (roll < 0.36 ? .mentalHealth : (roll < 0.42 ? .both : .none))
        }
        let treatmentDetail: String?
        switch need {
        case .none: treatmentDetail = nil
        case .substance: treatmentDetail = Variety.pick(["An opioid use disorder going back about six years.", "Alcohol, Judge. It's been the thread through everything.", "Methamphetamine use that started after a back injury at work.", "Crack cocaine, Judge. It started a few years back and took over from there.", "A prescription painkiller dependency that began after surgery and never stopped.", "Daily drinking that got worse over the last three years.", "An addiction to fentanyl that started with pills from a friend.", "Marijuana and alcohol together, Judge, every weekend and then every day.", "Cocaine use that picked up during a hard stretch at work.", "A methadone program that was interrupted when the clinic closed."], rng: &rng)
        case .mentalHealth: treatmentDetail = Variety.pick(["Diagnosed bipolar disorder, untreated since losing Medicaid coverage.", "Severe depression, with one hospitalization last year.", "PTSD, documented by the VA.", "Anxiety and panic attacks, treated on and off for years.", "Schizoaffective disorder, stable on medication until the prescription lapsed.", "Major depression following the death of a parent.", "Diagnosed ADHD and anxiety, with no treatment since leaving school.", "A traumatic brain injury from a car wreck and the mood problems that came with it.", "Bipolar II, diagnosed at the county health department two years ago."], rng: &rng)
        case .both: treatmentDetail = "Co-occurring: a substance use disorder layered on untreated depression."
        }

        // Life circumstances
        // Plans and supporters fit the person: age, work, and whether the partner is the victim.
        let age = defendant.age
        let job = defendant.occupation.lowercased()
        let current = defendant.profile?.currentJob
        let working = DefendantProfile.isWork(job) && (defendant.profile == nil || current != nil)
        var plans = ["Moving in with family in {HOOD}, away from the people involved in this case."]
        if age < 50 { plans += ["A job offer from a roofing company in {HOOD}, starting the Monday after sentencing.",
                                "Enrollment in the welding program at Hollis Community College this spring."] }
        if working { plans.append("Return to work as \((current?.title.lowercased() ?? job).withIndefiniteArticle). The employer wrote a letter.") }
        let family = defendant.profile
        let kids = family?.childCount ?? 0
        if age >= 60 && kids > 0 { plans.append("Living quietly at home, with a grown child checking in every day.") }
        let plan: String? = rng.chance(0.6) ? fill(rng.pick(plans)) : nil
        let indigent = publicDefender ? rng.chance(0.85) : rng.chance(0.2)
        let partnerIsVictim = t.victimDies && t.category == .family
            || ["spouse", "wife", "husband", "partner"].contains { word in t.summaries.contains { $0.contains("{D.his} \(word), {V") } }
            || defendant.profile?.familyIsVictim == true
        var supporters = ["My client's family and their pastor are in the gallery today.",
                          "A former employer drove in from Raleigh to be here."]
        // Only people the profile says exist come to court.
        let partner = !partnerIsVictim && (family?.married == true || family?.partnered == true)
        if partner && kids > 0 && age < 60 { supporters.append("My client's \(family?.married == true ? "spouse" : "partner") is here, along with my client's children.") }
        else if partner { supporters.append("My client's \(family?.married == true ? "spouse" : "partner") is in the gallery today.") }
        else if kids > 0 && age < 60 && !partnerIsVictim { supporters.append("My client's children are here with their grandmother.") }
        if age < 35 { supporters.append("The client's grandmother, who raised them, is in the second row.") }
        if age >= 60 && kids > 0 && !partnerIsVictim { supporters.append("My client's grown children are here today.") }
        let support: String? = rng.chance(0.6) ? rng.pick(supporters) : nil
        let discovery: String? = rng.chance(0.25) ? Variety.pick([
            "The State Crime Laboratory report arrived late; we turned it over nine days before trial.",
            "A supplemental police report surfaced last week and was disclosed immediately.",
            "Body camera footage from a second officer was located and disclosed on Friday.",
        "A second witness statement was found in the file and handed over yesterday.",
        "The chain-of-custody log was corrected and re-served on Monday.",
        "Cell tower records from the carrier arrived this week and have been provided to the defense.",
        "A photo array that had been left out of the first discovery packet was turned over Thursday.",
        "A supplemental lab note was filed late and disclosed within a day of receipt.",
        "Jail call recordings were located last week and delivered to defense counsel."
        ], rng: &rng) : nil

        let hiddenMitigatorPool = [
            "The defendant voluntarily acknowledged wrongdoing at an early stage of the criminal process",
            "The defendant supports the defendant's family",
            "The defendant has been a person of good character or has had a good reputation in the community",
            "The defendant has successfully completed a substance abuse program while in custody",
            "The defendant was suffering from a mental condition that significantly reduced culpability"
        ].filter { !mitigating.contains($0) }
        let hiddenAggravatorPool = [
            "The defendant committed the offense while on pretrial release on another charge",
            "The defendant attempted to contact a State's witness from the jail",
            "The defendant has been found in willful violation of probation within the past 10 years"
        ]

        let violent = t.category == .violent || t.category == .robbery

        // Sometimes the parties reach a deal and present it to the court before trial.
        var arrangementPresented = false
        var arrangementLawID: String?
        var arrangementTerms: String?
        var arrangementHabitual: Bool?
        var arrangementKind: String?
        // A written case is meant to be tried, so it never arrives as a negotiated plea.
        if t.story == nil && pleaOffer != nil && rng.chance(0.3) {
            arrangementPresented = true
            let pleaLaw = primary.lesserLaw ?? primary.law
            arrangementLawID = pleaLaw.id
            let pleaFelony = pleaLaw.ncClass?.isFelony ?? false
            var dismissed = charges.count > 1 ? " The State will dismiss the remaining counts." : ""
            if habitual {
                if pleaFelony && rng.chance(0.5) {
                    arrangementHabitual = true
                    dismissed += " The defendant admits habitual felon status and will be sentenced as a habitual felon."
                } else {
                    arrangementHabitual = false
                    dismissed += " The State will dismiss the habitual felon indictment."
                }
            }
            let probationTerms = restitution > 0
                ? "a suspended sentence with supervised probation and \(restitution.formatted(.currency(code: "USD").precision(.fractionLength(0)))) in restitution"
                : "a suspended sentence with supervised probation"
            let bottom = pleaFelony ? "a sentence at the bottom of the presumptive range" : "a sentence at the low end of the authorized range"
            // Only recommendations the punishment chart allows for the class pleaded to (as a habitual felon, if admitted).
            var pleaClass = pleaLaw.ncClass
            if arrangementHabitual == true, let cls = pleaClass { pleaClass = StructuredSentencing.habitualClass(for: cls) }
            var kinds = ["open"]
            if hasRanges(pleaClass) { kinds.append("bottom") }
            if canSuspend(pleaClass) { kinds.append("suspended") }
            let kind = rng.pick(kinds)
            arrangementKind = kind
            let withdrawNote = " If the court decides on a harsher sentence, the defendant may withdraw the plea (G.S. 15A-1024)."
            switch kind {
            case "bottom":
                arrangementTerms = "The defendant will plead guilty to \(pleaLaw.title).\(dismissed) The State recommends \(bottom).\(withdrawNote)"
            case "suspended":
                arrangementTerms = "The defendant will plead guilty to \(pleaLaw.title).\(dismissed) The parties jointly recommend \(probationTerms).\(withdrawNote)"
            default:
                arrangementTerms = "The defendant will plead guilty to \(pleaLaw.title).\(dismissed) Sentencing is left to the discretion of the court."
            }
            pleaRejection = nil
        }

        // Notice, disputed priors, and the posture below
        let probationNotice: Bool? = defendant.probation == nil ? nil : rng.chance(0.75)
        var disputedID: UUID?
        var disputedReason: String?
        if !defendant.priors.isEmpty && rng.chance(0.2) {
            let prior = rng.pick(defendant.priors.filter { !$0.fromThisCourt }.isEmpty ? defendant.priors : defendant.priors.filter { !$0.fromThisCourt })
            disputedID = prior.id
            disputedReason = Variety.pick([
                "The State's only proof of the \(prior.year) \(prior.offense) conviction is a DCI printout. My client says that was a cousin with the same name, and the date of birth on the printout is off by a year.",
                "The \(prior.year) \(prior.offense) in \(prior.county) was a plea without counsel, Judge, and there's no waiver of counsel in the file.",
                "We dispute the \(prior.year) \(prior.offense). The State has no judgment, just a line in a statewide database, and the file number doesn't match.",
            "The \(prior.year) \(prior.offense) was resolved by a waiver form signed without a lawyer present, and the form is missing a page.",
            "My client doesn't recall a \(prior.year) \(prior.offense) conviction in \(prior.county). We ask the State to produce a certified judgment.",
            "The \(prior.year) \(prior.offense) was dismissed after a deferred prosecution, Judge, and the State is counting it anyway.",
            "The record of the \(prior.year) \(prior.offense) shows the wrong class of offense, and without a certified copy we can't accept it.",
            "We object to the \(prior.year) \(prior.offense). The only paperwork is a computer entry, and the name is spelled differently from my client's.",
            "The State hasn't shown the \(prior.year) \(prior.offense) was ever entered as a judgment."
            ], rng: &rng)
        }
        var districtSentence: String?
        if !isFelony, let cls = primary.law.ncClass {
            // Within the chart for the class and record level: no more days than allowed, and active only where permitted.
            let cell = StructuredSentencing.misdemeanorCell(cls, level: record.misdemeanorLevel)
            let wanted = cls == .misdA1 ? rng.int(30...75) : (cls == .misd1 ? rng.int(20...45) : rng.int(10...30))
            let days = min(wanted, cell?.maxDays ?? wanted)
            let activeAllowed = cell?.dispositions.contains(.active) ?? true
            districtSentence = rng.chance(0.5) || !activeAllowed
                ? "\(days) day\(days == 1 ? "" : "s") suspended, 12 months supervised probation"
                : "\(days) day\(days == 1 ? "" : "s") active"
        }

        return CaseBackground(
            pleaOffer: pleaOffer,
            pleaRejection: pleaRejection,
            custodyDays: custodyDays,
            bondStatus: bondStatus,
            restitution: restitution,
            restitutionBasis: basis,
            victimStance: stance,
            victimStanceDetail: stanceDetail,
            treatmentNeed: need,
            treatmentDetail: treatmentDetail,
            treatmentBedAvailable: rng.chance(0.5),
            employmentPlan: plan,
            indigent: indigent,
            supportPeople: support,
            willTestify: rng.chance(defendant.priors.contains { $0.ncClass.isFelony } ? 0.45 : 0.7),
            discoveryIssue: discovery,
            stateObjectsToASR: rng.chance(violent ? 0.7 : 0.3),
            hiddenMitigator: rng.chance(0.7) && !hiddenMitigatorPool.isEmpty ? rng.pick(hiddenMitigatorPool) : nil,
            hiddenAggravator: rng.chance(0.4) ? rng.pick(hiddenAggravatorPool) : nil,
            attorneyFeeEstimate: isFelony ? rng.int(15...45) * 100 : rng.int(3...8) * 100,
            arrangementPresented: arrangementPresented,
            arrangementLawID: arrangementLawID,
            arrangementTerms: arrangementTerms,
            arrangementHabitual: arrangementHabitual,
            probationPointNotice: probationNotice,
            disputedPriorID: disputedID,
            disputedPriorReason: disputedReason,
            stateJoinsDischarge: stance == .wantsMaximum ? false : rng.chance(t.hasVictim ? 0.4 : 0.65),
            districtCourtSentence: districtSentence,
            arrangementKind: arrangementKind,
            stateConsentsNoContest: !t.hasVictim && rng.chance(0.6)
        )
    }

    /// Whether a written case says anywhere outside its sentencing factors that the defendant has no record
    /// (a witness's "never been in trouble", a "No Prior History" exhibit, a summary's "with no record").
    static func storyClaimsCleanRecord(_ t: CaseTemplate) -> Bool {
        guard let story = t.story else { return false }
        var text: [String] = t.summaries + t.prosecutionTheory + t.defenseTheory + t.victimImpacts + t.allocutions
        text += (t.prosecutionEvidence + t.defenseEvidence).flatMap { [$0.title, $0.detail] }
        for seed in t.prosecutionWitnesses + t.defenseWitnesses {
            text += seed.direct + seed.cross
            for line in seed.exam { text += line.questions + line.answers }
        }
        for line in story.defendantExam { text += line.questions + line.answers }
        text += story.timeline.map(\.1)
        text += [story.howIdentified, story.prosecutionOpening, story.defenseOpening, story.prosecutionClosing, story.defenseClosing]
        text += [story.background, story.family].compactMap { $0 }
        let pattern = #"\b(no|clean|spotless) (prior )?(criminal )?(record|history|convictions?|arrests?)\b(?! of)|never been (arrested|in trouble|charged|convicted)|first[- ]offen|first-time offender|first time in (a )?court"#
        return text.contains { $0.regexRange(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }
    }

    /// The defendant's age and job as the story's own text gives them ("{D}, seventeen, shot...", "{D}, a hospital nurse, ..."), so the
    /// file shows the same person the story is about.
    nonisolated(unsafe) private static var storyFactsCache: [String: (age: Int?, occupation: String?)] = [:]

    static func storyDefendantFacts(_ t: CaseTemplate) -> (age: Int?, occupation: String?) {
        guard t.story != nil, let summary = t.summaries.first else { return (nil, nil) }
        if let cached = storyFactsCache[t.key] { return cached }
        var age: Int? = nil
        var job: String? = nil
        let words: [String: Int] = ["thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19, "twenty": 20,
                                    "twenty-one": 21, "twenty-two": 22, "twenty-three": 23, "twenty-four": 24, "twenty-five": 25]
        if let regex = try? NSRegularExpression(pattern: #"\{D\}, (?:an? )?([a-z\-]+|[0-9]{2})(?:-year-old)?[,.]"#) {
            let range = NSRange(summary.startIndex..., in: summary)
            if let m = regex.firstMatch(in: summary, range: range), let r = Range(m.range(at: 1), in: summary) {
                let token = String(summary[r]).replacingOccurrences(of: "-year-old", with: "")
                age = words[token] ?? Int(token)
            }
        }
        if age == nil, let regex = try? NSRegularExpression(pattern: #"\{D(?:\.He)?\} (?:is|was) ([0-9]{2})\b"#), let m = regex.firstMatch(in: summary, range: NSRange(summary.startIndex..., in: summary)), let r = Range(m.range(at: 1), in: summary) { age = Int(summary[r]) }
        let nouns = ["nurse", "aide", "contractor", "foreman", "operator", "technician", "clerk", "bookkeeper", "treasurer", "server", "caregiver", "coach",
                     "bondsman", "valet", "receptionist", "attendant", "manager", "pastor", "professor", "teacher", "mechanic", "guard", "cashier",
                     "electrician", "carpenter", "plumber", "roofer", "landscaper", "bartender", "cook", "chef", "pharmacist", "farmer", "accountant",
                     "lawyer", "hygienist", "secretary", "paramedic", "analyst", "engineer", "dealer", "broker", "banker", "vendor", "instructor",
                     "trainer", "janitor", "custodian", "laborer", "welder", "painter", "babysitter", "landlord", "owner", "student", "driver",
                     "detective", "sergeant", "deputy", "therapist", "prop master", "orderly", "doorman", "beekeeper", "builder", "director", "caretaker",
                     "surgeon", "trucker", "payroll lead", "cleaner", "promoter", "organizer", "preacher", "healer", "farm hand", "captain", "practitioner",
                     "executor", "trustee", "deacon", "usher", "baker", "novelist", "billing rep", "shift lead", "house sitter", "day care worker", "funeral home worker", "tree worker"]
        let pattern = #"\{D\}, (?:an? |the )([a-z][a-z' \-]{2,40}?)(?=,| who| at| for| of| in| on| from| with|\.| used| took| sold| was| had| ran| said)"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(summary.startIndex..., in: summary)
            if let m = regex.firstMatch(in: summary, range: range), let r = Range(m.range(at: 1), in: summary) {
                let phrase = String(summary[r])
                let blocked = ["former", "ex-", "fired", "volunteer", "elderly", "neighbor", "parent", "tenant", "customer", "coworker", "roommate", "acquaintance", "year-old"]
                if nouns.contains(where: { phrase.hasSuffix($0) }), !blocked.contains(where: { phrase.contains($0) }), phrase != "owner" { job = phrase }
            }
        }
        if job == nil, let regex = try? NSRegularExpression(pattern: #"\{D\}, who (?:runs|owns|operates|ran) an? ([a-z' \-]{3,40}?)(?=,|\.| and| in| on| at)"#) {
            let range = NSRange(summary.startIndex..., in: summary)
            if let m = regex.firstMatch(in: summary, range: range), let r = Range(m.range(at: 1), in: summary) { job = String(summary[r]) + " owner" }
        }
        storyFactsCache[t.key] = (age, job)
        return (age, job)
    }

    /// What a written story says about the defendant's record, so the record that is drawn can't contradict it: a habitual
    /// DWI case needs at least three DWI convictions, "six prior DWI convictions" needs six, "a felony conviction" needs a felony.
    struct RecordNeeds: Equatable {
        var dwi = 0
        var felony = false
        var anyPrior = false
        var isNone: Bool { dwi == 0 && !felony && !anyPrior }
    }

    nonisolated(unsafe) private static var recordNeedsCache: [String: RecordNeeds] = [:]

    static func recordNeeds(_ t: CaseTemplate) -> RecordNeeds {
        guard t.story != nil else { return RecordNeeds() }
        if let cached = recordNeedsCache[t.key] { return cached }
        var needs = RecordNeeds()
        // A serving officer has no record at all (a conviction bars certification); a record in the text is someone else's.
        let officerDefendant = !t.occupations.isEmpty && t.occupations.allSatisfy { CaseComplexity.isLawEnforcement($0) }
        if !officerDefendant && !storyClaimsCleanRecord(t) {
            var text: [String] = t.summaries + [t.specification] + t.prosecutionTheory
            text += (t.prosecutionEvidence + t.defenseEvidence).flatMap { [$0.title, $0.detail] }
            for seed in t.prosecutionWitnesses + t.defenseWitnesses {
                for line in seed.exam { text += line.questions + line.answers }
            }
            if let story = t.story {
                for line in story.defendantExam { text += line.questions + line.answers }
                text += [story.prosecutionOpening, story.prosecutionClosing]
            }
            // A follow-up's own earlier case is a real one in this court, not a record the story has to invent.
            let joined = text.joined(separator: " ")
                .replacingOccurrences(of: "\\\"", with: "")
                .replacingOccurrences(of: #"After \{DL\}'s case in this court[^.]*\."#, with: "", options: .regularExpression)
            let words: [String: Int] = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12]
            let number = "(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|[0-9]+)"
            if t.primaryLaw == "habitualDWI" { needs.dwi = 3 }
            if t.primaryLaw == "felonFirearm" || t.secondary.contains(where: { $0.lawID == "felonFirearm" }) { needs.felony = true }
            let dwiPattern = "\\b" + number + " (?:or more )?(?:prior|previous|earlier) (?:DWI|DUI|impaired[- ]driving)"
            if let regex = try? NSRegularExpression(pattern: dwiPattern, options: .caseInsensitive) {
                for match in regex.matches(in: joined, range: NSRange(joined.startIndex..., in: joined)) where match.numberOfRanges > 1 {
                    if let r = Range(match.range(at: 1), in: joined) {
                        let word = String(joined[r]).lowercased()
                        needs.dwi = max(needs.dwi, words[word] ?? Int(word) ?? 0)
                    }
                }
            }
            let felonyPattern = #"\b(?:prior felony|previous felony|felony conviction|convicted felon|felon in possession|felony record|prior felon)"#
            if joined.regexRange(of: felonyPattern, options: [.regularExpression, .caseInsensitive]) != nil { needs.felony = true }
            // A bare "prior convictions" counts only where the story speaks of its defendant, not in a witness's own history.
            let anyPattern = #"\b(?:prior|previous|earlier) (?:conviction|convictions|record|criminal record)\b"#
            let ownText = (t.summaries + [t.specification] + t.prosecutionTheory).joined(separator: " ")
            if ownText.regexRange(of: anyPattern, options: [.regularExpression, .caseInsensitive]) != nil { needs.anyPrior = true }
        }
        recordNeedsCache[t.key] = needs
        return needs
    }

    /// Whether a story about a defendant of a stated age or job can be about this person.
    static func storyFitsPerson(_ t: CaseTemplate, person: PersonRecord, on date: Date) -> Bool {
        let facts = storyDefendantFacts(t)
        if let age = facts.age, abs(person.age(on: date) - age) > 1 { return false }
        // Someone barred from a trade by an earlier conviction is not a nurse, teacher or deputy in a new story.
        if let action = person.licenseAction, action.revoked, let wanted = facts.occupation, let trade = StoryProfiler.trade(for: wanted), trade.title == action.trade { return false }
        if let job = facts.occupation {
            let mine = person.occupation.lowercased(), wanted = job.lowercased()
            let same = mine.contains(wanted) || wanted.contains(mine)
            if t.occupations.isEmpty { if !same { return false } }
            // A story whose defendant is named by a trade belongs only to someone who works in it.
            else if !same && !t.occupations.contains(where: { mine.contains($0.lowercased()) || $0.lowercased().contains(mine) }) { return false }
        }
        return true
    }

    /// Whether a record already on file (a returning defendant's) already says what the story says.
    static func recordNeedsMet(_ t: CaseTemplate, priors: [PriorConviction]) -> Bool {
        let needs = recordNeeds(t)
        if needs.isNone { return true }
        let dwis = priors.filter { $0.offense.lowercased().contains("impaired") || $0.offense.lowercased().contains("dwi") }.count
        if dwis < needs.dwi { return false }
        if needs.felony && !priors.contains(where: { $0.ncClass.isFelony }) { return false }
        if needs.anyPrior && priors.isEmpty { return false }
        return true
    }

    /// How long an active prior sentence kept the person in custody, in months, at its longest ("8–19 months active" is 19).
    static func activeMonths(_ sentence: String) -> Int? {
        if sentence.contains("Life") { return 600 }
        guard sentence.contains("active"), let r = sentence.range(of: #"[0-9]+(?:–[0-9]+)? (?:months?|days?) active"#, options: .regularExpression) else {
            return sentence.contains("active") ? 12 : nil
        }
        let part = String(sentence[r])
        let numbers = part.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
        let top = numbers.max() ?? 12
        return part.contains("days") ? max(1, Int((Double(top) / 30).rounded(.up))) : top
    }

    /// A new defendant is not still serving an old sentence on the day of the arrest: every active prior ended at least a year before
    /// the earliest day the new crime could have happened. One too recent is moved earlier, or was suspended instead.
    static func releaseBeforeArrest(_ priors: inout [PriorConviction], byYear arrestYear: Int, earliest: Int, rng: inout SeededRNG) {
        for i in priors.indices {
            guard let months = activeMonths(priors[i].sentence) else { continue }
            let limit = arrestYear - max(1, Int((Double(months) / 12).rounded(.up))) - 1
            guard priors[i].year > limit else { continue }
            if earliest <= limit {
                priors[i].year = rng.int(earliest...limit)
            } else {
                let sentence = priors[i].sentence
                priors[i].sentence = sentence.contains("Life") ? "Prayer for judgment continued"
                    : sentence.replacingOccurrences(of: " active", with: sentence.contains("days") ? " suspended, 12 months probation" : " suspended, 24 months probation")
            }
        }
        priors.sort { $0.year < $1.year }
        // And nobody is convicted of something new while still in prison on an earlier sentence: a prior dated inside an earlier
        // active term is moved to the year of release, or was a suspended sentence.
        var freeFrom = 0
        for i in priors.indices {
            if priors[i].year < freeFrom {
                let months = activeMonths(priors[i].sentence)
                let years = months.map { max(1, Int((Double($0) / 12).rounded(.up))) } ?? 0
                if freeFrom + years + 1 <= arrestYear {
                    priors[i].year = freeFrom
                } else if months != nil {
                    let sentence = priors[i].sentence
                    priors[i].sentence = sentence.contains("Life") ? "Prayer for judgment continued"
                        : sentence.replacingOccurrences(of: " active", with: sentence.contains("days") ? " suspended, 12 months probation" : " suspended, 24 months probation")
                }
            }
            if let months = activeMonths(priors[i].sentence) { freeFrom = max(freeFrom, priors[i].year + max(1, Int((Double(months) / 12).rounded(.up)))) }
        }
        priors.sort { $0.year < $1.year }
    }

    private static func randomPriors(age: Int, year: Int, county: County, rng: inout SeededRNG) -> [PriorConviction] {
        // Records run the whole range: many people have none, some a conviction or two, and some a long history.
        let roll = Double.random(in: 0..<1, using: &rng)
        var count: Int
        if roll < 0.35 { count = 0 }
        else if roll < 0.60 { count = rng.int(1...2) }
        else if roll < 0.78 { count = rng.int(3...5) }
        else if roll < 0.92 { count = rng.int(6...10) }
        else { count = rng.int(11...18) }
        // A long record takes years to build: about one conviction a year since 17, at most.
        count = min(count, max(1, age - 17))
        guard count > 0, age >= 19 else { return [] }

        let earliest = year - max(1, min(age - 18, 20))
        let latest = year - 1
        guard earliest <= latest else { return [] }

        // Some records tell a story: a serial burglar, a repeat drunk driver, offenses that grew worse over the years.
        if let story = CriminalHistory.patterned(count: count, earliest: earliest, latest: latest, county: county, rng: &rng) { return story }
        var priors: [PriorConviction] = []
        for _ in 0..<count {
            var seed = rng.pick(GenericPools.priorSeeds)
            if let last = priors.last, rng.chance(0.15) {
                // Two convictions entered in the same session are two different offenses, not one listed twice.
                var tries = 0
                while seed.offense == last.offense && tries < 8 { seed = rng.pick(GenericPools.priorSeeds); tries += 1 }
                // Two convictions entered in the same session of court.
                let key = last.sessionKey ?? UUID().uuidString
                priors[priors.count - 1].sessionKey = key
                priors.append(PriorConviction(offense: seed.offense, ncClass: seed.ncClass, year: last.year,
                                              county: last.county, sentence: rng.pick(seed.sentences), sessionKey: key))
                continue
            }
            let where_ = rng.chance(0.55) ? county.name : rng.pick(GenericPools.otherCounties)
            priors.append(PriorConviction(offense: seed.offense, ncClass: seed.ncClass, year: rng.int(earliest...latest),
                                          county: where_, sentence: rng.pick(seed.sentences)))
        }
        // The same conviction is not on a sheet twice.
        var seen = Set<String>()
        priors = priors.filter { seen.insert("\($0.offense)|\($0.year)").inserted }
        return CriminalHistory.fixFelonFirearm(priors)
    }


    /// Which State witness is the victim, when the story's own summary and charge say who the victim is ("teller {V}",
    /// "{V}, the archivist", "{V}'s boat") and a witness's role says the same. Nil when no witness plainly is.
    static func victimWitnessIndex(in t: CaseTemplate) -> Int? {
        guard t.hasVictim, t.story != nil else { return nil }
        let text = (t.summaries.first ?? "") + " " + t.specification
        var words = Set<String>()
        let generic: Set<String> = ["the", "and", "from", "with", "that", "this", "their", "defendant", "person", "victim", "man", "woman", "worker", "employee", "member"]
        func add(_ raw: String) {
            for w in raw.lowercased().components(separatedBy: CharacterSet.letters.inverted) where w.count >= 4 && !generic.contains(w) { words.insert(w) }
        }
        for pattern in [#"([A-Za-z]+(?: [A-Za-z]+)?) \{V\}(?!')"#, #"\{V\}, (?:the |a |an )?([A-Za-z]+(?: [A-Za-z]+)?)[,.;]"#, #"\{V\}'s ([A-Za-z]+)"#] {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) where match.numberOfRanges > 1 {
                if let r = Range(match.range(at: 1), in: text) { add(String(text[r])) }
            }
        }
        // "a jewelry store owned by {V}": the owner is the victim, and the witness who speaks as the owner is that person.
        if text.contains("owned by {V}") || text.contains("belonging to {V}") || text.contains("operated by {V}") { words.insert("owner") }
        guard !words.isEmpty else { return nil }
        for (index, seed) in t.prosecutionWitnesses.enumerated() where seed.name == nil && seed.lay && !seed.exam.isEmpty {
            let examText = seed.exam.flatMap { $0.questions + $0.answers }.joined(separator: " ")
            if ["{V}", "{VL}", "{VF}", "{V."].contains(where: { examText.contains($0) }) { continue }
            let role = seed.role.lowercased()
            if words.contains(where: { role.contains($0) }) { return index }
            // The victim is a business or institution ("{V}, a jewelry store"): its owner or head is the one who testifies for it.
            let orgNouns: Set<String> = ["store", "shop", "bakery", "restaurant", "pharmacy", "company", "church", "school", "hotel", "plant", "farm", "market",
                                         "bar", "club", "tavern", "retailer", "business", "firm", "garage", "studio", "clinic", "library", "society", "district", "county", "town", "bank", "inn", "motel", "cafe", "diner", "dealership"]
            if !words.isDisjoint(with: orgNouns), ["owner", "proprietor", "director", "president", "principal", "pastor", "administrator", "band director", "archivist", "librarian"].contains(where: { role.contains($0) }) { return index }
        }
        return nil
    }

    private static func makeWitness(_ seed: WitnessSeed, side: Side, fill: TextFiller,
                                    rng: inout SeededRNG, used: inout Set<String>, impeach: Bool = true,
                                    regulars: [String: String] = [:], residents: [ResidentRef] = [], hood: String = "",
                                    reserved: Set<String> = []) -> Witness {
        var name: String
        var recalled: String?
        let roleFill = fill
        if let token = seed.name {
            name = fill(token)
        } else if let key = Gazetteer.regularKey(forRole: fill(seed.role)), let regular = regulars[key], !used.contains(regular) {
            // The county's medical examiner, lab analysts and ER doctor are the same people case after case.
            name = regular
            used.insert(regular)
        } else {
            // A role that names a woman or a man ("the victim's mother", "{DL}'s brother") gets a name to match.
            let role = " " + fill(seed.role).lowercased() + " "
            func says(_ words: [String]) -> Bool { words.contains { role.regexRange(of: "\\b\($0)\\b", options: .regularExpression) != nil } }
            let female = says(["mother", "sister", "daughter", "wife", "girlfriend", "aunt", "niece", "grandmother", "granddaughter",
                               "stepmother", "stepdaughter", "woman", "mom", "widow", "fiancée"])
            let male = says(["father", "brother", "son", "husband", "boyfriend", "uncle", "nephew", "grandfather", "grandson",
                             "stepfather", "stepson", "man", "dad", "widower", "fiancé"])
            let gender: Gender? = female && !male ? .female : (male && !female ? .male : nil)
            // Someone the court has seen before, when the role fits them: the same bartender, a neighbor from that town.
            if seed.lay, let known = Residents.pick(for: fill(seed.role), gender: gender, town: hood, from: residents, used: used, rng: &rng) {
                name = known.name
                used.insert(known.name)
                recalled = known.lastCaption
            } else {
                // A new face never shares a name with someone the court already knows.
                let known = Set(residents.map(\.name)).union(reserved)
                let fresh = NameBank.person(using: &rng, excluding: &used, gender: gender, avoiding: known)
                name = fresh
            }
        }
        // Family share the family name, and call their own people by first name.
        var fill = fill
        let rawRole = seed.role
        let kin = #"^\{(VL|DL)\}'s ((teenage|adult|older|younger|eldest|youngest|grown|teen) )?(parent|parents|mother|father|sibling|brother|sister|son|daughter|child|adult child|adult son|adult daughter|younger sibling|older sibling|older brother|younger brother|older sister|younger sister)\b"#
        let close = #"^\{(VL|DL)\}'s (partner|spouse|wife|husband|girlfriend|boyfriend|fiancée|fiancé|grandmother|grandfather|grandparent|aunt|uncle|cousin|niece|nephew|best friend)\b"#
        if seed.name == nil, let m = rawRole.regexRange(of: kin, options: .regularExpression) ?? rawRole.regexRange(of: close, options: .regularExpression) {
            let who = rawRole[m].hasPrefix("{VL}") ? "V" : "D"
            if rawRole.regexRange(of: kin, options: .regularExpression) != nil, let first = name.split(separator: " ").first {
                name = "\(first) \(fill("{\(who)L}"))"
                used.insert(name)
            }
            fill.values["\(who)L"] = fill.values["\(who)F"]
        }
        var cross = fill(seed.cross)
        var weight = seed.weight
        let isVictim = seed.name == "{V}"
        if impeach && seed.lay && rng.chance(0.45) {
            let pool = (side == .prosecution ? GenericPools.prosecutionImpeachments : GenericPools.defenseImpeachments)
                .filter { !isVictim || $0.victimSafe }
            let impeachment = rng.pick(pool)
            cross.append(fill(impeachment.text))
            weight = max(0, weight - impeachment.penalty)
        }
        var witness = Witness(name: name, role: roleFill(seed.role), calledBy: side, direct: fill(seed.direct), cross: cross, weight: weight,
                              lay: seed.lay)
        if !seed.exam.isEmpty {
            let opposing: Side = side == .prosecution ? .defense : .prosecution
            let versions = seed.exam.map { max($0.answers.count, $0.questions.count) }.max() ?? 1
            let version = rng.int(0...(max(1, versions) - 1))
            // A short examination keeps every line it has.
            let keepAll = seed.exam.count <= 3
            var exchanges = seed.exam.filter { keepAll || !$0.optional || rng.chance(0.6) }.map { line in
                TestimonyExchange(phase: line.phase, examiner: line.phase == .cross ? opposing : side,
                                  question: roleFill(line.question(version)), answer: fill(line.answer(version)))
            }
            // A witness with only a question or two gets a fuller examination from what the case already says
            // about them: who they are, their own account, and the point the other side presses on cross.
            if exchanges.count < 4 {
                let said = Set(exchanges.map { $0.answer })
                // "Victim's mother" → "the victim's mother"; "Lead detective" → "the lead detective".
                let role = witness.role
                let lowerRole = role.prefix(1).lowercased() + role.dropFirst()
                let who = ["victim's", "defendant's", "the ", "lead ", "first ", "responding ", "chief ", "head "].contains { lowerRole.hasPrefix($0) }
                    ? (lowerRole.hasPrefix("the ") ? lowerRole : "the " + lowerRole)
                    : Testimony.withArticle(role)
                let official = Testimony.isOfficial(witness.role)
                var direct: [TestimonyExchange] = [
                    TestimonyExchange(phase: .direct, examiner: side, question: "Please tell the court who you are.",
                                      answer: "\"\(name). I'm \(who).\"")
                ]
                for line in witness.direct where !said.contains(line) && !line.isEmpty {
                    direct.append(TestimonyExchange(phase: .direct, examiner: side,
                                                    question: official ? "What did your work in this case show?" : "In your own words, what happened?",
                                                    answer: line))
                    break
                }
                exchanges.insert(contentsOf: direct.prefix(max(1, 4 - exchanges.count)), at: 0)
                if !exchanges.contains(where: { $0.phase == .cross }) {
                    for line in seed.cross.map({ fill($0) }) where !said.contains(line) {
                        if let question = Testimony.leadingQuestion(from: line, rng: &rng) {
                            let at = exchanges.firstIndex { $0.phase == .redirect } ?? exchanges.count
                            exchanges.insert(TestimonyExchange(phase: .cross, examiner: opposing, question: question, answer: line), at: at)
                            break
                        }
                    }
                }
            }
            // A generic credibility problem drawn on cross shows up as a narrated moment before redirect.
            let extra = cross.count > seed.cross.count ? cross.last : nil
            if let extra {
                let insertAt = exchanges.firstIndex { $0.phase == .redirect } ?? exchanges.count
                exchanges.insert(TestimonyExchange(phase: .cross, examiner: opposing, question: "", answer: extra), at: insertAt)
            }
            // A witness who has been here before says so.
            if let recalled {
                let at = exchanges.firstIndex { $0.phase != .direct } ?? exchanges.count
                exchanges.insert(TestimonyExchange(phase: .direct, examiner: side, question: "Have you testified in this courtroom before?",
                                                   answer: "\"Yes. In \(recalled).\""), at: min(at, 1))
            }
            exchanges = Testimony.withoutRepeats(exchanges)
            witness.exchanges = exchanges
            witness.direct = exchanges.filter { $0.phase == .direct }.map(\.answer)
            witness.cross = exchanges.filter { $0.phase != .direct }.map(\.answer)
        }
        return witness
    }

    private static func makeMotion(_ seed: MotionSeed, target: UUID?, targetTitle: String?, fill: TextFiller) -> Motion {
        let item = targetTitle.map { "\"\($0)\"" } ?? "the case"
        let defense: String
        let prosecution: String
        switch seed.kind {
        case .suppressSearch:
            defense = "The defense moves under G.S. 15A-974 to suppress \(item) as the product of an unconstitutional search."
            prosecution = "The State contends the search was lawful, or that an exception to the warrant requirement applies."
        case .suppressStatement:
            defense = "The defense moves to suppress \(item), arguing it was obtained in violation of the defendant's constitutional rights."
            prosecution = "The State contends the statement was voluntary and lawfully obtained."
        case .dismissSpeedyTrial:
            defense = "The defense moves to dismiss all charges for violation of the right to a speedy trial."
            prosecution = "The State contends the delay was justified and caused no prejudice."
        case .suppressIdentification:
            defense = "The defense moves to suppress \(item) and any in-court identification as the product of an unnecessarily suggestive procedure."
            prosecution = "The State contends the procedure was proper and the identification is reliable under the totality of the circumstances."
        case .excludePriorActs:
            defense = "The defense moves in limine to exclude \(item) under Rules 404(b) and 403."
            prosecution = "The State contends the evidence is admissible for a proper purpose: motive, intent, plan, or identity."
        case .dismissIndictment:
            defense = "The defense moves to dismiss the count as facially defective (G.S. 15A-924, 15A-954)."
            prosecution = "The State contends the indictment alleges every element and gave the defendant fair notice."
        }
        return Motion(kind: seed.kind, facts: fill(seed.facts), defenseArgument: defense, prosecutionResponse: prosecution,
                      targetEvidenceID: target, shouldGrant: seed.shouldGrant, appellateNote: fill(seed.explanation),
                      doctrineIDs: seed.doctrines)
    }

    /// What the indictment adds when it charges a series: the other incidents and, where they have one, their victims.
    private static func seriesSummary(count: Int, victims: [String], defendant: Defendant) -> String {
        let others = count - 1
        let people = victims.isEmpty ? "" : " The other incidents involved " + victims.prefix(4).joined(separator: ", ") + (victims.count > 4 ? ", and others" : "") + "."
        return " The grand jury also indicted \(defendant.name) on \(others) similar incident\(others == 1 ? "" : "s") over the following months, each charged as its own count." + people
    }

    private static func lastName(_ name: String) -> String {
        name.components(separatedBy: " ").last ?? name
    }
}

extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
