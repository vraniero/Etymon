import Foundation
import StoreKit
import SwiftUI

/// When to ask for a rating: after a few good moments (a game won, a good daily puzzle, a
/// scene saved), not in the first days, and at most once per version. iOS itself shows the
/// request at most three times a year, and never in TestFlight or debug builds.
struct ReviewPrompt {
    var defaults: UserDefaults = .standard
    var version: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    var now: Date = .now

    static let momentsNeeded = 3
    static let daysBeforeAsking = 2.0

    private static let momentsKey = "reviewGoodMoments"
    private static let firstUseKey = "reviewFirstUse"
    private static let askedVersionKey = "reviewAskedVersion"

    /// Counts a good moment; true when this is the time to ask (and remembers asking).
    mutating func goodMoment() -> Bool {
        let firstUse = defaults.object(forKey: Self.firstUseKey) as? Date ?? {
            defaults.set(now, forKey: Self.firstUseKey)
            return now
        }()
        // asked already in this version: moments count again from the next one
        guard defaults.string(forKey: Self.askedVersionKey) != version else { return false }
        let moments = defaults.integer(forKey: Self.momentsKey) + 1
        defaults.set(moments, forKey: Self.momentsKey)
        guard moments >= Self.momentsNeeded,
              now.timeIntervalSince(firstUse) >= Self.daysBeforeAsking * 86_400 else { return false }
        defaults.set(version, forKey: Self.askedVersionKey)
        defaults.set(0, forKey: Self.momentsKey)
        return true
    }
}

extension View {
    /// Counts a good moment when `happened` turns true, and asks for a rating (after a
    /// pause, so the moment shows first) when it is time.
    func reviewMoment(_ happened: Bool) -> some View {
        modifier(ReviewMoment(happened: happened))
    }
}

private struct ReviewMoment: ViewModifier {
    let happened: Bool
    @Environment(\.requestReview) private var requestReview

    func body(content: Content) -> some View {
        content.onChange(of: happened) { _, now in
            if now { ReviewPrompt.count(asking: requestReview) }
        }
    }
}

extension ReviewPrompt {
    /// A good moment from code (a scene saved): counts it, asks when it is time.
    @MainActor
    static func count(asking requestReview: RequestReviewAction) {
        guard !ProcessInfo.processInfo.arguments.contains("-memoryStore") else { return }  // UI tests
        var prompt = ReviewPrompt()
        guard prompt.goodMoment() else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            requestReview()
        }
    }
}
