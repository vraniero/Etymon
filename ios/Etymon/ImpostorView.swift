import SwiftUI

/// Impostor: four words, three of one family. Tap the one that only looks the part, then
/// see how the family goes back to its ancestor and where the impostor really comes from.
/// Solo or up to six on one phone: each picks in secret on the same puzzle, then all
/// answers are shown. Points for each right answer, more on a streak.
/// `daily`: the daily puzzle (Daily): solo, five seeded rounds, played once a day.
struct ImpostorView: View {
    static let soloRounds = 10
    static let groupRounds = 5

    enum Phase: Equatable { case setup, handOff(Int), pick(Int), reveal, done }

    @State private var phase = Phase.setup
    @State private var count = 1
    @State private var names: [String] = []
    @State private var puzzle: ImpostorPuzzle?
    @State private var next: ImpostorPuzzle?  // fetched while the answer is read
    @State private var picks: [Int?] = []
    @State private var error: String?
    @State private var round = 1
    @State private var scores: [Int] = []
    @State private var streaks: [Int] = []
    @State private var right = 0  // the first player's right answers
    private let api = APIClient.fromSettings()

    var daily = false
    @State private var record = DailyRecord(day: 0, lang: "en")
    private let store = DailyStore()

    private var rounds: Int { daily ? Daily.rounds : count == 1 ? Self.soloRounds : Self.groupRounds }
    /// Worth a rating: a good daily, half right alone, or any game played together.
    private var wentWell: Bool {
        phase == .done && (daily ? record.score >= 3 : count > 1 || right * 2 >= rounds)
    }
    private var players: [String] { PlayerNames.resolved(names, count: count, first: count == 1
        ? String(localized: "You", comment: "Name of the player on this phone")
        : String(localized: "Player \(1)", comment: "Default name of player number n")) }

    var body: some View {
        VStack(spacing: 0) {
            if phase != .setup { header }
            switch phase {
            case .setup:
                if daily { GameLoading(error: error) { startDaily() } } else { setup }
            case .handOff(let p):
                HandOff(name: players[p], color: PlayerColors.color(p)) { phase = .pick(p) }
            case .pick(let p): puzzleView(picking: p)
            case .reveal: puzzleView(picking: nil)
            case .done: finished
            }
        }
        .animation(.spring(duration: 0.35), value: phase)
        .task { if daily, phase == .setup { startDaily() } }
        .reviewMoment(wentWell)
    }

    private var header: some View {
        HStack {
            if daily { ScorePill(label: String(localized: "Daily", comment: "Score pill: the daily puzzle's number"), value: "#\(record.day)", color: IconPalette.gold) }
            ScorePill(label: String(localized: "Round", comment: "Score pill: round n of m"), value: "\(min(round, rounds))/\(rounds)", color: .white)
            Spacer()
            if daily {
                ScorePill(label: String(localized: "Right", comment: "Score pill: right answers so far"), value: "\(record.score)", color: Game.impostor.color)
            } else if count == 1 {
                if streaks.first ?? 0 > 1 { ScorePill(label: String(localized: "Streak", comment: "Score pill: right answers in a row"), value: "\(streaks[0])", color: IconPalette.gold) }
                ScorePill(label: String(localized: "Score", comment: "Score pill: points so far"), value: "\(scores.first ?? 0)", color: Game.impostor.color)
            } else {
                HStack(spacing: 6) {
                    ForEach(0..<count, id: \.self) { p in
                        Text("\(scores[p])").font(.caption.weight(.bold).monospacedDigit())
                            .frame(minWidth: 24).padding(.vertical, 4)
                            .background(PlayerColors.color(p).opacity(0.25), in: Capsule())
                    }
                }
            }
        }
        .padding(.horizontal).padding(.bottom, 8)
    }

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Spot the impostor").font(.system(.title2, design: .serif))
                Text("Four words: three share an ancestor, one only looks like them — or means the same as one. Tap the one that doesn't belong.")
                PlayersSetup(count: $count, names: $names,
                             how: String(localized: "Each picks in secret on the same four words, passing the phone; then the answer."))
                if let error { Text(error).foregroundStyle(IconPalette.coral) }
                Button {
                    start()
                } label: {
                    Text("Start").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).tint(Game.impostor.color).foregroundStyle(IconPalette.navy)
                .accessibilityIdentifier("impostorStart")
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private func puzzleView(picking p: Int?) -> some View {
        if let puzzle {
            ScrollView { board(puzzle, picking: p).padding() }
        } else {
            GameLoading(error: error) { Task { await load() } }
        }
    }

    private func board(_ z: ImpostorPuzzle, picking p: Int?) -> some View {
        VStack(spacing: 14) {
            Text(prompt(z, picking: p))
                .font(.headline)
                .foregroundStyle(p.map(PlayerColors.color) ?? .white)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("impostorPrompt")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(z.words.enumerated()), id: \.offset) { i, word in
                    Button { answer(i, by: p ?? 0) } label: { tile(word, i, z, revealed: p == nil) }
                        .buttonStyle(.plain)
                        .disabled(p == nil)
                        .accessibilityIdentifier("impostorWord\(i)")
                }
            }

            if p == nil {
                reveal(z).transition(.opacity.combined(with: .move(edge: .bottom)))
                if let card = familyCard(z) { ShareCardButton(card: card, label: "Share this family") }
                Button(round >= rounds ? String(localized: "See scores")
                       : String(localized: "Next", comment: "Button: go to the next round")) { advance() }
                    .buttonStyle(.borderedProminent).tint(Game.impostor.color)
                    .disabled(round < rounds && next == nil && error == nil)
                    .accessibilityIdentifier("impostorNext")
            }
        }
    }

    private func prompt(_ z: ImpostorPuzzle, picking p: Int?) -> String {
        if let p {
            return count == 1 ? String(localized: "Three share an ancestor. Which one doesn't?")
                : String(localized: "\(players[p]): which one doesn't belong?", comment: "Impostor: a player's name")
        }
        let odd = z.words[z.impostor].text
        if count == 1 {
            return picks.first == z.impostor ? String(localized: "Right! “\(odd)” is the impostor.")
                : String(localized: "Not quite — it was “\(odd)”.")
        }
        let right = (0..<count).filter { picks[$0] == z.impostor }.map { players[$0] }
        let list = right.joined(separator: ", ")
        return right.isEmpty ? String(localized: "It was “\(odd)”. Nobody got it!")
            : String(localized: "It was “\(odd)”. Right: \(list)", comment: "Impostor: the odd word, then the names of who got it right")
    }

    private func tile(_ word: GameWord, _ i: Int, _ z: ImpostorPuzzle, revealed: Bool) -> some View {
        let odd = i == z.impostor
        let color: Color = !revealed ? .white : odd ? IconPalette.coral : IconPalette.mint
        let pickers = revealed ? (0..<count).filter { picks[$0] == i } : []
        return VStack(spacing: 4) {
            Text(word.text).font(.system(size: 24, design: .serif)).foregroundStyle(.white)
                .minimumScaleFactor(0.4).lineLimit(1).padding(.horizontal, 8)
            Text(revealed ? (odd ? String(localized: "impostor", comment: "Impostor: label under the odd word")
                                 : String(localized: "family", comment: "Impostor: label under a word of the family"))
                 : word.language)
                .font(.caption).foregroundStyle(color.opacity(0.9))
            if !pickers.isEmpty {
                HStack(spacing: 3) {
                    ForEach(pickers, id: \.self) { p in
                        Circle().fill(PlayerColors.color(p)).frame(width: 9)
                    }
                }
                .accessibilityLabel(String(localized: "Picked by \(pickers.map { players[$0] }.joined(separator: ", "))"))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 86)
        .background(color.opacity(revealed ? 0.16 : 0.06), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16)
            .strokeBorder(color.opacity(pickers.isEmpty ? 0.35 : 1), lineWidth: pickers.isEmpty ? 1 : 2))
    }

    private func reveal(_ z: ImpostorPuzzle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let root = z.node(z.root) {
                HStack { Spacer(); RootTitle(node: root, size: 26); Spacer() }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("The family").font(.caption.weight(.semibold)).foregroundStyle(IconPalette.mint)
                ForEach(Array(z.paths.enumerated()), id: \.offset) { i, path in
                    if i != z.impostor { PathLine(path: path, node: z.node) }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(z.why == "means" ? String(localized: "The impostor means the same, but comes from elsewhere")
                     : String(localized: "The impostor only looks alike"))
                    .font(.caption.weight(.semibold)).foregroundStyle(IconPalette.coral)
                PathLine(path: z.paths[z.impostor], node: z.node)
            }
        }
        .padding(14)
        .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 14))
    }

    /// The three cousins and their root, as a picture to share.
    private func familyCard(_ z: ImpostorPuzzle) -> RootShareCard? {
        guard let root = z.node(z.root) else { return nil }
        let family = z.words.enumerated().filter { $0.offset != z.impostor }
            .map { RootShareCard.Word(text: $0.element.text, language: $0.element.language) }
        return RootShareCard(words: family, root: root)
    }

    private var finished: some View {
        ScrollView {
            if daily { dailyResult.padding() } else {
            VStack(spacing: 14) {
                if count == 1 {
                    Text("\(scores.first ?? 0)").font(.system(size: 64, weight: .bold, design: .serif))
                        .foregroundStyle(Game.impostor.color)
                    Text("points in \(rounds) rounds").foregroundStyle(.secondary)
                } else {
                    Leaderboard(names: players, scores: scores)
                }
                HStack {
                    Button("Play again") { start() }
                        .buttonStyle(.borderedProminent).tint(Game.impostor.color)
                    Button("Change players") { phase = .setup }.buttonStyle(.bordered)
                }
            }
            .padding()
            }
        }
    }

    /// The day's result: the squares, the streak, and the result to share.
    private var dailyResult: some View {
        let streak = store.streak(today: record.day)
        return VStack(spacing: 16) {
            Text("Daily #\(record.day) · \(GameLanguage.name(record.lang))")
                .font(.subheadline).foregroundStyle(.secondary)
            Text("\(record.score)/\(Daily.rounds)").font(.system(size: 64, weight: .bold, design: .serif))
                .foregroundStyle(Game.impostor.color)
                .accessibilityIdentifier("dailyScore")
            HStack(spacing: 8) {
                ForEach(Array(record.results.enumerated()), id: \.offset) { _, ok in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(ok ? IconPalette.mint : IconPalette.coral)
                        .frame(width: 34, height: 34)
                        .overlay(Image(systemName: ok ? "checkmark" : "xmark").font(.headline)
                            .foregroundStyle(IconPalette.navy))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(record.score) of \(Daily.rounds) right")
            if streak > 1 {
                Label("\(streak)-day streak", systemImage: "flame.fill").foregroundStyle(IconPalette.gold)
            }
            let card = DailyShareCard(day: record.day, lang: record.lang, results: record.results, streak: streak)
            ShareCardButton(card: card, message: card.message, title: String(localized: "Etymon Daily #\(record.day)"),
                            label: "Share result", identifier: "dailyShare")
                .font(.headline).frame(maxWidth: .infinity)
                .buttonStyle(.borderedProminent).controlSize(.large)
                .tint(Game.impostor.color).foregroundStyle(IconPalette.navy)
            Text("A new puzzle tomorrow.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    /// Today's puzzle, from where it was left (or its result, if already played).
    private func startDaily() {
        count = 1
        let today = Daily.number()
        record = store.record(day: today, lang: Daily.language)
        scores = [record.score]
        streaks = [0]
        right = record.score
        if record.finished {
            round = rounds
            phase = .done
            return
        }
        round = record.results.count + 1
        puzzle = nil
        next = nil
        newRound()
        Task { await load() }
    }

    /// The daily round's puzzle: its seed, or the next attempt's if that seed has none.
    private func dailyPuzzle(round: Int) async throws -> ImpostorPuzzle {
        var failure: Error?
        for attempt in 0..<4 {
            do {
                return try await api.impostor(lang: record.lang, seed: Daily.seed(
                    day: record.day, lang: record.lang, round: round, attempt: attempt))
            } catch { failure = error }
        }
        throw failure!
    }

    private func start() {
        round = 1
        right = 0
        scores = Array(repeating: 0, count: count)
        streaks = Array(repeating: 0, count: count)
        puzzle = nil
        next = nil
        newRound()
        Task { await load() }
    }

    private func newRound() {
        picks = Array(repeating: nil, count: count)
        phase = count == 1 ? .pick(0) : .handOff(0)
    }

    private func answer(_ i: Int, by p: Int) {
        picks[p] = i
        if p + 1 < count {
            phase = .handOff(p + 1)
            return
        }
        // everyone has picked: score, show
        guard let z = puzzle else { return }
        if picks[0] == z.impostor { right += 1 }
        if daily {
            record.results.append(picks[0] == z.impostor)
            store.save(record)
        }
        for q in 0..<count {
            if picks[q] == z.impostor {
                streaks[q] += 1
                scores[q] += 10 * min(streaks[q], 3)  // 10, 20, then 30 a round on a streak
            } else {
                streaks[q] = 0
            }
        }
        phase = .reveal
        if round < rounds {
            let upcoming = round + 1
            Task {
                next = daily ? try? await dailyPuzzle(round: upcoming)
                    : try? await api.impostor(lang: GameLanguage.current)
            }
        }
    }

    private func advance() {
        if round >= rounds {
            phase = .done
            return
        }
        round += 1
        if let next {
            puzzle = next
            self.next = nil
        } else {
            puzzle = nil
            Task { await load() }
        }
        newRound()
    }

    private func load() async {
        error = nil
        do {
            puzzle = daily ? try await dailyPuzzle(round: round) : try await api.impostor(lang: GameLanguage.current)
        } catch {
            self.error = String(localized: "Couldn't make a puzzle: \(error.localizedDescription)")
        }
    }
}
