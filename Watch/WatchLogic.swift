import FactumCore
import Foundation

// Pure decisions for the Watch screens, kept free of SwiftUI and WatchKit.

/// What the wrist should feel.
enum WatchHapticCue: Equatable {
    case start, pause, resume, end, countdown, hit
}

/// The parts of a run that can tap the wrist. Comparing two of these never misses a hit, even when
/// several run events arrive at once.
struct WatchRunMoment: Equatable {
    var phase: RunPhase
    var hits: Int
    /// The feat being counted down to, if the last 300 m have begun.
    var countdownFeatID: String?

    init(_ state: RunState) {
        phase = state.phase
        hits = state.hits.count
        if case .soClose(let featID, _) = state.display { countdownFeatID = featID }
    }

    static func cue(from old: WatchRunMoment?, to new: WatchRunMoment?) -> WatchHapticCue? {
        guard let new else { return nil }
        guard let old else { return new.phase == .running ? .start : nil }
        if new.phase == .ended { return old.phase == .ended ? nil : .end }
        // A hit matters more than anything that happens with it.
        if new.hits > old.hits { return .hit }
        if old.phase != new.phase {
            if new.phase == .paused { return .pause }
            if new.phase == .running { return old.phase == .paused ? .resume : .start }
        }
        if let featID = new.countdownFeatID, featID != old.countdownFeatID { return .countdown }
        return nil
    }
}

/// What the Watch asks the iPhone to open, through Handoff.
enum WatchHandoff: Equatable, Identifiable {
    /// The recap of that day, to share it from there.
    case recap(DayStamp)
    /// The paywall: nothing is bought on the Watch.
    case pro

    /// Declared in the iPhone app's `NSUserActivityTypes`.
    static let activityType = "tech.mander.factum.recap"

    var userInfo: [String: String] {
        switch self {
        case .recap(let day): ["type": "day", "day": day.description]
        case .pro: ["type": "pro"]
        }
    }

    var id: String { userInfo.sorted { $0.key < $1.key }.map(\.value).joined(separator: " ") }
}

enum WatchFigures {
    /// How many times round, for the lap rings. 9.5 draws nine rings and half of the tenth.
    static func laps(_ result: FactumCore.ComparisonResult) -> Double {
        guard result.size.millimetres > 0 else { return 0 }
        return Double(result.covered.least.millimetres) / Double(result.size.millimetres)
    }

    /// 0 when the countdown begins, 1 at the feat. The next photo shows through as this grows.
    static func closeness(remainingMetres: Double) -> Double {
        min(1, max(0, 1 - remainingMetres / RunRules.soCloseMetres))
    }

    /// Capitalises the first letter of every sentence: a count word ("five") or a feat name
    /// ("the Golden Gate Bridge") can start one.
    static func sentenceCased(_ text: String, locale: Locale = .current) -> String {
        var result = ""
        var atStart = true
        var afterStop = false
        for character in text {
            if atStart, character.isLetter {
                result += String(character).uppercased(with: locale)
                atStart = false
            } else {
                result.append(character)
                if character.isNumber || character.isLetter { atStart = false }
            }
            // "5.3 km" is not two sentences: a stop only ends one when a space follows.
            if afterStop, character.isWhitespace { atStart = true }
            afterStop = character == "." || character == "?" || character == "!"
        }
        return result
    }
}
