import SwiftUI
import XCTest
@testable import Etymon

/// The daily puzzle, the rating prompt and the widget's root of the day.
final class DailyTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "DailyTests"

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12, zone: String = "Europe/Rome") -> (Date, Calendar) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return (calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!, calendar)
    }

    // MARK: daily puzzle

    func testDayNumberFollowsTheLocalCalendar() {
        let (first, rome) = date(2026, 12, 1)
        XCTAssertEqual(Daily.number(for: first, calendar: rome), 1)
        let (eighth, _) = date(2026, 12, 8)
        XCTAssertEqual(Daily.number(for: eighth, calendar: rome), 8)
        // just after midnight in Rome, still the evening before in New York
        let (midnight, _) = date(2026, 12, 9, hour: 0)
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        XCTAssertEqual(Daily.number(for: midnight, calendar: rome), 9)
        XCTAssertEqual(Daily.number(for: midnight, calendar: newYork), 8)
        let (nextYear, _) = date(2027, 1, 1)
        XCTAssertEqual(Daily.number(for: nextYear, calendar: rome), 32)
    }

    func testSeedsAreStableAndDistinct() {
        let a = Daily.seed(day: 8, lang: "it", round: 1)
        XCTAssertEqual(a, Daily.seed(day: 8, lang: "it", round: 1))
        let others = [Daily.seed(day: 8, lang: "it", round: 2), Daily.seed(day: 9, lang: "it", round: 1),
                      Daily.seed(day: 8, lang: "en", round: 1), Daily.seed(day: 8, lang: "it", round: 1, attempt: 1)]
        XCTAssertEqual(Set(others + [a]).count, 5)
    }

    func testRecordResumesAndStreakCounts() {
        let store = DailyStore(defaults: defaults)
        var record = store.record(day: 8, lang: "it")
        XCTAssertTrue(record.results.isEmpty)
        record.results = [true, false]
        store.save(record)
        XCTAssertEqual(store.record(day: 8, lang: "it").results, [true, false], "resumed after closing")
        XCTAssertTrue(store.record(day: 8, lang: "en").results.isEmpty, "another language: its own puzzle")
        XCTAssertTrue(store.record(day: 9, lang: "it").results.isEmpty, "a new day: a new puzzle")
        XCTAssertEqual(store.streak(today: 8), 0)

        for day in [5, 6, 7] { store.save(DailyRecord(day: day, lang: "it", results: Array(repeating: true, count: 5))) }
        XCTAssertEqual(store.streak(today: 8), 3, "today still to play: the streak up to yesterday")
        record.results += [true, true, true]
        store.save(record)
        XCTAssertTrue(store.record(day: 8, lang: "it").finished)
        XCTAssertEqual(store.streak(today: 8), 4)
        XCTAssertEqual(store.streak(today: 10), 0, "a day missed")
    }

    func testShareText() {
        let text = Daily.shareText(day: 8, lang: "it", results: [true, true, false, true, true], streak: 3)
        let lines = text.components(separatedBy: "\n")
        XCTAssertEqual(lines.count, 4)
        XCTAssertTrue(lines[0].hasPrefix("Etymon Daily #8 · "))
        XCTAssertEqual(lines[1], "🟩🟩🟥🟩🟩 4/5")
        XCTAssertEqual(lines[2], "🔥 3-day streak")
        XCTAssertEqual(lines[3], Daily.appStoreURL)
        XCTAssertFalse(Daily.shareText(day: 1, lang: "en", results: [true], streak: 1).contains("streak"))
    }

    // MARK: share cards

    @MainActor
    func testShareCardsRenderAtFeedSize() throws {
        let root = Node(id: 1, lang: "ine-pro", language: "Proto-Indo-European", word: "*ph₂tḗr",
                        gloss: "father", reconstructed: true, lat: nil, lon: nil)
        let few = RootShareCard(words: [.init(text: "padre", language: "Italian"),
                                        .init(text: "father", language: "English"),
                                        .init(text: "Vater", language: "German")], root: root)
        let many = RootShareCard(words: ["padre", "father", "Vater", "père", "pater", "fadar"].enumerated().map {
            .init(text: $0.element, language: ["Italian", "English", "German", "French", "Latin", "Gothic"][$0.offset])
        }, root: root)
        let two = RootShareCard(words: [.init(text: "illustration", language: "English"),
                                        .init(text: "lucido", language: "Italian")],
                                root: Node(id: 2, lang: "la", language: "Latin", word: "lux", gloss: "light",
                                           reconstructed: false, lat: nil, lon: nil))
        let daily = DailyShareCard(day: 8, lang: "it", results: [true, true, false, true, true], streak: 3)
        let cards: [(String, AnyView)] = [("root-3", AnyView(few)), ("root-6", AnyView(many)),
                                          ("root-2", AnyView(two)), ("daily", AnyView(daily))]
        for (name, card) in cards {
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            let image = try XCTUnwrap(renderer.uiImage, name)
            XCTAssertEqual(image.size.width * image.scale, 1080)
            XCTAssertEqual(image.size.height * image.scale, 1350)
            if let folder = ProcessInfo.processInfo.environment["CARD_OUTPUT"] {
                try image.pngData()?.write(to: URL(filePath: folder).appending(path: "\(name).png"))
            }
        }
    }

    // MARK: rating prompt

    func testReviewAsksAfterGoodMomentsOncePerVersion() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var prompt = ReviewPrompt(defaults: defaults, version: "1.1", now: start)
        XCTAssertFalse(prompt.goodMoment())
        XCTAssertFalse(prompt.goodMoment())
        XCTAssertFalse(prompt.goodMoment(), "enough moments, but only just installed")
        prompt.now = start.addingTimeInterval(3 * 86_400)
        XCTAssertTrue(prompt.goodMoment(), "a few days on: ask")
        for _ in 0..<5 { XCTAssertFalse(prompt.goodMoment(), "asked already for 1.1") }
        var next = ReviewPrompt(defaults: defaults, version: "1.2", now: start.addingTimeInterval(40 * 86_400))
        XCTAssertFalse(next.goodMoment())
        XCTAssertFalse(next.goodMoment())
        XCTAssertTrue(next.goodMoment(), "a new version: ask again after new moments")
    }

    // MARK: root of the day

    func testRootsOfTheDayRoundTrip() {
        let roots = [DailyRoot.sample]
        RootOfTheDay.save(roots, to: defaults)
        XCTAssertEqual(RootOfTheDay.load(from: defaults), roots)
        XCTAssertEqual(RootOfTheDay.root(for: .now, in: roots), .sample)

        let (day, rome) = date(2026, 12, 8)
        let key = RootOfTheDay.dayKey(day, calendar: rome)
        XCTAssertEqual(key, "2026-12-08")
        XCTAssertEqual(RootOfTheDay.date(of: key, calendar: rome), rome.startOfDay(for: day))
    }

    @MainActor
    func testWidgetLinkTypesTheWords() {
        let url = DailyRoot.sample.url
        XCTAssertEqual(url.scheme, "etymon")
        XCTAssertTrue(DeepLink.accept(url))
        XCTAssertEqual(DeepLink.takeTyped(), "luce lucido lustro lucerna illustre")
        XCTAssertNil(DeepLink.takeTyped(), "taken once")
        XCTAssertFalse(DeepLink.accept(URL(string: "etymon://type?text=%20")!))
        XCTAssertFalse(DeepLink.accept(URL(string: "https://example.com/type?text=luce")!))
    }
}

/// A seeded puzzle is the same every time: what makes the daily puzzle and the root of the
/// day the same for everyone. On the mobile graph built on this Mac; skipped without it.
final class SeededPuzzleTests: XCTestCase {
    private static let database = URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../pipeline/data/etymon-mobile.sqlite").standardized

    func testSeededPuzzlesRepeat() async throws {
        try XCTSkipUnless(FileManager.default.fileExists(atPath: Self.database.path),
                          "no mobile graph (pipeline/export_mobile.py)")
        for lang in ["en", "it"] {
            for round in 1...2 {
                let seed = String(Daily.seed(day: 8, lang: lang, round: round))
                // two backends, as two phones would be: nothing carried over between them
                let first = try LocalBackend(url: Self.database)
                let second = try LocalBackend(url: Self.database)
                let a = try await first.handle(method: "GET", path: "games/impostor",
                                               query: ["lang": lang, "seed": seed], body: nil)
                let b = try await second.handle(method: "GET", path: "games/impostor",
                                                query: ["lang": lang, "seed": seed], body: nil)
                let one = try JSONDecoder().decode(ImpostorPuzzle.self, from: a)
                let two = try JSONDecoder().decode(ImpostorPuzzle.self, from: b)
                XCTAssertEqual(one.words, two.words, "\(lang) round \(round)")
                XCTAssertEqual(one.impostor, two.impostor)
                let rootA = try await first.handle(method: "GET", path: "games/root",
                                                   query: ["lang": lang, "seed": seed], body: nil)
                let rootB = try await second.handle(method: "GET", path: "games/root",
                                                    query: ["lang": lang, "seed": seed], body: nil)
                XCTAssertEqual(try JSONDecoder().decode(GameRoot.self, from: rootA).examples,
                               try JSONDecoder().decode(GameRoot.self, from: rootB).examples)
            }
        }
    }
}
