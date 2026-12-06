// FitnessCoachApp.swift
// Entry point for the Fitness Coach iOS App
// Architecture: MVVM | Framework: SwiftUI | iOS 16+
// Color Theme: Black / Red / White (Manchester United inspired)

import SwiftUI

@main
struct FitnessCoachApp: App {

    // MARK: - App-level State
    @StateObject private var appState = AppState()
    @StateObject private var healthManager = HealthKitManager()
    @StateObject private var userViewModel = UserViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if appState.hasCompletedOnboarding {
                    MainTabView()
                        .environmentObject(appState)
                        .environmentObject(healthManager)
                        .environmentObject(userViewModel)
                } else {
                    OnboardingView()
                        .environmentObject(appState)
                        .environmentObject(userViewModel)
                }
            }
            .preferredColorScheme(.dark)
            .tint(AppTheme.primaryRed)
            .background(Color.black.ignoresSafeArea())
            .task {
            await healthManager.requestAuthorization()
            BackendDiscovery.shared.start()
        }
            .onAppear {
                // Force UIWindow background to black — prevents white bleed on home
                // indicator zone and tab-switch flash that SwiftUI layer can't prevent.
                for scene in UIApplication.shared.connectedScenes {
                    guard let ws = scene as? UIWindowScene else { continue }
                    ws.windows.forEach { $0.backgroundColor = .black }
                }
            }
        }
    }
}
