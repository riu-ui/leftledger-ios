import SwiftUI
import SwiftData

struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let isUser: Bool
}

struct AIAssistantView: View {
    @Query(sort: \TransactionRecord.date, order: .reverse) private var transactions: [TransactionRecord]
    @Query private var subscriptions: [SubscriptionRecord]
    @Query private var budgets: [BudgetRecord]
    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var showConsentInfo = false

    private var insights: [AIAssistantService.Insight] {
        AIAssistantService.insights(transactions: transactions, subscriptions: subscriptions)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Privacy badge — always visible
                        HStack(spacing: 8) {
                            Image(systemName: "lock.shield")
                                .foregroundStyle(LedgerTheme.emerald)
                            Text("Local insights — answers are computed on this iPhone from your transactions. Nothing is sent anywhere.")
                                .font(.caption).foregroundStyle(LedgerTheme.textSecondary)
                        }
                        .ledgerCard()

                        if messages.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeader(title: "Insights from your records")
                                ForEach(insights) { ins in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(ins.title).bold().foregroundStyle(LedgerTheme.textPrimary)
                                        Text(ins.body).font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                                    .background(ins.tone == .warning ? LedgerTheme.warning.opacity(0.12) : LedgerTheme.emeraldSoft)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                            .ledgerCard()
                            Text("Try asking:").font(.caption.bold()).foregroundStyle(LedgerTheme.textMuted)
                            ForEach(["How much did I spend this month?", "What are my subscriptions?", "How are my budgets doing?", "Where can I save money?"], id: \.self) { q in
                                Button(q) { send(q) }
                                    .font(.subheadline).foregroundStyle(LedgerTheme.emerald)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12).background(LedgerTheme.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        } else {
                            ForEach(messages) { m in
                                HStack {
                                    if m.isUser { Spacer() }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(m.text).font(.subheadline).foregroundStyle(m.isUser ? .black : LedgerTheme.textPrimary)
                                        if !m.isUser {
                                            Text("Answered locally on-device")
                                                .font(.caption2).foregroundStyle(LedgerTheme.textMuted)
                                        }
                                    }
                                    .padding(12)
                                    .background(m.isUser ? LedgerTheme.emerald : LedgerTheme.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    if !m.isUser { Spacer() }
                                }
                            }
                        }
                    }
                    .padding()
                }
                HStack(spacing: 10) {
                    TextField("Ask about your money…", text: $input, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                    Button { send(input) } label: { Image(systemName: "arrow.up.circle.fill").font(.title2).foregroundStyle(LedgerTheme.emerald) }
                        .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding()
            }
            .navigationTitle("AI Assistant")
            .ledgerNavBar()
        }
    }

    private func send(_ text: String) {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        messages.append(ChatMessage(text: q, isUser: true))
        input = ""
        if let answer = AIAssistantService.answerLocally(q, transactions: transactions, subscriptions: subscriptions, budgets: budgets) {
            messages.append(ChatMessage(text: answer, isUser: false))
        } else {
            messages.append(ChatMessage(text: "I can answer that from your records once there is relevant data — try importing a statement first, or ask about spending, income, subscriptions, budgets or your forecast.", isUser: false))
        }
    }
}
