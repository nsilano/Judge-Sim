import SwiftUI

/// Where each kind of ruling went: bonds, pleas, sentences, probation, appeals and the jail.
struct RulingOutcomesView: View {
    @EnvironmentObject private var game: GameState

    var body: some View {
        let groups = game.rulingOutcomes
        List {
            if groups.isEmpty {
                Section { Text("Nothing to show yet. Outcomes appear as your rulings play out.").foregroundStyle(.secondary) }
            }
            ForEach(groups) { group in
                Section {
                    ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                        HStack {
                            Text(row.label).font(.subheadline)
                            Spacer()
                            Text(row.value).font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                    }
                } header: {
                    Label(group.title, systemImage: group.icon)
                } footer: {
                    if let note = group.note { Text(note) }
                }
            }
        }
        .navigationTitle("Where Your Rulings Went")
        .navigationBarTitleDisplayMode(.inline)
    }
}
