import XCTest
@testable import Etymon

final class BrainStatsTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func node(_ id: Int, _ word: String, _ lang: String, _ language: String,
                      reconstructed: Bool = false) -> Node {
        Node(id: id, lang: lang, language: language, word: word, gloss: nil,
             reconstructed: reconstructed, lat: nil, lon: nil)
    }

    private func day(_ d: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    private func connection(_ a: Int, _ b: Int, meet: Int, distance: Double) -> Connection {
        Connection(a: a, b: b, meet: meet, distance: distance, depth: nil, pathA: [], pathB: [], deeper: [])
    }

    /// Three scenes: two in Barcelona on consecutive mornings, one with no place two days later.
    private func parts() -> [BrainStats.Part] {
        let nodes = [
            "1": node(1, "padre", "it", "Italian"), "2": node(2, "father", "en", "English"),
            "3": node(3, "aperta", "it", "Italian"), "4": node(4, "paternal", "en", "English"),
            "5": node(5, "open", "en", "English"),
            "30": node(30, "pater", "la", "Latin"),
            "40": node(40, "*ph₂tḗr", "ine-pro", "Proto-Indo-European", reconstructed: true),
        ]
        let one = SceneResponse(search: nil, words: [
            SceneWord(text: "padre", lang: "it", terms: [1], meanings: nil),
            SceneWord(text: "father", lang: "en", terms: [2], meanings: nil),
            SceneWord(text: "aperta", lang: "it", terms: [3], meanings: ["open"]),
        ], connections: [connection(0, 1, meet: 40, distance: 6)], semantic: [], nodes: nodes)
        let two = SceneResponse(search: nil, words: [
            SceneWord(text: "paternal", lang: "en", terms: [4], meanings: nil),
            SceneWord(text: "Padre", lang: "it", terms: [1], meanings: nil),
            SceneWord(text: "open", lang: "en", terms: [5], meanings: ["open"]),
        ], connections: [connection(0, 1, meet: 30, distance: 3)], semantic: [], nodes: nodes)
        let three = SceneResponse(search: nil, words: [
            SceneWord(text: "padre", lang: "it", terms: [1], meanings: nil),
        ], connections: [], semantic: [], nodes: nodes)
        return [
            .init(id: UUID(), date: day(1, 9), source: "Type", place: "Carrer de Verdi, Barcelona, Spain",
                  latitude: 41.39, longitude: 2.16, response: one),
            .init(id: UUID(), date: day(2, 10), source: "Camera", place: "Carrer Gran, Barcelona, Spain",
                  latitude: 41.40, longitude: 2.17, response: two),
            .init(id: UUID(), date: day(4, 21), source: "Camera", place: nil, response: three),
        ]
    }

    func testWhatItHolds() {
        let stats = BrainStats(parts(), calendar: calendar)
        XCTAssertEqual(stats.scenes, 3)
        XCTAssertEqual(stats.words, 5)  // padre counted once, whatever its case
        XCTAssertEqual(stats.wordsSeen, 7)
        XCTAssertEqual(stats.languages.map(\.name), ["English", "Italian"])
        XCTAssertEqual(stats.languages.map(\.count), [3, 2])
        XCTAssertEqual(stats.towns, [.init(name: "Barcelona, Spain", count: 2)])
        XCTAssertEqual(stats.located, 2)
        XCTAssertEqual(stats.spanKm ?? 0, 1.4, accuracy: 0.3)
        XCTAssertEqual(stats.longest, "paternal")
    }

    func testLinks() {
        let stats = BrainStats(parts(), calendar: calendar)
        XCTAssertEqual(stats.sharedRoots, 2)
        XCTAssertEqual(stats.sameMeaning, 1)  // aperta = open, across scenes
        XCTAssertEqual(stats.bridges, 1)
        XCTAssertEqual(stats.ancestors, 2)
        XCTAssertEqual(stats.reconstructed, 1)
        XCTAssertEqual(stats.ancestorLanguages.map(\.name), ["Latin", "Proto-Indo-European"])  // a tie: by name
    }

    func testRecords() {
        let stats = BrainStats(parts(), calendar: calendar)
        XCTAssertEqual(stats.topRoot?.word, "*ph₂tḗr")
        XCTAssertEqual(stats.topRoot?.words, ["padre", "father"])
        XCTAssertEqual(stats.hub, .init(word: "padre", count: 2))  // father and paternal
        XCTAssertEqual(stats.deepest, .init(a: "padre", b: "father", root: "*ph₂tḗr",
                                            language: "Proto-Indo-European", distance: 6))
        XCTAssertEqual(stats.mostMet, .init(word: "padre", count: 3))
    }

    func testHabits() {
        let stats = BrainStats(parts(), calendar: calendar)
        XCTAssertEqual(stats.sources.first, .init(name: "Camera", count: 2))
        XCTAssertEqual(stats.since, day(1, 9))
        XCTAssertEqual(stats.activeDays, 3)
        XCTAssertEqual(stats.streak, 2)
        XCTAssertEqual(stats.bestDay?.date, calendar.startOfDay(for: day(1, 9)))  // a tie: the first
        XCTAssertEqual(stats.bestDay?.words, 3)
        XCTAssertEqual(stats.timeOfDay, .morning)
    }

    func testNothingSaved() {
        let stats = BrainStats([], calendar: calendar)
        XCTAssertTrue(stats.isEmpty)
        XCTAssertNil(stats.topRoot)
        XCTAssertNil(stats.since)
    }

    func testTownIsWhatFollowsTheStreet() {
        XCTAssertEqual(BrainStats.town("Carrer de Verdi, Barcelona"), "Barcelona")
        XCTAssertEqual(BrainStats.town("Via Roma, Milan, Italy"), "Milan, Italy")
        XCTAssertEqual(BrainStats.town("Lisbon"), "Lisbon")
        XCTAssertNil(BrainStats.town(" , "))
    }
}
