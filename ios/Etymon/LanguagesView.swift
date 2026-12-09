import SwiftUI

/// Settings › Languages: which of the dictionary's languages are on the phone, and how big
/// each is to download. Any can be added or removed; the core can't.
struct LanguagesView: View {
    @State private var packs = LanguagePacks.shared

    var body: some View {
        List {
            Section {
                row(LanguagePacks.core,
                    title: String(localized: "Core", comment: "Settings › Languages: the core pack of ancient languages"),
                    detail: String(localized: """
                        Latin, Greek, Proto-Indo-European \
                        and the other old languages every language goes back to.
                        """),
                    removable: false)
            }
            Section {
                ForEach(WordExtractor.languages.sorted { LanguagePacks.name(of: $0) < LanguagePacks.name(of: $1) },
                        id: \.self) { language in
                    row(LanguagePacks.pack(for: language), title: LanguagePacks.name(of: language))
                }
                row(LanguagePacks.rareEnglish,
                    title: String(localized: "More English", comment: "Settings › Languages: the pack of rarer English words"),
                    detail: String(localized: "Rarer English words, past the common ones."))
            } header: {
                Text("Languages")
            } footer: {
                Text("""
                    Each language is downloaded once and then works offline. A language the \
                    app reads that isn't here yet is offered as it comes up.
                    """)
            }
        }
        .navigationTitle("Languages")
    }

    private func row(_ id: String, title: String, detail: String? = nil,
                     removable: Bool = true) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                if case .failed(let message) = packs.state(of: id) {
                    Text(message).font(.caption).foregroundStyle(.red)
                }
            }
            Spacer()
            control(id, removable: removable)
        }
        .accessibilityIdentifier("pack-\(id)")
    }

    @ViewBuilder
    private func control(_ id: String, removable: Bool) -> some View {
        switch packs.state(of: id) {
        case .downloading(let done):
            ProgressView(value: done).frame(width: 60)
        case .installing:
            ProgressView()
        case .installed:
            if removable {
                Menu {
                    Button("Remove", systemImage: "trash", role: .destructive) {
                        Task { await packs.remove(id) }
                    }
                } label: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                .accessibilityLabel("Downloaded")
            } else {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    .accessibilityLabel("Downloaded")
            }
        case .absent, .failed:
            Button {
                Task { await packs.install(id) }
            } label: {
                Label(size(id), systemImage: "arrow.down.circle")
                    .labelStyle(.titleAndIcon).font(.callout).monospacedDigit()
            }
            .buttonStyle(.borderless)
        }
    }

    private func size(_ id: String) -> String {
        guard let bytes = packs.sizes[id] else {
            return String(localized: "Get", comment: "Button: download a language (size not known yet)")
        }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}

/// The first launch, until the dictionary's core is on the phone: it comes with the app
/// (an essential pack), so this is mostly the few seconds of setting it up.
struct PreparingDictionary: View {
    @State private var packs = LanguagePacks.shared

    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()
            VStack(spacing: 18) {
                Image("LaunchLogo").resizable().frame(width: 160, height: 160)
                switch packs.state(of: LanguagePacks.core) {
                case .failed(let message):
                    Text("The dictionary couldn't be set up").font(.headline)
                    Text(message).font(.footnote).multilineTextAlignment(.center).opacity(0.7)
                    Button("Try again") { Task { await packs.retry() } }
                        .buttonStyle(.borderedProminent)
                case .downloading(let done):
                    Text("Downloading the dictionary…").font(.headline)
                    ProgressView(value: done).frame(width: 200)
                default:
                    Text("Getting the dictionary ready…").font(.headline)
                    ProgressView()
                }
            }
            .foregroundStyle(.white)
            .padding(32)
        }
        .accessibilityIdentifier("preparingDictionary")
    }
}

/// "This looks like Polish: download it?" — shown when the app reads a language that
/// isn't on the phone yet.
struct LanguageOfferBanner: View {
    @State private var packs = LanguagePacks.shared

    var body: some View {
        if let language = packs.offer {
            let name = LanguagePacks.name(of: language)
            HStack(spacing: 12) {
                Image(systemName: "character.book.closed").font(.title3).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("This looks like \(name)").font(.subheadline.weight(.semibold))
                    Text(sizeLine(language)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Not now") { packs.declineOffer() }
                    .buttonStyle(.borderless).font(.callout)
                Button("Download") { packs.acceptOffer() }
                    .buttonStyle(.borderedProminent).font(.callout)
                    .accessibilityIdentifier("downloadLanguage")
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private func sizeLine(_ language: String) -> String {
        guard let bytes = packs.sizes[LanguagePacks.pack(for: language)] else {
            return String(localized: "Download its words to find their roots.")
        }
        let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        return String(localized: "Download its words (\(size)) to find their roots.",
                      comment: "The download size, e.g. 12 MB")
    }
}

/// Languages on their way, or that didn't arrive: so a word that isn't found yet isn't a
/// mystery. Downloading shows how far; a download that doesn't move suggests the network
/// (some Wi-Fi networks block Apple's downloads); a failure offers to try again.
struct PackStatusBanner: View {
    @State private var packs = LanguagePacks.shared
    @State private var dismissed = false

    var body: some View {
        if packs.ready, !dismissed, !packs.failed.isEmpty || !packs.downloading.isEmpty {
            TimelineView(.periodic(from: .now, by: 5)) { timeline in
                content(now: timeline.date)
            }
            .padding(12)
            .background(Color(red: 0.05, green: 0.08, blue: 0.22), in: RoundedRectangle(cornerRadius: 16))
            .nightCard(packs.failed.isEmpty ? IconPalette.sky : IconPalette.coral, tint: 0.14)
            .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
            .environment(\.colorScheme, .dark)
            .padding(.horizontal)
            .transition(.move(edge: .top).combined(with: .opacity))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("packStatus")
        }
    }

    @ViewBuilder private func content(now: Date) -> some View {
        let failed = packs.failed
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: failed.isEmpty ? "arrow.down.circle" : "exclamationmark.triangle")
                .font(.title3)
                .foregroundStyle(failed.isEmpty ? IconPalette.sky : IconPalette.coral)
            VStack(alignment: .leading, spacing: 4) {
                if failed.isEmpty {
                    let names = list(packs.downloading)
                    Text("Downloading \(names)… \(Int(packs.downloadProgress * 100))%")
                        .font(.subheadline.weight(.semibold))
                    ProgressView(value: packs.downloadProgress).tint(IconPalette.sky)
                    Text(stalled(now)
                         ? String(localized: "Not moving? Some Wi-Fi networks block Apple's downloads: try mobile data.")
                         : String(localized: "Words in \(names) are found once it's in.",
                                  comment: "names: one language or a list, e.g. 'Italian and German'"))
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("\(list(failed).capitalizedFirst) didn't download")
                        .font(.subheadline.weight(.semibold))
                    Text(failed.count == 1
                         ? String(localized: """
                             Words in it aren't found until it does. Check the connection: \
                             some Wi-Fi networks block Apple's downloads, so mobile data may work.
                             """, comment: "After 'Italian didn't download': one language")
                         : String(localized: """
                             Words in them aren't found until they do. Check the connection: \
                             some Wi-Fi networks block Apple's downloads, so mobile data may work.
                             """, comment: "After 'Italian and German didn't download': several languages"))
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Try again") { Task { await packs.retryFailed() } }
                        .buttonStyle(.borderedProminent).tint(IconPalette.sky)
                        .foregroundStyle(IconPalette.navy).controlSize(.small)
                        .accessibilityIdentifier("retryPacks")
                }
            }
            Spacer(minLength: 0)
            Button { withAnimation { dismissed = true } } label: {
                Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hide")
        }
    }

    /// No download has moved for 20 seconds.
    private func stalled(_ now: Date) -> Bool {
        packs.downloading.allSatisfy { id in
            guard let start = packs.downloadStarts[id] else { return false }
            if case .downloading(let done) = packs.state(of: id), done > 0.01 { return false }
            return now.timeIntervalSince(start) > 20
        }
    }

    private func list(_ ids: [String]) -> String {
        let names = ids.map(LanguagePacks.title(of:))
        guard names.count > 1 else { return names.first ?? "" }
        let head = names.dropLast().joined(separator: ", ")
        return String(localized: "\(head) and \(names.last!)",
                      comment: "A list of languages: 'Italian, French' and 'German'")
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
