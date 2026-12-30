import AVFoundation
import AudioToolbox
import Foundation
import LififyCore

/// Plays the end of a rest as a sound, with no notification.
///
/// During a training the app holds an audio session with a silent loop, so iOS keeps it running with
/// the screen locked or another app open (the `audio` background mode). The tone of the rest is
/// started by the audio hardware at the exact time (`AVAudioPlayer.play(atTime:)`) and plays over the
/// mute switch, over Bluetooth, and over music, which is ducked only for the moment of the tone.
///
/// Calls: ``begin()`` when the training starts, ``schedule(endsAt:)`` when a rest starts,
/// ``cancelScheduled()`` when a rest is undone or cleared, ``end()`` when the training ends or is left.
/// ``schedule(endsAt:)`` owns the chime of a rest completely, also in the open app; without a running
/// session it falls back to the old in-app chime, so a rest never rings twice.
@MainActor
public enum RestAudio {
    /// Whether the audio session is held and the silent loop runs.
    public static var isActive: Bool { RestAudioSession.shared.isActive }

    /// Holds the audio session for a training: category playback that mixes with other audio, plus
    /// a silent loop. Safe to call again; it restarts a stopped loop.
    public static func begin() {
        RestAudioSession.shared.begin()
    }

    /// Releases the audio session so other audio returns to normal.
    public static func end() {
        RestAudioSession.shared.end()
    }

    /// Plans the tone for the end of a rest, replacing an earlier one.
    ///
    /// - Parameter end: When the rest ends.
    public static func schedule(endsAt end: Date) {
        RestAudioSession.shared.schedule(endsAt: end)
    }

    /// Drops the planned tone of a rest that was undone or cleared.
    public static func cancelScheduled() {
        RestAudioSession.shared.cancelScheduled()
    }
}

/// The state behind ``RestAudio``: the session, the silent loop, the planned tone, and the
/// reactions to interruptions.
@MainActor
final class RestAudioSession: NSObject, AVAudioPlayerDelegate {
    static let shared = RestAudioSession()

    private(set) var isActive = false
    private var silentPlayer: AVAudioPlayer?
    private var tonePlayer: AVAudioPlayer?
    private var scheduled: Task<Void, Never>?
    private var isDucking = false
    private var observers: [NSObjectProtocol] = []

    // MARK: Session

    /// Starts the session and the silent loop, and listens for interruptions.
    func begin() {
        isActive = true
        observeSession()
        startLoop()
    }

    /// Stops everything and gives the audio back.
    func end() {
        cancelScheduled()
        isActive = false
        isDucking = false
        for token in observers { NotificationCenter.default.removeObserver(token) }
        observers = []
        silentPlayer?.stop()
        silentPlayer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Activates the mixing session and plays the silent loop; on failure the app simply is not kept
    /// running and the rest chime falls back to the open app.
    private func startLoop() {
        guard isActive else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            if silentPlayer == nil {
                let player = try AVAudioPlayer(data: RestAudioTiming.silentWAV())
                player.numberOfLoops = -1
                silentPlayer = player
            }
            if silentPlayer?.isPlaying != true { silentPlayer?.play() }
        } catch {
            silentPlayer = nil
        }
    }

    /// Restarts the loop after a phone call or Siri, and rebuilds it after the media services reset.
    private func observeSession() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor in
                guard let raw, AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
                self?.startLoop()
            }
        })
        observers.append(center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.silentPlayer = nil
                self?.tonePlayer = nil
                self?.startLoop()
            }
        })
    }

    // MARK: Tone

    /// Plans the tone: wakes shortly before the end to duck other audio, then lets the hardware
    /// start the tone at the exact time.
    func schedule(endsAt end: Date) {
        cancelScheduled()
        guard let plan = RestAudioTiming.plan(endsAt: end) else { return }
        if isActive, silentPlayer?.isPlaying != true { startLoop() }
        tonePlayer = makeTonePlayer()
        scheduled = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(plan.duckAfter * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await self?.sound(end: end)
        }
    }

    /// Drops the planned tone and returns the session to mixing.
    func cancelScheduled() {
        scheduled?.cancel()
        scheduled = nil
        tonePlayer?.stop()
        tonePlayer = nil
        restoreMixing()
    }

    /// Sounds the tone at `end`; without a working session, with the in-app chime.
    private func sound(end: Date) async {
        guard !RestAudioTiming.isTooLate(end: end) else { return }
        let remaining = max(end.timeIntervalSinceNow, 0)
        guard isActive, silentPlayer?.isPlaying == true, let player = tonePlayer ?? makeTonePlayer(), duck() else {
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            if !Task.isCancelled, !RestAudioTiming.isTooLate(end: end) { RestChime.play() }
            return
        }
        player.delegate = self
        tonePlayer = player
        _ = player.play(atTime: player.deviceCurrentTime + max(remaining, 0.02))
        try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
        if !Task.isCancelled { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
    }

    /// Prepares the chosen tone so it can start without delay.
    private func makeTonePlayer() -> AVAudioPlayer? {
        guard let url = RestChime.fileURL(of: RestChime.selectedTone),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.prepareToPlay()
        return player
    }

    /// Switches the session to ducking other audio, only for the moment of the tone.
    private func duck() -> Bool {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            isDucking = true
            return true
        } catch {
            return false
        }
    }

    /// Back to mixing, so music returns to full volume while the loop keeps the app running.
    private func restoreMixing() {
        guard isActive, isDucking else { return }
        isDucking = false
        startLoop()
    }

    /// After the tone: stop ducking.
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.tonePlayer = nil
            self.restoreMixing()
        }
    }
}
