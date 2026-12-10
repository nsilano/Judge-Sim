import SwiftUI

struct RootView: View {
    @EnvironmentObject private var game: GameState

    var body: some View {
        if game.judgeName == nil || game.county == nil {
            OnboardingView().readableColumn()
        } else {
            TabView {
                ChambersView()
                    .onAppear { Breadcrumbs.note("tab: Chambers") }
                    .tabItem { Label("Chambers", systemImage: "building.columns.fill") }
                CourtCalendarView()
                    .onAppear { Breadcrumbs.note("tab: Calendar") }
                    .tabItem { Label("Calendar", systemImage: "calendar") }
                RecordsView()
                    .onAppear { Breadcrumbs.note("tab: Records") }
                    .tabItem { Label("Records", systemImage: "archivebox.fill") }
                CorrectionsView()
                    .onAppear { Breadcrumbs.note("tab: Corrections") }
                    .tabItem { Label("Corrections", systemImage: "lock.shield.fill") }
                    .badge(game.corrections?.openNotice?.kind == .releases ? 1 : 0)
                LawLibraryView()
                    .onAppear { Breadcrumbs.note("tab: Law Library") }
                    .tabItem { Label("Law Library", systemImage: "books.vertical.fill") }
            }
            .readableColumn()
        }
    }
}

struct OnboardingView: View {
    @EnvironmentObject private var game: GameState
    @State private var name = ""
    // A career opens on a Monday, so the first week is a full week with its calendar call.
    @State private var startDay = CourtCalendar.weekday(onOrAfter: CourtCalendar.monday(onOrAfter: Date()))
    @State private var openingTime = CourtCalendar.opening(on: Date(), minutesAfterMidnight: 9 * 60 + 30)

    var body: some View {
        FixedWidthScroll {
            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    VersionBadge()
                }
                Image(systemName: "building.columns.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(Theme.gold)
                    .padding(.top, 24)
                Text("Judge Sim")
                    .font(.system(size: 44, weight: .bold, design: .serif))
                Text("You have been elected Resident Superior Court Judge for Hollis County, North Carolina. Defendants in your courtroom have waived their right to a jury, so the facts, the law, and the sentence are yours to decide.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 14) {
                    feature("doc.text.magnifyingglass", "Pretrial motions", "Suppression hearings and speedy-trial motions.")
                    feature("person.3.fill", "Bench trials", "Hear the evidence and rule on objections under the North Carolina Rules of Evidence.")
                    feature("scalemass.fill", "Structured Sentencing", "Prior record levels, aggravating and mitigating factors, habitual felon status, and probation.")
                    feature("person.2.wave.2.fill", "One county", "The same prosecutors, defenders, and officers, and the same people coming back through your courtroom.")
                    feature("newspaper.fill", "Consequences", "Appeals, news, and what happens to people after they leave your courtroom.")
                }
                .card()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Your name").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    TextField("e.g. Morgan Avery", text: $name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Your first day on the bench").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    DatePicker("First court date", selection: $startDay, displayedComponents: .date)
                    DatePicker("Court opens at", selection: $openingTime,
                               in: CourtCalendar.opening(on: Date(), minutesAfterMidnight: 8 * 60)...CourtCalendar.opening(on: Date(), minutesAfterMidnight: 11 * 60),
                               displayedComponents: .hourAndMinute)
                    Text("You set your own court calendar: the days you sit, how many trials and hearings each day takes, and when each case is tried. Each week opens with a calendar call on the first day you sit. There is no score: only the record you build.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface))

                PrimaryButton(title: "Take the Oath of Office", icon: "hand.raised.fill",
                              enabled: !name.trimmingCharacters(in: .whitespaces).isEmpty) {
                    Haptics.gavel()
                    let time = CourtCalendar.calendar.dateComponents([.hour, .minute], from: openingTime)
                    let start = CourtCalendar.calendar.date(bySettingHour: time.hour ?? 9, minute: time.minute ?? 30, second: 0, of: startDay) ?? startDay
                    game.startCareer(name: name.trimmingCharacters(in: .whitespaces), start: start)
                }

                Text(LawLibrary.disclaimer)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .background(Theme.background)
    }

    private func feature(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Theme.gold)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold))
                Text(text).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

struct ChambersView: View {
    @EnvironmentObject private var game: GameState
    @State private var activeItem: DocketItem?
    @State private var showLeave = false
    @State private var leaveWeeks = 2
    @State private var confirmStepDown = false

    var body: some View {
        NavigationStack {
            FixedWidthScroll {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if game.unseated { unseatedCard }
                    if let notice = game.corrections?.openNotice { sheriffBar(notice) }
                    docketPanel
                    courtTiles
                    newsPanel
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle("Chambers")
            .navigationBarTitleDisplayMode(.inline)
            .settingsGear()
            .sheet(isPresented: $showLeave) { leaveSheet }
            .fullScreenCover(item: $activeItem) { item in
                if let county = game.county, let judgeName = game.judgeName {
                    switch item {
                    case .trial(let courtCase, let resume):
                        CourtroomView(courtCase: courtCase, judgeName: judgeName, county: county, resume: resume)
                            .environmentObject(game)
                            .readableColumn()
                    case .hearing(let hearing):
                        HearingView(hearing: hearing, judgeName: judgeName, county: county)
                            .environmentObject(game)
                            .readableColumn()
                    case .calendar(let call):
                        CalendarCallView(call: call)
                            .environmentObject(game)
                            .readableColumn()
                    }
                }
            }
        }
    }

    private var leaveSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Take \(leaveWeeks) week\(leaveWeeks == 1 ? "" : "s") off", value: $leaveWeeks, in: 1...12)
                    LabeledContent("Back on the bench", value: CourtCalendar.dayTitle(game.leaveReturnDate(weeks: leaveWeeks)))
                    LabeledContent("Leave left this year", value: "\(game.leaveLeft) court days")
                } footer: {
                    Text("Time keeps moving while you're away: sentences end, people are released, probation runs its course, and appeals are decided. Matters set during your leave move to the first days with room after it. To book single days, use the Calendar tab.")
                }
            }
            .benchBackground()
            .navigationTitle("Time Off")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showLeave = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Take Leave") {
                        showLeave = false
                        withAnimation { game.takeLeave(weeks: leaveWeeks) }
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var header: some View {
        let jail = game.corrections?.log.last?.jail ?? 0
        let beds = max(1, game.corrections?.beds ?? 1)
        let open = game.today?.entries.filter(\.isOpen).count ?? 0
        return VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text((game.county?.name ?? "").uppercased() + " SUPERIOR COURT")
                        .font(.system(size: 11, weight: .semibold)).tracking(2.4).foregroundStyle(Theme.gold)
                    Spacer()
                    VersionBadge()
                }
                Text("Hon. \(game.judgeName ?? "")")
                    .font(.system(size: 30, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.text)
                Text("\(game.title) · Week \(game.weekNumber) · " + SentenceFormat.date(game.currentDate))
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.gold.opacity(0.7)).frame(height: 1) }
            GaugeStrip(cells: [
                .init(label: "Open today", value: "\(open)"),
                .init(label: "Awaiting dates", value: "\(game.awaiting.count)"),
                .init(label: "Jail", value: "\(jail)/\(beds)", fraction: Double(jail) / Double(beds), warn: jail > beds)
            ])
        }
    }

    /// Today's matters as numbered rows in one panel, with the two day-ending buttons side by side beneath.
    private var docketPanel: some View {
        let day = game.today
        let remaining = day?.entries.filter(\.isOpen).count ?? 0
        return Panel("Today's docket", icon: "calendar",
                     trailing: day.map { $0.isComplete ? "Docket clear" : "\(remaining) left" }) {
            VStack(alignment: .leading, spacing: 0) {
                if let day {
                    Text(CourtCalendar.dayTitle(day.date))
                        .font(.system(.title3, design: .serif).weight(.bold))
                        .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 8)
                    if !game.awaiting.isEmpty {
                        let urgent = game.awaiting.filter { game.urgency(of: $0).level >= .urgent }.count
                        Label("\(game.awaiting.count) case\(game.awaiting.count == 1 ? "" : "s") need a trial date"
                              + (urgent > 0 ? " · \(urgent) urgent" : "") + " · Calendar tab",
                              systemImage: "tray.full.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(urgent > 0 ? Theme.bad : Theme.gold)
                            .padding(.horizontal, 14).padding(.bottom, 10)
                    }
                    ForEach(Array(day.entries.enumerated()), id: \.element.id) { index, entry in
                        Rectangle().fill(Theme.border).frame(height: 1)
                        docketRow(entry, number: index + 1)
                    }
                    Rectangle().fill(Theme.border).frame(height: 1)
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                Haptics.gavel()
                                withAnimation { game.adjourn() }
                            } label: {
                                Label("Adjourn", systemImage: "moon.stars.fill")
                            }
                            .buttonStyle(BrassButtonStyle())
                            Button {
                                Haptics.tap()
                                showLeave = true
                            } label: {
                                Label("Time Off", systemImage: "beach.umbrella.fill")
                            }
                            .buttonStyle(OutlineButtonStyle())
                        }
                        Text((remaining > 0 ? "\(remaining) matter\(remaining == 1 ? "" : "s") not reached will go to the next day with room. " : "")
                             + "Court next sits \(CourtCalendar.dayTitle(game.nextCourtDate)). Adjourning moves the world to that day: sentences run, appeals come down, and new cases are filed.")
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .padding(14)
                } else {
                    Text("No court is set for today.").font(.callout).foregroundStyle(Theme.secondaryText).padding(14)
                }
            }
        }
    }

    private func docketRow(_ entry: DocketEntry, number: Int) -> some View {
        Button {
            Haptics.tap()
            activeItem = game.open(entry.id)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 4) {
                    Text("\(number)").font(.system(size: 11, weight: .bold).monospacedDigit()).foregroundStyle(Theme.secondaryText)
                    Image(systemName: statusIcon(entry)).font(.title3).foregroundStyle(statusColor(entry))
                }
                .frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.title).font(.system(.subheadline, design: .serif).weight(.semibold))
                        .foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                    Text(entry.subtitle).font(.caption).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.leading)
                    if let note = entry.note, entry.isOpen {
                        Text(note).font(.caption2).foregroundStyle(Theme.lightGold).multilineTextAlignment(.leading)
                    }
                    if let outcome = entry.outcome, !entry.isOpen {
                        Text(outcome).font(.caption2).foregroundStyle(Theme.secondaryText).lineLimit(2).multilineTextAlignment(.leading)
                    }
                    if entry.isOpen, case .trial(let c) = entry.matter, c.defendant.isReturning {
                        Label("You've seen this defendant before.", systemImage: "arrow.uturn.left")
                            .font(.caption2).foregroundStyle(Theme.lightGold)
                    }
                }
                Spacer(minLength: 4)
                if entry.isOpen {
                    VStack(alignment: .trailing, spacing: 6) {
                        if entry.status == .inProgress {
                            Text(entry.resume == nil ? "START OVER" : "RESUME")
                                .font(.system(size: 9, weight: .bold)).tracking(1)
                                .foregroundStyle(Theme.background)
                                .padding(.horizontal, 6).padding(.vertical, 3)
                                .background(Rectangle().fill(Color.orange))
                        }
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Theme.gold)
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .opacity(entry.isOpen ? 1 : 0.55)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelRowStyle())
        .disabled(!entry.isOpen)
    }

    private func sheriffBar(_ notice: SheriffNotice) -> some View {
        AlertBar(icon: notice.kind == .releases ? "exclamationmark.triangle.fill" : "bell.fill",
                 title: notice.kind == .releases ? "Sheriff: early releases ordered" : "Sheriff: jail near capacity",
                 message: notice.message + (notice.kind == .releases ? " Open Corrections to choose who goes." : " Corrections shows who is held and why."),
                 color: notice.kind == .releases ? Theme.bad : Theme.gold)
    }

    /// The home screen's grid: each tile opens one of the things that used to be stacked down the page.
    private var courtTiles: some View {
        let survey = game.liveSurvey
        let decided = game.freshAppeals.compactMap { id in game.appeals.first { $0.id == id } }
        return TileGrid {
            if !decided.isEmpty {
                NavigationLink { DetailScroll("Court of Appeals") { appealsDecidedCard } } label: {
                    ActionTile(icon: "building.columns.fill", title: "From the Court of Appeals",
                               detail: "\(decided.filter(\.wasReversed).count) changed · \(decided.filter { !$0.wasReversed && !$0.isMoot }.count) upheld",
                               badge: "\(decided.count)", warn: decided.contains(where: \.wasReversed))
                }.buttonStyle(.plain)
            }
            if !game.digest.isEmpty {
                NavigationLink { DetailScroll("Since you last sat") { digestCard } } label: {
                    ActionTile(icon: "envelope.open.fill", title: "Since you last sat",
                               detail: "Releases, arrests and decisions", badge: "\(game.digest.count)")
                }.buttonStyle(.plain)
            }
            if !game.history.isEmpty || !game.reputation.isEmpty {
                NavigationLink { DetailScroll("Standing with the bar") { standingCard(survey) } } label: {
                    ActionTile(icon: "person.3.sequence.fill", title: "Standing with the bar",
                               detail: "Lawyers, public and appeals record", badge: "\(survey.overall)")
                }.buttonStyle(.plain)
            }
            if !game.history.isEmpty {
                NavigationLink { RulingOutcomesView() } label: {
                    ActionTile(icon: "arrow.triangle.branch", title: "Where your rulings went",
                               detail: "Bonds, pleas, sentences, appeals")
                }.buttonStyle(.plain)
            }
            if game.history.contains(where: { $0.resolvedKind == "trial" }), let county = game.county {
                NavigationLink { DetailScroll("Around the courthouse") { courthouseMoodCard(county) } } label: {
                    ActionTile(icon: "bubble.left.and.bubble.right.fill", title: "Around the courthouse",
                               detail: "What the bar and town are saying")
                }.buttonStyle(.plain)
            }
            if let county = game.county {
                NavigationLink { CourthouseView(county: county) } label: {
                    ActionTile(icon: "building.2.fill", title: county.courthouse, detail: "Who's who in the county")
                }.buttonStyle(.plain)
            }
        }
    }

    private var newsPanel: some View {
        Panel(game.county?.newspaper ?? "Local news", icon: "newspaper.fill") {
            VStack(spacing: 10) {
                if game.news.isEmpty {
                    Text("Nothing in the paper yet.").font(.callout).foregroundStyle(Theme.secondaryText)
                }
                ForEach(game.news.prefix(3)) { item in NewsCard(item: item) }
            }
            .padding(12)
        }
    }

    /// What the lawyers who appear before the judge are saying, from what the judge has done.
    private func courthouseMoodCard(_ county: County) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Around the courthouse", icon: "bubble.left.and.bubble.right.fill")
            Text(game.mood.line(prosecutor: "District Attorney \(county.districtAttorney)"))
                .font(.system(.callout, design: .serif)).italic()
            Text(game.mood.line(defender: "Chief Public Defender \(county.chiefPublicDefender)"))
                .font(.system(.callout, design: .serif)).italic()
            Text(Community.townTalk(standing: game.stats.communityStanding ?? 0))
                .font(.system(.callout, design: .serif)).italic()
            Text("Prosecutors remember acquittals and light sentences, and defenders remember prison terms. The public remembers how the cases it followed ended, and the newspaper poll at New Year shows it. The DA's plea offers at your calendar calls follow the office's mood.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .card()
    }

    /// The voters have spoken; the judge decides what comes next.
    private var unseatedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "You lost the election", icon: "envelope.badge.fill")
            Text("Your term ends at the close of the year. A former Superior Court judge can still be commissioned to hear cases on emergency assignment, or you can step down and begin a new career somewhere else.")
                .font(.callout)
            PrimaryButton(title: "Keep Sitting as an Emergency Judge", icon: "hammer.fill") {
                withAnimation { game.continueAsEmergencyJudge() }
            }
            Button(role: .destructive) {
                confirmStepDown = true
            } label: {
                Label("Step Down and Start a New Career", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .confirmationDialog("Step down from the bench?", isPresented: $confirmStepDown, titleVisibility: .visible) {
                Button("Step Down and Erase This Career", role: .destructive) { withAnimation { game.resetCareer() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every case, person, and news story from this career is erased. This can't be undone.")
            }
        }
        .card(tint: .orange)
    }

    private var earlierSurveys: [BarSurvey] {
        let year = CourtCalendar.calendar.component(.year, from: game.currentDate)
        return game.reputation.filter { $0.year < year }
    }

    /// Where the judge stands now, from the record so far; the bar's year-end surveys are listed below it.
    private func standingCard(_ survey: BarSurvey) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                surveyRow("Lawyers overall", survey.overall)
                surveyRow("Prosecutors", survey.prosecutors)
                surveyRow("Defense lawyers", survey.defenseBar)
                surveyRow("Public approval", survey.publicApproval)
                if let affirmed = survey.affirmedPercent {
                    Text("Affirmed on appeal: \(affirmed)% of decided appeals").font(.caption).foregroundStyle(.secondary)
                }
                ForEach(survey.comments, id: \.self) { Text($0).font(.callout).italic() }
                StandingRecentList(shifts: Array((game.stats.ledger?.recent ?? []).prefix(6)))
                if !earlierSurveys.isEmpty {
                    Text("Year-end surveys: " + earlierSurveys.prefix(5).map { "\(String($0.year)): \($0.overall)" }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.top, 6)
        } label: {
            HStack {
                SectionTitle(text: "Standing with the bar", icon: "person.3.sequence.fill")
                Spacer()
                Text(verbatim: "\(survey.overall)/100").font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
            }
        }
        .card()
    }

    private func surveyRow(_ label: String, _ value: Int) -> some View {
        HStack {
            Text(label).font(.subheadline)
            Spacer()
            ProgressView(value: Double(value), total: 100).frame(width: 110).tint(value >= 60 ? Theme.good : (value >= 40 ? .orange : Theme.bad))
            Text("\(value)").font(.subheadline.monospacedDigit()).frame(width: 30, alignment: .trailing)
        }
    }

    /// The Court of Appeals decided cases from this court since the judge last sat: upheld or changed, and why.
    private var appealsDecidedCard: some View {
        let decided = game.freshAppeals.compactMap { id in game.appeals.first { $0.id == id } }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: "From the Court of Appeals", icon: "building.columns.fill")
                Spacer()
                Button("Dismiss") { withAnimation { game.clearFreshAppeals() } }
                    .font(.caption.weight(.semibold))
            }
            Text("\(decided.filter { !$0.wasReversed && !$0.isMoot }.count) upheld · \(decided.filter(\.wasReversed).count) changed"
                 + (decided.contains(where: \.isMoot) ? " · \(decided.filter(\.isMoot).count) moot" : ""))
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(decided) { appeal in
                NavigationLink {
                    AppealDetail(appeal: appeal, today: game.currentDate)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(appeal.caption).font(.system(.subheadline, design: .serif).weight(.semibold)).foregroundStyle(.primary)
                        AppealDecisionCard(appeal: appeal, compact: true)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    /// Appeals decided, releases, and arrests since the last court day, with appeals first.
    private var digestCard: some View {
        // Decisions shown in "From the Court of Appeals" aren't repeated here.
        let appeals = game.digest.filter { ($0.kind == .appeal && game.freshAppeals.isEmpty) || $0.kind == .exoneration }
        let others = game.digest.filter { $0.kind != .appeal && $0.kind != .exoneration }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: "Since you last sat", icon: "envelope.open.fill")
                Spacer()
                Button("Dismiss") { withAnimation { game.clearDigest() } }
                    .font(.caption.weight(.semibold))
            }
            if !appeals.isEmpty {
                Text("Appellate decisions").font(.caption.weight(.bold)).foregroundStyle(.orange)
                ForEach(appeals) { item in digestRow(item, highlight: true) }
            }
            if !others.isEmpty {
                if !appeals.isEmpty { Divider() }
                ForEach(others.prefix(6)) { item in digestRow(item, highlight: false) }
                if others.count > 6 {
                    Text("And \(others.count - 6) more in Records → News.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .card(tint: appeals.isEmpty ? nil : .orange)
    }

    private func digestRow(_ item: NewsItem, highlight: Bool) -> some View {
        DisclosureGroup {
            Text(item.body).font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            if let docket = item.docket {
                Text(docket).font(.caption2.monospaced()).foregroundStyle(.secondary)
            }
        } label: {
            Label {
                Text(item.headline).font(.subheadline.weight(highlight ? .semibold : .regular)).multilineTextAlignment(.leading)
            } icon: {
                Image(systemName: item.kind.icon).foregroundStyle(highlight ? Color.orange : Theme.gold)
            }
        }
        .tint(.primary)
    }

    private func statusIcon(_ entry: DocketEntry) -> String {
        switch entry.status {
        case .pending: return entry.icon
        case .inProgress: return "pause.circle.fill"
        case .done: return "checkmark.circle.fill"
        case .continued: return "arrow.forward.circle.fill"
        }
    }

    private func statusColor(_ entry: DocketEntry) -> Color {
        switch entry.status {
        case .pending: return Theme.gold
        case .inProgress: return .orange
        case .done: return .green
        case .continued: return .purple
        }
    }
}

struct CourthouseView: View {
    let county: County

    var body: some View {
        List {
            Section("Superior Court") {
                row("Clerk of Superior Court", county.clerk)
                row("Courthouse", county.courthouse)
                row("County seat", county.seat)
            }
            Section("District Attorney's Office") {
                row("District Attorney", county.districtAttorney)
                ForEach(county.assistantDAs, id: \.self) { row("Assistant District Attorney", $0) }
            }
            Section("Defense bar") {
                row("Chief Public Defender", county.chiefPublicDefender)
                ForEach(county.assistantPDs, id: \.self) { row("Assistant Public Defender", $0) }
                ForEach(county.privateCounsel, id: \.self) { row("Private counsel", $0) }
            }
            Section("Law enforcement") {
                row("Sheriff", county.sheriff)
                row("Chief of Police, Port Hollis", county.policeChief)
                ForEach(county.detectives, id: \.self) { row("\($0.title), \($0.agency)", $0.name) }
                ForEach(county.officers, id: \.self) { row("\($0.title), \($0.agency)", $0.name) }
                ForEach(county.troopers, id: \.self) { row("Trooper, N.C. State Highway Patrol", $0) }
            }
            Section("Communities") {
                Text(county.towns.joined(separator: " · "))
            }
        }
        .benchBackground()
        .navigationTitle(county.name)
    }

    private func row(_ role: String, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.body)
            Text(role).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// CaseRecordDetail and PersonDetail live in RecordDocuments.swift and PersonRecordView.swift.


/// The latest rulings that moved the judge's standing, newest first.
private struct StandingRecentList: View {
    let shifts: [StandingShift]

    var body: some View {
        if !shifts.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("What moved it lately").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(shifts) { StandingShiftRow(shift: $0) }
            }
            .padding(.top, 4)
        }
    }
}

private struct StandingShiftRow: View {
    let shift: StandingShift

    private var up: Bool { shift.biggest.change >= 0 }
    private var label: String { "\(shift.biggest.group) \(up ? "up" : "down")" }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: up ? "arrow.up" : "arrow.down")
                .font(.caption2.weight(.bold))
                .foregroundStyle(up ? Theme.good : Theme.bad)
            VStack(alignment: .leading, spacing: 1) {
                Text(shift.reason).font(.caption).fixedSize(horizontal: false, vertical: true)
                Text(verbatim: "\(SentenceFormat.shortDate(shift.date)) · \(label)").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}
