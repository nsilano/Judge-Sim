import SwiftUI

// The Marble Bench component kit: panels, tiles, tab strip, gauge strip, alert bars and button styles.
// Screens are built from these so the whole app shares one squared, brass-and-navy language.

/// A bordered panel with an engraved header strip and a brass rule under it.
struct Panel<Content: View>: View {
    let title: String
    var icon: String? = nil
    var trailing: String? = nil
    let content: () -> Content

    init(_ title: String, icon: String? = nil, trailing: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.icon = icon
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.caption.weight(.bold)).foregroundStyle(Theme.gold) }
                Text(title.uppercased()).font(.system(size: 11, weight: .bold)).tracking(1.8).foregroundStyle(Theme.lightGold)
                Spacer()
                if let trailing {
                    Text(trailing).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Theme.raised)
            Rectangle().fill(Theme.gold.opacity(0.7)).frame(height: 1)
            content()
        }
        .background(Theme.surface)
        .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
    }
}

/// A square tile for the dashboard grids: icon plate, title, one line of detail and an optional count badge.
struct ActionTile: View {
    let icon: String
    let title: String
    var detail: String? = nil
    var badge: String? = nil
    var warn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(warn ? Theme.bad : Theme.gold)
                    .frame(width: 36, height: 36)
                    .overlay(Rectangle().strokeBorder((warn ? Theme.bad : Theme.gold).opacity(0.7), lineWidth: 1))
                Spacer(minLength: 4)
                if let badge {
                    Text(badge)
                        .font(.system(size: 12, weight: .bold).monospacedDigit())
                        .foregroundStyle(Theme.background)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(warn ? Theme.bad : Theme.gold))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(Theme.surface)
        .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.gold.opacity(0.5)).frame(height: 2) }
        .contentShape(Rectangle())
    }
}

/// Two-column grid for ActionTiles.
struct TileGrid<Content: View>: View {
    let content: () -> Content
    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            content()
        }
    }
}

/// One connected strip of figures, divided by hairlines, with an optional fill bar under any of them.
struct GaugeStrip: View {
    struct Cell: Identifiable {
        let id = UUID()
        let label: String
        let value: String
        var fraction: Double? = nil
        var warn = false
    }
    let cells: [Cell]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(cells.enumerated()), id: \.element.id) { index, cell in
                VStack(alignment: .leading, spacing: 5) {
                    Text(cell.label.uppercased()).font(.system(size: 9.5, weight: .semibold)).tracking(1.1)
                        .foregroundStyle(Theme.secondaryText).lineLimit(1).minimumScaleFactor(0.8)
                    Text(cell.value).font(.system(.title2, design: .serif).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(cell.warn ? Theme.bad : Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                    if let f = cell.fraction {
                        GeometryReader { box in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Theme.border)
                                Rectangle().fill(cell.warn ? Theme.bad : Theme.gold).frame(width: box.size.width * min(1, max(0, f)))
                            }
                        }
                        .frame(height: 3)
                    } else {
                        Rectangle().fill(Color.clear).frame(height: 3)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                if index < cells.count - 1 {
                    Rectangle().fill(Theme.border).frame(width: 1)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.surface)
        .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
    }
}

/// A full-width banner for things that need the judge: a red or brass bar with an icon and a short message.
struct AlertBar: View {
    let icon: String
    let title: String
    var message: String? = nil
    var color: Color = Theme.gold

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.title3).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(.subheadline, design: .serif).weight(.bold)).foregroundStyle(Theme.text)
                if let message {
                    Text(message).font(.footnote).foregroundStyle(Theme.quoteText).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(color.opacity(0.12))
        .overlay(alignment: .leading) { Rectangle().fill(color).frame(width: 4) }
        .overlay(Rectangle().strokeBorder(color.opacity(0.45), lineWidth: 1))
    }
}

/// A row of tabs with an icon, a label, and an optional count, with a brass bar under the chosen one.
struct MarbleTabStrip<Tag: Hashable>: View {
    struct Item: Identifiable {
        let tag: Tag
        let icon: String
        let title: String
        var count: Int? = nil
        var id: Tag { tag }
    }
    let items: [Item]
    @Binding var selection: Tag

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let on = item.tag == selection
                Button {
                    Haptics.tap()
                    withAnimation(.easeOut(duration: 0.15)) { selection = item.tag }
                } label: {
                    VStack(spacing: 4) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: item.icon).font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(on ? Theme.gold : Theme.secondaryText)
                                .frame(height: 22)
                            if let count = item.count, count > 0 {
                                Text("\(count)").font(.system(size: 9, weight: .bold).monospacedDigit())
                                    .foregroundStyle(Theme.background)
                                    .padding(.horizontal, 4).padding(.vertical, 1)
                                    .background(Capsule().fill(on ? Theme.gold : Theme.secondaryText))
                                    .offset(x: 12, y: -5)
                            }
                        }
                        Text(item.title).font(.system(size: 11, weight: on ? .bold : .medium))
                            .foregroundStyle(on ? Theme.text : Theme.secondaryText)
                            .lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 9).padding(.bottom, 7)
                    .background(on ? Theme.raised : Color.clear)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(on ? Theme.gold : Color.clear).frame(height: 3)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(Theme.surface)
        .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
    }
}

/// Solid brass button: the main action on a panel.
struct BrassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .serif).weight(.bold))
            .foregroundStyle(Theme.background)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Rectangle().fill(configuration.isPressed ? Theme.lightGold : Theme.gold))
            .overlay(Rectangle().strokeBorder(Theme.lightGold.opacity(0.6), lineWidth: 1))
    }
}

/// Brass-outlined button: the quieter second action beside a brass one.
struct OutlineButtonStyle: ButtonStyle {
    var color: Color = Theme.gold
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .serif).weight(.semibold))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Rectangle().fill(configuration.isPressed ? color.opacity(0.18) : Color.clear))
            .overlay(Rectangle().strokeBorder(color.opacity(0.8), lineWidth: 1))
    }
}

/// Pressed-state highlight for rows inside panels.
struct PanelRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Theme.raised : Color.clear)
    }
}

/// A pushed screen that holds one of the dashboard's cards at full width.
struct DetailScroll<Content: View>: View {
    let title: String
    let content: () -> Content
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        FixedWidthScroll {
            VStack(alignment: .leading, spacing: 14) { content() }.padding()
        }
        .background(Theme.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}


/// A thin row for a list of destinations: a line icon, a title and detail, then a count or badge and a chevron.
struct LedgerRow: View {
    let icon: String
    let title: String
    var detail: String? = nil
    var count: String? = nil
    var badge: String? = nil
    var warn = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 17, weight: .regular)).foregroundStyle(warn ? Theme.bad : Theme.gold).frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(.body, design: .default)).foregroundStyle(Theme.text)
                if let detail { Text(detail).font(.caption).foregroundStyle(Theme.secondaryText) }
            }
            Spacer(minLength: 6)
            if let badge {
                Text(badge).font(.system(size: 12, weight: .bold).monospacedDigit()).foregroundStyle(Theme.background)
                    .padding(.horizontal, 8).padding(.vertical, 2).background(Capsule().fill(warn ? Theme.bad : Theme.gold))
            } else if let count {
                Text(count).font(.system(.body, design: .serif).weight(.bold)).foregroundStyle(Theme.text)
            }
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.secondaryText)
        }
        .contentShape(Rectangle())
    }
}
