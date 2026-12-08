import SwiftUI

/// A picture to share: words from different languages and the root they come from
/// ("padre · father · Vater ← Proto-Indo-European *ph₂tḗr"), in the app's navy and gold,
/// sized for a feed (4:5).
struct RootShareCard: View {
    struct Word: Hashable {
        let text: String
        let language: String
    }

    let words: [Word]
    let root: Node
    var heading = "One root"

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(heading.uppercased())
                .font(.system(size: 12, weight: .semibold)).kerning(1.6)
                .foregroundStyle(IconPalette.gold.opacity(0.9))
            Spacer(minLength: 10)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(words.prefix(6), id: \.self) { word in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(word.text)
                            .font(.system(size: words.count > 4 ? 26 : 32, design: .serif))
                            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5)
                        Text(word.language).font(.system(size: 13)).foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            Spacer(minLength: 14)
            Text(words.count == 2 ? "both come from" : "all come from")
                .font(.system(size: 14).italic()).foregroundStyle(.white.opacity(0.7))
            Text(root.word)
                .font(.system(size: 40, weight: .semibold, design: .serif))
                .foregroundStyle(IconPalette.gold).italic(root.reconstructed)
                .lineLimit(1).minimumScaleFactor(0.5)
                .shadow(color: IconPalette.gold.opacity(0.45), radius: 10)
                .padding(.bottom, 8)  // room for subscripts (*ph₂tḗr)
            Text(root.language).font(.system(size: 15)).foregroundStyle(.white.opacity(0.85))
            if let gloss = root.gloss, !gloss.isEmpty {
                Text("“\(gloss)”").font(.system(size: 14).italic())
                    .foregroundStyle(.white.opacity(0.7)).lineLimit(2).padding(.top, 2)
            }
            Spacer(minLength: 14)
            HStack(alignment: .lastTextBaseline) {
                Text("Etymon").font(.system(size: 20, design: .serif)).foregroundStyle(.white)
                Text("The roots behind the words around you")
                    .font(.system(size: 10)).foregroundStyle(.white.opacity(0.6))
                Spacer(minLength: 0)
            }
        }
        .padding(28)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background {
            LinearGradient(colors: [Color(red: 0.11, green: 0.16, blue: 0.33), IconPalette.navy],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [IconPalette.gold.opacity(0.09), .clear], center: .init(x: 0.25, y: 0.72),
                           startRadius: 10, endRadius: 260)
        }
        .environment(\.colorScheme, .dark)
    }

    /// The text that goes with the picture.
    var message: String {
        let list = words.map(\.text)
        let joined = list.count <= 2 ? list.joined(separator: " and ")
            : list.dropLast().joined(separator: ", ") + " and " + list.last!
        return "\(joined) \(list.count == 2 ? "both" : "all") come from \(root.language) \(root.word). "
            + "Found with Etymon: \(Daily.appStoreURL)"
    }
}

/// A Share button for a card: the card drawn as a picture (at 3×: 1080 × 1350), with its text.
struct ShareCardButton: View {
    let card: RootShareCard
    var label = "Share"
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: Image(uiImage: image), subject: Text("Etymon"), message: Text(card.message),
                          preview: SharePreview(card.words.map(\.text).joined(separator: " · "),
                                                image: Image(uiImage: image))) {
                    Label(label, systemImage: "square.and.arrow.up")
                }
            } else {
                Label(label, systemImage: "square.and.arrow.up").foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("shareCard")
        .task(id: card.words) {
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            image = renderer.uiImage
        }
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
