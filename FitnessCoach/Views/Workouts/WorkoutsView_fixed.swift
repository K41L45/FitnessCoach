import SwiftUI

struct WorkoutsView: View {
    @ObservedObject var viewModel: WorkoutViewModel
    @EnvironmentObject var healthManager: HealthKitManager
    @EnvironmentObject var userViewModel: UserViewModel

    // Only show category pills for categories that have programs
    private var usedCategories: [WorkoutCategory] {
        let cats = Set(viewModel.allPrograms.map { $0.category })
        return WorkoutCategory.allCases.filter { cats.contains($0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            pageHeader
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    categoryRow
                        .padding(.top, 14)
                        .padding(.bottom, 18)

                    if let hero = viewModel.filteredPrograms.first(where: { $0.isFeatured })
                              ?? viewModel.filteredPrograms.first {
                        heroCard(hero)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 22)
                    }

                    aiRecommendationSection
                        .padding(.horizontal, 16)
                        .padding(.bottom, 22)

                    if !viewModel.filteredPrograms.isEmpty {
                        programList
                            .padding(.horizontal, 16)
                            .padding(.bottom, 16)
                    }
                }
            }
        }
        .background { Color(hex: "080808").ignoresSafeArea() }
        .sheet(isPresented: $viewModel.showProgramDetail) {
            if let p = viewModel.selectedProgram {
                ProgramDetailView(program: p, viewModel: viewModel) {
                    viewModel.showProgramDetail = false
                }
            }
        }
    }

    // MARK: - AI Recommendation Section

    private var aiRecommendationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Section header
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Color(hex: "DA291C"))
                Text("AI Recommended Workout")
                    .font(.system(size: 15, weight: .black))
                    .foregroundColor(.white)
                Spacer()
                if viewModel.recommendedPlan != nil {
                    Button { viewModel.clearRecommendation() } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                    }
                }
            }

            if viewModel.isLoadingRecommendation {
                // Loading state
                HStack(spacing: 14) {
                    ProgressView()
                        .tint(Color(hex: "DA291C"))
                        .scaleEffect(0.9)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Building your plan…")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Fetching exercises from Ninjas API")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(.white.opacity(0.4))
                    }
                    Spacer()
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color(hex: "141414"))
                        .overlay(RoundedRectangle(cornerRadius: 16)
                            .stroke(Color(hex: "DA291C").opacity(0.2), lineWidth: 0.5))
                )

            } else if let plan = viewModel.recommendedPlan {
                // Plan loaded
                recommendedPlanCard(plan)

            } else {
                // Idle — show generator
                generateCard
            }
        }
    }

    private var generateCard: some View {
        VStack(spacing: 14) {
            // Intensity picker
            HStack(spacing: 0) {
                ForEach(WorkoutIntensity.allCases, id: \.self) { intensity in
                    let isSelected = viewModel.selectedIntensity == intensity
                    Button { viewModel.selectedIntensity = intensity } label: {
                        Text(intensity.displayName)
                            .font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .rounded))
                            .foregroundColor(isSelected ? .white : .white.opacity(0.45))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(isSelected ? Color(hex: "DA291C") : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Color(hex: "1C1C1C"))
            .clipShape(RoundedRectangle(cornerRadius: 13))

            Button {
                viewModel.fetchRecommendation(
                    activeCalsBurned: healthManager.todayActiveCalories,
                    weightKg: userViewModel.user.weightKg
                )
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Generate My Workout")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "FF4D2E"), Color(hex: "DA291C")],
                        startPoint: .leading, endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(.plain)

            Text("Personalised using your HealthKit activity + Ninjas Exercise API")
                .font(.system(size: 10, design: .rounded))
                .foregroundColor(.white.opacity(0.25))
                .multilineTextAlignment(.center)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 18)
                    .stroke(Color.white.opacity(0.07), lineWidth: 0.5))
        )
    }

    private func recommendedPlanCard(_ plan: WorkoutPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Plan header
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(plan.title)
                        .font(.system(size: 16, weight: .black))
                        .foregroundColor(.white)
                    HStack(spacing: 10) {
                        Label("\(plan.durationMinutes) min", systemImage: "clock")
                        Label("\(Int(plan.estimatedCalories)) cal", systemImage: "flame.fill")
                        Label(plan.intensity.displayName, systemImage: "bolt.fill")
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
                }
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(hex: "DA291C").opacity(0.12))
                        .frame(width: 40, height: 40)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 18))
                        .foregroundColor(Color(hex: "DA291C"))
                }
            }

            Divider().overlay(Color.white.opacity(0.07))

            // Exercise list
            VStack(spacing: 8) {
                ForEach(plan.exercises.filter { $0.exercise.id != "warmup_march" && $0.exercise.id != "cooldown_stretch" }) { block in
                    HStack(spacing: 12) {
                        Text("\(block.sets)×\(block.isTimeBased ? "\(block.repsOrSeconds)s" : "\(block.repsOrSeconds)")")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundColor(Color(hex: "DA291C"))
                            .frame(width: 42, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(block.exercise.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                            if let muscle = block.exercise.primaryMuscle {
                                Text(muscle)
                                    .font(.system(size: 10, design: .rounded))
                                    .foregroundColor(.white.opacity(0.35))
                            }
                        }
                        Spacer()
                        Text("~\(Int(block.estimatedCalories)) kcal")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.3))
                    }
                }
            }

            // Safety notes
            if !plan.safetyNotes.isEmpty {
                ForEach(plan.safetyNotes, id: \.self) { note in
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.3))
                            .padding(.top, 1)
                        Text(note)
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(.white.opacity(0.3))
                            .lineSpacing(3)
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 18)
                    .stroke(Color(hex: "DA291C").opacity(0.18), lineWidth: 0.5))
        )
    }

    // MARK: - Page Header

    private var pageHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Train")
                        .font(.system(size: 34, weight: .black))
                        .foregroundColor(.white)
                    Text("No equipment needed")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.35))
                }
                Spacer()
                Text("\(viewModel.filteredPrograms.count) programs")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color(hex: "1E1E1E"))
                    .clipShape(Capsule())
            }

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(
                        viewModel.searchText.isEmpty ? Color(hex: "505050") : Color(hex: "DA291C")
                    )
                TextField("Search programs…", text: $viewModel.searchText)
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.white)
                    .tint(Color(hex: "DA291C"))
                if !viewModel.searchText.isEmpty {
                    Button { viewModel.searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundColor(Color(hex: "505050"))
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(hex: "141414"))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.07), lineWidth: 0.5))
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(Color(hex: "080808").ignoresSafeArea(edges: .top))
    }

    // MARK: - Category Pills

    private var categoryRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // All pill
                Button {
                    withAnimation(AppTheme.spring) { viewModel.selectedCategory = nil }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 11, weight: .semibold))
                        Text("All")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(viewModel.selectedCategory == nil ? .white : .white.opacity(0.55))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(viewModel.selectedCategory == nil ? Color(hex: "DA291C") : Color(hex: "1A1A1A"))
                            .overlay(Capsule().stroke(Color.white.opacity(0.07), lineWidth: 0.5))
                    )
                }
                .buttonStyle(.plain)

                ForEach(usedCategories, id: \.self) { cat in
                    CategoryButton(category: cat, isSelected: viewModel.selectedCategory == cat) {
                        withAnimation(AppTheme.spring) { viewModel.selectCategory(cat) }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: - Hero Card

    private func heroCard(_ program: WorkoutProgram) -> some View {
        Button { viewModel.openProgram(program) } label: {
            ZStack(alignment: .bottomLeading) {
                WorkoutPhotoBackground(url: program.photoURL, category: program.category)
                    .frame(maxWidth: .infinity)
                    .frame(height: 260)
                    .clipped()

                // Gradient
                LinearGradient(
                    colors: [.black.opacity(0.95), .black.opacity(0.4), .clear],
                    startPoint: .bottom, endPoint: .top
                )

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text("⚡ FEATURED")
                            .font(.system(size: 9, weight: .black)).tracking(0.8)
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .background(Color(hex: "DA291C")).clipShape(Capsule())
                            .fixedSize()
                        Text(program.level.rawValue.uppercased())
                            .font(.system(size: 9, weight: .bold)).tracking(0.5)
                            .foregroundColor(.white.opacity(0.75))
                            .lineLimit(1)
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .background(Color.white.opacity(0.12)).clipShape(Capsule())
                            .fixedSize()
                    }

                    Text(program.title)
                        .font(.system(size: 28, weight: .black))
                        .foregroundColor(.white)

                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 12) {
                                Label("\(program.durationMinutes) min", systemImage: "clock")
                                Label("\(program.timesPerWeek)×/week", systemImage: "calendar")
                                Label("\(program.caloriesBurn) cal", systemImage: "flame.fill")
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                        }
                        Spacer()
                        // Start pill
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                            Text("View")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Color(hex: "DA291C")).clipShape(Capsule())
                    }
                }
                .padding(18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.07), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Program List

    private var programList: some View {
        VStack(spacing: 0) {
            HStack {
                Text("All Programs")
                    .font(.system(size: 19, weight: .black))
                    .foregroundColor(.white)
                Spacer()
                Text("\(viewModel.filteredPrograms.count) workouts")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.3))
            }
            .padding(.bottom, 14)

            VStack(spacing: 12) {
                ForEach(viewModel.filteredPrograms) { p in
                    CompactProgramCard(program: p) { viewModel.openProgram(p) }
                }
            }
        }
    }
}

// MARK: - Compact Program Card (list rows)

struct CompactProgramCard: View {
    let program: WorkoutProgram
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                // Thumbnail
                ZStack {
                    WorkoutPhotoBackground(url: program.photoURL, category: program.category)
                        .frame(width: 76, height: 76)
                        .clipped()
                    Color.black.opacity(0.15)
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.07), lineWidth: 0.5))

                // Info
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(program.level.rawValue.uppercased())
                            .font(.system(size: 8, weight: .black)).tracking(0.6)
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(program.level.color).clipShape(Capsule())
                            .fixedSize()
                        Text(program.category.rawValue.uppercased())
                            .font(.system(size: 8, weight: .bold)).tracking(0.4)
                            .foregroundColor(.white.opacity(0.6))
                            .lineLimit(1)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.white.opacity(0.08)).clipShape(Capsule())
                            .fixedSize()
                    }

                    Text(program.title)
                        .font(.system(size: 16, weight: .black))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    HStack(spacing: 10) {
                        HStack(spacing: 3) {
                            Image(systemName: "clock").font(.system(size: 9))
                            Text("\(program.durationMinutes) min").font(.system(size: 10, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.45))

                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill").font(.system(size: 9))
                            Text("\(program.caloriesBurn) cal").font(.system(size: 10, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.45))
                    }
                }

                Spacer()

                ZStack {
                    Circle().fill(Color(hex: "1E1E1E")).frame(width: 34, height: 34)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(hex: "DA291C"))
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color(hex: "131313"))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.06), lineWidth: 0.5))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Program Detail View

struct ProgramDetailView: View {
    let program: WorkoutProgram
    @ObservedObject var viewModel: WorkoutViewModel
    let onStart: () -> Void

    @Environment(\.dismiss) var dismiss
    @State private var showCamera = false

    private var programExerciseType: ExerciseType {
        let t = program.title.lowercased()
        if t.contains("squat") { return .squat }
        if t.contains("push") { return .pushUp }
        if t.contains("core") || t.contains("sit") { return .sitUp }
        if t.contains("plank") { return .plank }
        if t.contains("jump") { return .jumpingJack }
        if t.contains("lunge") { return .lunge }
        if t.contains("deadlift") { return .deadlift }
        if t.contains("cardio") { return .jumpingJack }
        return .squat
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "090909").ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        heroSection
                        detailBody.padding(18)
                    }
                }
            }
            .navigationBarHidden(true)
            .overlay(alignment: .topTrailing) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.white.opacity(0.7), Color.black.opacity(0.5))
                        .padding(16).padding(.top, 6)
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraAnalysisView(cameraManager: CameraManager(), exerciseType: programExerciseType)
                    .overlay(alignment: .topLeading) {
                        Button { showCamera = false } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(.white, Color.black.opacity(0.5))
                                .padding(16).padding(.top, 50)
                        }
                    }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Hero

    private var heroSection: some View {
        ZStack(alignment: .bottomLeading) {
            WorkoutPhotoBackground(url: program.photoURL, category: program.category)
                .frame(maxWidth: .infinity, minHeight: 280).clipped()

            LinearGradient(
                colors: [.black.opacity(0.96), .black.opacity(0.25), .clear],
                startPoint: .bottom, endPoint: .top
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Text(program.level.rawValue.uppercased())
                        .font(.system(size: 9, weight: .black)).tracking(0.8)
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(program.level.color).clipShape(Capsule())
                        .fixedSize()
                    Text(program.category.rawValue.uppercased())
                        .font(.system(size: 9, weight: .bold)).tracking(0.6)
                        .foregroundColor(.white.opacity(0.75))
                        .lineLimit(1)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Color.white.opacity(0.12)).clipShape(Capsule())
                        .fixedSize()
                }
                Text(program.title)
                    .font(.system(size: 32, weight: .black))
                    .foregroundColor(.white)
                HStack(spacing: 12) {
                    Label("\(program.durationMinutes) min", systemImage: "clock")
                    Label("\(program.timesPerWeek)×/week", systemImage: "calendar")
                    Label("\(program.caloriesBurn) cal", systemImage: "flame.fill")
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.5))
            }
            .padding(18)
        }
    }

    // MARK: Detail Body

    private var detailBody: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Stats
            HStack {
                ForEach([
                    ("\(program.durationMinutes)", "Minutes",  "clock"),
                    ("\(program.timesPerWeek)×",   "Per Week", "calendar"),
                    ("\(program.totalWeeks)",        "Weeks",   "flag.fill"),
                    ("\(program.caloriesBurn)",      "Cal/Sess","flame.fill")
                ], id: \.0) { stat in
                    VStack(spacing: 4) {
                        Image(systemName: stat.2)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(hex: "DA291C"))
                        Text(stat.0)
                            .font(.system(size: 19, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(stat.1)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.white.opacity(0.35))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(14)
            .background(Color(hex: "121212"))
            .clipShape(RoundedRectangle(cornerRadius: 16))

            // AI Form Analysis Card
            Button { showCamera = true } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(hex: "DA291C").opacity(0.12))
                            .frame(width: 48, height: 48)
                        Image(systemName: "camera.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Color(hex: "DA291C"))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("AI Form Analysis")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text("Use camera to check your \(program.title.lowercased()) form")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.white.opacity(0.45))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(hex: "DA291C").opacity(0.6))
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color(hex: "141414"))
                        .overlay(RoundedRectangle(cornerRadius: 16)
                            .stroke(Color(hex: "DA291C").opacity(0.22), lineWidth: 0.5))
                )
            }
            .buttonStyle(.plain)

            // About
            VStack(alignment: .leading, spacing: 7) {
                Text("About")
                    .font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                Text(program.description)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.white.opacity(0.55))
                    .lineSpacing(5)
            }

            // Exercises
            if !program.exercises.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Exercises")
                        .font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                    ForEach(Array(program.exercises.enumerated()), id: \.element.id) { idx, ex in
                        ExerciseRow(index: idx + 1, exercise: ex)
                    }
                }
            }

            // Start Button
            Button {
                viewModel.startSession(for: program)
                onStart()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill").font(.system(size: 15, weight: .bold))
                    Text("Start Workout").font(.system(size: 16, weight: .black, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(17)
                .background(LinearGradient(
                    colors: [Color(hex: "FF4D2E"), Color(hex: "DA291C")],
                    startPoint: .leading, endPoint: .trailing
                ))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: Color(hex: "DA291C").opacity(0.4), radius: 10, y: 5)
            }
            .buttonStyle(.plain)
            .padding(.top, 6).padding(.bottom, 16)
        }
    }
}
