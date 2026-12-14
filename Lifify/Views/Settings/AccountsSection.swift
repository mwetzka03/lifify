import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The accounts as a section of the finance settings: tap to edit, swipe to delete, a row to add one.
///
/// The forms open through `accountEditor(showingNew:edited:)` on the settings screen, because a sheet
/// attached to a row inside a form can close the form when it opens.
struct AccountsSection: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Binding var showingNew: Bool
    @Binding var edited: Account?

    var body: some View {
        Section {
            ForEach(accounts) { account in
                Button {
                    edited = account
                } label: {
                    accountRow(account)
                }
                .deleteDisabled(account.isMain)
            }
            .onDelete(perform: delete)
            Button {
                showingNew = true
            } label: {
                Label(Strings.Finance.addAccount, systemImage: "plus")
            }
        } header: {
            InfoHeader(Strings.General.accounts, info: Strings.Finance.tapToEditAnAccountSwipe)
        }
        .appGlassRow()
    }

    /// One account with its kind and whether it counts as cash.
    private func accountRow(_ account: Account) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(account.name).foregroundStyle(.primary)
                Text(accountSubtitle(account)).font(.caption).foregroundStyle(.secondary)
            }
            if account.isMain {
                Text(Strings.Finance.main).font(.caption).appAccentForeground()
            }
            Spacer()
            Image(systemName: account.isLiquid ? "drop.fill" : "drop")
                .foregroundStyle(.secondary)
        }
    }

    /// Deletes the swiped accounts, never the main account, and unlinks portfolios.
    private func delete(_ offsets: IndexSet) {
        offsets.map { accounts[$0] }
            .filter { !$0.isMain }
            .forEach { account in
                if account.kind == .portfolio {
                    PortfolioLinkStore.unlink(portfolio: account.id)
                } else if account.kind == .checking {
                    PortfolioLinkStore.unlink(checkingID: account.id)
                }
                context.delete(account)
            }
        try? context.save()
    }

    /// Describes an account.
    private func accountSubtitle(_ account: Account) -> String {
        guard account.kind == .portfolio,
              let checkingID = PortfolioLinkStore.checkingID(for: account.id),
              let checking = accounts.first(where: { $0.id == checkingID })
        else { return account.kind.label }
        return "\(account.kind.label) · \(checking.name)"
    }
}

/// Presents the account forms of `AccountsSection`.
private struct AccountEditorModifier: ViewModifier {
    @Binding var showingNew: Bool
    @Binding var edited: Account?
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showingNew) { AccountForm(account: nil, allAccounts: accounts) }
            .sheet(item: $edited) { AccountForm(account: $0, allAccounts: accounts) }
    }
}

extension View {
    /// Opens the form to add or edit an account from the settings screen.
    func accountEditor(showingNew: Binding<Bool>, edited: Binding<Account?>) -> some View {
        modifier(AccountEditorModifier(showingNew: showingNew, edited: edited))
    }
}

/// Creates or edits an account.
private struct AccountForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let existing: Account?
    let allAccounts: [Account]
    @State private var name: String
    @State private var kind: AccountKind
    @State private var iban: String
    @State private var liquid: Bool
    @State private var main: Bool
    @State private var parentID: UUID?
    @State private var linkedCheckingID: UUID?
    @State private var validationMessage: String?

    init(account: Account?, allAccounts: [Account]) {
        existing = account
        self.allAccounts = allAccounts
        _name = State(initialValue: account?.name ?? "")
        _kind = State(initialValue: account?.kind ?? .checking)
        _iban = State(initialValue: account?.iban ?? "")
        _liquid = State(initialValue: account?.isLiquid ?? true)
        _main = State(initialValue: account?.isMain ?? allAccounts.isEmpty)
        _parentID = State(initialValue: account?.parentAccountID)
        _linkedCheckingID = State(initialValue: account.flatMap { PortfolioLinkStore.checkingID(for: $0.id) })
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                TextField(Strings.General.name, text: $name)
                Picker(Strings.Finance.accountType, selection: $kind) {
                    ForEach(AccountKind.allCases) { Text($0.label).tag($0) }
                }
                TextField("IBAN", text: $iban).textInputAutocapitalization(.characters)
                Toggle(Strings.Finance.liquid, isOn: $liquid)
                if kind == .checking {
                    Toggle(Strings.General.mainAccount, isOn: $main)
                }
                if kind == .savings {
                    Picker(Strings.General.savingsGroup, selection: $parentID) {
                        Text(Strings.General.none2).tag(Optional<UUID>.none)
                        ForEach(allAccounts.filter { $0.kind == .savingsGroup }) {
                            Text($0.name).tag(Optional($0.id))
                        }
                    }
                }
                if kind == .portfolio {
                    if linkableCheckingAccounts.isEmpty {
                        Text(Strings.Finance.createACheckingAccountFirstA)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    } else {
                        Picker(Strings.Finance.linkedCheckingAccount, selection: $linkedCheckingID) {
                            Text(Strings.Finance.choose).tag(Optional<UUID>.none)
                            ForEach(linkableCheckingAccounts) { Text($0.name).tag(Optional($0.id)) }
                        }
                    }
                }
                if let validationMessage {
                    Text(validationMessage).foregroundStyle(.red)
                }
                }
                .appGlassRow()
            }
            .appGlassList()
            .navigationTitle(Strings.General.account)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) { save() }
                }
            }
        }
    }

    private var linkableCheckingAccounts: [Account] {
        allAccounts.filter { account in
            guard account.kind == .checking else { return false }
            guard let linked = PortfolioLinkStore.portfolioID(for: account.id) else { return true }
            return linked == existing?.id
        }
    }

    /// Saves the account and its depot link.
    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if kind == .portfolio, linkedCheckingID == nil {
            validationMessage = Strings.Finance.aPortfolioMustBeLinkedTo
            return
        }
        if main { allAccounts.forEach { $0.isMain = false } }
        let account = existing ?? Account(name: trimmed)
        let wasPortfolio = existing?.kind == .portfolio
        account.name = trimmed
        account.kind = kind
        account.iban = iban.replacingOccurrences(of: " ", with: "").uppercased()
        account.isLiquid = kind == .portfolio ? false : liquid
        account.isMain = kind == .checking && main
        account.parentAccountID = kind == .savings ? parentID : nil
        if existing == nil { context.insert(account) }
        if kind == .portfolio, let linkedCheckingID {
            PortfolioLinkStore.link(portfolio: account.id, to: linkedCheckingID)
        } else if wasPortfolio {
            PortfolioLinkStore.unlink(portfolio: account.id)
        }
        try? context.save()
        dismiss()
    }
}
