import SwiftUI

/// Pictures to share, sized for a feed (4:5, drawn at 3×: 1080 × 1350): a night sky, glowing
/// branches and gold foil, so they stand out in a chat or a story.
enum CardStyle {
    static let size = CGSize(width: 360, height: 450)

    /// Gold leaf: light and dark bands, as if the light caught it.
    static let foil = LinearGradient(
        colors: [IconPalette.cream, IconPalette.gold, Color(red: 0.86, green: 0.58, blue: 0.18),
                 IconPalette.gold, IconPalette.cream, IconPalette.gold],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static let wordColors = [IconPalette.sky, IconPalette.mint, IconPalette.violet,
                             IconPalette.coral, IconPalette.lavender, IconPalette.blue]

    /// A deep sky with a few stars (the same stars for the same seed) and two glows.
    struct Sky: View {
        var seed: String
        var glow = CGPoint(x: 0.5, y: 0.7)

        var body: some View {
            ZStack {
                LinearGradient(colors: [Color(red: 0.13, green: 0.09, blue: 0.32),
                                        Color(red: 0.04, green: 0.08, blue: 0.24), IconPalette.navy],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [IconPalette.violet.opacity(0.35), .clear],
                               center: .init(x: 0.85, y: 0.05), startRadius: 0, endRadius: 230)
                RadialGradient(colors: [IconPalette.gold.opacity(0.32), IconPalette.gold.opacity(0.06), .clear],
                               center: .init(x: glow.x, y: glow.y), startRadius: 0, endRadius: 210)
                Canvas { context, size in
                    var rng = Stars(seed: seed)
                    for _ in 0..<70 {
                        let point = CGPoint(x: rng.next() * size.width, y: rng.next() * size.height * 0.8)
                        let r = 0.4 + rng.next() * 1.1
                        context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r)),
                                     with: .color(.white.opacity(0.15 + rng.next() * 0.55)))
                    }
                    // a couple of bright ones, with a cross of light
                    for _ in 0..<3 {
                        let p = CGPoint(x: rng.next() * size.width, y: rng.next() * size.height * 0.5)
                        var cross = Path()
                        cross.move(to: CGPoint(x: p.x - 6, y: p.y)); cross.addLine(to: CGPoint(x: p.x + 6, y: p.y))
                        cross.move(to: CGPoint(x: p.x, y: p.y - 6)); cross.addLine(to: CGPoint(x: p.x, y: p.y + 6))
                        context.stroke(cross, with: .color(.white.opacity(0.5)), lineWidth: 0.6)
                        context.fill(Path(ellipseIn: CGRect(x: p.x - 1.4, y: p.y - 1.4, width: 2.8, height: 2.8)),
                                     with: .color(.white))
                    }
                }
            }
        }
    }

    /// Repeatable "random" numbers in 0..<1, from a string.
    struct Stars {
        var state: UInt64
        init(seed: String) {
            state = seed.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01b3 }
        }
        mutating func next() -> CGFloat {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return CGFloat((z ^ (z >> 31)) >> 11) / CGFloat(1 << 53)
        }
    }

    /// A word with its subscript digits (*ph₂tḗr) drawn small and low, as the serif type has
    /// none of its own.
    static func word(_ text: String, size: CGFloat) -> Text {
        var result = Text(verbatim: "")
        var plain = ""
        for ch in text {
            if let scalar = ch.unicodeScalars.first, (0x2080...0x2089).contains(scalar.value) {
                result = result + Text(plain)
                plain = ""
                result = result + Text(String(scalar.value - 0x2080))
                    .font(.system(size: size * 0.5, weight: .bold, design: .serif)).baselineOffset(-size * 0.12)
            } else {
                plain.append(ch)
            }
        }
        return result + Text(plain)
    }

    /// The foot of every card: the app's name and where to find it.
    struct Footer: View {
        var body: some View {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(verbatim: "Etymon").font(.system(size: 19, weight: .semibold, design: .serif)).foregroundStyle(foil)
                Text("the roots behind the words around you")
                    .font(.system(size: 10)).foregroundStyle(.white.opacity(0.6))
                Spacer(minLength: 0)
                Text(verbatim: "App Store").font(.system(size: 9, weight: .semibold)).kerning(0.6)
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .overlay(Capsule().stroke(.white.opacity(0.35), lineWidth: 0.7))
            }
        }
    }
}

/// Words from different languages and the root they come from ("padre · father · Vater ←
/// Proto-Indo-European *ph₂tḗr"): the words float in the sky, and glowing branches run down
/// from each of them to the root, in gold leaf.
struct RootShareCard: View {
    struct Word: Hashable {
        let text: String
        let language: String
    }

    let words: [Word]
    let root: Node
    var heading = String(localized: "One root", comment: "Share card heading: words with one shared root")

    private var shown: [Word] { Array(words.prefix(6)) }
    private static let rootY: CGFloat = 288

    /// Where each word sits: one row for up to three, else two rows, in turn high and low,
    /// all inside the card.
    private var places: [CGPoint] {
        let n = shown.count
        let width = CardStyle.size.width - 40
        let step = n > 1 ? (width - chipWidth) / CGFloat(n - 1) : 0
        return (0..<n).map { i in
            let x = n > 1 ? 20 + chipWidth / 2 + step * CGFloat(i) : CardStyle.size.width / 2
            let y: CGFloat = n <= 3 ? 140 : (i.isMultiple(of: 2) ? 112 : 186)
            return CGPoint(x: x, y: y)
        }
    }

    /// As wide as the words can be with a gap between neighbours in a row.
    private var chipWidth: CGFloat {
        let n = CGFloat(max(shown.count, 2))
        let rows: CGFloat = shown.count <= 3 ? 1 : 2
        let width = CardStyle.size.width - 40
        return min(150, (rows * width - 10 * (n - 1)) / (n - 1 + rows))
    }

    private var languages: Int { Set(shown.map(\.language)).count }

    var body: some View {
        ZStack(alignment: .topLeading) {
            CardStyle.Sky(seed: root.word + shown.map(\.text).joined(),
                          glow: CGPoint(x: 0.5, y: (Self.rootY + 20) / CardStyle.size.height))
            branches
            ForEach(Array(zip(shown.indices, shown)), id: \.0) { i, word in
                chip(word, color: CardStyle.wordColors[i % CardStyle.wordColors.count])
                    .position(places[i])
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(heading.uppercased())
                    .font(.system(size: 11, weight: .bold)).kerning(2).foregroundStyle(CardStyle.foil)
                (languages > 1 ? Text("\(languages) languages, one ancestor", comment: "plural")
                               : Text("\(shown.count) words, one ancestor", comment: "plural"))
                    .font(.system(size: 13, design: .serif).italic()).foregroundStyle(.white.opacity(0.75))
            }
            .padding(.leading, 24).padding(.top, 24)
            rootLabel
                .frame(width: CardStyle.size.width - 40)
                .position(x: CardStyle.size.width / 2, y: Self.rootY + 46)
            CardStyle.Footer()
                .padding(.horizontal, 22)
                .frame(width: CardStyle.size.width)
                .position(x: CardStyle.size.width / 2, y: CardStyle.size.height - 26)
        }
        .frame(width: CardStyle.size.width, height: CardStyle.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    private func chip(_ word: Word, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(word.language.uppercased())
                .font(.system(size: 8, weight: .bold)).kerning(1).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(word.text)
                .font(.system(size: shown.count > 4 ? 20 : 24, weight: .medium, design: .serif))
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.45)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: chipWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            RoundedRectangle(cornerRadius: 13)
                .fill(LinearGradient(colors: [Color(red: 0.12, green: 0.14, blue: 0.36),
                                              Color(red: 0.05, green: 0.08, blue: 0.24)],
                                     startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 13)
                .stroke(LinearGradient(colors: [color.opacity(0.9), color.opacity(0.25)],
                                       startPoint: .top, endPoint: .bottom), lineWidth: 1.2)
        }
        .shadow(color: color.opacity(0.55), radius: 10)
    }

    /// A curve from under each word down to the root, its word's colour fading into gold.
    private var branches: some View {
        Canvas { context, _ in
            let n = shown.count
            for (i, place) in places.enumerated() {
                let color = CardStyle.wordColors[i % CardStyle.wordColors.count]
                let start = CGPoint(x: place.x, y: place.y + 20)
                let end = CGPoint(x: CardStyle.size.width / 2 + (CGFloat(i) - CGFloat(n - 1) / 2) * 7,
                                  y: Self.rootY + 6)
                var path = Path()
                path.move(to: start)
                path.addCurve(to: end, control1: CGPoint(x: start.x, y: start.y + (end.y - start.y) * 0.6),
                              control2: CGPoint(x: end.x, y: end.y - (end.y - start.y) * 0.55))
                let shading = GraphicsContext.Shading.linearGradient(
                    Gradient(colors: [color, IconPalette.gold]), startPoint: start, endPoint: end)
                context.drawLayer { glow in
                    glow.addFilter(.blur(radius: 5))
                    glow.opacity = 0.8
                    glow.stroke(path, with: shading, lineWidth: 5)
                }
                context.stroke(path, with: shading, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
            // where they meet
            let meet = CGPoint(x: CardStyle.size.width / 2, y: Self.rootY + 8)
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: 8))
                glow.fill(Path(ellipseIn: CGRect(x: meet.x - 14, y: meet.y - 8, width: 28, height: 16)),
                          with: .color(IconPalette.gold))
            }
        }
    }

    private var rootLabel: some View {
        VStack(spacing: 3) {
            CardStyle.word(root.word, size: 46)
                .font(.system(size: 46, weight: .bold, design: .serif)).italic(root.reconstructed)
                .foregroundStyle(CardStyle.foil)
                .lineLimit(1).minimumScaleFactor(0.4)
                .shadow(color: IconPalette.gold.opacity(0.6), radius: 14)
            Text(root.language)
                .font(.system(size: 13, weight: .semibold)).kerning(0.5).foregroundStyle(.white.opacity(0.9))
            if let gloss = root.gloss, !gloss.isEmpty {
                Text("“\(gloss)”").font(.system(size: 13, design: .serif).italic())
                    .foregroundStyle(.white.opacity(0.7)).lineLimit(1)
            }
        }
        .multilineTextAlignment(.center)
    }

    /// The text that goes with the picture.
    var message: String {
        let list = words.map(\.text)
        let head = list.dropLast().joined(separator: ", ")
        let joined = list.count < 2 ? head + (list.last ?? "")
            : String(localized: "\(head) and \(list.last!)", comment: "End of a list of words: “a, b and c”")
        let url = Daily.appStoreURL
        return list.count == 2
            ? String(localized: "\(joined) both come from \(root.language) \(root.word). Found with Etymon: \(url)",
                     comment: "Share text: two words, their root's language and word, the App Store link")
            : String(localized: "\(joined) all come from \(root.language) \(root.word). Found with Etymon: \(url)",
                     comment: "Share text: three or more words, their root's language and word, the App Store link")
    }
}

/// The day's result: the score in gold leaf, a glowing tile for each round, and the streak.
struct DailyShareCard: View {
    let day: Int
    let lang: String
    let results: [Bool]
    let streak: Int

    private var score: Int { results.filter { $0 }.count }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("ETYMON DAILY").font(.system(size: 11, weight: .bold)).kerning(2)
                    .foregroundStyle(CardStyle.foil)
                Spacer()
                Text("#\(day) · \(GameLanguage.name(lang))")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.75))
            }
            Spacer(minLength: 0)
            Text("Spot the impostor").font(.system(size: 16, design: .serif).italic())
                .foregroundStyle(.white.opacity(0.75))
            Text("\(score)/\(Daily.rounds)")
                .font(.system(size: 96, weight: .bold, design: .serif))
                .foregroundStyle(CardStyle.foil)
                .shadow(color: IconPalette.gold.opacity(0.55), radius: 18)
            Text(verdict).font(.system(size: 15, weight: .semibold)).kerning(0.4)
                .foregroundStyle(.white.opacity(0.9))
                .padding(.bottom, 22)
            HStack(spacing: 10) {
                ForEach(Array(results.enumerated()), id: \.offset) { _, ok in tile(ok) }
            }
            if streak > 1 {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(LinearGradient(colors: [IconPalette.gold, IconPalette.coral],
                                                        startPoint: .top, endPoint: .bottom))
                        .shadow(color: IconPalette.coral.opacity(0.7), radius: 8)
                    Text("\(streak)-day streak", comment: "plural").foregroundStyle(.white)
                }
                .font(.system(size: 16, weight: .semibold))
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Capsule().fill(.white.opacity(0.08)))
                .overlay(Capsule().stroke(IconPalette.gold.opacity(0.4), lineWidth: 0.8))
                .padding(.top, 20)
            }
            Spacer(minLength: 0)
            CardStyle.Footer()
        }
        .padding(22)
        .frame(width: CardStyle.size.width, height: CardStyle.size.height)
        .background(CardStyle.Sky(seed: "daily-\(day)-\(lang)", glow: CGPoint(x: 0.5, y: 0.4)))
        .environment(\.colorScheme, .dark)
    }

    private var verdict: String {
        switch score {
        case Daily.rounds: String(localized: "Perfect. Not fooled once.")
        case Daily.rounds - 1: String(localized: "Sharp eye.", comment: "Daily result: one mistake")
        case 2...: String(localized: "Not bad at all.")
        default: String(localized: "Those impostors were sneaky.")
        }
    }

    private func tile(_ ok: Bool) -> some View {
        let color = ok ? IconPalette.mint : IconPalette.coral
        return RoundedRectangle(cornerRadius: 11)
            .fill(LinearGradient(colors: [color, color.opacity(0.65)], startPoint: .top, endPoint: .bottom))
            .overlay(  // a shine across the top
                RoundedRectangle(cornerRadius: 11)
                    .fill(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center))
                    .padding(2))
            .overlay(Image(systemName: ok ? "checkmark" : "xmark")
                .font(.system(size: 20, weight: .heavy)).foregroundStyle(IconPalette.navy.opacity(0.85)))
            .frame(width: 50, height: 50)
            .shadow(color: color.opacity(0.7), radius: 10)
    }

    var message: String { Daily.shareText(day: day, lang: lang, results: results, streak: streak) }
}

/// A Share button for a card: the card drawn as a picture, with its text.
struct ShareCardButton<Card: View>: View {
    let card: Card
    let message: String
    var title = "Etymon"
    var label: LocalizedStringKey = "Share"
    var identifier = "shareCard"
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: Image(uiImage: image), subject: Text(verbatim: "Etymon"), message: Text(message),
                          preview: SharePreview(title, image: Image(uiImage: image))) {
                    Label(label, systemImage: "square.and.arrow.up")
                }
            } else {
                Button {} label: { Label(label, systemImage: "square.and.arrow.up") }.disabled(true)
            }
        }
        .accessibilityIdentifier(identifier)
        .task(id: message) {
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            image = renderer.uiImage
        }
    }
}

extension ShareCardButton where Card == RootShareCard {
    init(card: RootShareCard, label: LocalizedStringKey = "Share") {
        self.init(card: card, message: card.message,
                  title: card.words.map(\.text).joined(separator: " · "), label: label)
    }
}

extension RootShareCard {
    /// The scene's words that meet at this connection's root (every pair meeting there),
    /// in the order the scene has them.
    init?(connection: Connection, response: SceneResponse) {
        guard let root = response.node(connection.meet) else { return nil }
        let meeting = response.connections.filter { $0.meet == connection.meet }
        let indices = Set(meeting.flatMap { [$0.a, $0.b] }).union([connection.a, connection.b]).sorted()
        var seen = Set<String>()
        let words = indices.compactMap { i -> Word? in
            guard i < response.words.count else { return nil }
            let word = response.words[i]
            guard seen.insert(word.key).inserted else { return nil }
            return Word(text: word.text, language: word.lang.map(TalkCaption.name) ?? "")
        }
        guard words.count >= 2 else { return nil }
        self.init(words: words, root: root)
    }
}

#Preview("Root card") {
    RootShareCard(words: [.init(text: "padre", language: "Italian"), .init(text: "father", language: "English"),
                          .init(text: "Vater", language: "German"), .init(text: "père", language: "French"),
                          .init(text: "pater", language: "Latin")],
                  root: Node(id: 1, lang: "ine-pro", language: "Proto-Indo-European", word: "*ph₂tḗr",
                             gloss: "father", reconstructed: true, lat: nil, lon: nil))
}

#Preview("Daily card") {
    DailyShareCard(day: 8, lang: "it", results: [true, true, false, true, true], streak: 3)
}
