import SwiftUI

struct HearingView: View {
    @EnvironmentObject private var game: GameState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var session: HearingSession
    @State private var showCounsel = false
    @State private var showLibrary = false
    @State private var confirmLeave = false
    @State private var showContinuance = false
    @State private var showProbationer = false

    init(hearing: ViolationHearing, judgeName: String, county: County) {
        _session = StateObject(wrappedValue: HearingSession(hearing: hearing, judgeName: judgeName, county: county))
    }

    private var h: ViolationHearing { session.hearing }

    /// Probation may run at most five years in all (G.S. 15A-1342(a)); extensions come in six-month steps up to two years.
    private var extensionCap: Int {
        let term = h.probation
        let start = term.starts ?? CourtCalendar.calendar.date(byAdding: .month, value: -12, to: h.date) ?? h.date
        let months = CourtCalendar.calendar.dateComponents([.month], from: start, to: term.ends).month ?? 0
        let room = max(0, 60 - months)
        return min(24, room - room % 6)
    }

    /// The case this probation came from, so the judge can weigh the violation against what the person did.
    @ViewBuilder private var originalCase: some View {
        let term = h.probation
        let record = game.history.first { $0.docket == term.docket && $0.resolvedKind == "trial" }
        let person = game.person(h.personID)
        let appearance = person?.appearances.first { $0.docket == term.docket }
        let story = game.news.first { $0.docket == term.docket && $0.kind == .verdict }
        SectionTitle(text: "The original case", icon: "folder.fill")
        VStack(alignment: .leading, spacing: 8) {
            Text(term.offense).font(.subheadline.weight(.semibold))
            Text(term.docket + (term.offenseClass.map { " · \($0.label)" } ?? "")
                 + (appearance.map { " · judged \(SentenceFormat.shortDate($0.date))" } ?? ""))
                .font(.caption).foregroundStyle(.secondary)
            if let appearance {
                Text(PersonTimeline.groupedCharges(appearance.charges)).font(.callout)
                ForEach(PersonTimeline.outcomeLines(appearance.outcome), id: \.self) { line in
                    Text(line).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let story {
                Divider()
                Text(story.headline).font(.caption.weight(.semibold))
                Text(story.body).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if record == nil && appearance == nil {
                Text("Judged in another court. The file here has only the conviction and the sentence above.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let record {
                NavigationLink {
                    CaseRecordDetail(record: record)
                } label: {
                    Label("Open the full case record", systemImage: "doc.text.magnifyingglass").font(.callout.weight(.semibold))
                }
            }
            if let person {
                NavigationLink {
                    PersonDetail(person: person, today: h.date)
                } label: {
                    Label("Open \(person.name)'s record", systemImage: "person.text.rectangle").font(.callout.weight(.semibold))
                }
            }
        }
        .card()
    }

    var body: some View {
        NavigationStack {
            FixedWidthScroll {
                VStack(alignment: .leading, spacing: 16) {
                    if let outcome = session.outcome {
                        outcomeView(outcome)
                    } else {
                        hearingView
                    }
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle("Probation Violation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if session.outcome == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            confirmLeave = true
                        } label: {
                            Label("Leave", systemImage: "chevron.left").labelStyle(.titleAndIcon)
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showLibrary = true } label: {
                        Label("Laws", systemImage: "books.vertical.fill").labelStyle(.titleAndIcon)
                    }
                }
            }
            .sheet(isPresented: $showCounsel) { CounselSheet(provider: session) }
            .sheet(isPresented: $showProbationer) { ProbationerSheet(session: session) }
            .onAppear { if session.profile == nil { session.profile = game.person(session.hearing.personID)?.profile } }
            .sheet(isPresented: $showContinuance) {
                ContinuanceSheet(today: h.date, subject: "Probation violation: \(h.personName)", keepsRulings: false) { date, reason, _ in
                    showContinuance = false
                    game.continueMatter(h.id, to: date, reason: reason, snapshot: nil)
                    dismiss()
                }
            }
            .sheet(isPresented: $showLibrary) {
                LawLibraryView(highlightIDs: ["probationViolation", "crv", "probationConditions", "dispositions"], showsDoneButton: true)
            }
        }
        .interactiveDismissDisabled()
        .confirmationDialog("Leave the hearing?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Continue the hearing to another date") { showContinuance = true }
            Button("Leave; resume later today") { dismiss() }
            Button("Stay", role: .cancel) {}
        } message: {
            Text("The hearing stays on your docket. Your rulings so far won't be kept.")
        }
    }

    @ViewBuilder
    private var hearingView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(session.county.courtName.uppercased()) · PROBATION VIOLATION")
                .font(.caption2.weight(.bold))
                .tracking(1)
                .foregroundStyle(Theme.gold)
            Text("\(h.probation.docket) · \(SentenceFormat.date(h.date))")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Text("State v. \(h.personName)")
                .font(.system(.title, design: .serif).weight(.bold))
            Text("Age \(h.personAge) · On probation for \(h.probation.offense)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }

        CounselPrompt(available: session.unaskedCount) { showCounsel = true }
        Button { showProbationer = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "person.wave.2.fill").font(.title3).foregroundStyle(Theme.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Speak to \(h.personName)").font(.subheadline.weight(.semibold))
                    Text("Ask what happened, in their own words").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
            }
            .card()
        }
        .buttonStyle(.plain)

        SectionTitle(text: "Violation report", icon: "doc.text.fill")
        VStack(alignment: .leading, spacing: 10) {
            Text(h.officerReport).font(.callout)
            BulletList(items: h.violations, symbol: "exclamationmark.circle.fill", color: .orange)
                .font(.callout)
        }
        .card(tint: .orange)

        SectionTitle(text: "Admission or denial", icon: "person.fill.questionmark")
        VStack(alignment: .leading, spacing: 10) {
            let last = h.personName.components(separatedBy: " ").last ?? h.personName
            if h.admits ?? true {
                Text("Through counsel, \(last) admits the violations. The hearing proceeds to disposition; you still decide whether each was without lawful excuse.")
                    .font(.callout)
            } else {
                Text("\(last) denies the violations. The State calls the probation officer.").font(.callout)
                ForEach(h.officerTestimony ?? [], id: \.self) { line in
                    Text(line).font(.system(.callout, design: .serif)).italic()
                }
                ForEach(h.officerCross ?? [], id: \.self) { line in
                    Text(line).font(.callout).foregroundStyle(.secondary)
                }
                Text("The rules of evidence don't strictly apply at a violation hearing, but you must be reasonably satisfied the violation occurred (G.S. 15A-1345(e)).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("Finding").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            ForEach(ViolationFinding.allCases, id: \.self) { finding in
                ChoiceRow(title: finding.label, subtitle: finding.detail, selected: session.rulings.finding == finding) {
                    session.rulings.finding = finding
                }
            }
        }
        .card(tint: .orange)

        SectionTitle(text: "The judgment being enforced", icon: "scalemass.fill")
        VStack(alignment: .leading, spacing: 8) {
            Text("Suspended sentence: \(h.probation.suspendedSentence)").font(.callout)
            Text("\(h.probation.supervised ?? true ? "Supervised" : "Unsupervised") probation, ending \(SentenceFormat.shortDate(h.probation.ends))")
                .font(.callout)
            if h.probation.imposedInThisCourt {
                Text("You imposed this sentence.").font(.caption).foregroundStyle(.purple)
            } else {
                Text(h.probation.origin ?? "Another judge imposed this sentence.").font(.caption).foregroundStyle(.secondary)
            }
            if let conditions = h.probation.conditions, !conditions.isEmpty {
                Divider()
                Text("Special conditions").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                BulletList(items: conditions).font(.caption)
            }
            if let monthly = h.probation.monthlyObligation, monthly > 0 {
                Text("Monthly payment obligation: about \(SentenceFormat.dollars(monthly))").font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()

        originalCase

        SectionTitle(text: "Order", icon: "hammer.fill")
        VStack(alignment: .leading, spacing: 8) {
            // Holding the violation for the new case is only a choice when the new case is in this court, and while that case is
            // undecided no sentence is activated or served: the probationer stays on the hold until the new case is decided.
            // A new offense or absconding is not a technical violation: confinement in response to violation (CRV) and quick dips are not available for it (G.S. 15A-1344(d2)).
            ForEach(HearingDecision.allCases.filter { d in
                h.newCaseDocket == nil ? (d != .holdForNewCase && !((h.absconded || h.newCriminalConduct) && [.crv, .quickDip].contains(d))) : ![.revoke, .crv, .quickDip].contains(d)
            }, id: \.self) { decision in
                ChoiceRow(title: decision.label,
                          subtitle: decision == .crv ? "\(ViolationHearings.crvDays(h)) days here. " + decision.detail
                            : (decision == .revoke ? "Activates \(ViolationHearings.exposureText(h.probation)) after CRV credit. " + decision.detail : decision.detail),
                          selected: session.rulings.decision == decision) {
                    session.rulings.decision = decision
                }
            }
            if session.rulings.finding != nil && session.rulings.finding != .established
                && [HearingDecision.quickDip, .crv, .revoke].contains(session.rulings.decision) {
                Label("You found no willful violation. A sanction now may be vacated on appeal.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if !session.canRevoke && session.rulings.decision == .revoke {
                Label("Heads up: there's no new offense, absconding, or two prior CRVs here. The statute doesn't authorize revocation, and it may be reversed on appeal.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            LawLink(lawID: "crv")
        }
        .card()

        if session.rulings.decision == .modify {
            SectionTitle(text: "Modifications", icon: "slider.horizontal.3")
            VStack(alignment: .leading, spacing: 12) {
                ConditionToggle(title: "Add substance abuse / mental health assessment and treatment", isOn: $session.rulings.addTreatment)
                ConditionToggle(title: "Add random drug testing", isOn: $session.rulings.addTesting)
                ConditionToggle(title: "Add curfew", isOn: $session.rulings.addCurfew)
                ConditionToggle(title: "Add 60 days of house arrest with electronic monitoring", isOn: $session.rulings.addHouseArrest)
                Stepper(value: $session.rulings.extendMonths, in: 0...extensionCap, step: 6) {
                    Text("Extend probation: \(session.rulings.extendMonths) months").font(.subheadline)
                }
                if extensionCap < 24 {
                    Text(extensionCap == 0
                         ? "Probation can't be extended: the term already reaches the five-year limit (G.S. 15A-1342(a))."
                         : "Probation can be extended by at most \(extensionCap) more months: the total term can't exceed five years (G.S. 15A-1342(a)).")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .card()
        }

        VStack(alignment: .leading) {
            ConditionToggle(title: "Remit remaining fees and costs",
                            detail: "Forgive unpaid fees. Doesn't affect restitution owed to a victim.",
                            isOn: $session.rulings.remitFees)
        }
        .card()

        PrimaryButton(title: "Enter Order", icon: "hammer.fill", enabled: session.rulings.decision != nil && (session.rulings.finding != nil || session.rulings.decision == .holdForNewCase),
                      hint: "Make a finding and choose an order above.") {
            Haptics.gavel()
            session.finish()
        }
    }

    @ViewBuilder
    private func outcomeView(_ outcome: HearingOutcome) -> some View {
        Text("Order Entered")
            .font(.system(.largeTitle, design: .serif).weight(.bold))
        Text("\(h.probation.docket) · \(h.personName)")
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(outcome.lines, id: \.self) { Text($0).font(.callout) }
        }
        .card()
        SectionTitle(text: "Tomorrow's paper", icon: "newspaper.fill")
        NewsCard(item: outcome.news)
        PrimaryButton(title: "Return to Chambers", icon: "house.fill") {
            game.completeHearing(h, outcome: outcome)
            dismiss()
        }
    }
}

/// The judge speaking to the probationer directly, in a hearing.
struct ProbationerSheet: View {
    @ObservedObject var session: HearingSession
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var settings = AISettings.shared
    @State private var draft = ""
    @State private var thinking = false
    @State private var errorText: String?

    private static let starters = ["What happened?", "Do you admit the violation?", "Why should I give you another chance?", "Are you working right now?"]

    private func send(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !thinking else { return }
        draft = ""
        errorText = nil
        thinking = true
        Task { @MainActor in
            if let error = await session.askProbationer(question) {
                errorText = error
                draft = question
            }
            thinking = false
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                FixedWidthScroll {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("\(session.hearing.personName) stands at the defense table beside counsel.")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(session.probationerTranscript) { TranscriptBubble(entry: $0) }
                        if thinking {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("\(session.hearing.personName) is answering…").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if let errorText {
                            Label(errorText, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                        }
                        if session.probationerTranscript.isEmpty {
                            ForEach(Self.starters, id: \.self) { q in
                                Button(q) { send(q) }.font(.callout).buttonStyle(.bordered)
                            }
                        }
                    }
                    .padding()
                }
                VStack(spacing: 6) {
                    HStack(alignment: .bottom, spacing: 8) {
                        TextField("Say something to \(session.hearing.personName)…", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 18).fill(Theme.surface))
                            .submitLabel(.send)
                            .onSubmit { send(draft) }
                        Button { send(draft) } label: {
                            Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                                .foregroundStyle(draft.isEmpty || thinking ? Color.secondary : Theme.gold)
                        }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || thinking)
                    }
                    Text(settings.activeLabel).font(.caption2).foregroundStyle(.secondary)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .background(Theme.background)
            .navigationTitle(session.hearing.personName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
