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
    @AppStorage(ImportReminders.enabledKey) private var asksToImport = true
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
            return Strings.General.chooseAccountSparkasseInTheShortcut
        }
        if name.caseInsensitiveCompare("Trade Republic") == .orderedSame {
            return Strings.General.chooseAccountTradeRepublicInThe
        }
        return Strings.General.theShortcutsAppKnowsTheAccounts
    }

    private var checking: [Account] {
        accounts.filter { $0.kind == .checking }
    }

    var body: some View {
        List {
            Section {
                SettingLabel(title: Strings.General.bankNotices, detail: Strings.General.inTheShortcutsAppUnderAutomation)
                SettingLabel(title: "PayPal", detail: Strings.General.automationEmailInTheShortcutsApp)
            } header: {
                Text(Strings.General.setup)
            }
            .appGlassRow()
            Section {
                Toggle(isOn: $asksToImport) {
                    SettingLabel(title: Strings.General.askToImportAfterNotices, detail: Strings.General.askToImportAfterNoticesInfo)
                }
            } header: {
                Text(Strings.General.importReminders)
            }
            .appGlassRow()
            if checking.isEmpty {
                Section {
                    Text(Strings.General.createACheckingAccountFirst)
                        .foregroundStyle(.secondary)
                }
                .appGlassRow()
            }
            ForEach(checking) { account in
                let rows = templates.filter { $0.accountID == account.id }
                Section {
                    if rows.isEmpty {
                        Text(Strings.General.noTemplateYet)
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
                            Toggle(Strings.General.active, isOn: Binding(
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
                        Label(Strings.General.addTemplate, systemImage: "plus")
                    }
                } header: {
                    InfoHeader(account.name, info: Self.shortcutHint(for: account.name))
                }
            }
        }
        .appGlassList()
        .navigationTitle(Strings.General.shortcuts)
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
                    TextField(Strings.General.name, text: $template.name)
                    Picker(Strings.General.account, selection: $template.accountID) {
                        ForEach(accounts) { account in
                            Text(account.name).tag(account.id)
                        }
                    }
                    Picker(Strings.General.booking, selection: $template.action) {
                        ForEach(NoticeTemplateAction.allCases, id: \.self) { action in
                            Text(action.label).tag(action)
                        }
                    }
                    if template.action == .transferIn || template.action == .transferOut {
                        Picker(Strings.General.otherAccount, selection: Binding(
                            get: { template.counterpartyAccountID },
                            set: { template.counterpartyAccountID = $0 }
                        )) {
                            Text(Strings.General.select).tag(Optional<UUID>.none)
                            ForEach(otherAccounts) { account in
                                Text(account.name).tag(Optional(account.id))
                            }
                        }
                    }
                } header: {
                    Text(Strings.General.whatToRun)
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
                    InfoHeader(Strings.General.whatTheNoticeLooksLike, info: Strings.General.anExampleBankNoticeTheSame)
                }
                .appGlassRow()
            }
            .appGlassList()
            .navigationTitle(Strings.General.template)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save) {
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
            return Strings.General.thisNoticeIsNotBooked
        }
        let accountName = accounts.first(where: { $0.id == template.accountID })?.name ?? ""
        let unchanged = template.format?.example == template.example
        let parsed = unchanged ? template.format?.parse(template.example) : BankNotice.parse(template.example, fallbackTitle: accountName)
        guard let notice = parsed else {
            return Strings.General.theExampleDoesNotYetHave
        }
        return Strings.General.example(template.action.label, Money.string(cents: abs(notice.amountCents)), notice.title)
    }
}
