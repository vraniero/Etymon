import PhotosUI
import SwiftUI

struct ContentView: View {
    enum Source: String, CaseIterable, Identifiable {
        case camera = "Camera", ar = "AR", photo = "Photo", type = "Type", talk = "Talk"
        var id: String { rawValue }
        /// One live mode: AR where the phone has world tracking; Camera (the network drawn
        /// flat over the video) only as the fallback where it hasn't.
        static var available: [Source] {
            allCases.filter { $0 == .ar ? ARInput.isAvailable
                            : $0 == .camera ? !ARInput.isAvailable && CameraScanner.isAvailable
                            : true }
        }
        /// Modes with their own Explore button over the live view.
        var isLive: Bool { self == .camera || self == .ar }
        /// Modes without a picture show the network as a graph under the input.
        var showsGraphInline: Bool { self == .type }
    }

    enum Selection: Identifiable {
        case connection(Connection)
        case word(text: String, lang: String?)
        case graph
        var id: String {
            switch self {
            case .connection(let c): return "c\(c.id)"
            case .word(let t, let l): return "w\(t)\(l ?? "")"
            case .graph: return "graph"
            }
        }
    }

    @State private var model = SceneModel()
    @State private var talk = TalkSession()  // kept while other tabs are used
    @State private var confirmStartOver = false
    @State private var saving = false
    @State private var source: Source
    @State private var confirmHome = false
    /// Back to the home screen; nil when there is none (launched straight into a mode).
    private let onHome: (() -> Void)?

    /// The mode picked on the home screen, else `-source` (UI tests), else the live mode.
    init(start: Source? = nil, onHome: (() -> Void)? = nil) {
        _source = State(initialValue: start ?? Self.launchSource ?? Self.defaultSource)
        self.onHome = onHome
    }

    static var launchSource: Source? {
        LaunchOptions.source.flatMap { Source.available.contains($0) ? $0 : nil }
    }
    static var defaultSource: Source { Source.available.first { $0.isLive } ?? .type }
    @State private var selection: Selection?
    @State private var showSettings = false
    @State private var showHelp = false
    @State private var fullPaths = false
    @State private var exploreGraph: ExploreGraph?  // set = Explore is open
    @State private var draft: SceneDraft?  // set = the save sheet is open
    @State private var showLibrary = false
    @AppStorage(NetworkLayers.storageKey) private var layers: NetworkLayers = .both
    @AppStorage(SearchDepth.storageKey) private var searchDepth = SearchDepth.defaultValue
    @AppStorage(SearchDepth.autoKey) private var searchDepthAuto = true
    @AppStorage(WordLimit.storageKey) private var maxWords = WordLimit.defaultValue

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Source", selection: $source) {
                    ForEach(Source.available) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal).padding(.bottom, 8)
                .onChange(of: source) { model.reset() }

                switch source {
                case .camera:
                    CameraInput(model: model, layers: layers, exploring: exploreGraph != nil,
                                onSelect: select, onExplore: explore)
                    status
                case .ar:
                    ARInput(model: model, layers: layers, exploring: exploreGraph != nil,
                            onSelect: select, onExplore: explore)
                    status
                case .photo:
                    PhotoInput(model: model, layers: layers, onSelect: select)
                    status
                case .type:
                    TypeScreen(model: model, layers: $layers, fullPaths: $fullPaths,
                               onSelect: select, onSave: save, onExplore: explore)
                case .talk:
                    TalkView(session: talk, saving: saving, onSave: save, onStartOver: startOver)
                }
            }
            .background { NightSky(glow: UnitPoint(x: 0.5, y: 0.3)) }
            .environment(\.colorScheme, .dark)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationTitle("Etymon")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: searchDepth) { model.refresh() }
            .onChange(of: searchDepthAuto) { model.refresh() }
            .onChange(of: maxWords) { model.applyWordLimit() }
            .toolbar {
                if let onHome {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Home", systemImage: "house") {
                            if hasScene { confirmHome = true } else { onHome() }
                        }
                        .accessibilityIdentifier("home")
                        .confirmationDialog("Leave this scene?", isPresented: $confirmHome,
                                            titleVisibility: .visible) {
                            Button("Save to library…") { save() }
                            Button("Leave without saving", role: .destructive) { onHome() }
                        } message: {
                            Text("Going home discards the words and network so far, unless you save them.")
                        }
                    }
                }
                // Talk has Start over in its own menu (⋯), with Save
                if source != .talk {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Start over", systemImage: "trash") { confirmStartOver = true }
                        .disabled(source == .talk ? talk.isEmpty : model.words.isEmpty)
                        .accessibilityIdentifier("startOver")
                        .confirmationDialog("Start a new scene?", isPresented: $confirmStartOver,
                                            titleVisibility: .visible) {
                            Button("Save to library…") { save() }
                            Button("Discard and start over", role: .destructive) { startOver() }
                        } message: {
                            Text("""
                                The words and network so far go away. Save them to your library \
                                to keep them — saved scenes work offline.
                                """)
                        }
                }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("My network", systemImage: "books.vertical") { showLibrary = true }
                        .accessibilityIdentifier("library")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Help", systemImage: "questionmark.circle") { showHelp = true }
                        .accessibilityIdentifier("help")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gear") { showSettings = true }
                }
            }
            .sheet(item: $selection) { selection in
                NavigationStack {
                    switch selection {
                    case .connection(let c):
                        if let response = model.response {
                            ConnectionDetail(connection: c, response: response)
                                .navigationTitle("Connection")
                        }
                    case .word(let text, let lang):
                        WordDetail(text: text, lang: lang)
                    case .graph:
                        VStack(spacing: 0) {
                            layersPicker
                            Toggle("Full paths", isOn: $fullPaths).padding(.horizontal)
                                .disabled(!layers.showsRoots)
                            graph
                        }
                        .navigationTitle("Network")
                        .navigationBarTitleDisplayMode(.inline)
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showHelp) { HelpView() }
            .sheet(item: $draft) { SaveSceneView(draft: $0) }
            .sheet(isPresented: $showLibrary) { LibraryView() }
            .fullScreenCover(item: $exploreGraph) { graph in
                ExploreView(graph: graph, startOver: (
                    save: { exploreGraph = nil; afterExploreCloses { save() } },
                    discard: { exploreGraph = nil; startOver() }
                )) { exploreGraph = nil }
            }
        }
    }

    /// The status line and the scene's actions: side by side when the line fits next to the
    /// buttons, otherwise the line above them (long counts, large text).
    private var status: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                summary
                Spacer(minLength: 8)
                actions
            }
            VStack(alignment: .leading, spacing: 6) {
                summary
                HStack(spacing: 6) {
                    Spacer()
                    actions
                }
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .padding(.horizontal).padding(.vertical, 6)
    }

    @ViewBuilder private var summary: some View {
        HStack(spacing: 6) {
            if model.isLoading { ProgressView().controlSize(.small) }
            if let error = model.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            } else if model.words.isEmpty {
                Text(source.isLive ? "Point at some text." : "Pick a photo with some text.")
            } else {
                Text(Self.countLine(words: model.words.count, roots: model.response?.connections.count ?? 0,
                                  meanings: model.response?.semanticLinks.count ?? 0,
                                  language: model.language))
            }
        }
    }

    /// "9 words · 2 shared roots · 1 same meaning · it"; a count of none is left out.
    static func countLine(words: Int, roots: Int, meanings: Int, language: String?) -> String {
        var parts = [String(localized: "\(words) words", comment: "plural")]
        if roots > 0 { parts.append(String(localized: "\(roots) shared roots", comment: "plural")) }
        if meanings > 0 {
            parts.append(String(localized: "\(meanings) same meaning", comment: "plural: words with the same meaning"))
        }
        if let language { parts.append(language) }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private var actions: some View {
        HStack(spacing: 6) {
            if model.response != nil {
                Menu {
                    Picker("Show", selection: $layers) {
                        ForEach(NetworkLayers.allCases) { Text($0.title).tag($0) }
                    }
                } label: {
                    Label(layers.title, systemImage: "square.3.layers.3d")
                }
                .controlSize(.mini).buttonStyle(.bordered).labelStyle(.iconOnly).fixedSize()
                .accessibilityIdentifier("layersMenu")
            }
            if model.response != nil {
                Button("Graph", systemImage: "point.3.connected.trianglepath.dotted") {
                    selection = .graph
                }
                .controlSize(.mini).buttonStyle(.bordered).labelStyle(.iconOnly).fixedSize()
                .accessibilityIdentifier("showGraph")
            }
            if model.response?.words.isEmpty == false {
                Button("Save", systemImage: "bookmark") { save() }
                    .controlSize(.mini).buttonStyle(.bordered).labelStyle(.iconOnly).fixedSize()
                    .accessibilityIdentifier("saveScene")
            }
            if !source.isLive, model.response?.words.isEmpty == false {
                Button("Explore", systemImage: "cube.transparent") { explore() }
                    .controlSize(.mini).buttonStyle(.borderedProminent).fixedSize()
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("explore")
            }
        }
    }

    /// Shared roots, same meanings, or both side by side.
    private var layersPicker: some View {
        Picker("Show", selection: $layers) {
            ForEach(NetworkLayers.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal).padding(.vertical, 4)
        .accessibilityIdentifier("layersPicker")
    }

    @ViewBuilder private var graph: some View {
        if let response = model.response, !response.words.isEmpty {
            NetworkView(response: response.showing(layers), compact: !fullPaths, onSelect: select)
        } else {
            Spacer()
        }
    }

    /// Leave the picture for the word network behind it, in 3D.
    private func explore() {
        guard let response = model.response else { return }
        exploreGraph = ExploreGraph(response: response, layers: layers)
    }

    private func select(_ key: GraphLayout.Key) {
        guard let response = model.response else { return }
        selection = Selection.of(key, in: response)
    }

    /// The save sheet can't open over Explore: it opens once Explore has gone.
    private func afterExploreCloses(_ action: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            action()
        }
    }

    private var hasScene: Bool { source == .talk ? !talk.isEmpty : !model.words.isEmpty }

    private func startOver() {
        if source == .talk { talk.clear() } else { model.reset() }
    }

    /// Keep the scene as it is now: the save sheet asks what it was on. A conversation is
    /// saved as the network of everything said.
    private func save() {
        if source == .talk {
            guard !talk.isEmpty, !saving else { return }
            saving = true
            Task {
                defer { saving = false }
                do {
                    let response = try await talk.sceneForSaving()
                    draft = SceneDraft(source: Source.talk.rawValue, response: response, language: nil,
                                       picture: nil, object: String(localized: "Conversation", comment: "What a saved Talk scene was on"), note: talk.speakersSummary)
                } catch {
                    talk.report(String(localized: "Couldn't save: \(error.localizedDescription)"))
                }
            }
            return
        }
        guard let response = model.response, !response.words.isEmpty else { return }
        draft = SceneDraft(source: source.rawValue, response: response, language: model.language,
                           picture: source.showsGraphInline ? nil : model.picture)
    }
}

extension ContentView.Selection {
    /// What tapping a word or node of a scene's network opens.
    static func of(_ key: GraphLayout.Key, in response: SceneResponse) -> Self? {
        switch key {
        case .word(let i):
            // a word that is a meeting point (caffè for coffee) shows the connection
            if let c = response.connections.first(where: { response.words[i].terms.contains($0.meet) }) {
                return .connection(c)
            }
            return .word(text: response.words[i].text, lang: response.words[i].lang)
        case .term(let id):
            if let c = response.connections.first(where: { $0.meet == id }) {
                return .connection(c)
            } else if let n = response.node(id) {
                return .word(text: n.word, lang: n.lang)
            }
            return nil
        }
    }
}

/// Live video with the network drawn over it, following the words as the camera moves.
private struct CameraInput: View {
    let model: SceneModel
    let layers: NetworkLayers
    let exploring: Bool
    var onSelect: (GraphLayout.Key) -> Void
    var onExplore: () -> Void
    @State private var scanner = CameraScanner()
    @State private var paused = false

    var body: some View {
        if CameraScanner.isAvailable {
            ZStack(alignment: .bottomTrailing) {
                CameraPreview(session: scanner.session)
                if let response = model.response {
                    OverlayView(response: response.showing(layers), model: model, fill: true,
                                onSelect: onSelect)
                }
                HStack {
                    Button(paused ? "Collect" : "Hold", systemImage: paused ? "plus.viewfinder" : "pause.fill") {
                        paused.toggle()
                        scanner.isPaused = paused  // still tracks positions, stops adding words
                    }
                    .buttonStyle(.borderedProminent)
                    // Explore: the video stops, the network behind it opens in 3D
                    Button("Explore", systemImage: "cube.transparent", action: onExplore)
                        .buttonStyle(.borderedProminent).tint(.indigo)
                        .disabled(model.response?.words.isEmpty ?? true)
                        .accessibilityIdentifier("explore")
                }
                .padding(12)
            }
            .clipped()
            .onChange(of: exploring) { _, isExploring in
                if isExploring { scanner.stop() } else { scanner.start() }
            }
            .onAppear {
                scanner.onFrame = { frame in
                    model.see(frame.recognition, imageSize: frame.imageSize, full: frame.isFull,
                              picture: frame.picture)
                }
                scanner.start()
            }
            .onDisappear { scanner.stop() }
        } else {
            ContentUnavailableView("No camera", systemImage: "camera.fill",
                                   description: Text("Use Photo or Type in the simulator."))
        }
    }
}

/// A photo with the network drawn over it.
private struct PhotoInput: View {
    let model: SceneModel
    let layers: NetworkLayers
    var onSelect: (GraphLayout.Key) -> Void
    @State private var item: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var reading = false

    var body: some View {
        ZStack(alignment: .bottom) {
            if let image {
                // the picture again, blurred, behind the letterbox
                // (in an overlay of a flexible clear view, so it never sizes the layout)
                Color.clear
                    .overlay {
                        Image(uiImage: image).resizable().scaledToFill()
                            .blur(radius: 40).opacity(0.45)
                    }
                    .clipped()
                    .accessibilityHidden(true)
                // centred, aspect-fit: OverlayView maps the word boxes the same way
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityIdentifier("pickedPhoto")
                if let response = model.response {
                    OverlayView(response: response.showing(layers), model: model, fill: false,
                                onSelect: onSelect)
                }
                PhotosPicker(selection: $item, matching: .images) {
                    Label("Another photo", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(GlowButtonStyle(color: IconPalette.sky))
                .padding(14)
            } else {
                welcome
            }
            if reading {
                ProgressView().controlSize(.large).tint(.white)
                    .padding(20).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .frame(maxHeight: .infinity)
            }
        }
        .clipped()
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                guard let data = try? await newItem.loadTransferable(type: Data.self),
                      let ui = UIImage(data: data) else { return }
                await read(ui)
            }
        }
        .task {
            // `-photo <path>` launch argument: read an image file as if it had been picked
            if image == nil, let path = LaunchOptions.photoPath, let ui = UIImage(contentsOfFile: path) {
                await read(ui)
            }
        }
    }

    /// No photo yet: what happens to one, drawn, and the ways to start.
    private var welcome: some View {
        ScrollView {
            VStack(spacing: 22) {
                PhotoIllustration()
                    .frame(height: 250)
                    .padding(.top, 12)
                VStack(spacing: 8) {
                    Text("Find the roots in a picture")
                        .font(.system(size: 26, weight: .semibold, design: .serif))
                        .foregroundStyle(.white)
                        .shadow(color: IconPalette.gold.opacity(0.35), radius: 12)
                    Text("A sign, a menu, a page of a book: Etymon reads the words and draws where they meet, right on the photo.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                VStack(spacing: 12) {
                    PhotosPicker(selection: $item, matching: .images) {
                        Label("Choose a photo", systemImage: "photo.on.rectangle.angled")
                            .frame(minWidth: 220)
                    }
                    .buttonStyle(GlowButtonStyle(color: IconPalette.sky))
                    .accessibilityIdentifier("choosePhoto")
                    if let sample = UIImage(named: "SampleSign") {
                        Button {
                            Task { await read(sample) }
                        } label: {
                            Label("Try a sign from Milan", systemImage: "sparkles")
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.bordered).tint(IconPalette.sky)
                        .accessibilityIdentifier("samplePhoto")
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 24)
        }
    }

    private func read(_ ui: UIImage) async {
        guard let cg = ui.cgImage else { return }
        reading = true
        defer { reading = false }
        image = ui
        let orientation = ui.cgOrientation
        let recognition = await Task.detached {
            (try? WordExtractor.recognize(in: cg, orientation: orientation)) ?? Recognition()
        }.value
        model.reset()
        model.see(recognition, imageSize: ui.size, full: true, still: true,
                  picture: .image(cg, orientation))
    }
}

/// A photo of a sign, tilted on the night sky, with the words it holds glowing and their
/// branches running down to the root they share.
private struct PhotoIllustration: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let card = CGSize(width: min(w * 0.62, 250), height: 150)
            let center = CGPoint(x: w / 2, y: 82)
            let root = CGPoint(x: w / 2, y: h - 46)
            let words: [(String, CGPoint, Color)] = [
                ("FARMACIA", CGPoint(x: center.x - card.width * 0.04, y: center.y - 30), IconPalette.sky),
                ("Pharmacy", CGPoint(x: center.x + card.width * 0.08, y: center.y + 32), IconPalette.mint),
            ]
            ZStack {
                Canvas { context, _ in
                    for (_, p, color) in words {
                        var path = Path()
                        let start = CGPoint(x: p.x, y: p.y + 10)
                        path.move(to: start)
                        path.addCurve(to: root, control1: CGPoint(x: start.x, y: start.y + 70),
                                      control2: CGPoint(x: root.x, y: root.y - 50))
                        let shading = GraphicsContext.Shading.linearGradient(
                            Gradient(colors: [color, IconPalette.gold]), startPoint: start, endPoint: root)
                        context.drawLayer { glow in
                            glow.addFilter(.blur(radius: 4))
                            glow.stroke(path, with: shading, lineWidth: 4)
                        }
                        context.stroke(path, with: shading, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    }
                }
                // the photo
                RoundedRectangle(cornerRadius: 10)
                    .fill(LinearGradient(colors: [Color(red: 0.26, green: 0.55, blue: 0.36),
                                                  Color(red: 0.18, green: 0.42, blue: 0.27)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.9), lineWidth: 5))
                    .frame(width: card.width, height: card.height)
                    .shadow(color: .black.opacity(0.4), radius: 14, y: 6)
                    .rotationEffect(.degrees(-4))
                    .position(center)
                ForEach(words, id: \.0) { text, p, color in
                    Text(text)
                        .font(.system(size: text == "FARMACIA" ? 22 : 15, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(color, lineWidth: 1.5))
                        .shadow(color: color.opacity(0.9), radius: 6)
                        .rotationEffect(.degrees(-4))
                        .position(p)
                }
                VStack(spacing: 0) {
                    Text(verbatim: "pharmacia")
                        .font(.system(size: 20, weight: .semibold, design: .serif)).italic()
                        .foregroundStyle(CardStyle.foil)
                        .shadow(color: IconPalette.gold.opacity(0.7), radius: 8)
                    Text("Medieval Latin").font(.caption2).foregroundStyle(.white.opacity(0.6))
                }
                .position(x: root.x, y: root.y + 24)
                Circle().fill(IconPalette.gold).frame(width: 9, height: 9)
                    .shadow(color: IconPalette.gold, radius: 8)
                    .position(root)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Launch arguments for demos and UI tests: `-source ar|photo|type|camera`, `-photo <path>`,
/// `-demo` (connect the sample typed text).
enum LaunchOptions {
    static func value(after flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var source: ContentView.Source? {
        guard let name = value(after: "-source")?.lowercased() else { return nil }
        return ContentView.Source.allCases.first { $0.rawValue.lowercased() == name }
    }
    static var photoPath: String? { value(after: "-photo") }
    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    /// `-game chain|impostor|hunt|birthplace|scavenger`: open that game from the home
    /// screen on launch (screenshots, UI checks); `-chainStart father` sets Root Chain's
    /// opening word.
    static var game: Game? { value(after: "-game").flatMap(Game.init(rawValue:)) }
    /// `-text "invitare invitato"`: Type connects these words on launch (UI checks).
    static var typedText: String? { value(after: "-text") }
}

extension UIImage {
    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
