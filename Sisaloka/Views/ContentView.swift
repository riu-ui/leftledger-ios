import SwiftUI
import SwiftData

struct ContentView: View {
    @EnvironmentObject private var auth: BiometricAuthService
    @AppStorage("payflow.hasOnboarded") private var hasOnboarded = false
    @AppStorage("payflow.requireBiometrics") private var requireBiometrics = true
    @State private var showOnboarding = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if requireBiometrics && !auth.isUnlocked {
                LockScreenView()
            } else {
                MainTabView()
            }
        }
        .overlay {
            if scenePhase != .active {
                ZStack {
                    PayTheme.background.ignoresSafeArea()
                    Image(systemName: "lock.shield.fill")
                        .font(.largeTitle).foregroundStyle(PayTheme.emerald)
                }
            }
        }
        .payScreenBackground()
        .onAppear {
            auth.refreshBiometryType()
            if !requireBiometrics { auth.isUnlocked = true }
            if !hasOnboarded && (!requireBiometrics || auth.isUnlocked) { showOnboarding = true }
        }
        .onChange(of: auth.isUnlocked) { _, unlocked in
            if unlocked && !hasOnboarded { showOnboarding = true }
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView {
                hasOnboarded = true
                showOnboarding = false
            }
        }
        .task {
            if requireBiometrics && !auth.isUnlocked {
                _ = await auth.authenticate()
            }
        }
    }
}

struct MainTabView: View {
    @AppStorage("sisaloka.storageRecoveryMode") private var storageRecoveryMode = false

    var body: some View {
        VStack(spacing: 0) {
            if storageRecoveryMode {
                Text("Storage recovery mode: Sisaloka could not open its saved database, so this launch is using temporary memory. Existing saved files were not erased. Restart the app; if this keeps happening, contact Support before deleting anything.")
                    .font(.caption.bold())
                    .foregroundStyle(.black)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(Color.yellow)
            }
            TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
            TransactionsView()
                .tabItem { Label("Transactions", systemImage: "list.bullet.rectangle") }
            AnalyticsView()
                .tabItem { Label("Analytics", systemImage: "chart.bar.fill") }
            BudgetsView()
                .tabItem { Label("Budgets", systemImage: "wallet.pass") }
            SubscriptionsView()
                .tabItem { Label("Subscriptions", systemImage: "repeat") }
            AIAssistantView()
                .tabItem { Label("Assistant", systemImage: "sparkles") }
            IntegrationsView()
                .tabItem { Label("Integrations", systemImage: "link") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
            }
        }
        .tint(PayTheme.emerald)
        .toolbarBackground(PayTheme.surfaceElevated, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}

struct LockScreenView: View {
    @EnvironmentObject private var auth: BiometricAuthService
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 56))
                .foregroundStyle(PayTheme.emerald)
            Text("Sisaloka")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .tracking(4)
                .foregroundStyle(PayTheme.textPrimary)
            Text("Your finances are locked.\nAuthenticate with \(auth.biometryType) to continue.")
                .multilineTextAlignment(.center)
                .foregroundStyle(PayTheme.textSecondary)
            Button {
                Task { _ = await auth.authenticate() }
            } label: {
                Label("Unlock with \(auth.biometryType)", systemImage: "faceid")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(PayTheme.emerald)
                    .foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 32)
            if let err = auth.lastError {
                Text(err).font(.caption).foregroundStyle(PayTheme.danger).padding(.horizontal)
            }
            Spacer()
            Text("Local-first · No banking passwords stored · Face ID only")
                .font(.caption)
                .foregroundStyle(PayTheme.textMuted)
        }
        .overlay {
            if scenePhase != .active {
                ZStack {
                    PayTheme.background.ignoresSafeArea()
                    Image(systemName: "lock.shield.fill")
                        .font(.largeTitle).foregroundStyle(PayTheme.emerald)
                }
            }
        }
        .payScreenBackground()
    }
}

struct OnboardingView: View {
    var done: () -> Void
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text("Welcome to Sisaloka")
                    .font(.largeTitle.bold())
                    .foregroundStyle(PayTheme.textPrimary)
                Text("Private, local-first finance. No account, no bank login, and your records stay on this iPhone.")
                    .foregroundStyle(PayTheme.textSecondary)
                ForEach([
                    ("tray.and.arrow.down.fill", "Import a statement", "CSV, XLSX or PDF — categorised and deduplicated automatically."),
                    ("faceid", "Protected by Face ID", "The app locks whenever it leaves the screen."),
                    ("sparkles", "Local insights", "Insights are computed on your iPhone from your own records."),
                    ("lock.shield", "No bank login", "Import statements you download yourself. Sisaloka never asks for a banking password, PIN or OTP."),
                    ("bolt.fill", "Automatic notifications", "Pay with Apple Pay and Sisaloka can log it and notify you — set up once in Shortcuts, under Integrations → Automation. It only receives payments you route to it."),
                ], id: \.1) { icon, title, body in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: icon).foregroundStyle(PayTheme.emerald).font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).bold().foregroundStyle(PayTheme.textPrimary)
                            Text(body).font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                        }
                    }
                }
                Spacer()
                Button("Get started", action: done)
                    .font(.headline).frame(maxWidth: .infinity).padding()
                    .background(PayTheme.emerald).foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(24)
            .overlay {
            if scenePhase != .active {
                ZStack {
                    PayTheme.background.ignoresSafeArea()
                    Image(systemName: "lock.shield.fill")
                        .font(.largeTitle).foregroundStyle(PayTheme.emerald)
                }
            }
        }
        .payScreenBackground()
        }
    }
}
