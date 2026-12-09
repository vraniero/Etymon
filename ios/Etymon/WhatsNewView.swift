import SwiftUI

/// What changed in this version: shown once, on the first launch after an update (not on a
/// fresh install), and from Help at any time. Keep in step with `whatsNew` in
/// docs/app-store/localized.json.
enum WhatsNew {
    /// The version the card describes; patch releases don't bring it back.
    static let version = "1.1"
    static let seenKey = "whatsNewSeen"
    /// Decided on first use, at launch; cleared by the root view once it has shown the card.
    @MainActor static var pendingAtLaunch = shouldShowAtLaunch()

    struct Item: Identifiable {
        let symbol: String
        let color: Color
        let title: String
        let text: String
        var id: String { symbol }
    }

    static var items: [Item] {
        [
            Item(symbol: "globe", color: IconPalette.sky,
                 title: String(localized: "Your language, and Greek", comment: "What's new: localisation and Greek"),
                 text: String(localized: "Etymon now speaks Italian, Spanish, French and German, and connects Greek words too: 21 languages.")),
            Item(symbol: "calendar", color: IconPalette.gold,
                 title: String(localized: "Today's puzzle", comment: "What's new: the daily game"),
                 text: String(localized: "Five rounds of Impostor a day, the same for everyone, with a streak to keep.")),
            Item(symbol: "apps.iphone", color: IconPalette.mint,
                 title: String(localized: "Root of the day", comment: "What's new: the widget"),
                 text: String(localized: "A widget for your Home Screen and Lock Screen.")),
            Item(symbol: "square.and.arrow.up", color: IconPalette.coral,
                 title: String(localized: "Share cards", comment: "What's new: share images"),
                 text: String(localized: "A picture of your words and the root they come from, ready to send.")),
            Item(symbol: "brain", color: IconPalette.violet,
                 title: String(localized: "Word Web", comment: "What's new: My network renamed"),
                 text: String(localized: "My network is now Word Web: everything you saved, as a list, on a map, or as one web.")),
            Item(symbol: "sparkles", color: IconPalette.lavender,
                 title: String(localized: "A brighter Etymon", comment: "What's new: redesign"),
                 text: String(localized: "A new home screen, examples to tap in Type, a sign to try in Photo, and clear news when a language is still downloading.")),
        ]
    }

    /// Whether to show the card on this launch; records that it has been shown. A fresh
    /// install has no saved-scenes store yet, so it only notes the version.
    static func shouldShowAtLaunch(defaults: UserDefaults = .standard) -> Bool {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-whatsNew") { return true }
        if arguments.contains("-memoryStore") { return false }
        guard defaults.string(forKey: seenKey) != version else { return false }
        defaults.set(version, forKey: seenKey)
        // SwiftData keeps the store in the app group's container when the app has one (it
        // has, for the language packs and the widget), else in the app's own
        let roots = [FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: RootOfTheDay.group)?
                        .appending(path: "Library/Application Support"),
                     URL.applicationSupportDirectory].compactMap { $0 }
        return roots.contains {
            FileManager.default.fileExists(atPath: $0.appending(path: "default.store").path(percentEncoded: false))
        }
    }
}

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var appeared = false

    var body: some View {
        ZStack {
            NightSky(glow: UnitPoint(x: 0.5, y: 0.1))
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("What's new")
                            .font(.system(size: 34, weight: .regular, design: .serif))
                            .foregroundStyle(.white)
                            .shadow(color: IconPalette.gold.opacity(0.5), radius: 14)
                        Text("in Etymon \(WhatsNew.version)")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .padding(.top, 36).padding(.bottom, 8)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)

                    ForEach(Array(WhatsNew.items.enumerated()), id: \.element.id) { index, item in
                        row(item)
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 14)
                            .animation(.spring(duration: 0.6).delay(0.08 * Double(index)), value: appeared)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 110)
            }
            .scrollIndicators(.hidden)
        }
        .overlay(alignment: .bottom) {
            Button("Continue") { dismiss() }
                .buttonStyle(GlowButtonStyle(color: IconPalette.gold))
                .padding(.bottom, 24)
                .accessibilityIdentifier("whatsNewContinue")
        }
        .environment(\.colorScheme, .dark)
        .onAppear { appeared = true }
    }

    private func row(_ item: WhatsNew.Item) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: item.symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(item.color)
                .frame(width: 44, height: 44)
                .background(Circle().fill(item.color.opacity(0.16)))
                .overlay(Circle().stroke(item.color.opacity(0.8), lineWidth: 1.5))
                .shadow(color: item.color.opacity(0.5), radius: 8)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.headline).foregroundStyle(.white)
                Text(item.text).font(.subheadline).foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .nightCard(item.color)
        .accessibilityElement(children: .combine)
    }
}
