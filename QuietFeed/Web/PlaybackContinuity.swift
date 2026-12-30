import Foundation
#if canImport(AVFAudio) && !os(macOS)
import AVFAudio
#endif

/// Pure decisions behind automatic playback continuity (QF-247). `WebModel` and `PlayerSession`
/// own the actual media and sessions; this type only decides, so every rule is unit-testable.
///
/// Public APIs only: AVAudioSession deactivation/resumption notifications and HTMLMediaElement
/// play(). No private call state, silent audio, polling, or background execution is used.
enum PlaybackContinuity {
    /// Settings keys. Both default to on, like Apple Music.
    static let resumeAfterInterruptionsKey = "playbackContinuity.resumeAfterInterruptions"
    static let restoreMusicAfterProviderKey = "playbackContinuity.restoreMusicAfterProvider"

    static func resumesAfterInterruptions(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: resumeAfterInterruptionsKey) as? Bool ?? true
    }

    static func restoresMusicAfterProvider(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: restoreMusicAfterProviderKey) as? Bool ?? true
    }

    /// Who ended the audio session's activity.
    enum Deactivation: Equatable {
        /// QuietFeed itself deactivated the session (voice search finishing, offline audio stopping).
        /// iOS sends no resumption recommendation afterwards, so it must never latch an interruption.
        case appRequested
        /// A call, Siri, an alarm or another app's exclusive audio took the session.
        case system
        /// No context was supplied; treated as a system interruption, as before iOS 27.
        case unknown

        var isInterruption: Bool { self != .appRequested }
    }

    #if canImport(AVFAudio) && !os(macOS)
    static func deactivation(from notification: Notification) -> Deactivation {
        guard let context = notification.userInfo?[AVAudioSession.deactivationContextKey]
                as? AVAudioSession.DeactivationContext else { return .unknown }
        switch context.source {
        case .app: return .appRequested
        case .system: return .system
        @unknown default: return .unknown
        }
    }
    #endif

    /// Why an interruption ended without resuming. Recorded in diagnostics; never shown as an error.
    enum BlockReason: String, Equatable, Sendable {
        case notPlayingBefore = "was not playing"
        case systemSaidDoNotResume = "system recommended not resuming"
        case disabledInSettings = "turned off in Settings"
        case unsupportedProvider = "provider has no supported resume"
        case pageChanged = "page or media changed"
        case parkedOrTabOpen = "page parked or tab open"
    }

    enum ResumeDecision: Equatable {
        case resume
        case stayPaused(BlockReason)
    }

    /// Whether an ended interruption may resume the media that was playing when it began.
    /// The order matters: an earlier reason is the more fundamental one for diagnostics.
    static func decision(
        wasPlaying: Bool,
        systemRecommendsResume: Bool,
        enabled: Bool,
        providerSupportsResume: Bool,
        samePage: Bool,
        parkedOrTabOpen: Bool
    ) -> ResumeDecision {
        guard wasPlaying else { return .stayPaused(.notPlayingBefore) }
        guard systemRecommendsResume else { return .stayPaused(.systemSaidDoNotResume) }
        guard enabled else { return .stayPaused(.disabledInSettings) }
        guard providerSupportsResume else { return .stayPaused(.unsupportedProvider) }
        guard !parkedOrTabOpen else { return .stayPaused(.parkedOrTabOpen) }
        guard samePage else { return .stayPaused(.pageChanged) }
        return .resume
    }

    /// Providers whose page player QuietFeed may resume after an interruption.
    static func supportsInterruptionResume(_ platformID: String) -> Bool {
        platformID == "youtube" || platformID == "youtube_music"
    }

    /// Bounded resume attempts. iOS can still be handing audio back from a call when the
    /// resumption notification arrives, so an immediate play() may be rejected once.
    static let resumeAttemptDelays: [Duration] = [.zero, .milliseconds(700), .milliseconds(1_800)]

    /// What one page-side resume attempt reported.
    enum AttemptResult: String, Equatable, Sendable {
        /// Exactly one eligible player is now playing.
        case playing
        /// play() was rejected or the element is not ready yet; worth one more bounded try.
        case rejected
        /// The request is unresolved and the same player still reports paused.
        case timedOut
        /// The request is unresolved but the player left paused. Wait for provider events.
        case pending
        /// Zero or several eligible players, or the resource ended/errored: never guess.
        case unavailable
        /// Ownership changed while play() was pending. Stop without publishing a
        /// failure or paused state against the replacement player.
        case superseded

        init(scriptResult: Any?) {
            self = (scriptResult as? String).flatMap(AttemptResult.init(rawValue:)) ?? .unavailable
        }

        var shouldRetry: Bool { self == .rejected }
    }
}

/// The bounded handoff policy used when a restored music page is already minimized.
/// Keeping the retry budget here makes the restore contract deterministic and testable instead
/// of leaving timing and fallback rules embedded in the view.
enum RestoredMusicDockPolicy {
    static let foregroundTimeout: Duration = .seconds(4)
    static let maxAttempts = 5
    static let retryDelayMilliseconds = 600

    static func shouldPoll(attempt: Int, minimized: Bool, hasState: Bool) -> Bool {
        minimized && !hasState && attempt < maxAttempts
    }

    static func shouldExpand(minimized: Bool, hasState: Bool, taskCancelled: Bool) -> Bool {
        !taskCancelled && minimized && !hasState
    }
}
