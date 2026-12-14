import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Explains how the home budget is calculated.
struct BudgetBreakdownView: View {
    @Query private var variableBudgets: [VariableBudget]
    @Query private var pools: [BudgetPool]
    @Query private var entries: [LedgerEntry]
    @Query private var accounts: [Account]
    @Query private var splits: [TransactionSplit]
    @Query private var forecasts: [IncomeForecast]
    @AppStorage("dashboardPeriodMode") private var dashboardPeriod = DashboardPeriodMode.calendarMonth.rawValue
    @State private var selected: LedgerEntry?

    private var budget: HomeBudgetSnapshot {
        HomeBudget.make(
            entries: entries,
            accounts: accounts,
            forecasts: forecasts,
            variableBudgets: variableBudgets,
            pools: pools,
            splits: splits,
            dashboardPeriod: dashboardPeriod
        )
    }

    var body: some View {
        let snapshot = budget
        List {
            Section {
                LabeledContent(Strings.General.total, value: Money.string(cents: snapshot.planned))
                LabeledContent(Strings.General.spent, value: Money.string(cents: snapshot.spent))
                LabeledContent(Strings.General.remaining, value: Money.string(cents: snapshot.remaining))
                Text(AppDate.range(from: snapshot.periodStart, to: snapshot.periodEnd))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(explanation(snapshot))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .appGlassRow()
            Section(Strings.Finance.income) {
                if snapshot.incomeLines.isEmpty {
                    Text(Strings.Finance.noMatchingIncome)
                        .foregroundStyle(.secondary)
                }
                ForEach(snapshot.incomeLines) { line in
                    lineRow(line, color: .green)
                }
                totalRow(snapshot.incomeLines.reduce(0) { $0 + $1.cents }, expense: false)
            }
            .appGlassRow()
            Section(Strings.Finance.incomeForecasts) {
                if snapshot.forecastLines.isEmpty {
                    Text(Strings.Finance.noOpenForecasts)
                        .foregroundStyle(.secondary)
                }
                ForEach(snapshot.forecastLines) { line in
                    lineRow(line, color: .green)
                }
                if snapshot.forecastAdjustment > 0 {
                    HStack {
                        Text(Strings.Finance.alreadyInIncome)
                        Spacer()
                        Text(Money.signed(cents: -snapshot.forecastAdjustment))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .appGlassRow()
            if snapshot.countsAllExpenses {
                Section(Strings.General.expenses) {
                    if snapshot.expenseLines.isEmpty {
                        Text(Strings.Finance.noExpenses)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(snapshot.expenseLines) { line in
                        lineRow(line, color: .red)
                    }
                    totalRow(snapshot.expenseLines.reduce(0) { $0 + $1.cents }, expense: true)
                }
                .appGlassRow()
            } else {
                Section(Strings.Finance.variableBudgets) {
                    if snapshot.variableLines.isEmpty {
                        Text(Strings.Finance.nothingSpent)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(snapshot.variableLines) { line in
                        lineRow(line, color: .red)
                    }
                }
                .appGlassRow()
                Section(Strings.Finance.budgetPools) {
                    if snapshot.poolLines.isEmpty {
                        Text(Strings.Finance.nothingSpent)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(snapshot.poolLines) { line in
                        lineRow(line, color: .red)
                    }
                }
                .appGlassRow()
            }
            Section(Strings.Finance.purchasesAndSavingsPlans) {
                if snapshot.purchaseLines.isEmpty {
                    Text(Strings.Finance.noPurchasesInThisPeriod)
                        .foregroundStyle(.secondary)
                }
                ForEach(snapshot.purchaseLines) { line in
                    lineRow(line, color: .red)
                }
                totalRow(snapshot.purchaseLines.reduce(0) { $0 + $1.cents }, expense: true)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.budget)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selected) { TransactionDetailView(entry: $0) }
    }

    /// Explains which expenses count.
    private func explanation(_ snapshot: HomeBudgetSnapshot) -> String {
        if snapshot.countsAllExpenses {
            return Strings.Finance.theTotalIsExternalIncomePlus
        }
        return Strings.Finance.withoutAnActiveIncomeForecastVariable
    }

    /// One line of the breakdown.
    @ViewBuilder
    private func lineRow(_ line: HomeBudgetLine, color: Color) -> some View {
        let row = HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(line.title)
                if let date = line.date {
                    Text(AppDate.numeric(date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(Money.string(cents: line.cents))
                .foregroundStyle(color)
        }
        if let entry = line.entry {
            Button {
                selected = entry
            } label: {
                row
            }
            .buttonStyle(.plain)
        } else {
            row
        }
    }

    /// The total of a section.
    private func totalRow(_ cents: Int, expense: Bool) -> some View {
        HStack {
            Text(Strings.Finance.total)
            Spacer()
            Text(Money.signed(cents: expense ? -cents : cents))
                .foregroundStyle(cents == 0 ? Color.secondary : (expense ? .red : .green))
        }
    }
}
