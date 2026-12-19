import AVFAudio
import Foundation
import Observation

struct OfflineTrack: Codable, Identifiable, Hashable {
    let id: UUID
    var title: String
    var fileName: String
    var importedAt: Date
}

@MainActor
@Observable
final class OfflineAudioLibrary {
    private(set) var tracks: [OfflineTrack] = []
    private(set) var playingTrackID: UUID?
    private(set) var isPlaying = false
    private(set) var lastError: String?

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var playerDelegate: AudioPlayerDelegateBridge?
    @ObservationIgnored private var playbackRevision = UUID()
    private let folderURL: URL
    private let manifestURL: URL

    init(fileManager: FileManager = .default, directory: URL? = nil) {
        let base = directory ?? (fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory).appendingPathComponent("QuietFeed", isDirectory: true)
        folderURL = base.appendingPathComponent("Offline Audio", isDirectory: true)
        manifestURL = folderURL.appendingPathComponent("library.json")
        if let data = try? Data(contentsOf: manifestURL),
           let saved = try? JSONDecoder().decode([OfflineTrack].self, from: data) {
            tracks = saved.filter { fileManager.fileExists(atPath: folderURL.appendingPathComponent($0.fileName).path) }
        }
    }

    func importAudio(from sourceURL: URL) {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }

        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let id = UUID()
            let ext = sourceURL.pathExtension.isEmpty ? "audio" : sourceURL.pathExtension.lowercased()
            let fileName = "\(id.uuidString).\(ext)"
            let destination = folderURL.appendingPathComponent(fileName)
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            tracks.append(OfflineTrack(
                id: id,
                title: sourceURL.deletingPathExtension().lastPathComponent,
                fileName: fileName,
                importedAt: .now
            ))
            persist()
            lastError = nil
        } catch {
            lastError = "The audio file could not be imported."
        }
    }

    func togglePlayback(of track: OfflineTrack) {
        if playingTrackID == track.id {
            _ = setPlayback(!isPlaying, trackID: track.id)
        } else {
            _ = playTrack(id: track.id)
        }
    }

    /// Selection is idempotent, including repeated CarPlay row taps.
    @discardableResult
    func playTrack(id: UUID) -> Bool {
        guard let track = tracks.first(where: { $0.id == id }) else { return false }
        if playingTrackID == id { return setPlayback(true, trackID: id) }
        stopPlayback()
        do {
            #if canImport(AVFAudio) && !os(macOS)
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            let newPlayer = try AVAudioPlayer(contentsOf: folderURL.appendingPathComponent(track.fileName))
            let revision = playbackRevision
            let bridge = AudioPlayerDelegateBridge { [weak self] in
                guard let self, self.playbackRevision == revision else { return }
                self.stopPlayback()
            }
            newPlayer.delegate = bridge
            newPlayer.prepareToPlay()
            guard newPlayer.play() else {
                lastError = "This audio format could not be played."
                return false
            }
            player = newPlayer
            playerDelegate = bridge
            playingTrackID = track.id
            isPlaying = true
            lastError = nil
            return true
        } catch {
            lastError = "This audio format could not be played."
            return false
        }
    }

    @discardableResult
    func setPlayback(_ shouldPlay: Bool, trackID: UUID) -> Bool {
        guard playingTrackID == trackID, let player else { return false }
        if shouldPlay {
            #if canImport(AVFAudio) && !os(macOS)
            do { try AVAudioSession.sharedInstance().setActive(true) }
            catch { isPlaying = player.isPlaying; return false }
            #endif
            isPlaying = player.isPlaying || player.play()
        } else {
            player.pause()
            isPlaying = false
        }
        return isPlaying == shouldPlay
    }

    var playbackPosition: TimeInterval { player?.currentTime ?? 0 }
    var playbackDuration: TimeInterval { player?.duration ?? 0 }

    func stopPlayback(ifTrackID expectedID: UUID? = nil) {
        if let expectedID, playingTrackID != expectedID { return }
        playbackRevision = UUID()
        player?.stop()
        player = nil
        playerDelegate = nil
        playingTrackID = nil
        isPlaying = false
    }

    func remove(_ track: OfflineTrack) {
        if playingTrackID == track.id {
            stopPlayback(ifTrackID: track.id)
        }
        try? FileManager.default.removeItem(at: folderURL.appendingPathComponent(track.fileName))
        tracks.removeAll { $0.id == track.id }
        persist()
    }

    func reset() {
        stopPlayback()
        try? FileManager.default.removeItem(at: folderURL)
        tracks = []
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            try JSONEncoder().encode(tracks).write(to: manifestURL, options: .atomic)
        } catch {
            assertionFailure("Unable to persist offline audio library: \(error)")
        }
    }
}

private final class AudioPlayerDelegateBridge: NSObject, AVAudioPlayerDelegate, @unchecked Sendable {
    private let onFinish: @MainActor () -> Void

    init(onFinish: @escaping @MainActor () -> Void) {
        self.onFinish = onFinish
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            onFinish()
        }
    }
}
