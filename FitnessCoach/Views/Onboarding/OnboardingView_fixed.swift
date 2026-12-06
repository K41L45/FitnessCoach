// OnboardingView.swift — Fixed: Save nama ke UserDefaults
// Nama yang diinput user tersimpan dan muncul di seluruh app

import SwiftUI

struct OnboardingView: View {

    @EnvironmentObject var appState: AppState
    @EnvironmentObject var userViewModel: UserViewModel
    @State private var currentPage: Int   = 0
    @State private var name: String       = ""
    @State private var selectedGoal: FitnessGoal    = .muscleGain
    @State private var selectedLevel: FitnessLevel  = .intermediate
    @State private var calorieGoal: Double = 2400
    @State private var weightKg: Double    = 75
    @State private var heightCm: Double    = 178

    var body: some View {
        ZStack {
            Color(hex: "0A0A0A").ignoresSafeArea()
            VStack(spacing: 0) {
                progressDots.padding(.top, 16)
                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    namePage.tag(1)
                    goalPage.tag(2)
                    levelPage.tag(3)
                    metricsPage.tag(4)
                    caloriePage.tag(5)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(AppTheme.spring, value: currentPage)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var progressDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<6) { i in
                RoundedRectangle(cornerRadius: 3)
                    .fill(i <= currentPage
                          ? Color(hex: "DA291C")
                          : Color.white.opacity(0.15))
                    .frame(width: i == currentPage ? 24 : 6, height: 6)
                    .animation(AppTheme.spring, value: currentPage)
            }
        }
    }

    private var welcomePage: some View {
        OnboardingPage {
            Spacer()
            VStack(spacing: 20) {
                Text("🏋️")
                    .font(.system(size: 80))
                VStack(spacing: 8) {
                    // ✅ Nama app diubah
                    Text("南京晓庄")
                        .font(.system(size: 36, weight: .black))
                        .foregroundColor(Color(hex: "DA291C"))
                    Text("Fitness Coach")
                        .font(.system(size: 28, weight: .black))
                        .foregroundColor(.white)
                    Text("Train smarter. Recover faster.\nBecome unstoppable.")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }
            }
            Spacer()
            OnboardingNextButton(label: "Get Started") { currentPage = 1 }
        }
    }

    private var namePage: some View {
        OnboardingPage {
            Spacer()
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeadline(
                    title: "What's your name?",
                    subtitle: "We'll personalize your experience")
                TextField("Your name", text: $name)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .padding(16)
                    .background(Color(hex: "1C1C1C"))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                name.isEmpty
                                    ? Color.white.opacity(0.08)
                                    : Color(hex: "DA291C"),
                                lineWidth: 1)
                    )
                    .autocorrectionDisabled()
            }
            Spacer()
            OnboardingNextButton(
                label: "Continue",
                isEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty
            ) {
                // ✅ FIX: Simpan nama ke user DAN ke UserDefaults
                userViewModel.user.name = name.trimmingCharacters(in: .whitespaces)
                UserDefaults.standard.set(
                    name.trimmingCharacters(in: .whitespaces),
                    forKey: "userName")
                currentPage = 2
            }
        }
    }

    private var goalPage: some View {
        OnboardingPage {
            Spacer()
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeadline(
                    title: "Primary Goal",
                    subtitle: "What are you training for?")
                VStack(spacing: 10) {
                    ForEach(FitnessGoal.allCases, id: \.self) { goal in
                        GoalOptionRow(
                            goal: goal,
                            isSelected: selectedGoal == goal
                        ) {
                            withAnimation(AppTheme.spring) {
                                selectedGoal = goal
                            }
                        }
                    }
                }
            }
            Spacer()
            OnboardingNextButton(label: "Continue") {
                userViewModel.user.primaryGoal = selectedGoal
                currentPage = 3
            }
        }
    }

    private var levelPage: some View {
        OnboardingPage {
            Spacer()
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeadline(
                    title: "Fitness Level",
                    subtitle: "We'll tailor workouts for you")
                VStack(spacing: 10) {
                    ForEach(FitnessLevel.allCases, id: \.self) { level in
                        LevelOptionRow(
                            level: level,
                            isSelected: selectedLevel == level
                        ) {
                            withAnimation(AppTheme.spring) {
                                selectedLevel = level
                            }
                        }
                    }
                }
            }
            Spacer()
            OnboardingNextButton(label: "Continue") {
                userViewModel.user.fitnessLevel = selectedLevel
                currentPage = 4
            }
        }
    }

    private var metricsPage: some View {
        OnboardingPage {
            Spacer()
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeadline(
                    title: "Your Stats",
                    subtitle: "Used to calculate personalized goals")
                VStack(spacing: 16) {
                    MetricSlider(
                        label: "Weight",
                        value: $weightKg,
                        range: 40...150,
                        unit: "kg",
                        format: "%.0f")
                    MetricSlider(
                        label: "Height",
                        value: $heightCm,
                        range: 140...220,
                        unit: "cm",
                        format: "%.0f")
                }
            }
            Spacer()
            OnboardingNextButton(label: "Continue") {
                userViewModel.user.weightKg  = weightKg
                userViewModel.user.heightCm  = heightCm
                currentPage = 5
            }
        }
    }

    private var caloriePage: some View {
        OnboardingPage {
            Spacer()
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeadline(
                    title: "Daily Calorie Goal",
                    subtitle: "We suggest based on your stats")
                VStack(spacing: 16) {
                    Text("\(Int(calorieGoal))")
                        .font(.system(size: 72, weight: .black))
                        .foregroundColor(Color(hex: "DA291C"))
                        .frame(maxWidth: .infinity)
                    Text("kcal per day")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.5))
                        .frame(maxWidth: .infinity)
                    Slider(value: $calorieGoal, in: 1200...4000, step: 50)
                        .tint(Color(hex: "DA291C"))
                        .padding(.horizontal, 4)
                }
                .padding(20)
                .background(Color(hex: "1C1C1C"))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            Spacer()
            OnboardingNextButton(label: "Start Training 🔥") {
                userViewModel.user.dailyCalorieGoal = Int(calorieGoal)
                withAnimation(AppTheme.spring) {
                    appState.hasCompletedOnboarding = true
                }
            }
        }
    }
}

// MARK: - Reusable Onboarding Components
struct OnboardingPage<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 24) { content() }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct OnboardingHeadline: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 30, weight: .black))
                .foregroundColor(.white)
            Text(subtitle)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.5))
        }
    }
}

struct OnboardingNextButton: View {
    let label: String
    var isEnabled: Bool = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(18)
                .background(
                    isEnabled
                        ? LinearGradient(
                            colors: [Color(hex: "DA291C"), Color(hex: "A8200D")],
                            startPoint: .leading,
                            endPoint: .trailing)
                        : LinearGradient(
                            colors: [Color.white.opacity(0.1),
                                     Color.white.opacity(0.08)],
                            startPoint: .leading,
                            endPoint: .trailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .disabled(!isEnabled)
        .buttonStyle(.plain)
    }
}

struct GoalOptionRow: View {
    let goal: FitnessGoal
    let isSelected: Bool
    let action: () -> Void

    private var icon: String {
        switch goal {
        case .weightLoss:    return "flame.fill"
        case .muscleGain:    return "dumbbell.fill"
        case .endurance:     return "heart.fill"
        case .flexibility:   return "figure.mind.and.body"
        case .generalHealth: return "star.fill"
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundColor(isSelected ? .white : Color(hex: "DA291C"))
                    .frame(width: 28)
                Text(goal.rawValue)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .white.opacity(0.75))
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.white)
                        .font(.system(size: 18))
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? Color(hex: "DA291C") : Color(hex: "1C1C1C"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                isSelected ? Color(hex: "A8200D")
                                           : Color.white.opacity(0.08),
                                lineWidth: 0.5)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

struct LevelOptionRow: View {
    let level: FitnessLevel
    let isSelected: Bool
    let action: () -> Void

    private var desc: String {
        switch level {
        case .beginner:     return "New to regular training"
        case .intermediate: return "Training 2–4 times a week"
        case .advanced:     return "Training 5+ times a week"
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Circle()
                    .fill(level.color.opacity(isSelected ? 1 : 0.2))
                    .frame(width: 12, height: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(level.rawValue)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(isSelected ? .white : .white.opacity(0.75))
                    Text(desc)
                        .font(.system(size: 11))
                        .foregroundColor(isSelected ? .white.opacity(0.7)
                                                    : .white.opacity(0.4))
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(level.color)
                        .font(.system(size: 18))
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(hex: "1C1C1C"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                isSelected ? level.color.opacity(0.5)
                                           : Color.white.opacity(0.08),
                                lineWidth: isSelected ? 1 : 0.5)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

struct MetricSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let unit: String
    let format: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
                Spacer()
                Text(String(format: "\(format) \(unit)", value))
                    .font(.system(size: 18, weight: .black))
                    .foregroundColor(.white)
            }
            Slider(value: $value, in: range, step: 0.5)
                .tint(Color(hex: "DA291C"))
        }
        .padding(16)
        .background(Color(hex: "1C1C1C"))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.07), lineWidth: 0.5)
        )
    }
}
