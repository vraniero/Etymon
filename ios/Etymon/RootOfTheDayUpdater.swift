import Foundation
import WidgetKit

/// Works out the widget's roots of the day (RootOfTheDay) for today and the days ahead,
/// from the dictionary on the phone, and tells the widget. Run when the dictionary is ready
/// and whenever the app comes back to the front; only missing days are worked out.
enum RootOfTheDayUpdater {
    /// The games' language; else the phone's, when Etymon reads it; else English.
    static var language: String {
        if let chosen = GameLanguage.current { return chosen }
        for code in Locale.preferredLanguages.compactMap({ Locale(identifier: $0).language.languageCode?.identifier })
        where WordExtractor.languages.contains(code) {
            return code
        }
        return "en"
    }

    /// A day's seed, the same on every phone (FNV-1a).
    static func seed(day: String, lang: String, attempt: Int) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in "etymon-root-\(day)-\(lang)-\(attempt)".utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
        }
        return hash
    }

    private static var running = false

    @MainActor
    static func update(now: Date = .now) async {
        guard !running else { return }
        running = true
        defer { running = false }
        let lang = language
        let calendar = Calendar.current
        let today = RootOfTheDay.dayKey(now)
        let stored = RootOfTheDay.load()
        var roots = stored.filter { $0.day >= today && $0.lang == lang }
        let api = APIClient.fromSettings()
        var added = false
        for offset in 0..<RootOfTheDay.daysAhead {
            guard let date = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            let day = RootOfTheDay.dayKey(date)
            if roots.contains(where: { $0.day == day }) { continue }
            for attempt in 0..<3 {
                guard let found = try? await api.gameRoot(lang: lang, seed: seed(day: day, lang: lang, attempt: attempt))
                else { continue }
                roots.append(DailyRoot(
                    day: day, word: found.root.word, language: found.root.language, gloss: found.root.gloss,
                    reconstructed: found.root.reconstructed, lang: found.lang,
                    languageName: TalkCaption.name(found.lang), examples: found.examples, total: found.total))
                added = true
                break
            }
        }
        roots.sort { $0.day < $1.day }
        if added || roots.count != stored.count {
            RootOfTheDay.save(roots)
            WidgetCenter.shared.reloadTimelines(ofKind: RootOfTheDay.widgetKind)
        }
    }
}

/// A link into the app, from the widget: the words to type, taken by the Type screen.
@MainActor
enum DeepLink {
    private static var typed: String?

    /// etymon://type?text=… ; false for anything else.
    static func accept(_ url: URL) -> Bool {
        guard url.scheme == RootOfTheDay.scheme, url.host == "type",
              let text = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "text" })?.value,
              !text.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        typed = text
        return true
    }

    /// The words to type, once.
    static func takeTyped() -> String? {
        defer { typed = nil }
        return typed
    }
}
