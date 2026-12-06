import Foundation
import SwiftUI

// MARK: - User Model
struct User: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var email: String
    var age: Int
    var weightKg: Double
    var heightCm: Double
    var dailyCalorieGoal: Int
    var fitnessLevel: FitnessLevel
    var primaryGoal: FitnessGoal
    var weeklyWorkoutTarget: Int
    var joinDate: Date

    var bmi: Double {
        let heightM = heightCm / 100
        return weightKg / (heightM * heightM)
    }

    static let sample = User(
        name: "Chris",
        email: "chris@university.edu",
        age: 22,
        weightKg: 75.0,
        heightCm: 178.0,
        dailyCalorieGoal: 2400,
        fitnessLevel: .intermediate,
        primaryGoal: .muscleGain,
        weeklyWorkoutTarget: 5,
        joinDate: Date().addingTimeInterval(-60 * 60 * 24 * 30)
    )
}

enum FitnessLevel: String, Codable, CaseIterable {
    case beginner     = "Beginner"
    case intermediate = "Intermediate"
    case advanced     = "Advanced"

    var color: Color {
        switch self {
        case .beginner:     return .green
        case .intermediate: return Color(hex: "F1C40F")
        case .advanced:     return Color(hex: "DA291C")
        }
    }
}

enum FitnessGoal: String, Codable, CaseIterable {
    case weightLoss    = "Weight Loss"
    case muscleGain    = "Muscle Gain"
    case endurance     = "Endurance"
    case flexibility   = "Flexibility"
    case generalHealth = "General Health"
}

// MARK: - Workout Category
enum WorkoutCategory: String, Codable, CaseIterable {
    case strength    = "Strength"
    case cardio      = "Cardio"
    case hiit        = "HIIT"
    case yoga        = "Yoga"
    case stretching  = "Stretching"
    case endurance   = "Endurance"
    case fatLoss     = "Fat Loss"
    case mobility    = "Mobility"

    var icon: String {
        switch self {
        case .strength:   return "dumbbell.fill"
        case .cardio:     return "figure.run"
        case .hiit:       return "bolt.fill"
        case .yoga:       return "figure.mind.and.body"
        case .stretching: return "figure.flexibility"
        case .endurance:  return "heart.fill"
        case .fatLoss:    return "flame.fill"
        case .mobility:   return "figure.walk"
        }
    }

    var emoji: String {
        switch self {
        case .strength:   return "💪"
        case .cardio:     return "🏃"
        case .hiit:       return "🔥"
        case .yoga:       return "🧘"
        case .stretching: return "🤸"
        case .endurance:  return "❤️"
        case .fatLoss:    return "⚡️"
        case .mobility:   return "🏋️"
        }
    }

    var gradientColors: [Color] {
        switch self {
        case .strength:   return [Color(hex: "0a0a1a"), Color(hex: "1a1a4d")]
        case .cardio:     return [Color(hex: "1a0000"), Color(hex: "4d0a0a")]
        case .hiit:       return [Color(hex: "1a0a00"), Color(hex: "4d2000")]
        case .yoga:       return [Color(hex: "0a1a0a"), Color(hex: "0a4d1a")]
        case .stretching: return [Color(hex: "0a0a1a"), Color(hex: "1a0a4d")]
        case .endurance:  return [Color(hex: "1a0000"), Color(hex: "3d0000")]
        case .fatLoss:    return [Color(hex: "1a0800"), Color(hex: "4d1500")]
        case .mobility:   return [Color(hex: "001a1a"), Color(hex: "003d3d")]
        }
    }
}

// MARK: - Workout Program
struct WorkoutProgram: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var trainerName: String
    var category: WorkoutCategory
    var level: FitnessLevel
    var durationMinutes: Int
    var timesPerWeek: Int
    var totalWeeks: Int
    var description: String
    var exercises: [Exercise]
    var isFeatured: Bool = false
    var caloriesBurn: Int
    var customImageURL: String? = nil

    var photoURL: String { customImageURL ?? category.imageURL }

    // Programs sorted: Beginner → Intermediate → Advanced, within level: Strength → Cardio → Endurance
    static let samplePrograms: [WorkoutProgram] = [
        // ── BEGINNER ─────────────────────────────
        WorkoutProgram(
            title: "Squat Master",
            trainerName: "Coach Xiao",
            category: .strength,
            level: .beginner,
            durationMinutes: 20,
            timesPerWeek: 4,
            totalWeeks: 4,
            description: "Master the king of all exercises. From bodyweight squats to jump squats, build powerful legs and rock-solid core stability — no equipment needed.",
            exercises: Exercise.squatSamples,
            isFeatured: true,
            caloriesBurn: 180,
            customImageURL: "https://images.unsplash.com/photo-1574680096145-d05b474e2155?auto=format&fit=crop&w=800&q=80"
        ),
        WorkoutProgram(
            title: "Push-Up Power",
            trainerName: "Coach Xiao",
            category: .strength,
            level: .beginner,
            durationMinutes: 15,
            timesPerWeek: 4,
            totalWeeks: 4,
            description: "Build a strong chest, shoulders, and triceps using only your bodyweight. Progress from basics to advanced push-up variations.",
            exercises: Exercise.pushUpSamples,
            caloriesBurn: 140,
            customImageURL: "https://images.unsplash.com/photo-1616803689943-5601631c7fec?auto=format&fit=crop&w=800&q=80"
        ),
        WorkoutProgram(
            title: "Jumping Jack Cardio",
            trainerName: "Coach Xiao",
            category: .cardio,
            level: .beginner,
            durationMinutes: 25,
            timesPerWeek: 5,
            totalWeeks: 2,
            description: "Classic cardio with a modern twist. Jumping jacks, high knees, and mountain climbers to torch calories and boost heart health.",
            exercises: Exercise.jumpingSamples,
            caloriesBurn: 250,
            customImageURL: "https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?auto=format&fit=crop&w=800&q=80"
        ),
        WorkoutProgram(
            title: "Plank Challenge",
            trainerName: "Coach Xiao",
            category: .endurance,
            level: .beginner,
            durationMinutes: 10,
            timesPerWeek: 7,
            totalWeeks: 4,
            description: "Daily plank variations to build total core endurance. Start with 30 seconds and progressively work up to a 3-minute plank.",
            exercises: Exercise.plankSamples,
            caloriesBurn: 80,
            customImageURL: "https://images.unsplash.com/photo-1571019614242-c5c5dee9f50b?auto=format&fit=crop&w=800&q=80"
        ),
        // ── INTERMEDIATE ──────────────────────────
        WorkoutProgram(
            title: "Lunge Circuit",
            trainerName: "Coach Xiao",
            category: .strength,
            level: .intermediate,
            durationMinutes: 20,
            timesPerWeek: 3,
            totalWeeks: 4,
            description: "Dynamic lunge variations to build stronger legs, improve balance, and enhance athletic performance. Targets quads, glutes, and hamstrings.",
            exercises: Exercise.lungeSamples,
            caloriesBurn: 200,
            customImageURL: "https://images.unsplash.com/photo-1434608519344-49d77a699e1d?auto=format&fit=crop&w=800&q=80"
        ),
        WorkoutProgram(
            title: "Cardio Blast",
            trainerName: "Coach Xiao",
            category: .cardio,
            level: .intermediate,
            durationMinutes: 30,
            timesPerWeek: 4,
            totalWeeks: 4,
            description: "High-energy cardio intervals with sprints, box jumps, and skipping. Maximize calorie burn and push your cardiovascular limits.",
            exercises: Exercise.hiitCardioSamples,
            caloriesBurn: 320,
            customImageURL: "https://images.unsplash.com/photo-1476480862126-209bfaa8edc8?auto=format&fit=crop&w=800&q=80"
        ),
        WorkoutProgram(
            title: "Core Crusher",
            trainerName: "Coach Xiao",
            category: .endurance,
            level: .intermediate,
            durationMinutes: 20,
            timesPerWeek: 5,
            totalWeeks: 4,
            description: "Sculpt a rock-solid core with sit-ups, bicycle crunches, and leg raises. Strengthen your abs and improve posture and stability.",
            exercises: Exercise.coreSamples,
            caloriesBurn: 160,
            customImageURL: "https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?auto=format&fit=crop&w=800&q=80"
        ),
        // ── ADVANCED ──────────────────────────────
        WorkoutProgram(
            title: "Deadlift Strong",
            trainerName: "Coach Xiao",
            category: .strength,
            level: .advanced,
            durationMinutes: 25,
            timesPerWeek: 3,
            totalWeeks: 6,
            description: "Build posterior chain strength with progressive deadlift patterns. Master hip hinge mechanics, strengthen your hamstrings, glutes, and lower back.",
            exercises: Exercise.deadliftSamples,
            caloriesBurn: 220,
            customImageURL: "https://images.unsplash.com/photo-1517836357463-d25dfeac3438?auto=format&fit=crop&w=800&q=80"
        )
    ]
}

// MARK: - Exercise
struct Exercise: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var sets: Int?
    var reps: Int?
    var durationSeconds: Int?
    var restSeconds: Int
    var muscleGroups: [String]
    var instructions: String
    var isTimeBased: Bool

    static let squatSamples: [Exercise] = [
        Exercise(name: "Bodyweight Squat", sets: 3, reps: 15, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Quads", "Glutes", "Core"], instructions: "Feet shoulder-width apart. Chest up, push hips back and down. Knees track over toes.", isTimeBased: false),
        Exercise(name: "Sumo Squat", sets: 3, reps: 12, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Inner Thighs", "Glutes"], instructions: "Wide stance, toes pointed out 45°. Squat deep keeping chest tall.", isTimeBased: false),
        Exercise(name: "Jump Squat", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 45, muscleGroups: ["Quads", "Glutes", "Calves"], instructions: "Squat down, then explode upward. Land softly with bent knees.", isTimeBased: false),
        Exercise(name: "Wall Sit", sets: 3, reps: nil, durationSeconds: 45, restSeconds: 30, muscleGroups: ["Quads", "Core"], instructions: "Back flat against wall, thighs parallel to floor. Hold the position.", isTimeBased: true)
    ]

    static let pushUpSamples: [Exercise] = [
        Exercise(name: "Standard Push-Up", sets: 3, reps: 12, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Chest", "Triceps", "Shoulders"], instructions: "Hands shoulder-width apart. Body straight as a plank. Lower chest to floor then push up.", isTimeBased: false),
        Exercise(name: "Wide Push-Up", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Chest", "Shoulders"], instructions: "Hands wider than shoulders. Focuses more on outer chest.", isTimeBased: false),
        Exercise(name: "Diamond Push-Up", sets: 3, reps: 8, durationSeconds: nil, restSeconds: 45, muscleGroups: ["Triceps", "Inner Chest"], instructions: "Form a diamond shape with hands. Keep elbows close to body as you lower.", isTimeBased: false),
        Exercise(name: "Incline Push-Up", sets: 3, reps: 15, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Lower Chest", "Triceps"], instructions: "Hands elevated on a stable surface. Easier variation, great for beginners.", isTimeBased: false)
    ]

    static let coreSamples: [Exercise] = [
        Exercise(name: "Crunch", sets: 3, reps: 20, durationSeconds: nil, restSeconds: 20, muscleGroups: ["Upper Abs"], instructions: "Hands behind head, curl shoulders off floor. Don't pull on your neck.", isTimeBased: false),
        Exercise(name: "Sit-Up", sets: 3, reps: 15, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Abs", "Hip Flexors"], instructions: "Full range of motion from lying to upright. Lower slowly for maximum tension.", isTimeBased: false),
        Exercise(name: "Bicycle Crunch", sets: 3, reps: nil, durationSeconds: 40, restSeconds: 20, muscleGroups: ["Obliques", "Abs"], instructions: "Alternate elbow-to-opposite-knee rotation. Keep lower back pressed to floor.", isTimeBased: true),
        Exercise(name: "Leg Raise", sets: 3, reps: 12, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Lower Abs", "Hip Flexors"], instructions: "Legs straight, raise to 90°. Lower slowly without letting feet touch the floor.", isTimeBased: false)
    ]

    static let plankSamples: [Exercise] = [
        Exercise(name: "Standard Plank", sets: 3, reps: nil, durationSeconds: 45, restSeconds: 30, muscleGroups: ["Core", "Shoulders", "Glutes"], instructions: "Forearms on ground, body in a straight line. Squeeze abs and glutes throughout.", isTimeBased: true),
        Exercise(name: "Side Plank Right", sets: 2, reps: nil, durationSeconds: 30, restSeconds: 20, muscleGroups: ["Obliques", "Core"], instructions: "Side-lying with one forearm on ground. Hips up, body in a straight line.", isTimeBased: true),
        Exercise(name: "Side Plank Left", sets: 2, reps: nil, durationSeconds: 30, restSeconds: 20, muscleGroups: ["Obliques", "Core"], instructions: "Side-lying with one forearm on ground. Hips up, body in a straight line.", isTimeBased: true),
        Exercise(name: "Plank to Downdog", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Core", "Shoulders", "Hamstrings"], instructions: "From high plank, push hips up to downward dog position. Alternate continuously.", isTimeBased: false)
    ]

    static let jumpingSamples: [Exercise] = [
        Exercise(name: "Jumping Jacks", sets: 3, reps: nil, durationSeconds: 45, restSeconds: 15, muscleGroups: ["Full Body", "Cardio"], instructions: "Jump feet wide while raising arms overhead simultaneously. Keep a consistent rhythm.", isTimeBased: true),
        Exercise(name: "High Knees", sets: 3, reps: nil, durationSeconds: 30, restSeconds: 15, muscleGroups: ["Core", "Legs", "Cardio"], instructions: "Drive knees up to hip height alternately. Pump arms for speed and rhythm.", isTimeBased: true),
        Exercise(name: "Mountain Climbers", sets: 3, reps: nil, durationSeconds: 40, restSeconds: 20, muscleGroups: ["Core", "Cardio", "Shoulders"], instructions: "High plank position. Alternate driving knees toward chest as fast as possible.", isTimeBased: true),
        Exercise(name: "Burpees", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Full Body"], instructions: "Squat → kick feet to plank → push-up → return to squat → jump up with arms overhead.", isTimeBased: false)
    ]

    static let lungeSamples: [Exercise] = [
        Exercise(name: "Forward Lunge", sets: 3, reps: 12, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Quads", "Glutes", "Hamstrings"], instructions: "Step forward, lower back knee toward floor. Front knee should align over ankle.", isTimeBased: false),
        Exercise(name: "Reverse Lunge", sets: 3, reps: 12, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Glutes", "Quads", "Hamstrings"], instructions: "Step backward, both knees at 90°. More stable than forward lunge.", isTimeBased: false),
        Exercise(name: "Walking Lunge", sets: 3, reps: 20, durationSeconds: nil, restSeconds: 45, muscleGroups: ["Quads", "Glutes", "Balance"], instructions: "Continuous forward lunges alternating legs. Maintain an upright torso throughout.", isTimeBased: false),
        Exercise(name: "Side Lunge", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Inner Thighs", "Glutes", "Quads"], instructions: "Step wide to the side, hinge at hip. Keep back flat, knee tracking over foot.", isTimeBased: false)
    ]

    static let deadliftSamples: [Exercise] = [
        Exercise(name: "Romanian Deadlift", sets: 3, reps: 12, durationSeconds: nil, restSeconds: 45, muscleGroups: ["Hamstrings", "Glutes", "Lower Back"], instructions: "Hinge at hips, lower hands along legs. Keep back flat, feel hamstring stretch at bottom.", isTimeBased: false),
        Exercise(name: "Sumo Deadlift", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 60, muscleGroups: ["Glutes", "Inner Thighs", "Back"], instructions: "Wide stance, toes pointed out. Grip inside legs, drive hips forward to stand.", isTimeBased: false),
        Exercise(name: "Single-Leg Deadlift", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 45, muscleGroups: ["Hamstrings", "Glutes", "Balance"], instructions: "Balance on one leg, hinge forward. Extend free leg behind for balance. Great for stability.", isTimeBased: false),
        Exercise(name: "Good Morning", sets: 3, reps: 12, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Hamstrings", "Lower Back", "Glutes"], instructions: "Hands behind head, hinge at hips with soft bend in knees. Keep spine neutral throughout.", isTimeBased: false)
    ]

    static let hiitCardioSamples: [Exercise] = [
        Exercise(name: "Sprint Intervals", sets: 6, reps: nil, durationSeconds: 30, restSeconds: 30, muscleGroups: ["Full Body", "Cardio"], instructions: "Sprint at maximum effort for 30 seconds. Walk 30 seconds for recovery. Repeat 6 rounds.", isTimeBased: true),
        Exercise(name: "Box Jumps", sets: 3, reps: 10, durationSeconds: nil, restSeconds: 30, muscleGroups: ["Legs", "Glutes", "Explosive Power"], instructions: "Squat down, explode onto a box or step. Land softly with bent knees, step down, repeat.", isTimeBased: false),
        Exercise(name: "Skipping Rope", sets: 3, reps: nil, durationSeconds: 60, restSeconds: 30, muscleGroups: ["Calves", "Cardio", "Coordination"], instructions: "Jump at a steady pace. Land on balls of feet. Great for cardio and footwork coordination.", isTimeBased: true),
        Exercise(name: "Star Jumps", sets: 3, reps: 20, durationSeconds: nil, restSeconds: 20, muscleGroups: ["Full Body", "Cardio"], instructions: "Jump, spreading arms and legs wide into a star shape. Land with feet together, controlled.", isTimeBased: false)
    ]

    // Legacy samples (kept for compatibility)
    static let cardioSamples: [Exercise] = jumpingSamples
    static let strengthSamples: [Exercise] = squatSamples
    static let hiitSamples: [Exercise] = [
        Exercise(name: "Burpees", sets: 4, reps: 15, durationSeconds: nil, restSeconds: 20, muscleGroups: ["Full Body"], instructions: "Full body explosive movement.", isTimeBased: false),
        Exercise(name: "Jump Squats", sets: 4, reps: 20, durationSeconds: nil, restSeconds: 20, muscleGroups: ["Legs", "Core"], instructions: "Squat deep then explode upward.", isTimeBased: false),
        Exercise(name: "Mountain Climbers", sets: 4, reps: nil, durationSeconds: 40, restSeconds: 20, muscleGroups: ["Core", "Cardio"], instructions: "High plank, alternate knee drives.", isTimeBased: true)
    ]
}

// MARK: - Workout Session (Live)
struct WorkoutSession: Identifiable {
    var id: UUID = UUID()
    var program: WorkoutProgram
    var startTime: Date = Date()
    var currentExerciseIndex: Int = 0
    var currentSet: Int = 1
    var completedExercises: [UUID] = []
    var elapsedSeconds: Int = 0

    var currentExercise: Exercise? {
        guard currentExerciseIndex < program.exercises.count else { return nil }
        return program.exercises[currentExerciseIndex]
    }

    var progressPercent: Double {
        guard !program.exercises.isEmpty else { return 0 }
        return Double(completedExercises.count) / Double(program.exercises.count)
    }
}

// MARK: - Calorie Log
struct CalorieEntry: Identifiable, Codable {
    var id: UUID = UUID()
    var date: Date = Date()
    var amount: Int
    var type: CalorieEntryType
    var label: String
}

enum CalorieEntryType: String, Codable {
    case consumed = "Consumed"
    case burned   = "Burned"
}

// MARK: - Daily Health Stats
struct DailyStats: Identifiable {
    var id: UUID = UUID()
    var date: Date
    var steps: Int
    var activeCaloriesBurned: Double
    var restingCalories: Double
    var heartRateBPM: Double
    var sleepHours: Double
    var workoutsCompleted: Int

    var totalCaloriesBurned: Double { activeCaloriesBurned + restingCalories }

    static let sample = DailyStats(
        date: Date(),
        steps: 8432,
        activeCaloriesBurned: 320,
        restingCalories: 1850,
        heartRateBPM: 74,
        sleepHours: 7.3,
        workoutsCompleted: 1
    )
}

// MARK: - Pose Landmark (Vision / CoreML)
struct PoseLandmark: Identifiable {
    var id: UUID = UUID()
    var name: String
    var normalizedPoint: CGPoint
    var confidence: Float
    var isVisible: Bool { confidence > 0.5 }
}

// MARK: - Exercise Form Analysis Result
struct FormAnalysis {
    var exerciseType: ExerciseType
    var overallAccuracy: Double
    var repCount: Int
    var setCount: Int
    var feedback: [FormFeedback]
    var isCorrectForm: Bool { overallAccuracy >= 80 }
}

struct FormFeedback: Identifiable {
    var id: UUID = UUID()
    var bodyPart: String
    var accuracy: Double
    var suggestion: String
}

enum ExerciseType: String, CaseIterable {
    case squat       = "Squat"
    case pushUp      = "Push-Up"
    case sitUp       = "Sit-Up"
    case plank       = "Plank"
    case jumpingJack = "Jumping Jack"
    case lunge       = "Lunge"
    case deadlift    = "Deadlift"
}

// MARK: - Achievement
struct Achievement: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var description: String
    var icon: String
    var isEarned: Bool
    var earnedDate: Date?

    static let all: [Achievement] = [
        Achievement(title: "First Week",    description: "Complete 7 days of workouts",   icon: "trophy.fill",   isEarned: true,  earnedDate: Date()),
        Achievement(title: "10-Day Streak", description: "Work out 10 days in a row",     icon: "flame.fill",    isEarned: true,  earnedDate: Date()),
        Achievement(title: "Strength Pro",  description: "Complete 20 strength sessions", icon: "dumbbell.fill", isEarned: true,  earnedDate: Date()),
        Achievement(title: "30-Day Legend", description: "30-day workout streak",         icon: "medal.fill",    isEarned: false, earnedDate: nil),
        Achievement(title: "Endurance King",description: "Run 100km total",              icon: "figure.run",    isEarned: false, earnedDate: nil),
        Achievement(title: "100 Workouts",  description: "Complete 100 workout sessions", icon: "star.fill",     isEarned: false, earnedDate: nil)
    ]
}
