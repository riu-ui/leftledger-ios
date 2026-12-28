import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Body is split into small sub-views: the single-expression version
/// hit a compiler type-check timeout (run #22, TransactionsView.swift:34).
struct TransactionsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TransactionRecord.date, order: .reverse) private var transactions: [TransactionRecord]
    @Query private var rules: [MerchantRule]
    @State private var search = ""
    @State private var filter: LedgerCategory? = nil
    @State private var showImporter = false
    @State private var editingTx: TransactionRecord? = nil
    @State private var showReceiptScan = false

    private struct DayGroup: Identifiable {
        let day: Date
        let items: [TransactionRecord]
        var id: Date { day }
        var total: Double {
            var sum: Double = 0
            for item in items { sum += item.signedAmount }
            return sum
        }
    }

    private var filtered: [TransactionRecord] {
        var result: [TransactionRecord] = []
        for tx in transactions {
            let matchesFilter: Bool = (filter == nil) || (tx.category == filter)
            let matchesSearch: Bool = search.isEmpty
                || tx.merchant.localizedCaseInsensitiveContains(search)
                || tx.rawDescription.localizedCaseInsensitiveContains(search)
            if matchesFilter && matchesSearch { result.append(tx) }
        }
        return result
    }

    private var groupedByDay: [DayGroup] {
        let cal: Calendar = Calendar.current
        var buckets: [Date: [TransactionRecord]] = [:]
        for tx in filtered {
            let day: Date = cal.startOfDay(for: tx.date)
            buckets[day, default: []].append(tx)
        }
        let days: [Date] = buckets.keys.sorted(by: >)
        var groups: [DayGroup] = []
        for day in days {
            groups.append(DayGroup(day: day, items: buckets[day] ?? []))
        }
        return groups
    }

    private func dayLabel(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "Today" }
        if Calendar.current.isDateInYesterday(day) { return "Yesterday" }
        return day.shortDateLabel
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Transactions")
                .ledgerNavBar()
                .toolbar { toolbarContent }
                .sheet(isPresented: $showReceiptScan) { ReceiptScanView() }
                .sheet(isPresented: $showImporter) { ImportSheetView() }
                .sheet(item: $editingTx) { tx in TransactionDetailView(tx: tx) }
        }
    }

    @ViewBuilder
    private var content: some View {
        VStack(spacing: 0) {
            filterChips
            if filtered.isEmpty {
                emptyState
            } else {
                transactionList
            }
        }
        .searchable(text: $search, prompt: "Search merchant or description")
    }

    @ViewBuilder
    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(nil, label: "All")
                ForEach(LedgerCategory.allCases) { cat in
                    filterChip(cat, label: cat.displayName)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        let hasNone: Bool = transactions.isEmpty
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "doc.viewfinder")
                .font(.largeTitle)
                .foregroundStyle(LedgerTheme.orange)
            Text(hasNone ? "No transactions yet" : "Nothing matches")
                .font(.headline)
                .foregroundStyle(LedgerTheme.textPrimary)
            Text(hasNone
                 ? "Scan a receipt or import a statement — Leftledger categorises it for you."
                 : "Try a different search or category filter.")
                .font(.subheadline)
                .foregroundStyle(LedgerTheme.textSecondary)
                .multilineTextAlignment(.center)
            if hasNone { emptyStateActions }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var emptyStateActions: some View {
        HStack(spacing: 10) {
            Button("Scan receipt") { showReceiptScan = true }
                .buttonStyle(.borderedProminent)
                .tint(LedgerTheme.emerald)
                .foregroundStyle(.black)
            Button("Import statement") { showImporter = true }
                .buttonStyle(.bordered)
                .tint(LedgerTheme.orange)
        }
    }

    @ViewBuilder
    private var transactionList: some View {
        List {
            ForEach(groupedByDay) { group in
                daySection(group)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(LedgerAuroraBackground())
    }

    @ViewBuilder
    private func daySection(_ group: DayGroup) -> some View {
        Section {
            ForEach(group.items) { tx in
                transactionRow(tx)
            }
        } header: {
            dayHeader(group)
        }
    }

    @ViewBuilder
    private func dayHeader(_ group: DayGroup) -> some View {
        HStack {
            Text(dayLabel(group.day))
            Spacer()
            Text(group.total.asCurrency())
                .font(.caption.bold())
                .foregroundStyle(LedgerTheme.taupe)
        }
        .foregroundStyle(LedgerTheme.textMuted)
    }

    @ViewBuilder
    private func transactionRow(_ tx: TransactionRecord) -> some View {
        TransactionRowView(tx: tx)
            .listRowBackground(Color.white.opacity(0.05))
            .contentShape(Rectangle())
            .onTapGesture { editingTx = tx }
            .swipeActions {
                Button(role: .destructive) {
                    context.delete(tx)
                    try? context.save()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button { showReceiptScan = true } label: {
                Image(systemName: "doc.viewfinder")
            }
            .accessibilityLabel("Scan receipt")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { showImporter = true } label: {
                Image(systemName: "tray.and.arrow.down")
            }
            .accessibilityLabel("Import statement")
        }
    }

    private func filterChip(_ cat: LedgerCategory?, label: String) -> some View {
        Button(label) {
            withAnimation { filter = cat }
        }
        .font(.caption.bold())
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(filter == cat ? LedgerTheme.emerald : LedgerTheme.surface)
        .foregroundStyle(filter == cat ? .black : LedgerTheme.textSecondary)
        .clipShape(Capsule())
    }
}

struct TransactionDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var rules: [MerchantRule]
    let tx: TransactionRecord
    @State private var selectedCategory: LedgerCategory

    init(tx: TransactionRecord) {
        self.tx = tx
        _selectedCategory = State(initialValue: tx.category)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Transaction") {
                    LabeledContent("Merchant", value: tx.merchant)
                    LabeledContent("Description", value: tx.rawDescription)
                    LabeledContent("Date", value: tx.date.shortDateLabel)
                    LabeledContent("Amount", value: (tx.kind == .income ? "+" : "−") + tx.amount.asCurrency(tx.currencyCode))
                    LabeledContent("Account", value: tx.accountName)
                }
                Section("Source & sync") {
                    LabeledContent("Source", value: tx.source.rawValue)
                    LabeledContent("Sync status", value: tx.syncStatus.rawValue)
                    LabeledContent("Fingerprint", value: String(tx.fingerprint.prefix(24)) + "…")
                }
                Section("Category — correcting this teaches Leftledger") {
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(LedgerCategory.allCases) { c in Text(c.displayName).tag(c) }
                    }
                    .pickerStyle(.navigationLink)
                    Text("Future imports from \(tx.merchant) will use this category automatically.")
                        .font(.caption).foregroundStyle(LedgerTheme.textSecondary)
                }
            }
            .navigationTitle("Details")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if selectedCategory != tx.category {
                            tx.categoryRaw = selectedCategory.rawValue
                            ImportService.recordCorrection(merchant: tx.merchant, category: selectedCategory, context: context, existingRules: rules)
                        }
                        try? context.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Close", action: { dismiss() }) }
            }
        }
    }
}

// MARK: - Import sheet (CSV / XLSX / PDF — the primary ingestion path)

struct ImportSheetView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \TransactionRecord.date, order: .reverse) private var transactions: [TransactionRecord]
    @Query private var rules: [MerchantRule]
    @State private var showPicker = false
    @State private var resultMessage: String? = nil
    @State private var isImporting = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Import a bank statement")
                    .font(.title2.bold()).foregroundStyle(LedgerTheme.textPrimary)
                Text("Choose a CSV, XLSX or PDF statement downloaded from your bank. Leftledger categorises each row, detects duplicates, and shows the source and sync status of every transaction.")
                    .font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
                VStack(alignment: .leading, spacing: 10) {
                    Label("CSV — most reliable, works with almost every bank", systemImage: "tablecells")
                    Label("XLSX — first sheet, header row detected automatically", systemImage: "tablecells.badge.ellipsis")
                    Label("PDF — text-based statements; scanned/image PDFs cannot be read", systemImage: "doc.richtext")
                    Label("Duplicates are skipped, never imported twice", systemImage: "checkmark.shield")
                }
                .font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
                if let msg = resultMessage {
                    Text(msg).font(.subheadline).foregroundStyle(LedgerTheme.emerald).padding().background(LedgerTheme.emeraldSoft).clipShape(RoundedRectangle(cornerRadius: 12))
                }
                Spacer()
                Button {
                    showPicker = true
                } label: {
                    Label(isImporting ? "Importing…" : "Choose statement file", systemImage: "folder")
                        .frame(maxWidth: .infinity).padding()
                        .background(LedgerTheme.emerald).foregroundStyle(.black).font(.headline)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(isImporting)
                Button("Done", action: { dismiss() }).frame(maxWidth: .infinity).foregroundStyle(LedgerTheme.textSecondary)
            }
            .padding(24)
            .ledgerScreenBackground()
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.commaSeparatedText, .spreadsheet, .pdf], allowsMultipleSelection: false) { result in
                handlePicked(result)
            }
        }
    }

    private func handlePicked(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else {
            resultMessage = "No file selected."; return
        }
        isImporting = true
        Task { @MainActor in
            defer { isImporting = false }
            guard url.startAccessingSecurityScopedResource() else { resultMessage = "Could not access that file."; return }
            defer { url.stopAccessingSecurityScopedResource() }
            let fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard fileSize <= 25_000_000 else { resultMessage = "That file is over 25 MB — too large for a statement import."; return }
            guard let data = try? Data(contentsOf: url) else { resultMessage = "Could not read that file."; return }
            let ext = url.pathExtension.lowercased()
            let source: TransactionSource = ext == "xlsx" ? .xlsxImport : ext == "pdf" ? .pdfImport : .csvImport
            let parsed: ImportResult
            do {
                if ext == "xlsx" { parsed = try ImportService.importXLSX(data) }
                else if ext == "pdf" { parsed = ImportService.importPDF(data) }
                else { parsed = ImportService.importCSV(data) }
            } catch {
                resultMessage = "Import failed: \(error.localizedDescription)"; return
            }
            let applied = ImportService.applyImport(parsed, source: source, accountName: "Primary", context: context, existing: transactions, learned: rules)
            var msg = "Imported \(applied.inserted) transactions · \(applied.duplicates) duplicates skipped"
            if applied.needsReview > 0 { msg += " · \(applied.needsReview) need a category review" }
            if !parsed.errors.isEmpty { msg += "\n\(parsed.errors.prefix(3).joined(separator: "\n"))" }
            resultMessage = msg
        }
    }
}
