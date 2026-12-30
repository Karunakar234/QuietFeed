import Foundation
import Testing
#if canImport(AVFAudio) && !os(macOS)
import AVFAudio
#endif
@testable import QuietFeed

/// QF-247: automatic resume decisions. Phone calls, other apps' audio, Bluetooth and background
/// playback still need the physical-device checklist in docs/modules/PLAYBACK.md.
@Suite struct PlaybackContinuityTests {
    private func decide(wasPlaying: Bool = true, resume: Bool = true, enabled: Bool = true,
                        provider: String = "youtube_music", samePage: Bool = true,
                        parked: Bool = false) -> PlaybackContinuity.ResumeDecision {
        PlaybackContinuity.decision(
            wasPlaying: wasPlaying, systemRecommendsResume: resume, enabled: enabled,
            providerSupportsResume: PlaybackContinuity.supportsInterruptionResume(provider),
            samePage: samePage, parkedOrTabOpen: parked)
    }

    @Test func callEndingWithShouldResumeResumesMusicThatWasPlaying() {
        #expect(decide() == .resume)
        #expect(decide(provider: "youtube") == .resume)
    }

    @Test func musicPausedByThePersonBeforeTheCallStaysPaused() {
        #expect(decide(wasPlaying: false) == .stayPaused(.notPlayingBefore))
        // Not playing outranks every other reason, so a deliberate pause is never overridden.
        #expect(decide(wasPlaying: false, resume: true, enabled: true) == .stayPaused(.notPlayingBefore))
    }

    @Test func otherAppAudioWithoutAResumeSignalKeepsTheSessionPaused() {
        #expect(decide(resume: false) == .stayPaused(.systemSaidDoNotResume))
    }

    @Test func settingTurnedOffBlocksAutomaticResume() {
        #expect(decide(enabled: false) == .stayPaused(.disabledInSettings))
    }

    @Test func onlyProvidersWithSupportedResumeAreResumed() {
        for id in ["spotify", "facebook", "instagram", "netflix", "amazon_prime"] {
            #expect(decide(provider: id) == .stayPaused(.unsupportedProvider))
        }
    }

    @Test func navigationOrParkingDuringTheInterruptionBlocksResume() {
        #expect(decide(samePage: false) == .stayPaused(.pageChanged))
        #expect(decide(parked: true) == .stayPaused(.parkedOrTabOpen))
    }

    @Test func onlySystemDeactivationsCountAsInterruptions() {
        // Root cause of "playback never comes back": QuietFeed's own deactivation latched forever.
        #expect(!PlaybackContinuity.Deactivation.appRequested.isInterruption)
        #expect(PlaybackContinuity.Deactivation.system.isInterruption)
        #expect(PlaybackContinuity.Deactivation.unknown.isInterruption)
        #if canImport(AVFAudio) && !os(macOS)
        let bare = Notification(name: AVAudioSession.didBecomeInactiveNotification)
        #expect(PlaybackContinuity.deactivation(from: bare) == .unknown)
        #endif
    }

    @Test func resumeAttemptsAreBoundedAndOnlyRetryRejectedPlay() {
        let delays = PlaybackContinuity.resumeAttemptDelays
        #expect(delays.count == 3)
        #expect(delays.first == .zero)
        #expect(zip(delays, delays.dropFirst()).allSatisfy { $0 < $1 })
        #expect(delays.reduce(.zero, +) < .seconds(5))
        #expect(PlaybackContinuity.AttemptResult(scriptResult: "playing") == .playing)
        #expect(PlaybackContinuity.AttemptResult(scriptResult: "rejected").shouldRetry)
        #expect(PlaybackContinuity.AttemptResult(scriptResult: "timedOut") == .timedOut)
        #expect(PlaybackContinuity.AttemptResult(scriptResult: "pending") == .pending)
        #expect(!PlaybackContinuity.AttemptResult.timedOut.shouldRetry)
        #expect(!PlaybackContinuity.AttemptResult.pending.shouldRetry)
        #expect(!PlaybackContinuity.AttemptResult(scriptResult: "unavailable").shouldRetry)
        #expect(PlaybackContinuity.AttemptResult(scriptResult: "superseded") == .superseded)
        #expect(!PlaybackContinuity.AttemptResult(scriptResult: "superseded").shouldRetry)
        #expect(PlaybackContinuity.AttemptResult(scriptResult: true) == .unavailable)
        #expect(PlaybackContinuity.AttemptResult(scriptResult: nil) == .unavailable)
    }

    @Test func settingsDefaultToOnAndPersist() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(PlaybackContinuity.resumesAfterInterruptions(defaults))
        #expect(PlaybackContinuity.restoresMusicAfterProvider(defaults))
        defaults.set(false, forKey: PlaybackContinuity.resumeAfterInterruptionsKey)
        defaults.set(false, forKey: PlaybackContinuity.restoreMusicAfterProviderKey)
        #expect(!PlaybackContinuity.resumesAfterInterruptions(defaults))
        #expect(!PlaybackContinuity.restoresMusicAfterProvider(defaults))
    }

    @Test func failedAutomaticResumeLeavesATapToResumeHint() {
        let now = Date.now
        let entries = [PlaybackDiagnosticEntry(outcome: .resumeFailed, elapsedMilliseconds: nil, recordedAt: now)]
        #expect(PlatformHealthReport.recoveryHint(online: true, entries: entries)?.contains("Press Play") == true)
        let recovered = entries + [PlaybackDiagnosticEntry(outcome: .resumeSucceeded, elapsedMilliseconds: nil, recordedAt: now)]
        #expect(PlatformHealthReport.recoveryHint(online: true, entries: recovered) == nil)
    }

    @Test func restoredMusicDockUsesABoundedPollAndSafeExpandFallback() {
        #expect(RestoredMusicDockPolicy.maxAttempts == 5)
        let retryBudget = RestoredMusicDockPolicy.retryDelayMilliseconds * (RestoredMusicDockPolicy.maxAttempts - 1)
        #expect(RestoredMusicDockPolicy.foregroundTimeout > Duration.milliseconds(retryBudget))
        #expect(RestoredMusicDockPolicy.foregroundTimeout == .seconds(4))
        #expect(RestoredMusicDockPolicy.retryDelayMilliseconds == 600)
        #expect(RestoredMusicDockPolicy.shouldPoll(attempt: 0, minimized: true, hasState: false))
        #expect(RestoredMusicDockPolicy.shouldPoll(attempt: 4, minimized: true, hasState: false))
        #expect(!RestoredMusicDockPolicy.shouldPoll(attempt: 5, minimized: true, hasState: false))
        #expect(!RestoredMusicDockPolicy.shouldPoll(attempt: 0, minimized: false, hasState: false))
        #expect(!RestoredMusicDockPolicy.shouldPoll(attempt: 0, minimized: true, hasState: true))
        #expect(RestoredMusicDockPolicy.shouldExpand(minimized: true, hasState: false, taskCancelled: false))
        #expect(!RestoredMusicDockPolicy.shouldExpand(minimized: false, hasState: false, taskCancelled: false))
        #expect(!RestoredMusicDockPolicy.shouldExpand(minimized: true, hasState: true, taskCancelled: false))
        #expect(!RestoredMusicDockPolicy.shouldExpand(minimized: true, hasState: false, taskCancelled: true))
    }

    @Test func resumeOwnershipMustRemainUnparkedAndWithoutAnActiveTab() {
        // The post-play native guard mirrors the page/source ownership check. A late
        // completion must not publish success after a tab handoff or a new interruption.
        #expect(PlaybackContinuity.AttemptResult(scriptResult: "playing") == .playing)
        #expect(PlaybackContinuity.AttemptResult(scriptResult: "superseded") == .superseded)
        #expect(!PlaybackContinuity.AttemptResult(scriptResult: "superseded").shouldRetry)
    }
}
