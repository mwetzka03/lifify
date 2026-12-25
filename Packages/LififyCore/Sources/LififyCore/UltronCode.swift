import Foundation
import Security

/// The code that ties Lifify to Ultron. Ultron makes it; the person types it in once.
///
/// 26 letters and digits without the easily mixed ones (no I, O, 0, 1), shown in groups of five.
public enum UltronCode {
    /// The characters a code is made of.
    public static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    /// The number of characters of a code, without the dashes.
    public static let length = 26

    /// Cleans what the person typed: spaces and dashes go, letters become capitals.
    ///
    /// - Returns: The plain code, or nil when it is not a valid code.
    public static func normalized(_ typed: String) -> String? {
        let plain = String(typed.uppercased().filter { !$0.isWhitespace && $0 != "-" })
        return isValid(plain) ? plain : nil
    }

    /// Says whether a plain code has the right length and only allowed characters.
    public static func isValid(_ plain: String) -> Bool {
        plain.count == length && plain.allSatisfy { alphabet.contains($0) }
    }

    /// The readable form `ABCDE-FGHJK-LMNPQ-RSTUV-WXYZ2-3`.
    public static func display(_ plain: String) -> String {
        stride(from: 0, to: plain.count, by: 5).map { start in
            let begin = plain.index(plain.startIndex, offsetBy: start)
            let end = plain.index(begin, offsetBy: min(5, plain.count - start))
            return String(plain[begin..<end])
        }.joined(separator: "-")
    }

    /// Makes a new random code with the system's random source. Ultron normally makes the code;
    /// this exists for tests and for a later "make a code here" step.
    public static func generate() -> String {
        var bytes = [UInt8](repeating: 0, count: length)
        precondition(SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess)
        // 32 characters, so every byte maps evenly with its low five bits.
        return String(bytes.map { alphabet[Int($0 & 31)] })
    }
}
