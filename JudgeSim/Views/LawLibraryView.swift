import SwiftUI

struct LawLibraryView: View {
    /// Laws to pin at the top, e.g. those relevant to the case being heard.
    var highlightIDs: [String] = []
    var showsDoneButton = false
    /// Pin the bond guide at the top: the judge is setting conditions of release.
    var highlightBondGuide = false

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    Section {
                        NavigationLink {
                            PunishmentChartView()
                        } label: {
                            Label("Felony & Misdemeanor Punishment Charts", systemImage: "tablecells.fill")
                                .font(.body.weight(.semibold))
                        }
                        NavigationLink {
                            BondGuideView()
                        } label: {
                            Label("Bond Guide: Ranges by Severity", systemImage: "dollarsign.circle.fill")
                                .font(.body.weight(.semibold))
                        }
                        NavigationLink {
                            CountyDirectoryView()
                        } label: {
                            Label("Hollis County Directory", systemImage: "map.fill")
                                .font(.body.weight(.semibold))
                        }
                    }
                }

                if query.isEmpty && highlightBondGuide {
                    Section("Relevant to this hearing") {
                        NavigationLink {
                            BondGuideView()
                        } label: {
                            Label("Bond Guide: Ranges by Severity", systemImage: "dollarsign.circle.fill")
                                .font(.body.weight(.semibold))
                        }
                    }
                }

                if query.isEmpty && !highlightIDs.isEmpty {
                    Section("Relevant to this case") {
                        ForEach(highlightIDs.compactMap(LawLibrary.lawIfPresent)) { law in
                            row(law)
                        }
                    }
                }

                ForEach(LawCategory.allCases) { category in
                    let laws = filtered.filter { $0.category == category }
                    if !laws.isEmpty {
                        Section {
                            ForEach(laws) { law in row(law) }
                        } header: {
                            Label(category.rawValue, systemImage: category.icon)
                        }
                    }
                }

                Section {
                    Text(LawLibrary.disclaimer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .benchBackground()
            .navigationTitle("Law Library")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search statutes, rules, defenses")
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .toolbar {
                if showsDoneButton {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
            .modifier(OptionalSettingsGear(show: !showsDoneButton))
        }
    }

    private var filtered: [Law] {
        guard !query.isEmpty else { return LawLibrary.all }
        let q = query.lowercased()
        return LawLibrary.all.filter {
            $0.title.lowercased().contains(q)
                || $0.summary.lowercased().contains(q)
                || $0.statute.lowercased().contains(q)
                || $0.category.rawValue.lowercased().contains(q)
        }
    }

    private func row(_ law: Law) -> some View {
        NavigationLink {
            LawDetailView(law: law)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(law.title).font(.body.weight(.semibold))
                HStack(spacing: 6) {
                    Text(law.statute)
                    if let cls = law.ncClass {
                        Text("·")
                        Text(cls.label)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }
}

struct LawDetailView: View {
    let law: Law

    var body: some View {
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 16) {
                header

                Text(law.summary)
                    .card()

                if let special = law.specialPunishment {
                    Label(special, systemImage: "exclamationmark.octagon.fill")
                        .font(.callout)
                        .card(tint: Theme.bad)
                }

                if let cls = law.ncClass, law.specialPunishment == nil || cls != .A {
                    ClassPunishmentTable(cls: cls)
                }

                if !law.elements.isEmpty {
                    SectionTitle(text: law.category.isOffense ? "Elements the State must prove" : "Key rules", icon: "list.number")
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(law.elements.enumerated()), id: \.offset) { index, element in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(Theme.gold.opacity(0.2)))
                                Text(element).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .card()
                }

                if !law.defenses.isEmpty {
                    SectionTitle(text: "Common defenses", icon: "shield.lefthalf.filled")
                    BulletList(items: law.defenses).card()
                }
                if let notes = law.notes {
                    Label(notes, systemImage: "info.circle.fill")
                        .font(.callout)
                        .card(tint: .orange)
                }
                if !law.related.isEmpty {
                    SectionTitle(text: "See also", icon: "link")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(law.related, id: \.self) { LawLink(lawID: $0) }
                        }
                    }
                }
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle(law.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(law.category.rawValue, systemImage: law.category.icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.gold)
            Text(law.title)
                .font(.system(.largeTitle, design: .serif).weight(.bold))
            HStack {
                Pill(text: law.statute, icon: "book.closed")
                if let cls = law.ncClass {
                    Pill(text: cls.label, color: cls.isFelony ? Theme.bad : .orange)
                }
            }
        }
    }
}

/// The punishment-chart row for one class, at every prior record level.
struct ClassPunishmentTable: View {
    let cls: NCClass

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(cls.isFelony ? "Typical sentence (presumptive minimum, months)" : "Authorized sentence (days)",
                  systemImage: "scalemass.fill")
                .font(.headline)

            if cls == .A {
                Text("Life imprisonment without parole, or death in a capital case.").font(.callout)
            } else if cls.isFelony, let cells = StructuredSentencing.felonyGrid[cls] {
                ForEach(Array(cells.enumerated()), id: \.offset) { index, cell in
                    HStack(alignment: .firstTextBaseline) {
                        Text("Level \(SentenceFormat.romanLevels[index])")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 70, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(cell.presumptive.text) · \(SentenceFormat.months(cell.presumptive.low))–\(SentenceFormat.months(cell.presumptive.high))")
                                .font(.subheadline)
                            Text("Mitigated \(cell.mitigated.low)–\(cell.mitigated.high) · Aggravated \(cell.aggravated.map { "\($0.low)–\($0.high)" } ?? "LWOP") · \(cell.dispositionCode)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Text("Ranges are for the minimum term. The maximum is about 120% of the minimum plus \(cls.severity <= NCClass.E.severity ? 12 : 9) months of post-release supervision. A = Active, I = Intermediate, C = Community.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let cells = StructuredSentencing.misdemeanorGrid[cls] {
                ForEach(Array(cells.enumerated()), id: \.offset) { index, cell in
                    HStack {
                        Text("Level \(SentenceFormat.romanLevels[index])")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 70, alignment: .leading)
                        Text("1–\(cell.maxDays) day\(cell.maxDays == 1 ? "" : "s") · \(cell.dispositionCode)").font(.subheadline)
                    }
                }
                Text("Level I: no prior convictions. II: 1–4. III: 5 or more." + (cls.maxFine.map { " Maximum fine \(SentenceFormat.dollars($0))." } ?? " Fine in the court's discretion."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            LawLink(lawID: cls.isFelony ? "punishmentChart" : "misdemeanorSentencing")
        }
        .card(tint: Theme.gold)
    }
}

struct PunishmentChartView: View {
    @State private var selected: NCClass = .D

    private let felonyClasses: [NCClass] = [.B1, .B2, .C, .D, .E, .F, .G, .H, .I]
    private let misdemeanorClasses: [NCClass] = [.misdA1, .misd1, .misd2, .misd3]

    var body: some View {
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 16) {
                Text("North Carolina Structured Sentencing, for offenses committed on or after October 1, 2013. Find the offense class and the defendant's prior record level.")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                SectionTitle(text: "Felonies", icon: "tablecells")
                classPicker(felonyClasses)
                SectionTitle(text: "Misdemeanors", icon: "tablecells")
                classPicker(misdemeanorClasses)

                ClassPunishmentTable(cls: selected)

                HStack {
                    LawLink(lawID: "priorRecord")
                    LawLink(lawID: "habitualFelon")
                }
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle("Punishment Charts")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func classPicker(_ classes: [NCClass]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(classes, id: \.self) { cls in
                    Button {
                        withAnimation(.snappy) { selected = cls }
                    } label: {
                        Text(cls.rawValue)
                            .font(.headline)
                            .frame(minWidth: 44, minHeight: 36)
                            .background(RoundedRectangle(cornerRadius: 8).fill(selected == cls ? Theme.gold : Theme.raised))
                            .foregroundStyle(selected == cls ? Color.black : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}


/// What a bond usually looks like for each class of offense, from the county schedule the hearings use.
struct BondGuideView: View {
    /// The case being heard: its class, schedule and the range for this defendant go at the top.
    var reference: BondGuide.Reference? = nil

    var body: some View {
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 16) {
                if let ref = reference {
                    SectionTitle(text: "Relevant to this case", icon: "scope")
                    VStack(alignment: .leading, spacing: 6) {
                        if ref.holdWithoutBond {
                            Text("\(ref.label): usually held without bond (G.S. 15A-533). If released: secured with house arrest; schedule \(BondGuide.money(ref.schedule)).").font(.callout)
                        } else {
                            Text("County schedule for a \(ref.label): \(BondGuide.money(ref.schedule)).").font(.callout)
                            Text("For this defendant: about \(BondGuide.text(ref.range)) secured" + (ref.reasons.isEmpty ? " (clean record, nothing missed)." : " (\(ref.reasons.joined(separator: ", "))).")).font(.callout.weight(.semibold))
                            if let u = ref.unsecured { Text("An unsecured bond of \(BondGuide.text(u)) is usual here.").font(.callout) }
                        }
                    }
                    .card(tint: Theme.gold)
                    card(BondGuide.row(ref.cls))
                    SectionTitle(text: "Every class", icon: "list.bullet")
                }
                Text("A starting point for setting conditions of release. The county's bond schedule (G.S. 15A-535) sets a figure for each class of offense; the court then weighs the record, missed court dates, danger to the community and what the defendant can pay (G.S. 15A-534). The ranges below are what the State and defense usually argue from, not limits: you may set any amount that fits the person and the charge.")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 6) {
                    Label("How the figure moves", systemImage: "slider.horizontal.3").font(.headline)
                    Text("• About 25% more for each prior felony (up to six)")
                    Text("• About 10% more for each prior misdemeanor (up to five)")
                    Text("• About 50% more for each missed court date (up to three)")
                    Text("• About 25% more for a violent charge against a person")
                    Text("• A clean-record, non-violent misdemeanor is usually an unsecured bond or a written promise to appear")
                    Text("• Impaired driving has no class of its own and is set like a Class 1 misdemeanor")
                    Text("• Class A felonies and murder are held without bond (G.S. 15A-533); if released at all, secured with house arrest")
                }
                .font(.callout)

                SectionTitle(text: "Felonies", icon: "scalemass")
                ForEach(BondGuide.felonyClasses.map(BondGuide.row)) { card($0) }
                SectionTitle(text: "Misdemeanors", icon: "scalemass")
                ForEach(BondGuide.misdemeanorClasses.map(BondGuide.row)) { card($0) }

                HStack {
                    LawLink(lawID: "priorRecord")
                }
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle("Bond Guide")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func card(_ r: BondGuideRow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(r.label).font(.headline)
                Spacer()
                Text("Schedule \(BondGuide.money(r.schedule))").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            }
            if r.cls == .A {
                Text("Hold without bond (G.S. 15A-533). If released: secured, with house arrest, up to $1,000,000.").font(.callout)
            } else {
                line("Clean record, nothing missed", BondGuide.text(r.clean) + " secured")
                line("Violent charge, no record", BondGuide.text(r.violent) + " secured")
                line("Two prior felonies and a missed court date", BondGuide.text(r.withRecord) + " secured")
                if let u = r.unsecured { line("Non-violent, no record", BondGuide.text(u) + " unsecured") }
                if r.cls.severity <= NCClass.E.severity { Text("Usually secured with house arrest when the charge is violent or the record is long.").font(.caption).foregroundStyle(.secondary) }
            }
            if !r.examples.isEmpty {
                Text("Examples: " + r.examples.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.callout)
            Spacer()
            Text(value).font(.callout.weight(.semibold))
        }
    }
}
