import SwiftUI
import SwiftData
import UserNotifications

/// Shows automation notifications as a banner even while Leftledger is open.
final class LeftledgerNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = LeftledgerNotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
}

@main
struct LeftledgerApp: App {
    @AppStorage("leftledger.hasOnboarded") private var hasOnboarded = false

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([TransactionRecord.self, AccountRecord.self, BudgetRecord.self,
                             SubscriptionRecord.self, MerchantRule.self, BankConnection.self])
        // Local-only storage for this build.
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false,
                                        cloudKitDatabase: .none)
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            UserDefaults.standard.set(false, forKey: "leftledger.storageRecoveryMode")
            return container
        } catch {
            // Never crash-loop or silently erase the on-disk store. Fall
            // back to memory-only for this launch and surface a recovery
            // warning in the UI; existing store files are left untouched.
            UserDefaults.standard.set(true, forKey: "leftledger.storageRecoveryMode")
            let memoryConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true,
                                                  cloudKitDatabase: .none)
            // In-memory container creation has no disk/migration failure
            // mode; if it somehow fails there is no safe UI to present.
            return try! ModelContainer(for: schema, configurations: [memoryConfig])
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(sharedModelContainer)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    // Automation receipt: leftledger://log-payment?... — sent by the
                    // user's own Shortcuts automation (see AutomationService).
                    // Ignored unless Automation is turned on in the app.
                    Task { @MainActor in await handleAutomationURL(url) }
                }
                .task {
                    UNUserNotificationCenter.current().delegate = LeftledgerNotificationDelegate.shared
                    // No app lock (owner decision 17 Dec 2026): process any
                    // queued automation payment right away on launch.
                    await processPendingAutomation()
                }
        }
    }

    // MARK: - Automation receiving

    @MainActor
    private func handleAutomationURL(_ url: URL) async {
        guard UserDefaults.standard.bool(forKey: "leftledger.automationEnabled") else { return }
        guard let payment = AutomationService.parse(url: url) else { return }
        await processPayment(payment)
    }

    @MainActor
    private func processPendingAutomation() async {
        guard UserDefaults.standard.bool(forKey: "leftledger.automationEnabled"),
              let payment = AutomationService.loadPendingPayment() else {
            AutomationService.clearPending()
            return
        }
        AutomationService.clearPending()
        await processPayment(payment)
    }

    @MainActor
    private func processPayment(_ payment: AutomationPayment) async {
        let context = sharedModelContainer.mainContext
        let existing = (try? context.fetch(FetchDescriptor<TransactionRecord>())) ?? []
        let learned = (try? context.fetch(FetchDescriptor<MerchantRule>())) ?? []
        let accounts = (try? context.fetch(FetchDescriptor<AccountRecord>())) ?? []
        let budgets = (try? context.fetch(FetchDescriptor<BudgetRecord>())) ?? []
        let result = AutomationService.receive(payment, context: context, existing: existing,
                                               learned: learned, accounts: accounts, budgets: budgets)
        if result.outcome == .inserted {
            NotificationService.notifyPayment(title: result.notificationTitle, body: result.notificationBody)
        }
    }
}
