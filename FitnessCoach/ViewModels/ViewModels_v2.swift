// ViewModels.swift — v2: dynamic firstName, clean timer with stop

import Foundation
import SwiftUI
import Combine

// MARK: - HomeViewModel
@MainActor
final class HomeViewModel: ObservableObject {

    private let healthManager: HealthKitManager
    private var cancellables = Set<AnyCancellable>()

    @Published var dailyStats: DailyStats     = .sample
    @Published var calorieConsumed: Int       = 553
    @Published var calorieGoal: Int           = 2400
    @Published var recommendedPrograms: [WorkoutProgram] = []
    @Published var isLoading: Bool            = false
    @Published var greeting: String           = ""
    @Published var currentDate: String        = ""

    // ✅ FIX: firstName dari UserDefaults (disimpan saat onboarding)
    var firstName: String {
        let saved = UserDefaults.standard.string(forKey: "userName") ?? ""
        let first = saved.split(separator: " ").first.map(String.init) ?? saved
        return first.isEmpty ? "Athlete" : first
    }

    var calorieRemaining: Int  { max(0, calorieGoal - calorieConsumed) }
    var calorieBurned: Int     { Int(dailyStats.activeCaloriesBurned) }
    var progressPercent: Double {
        Double(calorieConsumed + calorieBurned) / Double(calorieGoal)
    }

    init(healthManager: HealthKitManager) {
        self.healthManager = healthManager
        setupBindings()
        loadContent()
    }

    private func setupBindings() {
        healthManager.$todaySteps
            .combineLatest(
                healthManager.$todayActiveCalories,
                healthManager.$currentHeartRate,
                healthManager.$todaySleepHours
            )
            .map { steps, active, hr, sleep in
                DailyStats(
                    date: Date(),
                    steps: steps,
                    activeCaloriesBurned: active,
                    restingCalories: 1847,
                    heartRateBPM: hr == 0 ? 74 : hr,
                    sleepHours: sleep == 0 ? 7.3 : sleep,
                    workoutsCompleted: 1
                )
            }
            .receive(on: DispatchQueue.main)
            .assign(to: &$dailyStats)
    }

    private func loadContent() {
        greeting     = makeGreeting()
        currentDate  = makeDate()
        recommendedPrograms = Array(WorkoutProgram.samplePrograms.prefix(4))
    }

    private func makeGreeting() -> String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 0..<12:  return "Good Morning 💪"
        case 12..<17: return "Good Afternoon 🔥"
        default:      return "Good Evening 🌙"
        }
    }

    private func makeDate() -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, d MMMM yyyy"
        return f.string(from: Date())
    }

    func addCalories(_ amount: Int) {
        calorieConsumed = min(calorieGoal, calorieConsumed + amount)
    }

    func refreshData() async {
        isLoading = true
        await healthManager.fetchAllTodayData()
        isLoading = false
    }
}

// MARK: - WorkoutViewModel
final class WorkoutViewModel: ObservableObject {

    @Published var allPrograms: [WorkoutProgram]      = WorkoutProgram.samplePrograms
    @Published var filteredPrograms: [WorkoutProgram] = WorkoutProgram.samplePrograms
    @Published var selectedCategory: WorkoutCategory? = nil
    @Published var searchText: String                 = ""
    @Published var selectedProgram: WorkoutProgram?   = nil
    @Published var showProgramDetail: Bool            = false
    @Published var activeSession: WorkoutSession?     = nil
    @Published var isWorkoutActive: Bool              = false
    @Published var sessionElapsed: Int                = 0

    // MARK: - AI Recommendation (Ninjas API)
    @Published var recommendedPlan: WorkoutPlan?      = nil
    @Published var isLoadingRecommendation: Bool      = false
    @Published var recommendationError: String?       = nil
    @Published var selectedIntensity: WorkoutIntensity = .moderate

    private let engine = WorkoutRecommendationEngine()
    private var sessionTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    var categories: [WorkoutCategory] { WorkoutCategory.allCases }

    init() {
        $searchText
            .combineLatest($selectedCategory)
            .debounce(for: .milliseconds(200), scheduler: DispatchQueue.main)
            .sink { [weak self] text, cat in
                self?.applyFilters(text: text, category: cat)
            }
            .store(in: &cancellables)
    }

    private func applyFilters(text: String, category: WorkoutCategory?) {
        var result = allPrograms
        if let cat = category {
            result = result.filter { $0.category == cat }
        }
        if !text.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(text) ||
                $0.trainerName.localizedCaseInsensitiveContains(text)
            }
        }
        filteredPrograms = result
    }

    func selectCategory(_ cat: WorkoutCategory) {
        selectedCategory = selectedCategory == cat ? nil : cat
    }

    func openProgram(_ program: WorkoutProgram) {
        selectedProgram  = program
        showProgramDetail = true
    }

    func startSession(for program: WorkoutProgram) {
        let session      = WorkoutSession(program: program)
        activeSession    = session
        isWorkoutActive  = true
        startSessionTimer()
    }

    // ✅ FIX: Stop timer properly
    func endSession() {
        sessionTimer?.invalidate()
        sessionTimer    = nil
        activeSession   = nil
        isWorkoutActive = false
        sessionElapsed  = 0
    }

    // ✅ FIX: Pause/Resume support
    func pauseSession() {
        sessionTimer?.invalidate()
        sessionTimer = nil
    }

    func resumeSession() {
        guard isWorkoutActive else { return }
        startSessionTimer(resetElapsed: false)
    }

    func nextExercise() {
        guard var session = activeSession else { return }
        if session.currentExerciseIndex < session.program.exercises.count - 1 {
            session.completedExercises.append(
                session.program.exercises[session.currentExerciseIndex].id
            )
            session.currentExerciseIndex += 1
            session.currentSet = 1
            activeSession = session
        } else {
            endSession()
        }
    }

    // MARK: - AI Recommendation

    /// Calls WorkoutRecommendationEngine → Ninjas API to build a personalised plan.
    /// - Parameters:
    ///   - activeCalsBurned: today's active energy from HealthKit (kcal)
    ///   - weightKg: user body weight in kg (used for calorie estimates)
    func fetchRecommendation(activeCalsBurned: Double, weightKg: Double) {
        guard !isLoadingRecommendation else { return }
        isLoadingRecommendation = true
        recommendationError = nil
        recommendedPlan = nil

        let input = RecommendationInput(
            targetCalories: 500,
            activeEnergyBurned: activeCalsBurned,
            availableMinutes: 30,
            preferredIntensity: selectedIntensity,
            bodyWeightPounds: weightKg * 2.20462,
            recentSessions: []
        )

        Task {
            let plan = await engine.recommend(for: input)
            await MainActor.run {
                self.recommendedPlan = plan
                self.isLoadingRecommendation = false
            }
        }
    }

    func clearRecommendation() {
        recommendedPlan = nil
        recommendationError = nil
    }

    private func startSessionTimer(resetElapsed: Bool = true) {
        sessionTimer?.invalidate()
        if resetElapsed { sessionElapsed = 0 }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.sessionElapsed += 1
        }
        RunLoop.main.add(t, forMode: .common)
        sessionTimer = t
    }

    var sessionElapsedFormatted: String {
        let m = sessionElapsed / 60
        let s = sessionElapsed % 60
        return String(format: "%02d:%02d", m, s)
    }
}

// MARK: - FitnessProgressViewModel
@MainActor
final class FitnessProgressViewModel: ObservableObject {

    private let healthManager: HealthKitManager
    private var cancellables = Set<AnyCancellable>()

    @Published var weeklyCalories: [Double]    = [340, 520, 280, 610, 445, 320, 0]
    @Published var weeklySteps: [Int]          = [7200, 9100, 6400, 11000, 8500, 8432, 0]
    @Published var currentStreak: Int          = 14
    @Published var totalWorkouts: Int          = 42
    @Published var totalCaloriesBurned: Int    = 18420
    @Published var achievements: [Achievement] = Achievement.all
    @Published var selectedPeriod: StatsPeriod = .week

    enum StatsPeriod: String, CaseIterable {
        case week  = "Week"
        case month = "Month"
        case year  = "Year"
    }

    var weeklyWorkoutsCount: Int { 4 }
    var weeklyTotalCals: Int     { Int(weeklyCalories.reduce(0, +)) }
    var weeklyTotalSteps: Int    { weeklySteps.reduce(0, +) }
    var weeklyActiveMinutes: Int { 180 }
    var maxCalories: Double      { weeklyCalories.max() ?? 1 }

    var dayLabels: [String] {
        let cal = Calendar.current
        let fmt = DateFormatter()
        fmt.dateFormat = "EEE"
        return (0..<7).reversed().map { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: Date())!
            return fmt.string(from: d)
        }
    }

    init(healthManager: HealthKitManager) {
        self.healthManager = healthManager
        healthManager.$weeklyCalories
            .filter { !$0.allSatisfy { $0 == 0 } }
            .receive(on: DispatchQueue.main)
            .assign(to: &$weeklyCalories)
    }

    var earnedAchievements: [Achievement] { achievements.filter(\.isEarned) }
    var lockedAchievements: [Achievement] { achievements.filter { !$0.isEarned } }
}

// MARK: - UserViewModel
@MainActor
final class UserViewModel: ObservableObject {

    private enum Keys {
        static let user          = "savedUser"
        static let healthSync    = "healthSyncEnabled"
        static let notifications = "notificationsEnabled"
        static let darkMode      = "darkModeEnabled"
    }

    @Published var user: User = .sample {
        didSet {
            saveUser()
            // ✅ Sync nama ke UserDefaults supaya HomeViewModel bisa baca
            UserDefaults.standard.set(user.name, forKey: "userName")
        }
    }
    @Published var healthSyncEnabled: Bool = true {
        didSet { UserDefaults.standard.set(healthSyncEnabled, forKey: Keys.healthSync) }
    }
    @Published var notificationsEnabled: Bool = true {
        didSet { UserDefaults.standard.set(notificationsEnabled, forKey: Keys.notifications) }
    }
    @Published var darkModeEnabled: Bool = true {
        didSet { UserDefaults.standard.set(darkModeEnabled, forKey: Keys.darkMode) }
    }
    @Published var showingEditProfile: Bool  = false
    @Published var showingCalorieEditor: Bool = false

    init() { loadUser() }

    var initials: String {
        user.name.split(separator: " ")
            .compactMap(\.first).map(String.init)
            .joined().uppercased()
    }

    func updateCalorieGoal(_ goal: Int) { user.dailyCalorieGoal = goal }

    private func saveUser() {
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: Keys.user)
        }
    }

    private func loadUser() {
        guard
            let data  = UserDefaults.standard.data(forKey: Keys.user),
            let saved = try? JSONDecoder().decode(User.self, from: data)
        else { return }
        user = saved
        UserDefaults.standard.set(saved.name, forKey: "userName")
    }

    func signOut(appState: AppState) {
        UserDefaults.standard.set(false, forKey: "hasCompletedOnboarding")
        appState.hasCompletedOnboarding = false
    }
}
