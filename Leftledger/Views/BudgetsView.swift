import SwiftUI
import SwiftData

struct BudgetsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TransactionRecord.date, order: .reverse) private var transactions: [TransactionRecord]
    @Query(sort: \BudgetRecord.monthStart, order: .reverse) private var budgets: [BudgetRecord]
    @State private var showAdd = false

    private func spent(for category: LedgerCategory) -> Double {
        var sum: Double = 0
        for tx in transactions {
            let sameCategory: Bool = tx.category == category
            let isExpense: Bool = tx.kind == .expense
            let thisMonth: Bool = Calendar.current.isDate(tx.date, equalTo: Date(), toGranularity: .month)
            if sameCategory && isExpense && thisMonth { sum += tx.amount }
        }
        return sum
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if budgets.isEmpty { emptyCard }
                    ForEach(budgets) { budget in
                        budgetCard(budget)
                    }
                    addButton
                }
                .padding()
            }
            .navigationTitle("Budgets")
            .ledgerNavBar()
            .sheet(isPresented: $showAdd) { AddBudgetView() }
        }
    }

    @ViewBuilder
    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "target").font(.title2).foregroundStyle(LedgerTheme.orange)
            Text("No budgets yet").font(.headline).foregroundStyle(LedgerTheme.textPrimary)
            Text("Add one per category — Leftledger tracks real spending against it automatically and shows what is left, no manual entry needed.")
                .font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ledgerCard()
    }

    @ViewBuilder
    private func budgetCard(_ budget: BudgetRecord) -> some View {
        let spentAmount: Double = spent(for: budget.category)
        let pct: Double = budget.monthlyLimit > 0 ? min(spentAmount / budget.monthlyLimit, 1) : 0
        let dayFraction: Double = Double(Calendar.current.component(.day, from: Date()))
            / Double(Calendar.current.range(of: .day, in: .month, for: Date())?.count ?? 30)
        let paceOK: Bool = pct <= dayFraction
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: budget.category.systemImage).foregroundStyle(LedgerTheme.emerald)
                Text(budget.category.displayName).bold().foregroundStyle(LedgerTheme.textPrimary)
                Spacer()
                Text("\(spentAmount.asCurrency()) / \(budget.monthlyLimit.asCurrency())")
                    .font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
            }
            ProgressView(value: pct)
                .tint(pct >= 1 ? LedgerTheme.danger : pct >= 0.8 ? LedgerTheme.warning : LedgerTheme.emerald)
            budgetFooter(budget, spentAmount: spentAmount, pct: pct, paceOK: paceOK)
        }
        .ledgerCard()
    }

    @ViewBuilder
    private func budgetFooter(_ budget: BudgetRecord, spentAmount: Double, pct: Double, paceOK: Bool) -> some View {
        let paceLabel: String = pct >= 1 ? "Over budget" : paceOK ? "On pace" : "Too fast"
        let paceIcon: String = pct >= 1 ? "exclamationmark.circle.fill"
            : paceOK ? "checkmark.circle.fill" : "gauge.with.dots.needle.50percent"
        HStack {
            Label(paceLabel, systemImage: paceIcon)
                .font(.caption.bold())
                .foregroundStyle(pct >= 1 || !paceOK ? LedgerTheme.orange : LedgerTheme.taupe)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Color.white.opacity(0.06)).clipShape(Capsule())
            Text("\(Int(pct * 100))% used · \(max(budget.monthlyLimit - spentAmount, 0).asCurrency()) left")
                .font(.caption).foregroundStyle(LedgerTheme.textSecondary)
            Spacer()
            Button(role: .destructive) {
                context.delete(budget)
                try? context.save()
            } label: {
                Label("Delete", systemImage: "trash").font(.caption)
            }
        }
    }

    @ViewBuilder
    private var addButton: some View {
        Button { showAdd = true } label: {
            Label("Add budget", systemImage: "plus").frame(maxWidth: .infinity).padding()
                .background(LedgerTheme.emerald).foregroundStyle(.black).font(.headline)
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }
}

struct AddBudgetView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var category: LedgerCategory = .groceries
    @State private var limitText = ""
    var body: some View {
        NavigationStack {
            Form {
                Picker("Category", selection: $category) {
                    ForEach(LedgerCategory.allCases.filter { !$0.isIncome && $0 != .transfer && $0 != .uncategorized }) { c in Text(c.displayName).tag(c) }
                }
                TextField("Monthly limit (IDR)", text: $limitText).keyboardType(.decimalPad)
                Text("Applies to \(Date().monthYearLabel). Spending is measured from imported transactions.")
                    .font(.caption).foregroundStyle(LedgerTheme.textSecondary)
            }
            .navigationTitle("New budget")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let limit = Double(limitText), limit > 0 else { return }
                        context.insert(BudgetRecord(category: category, monthlyLimit: limit, monthStart: Date().startOfMonth()))
                        try? context.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: { dismiss() }) }
            }
        }
    }
}
