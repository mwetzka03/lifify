import AVFoundation
import AudioToolbox
import LififyChallenges
import LififyCore
import Foundation

/// The sound played when a rest ends.
public enum RestChime: Sendable {
    public static let storageKey = "restChimeSoundID"

    /// A selectable system sound.
    public struct Tone: Identifiable, Hashable, Sendable {
        public var id: Int
        public var name: String
        /// The sound's file in the system's UI sounds, played through the audio session.
        public var file: String
    }

    public static let tones: [Tone] = [
        Tone(id: 1005, name: "Alarm", file: "alarm.caf"),
        Tone(id: 1000, name: "New Mail", file: "new-mail.caf"),
        Tone(id: 1001, name: "Mail Sent", file: "mail-sent.caf"),
        Tone(id: 1002, name: "Voicemail", file: "Voicemail.caf"),
        Tone(id: 1003, name: "Received Message", file: "ReceivedMessage.caf"),
        Tone(id: 1004, name: "Sent Message", file: "SentMessage.caf"),
        Tone(id: 1007, name: "SMS 1", file: "sms-received1.caf"),
        Tone(id: 1008, name: "SMS 2", file: "sms-received2.caf"),
        Tone(id: 1009, name: "SMS 3", file: "sms-received3.caf"),
        Tone(id: 1010, name: "SMS 4", file: "sms-received4.caf"),
        Tone(id: 1013, name: "SMS 5", file: "sms-received5.caf"),
        Tone(id: 1014, name: "SMS 6", file: "sms-received6.caf"),
        Tone(id: 1020, name: "Anticipate", file: "Anticipate.caf"),
        Tone(id: 1021, name: "Bloom", file: "Bloom.caf"),
        Tone(id: 1022, name: "Calypso", file: "Calypso.caf"),
        Tone(id: 1023, name: "Choo Choo", file: "Choo_Choo.caf"),
        Tone(id: 1024, name: "Descent", file: "Descent.caf"),
        Tone(id: 1025, name: "Fanfare", file: "Fanfare.caf"),
        Tone(id: 1026, name: "Ladder", file: "Ladder.caf"),
        Tone(id: 1027, name: "Minuet", file: "Minuet.caf"),
        Tone(id: 1028, name: "News Flash", file: "News_Flash.caf"),
        Tone(id: 1029, name: "Noir", file: "Noir.caf"),
        Tone(id: 1030, name: "Sherwood Forest", file: "Sherwood_Forest.caf"),
        Tone(id: 1031, name: "Spell", file: "Spell.caf"),
        Tone(id: 1032, name: "Suspense", file: "Suspense.caf"),
        Tone(id: 1033, name: "Telegraph", file: "Telegraph.caf"),
        Tone(id: 1034, name: "Tiptoes", file: "Tiptoes.caf"),
        Tone(id: 1035, name: "Typewriters", file: "Typewriters.caf"),
        Tone(id: 1036, name: "Update", file: "Update.caf")
    ]

    public static var selectedID: Int {
        let stored = AppDefaults.store.object(forKey: storageKey) as? Int ?? 1005
        return tones.contains { $0.id == stored } ? stored : 1005
    }

    public static var selectedName: String {
        selectedTone.name
    }

    /// Where the system keeps its UI sounds; newer iOS versions moved some into `New`.
    private static let soundFolders = ["/System/Library/Audio/UISounds", "/System/Library/Audio/UISounds/New"]

    /// The selected tone.
    public static var selectedTone: Tone {
        tones.first { $0.id == selectedID } ?? tones[0]
    }

    /// The file of a tone on this device, if the system has it.
    public static func fileURL(of tone: Tone) -> URL? {
        soundFolders
            .map { URL(fileURLWithPath: $0).appendingPathComponent(tone.file) }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Plays the selected sound so it is heard over music and in headphones.
    ///
    /// A system sound plays on the ringer channel: it does not reach Bluetooth headphones while
    /// music plays and stays silent with the mute switch. The player ducks other audio instead,
    /// plays the tone through the current route, and vibrates as before.
    @MainActor
    public static func play() {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        guard let url = fileURL(of: selectedTone), RestChimePlayer.shared.play(url) else {
            AudioServicesPlayAlertSound(SystemSoundID(selectedID))
            return
        }
    }

    /// Plays a sound as a preview.
    public static func preview(_ id: Int) {
        AudioServicesPlayAlertSound(SystemSoundID(id))
    }
}

/// Plays the rest chime with a ducking audio session and hands the volume back afterwards.
@MainActor
final class RestChimePlayer: NSObject, AVAudioPlayerDelegate {
    static let shared = RestChimePlayer()
    private var player: AVAudioPlayer?

    /// Ducks other audio and plays the file once.
    ///
    /// - Parameter url: The sound file.
    /// - Returns: Whether playback started; on false the caller falls back to a system sound.
    func play(_ url: URL) -> Bool {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            self.player = player
            return player.play()
        } catch {
            return false
        }
    }

    /// Ends the session so ducked music returns to its volume.
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.player = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
