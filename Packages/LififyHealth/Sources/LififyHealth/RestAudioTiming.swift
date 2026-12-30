import Foundation

/// The pure decisions behind the rest sound: when to wake up, when the tone starts, and the silent
/// sound that keeps the app running.
public enum RestAudioTiming {
    /// How long before the end the audio session switches to ducking, so other audio is already
    /// quieter when the tone starts.
    public static let duckLead: TimeInterval = 0.5
    /// How late the tone may still start; later, the rest is long over and a chime would only confuse.
    public static let lateGrace: TimeInterval = 3

    /// When the sound of one rest is handled, in seconds from now.
    public struct Plan: Equatable, Sendable {
        /// The wait until the audio session switches to ducking.
        public let duckAfter: TimeInterval
        /// The wait until the tone sounds.
        public let toneAfter: TimeInterval

        public init(duckAfter: TimeInterval, toneAfter: TimeInterval) {
            self.duckAfter = duckAfter
            self.toneAfter = toneAfter
        }
    }

    /// Plans the sound of a rest.
    ///
    /// - Parameters:
    ///   - end: When the rest ends.
    ///   - now: The current time.
    /// - Returns: The waits, or `nil` when the rest is already over.
    public static func plan(endsAt end: Date, now: Date = .now) -> Plan? {
        let delay = end.timeIntervalSince(now)
        guard delay > 0 else { return nil }
        return Plan(duckAfter: max(0, delay - duckLead), toneAfter: delay)
    }

    /// Whether a tone for `end` would come too late to be useful at `now`.
    public static func isTooLate(end: Date, now: Date = .now) -> Bool {
        now.timeIntervalSince(end) > lateGrace
    }

    /// A WAV file of silence: 16-bit mono PCM, played in a loop to keep the audio session running.
    ///
    /// - Parameters:
    ///   - seconds: The length of the loop.
    ///   - sampleRate: Samples per second; a low rate keeps the buffer small.
    /// - Returns: The file's bytes.
    public static func silentWAV(seconds: Int = 1, sampleRate: Int = 8_000) -> Data {
        let dataSize = max(1, seconds) * sampleRate * 2
        var data = Data()
        data.append(contentsOf: Array("RIFF".utf8))
        data.append(littleEndian: UInt32(36 + dataSize))
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        data.append(littleEndian: UInt32(16))
        data.append(littleEndian: UInt16(1))
        data.append(littleEndian: UInt16(1))
        data.append(littleEndian: UInt32(sampleRate))
        data.append(littleEndian: UInt32(sampleRate * 2))
        data.append(littleEndian: UInt16(2))
        data.append(littleEndian: UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        data.append(littleEndian: UInt32(dataSize))
        data.append(Data(count: dataSize))
        return data
    }
}

private extension Data {
    /// Appends an integer in little-endian byte order, as WAV files store it.
    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        var copy = value.littleEndian
        Swift.withUnsafeBytes(of: &copy) { append(contentsOf: $0) }
    }
}
