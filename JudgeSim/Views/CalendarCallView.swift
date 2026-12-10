import SwiftUI

/// An administrative session: several short matters, each decided with one ruling.
struct CalendarCallView: View {
    @EnvironmentObject private var game: GameState
    @Environment(\.dismiss) private var dismiss
    let call: CalendarCall
    @State private var choices: [UUID: Int] = [:]
    @State private var amounts: [UUID: Int] = [:]
    @State private var dates: [UUID: Date] = [:]
    @State private var pleaTerms: [UUID: PleaTerms] = [:]
    @State private var showLibrary = false
    @State private var confirmLeave = false
    @State private var showResults = false

    /// An arraignment set for trial now needs the day picked before the calendar can close.
    private func needsDate(_ m: CalendarMatter) -> Bool {
        ((m.kind == .arraignment || m.kind == .continuance) && choices[m.id] == 0)
            || (m.kind == .quickPlea && choices[m.id] == 3 && m.pendingCase?.templateKey.hasPrefix("story.") == true)
            || (m.kind == .continuance && choices[m.id] == 1 && !game.hasTrialDate(docket: m.docket))
            || (m.kind == .counselWithdrawal && (choices[m.id] == 0 || choices[m.id] == 1))
    }

    var body: some View {
        NavigationStack {
            Group {
            if showResults {
                CalendarResults(lines: game.lastCalendarResults) { dismiss() }
            } else {
            FixedWidthScroll {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ADMINISTRATIVE SESSION · CALENDAR CALL")
                            .font(.caption2.weight(.bold))
                            .tracking(1)
                            .foregroundStyle(Theme.gold)
                        HStack {
                            Label(SentenceFormat.date(call.date), systemImage: "calendar")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Pill(text: CourtCalendar.isSameDay(call.date, game.currentDate) ? "Today" : CourtCalendar.dayTitle(call.date),
                                 color: Theme.gold, icon: "clock")
                        }
                        Text("The courtroom is full. The clerk calls the calendar, and the matters come up one at a time.")
                            .font(.callout)
                        if let note = game.staffNote(for: call) {
                            Text(note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    ForEach(call.matters) { matter in
                        MatterCard(matter: matter, choice: Binding(get: { choices[matter.id] }, set: { choices[matter.id] = $0 }),
                                   amount: Binding(get: { amounts[matter.id] ?? matter.suggested(for: choices[matter.id]) ?? 0 },
                                                   set: { amounts[matter.id] = $0 }),
                                   date: Binding(get: { dates[matter.id] }, set: { dates[matter.id] = $0 }),
                                   terms: Binding(get: { pleaTerms[matter.id] ?? matter.suggestedTerms ?? PleaTerms() }, set: { pleaTerms[matter.id] = $0 }),
                                   otherTrialDays: call.matters.filter { $0.id != matter.id && needsDate($0) }.compactMap { dates[$0.id] })
                    }

                    PrimaryButton(title: call.isBondSession ? "Close the Session" : "Close the Calendar Call", icon: "hammer.fill",
                                  enabled: call.matters.allSatisfy { choices[$0.id] != nil && !(needsDate($0) && dates[$0.id] == nil) },
                                  hint: "Rule on every matter on the calendar.") {
                        Haptics.gavel()
                        game.completeCalendar(call, choices: choices, amounts: amounts, dates: dates, pleaTerms: pleaTerms)
                        withAnimation { showResults = true }
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.immediately)
            }
            }
            .background(Theme.background)
            .navigationTitle(call.isBondSession ? (showResults ? "Results" : call.sessionTitle) : (showResults ? "Calendar Call Results" : "Calendar Call"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { if showResults { dismiss() } else { confirmLeave = true } } label: {
                        Label("Leave", systemImage: "chevron.left").labelStyle(.titleAndIcon)
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showLibrary = true } label: {
                        Label("Laws", systemImage: "books.vertical.fill").labelStyle(.titleAndIcon)
                    }
                }
            }
            .sheet(isPresented: $showLibrary) {
                LawLibraryView(highlightIDs: call.matters.compactMap(\.lawID) + ["pjc", "dispositions", "crv"], showsDoneButton: true,
                               highlightBondGuide: call.isBondSession || call.matters.contains { $0.amountRange != nil })
            }
            .confirmationDialog("Leave the calendar call?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("Leave; resume later") { dismiss() }
                Button("Stay", role: .cancel) {}
            } message: {
                Text("The session stays on your docket. Your rulings so far won't be kept.")
            }
        }
        .interactiveDismissDisabled()
    }
}

private struct MatterCard: View {
    @EnvironmentObject private var game: GameState
    let matter: CalendarMatter
    @Binding var choice: Int?
    @Binding var amount: Int
    @Binding var date: Date?
    @Binding var terms: PleaTerms
    /// Trial days the judge has already picked for other matters in this call.
    var otherTrialDays: [Date] = []

    /// The first sentence of an ask, without its "Why:" reasons; abbreviations such as "G.S." do not end it.
    static func firstSentence(_ text: String) -> String {
        var start = text.startIndex
        while let r = text.range(of: ". ", range: start..<text.endIndex) {
            let before = text[text.startIndex..<r.lowerBound].split(separator: " ").last ?? ""
            if before.count > 3 || before.contains(where: \.isNumber) { return String(text[..<r.lowerBound]) + "." }
            start = r.upperBound
        }
        return text
    }

    /// Everything the card leaves out: the full asks and their reasons, the alleged victim, and who is arguing.
    @ViewBuilder private var moreDetail: some View {
        let fullState = matter.stateAsk, fullDefense = matter.defenseAsk
        let longer = Self.firstSentence(fullState) != fullState || Self.firstSentence(fullDefense) != fullDefense
        let counsel = game.counselLine(for: matter)
        if longer || matter.pendingCase != nil || counsel != nil {
            DisclosureGroup("More detail") {
                VStack(alignment: .leading, spacing: 8) {
                    if let c = matter.pendingCase, c.victimName != nil, let victim = VictimProfiles.make(c, county: game.county) {
                        Label("Alleged victim: \(victim.name), \(victim.description)\(victim.deceased ? ", who died" : "")", systemImage: "person.crop.circle.badge.exclamationmark")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let c = matter.pendingCase, !c.prosecutor.isEmpty, !c.defenseAttorney.isEmpty {
                        Text("\(c.prosecutor) for the State · \(c.defenseAttorney) for the defense").font(.caption2).foregroundStyle(.secondary)
                    }
                    if let counsel { Text(counsel).font(.caption2).foregroundStyle(.secondary) }
                    if Self.firstSentence(fullState) != fullState {
                        Label(fullState, systemImage: "building.columns.fill").font(.caption).foregroundStyle(Theme.prosecution)
                    }
                    if Self.firstSentence(fullDefense) != fullDefense {
                        Label(fullDefense, systemImage: "shield.fill").font(.caption).foregroundStyle(Theme.defense)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
        }
    }

    /// A bond hearing or bond motion is laid out as a bench slip: charges, facts, the two asks, then the order.
    private var isSlip: Bool {
        (matter.kind == .firstAppearance || matter.kind == .bondModification) && matter.bond != nil && matter.pendingCase != nil
    }

    private var showsCharges: Bool {
        guard let c = matter.pendingCase, !c.charges.isEmpty else { return false }
        return [.firstAppearance, .bondModification, .arraignment].contains(matter.kind)
    }

    private func dollars(_ value: Int) -> String { "$" + value.formatted() }

    @ViewBuilder private var slipFacts: some View {
        if let bond = matter.bond {
            let money = bond.money
            let priors = matter.pendingCase?.defendant.priors.count ?? matter.priors.count
            HStack(spacing: 0) {
                factCell("Age", "\(matter.personAge)")
                factCell("Record", priors == 0 ? "None" : "\(priors) prior\(priors == 1 ? "" : "s")")
                factCell("Can pay", dollars(bond.canPost))
                factCell("Bondsman", money.bondsman && money.reach > bond.canPost ? "to " + dollars(money.reach) : "None", last: true)
            }
            .background(Theme.raised)
            .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
        }
    }

    private func factCell(_ label: String, _ value: String, last: Bool = false) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label.uppercased()).font(.system(size: 9, weight: .semibold)).tracking(1.1).foregroundStyle(Theme.secondaryText)
                Text(value).font(.system(.subheadline, design: .serif).weight(.bold)).foregroundStyle(Theme.text)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 9).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !last { Rectangle().fill(Theme.border).frame(width: 1) }
        }
    }

    /// The first dollar figure in an ask, e.g. 40000 from "$40,000 secured".
    private static func figure(in text: String) -> Int? {
        guard let r = text.range(of: #"\$[0-9][0-9,]*"#, options: .regularExpression) else { return nil }
        return Int(text[r].dropFirst().replacingOccurrences(of: ",", with: ""))
    }

    private var slipAsks: some View {
        HStack(alignment: .top, spacing: 0) {
            askCell("State asks", matter.stateAsk, color: Theme.prosecution, icon: "building.columns.fill")
            Rectangle().fill(Theme.border).frame(width: 1)
            askCell("Defense asks", matter.defenseAsk, color: Theme.defense, icon: "shield.fill")
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.surface)
        .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
    }

    private func askCell(_ label: String, _ ask: String, color: Color, icon: String) -> some View {
        let first = Self.firstSentence(ask)
        let figure = Self.figure(in: ask)
        return VStack(alignment: .leading, spacing: 3) {
            Label(label.uppercased(), systemImage: icon).font(.system(size: 9.5, weight: .bold)).tracking(1.1).foregroundStyle(color)
            if let figure {
                Text(dollars(figure)).font(.system(.title3, design: .serif).weight(.bold)).foregroundStyle(Theme.text)
            }
            Text(figure == nil ? first : Self.askDetail(first)).font(.caption).foregroundStyle(Theme.quoteText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    /// What follows the dollar figure in an ask: "secured with house arrest", without the lead-in.
    private static func askDetail(_ sentence: String) -> String {
        guard let r = sentence.range(of: #"\$[0-9][0-9,]*\s*"#, options: .regularExpression) else { return sentence }
        let rest = String(sentence[r.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return rest.isEmpty ? "" : rest.prefix(1).uppercased() + rest.dropFirst()
    }

    /// "Secured bond of an amount you set, with electronic house arrest" reads as a title and a subtitle.
    private static func ladderTitle(_ option: String) -> String {
        if let r = option.range(of: ": ") { return String(option[..<r.lowerBound]) }
        if let r = option.range(of: ", with ") { return String(option[..<r.lowerBound]) }
        return option
    }

    private static func ladderSubtitle(_ option: String) -> String? {
        if let r = option.range(of: ": ") { return String(option[r.upperBound...]) }
        if let r = option.range(of: ", with ") {
            let t = String(option[r.upperBound...]); return "With " + t
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(matter.kind.label, systemImage: matter.kind.icon).font(.headline)
                Spacer()
                ReadAloudButton(id: "matter|\(matter.id)", lines: {
                    var lines = [SpeechReader.Line(text: matter.summary, speaker: "Clerk")]
                    if !matter.stateAsk.isEmpty { lines.append(SpeechReader.Line(text: "The State. " + matter.stateAsk, speaker: matter.pendingCase?.prosecutor ?? "State's lawyer")) }
                    if !matter.defenseAsk.isEmpty { lines.append(SpeechReader.Line(text: "The defense. " + matter.defenseAsk, speaker: matter.pendingCase?.defenseAttorney ?? "Defense lawyer")) }
                    return lines
                })
                Text(matter.docket).font(.caption2.monospaced()).foregroundStyle(.secondary)
            }
            // A warrant application has no case yet; it names the person whose property would be searched.
            Text(matter.caption).font(.system(.title3, design: .serif).weight(.bold))
            if showsCharges, let c = matter.pendingCase { ChargeSheet(charges: c.charges) }
            if isSlip {
                slipFacts
                if !matter.summary.isEmpty {
                    Text(matter.summary).font(.caption).foregroundStyle(Theme.quoteText).fixedSize(horizontal: false, vertical: true)
                }
                slipAsks
            } else {
                Text(matter.summary).font(.callout).fixedSize(horizontal: false, vertical: true)
                // A hearing is a gist: what each side asks, in a line. The rest is one tap away.
                if !matter.stateAsk.isEmpty {
                    Label(Self.firstSentence(matter.stateAsk), systemImage: "building.columns.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.prosecution)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !matter.defenseAsk.isEmpty {
                    Label(Self.firstSentence(matter.defenseAsk), systemImage: "shield.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.defense)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            moreDetail
            if matter.amountRange != nil, let c = matter.pendingCase, let ref = BondGuide.reference(for: c) {
                NavigationLink {
                    BondGuideView(reference: ref)
                } label: {
                    Label("Bond guide", systemImage: "dollarsign.circle.fill").font(.subheadline.weight(.semibold))
                }
            }
            if isSlip {
                Panel("Your order", icon: "hammer.fill", trailing: "least → most restrictive") {
                    VStack(spacing: 0) {
                        ForEach(Array(matter.options.enumerated()).filter { !(matter.unavailableOptions ?? []).contains($0.offset) }, id: \.offset) { index, option in
                            if index > 0 { Rectangle().fill(Theme.border).frame(height: 1) }
                            LadderRow(title: Self.ladderTitle(option), subtitle: Self.ladderSubtitle(option), selected: choice == index) {
                                Haptics.tap()
                                withAnimation(.snappy) { choice = index }
                            }
                        }
                    }
                }
            } else {
                ForEach(Array(matter.options.enumerated()).filter { !(matter.unavailableOptions ?? []).contains($0.offset) }, id: \.offset) { index, option in
                    ChoiceRow(title: option, selected: choice == index) { choice = index }
                }
            }
            if let choice, matter.amountOptions?.contains(choice) == true, let range = matter.amountRange {
                BondAmountPicker(amount: $amount, range: range, stateAsk: matter.stateAsk, defenseAsk: matter.defenseAsk)
            }
            if matter.kind == .quickPlea && choice == 0 {
                PleaTermsEditor(terms: $terms, matter: matter)
            }
            if matter.kind == .quickPlea, let wrinkle = matter.colloquy, let choice, choice != 3 {
                ConditionToggle(title: wrinkle.step, detail: wrinkle.stepDetail,
                                isOn: Binding(get: { terms.colloquyHandled == true }, set: { terms.colloquyHandled = $0 }))
            }
            if matter.kind == .quickPlea && choice == 3, let c = matter.pendingCase, c.templateKey.hasPrefix("story.") {
                let prep = CalendarCalls.prepWeeks(for: c)
                Text("Pick the trial day. The State needs about \(prep.state) week\(prep.state == 1 ? "" : "s") to be ready and the defense about \(prep.defense) week\(prep.defense == 1 ? "" : "s"); too soon and one side will ask for more time.")
                    .font(.caption).foregroundStyle(.secondary)
                DayPickerList(kind: .trial, count: 30, pendingDays: otherTrialDays, choice: $date)
            }
            if matter.kind == .continuance && choice == 1, !game.hasTrialDate(docket: matter.docket) {
                Text("No trial day is set yet. Pick one now.").font(.caption).foregroundStyle(.secondary)
                DayPickerList(kind: .trial, count: 30, pendingDays: otherTrialDays, choice: $date)
            }
            if matter.kind == .arraignment && choice == 0 {
                Text("Pick the trial day. Each side has said how much time it wants; too soon and the defense will ask for more time.")
                    .font(.caption).foregroundStyle(.secondary)
                DayPickerList(kind: .trial, count: 30, pendingDays: otherTrialDays, choice: $date)
            }
            if matter.kind == .continuance && choice == 0 {
                ContinuanceDatePicker(date: $date, otherTrialDays: otherTrialDays)
            }
            if matter.kind == .counselWithdrawal, let choice, choice <= 1 {
                NewCounselDatePicker(option: matter.options[choice], date: $date, otherTrialDays: otherTrialDays)
            }
            if let warrant = matter.warrant {
                NavigationLink {
                    WarrantApplicationView(application: warrant, judge: game.judgeName ?? "")
                } label: {
                    Label("Read the application and affidavit", systemImage: "doc.text.magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                }
            } else if matter.concernsProbationer, let person = game.person(matter.personID) {
                NavigationLink {
                    PersonDetail(person: person, today: game.currentDate)
                } label: {
                    Label("Open \(person.lastName)'s full file: the case, the judgment, probation, and every violation",
                          systemImage: "folder.fill")
                        .font(.subheadline.weight(.semibold))
                }
            } else if let c = matter.pendingCase {
                NavigationLink {
                    PendingCaseFile(courtCase: c, victimVoice: matter.victimVoice, lawNote: matter.lawNote)
                } label: {
                    Label("Open the case file", systemImage: "folder.fill").font(.subheadline.weight(.semibold))
                }
                if let person = game.person(c.defendant.personID) {
                    NavigationLink {
                        PersonDetail(person: person, today: game.currentDate)
                    } label: {
                        Label("\(person.lastName) has been in your court before: open the file", systemImage: "arrow.uturn.left")
                            .font(.caption.weight(.semibold))
                    }
                }
            }
            if matter.pendingCase == nil, ![.searchWarrant, .ethics, .pleaColloquy, .jurySelection].contains(matter.kind) {
                let person = game.person(matter.personID)
                NavigationLink {
                    DefendantProfilePage(name: matter.personName,
                                         profile: matter.pendingCase?.defendant.profile ?? person?.profile,
                                         priors: matter.pendingCase?.defendant.priors ?? person?.priors ?? matter.priors,
                                         person: person)
                } label: {
                    Label("About \(matter.personName): record, life, work, education", systemImage: "person.text.rectangle")
                        .font(.subheadline.weight(.semibold))
                }
            }
            if let lawID = matter.lawID {
                LawLink(lawID: lawID)
            }
        }
        .card(tint: choice == nil ? nil : Theme.gold)
    }
}

/// The file on a case that comes up at the calendar call: the charges, what happened, the bond, the defendant's
/// record, and the evidence each side has listed, with each exhibit open to review.
struct PendingCaseFile: View {
    let courtCase: CourtCase
    var victimVoice: String? = nil
    var lawNote: String? = nil

    var body: some View {
        let c = courtCase
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(c.docket).font(.caption.monospaced()).foregroundStyle(.secondary)
                    Text(c.caption).font(.system(.title3, design: .serif).weight(.bold))
                }
                SectionTitle(text: "Charges", icon: "list.number")
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(c.charges, id: \.id) { charge in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Count \(charge.count): \(charge.law.title)").font(.subheadline.weight(.semibold))
                            Text(charge.specification).font(.callout).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .card()
                SectionTitle(text: "What happened", icon: "doc.text.fill")
                Text(c.summary).font(.callout).fixedSize(horizontal: false, vertical: true).card()
                if let voice = victimVoice {
                    Label(voice, systemImage: "person.2.fill").font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true).card()
                }
                if let note = lawNote {
                    Text(note).font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true).card()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(c.defendant.name), \(c.defendant.age), \(c.defendant.occupation)").font(.subheadline.weight(.semibold))
                    if let bg = c.background { Text(bg.bondStatus).font(.callout) }
                    Text(c.defendant.priors.isEmpty ? "No prior convictions."
                         : "Prior convictions: " + c.defendant.priors.map { "\($0.offense) (\($0.year))" }.joined(separator: "; ") + ".")
                        .font(.callout)
                }
                .card()
                if let profile = c.defendant.profile {
                    SectionTitle(text: "The defendant", icon: "person.text.rectangle")
                    DefendantProfileView(profile: profile).card()
                }
                let state = c.evidence.filter { $0.side == .prosecution }
                let defense = c.evidence.filter { $0.side == .defense }
                if !state.isEmpty {
                    SectionTitle(text: "The State's evidence", icon: "building.columns.fill")
                    ForEach(state) { EvidenceCard(evidence: $0, suppressed: false, courtCase: c) }
                }
                if !defense.isEmpty {
                    SectionTitle(text: "The defense's evidence", icon: "shield.fill")
                    ForEach(defense) { EvidenceCard(evidence: $0, suppressed: false, courtCase: c) }
                }
                if !c.witnesses.isEmpty {
                    SectionTitle(text: "Witnesses listed", icon: "person.2.fill")
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(c.witnesses) { w in
                            Text("\(w.name), \(w.role) (\(w.calledBy == .prosecution ? "State" : "defense"))").font(.callout)
                        }
                    }
                    .card()
                }
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle("Case File")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The person's criminal record at a glance, for rulings on bond, pleas, and missed court dates.
struct CriminalRecordBlock: View {
    let priors: [PriorConviction]
    let person: PersonRecord?

    var body: some View {
        let record = PriorRecord(priors: priors, onSupervision: person?.probation != nil)
        let felonies = priors.filter { $0.ncClass.isFelony }.count
        VStack(alignment: .leading, spacing: 3) {
            Text("Criminal record").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            if priors.isEmpty {
                Text("No prior convictions.").font(.caption)
            } else {
                Text("\(priors.count) prior conviction\(priors.count == 1 ? "" : "s") (\(felonies) felon\(felonies == 1 ? "y" : "ies")) · felony record level \(SentenceFormat.romanLevels[max(0, record.felonyLevel - 1)]), misdemeanor level \(SentenceFormat.romanLevels[max(0, record.misdemeanorLevel - 1)])")
                    .font(.caption.weight(.semibold))
                ForEach(priors.sorted { $0.year > $1.year }) { p in
                    Text("\(String(p.year)) · \(p.offense) (\(p.ncClass.shortLabel)) · \(p.county)\(p.fromThisCourt ? ", this court" : "") · \(p.sentence)")
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let term = person?.probation {
                Text("On probation in \(term.docket) for \(term.offense) until \(SentenceFormat.shortDate(term.ends)).")
                    .font(.caption).foregroundStyle(.orange)
            }
            if let orders = person?.stayAwayOrders, !orders.isEmpty {
                Text("Under \(orders.count == 1 ? "a stay-away order" : "\(orders.count) stay-away orders") protecting " + orders.map(\.protectedName).joined(separator: ", ") + ".")
                    .font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.surface))
    }
}

/// The defendant's life, work, and schooling, opened from a calendar call matter.
struct DefendantProfilePage: View {
    let name: String
    let profile: DefendantProfile?
    var priors: [PriorConviction] = []
    var person: PersonRecord? = nil

    var body: some View {
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 14) {
                CriminalRecordBlock(priors: priors, person: person)
                if let profile { DefendantProfileView(profile: profile).card() }
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The warrant application as a court paper: the place, the items, and the sworn affidavit.
struct WarrantApplicationView: View {
    let application: WarrantApplication
    let judge: String

    var body: some View {
        let w = application
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 12) {
                Text("APPLICATION FOR SEARCH WARRANT").font(DocInk.serif(.headline, weight: .bold))
                Text("G.S. 15A-244 · \(w.kind.label)").font(DocInk.serif(.caption)).foregroundStyle(DocInk.faint)
                DocRule(double: true)
                DocField(label: "Applicant", value: "\(w.affiant), \(w.agency)")
                DocField(label: "Date", value: SentenceFormat.date(w.applied))
                if let offense = w.offense { DocField(label: "Investigating", value: "\(offense.prefix(1).uppercased() + offense.dropFirst()); suspect: \(w.target)") }
                DocSection(title: "Place to be searched")
                DocText(w.place)
                DocSection(title: "Items to be seized")
                ForEach(Array(w.items.enumerated()), id: \.offset) { i, item in
                    DocNumbered(number: i + 1, text: item)
                }
                DocSection(title: "Affidavit")
                ForEach(Array(w.affidavit.enumerated()), id: \.offset) { i, paragraph in
                    DocNumbered(number: i + 1, text: paragraph)
                }
                DocRule()
                DocText("Ask: Is the source reliable, or corroborated by what the officers saw themselves? Is the information fresh? Does it tie evidence to this place? Are the items described with particularity? A judge may sign, strike language and sign, or deny (G.S. 15A-245, 15A-246).", italic: true)
            }
            .foregroundStyle(DocInk.ink)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 4).fill(DocInk.paper))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(DocInk.rule, lineWidth: 0.5))
            .padding(16)
        }
        .background(DocInk.desk)
        .navigationTitle("Warrant Application")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Sets a bond amount: type any figure, or tap a common one.
private struct BondAmountPicker: View {
    @Binding var amount: Int
    let range: ClosedRange<Int>
    var stateAsk: String = ""
    var defenseAsk: String = ""
    @FocusState private var typing: Bool

    /// The first dollar figure in what a side asks for, e.g. 200000 from "$200,000 secured".
    private static func figure(in text: String) -> Int? {
        guard let r = text.range(of: #"\$[0-9][0-9,]*"#, options: .regularExpression) else { return nil }
        return Int(text[r].dropFirst().replacingOccurrences(of: ",", with: ""))
    }

    private var state: Int? { Self.figure(in: stateAsk) }
    private var defense: Int? { Self.figure(in: defenseAsk) }

    /// Round to a figure a judge would actually say: nearest $500 under $10,000, then $1,000, $5,000, $10,000 as the sums grow.
    private static func nice(_ value: Int) -> Int {
        let unit = value < 10_000 ? 500 : (value < 50_000 ? 1_000 : (value < 250_000 ? 5_000 : 10_000))
        return max(unit, Int((Double(value) / Double(unit)).rounded()) * unit)
    }

    /// Quick amounts built around what the two sides ask for: each side's figure, the middle, and steps from a quarter of the
    /// larger ask up past it. Without asks, the usual round figures.
    private var presets: [Int] {
        let asks = [state, defense].compactMap { $0 }.filter { $0 > 0 }
        guard let top = asks.max() else {
            return [500, 1_000, 2_500, 5_000, 10_000, 15_000, 25_000, 50_000, 75_000, 100_000, 250_000].filter { range.contains($0) }
        }
        var values = Set(asks)
        if asks.count == 2 { values.insert(Self.nice((asks[0] + asks[1]) / 2)) }
        for share in [0.25, 0.5, 0.75, 1.5] { values.insert(Self.nice(Int(Double(top) * share))) }
        return values.filter { range.contains($0) }.sorted()
    }

    /// The step grows with the sums at issue: about 1% of the larger ask.
    private var step: Int {
        let top = max(state ?? 0, defense ?? 0, amount)
        return max(500, Self.nice(top / 100))
    }

    private func label(_ value: Int) -> String {
        var tags: [String] = []
        if value == state { tags.append("State") }
        if value == defense { tags.append("Defense") }
        return "$\(value.formatted())" + (tags.isEmpty ? "" : " · " + tags.joined(separator: "/"))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Bond amount").font(.subheadline.weight(.semibold))
                Spacer()
                Text("$").font(.title3.weight(.bold))
                TextField("Amount", value: Binding(get: { amount }, set: { amount = min(max($0, range.lowerBound), range.upperBound) }),
                          format: .number)
                    .keyboardType(.numberPad)
                    .font(.title3.monospacedDigit().weight(.bold))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 140)
                    .focused($typing)
                if typing {
                    Button("Done") { typing = false }
                        .font(.subheadline.weight(.bold))
                        .tint(Theme.gold)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(presets, id: \.self) { value in
                        Button(label(value)) { amount = value; typing = false }
                            .buttonStyle(.bordered)
                            .tint(amount == value ? Theme.gold : .secondary)
                            .font(.caption.weight(.semibold))
                    }
                }
            }
            Stepper("Adjust by $\(step.formatted())", value: Binding(get: { amount }, set: { amount = min(max($0, range.lowerBound), range.upperBound) }),
                    in: range, step: step)
                .font(.caption)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.raised))
    }
}

/// What the calendar call decided, matter by matter, and where each case goes next.
struct CalendarResults: View {
    let lines: [String]
    let onDone: () -> Void

    var body: some View {
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 12) {
                Label("The calendar call is closed.", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(Theme.gold)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    if line.hasSuffix(":") {
                        Text(line).font(.caption.weight(.bold)).foregroundStyle(.secondary).padding(.top, 6)
                    } else {
                        Text(line).font(.callout).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.raised))
                    }
                }
                PrimaryButton(title: "Back to Chambers", icon: "arrow.uturn.backward", enabled: true, hint: nil) { onDone() }
            }
            .padding()
        }
    }
}


/// The new trial date for a continuance the judge grants: a week out at the soonest.
private struct ContinuanceDatePicker: View {
    @EnvironmentObject private var game: GameState
    @Binding var date: Date?
    var otherTrialDays: [Date] = []

    private var earliest: Date {
        CourtCalendar.calendar.date(byAdding: .day, value: 7, to: game.currentDate) ?? game.currentDate
    }

    var body: some View {
        Text("Pick the new trial date. The defense asked for about four weeks.")
            .font(.caption).foregroundStyle(.secondary)
        DayPickerList(kind: .trial, earliest: earliest, count: 30, pendingDays: otherTrialDays, choice: $date)
    }
}


/// The new trial date when counsel is allowed to withdraw: the option says how long the new lawyer needs.
private struct NewCounselDatePicker: View {
    @EnvironmentObject private var game: GameState
    let option: String
    @Binding var date: Date?
    var otherTrialDays: [Date] = []

    private var weeks: Int { option.contains("six weeks") ? 6 : 3 }
    private var earliest: Date {
        CourtCalendar.calendar.date(byAdding: .day, value: 7, to: game.currentDate) ?? game.currentDate
    }

    var body: some View {
        Text("The new lawyer will need about \(weeks) weeks to get ready. Pick the new trial date; set it sooner and the new lawyer will likely ask for more time.")
            .font(.caption).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        DayPickerList(kind: .trial, earliest: earliest, count: 30, pendingDays: otherTrialDays, choice: $date)
    }
}


/// The judge's own terms for a plea that ends in probation: any length, any mix of conditions.
private struct PleaTermsEditor: View {
    @Binding var terms: PleaTerms
    let matter: CalendarMatter

    /// How likely these terms are to be appealed, read from the offense and the case, not from how many terms there are.
    private var risk: PleaAppealRisk.Assessment {
        PleaAppealRisk.assess(terms, agreed: matter.suggestedTerms, law: matter.lawID.map { LawLibrary.law($0) },
                              category: matter.pendingCase?.category, hasVictim: matter.pendingCase?.victimName != nil, isFelony: matter.isFelony,
                              priors: matter.pendingCase?.defendant.priors ?? matter.priors, courtCase: matter.pendingCase)
    }

    /// Green when safe, through yellow, to red as the risk climbs.
    private func tint(_ value: Double) -> Color { Color(hue: 0.33 * (1 - min(1, max(0, value))), saturation: 0.75, brightness: 0.85) }

    private var riskMeter: some View {
        let r = risk
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label("Appeal risk", systemImage: "scalemass.fill").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Text(r.label).font(.caption.weight(.bold)).foregroundStyle(tint(r.value))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.25))
                    Capsule().fill(tint(r.value)).frame(width: max(8, geo.size.width * r.value))
                }
            }
            .frame(height: 8)
            .animation(.easeOut(duration: 0.25), value: r.value)
            Text(r.reason ?? "These terms fit the offense and the case.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Appeal risk \(r.label). \(r.reason ?? "These terms fit the offense and the case.")")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Probation terms").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            riskMeter
            Stepper("Probation: \(terms.months) months", value: $terms.months, in: 6...36, step: 6)
            Toggle("Supervised", isOn: $terms.supervised)
            Stepper("Community service: \(terms.communityHours == 0 ? "none" : "\(terms.communityHours) hours")", value: $terms.communityHours, in: 0...300, step: 25)
            Stepper("House arrest (monitored): \(terms.houseArrestDays == 0 ? "none" : "\(terms.houseArrestDays) days")", value: $terms.houseArrestDays, in: 0...180, step: 15)
            Stepper("Curfew: \(terms.curfewDays == 0 ? "none" : "\(terms.curfewDays) days")", value: $terms.curfewDays, in: 0...365, step: 30)
            Picker("Class", selection: $terms.treatment) {
                Text("No class").tag(0)
                Text("Anger management").tag(1)
                Text("Substance abuse treatment").tag(2)
            }
            Toggle("Restitution within 60 days", isOn: $terms.restitution)
            Toggle("Stay away from the complaining witness", isOn: $terms.stayAway)
            Toggle("Fine and costs", isOn: $terms.fine)
        }
        .font(.subheadline)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.12)))
    }
}


/// The charges as a charge sheet reads: count number, offense, statute and class, then the specification.
struct ChargeSheet: View {
    let charges: [Charge]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(charges.enumerated()), id: \.element.id) { index, charge in
                if index > 0 { Rectangle().fill(Theme.border).frame(height: 1) }
                HStack(alignment: .top, spacing: 10) {
                    Text("\(charge.count)")
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(Theme.background)
                        .frame(width: 22, height: 22)
                        .background(Rectangle().fill(Theme.gold))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(charge.law.title.uppercased())
                            .font(.system(size: 12.5, weight: .bold)).tracking(0.4)
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(statuteLine(charge.law))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(Theme.lightGold)
                        if charge.specification.caseInsensitiveCompare(charge.law.title) != .orderedSame, !charge.specification.isEmpty {
                            Text(charge.specification).font(.caption).foregroundStyle(Theme.quoteText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
            }
        }
        .background(Theme.surface)
        .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func statuteLine(_ law: Law) -> String {
        [law.statute == "—" ? nil : law.statute, law.ncClass?.label].compactMap { $0 }.joined(separator: " · ")
    }
}

/// One rung of the order ladder: a radio dot, the order, and a line of what it means.
struct LadderRow: View {
    let title: String
    var subtitle: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Theme.gold : Theme.secondaryText)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(selected ? .bold : .semibold)).foregroundStyle(Theme.text)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Theme.raised : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
