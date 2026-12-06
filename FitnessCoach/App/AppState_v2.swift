// AppState.swift — v2
// Added: .coach tab for AI chatbot

import SwiftUI
import Combine

final class AppState: ObservableObject {

    @Published var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(
                hasCompletedOnboarding,
                forKey: "hasCompletedOnboarding")
        }
    }
    @Published var selectedTab: AppTab    = .home
    @Published var activeWorkoutSession: WorkoutSession? = nil
    @Published var isWorkoutSessionActive: Bool = false
    @Published var showingError: Bool  = false
    @Published var errorMessage: String = ""

    init() {
        self.hasCompletedOnboarding =
            UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    }

    func startWorkout(_ session: WorkoutSession) {
        activeWorkoutSession  = session
        isWorkoutSessionActive = true
    }
    func endWorkout() {
        activeWorkoutSession  = nil
        isWorkoutSessionActive = false
    }
    func showError(_ message: String) {
        errorMessage  = message
        showingError  = true
    }
}

// MARK: - AppTab — Added .coach
enum AppTab: String, CaseIterable {
    case home     = "Home"
    case workouts = "Programs"
    case coach    = "AI Coach"
    case progress = "Progress"
    case profile  = "Profile"

    var icon: String {
        switch self {
        case .home:     return "house.fill"
        case .workouts: return "dumbbell.fill"
        case .coach:    return "brain.head.profile"
        case .progress: return "chart.bar.fill"
        case .profile:  return "person.fill"
        }
    }

    var inactiveIcon: String {
        switch self {
        case .home:     return "house"
        case .workouts: return "dumbbell"
        case .coach:    return "brain.head.profile"
        case .progress: return "chart.bar"
        case .profile:  return "person"
        }
    }
}
