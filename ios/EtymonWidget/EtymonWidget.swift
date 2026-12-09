import SwiftUI
import WidgetKit

/// Root of the day: an ancient word and the everyday words that come from it, a new one each
/// day. The app works the days out (RootOfTheDayUpdater) and leaves them in the app group;
/// this only shows them. Tapping opens the words in Etymon's Type screen.
@main
struct EtymonWidgets: WidgetBundle {
    var body: some Widget {
        RootOfTheDayWidget()
    }
}

struct RootOfTheDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: RootOfTheDay.widgetKind, provider: Provider()) { entry in
            RootWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetColors.background }
        }
        .configurationDisplayName("Root of the day")
        .description("An ancient word and the everyday words that come from it, new every day.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct RootEntry: TimelineEntry {
    let date: Date
    let root: DailyRoot?  // nil: the app hasn't worked any out yet
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> RootEntry { RootEntry(date: .now, root: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (RootEntry) -> Void) {
        let today = RootOfTheDay.root(for: .now, in: RootOfTheDay.load())
        completion(RootEntry(date: .now, root: today ?? (context.isPreview ? .sample : nil)))
    }

    /// One entry a day, from midnight, for the days the app has worked out; then a new
    /// timeline after the last.
    func getTimeline(in context: Context, completion: @escaping (Timeline<RootEntry>) -> Void) {
        let roots = RootOfTheDay.load()
        let today = RootOfTheDay.dayKey(.now)
        var entries = [RootEntry(date: .now, root: roots.first { $0.day == today })]
        for root in roots where root.day > today {
            if let start = RootOfTheDay.date(of: root.day) { entries.append(RootEntry(date: start, root: root)) }
        }
        let calendar = Calendar.current
        let after = calendar.date(byAdding: .day, value: 1,
                                  to: calendar.startOfDay(for: entries.last?.date ?? .now)) ?? .now
        completion(Timeline(entries: entries, policy: .after(after)))
    }
}

enum WidgetColors {
    static let navy = Color(red: 0.06, green: 0.09, blue: 0.20)
    static let gold = Color(red: 0.96, green: 0.78, blue: 0.36)
    static var background: some View {
        LinearGradient(colors: [Color(red: 0.11, green: 0.16, blue: 0.33), navy],
                       startPoint: .top, endPoint: .bottom)
    }
}

struct RootWidgetView: View {
    let entry: RootEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let root = entry.root {
                switch family {
                case .accessoryInline: inline(root)
                case .accessoryRectangular: rectangular(root)
                case .systemMedium: medium(root)
                default: small(root)
                }
            } else {
                empty
            }
        }
        .widgetURL(entry.root?.url)
    }

    private func rootTitle(_ root: DailyRoot, size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(root.language).font(.caption2.weight(.semibold)).foregroundStyle(WidgetColors.gold)
                .lineLimit(1)
            Text(root.word).font(.system(size: size, weight: .semibold, design: .serif))
                .italic(root.reconstructed).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.5)
            if let gloss = root.gloss, !gloss.isEmpty {
                Text("“\(gloss)”").font(.caption.italic()).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
            }
        }
    }

    private func small(_ root: DailyRoot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ROOT OF THE DAY").font(.system(size: 9, weight: .semibold)).kerning(1)
                .foregroundStyle(.white.opacity(0.55))
            rootTitle(root, size: 28)
            Spacer(minLength: 0)
            Text(root.examples.prefix(3).joined(separator: ", "))
                .font(.system(.footnote, design: .serif)).foregroundStyle(.white.opacity(0.9))
                .lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func medium(_ root: DailyRoot) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("ROOT OF THE DAY").font(.system(size: 9, weight: .semibold)).kerning(1)
                    .foregroundStyle(.white.opacity(0.55))
                rootTitle(root, size: 30)
                Spacer(minLength: 0)
                Text("\(root.total) words in \(root.languageName)",
                     comment: "plural: how many everyday words in a language come from the root, e.g. '14 words in Italian'")
                    .font(.caption2).foregroundStyle(.white.opacity(0.6))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(root.examples.prefix(5), id: \.self) { word in
                    Text(word).font(.system(.subheadline, design: .serif)).foregroundStyle(.white)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func rectangular(_ root: DailyRoot) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(root.word).font(.system(.headline, design: .serif)).italic(root.reconstructed)
                Text(root.language).font(.caption2)
            }
            .lineLimit(1)
            Text(root.examples.prefix(3).joined(separator: " · ")).font(.caption).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetAccentable()
    }

    private func inline(_ root: DailyRoot) -> some View {
        Text("\(root.word) → \(root.examples.prefix(2).joined(separator: ", "))")
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Etymon").font(.system(.headline, design: .serif)).foregroundStyle(.white)
            Text("Open Etymon to dig up today's root.").font(.caption).foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

#Preview(as: .systemMedium) {
    RootOfTheDayWidget()
} timeline: {
    RootEntry(date: .now, root: .sample)
}
