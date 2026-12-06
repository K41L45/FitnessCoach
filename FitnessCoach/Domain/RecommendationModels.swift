import Foundation

// MARK: - Workout Intensity

enum WorkoutIntensity: String, Codable, CaseIterable {
    case low
    case moderate
    case high

    var apiDifficulty: String {
        switch self {
        case .low:      return "beginner"
        case .moderate: return "intermediate"
        case .high:     return "expert"
        }
    }

    var displayName: String {
        switch self {
        case .low:      return "Low"
        case .moderate: return "Moderate"
        case .high:     return "High"
        }
    }
}

// MARK: - Workout Session Summary (history for novelty scoring)

struct WorkoutSessionSummary: Codable {
    var date: Date
    var exerciseNames: [String]
    var durationMinutes: Int
    var intensity: WorkoutIntensity
}

// MARK: - Exercise Block (a single exercise inside a WorkoutPlan)

struct ExerciseBlock: Identifiable {
    var id: String { exercise.id + "-\(sets)" }
    var exercise: ExerciseTemplate
    var sets: Int
    var repsOrSeconds: Int
    var isTimeBased: Bool
    var restSeconds: Int
    var estimatedCalories: Double
}

// MARK: - Recommendation Input

struct RecommendationInput {
    var targetCalories: Double
    var activeEnergyBurned: Double
    var availableMinutes: Int
    var preferredIntensity: WorkoutIntensity
    var bodyWeightPounds: Double?
    var recentSessions: [WorkoutSessionSummary]
}

// MARK: - Workout Plan

struct WorkoutPlan: Identifiable {
    var id: UUID = UUID()
    var title: String
    var estimatedCalories: Double
    var durationMinutes: Int
    var intensity: WorkoutIntensity
    var exercises: [ExerciseBlock]
    var safetyNotes: [String]
}

// MARK: - Exercise Template (fetched from API or mock)

struct ExerciseTemplate: Identifiable {
    var id: String
    var name: String
    var difficulty: WorkoutIntensity
    var primaryMuscle: String?
    var instructions: String
    var safetyInfo: String?
}
