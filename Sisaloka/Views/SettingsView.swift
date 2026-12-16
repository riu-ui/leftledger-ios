import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var auth: BiometricAuthService
    @Query(sort: \PayTransaction.date, order: .reverse) private var transactions: [PayTransaction]
    @Query private var accounts: [PayAccount]
    @Query private var budgets: [PayBudget]
    @Query private var subscriptions: [PaySubscription]
    @Query private var rules: [MerchantRule]
    @Query private var connections: [BankConnection]
    @AppStorage("payflow.requireBiometrics") private var requireBiometrics = true
    @AppStorage("payflow.automationEnabled") private var automationEnabled = false
    @AppStorage("payflow.automationNotifications") private var automationNotifications = true
    @State private var showAutomation = false
    @State private var showDeleteConfirm = false
    @State private var message: String? = nil

    private var demoLoaded: Bool {
        transactions.contains { $0.source == .demo }
            || accounts.contains(where: \.isDemo)
            || budgets.contains(where: \.isDemo)
            || subscriptions.contains(where: \.isDemo)
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Privacy & security") {
                    Toggle("Require Face ID / passcode on launch", isOn: $requireBiometrics)
                        .onChange(of: requireBiometrics) { _, required in
                            if !required { auth.isUnlocked = true }
                        }
                    HStack {
                        Text("Biometrics available")
                        Spacer()
                        Text(auth.biometryAvailable() ? auth.biometryType : "Not available on this device")
                            .foregroundStyle(PayTheme.textSecondary)
                    }
                    Text("Financial records stay on this iPhone. Leftledger has no account, no ads and no tracking, and never asks for a banking password, PIN or OTP.")
                        .font(.caption).foregroundStyle(PayTheme.textSecondary)
                    Link("Privacy Policy", destination: URL(string: "https://github.com/riu-ui/leftledger-ios/blob/main/docs/privacy.md")!)
                    Link("Support", destination: URL(string: "https://github.com/riu-ui/leftledger-ios/blob/main/docs/support.md")!)
                }

                Section("Automation — card payments") {
                    Toggle("Receive automations", isOn: $automationEnabled)
                    Toggle("Notify me for each payment", isOn: $automationNotifications)
                    Button("Set up Apple Pay / card notifications") { showAutomation = true }
                    Text("When on, Leftledger accepts payments your own Shortcuts automation routes to it and notifies you. It never reads other apps, SMS or notifications by itself.")
                        .font(.caption).foregroundStyle(PayTheme.textSecondary)
                }

                Section("Data") {
                    LabeledContent("Default currency", value: "IDR")
                    Button(demoLoaded ? "Demo data loaded" : "Load demo data") {
                        SampleData.loadDemo(context: context)
                        message = "Demo data loaded — every row is labelled Demo and can be deleted below."
                    }
                    .disabled(demoLoaded)
                    Button("Delete demo data", role: .destructive) {
                        SampleData.clearDemo(context: context, transactions: transactions)
                        message = "Demo data deleted."
                    }
                    Button("Delete ALL data", role: .destructive) { showDeleteConfirm = true }
                    if let m = message { Text(m).font(.caption).foregroundStyle(PayTheme.emerald) }
                }

                Section("About") {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Storage", value: "SwiftData, on-device")
                    LabeledContent("Transactions", value: "\(transactions.count)")
                    Text("Leftledger is a local-first personal finance tracker. It does not connect to banks, move money, or provide financial advice.")
                        .font(.caption).foregroundStyle(PayTheme.textSecondary)
                }
            }
            .navigationTitle("Settings")
            .payNavBar()
            .scrollContentBackground(.hidden)
            .background(PayTheme.background)
            .sheet(isPresented: $showAutomation) { AutomationView() }
            .alert("Delete all data?", isPresented: $showDeleteConfirm) {
                Button("Delete everything", role: .destructive) { deleteAllData() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes transactions, accounts, budgets, subscriptions, learned rules, connection metadata, automation history and app secrets on this device. This cannot be undone.")
            }
        }
    }

    private func deleteAllData() {
        for tx in transactions { context.delete(tx) }
        for account in accounts { context.delete(account) }
        for budget in budgets { context.delete(budget) }
        for subscription in subscriptions { context.delete(subscription) }
        for rule in rules { context.delete(rule) }
        for connection in connections { context.delete(connection) }
        try? context.save()
        KeychainService.deleteAll()
        AutomationService.clearPending()
        UserDefaults.standard.removeObject(forKey: AutomationService.lastReceivedKey)
        message = "All Leftledger data on this device was deleted."
    }
}
