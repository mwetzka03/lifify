import CryptoKit
import Foundation

/// Why a box could not be opened.
public enum UltronBoxError: Error, Equatable, Sendable {
    /// The code is not 26 allowed characters.
    case invalidCode
    /// The file is not a box made with this code and this purpose, or it was changed.
    case cannotOpen
}

/// What a box is for. It is bound into the encryption, so one file cannot be passed off as another.
public enum UltronPurpose: Equatable, Sendable {
    /// `Lifify.box`, written by Lifify.
    case state
    /// `Eingang/<id>.box`, written by Ultron. `id` is the file name without `.box`.
    case entry(id: String)

    /// The additional authenticated data: `state` or `entry:<id>`.
    var authenticatedData: Data {
        switch self {
        case .state: Data("state".utf8)
        case .entry(let id): Data("entry:\(id)".utf8)
        }
    }
}

/// Encrypts and opens the files shared with Ultron: ChaCha20-Poly1305 from CryptoKit.
///
/// The key is SHA-256 over `lifify-ultron-1:` and the plain code. A file is the sealed box as
/// CryptoKit combines it: nonce (12 bytes), cipher text, and tag (16 bytes). Every file gets a new nonce.
public enum UltronBox {
    /// Encrypts `plain` for one purpose.
    ///
    /// - Parameters:
    ///   - plain: The bytes to protect, usually JSON.
    ///   - code: The plain code; dashes and spaces are removed first.
    ///   - purpose: What the file is for.
    /// - Returns: The file content.
    public static func seal(_ plain: Data, code: String, purpose: UltronPurpose) throws -> Data {
        let key = try symmetricKey(code)
        let box = try ChaChaPoly.seal(plain, using: key, authenticating: purpose.authenticatedData)
        return box.combined
    }

    /// Opens a file. A wrong code, a wrong purpose, or a changed byte all end in `.cannotOpen`.
    public static func open(_ sealed: Data, code: String, purpose: UltronPurpose) throws -> Data {
        let key = try symmetricKey(code)
        do {
            let box = try ChaChaPoly.SealedBox(combined: sealed)
            return try ChaChaPoly.open(box, using: key, authenticating: purpose.authenticatedData)
        } catch {
            throw UltronBoxError.cannotOpen
        }
    }

    /// The key of a code.
    static func symmetricKey(_ code: String) throws -> SymmetricKey {
        guard let plain = UltronCode.normalized(code) else { throw UltronBoxError.invalidCode }
        return SymmetricKey(data: SHA256.hash(data: Data("lifify-ultron-1:\(plain)".utf8)))
    }
}
