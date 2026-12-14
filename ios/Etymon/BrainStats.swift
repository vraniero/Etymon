import CoreLocation
import Foundation

/// The Word Web in numbers: how many words, from how many places and languages, how many
/// links were found between them, and its records (the root that joins the most words, the
/// deepest link, the busiest day). Worked out on the phone from the saved scenes alone.
struct BrainStats {
    /// What a saved scene gives the scorecard.
    struct Part {
        let id: UUID
        let date: Date
        let source: String
        let place: String?
        var latitude: Double? = nil
        var longitude: Double? = nil
        let response: SceneResponse
    }

    /// A name and how often: languages, towns, modes.
    struct Tally: Hashable, Identifiable {
        let name: String
        let count: Int
        var id: String { name }
    }

    /// An ancestor and the saved words that meet in it.
    struct Root: Hashable {
        let word: String
        let language: String
        let words: [String]
    }

    /// The link that goes furthest back: two saved words and the ancestor they share.
    struct Link: Hashable {
        let a: String
        let b: String
        let root: String
        let language: String
        let distance: Double
    }

    struct Record: Hashable {
        let word: String
        let count: Int
    }

    enum TimeOfDay: Hashable { case morning, afternoon, evening, night }

    // what it holds
    var scenes = 0
    var words = 0  // different words
    var wordsSeen = 0  // every word of every scene
    var languages: [Tally] = []  // different words in each language, most first
    var towns: [Tally] = []  // scenes found in each town, most first
    var located = 0  // scenes saved with a place
    var spanKm: Double?  // the two saved places furthest apart

    // the links
    var sharedRoots = 0  // pairs of words that share an ancestor
    var sameMeaning = 0  // pairs of words in different languages that mean the same
    var ancestors = 0  // different ancestors the words meet in
    var reconstructed = 0  // of those, rebuilt by linguists (*ph₂tḗr)
    var bridges = 0  // links between different scenes: a shared meaning or ancestor
    var ancestorLanguages: [Tally] = []  // ancestors in each language, most first

    // records
    var topRoot: Root?
    var hub: Record?  // the word linked to the most others
    var deepest: Link?
    var mostMet: Record?  // the word found in the most scenes
    var longest: String?

    // habits
    var sources: [Tally] = []  // scenes from each mode, most first
    var since: Date?
    var activeDays = 0
    var streak = 0  // most days in a row with something saved
    var bestDay: (date: Date, words: Int)?
    var timeOfDay: TimeOfDay?

    var isEmpty: Bool { scenes == 0 }

    init() {}

    init(_ parts: [Part], calendar: Calendar = .current) {
        scenes = parts.count
        guard !parts.isEmpty else { return }

        // words and their languages
        var keys = Set<String>()
        var byLanguage: [String: Set<String>] = [:]
        var scenesOf: [String: (text: String, scenes: Set<UUID>)] = [:]
        for part in parts {
            let r = part.response
            wordsSeen += r.words.count
            for word in r.words {
                keys.insert(word.key)
                byLanguage[Self.language(of: word, in: r), default: []].insert(word.key)
                scenesOf[word.key, default: (word.text, [])].scenes.insert(part.id)
                if word.text.count > (longest?.count ?? 0) { longest = word.text }
            }
        }
        words = keys.count
        languages = Self.ranked(byLanguage.mapValues(\.count))
        if let met = scenesOf.max(by: { ($0.value.scenes.count, $1.key) < ($1.value.scenes.count, $0.key) })?.value,
           met.scenes.count > 1 {
            mostMet = Record(word: met.text, count: met.scenes.count)
        }

        // places
        var byTown: [String: Int] = [:]
        for part in parts {
            guard let town = part.place.flatMap(Self.town) else { continue }
            byTown[town, default: 0] += 1
        }
        towns = Self.ranked(byTown)
        let spots = parts.compactMap { p -> CLLocation? in
            guard let lat = p.latitude, let lon = p.longitude else { return nil }
            return CLLocation(latitude: lat, longitude: lon)
        }
        located = spots.count
        if spots.count > 1 {
            var far = 0.0
            for (i, a) in spots.enumerated() {
                for b in spots[(i + 1)...] { far = max(far, a.distance(from: b)) }
            }
            spanKm = far / 1000
        }

        // links within each scene
        var rootWords: [Int: (node: Node, words: [String])] = [:]
        var linkCount: [String: (text: String, others: Set<String>)] = [:]
        var rootScenes: [Int: Set<UUID>] = [:]
        var semanticWithin = 0
        for part in parts {
            let r = part.response
            sharedRoots += r.connections.count
            semanticWithin += r.semanticLinks.count
            for c in r.connections {
                guard c.a < r.words.count, c.b < r.words.count else { continue }
                let a = r.words[c.a], b = r.words[c.b]
                rootScenes[c.meet, default: []].insert(part.id)
                if let node = r.node(c.meet) {
                    var entry = rootWords[c.meet] ?? (node, [])
                    for w in [a, b] where !entry.words.contains(where: { $0.lowercased() == w.key }) {
                        entry.words.append(w.text)
                    }
                    rootWords[c.meet] = entry
                    if c.distance > (deepest?.distance ?? -1) {
                        deepest = Link(a: a.text, b: b.text, root: node.word,
                                       language: Self.name(node), distance: c.distance)
                    }
                }
                guard a.key != b.key else { continue }
                linkCount[a.key, default: (a.text, [])].others.insert(b.key)
                linkCount[b.key, default: (b.text, [])].others.insert(a.key)
            }
            for l in r.semanticLinks where l.a < r.words.count && l.b < r.words.count {
                let a = r.words[l.a], b = r.words[l.b]
                linkCount[a.key, default: (a.text, [])].others.insert(b.key)
                linkCount[b.key, default: (b.text, [])].others.insert(a.key)
            }
        }
        ancestors = rootWords.count
        reconstructed = rootWords.values.filter(\.node.reconstructed).count
        ancestorLanguages = Self.ranked(Dictionary(grouping: rootWords.values, by: { Self.name($0.node) })
            .mapValues(\.count))
        if let top = rootWords.values.max(by: { ($0.words.count, $1.node.word) < ($1.words.count, $0.node.word) }) {
            topRoot = Root(word: top.node.word, language: Self.name(top.node), words: top.words)
        }
        if let hub = linkCount.max(by: { ($0.value.others.count, $1.key) < ($1.value.others.count, $0.key) })?.value {
            self.hub = Record(word: hub.text, count: hub.others.count)
        }

        // across scenes: the same meaning in two scenes, or one ancestor reached from both
        let merged = SavedNetwork.merge(parts.map { ($0.id, $0.response) })
        sameMeaning = merged.response.semanticLinks.count
        bridges = (sameMeaning - semanticWithin) + rootScenes.values.filter { $0.count > 1 }.count

        // habits
        sources = Self.ranked(Dictionary(grouping: parts, by: \.source).mapValues(\.count))
        let dates = parts.map(\.date)
        since = dates.min()
        var wordsByDay: [Date: Int] = [:]
        for part in parts { wordsByDay[calendar.startOfDay(for: part.date), default: 0] += part.response.words.count }
        activeDays = wordsByDay.count
        if let best = wordsByDay.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) {
            bestDay = (best.key, best.value)
        }
        var run = 0, previous: Date?
        for day in wordsByDay.keys.sorted() {
            let next = previous.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) }
            run = next.map { calendar.isDate($0, inSameDayAs: day) } == true ? run + 1 : 1
            streak = max(streak, run)
            previous = day
        }
        let times = Dictionary(grouping: dates) { date -> TimeOfDay in
            switch calendar.component(.hour, from: date) {
            case 5..<12: .morning
            case 12..<17: .afternoon
            case 17..<22: .evening
            default: .night
            }
        }
        timeOfDay = times.max { $0.value.count < $1.value.count }?.key
    }

    /// "Carrer de Verdi, Barcelona, Spain" -> "Barcelona, Spain": a saved place is the street,
    /// then the town (with its country or state on newer systems).
    static func town(_ place: String) -> String? {
        let parts = place.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }
        return parts.count == 1 ? parts[0] : parts.dropFirst().joined(separator: ", ")
    }

    /// The language a saved word was read in, by name.
    static func language(of word: SceneWord, in response: SceneResponse) -> String {
        if let term = word.terms.first, let node = response.node(term) { return name(node) }
        return word.lang.map(TalkCaption.name) ?? "?"
    }

    static func name(_ node: Node) -> String {
        LanguageName.display(code: node.lang, english: node.language)
    }

    /// Most first; ties by name, so the order doesn't change from one look to the next.
    static func ranked(_ counts: [String: Int]) -> [Tally] {
        counts.map { Tally(name: $0.key, count: $0.value) }
            .sorted { ($0.count, $1.name) > ($1.count, $0.name) }
    }
}

extension BrainStats.Part {
    @MainActor
    init?(_ scene: SavedScene) {
        guard let response = scene.response else { return nil }
        self.init(id: scene.id, date: scene.date, source: scene.source, place: scene.place,
                  latitude: scene.latitude, longitude: scene.longitude, response: response)
    }
}
