import CryptoKit
import Foundation
import LififyCore
import Testing

/// The encrypted files shared with Ultron: code, key, box, and the two JSON formats.
@Suite("Ultron box")
struct UltronBoxTests {
    private let code = "ABCDEFGHJKLMNPQRSTUVWXYZ23"

    /// The `Lifify.box` example of the build guide.
    private let stateExample = """
{
  "format": 1,
  "written": 1798300000,
  "overview": {
    "app_version": "0.8.0",
    "budget_left": 412.50,
    "budget_per_day": 51.56,
    "budget_until": "2026-12-31",
    "open_challenges_today": 2,
    "steps_today": 6120,
    "calories_today": 1450,
    "calories_goal": 2200
  },
  "areas": {
    "bookings": {
      "about": "Buchungen der letzten 24 Monate. amount in Euro, Ausgaben negativ",
      "protect": "names",
      "visible": ["kind", "category"],
      "rows": [
        { "id": "6B1C0C0E-0000-4000-8000-000000000001", "date": "2026-12-01", "title": "Gehalt", "amount": 2000.00, "kind": "income", "category": "Einnahme", "account": "Girokonto" },
        { "id": "6B1C0C0E-0000-4000-8000-000000000002", "date": "2026-12-03", "title": "REWE", "amount": -12.10, "kind": "expense", "category": "Lebensmittel", "account": "Girokonto" },
        { "id": "6B1C0C0E-0000-4000-8000-000000000003", "date": "2026-12-05", "title": "Rücklage", "moved": 100.00, "kind": "transfer", "account": "Girokonto", "to_account": "Tagesgeld" }
      ]
    },
    "accounts": {
      "about": "Konten mit Kontostand in Euro",
      "ask": true,
      "protect": "names",
      "visible": ["type"],
      "rows": [{ "name": "Girokonto", "type": "checking", "amount": 1530.20 }]
    },
    "challenges": {
      "about": "Challenges, die nicht archiviert sind",
      "protect": "open",
      "rows": [{ "id": "6B1C0C0E-0000-4000-8000-000000000010", "title": "20 Minuten lesen", "category": "habit", "recurrence": "daily", "done_today": false, "streak": 4, "coins": 5, "can_check": true }]
    }
  },
  "actions": {
    "add_booking": {
      "about": "Buchung anlegen",
      "fields": {
        "kind": { "type": "choice", "label": "Art", "choices": ["expense", "income", "transfer"], "required": true },
        "title": { "type": "text", "label": "Titel", "required": true },
        "amount": { "type": "number", "label": "Betrag in Euro", "about": "immer positiv", "required": true },
        "date": { "type": "date", "label": "Datum", "about": "sonst heute" },
        "account": { "type": "choice", "label": "Konto", "names": true, "choices": ["Girokonto", "Tagesgeld"], "about": "sonst das Hauptkonto" },
        "to_account": { "type": "choice", "label": "Auf Konto", "names": true, "choices": ["Girokonto", "Tagesgeld"], "about": "nur bei transfer" },
        "budget": { "type": "choice", "label": "Budget", "choices": ["Lebensmittel", "Freizeit"], "about": "nur bei expense" }
      }
    },
    "delete_booking": {
      "about": "Buchung löschen",
      "fields": { "id": { "type": "text", "required": true } }
    }
  },
  "done": [
    { "id": "u1798200000000-a1b2c3", "ok": true, "message": "Gebucht: Kaffee, 3,50 €" },
    { "id": "u1798200000001-d4e5f6", "ok": false, "message": "Die Buchung gibt es nicht mehr" }
  ]
}
"""

    /// The entry example of the build guide.
    private let entryExample = """
{
  "format": 1,
  "id": "u1798300100000-0a1b2c",
  "created": 1798300100,
  "action": "add_booking",
  "data": { "kind": "expense", "title": "Kaffee", "amount": 3.5, "account": "Girokonto" }
}
"""

    private func hex(_ text: String) -> Data {
        var bytes = Data()
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(index, offsetBy: 2)
            bytes.append(UInt8(text[index..<next], radix: 16)!)
            index = next
        }
        return bytes
    }

    @Test func theReferenceBytesOpenWithTheStateAad() throws {
        let sealed = hex("000102030405060708090a0b980f310ee8366fded564fa10c42f9e785209043c24")
        let plain = try UltronBox.open(sealed, code: code, purpose: .state)
        #expect(String(decoding: plain, as: UTF8.self) == "hallo")
    }

    @Test func aWrongCodeOrAWrongAadFails() throws {
        let sealed = hex("000102030405060708090a0b980f310ee8366fded564fa10c42f9e785209043c24")
        #expect(throws: UltronBoxError.cannotOpen) {
            try UltronBox.open(sealed, code: "ABCDEFGHJKLMNPQRSTUVWXYZ24", purpose: .state)
        }
        #expect(throws: UltronBoxError.cannotOpen) {
            try UltronBox.open(sealed, code: code, purpose: .entry(id: "state"))
        }
        #expect(throws: UltronBoxError.invalidCode) {
            try UltronBox.open(sealed, code: "ABC", purpose: .state)
        }
    }

    @Test func aChangedByteIsDetected() throws {
        var sealed = try UltronBox.seal(Data("hallo".utf8), code: code, purpose: .state)
        sealed[sealed.count - 1] ^= 1
        #expect(throws: UltronBoxError.cannotOpen) { try UltronBox.open(sealed, code: code, purpose: .state) }
    }

    @Test func everyFileGetsANewNonceAndTheLayoutIsNonceTextTag() throws {
        let first = try UltronBox.seal(Data("hallo".utf8), code: code, purpose: .state)
        let second = try UltronBox.seal(Data("hallo".utf8), code: code, purpose: .state)
        #expect(first != second)
        #expect(first.count == 12 + 5 + 16)
        #expect(try UltronBox.open(second, code: code, purpose: .state) == Data("hallo".utf8))
    }

    @Test func theCodeIsCleanedAndShownInGroups() {
        #expect(UltronCode.normalized(" abcde-fghjk lmnpq-rstuv-wxyz2-3 ") == "ABCDEFGHJKLMNPQRSTUVWXYZ23")
        #expect(UltronCode.display("ABCDEFGHJKLMNPQRSTUVWXYZ23") == "ABCDE-FGHJK-LMNPQ-RSTUV-WXYZ2-3")
        #expect(UltronCode.normalized("ABCDE-FGHJK") == nil)
        #expect(UltronCode.normalized("ABCDEFGHJKLMNPQRSTUVWXYZ2I") == nil)
        #expect(!UltronCode.isValid("ABCDEFGHJKLMNPQRSTUVWXYZ20"))
        let made = UltronCode.generate()
        #expect(UltronCode.isValid(made))
        #expect(UltronCode.normalized(UltronCode.display(made)) == made)
    }

    @Test func aTypedCodeWithDashesOpensTheSameBox() throws {
        let sealed = try UltronBox.seal(Data("x".utf8), code: UltronCode.display(code), purpose: .state)
        #expect(try UltronBox.open(sealed, code: code.lowercased(), purpose: .state) == Data("x".utf8))
    }

    @Test func theStateExampleSurvivesReadingSealingAndOpening() throws {
        let state = try JSONDecoder().decode(UltronState.self, from: Data(stateExample.utf8))
        #expect(state.format == 1 && state.written == 1798300000)
        #expect(Set(state.areas.keys) == ["bookings", "accounts", "challenges"])
        #expect(state.areas["bookings"]?.rows.count == 3 && state.areas["accounts"]?.ask == true)
        #expect(state.actions["add_booking"]?.fields["kind"]?.choices == ["expense", "income", "transfer"])
        #expect(state.done.map(\.ok) == [true, false])
        let reopened = try UltronFiles.openState(UltronFiles.seal(state, code: code), code: code)
        #expect(reopened == state)
        #expect(reopened.overview["budget_left"] == .number(412.5))
    }

    @Test func emptyValuesAreLeftOutAndNeverWrittenAsNull() throws {
        let row: [String: JSONValue] = ["id": .string("1"), "title": .string("Kaffee"), "amount": .number(-3.5), "category": .null]
        let state = UltronState(
            written: 1,
            overview: ["steps_today": .number(10), "note": .null],
            areas: ["bookings": UltronArea(about: "", ask: false, protect: "names", visible: [], rows: [row])],
            actions: ["delete_booking": UltronAction(about: "", fields: ["id": UltronField(type: "text")])]
        )
        let text = String(decoding: try UltronFiles.json(state), as: UTF8.self)
        #expect(!text.contains("null"))
        #expect(!text.contains("\"ask\"") && !text.contains("\"visible\"") && !text.contains("\"about\""))
        #expect(!text.contains("\"required\"") && !text.contains("\"choices\"") && !text.contains("\"done\""))
        #expect(!text.contains("category") && !text.contains("note"))
        let empty = String(decoding: try UltronFiles.json(UltronState(written: 2)), as: UTF8.self)
        #expect(empty == #"{"format":1,"written":2}"#)
    }

    @Test func anEntryOpensOnlyUnderItsOwnFileName() throws {
        let entry = try JSONDecoder().decode(UltronEntry.self, from: Data(entryExample.utf8))
        #expect(entry.action == "add_booking" && entry.data["amount"] == .number(3.5))
        let sealed = try UltronFiles.seal(entry, code: code)
        #expect(try UltronFiles.openEntry(sealed, code: code, fileID: entry.id) == entry)
        #expect(throws: UltronBoxError.cannotOpen) { try UltronFiles.openEntry(sealed, code: code, fileID: "u1798300100000-ffffff") }
        #expect(throws: UltronBoxError.cannotOpen) { try UltronFiles.openState(sealed, code: code) }
    }

    @Test func anEntryWhoseInnerIdDiffersFromTheFileNameIsRejected() throws {
        var entry = try JSONDecoder().decode(UltronEntry.self, from: Data(entryExample.utf8))
        let fileID = entry.id
        entry.id = "other"
        let sealed = try UltronBox.seal(JSONEncoder().encode(entry), code: code, purpose: .entry(id: fileID))
        #expect(throws: UltronBoxError.cannotOpen) { try UltronFiles.openEntry(sealed, code: code, fileID: fileID) }
    }
}
