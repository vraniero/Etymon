import SwiftUI

/// How to use Etymon: modes, how to read the overlay, Hold/Collect, the other controls.
/// Opened from the ? button in the toolbar. Keep in step with "Using the app" in README.md.
struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showWhatsNew = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("""
                        Etymon reads the words around you and shows how they are related: \
                        words that descend from a **shared root**, and words that have the \
                        **same meaning** in different languages.
                        """)
                }

                Section {
                    Button { showWhatsNew = true } label: {
                        Label("What's new in \(WhatsNew.version)", systemImage: "sparkles")
                    }
                    .accessibilityIdentifier("helpWhatsNew")
                }

                Section("Modes") {
                    HelpRow(symbol: "arkit",
                            title: String(localized: "AR", comment: "Help: augmented reality camera mode"),
                            text: String(localized: """
                                Point the phone at text: the words are pinned where they are in the \
                                room, their shared roots float above them. Walk around and the network \
                                stays put; words on different signs connect across the space. \
                                Tap a word or a root for its details. Tap a line to see only that branch, \
                                with every ancestor on the way up; Show all (or a tap on empty space) brings \
                                the whole network back.
                                """))
                    HelpRow(symbol: "photo",
                            title: String(localized: "Photo", comment: "Help: mode that reads a picked photo"),
                            text: String(localized: "Pick a picture with text; the network is drawn over it."))
                    HelpRow(symbol: "bubble.left.and.text.bubble.right",
                            title: String(localized: "Talk", comment: "Help: mode that listens to speech"),
                            text: String(localized: """
                                Tap the microphone and talk (or let people around you talk). Each \
                                voice is a speaker with its own colour; every word said appears in a \
                                3D space with its tree of ancestors above it. When two words meet in a \
                                shared root, or mean the same, they connect — with a chime (the \
                                speaker button turns sound off). Several languages can mix.
                                """))
                    HelpRow(symbol: "keyboard",
                            title: String(localized: "Type", comment: "Help: mode to type or paste words"),
                            text: String(localized: """
                                Type or paste words (or tap an example) and press Connect. Each \
                                connection is told as a short story — tap one for every step — \
                                and Tree or Map shows the whole network. Edit changes the words.
                                """))
                }

                Section("Games and every day") {
                    HelpRow(symbol: "calendar",
                            title: String(localized: "Today's puzzle", comment: "Help: the daily game"),
                            text: String(localized: """
                                In Games: five rounds of Impostor, the same for everyone playing in \
                                that language today. Play it once a day to keep your streak, then \
                                share your result.
                                """))
                    HelpRow(symbol: "square.and.arrow.up",
                            title: String(localized: "Share", comment: "Help: the Share button"),
                            text: String(localized: """
                                Tap a connection, or finish an Impostor round, and Share makes a \
                                picture of the words and the root they come from.
                                """))
                    HelpRow(symbol: "rectangle.on.rectangle",
                            title: String(localized: "Root of the day", comment: "Help: the Home Screen widget"),
                            text: String(localized: """
                                Add the Etymon widget to your Home Screen or Lock Screen: an ancient \
                                word and the everyday words that come from it, new every day. Tap it \
                                to see them connect.
                                """))
                }

                Section("Reading the network") {
                    LegendRow(text: "Connected to another word in the scene") {
                        RoundedRectangle(cornerRadius: 5).stroke(Color.yellow, lineWidth: 2.5)
                            .frame(width: 36, height: 20)
                    }
                    LegendRow(text: "Read, but not connected to anything yet") {
                        RoundedRectangle(cornerRadius: 5).stroke(Color.gray, lineWidth: 1)
                            .frame(width: 36, height: 20)
                    }
                    LegendRow(text: """
                              **Shared root**: both words descend from this ancestor, \
                              e.g. notte and night from Proto-Indo-European \\*nókʷts. \
                              Italic with \\* = reconstructed, never written down.
                              """) {
                        Text("*nókʷts").font(.caption.bold()).italic()
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6)
                                .fill(Color(red: 1.0, green: 0.92, blue: 0.62)))
                            .foregroundStyle(.black)
                    }
                    LegendRow(text: "Inside a bubble: the words share the root **and** mean the same.") {
                        Text("= night").font(.caption.weight(.semibold)).foregroundStyle(.green)
                    }
                    LegendRow(text: """
                              **Same word**: two forms of one word, e.g. invitato and \
                              invitare. They share every ancestor, so there is no root to \
                              show: tap for the word's lineage. (Story and Tree in Type.)
                              """) {
                        Text("same word").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    LegendRow(text: """
                              **Same meaning** in different languages, without a shared \
                              root, e.g. Aperta = Open.
                              """) {
                        Text("= open").font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Color.green))
                    }
                }

                Section {
                    HelpRow(symbol: "pause.fill",
                            title: String(localized: "Hold", comment: "Help: camera button that freezes the scene"),
                            text: String(localized: """
                                Shown while the app is collecting. About once a second it reads \
                                the frame and adds new words to the scene, up to the limit in Settings \
                                (20 by default), then updates the network. With more words in view \
                                than that, words still in view keep their place and the largest new \
                                words wait for one to leave the frame. Pan across a street and \
                                words from different signs build up and connect.

                                Tap Hold to freeze the scene: no new words are added and the network \
                                stays as it is.
                                """))
                    HelpRow(symbol: "plus.viewfinder",
                            title: String(localized: "Collect", comment: "Help: camera button that resumes adding words"),
                            text: String(localized: """
                                Shown while the scene is frozen. The collected words are still \
                                tracked: outlines, bubbles and arcs keep following them as you move. \
                                Words that leave the frame fade out and come back when you point at \
                                them again.

                                Tap Collect to start adding new words again.
                                """))
                } header: {
                    Text("Camera: Hold and Collect")
                } footer: {
                    Text("""
                         One button, two modes: the label is the action it will take. Hold is \
                         useful when you have found an interesting set of words and don't want \
                         new text crowding them out.
                         """)
                }

                Section {
                    HelpRow(symbol: "cube.transparent",
                            title: String(localized: "Explore", comment: "Help: button that opens the 3D network"),
                            text: String(localized: """
                                Leave the picture for the word network behind it. The video stops \
                                and the network opens in 3D: the words you saw sit at the bottom, \
                                their ancestors rise above them — the older, the higher.
                                """))
                    HelpRow(symbol: "hand.draw",
                            title: String(localized: "Move around", comment: "Help: gestures in the 3D view"),
                            text: String(localized: """
                                Drag to turn, pinch to zoom, two fingers to move. Press and hold a \
                                word, then drag it to put it somewhere else; its links follow.
                                """))
                    HelpRow(symbol: "arrow.right.circle",
                            title: String(localized: "Jump", comment: "Help: tapping a word in 3D to fly to it"),
                            text: String(localized: """
                                Tap a word: the camera flies to it and the panel shows what it \
                                comes from, what it gave and what means the same. Tap any of those \
                                to jump on.
                                """))
                    HelpRow(symbol: "arrow.up.and.down.and.arrow.left.and.right",
                            title: String(localized: "Expand", comment: "Help: button that adds a word's relatives"),
                            text: String(localized: """
                                Bring in the word's own parents and descendants from the \
                                dictionary, beyond the scene — Latin pater adds German Pater, \
                                English Paternoster, Spanish padrastro… Lineage shows its full \
                                ancestry. Back returns to the camera.
                                """))
                } header: {
                    Text("Explore in 3D")
                } footer: {
                    Text("""
                         Blue: seen in the scene · yellow: ancestors (stronger yellow: shared \
                         roots) · grey: brought in by Expand. Yellow lines: descent · orange: \
                         borrowing · green: same meaning.
                         """)
                }

                Section {
                    HelpRow(symbol: "bookmark",
                            title: String(localized: "Save", comment: "Help: button that saves the scene"),
                            text: String(localized: """
                                Keep the scene you're looking at: its words, the network found for \
                                them, and the picture. Say what it was on — a sign, a menu, a book \
                                (the app suggests a name from the picture) — and, if you allow it, \
                                where you were. The date and time are added.
                                """))
                    HelpRow(symbol: "brain",
                            title: String(localized: "Word Web", comment: "Help: the list of saved scenes"),
                            text: String(localized: """
                                Everything you've saved, as a list or on a map. Open a scene to see \
                                its picture with the network over it, as it was, and rename it or \
                                add a note. Search by word, object or place; swipe to delete.
                                """))
                    HelpRow(symbol: "cube.transparent",
                            title: String(localized: "Explore all", comment: "Help: all saved scenes in 3D"),
                            text: String(localized: """
                                All your saved scenes as one network in 3D. Scenes join where their \
                                words share an ancestor or a meaning — padre on a church, \
                                paternal in a book — and each word shows where and when you saw it.
                                """))
                    HelpRow(symbol: "wifi.slash",
                            title: String(localized: "Offline", comment: "Help: working without a connection"),
                            text: String(localized: """
                                Saved scenes are on your phone and need no server. Each word's \
                                lineage is kept when you save, and words you expanded or looked up \
                                before still work. Only new lookups need the server.
                                """))
                } header: {
                    Text("Your Word Web")
                }

                Section("Other controls") {
                    HelpRow(symbol: "trash",
                            title: String(localized: "Clear", comment: "Help: button that clears the scene"),
                            text: String(localized: "Clear the scene and start fresh."))
                    HelpRow(symbol: "point.3.connected.trianglepath.dotted",
                            title: String(localized: "Graph", comment: "Help: button that shows the network as a diagram"),
                            text: String(localized: "The same network as a diagram (camera and photo)."))
                    HelpRow(symbol: "square.3.layers.3d",
                            title: String(localized: "Both · Roots · Meanings",
                                          comment: "Help: the choice of what the network shows"),
                            text: String(localized: """
                                Choose what the network shows: shared roots (etymology), same \
                                meanings (translations), or both side by side. In Type, under the \
                                sliders button; in camera and photo, in the menu at the bottom \
                                right. The overlay follows the same choice.
                                """))
                    HelpRow(symbol: "map",
                            title: String(localized: "Tree · Map", comment: "Help: the two network views"),
                            text: String(localized: """
                                Show the network as a tree, or on a world map: each word sits where \
                                its language was spoken and arcs run from ancestor to descendant, \
                                so you can follow a word from its homeland to the words you see. \
                                Proto-language homelands are scholarly estimates.
                                """))
                    HelpRow(symbol: "figure.walk",
                            title: String(localized: "Follow", comment: "Help: map button that travels a word's line"),
                            text: String(localized: """
                                On the map, pick a word and travel its line back in time, from \
                                the word you saw to its oldest known root: step with ‹ ›, or press \
                                play. The way travelled is drawn bold, the way ahead faint.
                                """))
                    HelpRow(symbol: "arrow.up.and.down.text.horizontal",
                            title: String(localized: "Show every step", comment: "Help: tree option"),
                            text: String(localized: """
                                In the tree, show every word between yours and the shared \
                                ancestor instead of just the ancestor (Full paths in camera and \
                                photo's graph; under the sliders button in Type).
                                """))
                    HelpRow(symbol: "hand.tap",
                            title: String(localized: "Tap a bubble", comment: "Help row title"),
                            text: String(localized: """
                                How the two words reach their shared ancestor, step by step, and \
                                everything above it, up to the oldest known roots.
                                """))
                    HelpRow(symbol: "hand.point.up.left",
                            title: String(localized: "Tap a word", comment: "Help row title"),
                            text: String(localized: """
                                That word's own lineage. A word made of others goes back through \
                                each of them: football to foot and to ball.
                                """))
                    HelpRow(symbol: "ruler",
                            title: String(localized: "Search depth", comment: "Help: how far back ancestry is searched"),
                            text: String(localized: """
                                How far back each word's ancestry is searched for shared roots \
                                (each link costs about 1, a jump to a reconstructed root 6). \
                                Automatic by default: 16, and deeper, up to 40, for words still \
                                unconnected. The bar above the graph shows it: the shaded part is \
                                how far the search actually got, the orange mark what the deepest \
                                connection needed. − and + there pick a depth by hand, Auto goes \
                                back (in Type, under the sliders button; also in Settings).
                                """))
                    HelpRow(symbol: "gear",
                            title: String(localized: "Settings", comment: "Help: the Settings screen"),
                            text: String(localized: """
                                The languages on this phone (download or remove them), how many \
                                words a scene holds, the steps drawn between words and roots, \
                                and the search depth.
                                """))
                }

                Section {
                    Text("""
                         The status line at the bottom counts the words, shared roots and \
                         same-meaning links, and shows the scene's detected language. \
                         Supported: English, Italian, Spanish, French, German; Russian, Ukrainian, \
                         Belarusian, Bulgarian, Macedonian, Serbo-Croatian; Polish, Czech, \
                         Slovak, Slovene; Romanian, Hungarian, Estonian, Lithuanian, Latvian; Greek. \
                         The camera reads the scripts and accents your iOS version supports \
                         (not yet Greek: type Greek words instead).
                         """)
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Credits") {
                    Credit(title: String(localized: "Etymologies, meanings and word forms",
                                         comment: "Credits: what Wiktionary provides"),
                           text: String(localized: """
                               From Wiktionary, by its contributors, extracted by Wiktextract \
                               (kaikki.org). Etymon's dictionary is built from them and, like \
                               them, is shared under CC BY-SA 4.0.
                               """),
                           links: [("Wiktionary", "https://www.wiktionary.org"),
                                   ("Wiktextract", "https://kaikki.org"),
                                   ("CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/")])
                    Credit(title: String(localized: "Word frequencies", comment: "Credits: source of word frequencies"),
                           text: String(localized: "wordfreq, by Robyn Speer, CC BY-SA 4.0."),
                           links: [("wordfreq", "https://github.com/rspeer/wordfreq")])
                    Credit(title: String(localized: "Where languages were spoken",
                                         comment: "Credits: source of language locations"),
                           text: String(localized: "Glottolog, CC BY 4.0; ISO 639-3 codes by SIL International."),
                           links: [("Glottolog", "https://glottolog.org"),
                                   ("CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/")])
                }
            }
            .navigationTitle("How it works")
            .toolbar { Button("Done") { dismiss() } }
            .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
        }
    }
}

private struct HelpRow: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).frame(width: 24).foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct LegendRow<Sample: View>: View {
    let text: LocalizedStringKey
    @ViewBuilder let sample: Sample

    init(text: LocalizedStringKey, @ViewBuilder sample: () -> Sample) {
        self.text = text
        self.sample = sample()
    }

    var body: some View {
        HStack(spacing: 12) {
            sample.frame(width: 72)
            Text(text).font(.subheadline)
        }
        .padding(.vertical, 2)
    }
}

/// A source the app's data comes from, with its licence.
private struct Credit: View {
    let title: String
    let text: String
    let links: [(String, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(text).font(.footnote).foregroundStyle(.secondary)
            HStack(spacing: 14) {
                ForEach(links, id: \.1) { name, url in
                    if let url = URL(string: url) { Link(name, destination: url).font(.footnote) }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
