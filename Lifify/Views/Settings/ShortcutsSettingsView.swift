import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The Shortcuts setup and notice templates.
struct ShortcutsSettingsView: View {
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @State private var templates: [NoticeTemplate] = NoticeTemplateStore.all()
    @State private var edited: NoticeTemplate?
    @State private var creatingFor: UUID?

    private var named: [NamedAccount] {
        accounts.map { NamedAccount(id: $0.id, name: $0.name, kind: $0.kind, isMain: $0.isMain) }
    }

    /// Turns a template on or off.
    private func setEnabled(_ enabled: Bool, for id: UUID) {
        guard let index = templates.firstIndex(where: { $0.id == id }) else { return }
        templates[index].isEnabled = enabled
        NoticeTemplateStore.save(templates)
    }

    /// How the Shortcuts automation names an account, with an example notice; other accounts are
    /// told that only Sparkasse and Trade Republic are chosen by name.
    static func shortcutHint(for name: String) -> String {
        if name.localizedCaseInsensitiveContains("sparkasse") {
            return L(
                "Im Kurzbefehl Konto „Sparkasse“ wählen. Eine Mitteilung sieht z. B. so aus: „Abbuchung 12,34 EUR REWE“. Tippe eine Vorlage an, um zu ändern, woran Lifify sie erkennt und was es bucht; wische, um sie zu löschen.",
                "Choose account \"Sparkasse\" in the shortcut. A notice looks like \"Abbuchung 12,34 EUR REWE\". Tap a template to change how Lifify recognizes it and what it books; swipe to delete it."
            )
        }
        if name.caseInsensitiveCompare("Trade Republic") == .orderedSame {
            return L(
                "Im Kurzbefehl Konto „Trade Republic“ wählen. Eine Mitteilung sieht z. B. so aus: „10,00 € bei Bäcker ausgegeben“. Tippe eine Vorlage an, um zu ändern, woran Lifify sie erkennt und was es bucht; wische, um sie zu löschen.",
                "Choose account \"Trade Republic\" in the shortcut. A notice looks like \"10,00 € spent at Baker\". Tap a template to change how Lifify recognizes it and what it books; swipe to delete it."
            )
        }
        return L(
            "Die Kurzbefehle-App kennt die Konten Sparkasse und Trade Republic. Für dieses Girokonto wählt Lifify das Konto nicht allein aus dem Namen in der Mitteilung; die Vorlagen hier gelten, wenn der Kurzbefehl dieses Konto nennt.",
            "The Shortcuts app knows the accounts Sparkasse and Trade Republic. For this checking account, Lifify does not pick the account from the name in the notice alone; the templates here apply when the shortcut names this account."
        )
    }

    private var checking: [Account] {
        accounts.filter { $0.kind == .checking }
    }

    var body: some View {
        List {
            Section {
                SettingLabel(title: L("Bankmitteilungen", "Bank notices"), detail: L(
                    "In der Kurzbefehle-App unter Automation: „Wenn eine Mitteilung kommt“ von der Banking-App, dann die Aktion „Bankmitteilung buchen“ mit Konto Sparkasse oder Trade Republic und dem Nachrichtentext als Mitteilung. Lifify bucht sie sofort, ohne dass die App offen ist. Unten legst du je Konto fest, wie eine Mitteilung aussieht und was daraus gebucht wird.",
                    "In the Shortcuts app under Automation: \"When a notification arrives\" from the banking app, then the action \"Record bank notice\" with account Sparkasse or Trade Republic and the message text as the notice. Lifify books it at once, without the app being open. Below you set per account what a notice looks like and what it books."
                ))
                SettingLabel(title: "PayPal", detail: L(
                    "Automation „E-Mail“ in der Kurzbefehle-App: Absender service@paypal.de, Betreff enthält „Zahlung“. Aktion „Bankmitteilung buchen“, Konto PayPal, Mitteilung der Inhalt der E-Mail. Die Zahlung landet auf dem Konto PayPal; die spätere Lastschrift vom Girokonto wird zur Umbuchung zu PayPal. Für ältere Zahlungen: Aktivitäten in PayPal als CSV herunterladen und unter Finanzen › Bankimport öffnen.",
                    "Automation \"Email\" in the Shortcuts app: sender service@paypal.de, subject contains \"payment\". Action \"Record bank notice\", account PayPal, notice the email content. The payment lands on the PayPal account; the later direct debit from the checking account becomes a transfer to PayPal. For older payments: download your PayPal activity as CSV and open it under Finance › Bank import."
                ))
            } header: {
                Text(L("Einrichten", "Setup"))
            }
            .appGlassRow()
            if checking.isEmpty {
                Section {
                    Text(L("Lege zuerst ein Girokonto an.", "Create a checking account first."))
                        .foregroundStyle(.secondary)
                }
                .appGlassRow()
            }
            ForEach(checking) { account in
                let rows = templates.filter { $0.accountID == account.id }
                Section {
                    if rows.isEmpty {
                        Text(L("Noch keine Vorlage.", "No template yet."))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(rows) { template in
                        HStack(spacing: 12) {
                            Button {
                                edited = template
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(template.name.isEmpty ? template.action.label : template.name)
                                        .foregroundStyle(.primary)
                                    Text(template.example)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                    Text(template.action.label)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .opacity(template.isEnabled ? 1 : 0.5)
                            Toggle(L("Aktiv", "Active"), isOn: Binding(
                                get: { template.isEnabled },
                                set: { setEnabled($0, for: template.id) }
                            ))
                            .labelsHidden()
                        }
                        .appGlassRow()
                    }
                    .onDelete { offsets in
                        let ids = Set(offsets.map { rows[$0].id })
                        templates = NoticeTemplateDefaults.delete(ids, from: templates)
                    }
                    Button {
                        creatingFor = account.id
                    } label: {
                        Label(L("Vorlage hinzufügen", "Add template"), systemImage: "plus")
                    }
                } header: {
                    InfoHeader(account.name, info: Self.shortcutHint(for: account.name))
                }
            }
        }
        .appGlassList()
        .navigationTitle(L("Kurzbefehle", "Shortcuts"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: accounts.count) {
            templates = NoticeTemplateDefaults.install(accounts: named)
        }
        .sheet(item: $edited) { template in
            NoticeTemplateForm(template: template, accounts: checking) { edited in
                let saved = NoticeTemplateDefaults.detachedIfEdited(edited)
                if let index = templates.firstIndex(where: { $0.id == saved.id }) {
                    templates[index] = saved
                } else {
                    templates.append(saved)
                }
                NoticeTemplateStore.save(templates)
            }
        }
        .sheet(isPresented: Binding(
            get: { creatingFor != nil },
            set: { if !$0 { creatingFor = nil } }
        )) {
            if let accountID = creatingFor {
                NoticeTemplateForm(
                    template: NoticeTemplate(accountID: accountID, name: "", example: "", action: .expense),
                    accounts: checking
                ) { saved in
                    templates.append(saved)
                    NoticeTemplateStore.save(templates)
                    creatingFor = nil
                }
            }
        }
    }
}

/// Creates or edits a template.
private struct NoticeTemplateForm: View {
    @Environment(\.dismiss) private var dismiss
    let accounts: [Account]
    let onSave: (NoticeTemplate) -> Void
    @State private var template: NoticeTemplate

    init(
        template: NoticeTemplate,
        accounts: [Account],
        onSave: @escaping (NoticeTemplate) -> Void
    ) {
        self.accounts = accounts
        self.onSave = onSave
        _template = State(initialValue: template)
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    TextField(L("Name", "Name"), text: $template.name)
                    Picker(L("Konto", "Account"), selection: $template.accountID) {
                        ForEach(accounts) { account in
                            Text(account.name).tag(account.id)
                        }
                    }
                    Picker(L("Buchung", "Booking"), selection: $template.action) {
                        ForEach(NoticeTemplateAction.allCases, id: \.self) { action in
                            Text(action.label).tag(action)
                        }
                    }
                    if template.action == .transferIn || template.action == .transferOut {
                        Picker(L("Gegenkonto", "Other account"), selection: Binding(
                            get: { template.counterpartyAccountID },
                            set: { template.counterpartyAccountID = $0 }
                        )) {
                            Text(L("Auswählen", "Select")).tag(Optional<UUID>.none)
                            ForEach(otherAccounts) { account in
                                Text(account.name).tag(Optional(account.id))
                            }
                        }
                    }
                } header: {
                    Text(L("Was ausgeführt wird", "What to run"))
                }
                .appGlassRow()
                Section {
                    TextEditor(text: $template.example)
                        .frame(minHeight: 88)
                    if let preview = previewText {
                        Text(preview)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    InfoHeader(L("So sieht die Mitteilung aus", "What the notice looks like"), info: L(
                        "Eine Beispielnachricht der Bank. Gleiche Wörter wie Abbuchung oder ausgegeben erkennen spätere Mitteilungen. Der Betrag kommt aus der neuen Nachricht.",
                        "An example bank notice. The same words, such as debit or spent, recognize later notices. The amount comes from the new message."
                    ))
                }
                .appGlassRow()
            }
            .appGlassList()
            .navigationTitle(L("Vorlage", "Template"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Sichern", "Save")) {
                        onSave(template)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private var otherAccounts: [Account] {
        accounts.filter { $0.id != template.accountID }
    }

    private var canSave: Bool {
        guard !template.example.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if let format = template.format, format.example == template.example { return true }
        return !NoticeTemplate.markers(in: template.example).isEmpty
    }

    private var previewText: String? {
        if template.action == .ignore {
            return L("Diese Mitteilung wird nicht gebucht.", "This notice is not booked.")
        }
        let accountName = accounts.first(where: { $0.id == template.accountID })?.name ?? ""
        let unchanged = template.format?.example == template.example
        let parsed = unchanged ? template.format?.parse(template.example) : BankNotice.parse(template.example, fallbackTitle: accountName)
        guard let notice = parsed else {
            return L(
                "Im Beispiel steht noch kein Betrag mit Richtung.",
                "The example does not yet have an amount with a direction."
            )
        }
        return L(
            "Beispiel: \(template.action.label) · \(Money.string(cents: abs(notice.amountCents))) · \(notice.title)",
            "Example: \(template.action.label) · \(Money.string(cents: abs(notice.amountCents))) · \(notice.title)"
        )
    }
}
