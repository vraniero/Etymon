import PhotosUI
import SwiftUI

/// Scavenger: an ancestor to hunt for in the world. Photograph a sign, a label, a page:
/// every word read from it is checked, and any that descends from the ancestor is a find.
/// One point per ancestor found; skip to another any time. Up to six: everyone hunts
/// for the same ancestor, whoever finds a word claims it on the phone, first to three wins.
struct ScavengerView: View {
    static let target = 3  // finds to win, with several players

    @State private var started = false
    @State private var count = 1
    @State private var names: [String] = []
    @State private var claimant = 0  // who's photographing their find
    @State private var scores: [Int] = [0]
    @State private var winner: Int?
    @State private var target: GameRoot?
    @State private var error: String?
    @State private var finds: [(GameCheck.Found, GameCheck)] = []
    @State private var status: String?
    @State private var busy = false
    @State private var item: PhotosPickerItem?
    @State private var showCamera = false
    @State private var typed = ""
    private let api = APIClient.fromSettings()

    var body: some View {
        VStack(spacing: 0) {
            if !started {
                setup
            } else if let winner {
                ScrollView {
                    VStack(spacing: 14) {
                        Text("\(players[winner]) found \(Self.target) first!").foregroundStyle(.secondary)
                        Leaderboard(names: players, scores: scores, unit: String(localized: "found", comment: "Leaderboard: unit after a player's number of finds"))
                        HStack {
                            Button("Play again") { start() }
                                .buttonStyle(.borderedProminent).tint(Game.scavenger.color)
                                .foregroundStyle(IconPalette.navy)
                            Button("Change players") { started = false }.buttonStyle(.bordered)
                        }
                    }
                    .padding()
                }
            } else {
                header
                if let target {
                    ScrollView { board(target).padding() }
                } else {
                    GameLoading(error: error) { Task { await load() } }
                }
            }
        }
        .onChange(of: item) {
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                    await read(ui)
                }
                self.item = nil
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraCapture { image in
                showCamera = false
                if let image { Task { await read(image) } }
            }
            .ignoresSafeArea()
        }
    }

    private var players: [String] { PlayerNames.resolved(names, count: count, first: count == 1
        ? String(localized: "You", comment: "Name of the player on this phone")
        : String(localized: "Player \(1)", comment: "Default name of player number n")) }

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("A word hunt in the real world").font(.system(.title2, design: .serif))
                Text("You'll get an ancestor — Latin *rex*, “king”. Find a word that comes from it on a sign, a menu, a label, a book, and photograph it.")
                PlayersSetup(count: $count, names: $names,
                             how: String(localized: "Everyone hunts for the same ancestor. Found one? Take the phone, pick your name, photograph it. First to \(Self.target) wins."))
                Button { start() } label: {
                    Text("Start").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).tint(Game.scavenger.color).foregroundStyle(IconPalette.navy)
                .accessibilityIdentifier("scavengerStart")
            }
            .padding(20)
        }
    }

    private var header: some View {
        HStack {
            Spacer()
            if count == 1 {
                ScorePill(label: String(localized: "Found", comment: "Score pill: words found so far"), value: "\(scores[0])", color: Game.scavenger.color)
            } else {
                ForEach(0..<count, id: \.self) { p in
                    Text("\(scores[p])").font(.caption.weight(.bold).monospacedDigit())
                        .frame(minWidth: 24).padding(.vertical, 4)
                        .background(PlayerColors.color(p).opacity(0.25), in: Capsule())
                }
            }
        }
        .padding(.horizontal)
    }

    /// With several players: whose find this is, before photographing it.
    private var claim: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Found one? Who are you?").font(.caption).foregroundStyle(.secondary)
            FlowLayout(spacing: 8) {
                ForEach(0..<count, id: \.self) { p in
                    Button { claimant = p } label: {
                        Text(players[p]).font(.callout)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(PlayerColors.color(p).opacity(claimant == p ? 0.45 : 0.12), in: Capsule())
                            .overlay(Capsule().strokeBorder(PlayerColors.color(p).opacity(claimant == p ? 1 : 0.4)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("claim\(p)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func board(_ t: GameRoot) -> some View {
        VStack(spacing: 18) {
            Text("Find, around you, a word that comes from").foregroundStyle(.secondary)
            RootTitle(node: t.root)
            Text("Signs, menus, labels, books — in any language.")
                .font(.caption).foregroundStyle(.secondary)
            if count > 1 && finds.isEmpty { claim }

            HStack(spacing: 12) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button { showCamera = true } label: {
                        Label("Photograph", systemImage: "camera").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Game.scavenger.color).foregroundStyle(IconPalette.navy)
                }
                PhotosPicker(selection: $item, matching: .images) {
                    Label("From photos", systemImage: "photo").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .disabled(busy)

            // the simulator has no camera; and a word in sight may be quicker typed
            HStack {
                TextField("…or type a word you see", text: $typed)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { Task { await check([typed]); typed = "" } }
                    .padding(10)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityIdentifier("scavengerWord")
            }

            if busy { ProgressView("Reading…") }
            if let status {
                Text(status).multilineTextAlignment(.center)
                    .foregroundStyle(finds.isEmpty ? IconPalette.coral : IconPalette.mint)
                    .accessibilityIdentifier("scavengerStatus")
            }
            ForEach(Array(finds.enumerated()), id: \.offset) { _, find in
                VStack(alignment: .leading, spacing: 4) {
                    Text(find.0.text).font(.system(.title3, design: .serif))
                    PathLine(path: find.0.path, node: find.1.node)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Game.scavenger.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            }

            Button(finds.isEmpty ? String(localized: "Skip — another ancestor") : String(localized: "Next ancestor")) {
                Task { await load() }
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("scavengerNext")
            if finds.isEmpty, !t.examples.isEmpty {
                Text("Hint: \(t.examples.prefix(3).joined(separator: ", "))…")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func read(_ ui: UIImage) async {
        guard let cg = ui.cgImage else { return }
        busy = true
        let orientation = ui.cgOrientation
        let recognition = await Task.detached {
            (try? WordExtractor.recognize(in: cg, orientation: orientation)) ?? Recognition()
        }.value
        busy = false
        let words = recognition.words.map(\.text)
        if words.isEmpty {
            status = String(localized: "No words read in that picture.")
            return
        }
        await check(words)
    }

    private func check(_ words: [String]) async {
        let words = words.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let target, !words.isEmpty else { return }
        busy = true
        defer { busy = false }
        do {
            // signs are in any language: let the backend tell
            let result = try await api.check(root: target.root.id, words: words, lang: nil)
            if let hit = result.found.first {
                let first = finds.isEmpty
                withAnimation { finds += result.found.map { ($0, result) } }
                let who = count == 1 ? 0 : claimant
                if first { scores[who] += 1 }
                status = count == 1
                    ? String(localized: "Found! “\(hit.text)” comes from \(target.root.word).")
                    : String(localized: "Found by \(players[who])! “\(hit.text)” comes from \(target.root.word).")
                if count > 1, scores[who] >= Self.target {
                    try? await Task.sleep(for: .seconds(1.5))
                    withAnimation { winner = who }
                }
            } else {
                status = words.count == 1
                    ? String(localized: "“\(words[0])” doesn't come from \(target.root.word). Keep looking.")
                    : String(localized: "None of the \(words.count) words read comes from \(target.root.word). Keep looking.")
            }
        } catch {
            status = String(localized: "Can't reach the server.")
        }
    }

    private func start() {
        scores = Array(repeating: 0, count: count)
        winner = nil
        claimant = 0
        started = true
        Task { await load() }
    }

    private func load() async {
        error = nil
        target = nil
        finds = []
        status = nil
        do {
            // the game's language only shapes the ancestor; finds can be in any language
            target = try await api.gameRoot(lang: GameLanguage.current)
        } catch {
            self.error = String(localized: "Couldn't find an ancestor: \(error.localizedDescription)")
        }
    }
}

/// The system camera, for one photo.
struct CameraCapture: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
