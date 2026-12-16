import SwiftUI
import SwiftData

/// Integrations for the App Store-safe build.
///
/// This build intentionally does not connect to banks or aggregators.
/// Transactions enter only through statement files the user chooses or
/// Shortcuts automations the user creates and routes to the app.
struct IntegrationsView: View {
    @Query private var accounts: [PayAccount]
    @Query(sort: \PayTransaction.date, order: .reverse) private var transactions: [PayTransaction]
    @Environment(\.modelContext) private var modelContext
    @State private var showImporter = false
    @State private var showAutomation = false
    @State private var showAddCard = false
    @State private var editingAccount: PayAccount?
    @State private var showReceiptScan = false

    private var spentByAccount: [String: Double] {
        var out: [String: Double] = [:]
        for tx in transactions where tx.kind == .expense && Calendar.current.isDate(tx.date, equalTo: Date(), toGranularity: .month) {
            out[tx.accountName, default: 0] += tx.amount
        }
        return out
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            SectionHeader(title: "Cards & accounts — swipe to change card")
                            Spacer()
                            Button { showAddCard = true } label: {
                                Label("Add card", systemImage: "plus.circle.fill").font(.caption.bold())
                            }
                            .buttonStyle(.borderedProminent).tint(PayTheme.emerald).foregroundStyle(.black)
                        }
                        CardsCarouselView(accounts: accounts, spentByAccount: spentByAccount)
                        ForEach(accounts) { account in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(account.name).font(.subheadline.bold()).foregroundStyle(PayTheme.textPrimary)
                                    Text(account.institution + (account.last4.isEmpty ? "" : " •••• " + account.last4))
                                        .font(.caption).foregroundStyle(PayTheme.textSecondary)
                                }
                                Spacer()
                                Button("Edit") { editingAccount = account }
                                    .font(.caption.bold())
                            }
                            .payCard()
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Scan a receipt")
                        Text("Photograph a paper receipt and Leftledger reads the merchant, date and total on this iPhone. The photo is never uploaded and never saved — you check the result before it becomes a transaction.")
                            .font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                        Button { showReceiptScan = true } label: {
                            Label("Scan receipt", systemImage: "doc.viewfinder")
                                .font(.caption.bold())
                        }
                        .buttonStyle(.borderedProminent).tint(PayTheme.emerald).foregroundStyle(.black)
                    }
                    .payCard()

                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Import a statement")
                        Text("Choose a CSV, XLSX or PDF statement downloaded from your bank. The file is processed on this iPhone, categorised, and checked for duplicates. No bank login is required.")
                            .font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                        Button { showImporter = true } label: {
                            Label("Import statement", systemImage: "tray.and.arrow.down")
                                .font(.caption.bold())
                        }
                        .buttonStyle(.borderedProminent).tint(PayTheme.emerald).foregroundStyle(.black)
                    }
                    .payCard()

                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Automatic notifications — Apple Pay / cards")
                        Text("Pay with a card in Apple Pay and Leftledger can log it and notify you. Set it up once in Shortcuts; Leftledger only receives payments you explicitly route to it.")
                            .font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                        Button { showAutomation = true } label: {
                            Label("Set up automation", systemImage: "bolt.fill")
                                .font(.caption.bold())
                        }
                        .buttonStyle(.borderedProminent).tint(PayTheme.emerald).foregroundStyle(.black)
                    }
                    .payCard()

                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Private by design")
                        ForEach(["No bank login, password, PIN or OTP",
                                 "No bank website scraping",
                                 "No reading SMS, inbox or other apps by itself",
                                 "Receipt photos are read on-device, never uploaded or saved",
                                 "Financial records stay on this iPhone"], id: \.self) { line in
                            Label(line, systemImage: "lock.shield").font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                        }
                    }
                    .payCard()
                }
                .padding()
            }
            .navigationTitle("Integrations")
            .payNavBar()
            .sheet(isPresented: $showReceiptScan) { ReceiptScanView() }
            .sheet(isPresented: $showImporter) { ImportSheetView() }
            .sheet(isPresented: $showAutomation) { AutomationView() }
            .sheet(isPresented: $showAddCard) { CardFormView(account: nil) }
            .sheet(item: $editingAccount) { account in CardFormView(account: account) }
        }
    }
}


/// Manual card entry. Only the last 4 digits are stored — never a full
/// card number, PIN, CVV, or bank login.
struct CardFormView: View {
    let account: PayAccount?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var institution = ""
    @State private var type = "debit"
    @State private var last4 = ""
    @State private var balanceText = ""
    @State private var limitText = ""
    @State private var dueDayText = ""
    @State private var confirmDelete = false
    @State private var step = 1

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        (last4.isEmpty || (last4.count == 4 && last4.allSatisfy(\.isNumber)))
    }

    private var typeOptions: [(value: String, title: String, detail: String, icon: String)] {
        [("debit", "Debit card", "Balance comes from your account", "creditcard"),
         ("credit", "Credit card", "Track limit left and due day", "creditcard.fill"),
         ("checking", "Account", "Bank account without a card", "building.columns"),
         ("cash", "Cash", "Wallet money you track yourself", "banknote")]
    }

    var body: some View {
        NavigationStack {
            Group {
            if account == nil && step == 1 {
                VStack(alignment: .leading, spacing: 14) {
                    Text("What are you adding?")
                        .font(.title3.bold()).foregroundStyle(PayTheme.textPrimary)
                    Text("Step 1 of 2 — pick a type. Only the last 4 digits are ever saved; never a full card number, PIN, or CVV.")
                        .font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                    ForEach(Array(typeOptions.enumerated()), id: \.offset) { _, option in
                        Button {
                            type = option.value
                            withAnimation { step = 2 }
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(PayTheme.emeraldSoft).frame(width: 44, height: 44)
                                    Image(systemName: option.icon).foregroundStyle(PayTheme.orange)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.title).font(.subheadline.bold()).foregroundStyle(PayTheme.textPrimary)
                                    Text(option.detail).font(.caption).foregroundStyle(PayTheme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(PayTheme.textMuted)
                            }
                            .padding(12)
                            .background(PayTheme.surfaceGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(PayTheme.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
                .padding(20)
                .payScreenBackground()
                .navigationTitle("Add card")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            } else {
            Form {
                Section("Card") {
                    TextField("Card name (e.g. BCA Debit)", text: $name)
                    TextField("Bank / institution", text: $institution)
                    Picker("Type", selection: $type) {
                        Text("Debit").tag("debit")
                        Text("Credit").tag("credit")
                        Text("Account").tag("checking")
                        Text("Cash").tag("cash")
                    }
                    TextField("Last 4 digits (optional)", text: $last4)
                        .keyboardType(.numberPad)
                    Text("Only the last 4 digits are saved. Never enter a full card number, PIN, or CVV.")
                        .font(.caption).foregroundStyle(PayTheme.textSecondary)
                }
                Section(type == "credit" ? "Limit" : "Balance") {
                    if type == "credit" {
                        TextField("Credit limit (IDR)", text: $limitText).keyboardType(.numberPad)
                        TextField("Due day of month (1-31, optional)", text: $dueDayText).keyboardType(.numberPad)
                    } else {
                        TextField("Balance (IDR)", text: $balanceText).keyboardType(.numberPad)
                    }
                }
                if account != nil {
                    Section {
                        Button("Delete card", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(account == nil ? "Add card" : "Edit card")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(account == nil && step == 2 ? "Back" : "Cancel") {
                        if account == nil && step == 2 {
                            withAnimation { step = 1 }
                        } else {
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!isValid)
                }
            }
            .onAppear(perform: load)
            .confirmationDialog("Delete this card? Transactions stay in your history.",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete card", role: .destructive) {
                    if let account { modelContext.delete(account) }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            }
            }
        }
    }

    private func load() {
        guard let account else { return }
        name = account.name
        institution = account.institution
        type = ["debit", "credit", "checking", "cash"].contains(account.type) ? account.type : "debit"
        last4 = account.last4
        balanceText = account.balance == 0 ? "" : String(Int(account.balance))
        limitText = account.creditLimit == 0 ? "" : String(Int(account.creditLimit))
        dueDayText = account.dueDay == 0 ? "" : String(account.dueDay)
    }

    private func number(_ text: String) -> Double {
        Double(text.filter(\.isNumber)) ?? 0
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespaces)
        let cleanInstitution = institution.trimmingCharacters(in: .whitespaces)
        let cleanLast4 = String(last4.filter(\.isNumber).suffix(4))
        if let account {
            account.name = cleanName
            account.institution = cleanInstitution
            account.type = type
            account.last4 = cleanLast4
            account.balance = number(balanceText)
            account.creditLimit = type == "credit" ? number(limitText) : 0
            account.dueDay = type == "credit" ? min(max(Int(dueDayText) ?? 0, 0), 31) : 0
            account.isDemo = false
        } else {
            modelContext.insert(PayAccount(
                name: cleanName,
                institution: cleanInstitution.isEmpty ? cleanName : cleanInstitution,
                type: type,
                balance: number(balanceText),
                currencyCode: "IDR",
                last4: cleanLast4,
                creditLimit: type == "credit" ? number(limitText) : 0,
                dueDay: type == "credit" ? min(max(Int(dueDayText) ?? 0, 0), 31) : 0))
        }
        dismiss()
    }
}
