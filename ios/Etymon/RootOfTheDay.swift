import Foundation

/// The root of the day, for the widget: an ancient word and the everyday words in one
/// language that come from it. The app works out the coming days while it runs (the
/// dictionary is the app's) and leaves them in the app group, where the widget reads them.
/// Compiled into both the app and the widget.
struct DailyRoot: Codable, Hashable {
    let day: String  // yyyy-MM-dd, on the phone's calendar
    let word: String  // the root: *lewk-, lux
    let language: String  // its language: Latin
    let gloss: String?
    let reconstructed: Bool
    let lang: String  // the descendants' language code: it
    let languageName: String  // Italian
    let examples: [String]  // the commonest descendants first
    let total: Int  // how many descendants in that language

    /// Etymon's Type screen with the examples typed in: how they connect.
    var url: URL {
        var components = URLComponents()
        components.scheme = RootOfTheDay.scheme
        components.host = "type"
        components.queryItems = [URLQueryItem(name: "text", value: examples.prefix(6).joined(separator: " "))]
        return components.url!
    }

    static let sample = DailyRoot(
        day: RootOfTheDay.dayKey(.now), word: "lux", language: "Latin", gloss: "light",
        reconstructed: false, lang: "it",
        languageName: String(localized: "Italian", comment: "Language name, in the widget's sample"),
        examples: ["luce", "lucido", "lustro", "lucerna", "illustre"], total: 14)
}

enum RootOfTheDay {
    static let group = "group.com.ranierovirgilio.etymon"
    static let scheme = "etymon"
    static let widgetKind = "RootOfTheDay"
    private static let key = "rootsOfTheDay"
    /// Days worked out ahead, so the widget goes on for a while without the app.
    static let daysAhead = 10

    static var defaults: UserDefaults? { UserDefaults(suiteName: group) }

    static func load(from defaults: UserDefaults? = defaults) -> [DailyRoot] {
        guard let data = defaults?.data(forKey: key),
              let roots = try? JSONDecoder().decode([DailyRoot].self, from: data) else { return [] }
        return roots
    }

    static func save(_ roots: [DailyRoot], to defaults: UserDefaults? = defaults) {
        defaults?.set(try? JSONEncoder().encode(roots), forKey: key)
    }

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// The start of a stored day, on the phone's calendar.
    static func date(of day: String, calendar: Calendar = .current) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The root for a day, if worked out.
    static func root(for date: Date, in roots: [DailyRoot]) -> DailyRoot? {
        let key = dayKey(date)
        return roots.first { $0.day == key }
    }
}
