import Foundation

/// The reference behind the Law Library's bond chart: what the county's bond schedule (G.S. 15A-535) sets for each class of
/// offense, and the ranges the State and defense argue from once the record and missed court dates are added. The figures come
/// from the same schedule the hearings use, so the chart and the cards agree.
struct BondGuideRow: Identifiable {
    var id: String { cls.rawValue }
    let cls: NCClass
    /// "Class H felony", "Class 1 misdemeanor".
    let label: String
    /// The county schedule amount.
    let schedule: Int
    /// A clean record, nothing missed: the usual secured range.
    let clean: ClosedRange<Int>
    /// A violent charge against a person, no record.
    let violent: ClosedRange<Int>
    /// Two prior felonies and a missed court date.
    let withRecord: ClosedRange<Int>
    /// Where an unsecured bond is the usual ask (non-violent, no record), nil above that.
    let unsecured: ClosedRange<Int>?
    let examples: [String]
}

enum BondGuide {
    static let felonyClasses: [NCClass] = [.A, .B1, .B2, .C, .D, .E, .F, .G, .H, .I]
    static let misdemeanorClasses: [NCClass] = [.misdA1, .misd1, .misd2, .misd3]

    static func row(_ cls: NCClass) -> BondGuideRow {
        let base = Double(CalendarCalls.bondBase(cls))
        let severity = cls.severity
        // The violent floor: a violent charge against a person is never set below a Class 1 misdemeanor's figure.
        let violentBase = severity > NCClass.I.severity ? max(base, 2_500) : base
        func range(_ b: Double, _ factor: Double) -> ClosedRange<Int> {
            let low = CalendarCalls.roundBond(min(1_000_000, b * factor * 0.85))
            let high = CalendarCalls.roundBond(min(1_000_000, b * factor * 1.2))
            return low...max(low, high)
        }
        var unsecured: ClosedRange<Int>?
        if !cls.isFelony && cls != .A {
            let b = Double(min(CalendarCalls.bondBase(cls), 15_000))
            let low = CalendarCalls.roundBond(b * 0.2), high = CalendarCalls.roundBond(b * 0.8)
            unsecured = low...max(low, high)
        }
        let examples = LawLibrary.offenses.filter { $0.ncClass == cls }.map(\.title).sorted().prefix(4).map { $0 }
        return BondGuideRow(cls: cls, label: cls.isFelony ? "Class \(cls.rawValue) felony" : "Class \(cls.rawValue) misdemeanor",
                            schedule: CalendarCalls.bondBase(cls), clean: range(base, 1.0), violent: range(violentBase, 1.25),
                            withRecord: range(base, 2.0 * (cls == .A ? 1 : 1)), unsecured: unsecured, examples: examples)
    }

    static var rows: [BondGuideRow] { (felonyClasses + misdemeanorClasses).map(row) }

    static func money(_ n: Int) -> String { "$" + n.formatted() }
    static func text(_ r: ClosedRange<Int>) -> String { r.lowerBound == r.upperBound ? money(r.lowerBound) : "\(money(r.lowerBound))–\(money(r.upperBound))" }
}
