import Foundation

/// How much the State has against the defendant, measured the way a trial measures it: the weight of its admissible evidence
/// against what the charge requires. A case well short of the threshold has no probable cause worth the name and no real hope of
/// conviction: the defense moves to dismiss, and the judge decides.
enum CaseSoundness {
    case sound, thin, weak

    static func of(_ c: CourtCase) -> CaseSoundness {
        let strength = Judgment.stateStrength(c)
        guard let gap = c.charges.map({ strength - $0.threshold }).max() else { return .sound }
        return gap <= -2 ? .weak : (gap == -1 ? .thin : .sound)
    }

    /// "is" for one exhibit, "are" for several, so the sentence agrees with the list.
    static func be(_ c: CourtCase) -> String { c.evidence.filter { $0.side == .prosecution }.count > 1 ? "are" : "is" }

    /// The State's evidence in the words of its exhibits: "the call recording and the prepaid phone".
    static func evidence(_ c: CourtCase) -> String {
        let titles = c.evidence.filter { $0.side == .prosecution }.prefix(3).map { "the " + $0.title.lowercased() }
        switch titles.count {
        case 0: return "nothing the court has seen"
        case 1: return titles[0]
        case 2: return titles[0] + " and " + titles[1]
        default: return titles.dropLast().joined(separator: ", ") + ", and " + titles.last!
        }
    }
}
