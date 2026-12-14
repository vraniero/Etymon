import SwiftUI

/// The Word Web in numbers: a night-sky card with how much it holds, then the links found,
/// the languages and places, its records and the user's habits. Shareable as a picture.
struct BrainScorecard: View {
    let scenes: [SavedScene]
    @State private var stats = BrainStats()

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                hero
                links
                if !stats.languages.isEmpty { languages }
                places
                if !stats.ancestorLanguages.isEmpty { ancestry }
                records
                habits
                ShareCardButton(card: BrainShareCard(stats: stats), message: shareText,
                                label: "Share your scorecard", identifier: "shareScorecard")
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .task(id: scenes.map(\.id)) {
            stats = BrainStats(scenes.compactMap(BrainStats.Part.init))
        }
        .accessibilityIdentifier("scorecard")
    }

    // MARK: - What it holds

    private var hero: some View {
        VStack(spacing: 10) {
            Text("Your Word Web holds", comment: "Scorecard: above the number of words saved")
                .textCase(.uppercase)
                .font(.caption.weight(.bold)).kerning(2).foregroundStyle(CardStyle.foil)
            Text(stats.words.formatted())
                .font(.system(size: 64, weight: .bold, design: .serif))
                .foregroundStyle(CardStyle.foil)
                .contentTransition(.numericText())
                .shadow(color: IconPalette.gold.opacity(0.4), radius: 14)
            Text("different words", comment: "Scorecard: under the number of words saved")
                .font(.system(.subheadline, design: .serif).italic()).foregroundStyle(.white.opacity(0.8))
            HStack(spacing: 0) {
                heroFigure(stats.scenes, Text("scenes", comment: "Scorecard: number of saved scenes"))
                heroFigure(stats.towns.count, Text("places", comment: "Scorecard: number of towns scenes were saved in"))
                heroFigure(stats.languages.count, Text("languages", comment: "Scorecard: number of languages of the saved words"))
            }
            .padding(.top, 6)
        }
        .padding(.vertical, 24).padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(CardStyle.Sky(seed: "brain"))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scorecardHero")
    }

    private func heroFigure(_ value: Int, _ label: Text) -> some View {
        VStack(spacing: 2) {
            Text(value.formatted()).font(.title2.weight(.semibold)).foregroundStyle(.white)
            label.font(.caption).foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Links

    private var links: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            tile("point.3.connected.trianglepath.dotted", IconPalette.gold, stats.sharedRoots,
                 Text("shared roots", comment: "Scorecard: pairs of saved words with a common ancestor"))
            tile("equal.circle", IconPalette.sky, stats.sameMeaning,
                 Text("same meaning", comment: "Scorecard: pairs of saved words in different languages meaning the same"))
            tile("tree", IconPalette.mint, stats.ancestors,
                 Text("ancestors found", comment: "Scorecard: different ancestor words the saved words meet in"),
                 note: stats.reconstructed > 0
                    ? Text("\(stats.reconstructed) reconstructed", comment: "plural; Scorecard: ancestors rebuilt by linguists, like *ph₂tḗr")
                    : nil)
            tile("link", IconPalette.violet, stats.bridges,
                 Text("links between scenes", comment: "Scorecard: links joining words of different saved scenes"))
        }
    }

    private func tile(_ symbol: String, _ color: Color, _ value: Int, _ label: Text, note: Text? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).font(.title3).foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 9))
            Text(value.formatted()).font(.title.weight(.bold)).padding(.top, 4)
            label.font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
            (note ?? Text(verbatim: " ")).font(.caption).foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Languages, places, ancestry

    private var languages: some View {
        card("Languages", symbol: "character.bubble", color: IconPalette.blue) {
            if let top = stats.languages.first {
                headline(Text("Mostly \(top.name)", comment: "Scorecard: the language most saved words are in"))
            }
            TallyBars(tallies: stats.languages, color: IconPalette.blue)
        }
    }

    private var places: some View {
        card("Places", symbol: "mappin.and.ellipse", color: IconPalette.coral) {
            if let top = stats.towns.first {
                headline(Text("Most found in \(top.name)", comment: "Scorecard: the town most scenes were saved in"))
                TallyBars(tallies: stats.towns, color: IconPalette.coral)
                if let km = stats.spanKm, km >= 1 {
                    Text("Your words span \(Measurement(value: km, unit: UnitLength.kilometers).formatted(.measurement(width: .abbreviated, usage: .road)))",
                         comment: "Scorecard: distance between the two saved places furthest apart")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if stats.located < stats.scenes {
                    Text("\(stats.scenes - stats.located) scenes saved without a place", comment: "plural")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                Text("Turn on Remember where when you save a scene, and your places show up here.",
                     comment: "Scorecard: no scene was saved with a place")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var ancestry: some View {
        card("Where they come from", symbol: "tree", color: IconPalette.mint) {
            if let top = stats.ancestorLanguages.first {
                headline(Text("Most ancestors are \(top.name)", comment: "Scorecard: language most of the ancestors found are in"))
            }
            TallyBars(tallies: stats.ancestorLanguages, color: IconPalette.mint)
        }
    }

    // MARK: - Records and habits

    private var records: some View {
        card("Records", symbol: "trophy", color: IconPalette.gold) {
            if let root = stats.topRoot, root.words.count > 1 {
                record("crown", Text("Biggest family", comment: "Scorecard: the ancestor joining the most saved words"),
                       Text(verbatim: root.word).font(.system(.body, design: .serif).weight(.semibold)),
                       Text("\(root.language) · \(root.words.prefix(5).joined(separator: ", "))",
                            comment: "Scorecard: an ancestor's language, then the saved words it joins"))
            }
            if let hub = stats.hub {
                record("star", Text("Most connected", comment: "Scorecard: the word linked to the most others"),
                       Text(verbatim: hub.word).font(.system(.body, design: .serif).weight(.semibold)),
                       Text("linked to \(hub.count) words", comment: "plural; Scorecard: most connected word"))
            }
            if let deep = stats.deepest {
                record("arrow.down.to.line", Text("Deepest link", comment: "Scorecard: the link reaching furthest back"),
                       Text(verbatim: "\(deep.a) ↔ \(deep.b)").font(.system(.body, design: .serif).weight(.semibold)),
                       Text("through \(deep.root), \(deep.language)", comment: "Scorecard: the ancestor two words share, and its language"))
            }
            if let met = stats.mostMet {
                record("repeat", Text("Met most often", comment: "Scorecard: the word found in the most scenes"),
                       Text(verbatim: met.word).font(.system(.body, design: .serif).weight(.semibold)),
                       Text("in \(met.count) scenes", comment: "plural; Scorecard: how many scenes a word was found in"))
            }
            if let longest = stats.longest {
                record("ruler", Text("Longest word", comment: "Scorecard: the longest saved word"),
                       Text(verbatim: longest).font(.system(.body, design: .serif).weight(.semibold)),
                       Text("\(longest.count) letters", comment: "plural; Scorecard: length of the longest word"))
            }
        }
    }

    private var habits: some View {
        card("Your habits", symbol: "calendar", color: IconPalette.violet) {
            if let since = stats.since {
                fact(Text("Collecting since", comment: "Scorecard: date of the first saved scene"),
                     Text(since.formatted(date: .long, time: .omitted)))
            }
            fact(Text("Active days", comment: "Scorecard: days with at least one saved scene"),
                 Text(stats.activeDays.formatted()))
            if stats.streak > 1 {
                fact(Text("Longest streak", comment: "Scorecard: most days in a row with a saved scene"),
                     Text("\(stats.streak) days", comment: "plural; Scorecard: a streak of days"))
            }
            if let best = stats.bestDay {
                fact(Text("Best day", comment: "Scorecard: the day with the most words saved"),
                     Text("\(best.date.formatted(date: .abbreviated, time: .omitted)) · \(best.words) words",
                          comment: "Scorecard: a date and how many words were saved that day"))
            }
            if let source = stats.sources.first {
                fact(Text("Favorite way", comment: "Scorecard: the mode most scenes were saved from"),
                     Text(SceneThumbnail.sourceName(source.name)))
            }
            if let time = stats.timeOfDay {
                fact(Text("You collect mostly", comment: "Scorecard: followed by the time of day"), Self.title(time))
            }
        }
    }

    static func title(_ time: BrainStats.TimeOfDay) -> Text {
        switch time {
        case .morning: Text("in the morning", comment: "Scorecard: you collect mostly…")
        case .afternoon: Text("in the afternoon", comment: "Scorecard: you collect mostly…")
        case .evening: Text("in the evening", comment: "Scorecard: you collect mostly…")
        case .night: Text("at night", comment: "Scorecard: you collect mostly…")
        }
    }

    // MARK: - Pieces

    private func card(_ title: LocalizedStringKey, symbol: String, color: Color,
                      @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold)).foregroundStyle(color)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func headline(_ text: Text) -> some View {
        text.font(.system(.title3, design: .serif).weight(.semibold))
    }

    private func record(_ symbol: String, _ title: Text, _ value: Text, _ detail: Text) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(IconPalette.gold).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                title.font(.caption).foregroundStyle(.secondary)
                value
                detail.font(.footnote).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func fact(_ title: Text, _ value: Text) -> some View {
        HStack {
            title.foregroundStyle(.secondary)
            Spacer()
            value.fontWeight(.medium).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    private var shareText: String {
        String(localized: """
            My Word Web: \(stats.words) words in \(stats.languages.count) languages, \
            \(stats.sharedRoots + stats.sameMeaning) links found.
            """, comment: "Scorecard: text shared with the picture")
    }
}

/// The top few of a tally as bars, the rest summed up.
struct TallyBars: View {
    let tallies: [BrainStats.Tally]
    let color: Color
    var shown = 5

    var body: some View {
        let top = tallies.prefix(shown)
        let most = Double(top.first?.count ?? 1)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(top) { tally in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(verbatim: tally.name).font(.subheadline).lineLimit(1)
                        Spacer()
                        Text(tally.count.formatted()).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        Capsule().fill(color.opacity(0.15))
                            .overlay(alignment: .leading) {
                                Capsule().fill(color)
                                    .frame(width: max(6, geo.size.width * Double(tally.count) / most))
                            }
                    }
                    .frame(height: 6)
                }
                .accessibilityElement(children: .combine)
            }
            if tallies.count > shown {
                Text("and \(tallies.count - shown) more", comment: "Scorecard: tallies not shown")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// The scorecard as a picture to share: the night sky, the number of words in gold leaf, and
/// what they add up to.
struct BrainShareCard: View {
    let stats: BrainStats

    var body: some View {
        ZStack {
            CardStyle.Sky(seed: "brain\(stats.words)", glow: CGPoint(x: 0.5, y: 0.35))
            VStack(spacing: 0) {
                Text("My Word Web", comment: "Scorecard picture: heading")
                    .textCase(.uppercase)
                    .font(.system(size: 12, weight: .bold)).kerning(2.4).foregroundStyle(CardStyle.foil)
                    .padding(.top, 30)
                Text(stats.words.formatted())
                    .font(.system(size: 76, weight: .bold, design: .serif)).foregroundStyle(CardStyle.foil)
                    .shadow(color: IconPalette.gold.opacity(0.45), radius: 16)
                    .padding(.top, 14)
                Text("different words", comment: "Scorecard: under the number of words saved")
                    .font(.system(size: 15, design: .serif).italic()).foregroundStyle(.white.opacity(0.8))
                HStack(spacing: 0) {
                    figure(stats.languages.count, Text("languages", comment: "Scorecard: number of languages of the saved words"), IconPalette.sky)
                    figure(stats.towns.count, Text("places", comment: "Scorecard: number of towns scenes were saved in"), IconPalette.coral)
                    figure(stats.sharedRoots, Text("shared roots", comment: "Scorecard: pairs of saved words with a common ancestor"), IconPalette.mint)
                    figure(stats.ancestors, Text("ancestors found", comment: "Scorecard: different ancestor words the saved words meet in"), IconPalette.violet)
                }
                .padding(.top, 30).padding(.horizontal, 14)
                if let root = stats.topRoot, root.words.count > 1 {
                    VStack(spacing: 3) {
                        Text("Biggest family", comment: "Scorecard: the ancestor joining the most saved words")
                            .font(.system(size: 9, weight: .bold)).kerning(1).textCase(.uppercase)
                            .foregroundStyle(IconPalette.gold)
                        Text(verbatim: "\(root.words.prefix(4).joined(separator: " · ")) ← \(root.word)")
                            .font(.system(size: 15, design: .serif)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.5)
                    }
                    .padding(.horizontal, 24).padding(.top, 26)
                }
                Spacer(minLength: 0)
                CardStyle.Footer().padding(.horizontal, 22).padding(.bottom, 16)
            }
        }
        .frame(width: CardStyle.size.width, height: CardStyle.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    private func figure(_ value: Int, _ label: Text, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value.formatted()).font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
            label.font(.system(size: 10)).foregroundStyle(color).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}
