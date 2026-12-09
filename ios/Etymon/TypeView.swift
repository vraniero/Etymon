import SwiftUI

/// What the Type screen shows under the words: plain-language cards, or the diagram
/// (tree or map, NetworkStyle). Remembered.
enum TypeDisplay: String, CaseIterable, Identifiable {
    case story, tree, map
    static let storageKey = "typeView"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .story: return String(localized: "Story", comment: "Type screen display: connections as sentences")
        case .tree: return String(localized: "Tree", comment: "Type screen display: network drawn as a tree")
        case .map: return String(localized: "Map", comment: "Type screen display: network drawn on a map")
        }
    }
}

/// Type: words in, connections out. The input shrinks to a row of word chips once
/// connected, so the results get the screen; they lead with plain sentences ("padre and
/// paternalistic both come from Latin pater"), with the tree and map one tap away. The
/// view options (which links, every step, search depth) sit together behind one button.
struct TypeScreen: View {
    let model: SceneModel
    @Binding var layers: NetworkLayers
    @Binding var fullPaths: Bool
    var onSelect: (GraphLayout.Key) -> Void
    var onSave: () -> Void
    var onExplore: () -> Void

    @State private var text = LaunchOptions.typedText ?? (LaunchOptions.isDemo ? TypeExamples.demo : "")
    @State private var expanded = true  // the editor, rather than the chips row
    @State private var showOptions = false
    @FocusState private var focused: Bool
    @AppStorage("typeShowsStory") private var showsStory = true
    @AppStorage(NetworkStyle.storageKey) private var style: NetworkStyle = .tree

    var body: some View {
        VStack(spacing: 0) {
            if expanded || model.words.isEmpty { editor } else { wordsRow }
            if !model.words.isEmpty {
                summaryRow
                displayPicker
                results
            } else {
                emptyState
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done", systemImage: "keyboard.chevron.compact.down") { focused = false }
                    .accessibilityIdentifier("hideKeyboard")
            }
        }
        .onChange(of: model.words.isEmpty) { _, isEmpty in
            if isEmpty { text = ""; expanded = true }  // started over
        }
        .onAppear {
            // `-demo` or `-text` launch argument: connect straight away (screenshots, UI checks)
            if LaunchOptions.isDemo || LaunchOptions.typedText != nil { connect() }
            // the widget's words (etymon://type?text=…)
            if let linked = DeepLink.takeTyped() {
                text = linked
                connect()
            }
        }
    }

    // MARK: input

    private var editor: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .font(.title3)
                    .focused($focused)
                    .scrollContentBackground(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                if text.isEmpty {
                    Text("Type or paste some words — English, Italian, Spanish, French or German")
                        .font(.title3).foregroundStyle(.white.opacity(0.35))
                        .padding(.horizontal, 5).padding(.vertical, 8)
                        .allowsHitTesting(false)
                }
            }
            .padding(8)
            .frame(height: 120)
            .nightCard(IconPalette.mint, tint: 0.06)
            .shadow(color: IconPalette.mint.opacity(focused ? 0.35 : 0), radius: 12)
            .animation(.easeOut(duration: 0.2), value: focused)
            HStack {
                if !model.words.isEmpty {
                    Button("Cancel") { focused = false; expanded = false }
                }
                Spacer()
                Button("Connect", systemImage: "point.3.connected.trianglepath.dotted", action: connect)
                    .buttonStyle(GlowButtonStyle(color: IconPalette.mint))
                    .disabled(WordExtractor.words(in: text).isEmpty)
            }
        }
        .padding(.horizontal).padding(.bottom, 8)
    }

    /// Once connected: the words as chips, and Edit to change them.
    private var wordsRow: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(chipWords.enumerated()), id: \.offset) { _, word in
                        HStack(spacing: 3) {
                            Text(word.text)
                            if let lang = word.lang {
                                Text(lang).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(IconPalette.mint.opacity(0.14)))
                        .overlay(Capsule().stroke(IconPalette.mint.opacity(0.35), lineWidth: 0.8))
                    }
                }
            }
            Button("Edit", systemImage: "pencil") {
                expanded = true
                Task { @MainActor in focused = true }
            }
            .buttonStyle(.bordered).controlSize(.small)
            .accessibilityIdentifier("editWords")
        }
        .padding(.horizontal).padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("typedWords")
    }

    private var chipWords: [(text: String, lang: String?)] {
        if let words = model.response?.words, !words.isEmpty {
            return words.map { ($0.text, $0.lang) }
        }
        return model.words.map { ($0, nil) }
    }

    private func connect() {
        focused = false
        model.set(typed: text)
        if !model.words.isEmpty { expanded = false }
    }

    /// Nothing typed yet: what this is, and a few sets to try, as cards.
    private var emptyState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Where do your words meet?")
                        .font(.system(size: 26, weight: .semibold, design: .serif))
                        .foregroundStyle(.white)
                        .shadow(color: IconPalette.gold.opacity(0.35), radius: 12)
                    Text("""
                        Words from different languages often share an ancestor. Type a few and \
                        see where they meet, or start with one of these.
                        """)
                        .font(.subheadline).foregroundStyle(.white.opacity(0.7))
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                          spacing: 12) {
                    ForEach(TypeExamples.all, id: \.id) { example in
                        Button {
                            text = example.text
                            connect()
                        } label: {
                            exampleCard(example)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("example-\(example.id)")
                    }
                }
            }
            .padding(.horizontal).padding(.top, 10).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func exampleCard(_ example: TypeExamples.Example) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: example.symbol)
                .font(.title3).foregroundStyle(example.color)
                .frame(width: 42, height: 42)
                .background(Circle().fill(example.color.opacity(0.16)))
                .overlay(Circle().stroke(example.color.opacity(0.6), lineWidth: 1))
                .shadow(color: example.color.opacity(0.5), radius: 8)
            Text(example.title).font(.headline).foregroundStyle(.white)
            Text(example.preview)
                .font(.system(.subheadline, design: .serif)).foregroundStyle(.white.opacity(0.65))
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .nightCard(example.color, tint: 0.12)
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: results

    /// One line: what was found, and what can be done with it.
    private var summaryRow: some View {
        HStack(spacing: 8) {
            if model.isLoading { ProgressView().controlSize(.small) }
            if let error = model.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red).lineLimit(2)
            } else if let response = model.response {
                Text(summary(response)).lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button("View options", systemImage: "slider.horizontal.3") { showOptions = true }
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("viewOptions")
                .popover(isPresented: $showOptions) {
                    options.presentationCompactAdaptation(.popover)
                }
            Button("Save", systemImage: "bookmark", action: onSave)
                .labelStyle(.iconOnly)
                .disabled(model.response?.words.isEmpty ?? true)
                .accessibilityIdentifier("saveScene")
            Button("Explore", systemImage: "cube.transparent", action: onExplore)
                .buttonStyle(.borderedProminent).controlSize(.small)
                .tint(IconPalette.mint).foregroundStyle(IconPalette.navy)
                .disabled(model.response?.words.isEmpty ?? true)
                .accessibilityIdentifier("explore")
        }
        .font(.subheadline)
        .padding(.horizontal).padding(.bottom, 6)
    }

    private func summary(_ r: SceneResponse) -> String {
        let roots = r.connections.count, same = r.semanticLinks.count
        let forms = StoryList.formGroups(r).count
        let parts = [roots > 0 ? String(localized: "\(roots) shared roots", comment: "plural") : nil,
                     same > 0 ? String(localized: "\(same) same meaning",
                                       comment: "plural: words with the same meaning") : nil,
                     forms > 0 ? String(localized: "\(forms) same word",
                                        comment: "plural: words that are forms of the same word") : nil]
            .compactMap { $0 }
        return parts.isEmpty ? String(localized: "No connections yet") : parts.joined(separator: " · ")
    }

    private var displayPicker: some View {
        Picker("Show as", selection: displayBinding) {
            ForEach(TypeDisplay.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal).padding(.bottom, 6)
        .accessibilityIdentifier("typeDisplay")
    }

    /// Story is the Type screen's own; Tree and Map are the shared NetworkStyle.
    private var displayBinding: Binding<TypeDisplay> {
        Binding(get: { showsStory ? .story : style == .map ? .map : .tree },
                set: { d in
                    showsStory = d == .story
                    if d != .story { style = d == .map ? .map : .tree }
                })
    }

    @ViewBuilder private var results: some View {
        if let response = model.response, !response.words.isEmpty {
            let shown = response.showing(layers)
            if showsStory {
                StoryList(response: shown, onSelect: onSelect)
            } else {
                NetworkView(response: shown, compact: !fullPaths, showsControls: false,
                            onSelect: onSelect)
            }
        } else {
            Spacer()
        }
    }

    /// Everything that changes how the results look, in one place.
    private var options: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Show").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Picker("Show", selection: $layers) {
                    ForEach(NetworkLayers.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("layersPicker")
            }
            Toggle(isOn: $fullPaths) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show every step")
                    Text("In the tree, every word between yours and the shared root")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .disabled(!layers.showsRoots)
            .accessibilityIdentifier("fullPaths")
            Divider()
            if let search = model.response?.search {
                SearchDepthBar(search: search, stacked: true).padding(.horizontal, -16)
            } else {
                SearchDepthStepper()
            }
        }
        .padding()
        .frame(width: 330)
    }
}

/// Sample word sets for the empty Type screen.
enum TypeExamples {
    struct Example {
        /// Stable, not shown: the accessibility identifier ("example-Family").
        let id: String
        let title: String
        let symbol: String
        let text: String
        var color = IconPalette.sky

        /// The first few words, for the card: "padre · father · Vater · père".
        var preview: String {
            text.split(whereSeparator: { $0.isWhitespace || $0 == "," })
                .prefix(4).joined(separator: " · ")
        }
    }

    static let all = [
        Example(id: "A sign in Milan",
                title: String(localized: "A sign in Milan", comment: "Type example card title"),
                symbol: "signpost.right",
                text: "Farmacia aperta tutta la notte\npharmacy open all night", color: IconPalette.sky),
        Example(id: "Family", title: String(localized: "Family", comment: "Type example card title"),
                symbol: "figure.2.and.child.holdinghands",
                text: "padre father Vater père paternal πατέρας", color: IconPalette.mint),
        Example(id: "Night", title: String(localized: "Night", comment: "Type example card title"),
                symbol: "moon.stars",
                text: "notte nuit Nacht noche night nocturnal νύχτα", color: IconPalette.violet),
        Example(id: "Heart", title: String(localized: "Heart", comment: "Type example card title"),
                symbol: "heart",
                text: "cuore heart Herz cœur cardiac καρδιά", color: IconPalette.coral),
    ]

    /// What `-demo` connects (screenshots, UI checks).
    static let demo = "Farmacia aperta tutta la notte, padre\npaternalistic nocturnal pharmacy open night"
}

// MARK: - Story

/// The connections as sentences, one card each: words that share a root (all the words
/// meeting at the same ancestor together), then words that mean the same without sharing
/// one, then the words nothing was found for. Tapping a root card opens its full story.
struct StoryList: View {
    let response: SceneResponse
    var onSelect: (GraphLayout.Key) -> Void

    struct RootGroup: Identifiable {
        let meet: Int
        var words: [Int]
        var distance: Double
        var id: Int { meet }
    }

    struct MeaningGroup: Identifiable {
        let meaning: String
        var words: [Int]
        var id: String { meaning }
    }

    struct FormGroup: Identifiable {
        let lemma: Int
        var words: [Int]
        var id: Int { lemma }
    }

    var body: some View {
        let roots = Self.rootGroups(response)
        let meanings = Self.meaningGroups(response, besides: roots)
        let forms = Self.formGroups(response)
        let linked = Set(roots.flatMap(\.words) + meanings.flatMap(\.words) + forms.flatMap(\.words))
        let unknown = response.words.indices.filter { response.words[$0].terms.isEmpty }
        let loose = response.words.indices.filter {
            !linked.contains($0) && !response.words[$0].terms.isEmpty
        }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if roots.isEmpty && meanings.isEmpty && forms.isEmpty {
                    Text("""
                        No shared roots or meanings among these words yet. Add a few related \
                        words — the same word in other languages works well.
                        """)
                        .font(.subheadline).foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
                ForEach(roots) { rootCard($0) }
                ForEach(meanings) { meaningCard($0) }
                ForEach(forms) { formCard($0) }
                if !loose.isEmpty {
                    footnote("Nothing in common with the other words yet", loose)
                }
                if !unknown.isEmpty {
                    footnote("Not in the dictionary", unknown)
                }
            }
            .padding(.horizontal).padding(.vertical, 6)
        }
    }

    // MARK: cards

    private func rootCard(_ group: RootGroup) -> some View {
        let meet = response.node(group.meet)
        // a word of the scene can itself be the ancestor (caffè for coffee)
        let isAncestor = group.words.filter { response.words[$0].terms.contains(group.meet) }
        let others = group.words.filter { !isAncestor.contains($0) }
        let subject = others.isEmpty ? group.words : others
        let who = Self.list(subject.map { word($0) })
        let language = meet?.language ?? "", root = ancestor(meet)
        let sentence: Text = subject.count == 1 ? Text("\(who) comes from \(language) \(root)")
            : subject.count == 2 ? Text("\(who) both come from \(language) \(root)")
            : Text("\(who) all come from \(language) \(root)")
        let shared = sharedMeaning(of: group.words)
        return Button { onSelect(.term(group.meet)) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Label("Shared root", systemImage: "tree")
                    .font(.caption.weight(.semibold)).foregroundStyle(IconPalette.gold.opacity(0.9))
                sentence
                    .font(.body)
                if let gloss = meet?.gloss, !gloss.isEmpty {
                    Text("“\(gloss)”").font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                if meet?.reconstructed == true {
                    Text("* reconstructed: never written down, worked out by comparing languages")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                HStack(spacing: 6) {
                    if let shared {
                        Text("= \(shared)")
                            .font(.caption.weight(.semibold)).foregroundStyle(IconPalette.navy)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(IconPalette.mint))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .nightCard(IconPalette.gold, tint: 0.13)
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("storyCard")
    }

    private func meaningCard(_ group: MeaningGroup) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Same meaning", systemImage: "equal.circle")
                .font(.caption.weight(.semibold)).foregroundStyle(IconPalette.mint)
            let who = Self.list(group.words.map { word($0) })
            if group.words.count == 2 {
                Text("\(who) both mean “\(group.meaning)”, from different origins")
            } else {
                Text("\(who) all mean “\(group.meaning)”, from different origins")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .nightCard(IconPalette.mint, tint: 0.1)
        .accessibilityIdentifier("meaningCard")
    }

    /// Forms of one word (invitato, invitare): no shared root to tell, since they share
    /// every ancestor. Tapping opens the word's lineage.
    private func formCard(_ group: FormGroup) -> some View {
        let lemma = response.node(group.lemma)
        let base = group.words.filter {
            response.words[$0].text.lowercased() == lemma?.word.lowercased()
        }
        let forms = group.words.filter { !base.contains($0) }
        let who = Self.list(forms.map { word($0) })
        let sentence: Text = base.isEmpty
            ? Text("\(who) are forms of the same word, \(ancestor(lemma))")
            : forms.count == 1 ? Text("\(who) is a form of \(word(base[0]))")
            : Text("\(who) are forms of \(word(base[0]))")
        return Button { onSelect(.term(group.lemma)) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Label("Same word", systemImage: "equal.square")
                    .font(.caption.weight(.semibold)).foregroundStyle(IconPalette.lavender)
                HStack(alignment: .firstTextBaseline) {
                    sentence.font(.body)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
                Text("Same ancestors all the way up: tap for the lineage")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .nightCard(IconPalette.lavender, tint: 0.08)
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("formCard")
    }

    private func footnote(_ title: LocalizedStringKey, _ words: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            FlowLayout(spacing: 6) {
                ForEach(words, id: \.self) { i in
                    Button(response.words[i].text) { onSelect(.word(i)) }
                        .buttonStyle(.bordered).controlSize(.small)
                }
            }
        }
        .padding(.top, 6)
    }

    private func word(_ i: Int) -> Text {
        Text(response.words[i].text).bold()
    }

    private func ancestor(_ node: Node?) -> Text {
        Text(node?.word ?? "?").bold().italic().foregroundStyle(IconPalette.gold)
    }

    /// The meaning the words of a root group also share, if any (notte = night).
    private func sharedMeaning(of words: [Int]) -> String? {
        let set = Set(words)
        return response.semanticLinks.first { set.contains($0.a) && set.contains($0.b) }?.meaning
    }

    /// "a and b", "a, b and c".
    static func list(_ parts: [Text]) -> Text {
        guard var out = parts.first else { return Text(verbatim: "") }
        for (i, part) in parts.dropFirst().enumerated() {
            out = i == parts.count - 2
                ? Text("\(out) and \(part)", comment: "A list: everything before, and the last item")
                : Text("\(out), \(part)", comment: "A list: the items so far, and one more (not the last)")
        }
        return out
    }

    // MARK: grouping

    /// Connections grouped by where they meet: notte, nocturnal and night are one story.
    /// Biggest groups first, then the closest.
    static func rootGroups(_ r: SceneResponse) -> [RootGroup] {
        var groups: [Int: RootGroup] = [:]
        for c in r.connections {
            var g = groups[c.meet] ?? RootGroup(meet: c.meet, words: [], distance: c.distance)
            for w in [c.a, c.b] where !g.words.contains(w) { g.words.append(w) }
            g.distance = min(g.distance, c.distance)
            groups[c.meet] = g
        }
        return groups.values
            .map { var g = $0; g.words.sort(); return g }
            .sorted { ($0.words.count, -$0.distance) > ($1.words.count, -$1.distance) }
    }

    /// Same-word links grouped by the entry they are forms of.
    static func formGroups(_ r: SceneResponse) -> [FormGroup] {
        var groups: [Int: FormGroup] = [:]
        var order: [Int] = []
        for link in r.sameWordLinks {
            if groups[link.lemma] == nil { order.append(link.lemma) }
            var g = groups[link.lemma] ?? FormGroup(lemma: link.lemma, words: [])
            for w in [link.a, link.b] where !g.words.contains(w) { g.words.append(w) }
            groups[link.lemma] = g
        }
        return order.compactMap { groups[$0] }.map { var g = $0; g.words.sort(); return g }
    }

    /// Same-meaning links grouped by meaning, leaving out those already told by a root
    /// card (their words share the root too).
    static func meaningGroups(_ r: SceneResponse, besides roots: [RootGroup]) -> [MeaningGroup] {
        var groups: [String: MeaningGroup] = [:]
        var order: [String] = []
        for link in r.semanticLinks {
            if groups[link.meaning] == nil { order.append(link.meaning) }
            var g = groups[link.meaning] ?? MeaningGroup(meaning: link.meaning, words: [])
            for w in [link.a, link.b] where !g.words.contains(w) { g.words.append(w) }
            groups[link.meaning] = g
        }
        let rootSets = roots.map { Set($0.words) }
        return order.compactMap { groups[$0] }
            .filter { g in !rootSets.contains { Set(g.words).isSubset(of: $0) } }
            .map { var g = $0; g.words.sort(); return g }
    }
}
