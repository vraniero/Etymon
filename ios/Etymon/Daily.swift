import Foundation

/// The daily puzzle: five Impostor rounds, the same for everyone playing in a language on a
/// given day (each round's puzzle comes from a seed made of the day, the language and the
/// round), played once. Its result is shared as a line of squares, like the word games do.
enum Daily {
    static let rounds = 5
    static let appStoreURL = "https://apps.apple.com/app/id6836252827"

    /// Puzzle #1 was 1 December 2026.
    private static let first: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
    }()

    /// The puzzle's number for a day, counted on the phone's calendar: a new one at local
    /// midnight.
    static func number(for date: Date = .now, calendar: Calendar = .current) -> Int {
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        var gmt = Calendar(identifier: .gregorian)
        gmt.timeZone = .gmt
        let start = gmt.date(from: day)!
        return gmt.dateComponents([.day], from: first, to: start).day! + 1
    }

    /// The daily puzzle is played in the games' language; English when that is "any".
    static var language: String { GameLanguage.current ?? "en" }

    /// A round's seed: the same on every phone (FNV-1a, not Swift's hash, which changes
    /// from launch to launch). `attempt` moves on when a seed gives no puzzle.
    static func seed(day: Int, lang: String, round: Int, attempt: Int = 0) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in "etymon-daily-\(day)-\(lang)-\(round)-\(attempt)".utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
        }
        return hash
    }

    /// "Etymon Daily #8 · Italian", the squares, the streak and where to get the app.
    static func shareText(day: Int, lang: String, results: [Bool], streak: Int) -> String {
        let squares = results.map { $0 ? "🟩" : "🟥" }.joined()
        let language = GameLanguage.name(lang)
        var lines = [String(localized: "Etymon Daily #\(day) · \(language)", comment: "Shared daily result: puzzle number and language"),
                     "\(squares) \(results.filter { $0 }.count)/\(rounds)"]
        if streak > 1 { lines.append(String(localized: "🔥 \(streak)-day streak", comment: "Shared daily result")) }
        lines.append(appStoreURL)
        return lines.joined(separator: "\n")
    }
}

/// Today's daily puzzle as played so far, and the days it was finished on (for the streak).
struct DailyRecord: Codable, Equatable {
    var day: Int
    var lang: String
    var results: [Bool] = []  // one per round answered: right or not

    var finished: Bool { results.count >= Daily.rounds }
    var score: Int { results.filter { $0 }.count }
}

/// Where the daily puzzle's progress is kept (UserDefaults): resumed if the app is closed
/// halfway, and not played twice.
struct DailyStore {
    var defaults: UserDefaults = .standard
    private static let recordKey = "dailyRecord"
    private static let daysKey = "dailyDaysFinished"

    /// Today's record in this language: what was saved, or a new one.
    func record(day: Int, lang: String) -> DailyRecord {
        if let data = defaults.data(forKey: Self.recordKey),
           let saved = try? JSONDecoder().decode(DailyRecord.self, from: data),
           saved.day == day, saved.lang == lang {
            return saved
        }
        return DailyRecord(day: day, lang: lang)
    }

    func save(_ record: DailyRecord) {
        defaults.set(try? JSONEncoder().encode(record), forKey: Self.recordKey)
        if record.finished {
            var days = finishedDays
            days.insert(record.day)
            defaults.set(Array(days.sorted().suffix(400)), forKey: Self.daysKey)
        }
    }

    var finishedDays: Set<Int> { Set(defaults.array(forKey: Self.daysKey) as? [Int] ?? []) }

    /// Days in a row up to today, or up to yesterday while today is still to play.
    func streak(today: Int) -> Int {
        let days = finishedDays
        var day = days.contains(today) ? today : today - 1
        var count = 0
        while days.contains(day) {
            count += 1
            day -= 1
        }
        return count
    }
}
