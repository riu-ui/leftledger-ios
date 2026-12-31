import SwiftUI
import SwiftData

struct ContentView: View {
    @AppStorage("leftledger.hasOnboarded") private var hasOnboarded = false
    @State private var showOnboarding = false
    @State private var showSplash = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        MainTabView()
            .overlay { privacyCover }
            .overlay { splashCover }
            .ledgerScreenBackground()
            .task { await finishSplash() }
            .sheet(isPresented: $showOnboarding) {
                OnboardingView {
                    hasOnboarded = true
                    showOnboarding = false
                }
            }
    }

    @ViewBuilder
    private var privacyCover: some View {
        if scenePhase != .active {
            ZStack {
                LedgerTheme.background.ignoresSafeArea()
                Image(systemName: "lock.shield.fill")
                    .font(.largeTitle).foregroundStyle(LedgerTheme.emerald)
            }
        }
    }

    @ViewBuilder
    private var splashCover: some View {
        if showSplash {
            SplashView()
                .transition(.opacity)
                .zIndex(1)
        }
    }

    private func finishSplash() async {
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        withAnimation(.easeOut(duration: 0.3)) { showSplash = false }
        if !hasOnboarded { showOnboarding = true }
    }
}

struct MainTabView: View {
    @AppStorage("leftledger.storageRecoveryMode") private var storageRecoveryMode = false

    var body: some View {
        VStack(spacing: 0) {
            if storageRecoveryMode {
                Text("Storage recovery mode: Leftledger could not open its saved database, so this launch is using temporary memory. Existing saved files were not erased. Restart the app; if this keeps happening, contact Support before deleting anything.")
                    .font(.caption.bold())
                    .foregroundStyle(.black)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(Color.yellow)
            }
            // Five tabs max: eight tabs collapse into iOS's cramped "More"
            // overflow and hide half the app. Secondary screens live in
            // MoreView as clear, labelled rows instead.
            TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
            TransactionsView()
                .tabItem { Label("Activity", systemImage: "list.bullet.rectangle") }
            AnalyticsView()
                .tabItem { Label("Analytics", systemImage: "chart.bar.fill") }
            BudgetsView()
                .tabItem { Label("Budgets", systemImage: "wallet.pass") }
            MoreView()
                .tabItem { Label("More", systemImage: "ellipsis.circle.fill") }
            }
        }
        .tint(LedgerTheme.emerald)
        .toolbarBackground(.ultraThinMaterial, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}

struct OnboardingView: View {
    var done: () -> Void
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text("Welcome to Leftledger")
                    .font(.largeTitle.bold())
                    .foregroundStyle(LedgerTheme.textPrimary)
                Text("Private, local-first finance. No account, no bank login, and your records stay on this iPhone.")
                    .foregroundStyle(LedgerTheme.textSecondary)
                ForEach([
                    ("tray.and.arrow.down.fill", "Import a statement", "CSV, XLSX or PDF — categorised and deduplicated automatically."),
                    ("iphone", "Stays on this iPhone", "Your records never leave this device. There is no account and no server."),
                    ("sparkles", "Local insights", "Insights are computed on your iPhone from your own records."),
                    ("lock.shield", "No bank login", "Import statements you download yourself. Leftledger never asks for a banking password, PIN or OTP."),
                    ("bolt.fill", "Automatic notifications", "Pay with Apple Pay and Leftledger can log it and notify you — set up once in Shortcuts, under More → Cards & import → Automation. It only receives payments you route to it."),
                ], id: \.1) { icon, title, body in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: icon).foregroundStyle(LedgerTheme.emerald).font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).bold().foregroundStyle(LedgerTheme.textPrimary)
                            Text(body).font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
                        }
                    }
                }
                Spacer()
                Button("Get started", action: done)
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    .background(LedgerTheme.emerald).foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(24)
            .ledgerScreenBackground()
        }
    }
}

/// Secondary screens, grouped by task with a one-line explanation each,
/// so nothing is hidden behind an unlabelled tab or icon.
struct MoreView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    moreRow(title: "Subscriptions",
                            subtitle: "Recurring charges detected from your history",
                            icon: "repeat") { SubscriptionsView() }
                    moreRow(title: "Assistant",
                            subtitle: "Local insights from your own records",
                            icon: "sparkles") { AIAssistantView() }
                    moreRow(title: "Cards & import",
                            subtitle: "Your cards, statement import and automation",
                            icon: "link") { IntegrationsView() }
                    moreRow(title: "Settings",
                            subtitle: "Privacy, automation, demo and delete data",
                            icon: "gearshape") { SettingsView() }
                }
                .padding()
            }
            .background(LedgerAuroraBackground())
            .navigationTitle("More")
            .ledgerNavBar()
        }
    }

    private func moreRow<Destination: View>(title: String, subtitle: String, icon: String,
                                            @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(LedgerTheme.emeraldSoft).frame(width: 48, height: 48)
                    Image(systemName: icon).font(.title3).foregroundStyle(LedgerTheme.orange)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(LedgerTheme.textPrimary)
                    Text(subtitle).font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold()).foregroundStyle(LedgerTheme.textMuted)
            }
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .ledgerCard()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title). \(subtitle)")
    }
}
