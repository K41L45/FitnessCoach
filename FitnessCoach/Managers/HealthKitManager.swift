// HealthKitManager.swift
// Manages all Apple HealthKit read/write operations
// Handles permissions, real-time sync, and data formatting

import Foundation
import HealthKit
import Combine

@MainActor
final class HealthKitManager: ObservableObject {

    // MARK: - HealthKit Store
    private let healthStore = HKHealthStore()

    // MARK: - Published State
    @Published var isAuthorized: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorMessage: String? = nil

    // MARK: - Health Data
    @Published var todaySteps: Int = 0
    @Published var todayActiveCalories: Double = 0
    @Published var todayRestingCalories: Double = 0
    @Published var currentHeartRate: Double = 0
    @Published var todaySleepHours: Double = 0
    @Published var recentWorkouts: [HKWorkout] = []
    @Published var weeklyCalories: [Double] = Array(repeating: 0, count: 7)

    // MARK: - Data Types to Read
    private let readTypes: Set<HKObjectType> = {
        var types = Set<HKObjectType>()
        if let steps        = HKObjectType.quantityType(forIdentifier: .stepCount)             { types.insert(steps) }
        if let activeEnergy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)    { types.insert(activeEnergy) }
        if let restEnergy   = HKObjectType.quantityType(forIdentifier: .basalEnergyBurned)     { types.insert(restEnergy) }
        if let heartRate    = HKObjectType.quantityType(forIdentifier: .heartRate)             { types.insert(heartRate) }
        if let sleep        = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)         { types.insert(sleep) }
        types.insert(HKObjectType.workoutType())
        return types
    }()

    // MARK: - Write Types
    private let writeTypes: Set<HKSampleType> = {
        var types = Set<HKSampleType>()
        if let activeEnergy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)  { types.insert(activeEnergy) }
        types.insert(HKObjectType.workoutType())
        return types
    }()

    // MARK: - Authorization
    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            errorMessage = "HealthKit not available on this device."
            return
        }

        isLoading = true
        do {
            try await healthStore.requestAuthorization(toShare: writeTypes, read: readTypes)
            isAuthorized = true
            await fetchAllTodayData()
        } catch {
            errorMessage = "HealthKit authorization failed: \(error.localizedDescription)"
        }
        isLoading = false
    }

    // MARK: - Fetch All Today Data
    func fetchAllTodayData() async {
        async let steps     = fetchSteps()
        async let active    = fetchActiveCalories()
        async let resting   = fetchRestingCalories()
        async let heartRate = fetchHeartRate()
        async let sleep     = fetchSleepHours()
        async let workouts  = fetchRecentWorkouts()
        async let weekly    = fetchWeeklyCalories()

        await (
            self.todaySteps,
            self.todayActiveCalories,
            self.todayRestingCalories,
            self.currentHeartRate,
            self.todaySleepHours,
            self.recentWorkouts,
            self.weeklyCalories
        ) = (steps, active, resting, heartRate, sleep, workouts, weekly)
    }

    // MARK: - Fetch Steps
    private func fetchSteps() async -> Int {
        guard let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return 0 }

        let predicate = HKQuery.predicateForSamples(
            withStart: Calendar.current.startOfDay(for: Date()),
            end: Date()
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                let steps = Int(result?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
                continuation.resume(returning: steps)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Fetch Active Calories
    private func fetchActiveCalories() async -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else { return 0 }

        let predicate = HKQuery.predicateForSamples(
            withStart: Calendar.current.startOfDay(for: Date()),
            end: Date()
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                let cals = result?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                continuation.resume(returning: cals)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Fetch Resting Calories
    private func fetchRestingCalories() async -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: .basalEnergyBurned) else { return 0 }

        let predicate = HKQuery.predicateForSamples(
            withStart: Calendar.current.startOfDay(for: Date()),
            end: Date()
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                let cals = result?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                continuation.resume(returning: cals)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Fetch Heart Rate
    private func fetchHeartRate() async -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return 0 }

        let predicate = HKQuery.predicateForSamples(
            withStart: Date().addingTimeInterval(-3600),
            end: Date()
        )
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: 1,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                let bpm = (samples?.first as? HKQuantitySample)?
                    .quantity.doubleValue(for: HKUnit(from: "count/min")) ?? 0
                continuation.resume(returning: bpm)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Fetch Sleep
    private func fetchSleepHours() async -> Double {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return 0 }

        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let predicate = HKQuery.predicateForSamples(withStart: yesterday, end: Date())

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, _ in
                let totalSeconds = samples?
                    .compactMap { $0 as? HKCategorySample }
                    .filter { $0.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue }
                    .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } ?? 0
                continuation.resume(returning: totalSeconds / 3600)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Fetch Recent Workouts
    private func fetchRecentWorkouts() async -> [HKWorkout] {
        let predicate = HKQuery.predicateForSamples(
            withStart: Date().addingTimeInterval(-60 * 60 * 24 * 7),
            end: Date()
        )
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: 10,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Fetch Weekly Calories
    private func fetchWeeklyCalories() async -> [Double] {
        guard let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            return Array(repeating: 0, count: 7)
        }

        var calories: [Double] = []
        let calendar = Calendar.current

        for dayOffset in (0..<7).reversed() {
            let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date())!
            let start = calendar.startOfDay(for: date)
            let end   = calendar.date(byAdding: .day, value: 1, to: start)!
            let predicate = HKQuery.predicateForSamples(withStart: start, end: end)

            let cals: Double = await withCheckedContinuation { cont in
                let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, result, _ in
                    cont.resume(returning: result?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0)
                }
                healthStore.execute(q)
            }
            calories.append(cals)
        }
        return calories
    }

    // MARK: - Save Workout to HealthKit
    func saveWorkout(
        activityType: HKWorkoutActivityType,
        start: Date,
        end: Date,
        calories: Double
    ) async throws {

        let energyBurned = HKQuantity(unit: .kilocalorie(), doubleValue: calories)
        let workout = HKWorkout(
            activityType: activityType,
            start: start,
            end: end,
            duration: end.timeIntervalSince(start),
            totalEnergyBurned: energyBurned,
            totalDistance: nil,
            metadata: nil
        )

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            healthStore.save(workout) { success, error in
                if let error = error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume()
                }
            }
        }
    }

    // MARK: - Mock Data (Simulator / Preview)
    func loadMockData() {
        todaySteps = 8432
        todayActiveCalories = 320
        todayRestingCalories = 1847
        currentHeartRate = 74
        todaySleepHours = 7.3
        weeklyCalories = [340, 520, 280, 610, 445, 320, 0]
        isAuthorized = true
    }
}
