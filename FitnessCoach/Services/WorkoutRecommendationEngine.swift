import Foundation

// MARK: - Workout Recommendation Engine

actor WorkoutRecommendationEngine {

    private let exerciseService: ExerciseCatalogProviding
    private let calorieService: CalorieEstimating

    init(
        exerciseService: ExerciseCatalogProviding = APINinjasExerciseService(),
        calorieService: CalorieEstimating = APINinjasCalorieService()
    ) {
        self.exerciseService = exerciseService
        self.calorieService = calorieService
    }

    // MARK: - Main Entry Point

    func recommend(for input: RecommendationInput) async -> WorkoutPlan {
        let remaining = input.targetCalories - input.activeEnergyBurned

        if remaining <= 0 {
            return await buildStretchingPlan(input: input)
        }

        do {
            return try await buildScoredPlan(input: input, remainingCalories: remaining)
        } catch {
            return mockFallbackPlan(input: input, remainingCalories: remaining)
        }
    }

    // MARK: - Scored Plan (live API path)

    private func buildScoredPlan(input: RecommendationInput, remainingCalories: Double) async throws -> WorkoutPlan {
        let muscle = preferredMuscle(for: input.preferredIntensity)
        let difficulty = input.preferredIntensity.apiDifficulty

        var candidates = try await exerciseService.fetchCandidates(muscle: muscle, difficulty: difficulty)
        if candidates.isEmpty {
            candidates = try await exerciseService.fetchCandidates(muscle: "quadriceps", difficulty: difficulty)
        }
        if candidates.isEmpty { throw APIError.noResults }

        // Minutes per exercise block (3 sets × ~1 min active + ~1.5 min rest)
        let minutesPerExercise = 5
        let hasWarmupCooldown = input.availableMinutes >= 20
        let effectiveMinutes = hasWarmupCooldown ? input.availableMinutes - 10 : input.availableMinutes
        let targetCount = max(2, effectiveMinutes / minutesPerExercise)

        // Score each candidate (fetch calorie estimate in parallel)
        var scored: [(template: ExerciseTemplate, calories: Double, score: Double)] = []

        await withTaskGroup(of: (ExerciseTemplate, Double, Double).self) { group in
            for template in candidates {
                group.addTask {
                    let cal = (try? await self.calorieService.estimateCalories(
                        activityName: template.name,
                        weightPounds: input.bodyWeightPounds,
                        durationMinutes: minutesPerExercise
                    )) ?? Self.mockCaloriesFor(template, minutes: minutesPerExercise)

                    let score = Self.score(
                        template: template,
                        estimatedCalories: cal,
                        remainingCalories: remainingCalories,
                        availableMinutes: input.availableMinutes,
                        preferredIntensity: input.preferredIntensity,
                        recentSessions: input.recentSessions
                    )
                    return (template, cal, score)
                }
            }
            for await result in group {
                scored.append(result)
            }
        }

        scored.sort { $0.score > $1.score }
        let selected = Array(scored.prefix(targetCount))

        var blocks = selected.map { item in
            ExerciseBlock(
                exercise: item.template,
                sets: 3,
                repsOrSeconds: item.template.difficulty == .high ? 10 : 12,
                isTimeBased: false,
                restSeconds: restSeconds(for: item.template.difficulty),
                estimatedCalories: item.calories
            )
        }

        if hasWarmupCooldown {
            blocks.insert(warmupBlock(), at: 0)
            blocks.append(cooldownBlock())
        }

        let totalCalories = blocks.map(\.estimatedCalories).reduce(0, +)
        let safetyNotes = buildSafetyNotes(for: input)

        return WorkoutPlan(
            title: planTitle(intensity: input.preferredIntensity, remaining: remainingCalories),
            estimatedCalories: totalCalories,
            durationMinutes: input.availableMinutes,
            intensity: input.preferredIntensity,
            exercises: blocks,
            safetyNotes: safetyNotes
        )
    }

    // MARK: - Stretching Plan (remaining calories already met)

    private func buildStretchingPlan(input: RecommendationInput) async -> WorkoutPlan {
        let templates: [ExerciseTemplate]
        do {
            templates = try await exerciseService.fetchCandidates(muscle: "quadriceps", difficulty: "beginner")
        } catch {
            templates = []
        }

        let stretches = templates.isEmpty ? mockStretchingExercises() : templates
        let count = min(stretches.count, max(2, input.availableMinutes / 5))
        var blocks = stretches.prefix(count).map { t in
            ExerciseBlock(
                exercise: t,
                sets: 2,
                repsOrSeconds: 30,
                isTimeBased: true,
                restSeconds: 15,
                estimatedCalories: 8
            )
        }

        if input.availableMinutes >= 20 {
            blocks.insert(warmupBlock(), at: 0)
            blocks.append(cooldownBlock())
        }

        return WorkoutPlan(
            title: "Active Recovery & Stretch",
            estimatedCalories: Double(blocks.count) * 8,
            durationMinutes: input.availableMinutes,
            intensity: .low,
            exercises: Array(blocks),
            safetyNotes: ["You've already hit your calorie target — focus on recovery and mobility today."]
        )
    }

    // MARK: - Scoring

    private static func score(
        template: ExerciseTemplate,
        estimatedCalories: Double,
        remainingCalories: Double,
        availableMinutes: Int,
        preferredIntensity: WorkoutIntensity,
        recentSessions: [WorkoutSessionSummary]
    ) -> Double {
        let calorieFit   = calorieFitScore(estimated: estimatedCalories, remaining: remainingCalories)
        let durationFit  = 1.0 // per-exercise blocks are fixed at 5 min; plan level handles duration
        let intensityFit = intensityFitScore(template: template, preferred: preferredIntensity)
        let noveltyFit   = noveltyScore(template: template, recentSessions: recentSessions)
        let equipmentFit = 1.0 // no equipment filter — API returns bodyweight exercises by default
        let safetyPenalty = 0.0

        return (calorieFit   * 0.45)
             + (durationFit  * 0.20)
             + (intensityFit * 0.20)
             + (noveltyFit   * 0.10)
             + (equipmentFit * 0.05)
             - safetyPenalty
    }

    private static func calorieFitScore(estimated: Double, remaining: Double) -> Double {
        guard remaining > 0 else { return 0 }
        let ratio = abs(estimated - remaining) / remaining
        return max(0, 1 - ratio)
    }

    private static func intensityFitScore(template: ExerciseTemplate, preferred: WorkoutIntensity) -> Double {
        switch (template.difficulty, preferred) {
        case (.low, .low), (.moderate, .moderate), (.high, .high):     return 1.0
        case (.low, .moderate), (.moderate, .low),
             (.moderate, .high), (.high, .moderate):                    return 0.5
        default:                                                        return 0.0
        }
    }

    private static func noveltyScore(template: ExerciseTemplate, recentSessions: [WorkoutSessionSummary]) -> Double {
        let recentNames = Set(recentSessions.flatMap(\.exerciseNames).map { $0.lowercased() })
        return recentNames.contains(template.name.lowercased()) ? 0.0 : 1.0
    }

    // MARK: - Helpers

    private func preferredMuscle(for intensity: WorkoutIntensity) -> String {
        switch intensity {
        case .low:      return "quadriceps"
        case .moderate: return "chest"
        case .high:     return "hamstrings"
        }
    }

    private func restSeconds(for difficulty: WorkoutIntensity) -> Int {
        switch difficulty {
        case .low:      return 30
        case .moderate: return 45
        case .high:     return 60
        }
    }

    private func planTitle(intensity: WorkoutIntensity, remaining: Double) -> String {
        switch intensity {
        case .low:      return "Light Burn Session"
        case .moderate: return "Calorie Blast — \(Int(remaining)) kcal Target"
        case .high:     return "High Intensity Push"
        }
    }

    private func buildSafetyNotes(for input: RecommendationInput) -> [String] {
        var notes: [String] = []
        if input.preferredIntensity == .high {
            notes.append("Ensure you are well-rested before a high-intensity session.")
            notes.append("Stop immediately if you feel chest pain or dizziness.")
        }
        if input.availableMinutes < 15 {
            notes.append("Short session — prioritize form over speed.")
        }
        return notes
    }

    // MARK: - Warm-up / Cooldown Blocks

    private func warmupBlock() -> ExerciseBlock {
        ExerciseBlock(
            exercise: ExerciseTemplate(
                id: "warmup_march",
                name: "March in Place",
                difficulty: .low,
                primaryMuscle: nil,
                instructions: "Lift knees to hip height alternately for 5 minutes to raise heart rate gradually.",
                safetyInfo: nil
            ),
            sets: 1,
            repsOrSeconds: 300,
            isTimeBased: true,
            restSeconds: 0,
            estimatedCalories: 20
        )
    }

    private func cooldownBlock() -> ExerciseBlock {
        ExerciseBlock(
            exercise: ExerciseTemplate(
                id: "cooldown_stretch",
                name: "Full-Body Stretch",
                difficulty: .low,
                primaryMuscle: nil,
                instructions: "Hold each major muscle group stretch for 20–30 seconds. Breathe deeply and relax.",
                safetyInfo: nil
            ),
            sets: 1,
            repsOrSeconds: 300,
            isTimeBased: true,
            restSeconds: 0,
            estimatedCalories: 15
        )
    }

    // MARK: - Mock Fallback

    private func mockFallbackPlan(input: RecommendationInput, remainingCalories: Double) -> WorkoutPlan {
        var mocks = mockExercises(for: input.preferredIntensity)

        let hasWarmupCooldown = input.availableMinutes >= 20
        let effective = hasWarmupCooldown ? input.availableMinutes - 10 : input.availableMinutes
        let count = max(2, effective / 5)
        mocks = Array(mocks.prefix(count))

        var blocks = mocks.map { t in
            ExerciseBlock(
                exercise: t,
                sets: 3,
                repsOrSeconds: 12,
                isTimeBased: false,
                restSeconds: restSeconds(for: t.difficulty),
                estimatedCalories: Self.mockCaloriesFor(t, minutes: 5)
            )
        }

        if hasWarmupCooldown {
            blocks.insert(warmupBlock(), at: 0)
            blocks.append(cooldownBlock())
        }

        return WorkoutPlan(
            title: planTitle(intensity: input.preferredIntensity, remaining: remainingCalories),
            estimatedCalories: blocks.map(\.estimatedCalories).reduce(0, +),
            durationMinutes: input.availableMinutes,
            intensity: input.preferredIntensity,
            exercises: blocks,
            safetyNotes: ["Offline mode — using built-in exercise library."]
        )
    }

    private static func mockCaloriesFor(_ template: ExerciseTemplate, minutes: Int) -> Double {
        let base: Double
        switch template.difficulty {
        case .low:      base = 4.0
        case .moderate: base = 7.0
        case .high:     base = 10.0
        }
        return base * Double(minutes)
    }

    private func mockExercises(for intensity: WorkoutIntensity) -> [ExerciseTemplate] {
        switch intensity {
        case .low:
            return [
                ExerciseTemplate(id: "mock_bodyweight_squat", name: "Bodyweight Squat",     difficulty: .low,      primaryMuscle: "Quadriceps", instructions: "Feet shoulder-width. Push hips back, lower until thighs are parallel.", safetyInfo: "Keep knees tracking over toes."),
                ExerciseTemplate(id: "mock_glute_bridge",     name: "Glute Bridge",          difficulty: .low,      primaryMuscle: "Glutes",     instructions: "Lie on back, feet flat. Drive hips up squeezing glutes at top.",       safetyInfo: nil),
                ExerciseTemplate(id: "mock_incline_pushup",   name: "Incline Push-Up",       difficulty: .low,      primaryMuscle: "Chest",      instructions: "Hands on elevated surface. Lower chest toward it, then press up.",    safetyInfo: nil),
                ExerciseTemplate(id: "mock_standing_march",   name: "High Knee March",       difficulty: .low,      primaryMuscle: "Core",       instructions: "March lifting knees to hip height. Maintain steady tempo.",           safetyInfo: nil)
            ]
        case .moderate:
            return [
                ExerciseTemplate(id: "mock_pushup",           name: "Standard Push-Up",      difficulty: .moderate, primaryMuscle: "Chest",      instructions: "Hands shoulder-width, body straight. Lower chest to floor, press up.", safetyInfo: "Keep core tight throughout."),
                ExerciseTemplate(id: "mock_forward_lunge",    name: "Forward Lunge",         difficulty: .moderate, primaryMuscle: "Quadriceps", instructions: "Step forward, lower back knee toward floor. Push back to start.",      safetyInfo: "Front knee stays over ankle."),
                ExerciseTemplate(id: "mock_mountain_climber", name: "Mountain Climbers",      difficulty: .moderate, primaryMuscle: "Core",       instructions: "High plank. Drive alternating knees toward chest rapidly.",            safetyInfo: nil),
                ExerciseTemplate(id: "mock_dip",              name: "Tricep Dip",            difficulty: .moderate, primaryMuscle: "Triceps",    instructions: "Hands on chair behind you. Bend elbows to lower, press back up.",     safetyInfo: nil)
            ]
        case .high:
            return [
                ExerciseTemplate(id: "mock_burpee",           name: "Burpee",                difficulty: .high,     primaryMuscle: "Full Body",  instructions: "Squat, kick to plank, push-up, return to squat, jump up.",            safetyInfo: "Land softly with bent knees."),
                ExerciseTemplate(id: "mock_jump_squat",       name: "Jump Squat",            difficulty: .high,     primaryMuscle: "Quadriceps", instructions: "Squat then explode upward. Land softly and immediately descend.",     safetyInfo: "Avoid on hard surfaces without cushioning."),
                ExerciseTemplate(id: "mock_sprint_in_place",  name: "Sprint in Place",       difficulty: .high,     primaryMuscle: "Cardio",     instructions: "Run in place at maximum effort, driving knees high.",                 safetyInfo: nil),
                ExerciseTemplate(id: "mock_box_jump",         name: "Star Jump",             difficulty: .high,     primaryMuscle: "Full Body",  instructions: "Jump spreading arms and legs into a star. Land feet together.",       safetyInfo: "Stop if knees feel strained.")
            ]
        }
    }

    private func mockStretchingExercises() -> [ExerciseTemplate] {
        [
            ExerciseTemplate(id: "mock_hip_flexor", name: "Hip Flexor Stretch",   difficulty: .low, primaryMuscle: "Hip Flexors", instructions: "Kneel on one knee. Push hips forward gently. Hold 30 seconds each side.", safetyInfo: nil),
            ExerciseTemplate(id: "mock_hamstring",  name: "Seated Hamstring Stretch", difficulty: .low, primaryMuscle: "Hamstrings",  instructions: "Sit with legs extended. Reach toward feet. Hold 30 seconds.",               safetyInfo: nil),
            ExerciseTemplate(id: "mock_chest_open", name: "Chest Opener",         difficulty: .low, primaryMuscle: "Chest",       instructions: "Clasp hands behind back. Open chest, lift chin slightly. Hold 20 seconds.",   safetyInfo: nil),
            ExerciseTemplate(id: "mock_child_pose", name: "Child's Pose",          difficulty: .low, primaryMuscle: "Back",        instructions: "Kneel, sit back on heels, arms extended forward on floor. Breathe deeply.",   safetyInfo: nil)
        ]
    }
}
