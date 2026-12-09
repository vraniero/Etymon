import Foundation

/// A language's name in the app's interface language. The dictionary names languages in
/// English ("Latin", "Proto-Indo-European"); in Italian, Spanish, French or German the app
/// asks the system for real languages and uses its own table for the most common
/// proto-languages and historical varieties, and keeps the English name for the rest.
enum LanguageName {
    static func display(code: String, english: String) -> String {
        guard ui != "en" else { return english }
        lock.lock(); defer { lock.unlock() }
        if let known = cache[code] { return known }
        let name = table[code]?[ui] ?? system(code) ?? english
        cache[code] = name
        return name
    }

    /// The language the interface is shown in (en, it, es, fr or de).
    static let ui = Bundle.main.preferredLocalizations.first.map { String($0.prefix(2)) } ?? "en"

    private static let lock = NSLock()
    private static var cache: [String: String] = [:]

    /// Plain ISO codes only: "la-med" would come out as plain "Latin".
    private static func system(_ code: String) -> String? {
        guard code.count <= 3, code.allSatisfy({ $0.isLowercase }),
              let name = Locale(identifier: ui).localizedString(forLanguageCode: code),
              name != code else { return nil }
        return name
    }

    // [code: [it, es, fr, de]], by how many words in the dictionary carry the code.
    private static let table: [String: [String: String]] = {
        let rows: [(String, String, String, String, String)] = [
            ("ine-pro", "protoindoeuropeo", "protoindoeuropeo", "proto-indo-européen", "Urindogermanisch"),
            ("sla-pro", "protoslavo", "protoeslavo", "proto-slave", "Urslawisch"),
            ("gem-pro", "protogermanico", "protogermánico", "proto-germanique", "Urgermanisch"),
            ("gmw-pro", "protogermanico occidentale", "protogermánico occidental", "proto-germanique occidental", "Urwestgermanisch"),
            ("zlw-ocs", "ceco antico", "checo antiguo", "vieux tchèque", "Alttschechisch"),
            ("zlw-opl", "polacco antico", "polaco antiguo", "vieux polonais", "Altpolnisch"),
            ("la-lat", "latino tardo", "latín tardío", "bas latin", "Spätlatein"),
            ("zle-ort", "ruteno antico", "rutenio antiguo", "vieux ruthène", "Altruthenisch"),
            ("la-med", "latino medievale", "latín medieval", "latin médiéval", "Mittellatein"),
            ("gmq-osw", "svedese antico", "sueco antiguo", "vieux suédois", "Altschwedisch"),
            ("urj-fin-pro", "protofinnico", "protofínico", "proto-finnois", "Urfinnisch"),
            ("iir-pro", "protoindoiranico", "protoindoiranio", "proto-indo-iranien", "Urindoiranisch"),
            ("la-vul", "latino volgare", "latín vulgar", "latin vulgaire", "Vulgärlatein"),
            ("cel-pro", "protoceltico", "protocelta", "proto-celtique", "Urkeltisch"),
            ("zlw-osk", "slovacco antico", "eslovaco antiguo", "vieux slovaque", "Altslowakisch"),
            ("ine-bsl-pro", "protobaltoslavo", "protobaltoeslavo", "proto-balto-slave", "Urbaltoslawisch"),
            ("itc-pro", "protoitalico", "protoitálico", "proto-italique", "Uritalisch"),
            ("inc-pro", "protoindoario", "protoindoario", "proto-indo-aryen", "Urindoarisch"),
            ("la-new", "neolatino", "neolatín", "néo-latin", "Neulatein"),
            ("gmq-oda", "danese antico", "danés antiguo", "vieux danois", "Altdänisch"),
            ("grc-koi", "greco della koinè", "griego koiné", "grec koinè", "Koine-Griechisch"),
            ("trk-pro", "proto-turco", "prototurco", "proto-turc", "Urtürkisch"),
            ("ira-pro", "protoiranico", "protoiranio", "proto-iranien", "Uriranisch"),
            ("grk-pro", "protoellenico", "protohelénico", "proto-hellénique", "Urgriechisch"),
            ("smi-pro", "protosami", "protosami", "proto-same", "Ursamisch"),
            ("cel-gau", "gallico", "galo", "gaulois", "Gallisch"),
            ("fa-cls", "persiano classico", "persa clásico", "persan classique", "Klassisches Persisch"),
            ("urj-pro", "protouralico", "protourálico", "proto-ouralien", "Ururalisch"),
            ("mul-tax", "nome scientifico", "nombre científico", "nom scientifique", "wissenschaftlicher Name"),
            ("sqj-pro", "protoalbanese", "protoalbanés", "proto-albanais", "Uralbanisch"),
            ("gmq-pro", "protonordico", "protonórdico", "proto-norrois", "Urnordisch"),
            ("zle-mru", "russo medio", "ruso medio", "moyen russe", "Mittelrussisch"),
            ("bat-pro", "protobaltico", "protobáltico", "proto-balte", "Urbaltisch"),
            ("zls-chs", "slavo ecclesiastico", "eslavo eclesiástico", "slavon d'église", "Kirchenslawisch"),
        ]
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.0, ["it": $0.1, "es": $0.2, "fr": $0.3, "de": $0.4]) })
    }()
}

// Words arrive with the dictionary's English language name: show it in the interface's language.
extension Node {
    private enum Keys: String, CodingKey { case id, lang, language, word, gloss, reconstructed, lat, lon }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        id = try c.decode(Int.self, forKey: .id)
        lang = try c.decode(String.self, forKey: .lang)
        language = LanguageName.display(code: lang, english: try c.decode(String.self, forKey: .language))
        word = try c.decode(String.self, forKey: .word)
        gloss = try c.decodeIfPresent(String.self, forKey: .gloss)
        reconstructed = try c.decode(Bool.self, forKey: .reconstructed)
        lat = try c.decodeIfPresent(Double.self, forKey: .lat)
        lon = try c.decodeIfPresent(Double.self, forKey: .lon)
    }
}

extension GameWord {
    private enum Keys: String, CodingKey { case text, lang, language }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        text = try c.decode(String.self, forKey: .text)
        lang = try c.decode(String.self, forKey: .lang)
        language = LanguageName.display(code: lang, english: try c.decode(String.self, forKey: .language))
    }
}
