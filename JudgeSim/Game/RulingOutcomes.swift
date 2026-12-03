import Foundation

/// Where the judge's rulings went: for each kind of decision, what became of it. Outcomes only: no lists of people and no counts of
/// who came back, only what each kind of ruling led to.
struct RulingOutcomeGroup: Identifiable {
    var id: String { title }
    let title: String
    let icon: String
    let rows: [(label: String, value: String)]
    let note: String?
}

extension GameState {
    @MainActor var rulingOutcomes: [RulingOutcomeGroup] {
        func percent(_ part: Int, of whole: Int) -> String { whole == 0 ? "—" : "\(Int((Double(part) / Double(whole) * 100).rounded()))%" }
        var groups: [RulingOutcomeGroup] = []

        // Bonds
        let kinds = stats.bondKinds ?? [:]
        let totalBonds = kinds.values.reduce(0, +)
        if totalBonds > 0 {
            let notPosted = stats.bondsNotPosted ?? 0
            let events = caseLog
            let missed = events.filter { $0.kind == .arrest && $0.text.hasPrefix("Missed a court date") }.count
            let revoked = events.filter { $0.kind == .arrest && $0.text.contains("while out on bond; bond revoked") }.count
            var rows: [(String, String)] = kinds.sorted { $0.value > $1.value }.map { ($0.key, "\($0.value)") }
            rows.append(("Couldn't post the bond, held in the jail", "\(notPosted) (\(percent(notPosted, of: totalBonds)))"))
            rows.append(("Bond revoked after release", "\(revoked)"))
            rows.append(("Missed court after release", "\(missed)"))
            groups.append(RulingOutcomeGroup(title: "Bonds you set", icon: "dollarsign.circle.fill", rows: rows, note: "Counts every bond ruling since you took the bench."))
        }

        // Pleas, motions and dismissals
        let rulings = calendarLog
        func ruled(_ kind: CalendarMatter.Kind, _ prefix: String) -> Int { rulings.filter { $0.kind == kind && $0.ruling.hasPrefix(prefix) }.count }
        let pleasAccepted = rulings.filter { $0.kind == .quickPlea && !$0.ruling.hasPrefix("Reject") }.count
        let pleasRejected = ruled(.quickPlea, "Reject")
        let dismissalsGranted = ruled(.dismissalMotion, "Grant")
        let dismissalsDenied = ruled(.dismissalMotion, "Deny")
        let noCause = ruled(.firstAppearance, "Find no probable cause")
        let dismissedInCourt = history.filter { $0.outcome.lowercased().hasPrefix("dismissed") }.count
        if pleasAccepted + pleasRejected + dismissalsGranted + dismissalsDenied + noCause > 0 {
            groups.append(RulingOutcomeGroup(title: "Pleas and dismissals", icon: "signature", rows: [
                ("Pleas accepted", "\(pleasAccepted)"),
                ("Pleas rejected, set for trial", "\(pleasRejected)"),
                ("Motions to dismiss granted", "\(dismissalsGranted)"),
                ("Motions to dismiss denied", "\(dismissalsDenied)"),
                ("No probable cause found at first appearance", "\(noCause)"),
                ("Cases ended in dismissal", "\(dismissedInCourt)")
            ], note: nil))
        }

        // Sentences and probation
        let active = stats.activeSentences, suspended = stats.suspendedSentences
        if active + suspended > 0 {
            let onNow = people.filter { $0.status == .probation && ($0.probation?.imposedInThisCourt ?? false) }.count
            let done = stats.probationCompleted, revoked = stats.probationRevoked
            groups.append(RulingOutcomeGroup(title: "Sentences", icon: "scalemass.fill", rows: [
                ("Active sentences", "\(active)"),
                ("Suspended sentences", "\(suspended)"),
                ("Below, within, above the presumptive range", "\(stats.belowPresumptive) / \(stats.withinPresumptive) / \(stats.abovePresumptive)"),
                ("Probation completed", "\(done)"),
                ("Probation revoked", "\(revoked)"),
                ("Share of finished probation that was completed", percent(done, of: done + revoked)),
                ("On probation from your court now", "\(onNow)"),
                ("Released from prison", "\(stats.releasedFromPrison)")
            ], note: nil))
        }

        // Appeals
        let affirmed = history.filter { ($0.appealStatus ?? "").lowercased().contains("affirm") }.count
        let reversed = history.filter { let s = ($0.appealStatus ?? "").lowercased(); return s.contains("revers") || s.contains("vacat") || s.contains("new trial") }.count
        if affirmed + reversed + stats.exonerations > 0 {
            groups.append(RulingOutcomeGroup(title: "Appeals", icon: "building.columns.fill", rows: [
                ("Affirmed on appeal", "\(affirmed)"),
                ("Reversed, vacated or sent back for a new trial", "\(reversed)"),
                ("Convictions that fell apart later", "\(stats.exonerations)"),
                ("Share of decided appeals upheld", percent(affirmed, of: affirmed + reversed))
            ], note: nil))
        }

        // The calendar
        if (stats.delayedCases ?? 0) > 0 || (stats.crowdedDays ?? 0) > 0 {
            groups.append(RulingOutcomeGroup(title: "The calendar and the jail", icon: "calendar", rows: [
                ("Cases whose wait did harm", "\(stats.delayedCases ?? 0)"),
                ("Days the jail was over capacity", "\(stats.crowdedDays ?? 0)"),
                ("Jail bed-days your rulings account for", (stats.jailBedDays ?? 0).formatted()),
                ("Prison bed-days", (stats.prisonBedDays ?? 0).formatted()),
                ("Probation days", (stats.probationDays ?? 0).formatted())
            ], note: nil))
        }
        return groups
    }
}
