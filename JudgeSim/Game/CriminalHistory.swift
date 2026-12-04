import Foundation

/// The shape of a defendant's record. Most records are scattered, one conviction with no tie to the next, but some tell a story:
/// a serial burglar, someone who keeps getting into fights, a repeat drunk driver, or a person whose offenses grew worse year by year.
enum CriminalHistory {
    /// Offenses in rising order of seriousness.
    private static let ladders: [[String]] = [
        ["Misdemeanor Larceny", "Possession of Stolen Goods", "Felony Larceny", "Breaking or Entering", "Second-Degree Burglary", "Common Law Robbery"],
        ["Simple Assault", "Communicating Threats", "Assault with a Deadly Weapon", "Assault with a Deadly Weapon Inflicting Serious Injury"],
        ["Possession of Drug Paraphernalia", "Possession of Schedule II (cocaine)", "PWISD Cocaine"],
        ["Second-Degree Trespass", "Injury to Personal Property", "Breaking or Entering", "Second-Degree Burglary"],
        ["Misdemeanor Larceny", "Obtaining Property by False Pretenses", "Forgery of an Instrument"],
        ["Resisting a Public Officer", "Assault with a Deadly Weapon", "Possession of Firearm by a Felon"],
    ]
    /// Offenses a serial offender keeps coming back to, by kind.
    private static let specialties: [[String]] = [
        ["Misdemeanor Larceny", "Possession of Stolen Goods", "Felony Larceny", "Breaking or Entering"],
        ["Simple Assault", "Communicating Threats", "Assault with a Deadly Weapon", "Resisting a Public Officer"],
        ["Possession of Drug Paraphernalia", "Possession of Schedule II (cocaine)", "PWISD Cocaine"],
        ["Driving While Impaired"],
        ["Obtaining Property by False Pretenses", "Forgery of an Instrument", "Misdemeanor Larceny"],
    ]

    /// Possession of a firearm by a felon needs an earlier felony conviction; without one the entry is an ordinary weapons assault.
    static func fixFelonFirearm(_ priors: [PriorConviction]) -> [PriorConviction] {
        var out = priors.sorted { $0.year < $1.year }
        guard let swap = GenericPools.priorSeeds.first(where: { $0.offense == "Assault with a Deadly Weapon" }) else { return out }
        for i in out.indices where out[i].offense == "Possession of Firearm by a Felon" {
            if !out[..<i].contains(where: { $0.ncClass.isFelony && $0.year < out[i].year }) {
                out[i] = PriorConviction(offense: swap.offense, ncClass: swap.ncClass, year: out[i].year, county: out[i].county, sentence: swap.sentences[i % swap.sentences.count])
            }
        }
        var seen = Set<String>()
        return out.filter { seen.insert("\($0.offense)|\($0.year)").inserted }
    }

    private static func seeds(_ names: [String]) -> [GenericPools.PriorSeed] { names.compactMap { n in GenericPools.priorSeeds.first { $0.offense == n } } }

    /// A record of `count` convictions (two or more) that follows a pattern, or nil when this one should simply be scattered.
    static func patterned(count: Int, earliest: Int, latest: Int, county: County, rng: inout SeededRNG) -> [PriorConviction]? {
        guard count >= 2, earliest <= latest else { return nil }
        let roll = rng.int(0...99)
        guard roll < 60 else { return nil }
        func place(_ seed: GenericPools.PriorSeed, year: Int) -> PriorConviction {
            PriorConviction(offense: seed.offense, ncClass: seed.ncClass, year: year,
                            county: rng.chance(0.65) ? county.name : rng.pick(GenericPools.otherCounties), sentence: rng.pick(seed.sentences))
        }
        var years = (0..<count).map { _ in rng.int(earliest...latest) }.sorted()
        var out: [PriorConviction] = []
        if roll < 30 {
            // Escalation: each conviction the same kind of conduct but worse than the last.
            let ladder = seeds(rng.pick(ladders))
            guard ladder.count >= 2 else { return nil }
            for i in 0..<count {
                // Spread the steps across the ladder; a long record plateaus at the top rungs.
                let rung = min(ladder.count - 1, i * ladder.count / max(count, ladder.count))
                out.append(place(ladder[count <= ladder.count ? min(ladder.count - 1, i) : rung], year: years[i]))
            }
        } else {
            // Specialist: most of the record is one kind of offense.
            let pool = seeds(rng.pick(specialties))
            guard !pool.isEmpty else { return nil }
            for i in 0..<count {
                let seed = (i == 0 || rng.chance(0.75)) ? rng.pick(pool) : rng.pick(GenericPools.priorSeeds)
                out.append(place(seed, year: years[i]))
            }
            years.removeAll()
        }
        var seen = Set<String>()
        out = out.filter { seen.insert("\($0.offense)|\($0.year)").inserted }
        return fixFelonFirearm(out)
    }
}
