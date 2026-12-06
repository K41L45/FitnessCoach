// SharedComponents.swift
// All reusable UI components — premium redesign with real workout photos

import SwiftUI

// MARK: ─────────────────────────────────────────
// MARK: WorkoutCategory Extensions (image & accent)
// MARK: ─────────────────────────────────────────

extension WorkoutCategory {

    var imageURL: String {
        switch self {
        case .strength:
            return "https://images.unsplash.com/photo-1517836357463-d25dfeac3438?auto=format&fit=crop&w=800&q=80"
        case .cardio:
            return "https://images.unsplash.com/photo-1571008887538-b36bb32f4571?auto=format&fit=crop&w=800&q=80"
        case .hiit:
            return "https://images.unsplash.com/photo-1549060279-7e168fcee0c2?auto=format&fit=crop&w=800&q=80"
        case .yoga:
            return "https://images.unsplash.com/photo-1544367567-0f2fcb009e0b?auto=format&fit=crop&w=800&q=80"
        case .stretching:
            return "https://images.unsplash.com/photo-1518611012118-696072aa579a?auto=format&fit=crop&w=800&q=80"
        case .endurance:
            return "https://images.unsplash.com/photo-1552674605-db6ffd4facb5?auto=format&fit=crop&w=800&q=80"
        case .fatLoss:
            return "https://images.unsplash.com/photo-1434608519344-49d77a699e1d?auto=format&fit=crop&w=800&q=80"
        case .mobility:
            return "https://images.unsplash.com/photo-1594381898411-846e7d193883?auto=format&fit=crop&w=800&q=80"
        }
    }

    var accentColor: Color {
        switch self {
        case .strength:   return Color(hex: "FF6B35")
        case .cardio:     return Color(hex: "DA291C")
        case .hiit:       return Color(hex: "FF2D00")
        case .yoga:       return Color(hex: "7E5CF6")
        case .stretching: return Color(hex: "5AC8FA")
        case .endurance:  return Color(hex: "DA291C")
        case .fatLoss:    return Color(hex: "FF9500")
        case .mobility:   return Color(hex: "2ECC71")
        }
    }
}

// MARK: ─────────────────────────────────────────
// MARK: Reusable Photo Background
// MARK: ─────────────────────────────────────────

struct WorkoutPhotoBackground: View {
    let url: String
    let category: WorkoutCategory

    var body: some View {
        LinearGradient(
            colors: category.gradientColors + [category.accentColor.opacity(0.3)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay {
            AsyncImage(url: URL(string: url)) { phase in
                if case .success(let image) = phase {
                    image
                        .resizable()
                        .scaledToFill()
                }
            }
        }
    }
}

// MARK: ─────────────────────────────────────────
// MARK: HOME COMPONENTS
// MARK: ─────────────────────────────────────────

// Calorie stat row (icon + label + value) — used in activity card
struct CalStatRow: View {
    let icon: String
    let color: Color
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(0.15))
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(color)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.45))
            }
        }
    }
}

// CalStatBox — small grid stat (GOAL, EATEN, etc.)
struct CalStatBox: View {
    let value: String
    let label: String
    let valueColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundColor(valueColor)
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.white.opacity(0.35))
                .tracking(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(hex: "161616"))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(valueColor.opacity(0.15), lineWidth: 0.5)
                )
        )
    }
}

// Health stat pill — compact horizontal design
struct HealthStatCard: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(color)
            }
            VStack(spacing: 2) {
                Text(value)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.4))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(hex: "131313"))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(color.opacity(0.18), lineWidth: 0.5)
                )
        )
    }
}

// Workout mini card — Home horizontal scroll, with real photo
struct WorkoutMiniCard: View {
    let program: WorkoutProgram
    let onStart: () -> Void

    var body: some View {
        Button(action: onStart) {
            ZStack(alignment: .bottomLeading) {
                // Photo background
                WorkoutPhotoBackground(
                    url: program.photoURL,
                    category: program.category
                )
                .frame(width: 165, height: 210)
                .clipped()

                // Gradient overlay
                LinearGradient(
                    colors: [.black.opacity(0.88), .black.opacity(0.3), .clear],
                    startPoint: .bottom,
                    endPoint: .top
                )

                // Content
                VStack(alignment: .leading, spacing: 4) {
                    if program.isFeatured {
                        Text("🔥 HOT")
                            .font(.system(size: 9, weight: .black))
                            .tracking(0.5)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(hex: "DA291C"))
                            .clipShape(Capsule())
                    }
                    Text(program.title)
                        .font(.system(size: 14, weight: .black))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.system(size: 9))
                            .foregroundColor(.white.opacity(0.6))
                        Text("\(program.durationMinutes) min")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                        Text("·")
                            .foregroundColor(.white.opacity(0.3))
                        Text(program.level.rawValue)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(program.level.color)
                    }
                }
                .padding(12)
            }
            .frame(width: 165, height: 210)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

// Calorie goal editor sheet
struct CalorieGoalSheet: View {
    @State private var goal: Double
    let onSave: (Int) -> Void
    @Environment(\.dismiss) var dismiss

    init(currentGoal: Int, onSave: @escaping (Int) -> Void) {
        _goal = State(initialValue: Double(currentGoal))
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 36) {
                Spacer()

                VStack(spacing: 8) {
                    Text("\(Int(goal))")
                        .font(.system(size: 72, weight: .black, design: .rounded))
                        .foregroundColor(Color(hex: "DA291C"))
                    Text("kcal daily goal")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                }

                VStack(spacing: 12) {
                    HStack {
                        Text("1,200").font(.system(size: 12)).foregroundColor(.white.opacity(0.35))
                        Spacer()
                        Text("4,000").font(.system(size: 12)).foregroundColor(.white.opacity(0.35))
                    }
                    .padding(.horizontal, 28)

                    Slider(value: $goal, in: 1200...4000, step: 50)
                        .tint(Color(hex: "DA291C"))
                        .padding(.horizontal, 24)
                }

                Button {
                    onSave(Int(goal))
                    dismiss()
                } label: {
                    Text("Save Goal")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(18)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "FF4D2E"), Color(hex: "DA291C")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 24)
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(hex: "0D0D0D"))
            .navigationTitle("Calorie Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(Color(hex: "DA291C"))
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: ─────────────────────────────────────────
// MARK: WORKOUT COMPONENTS
// MARK: ─────────────────────────────────────────

// Category filter pill — horizontal scrollable
struct CategoryButton: View {
    let category: WorkoutCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: category.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isSelected ? .white : Color(hex: "DA291C"))
                Text(category.rawValue)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(isSelected ? .white : .white.opacity(0.7))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(isSelected ? Color(hex: "DA291C") : Color(hex: "1A1A1A"))
                    .overlay(
                        Capsule()
                            .stroke(
                                isSelected ? Color.clear : Color.white.opacity(0.08),
                                lineWidth: 0.5
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .animation(AppTheme.springFast, value: isSelected)
    }
}

// Program card — list view, full-width photo card
struct ProgramCard: View {
    let program: WorkoutProgram
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottom) {
                // Photo
                WorkoutPhotoBackground(
                    url: program.photoURL,
                    category: program.category
                )

                // Bottom gradient overlay
                LinearGradient(
                    colors: [.black.opacity(0.95), .black.opacity(0.5), .clear],
                    startPoint: .bottom,
                    endPoint: .top
                )
                .frame(height: 200)

                // Content
                VStack(alignment: .leading, spacing: 10) {
                    // Level + Category badge
                    HStack(spacing: 6) {
                        Text(program.level.rawValue.uppercased())
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(program.level.color)
                            .clipShape(Capsule())
                            .fixedSize()

                        Text(program.category.rawValue.uppercased())
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white.opacity(0.8))
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Capsule())
                            .fixedSize()

                        Spacer()

                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.white)
                            Text("\(program.caloriesBurn) cal")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.5))
                        .clipShape(Capsule())
                    }

                    // Title
                    Text(program.title)
                        .font(.system(size: 26, weight: .black))
                        .foregroundColor(.white)
                        .lineLimit(2)

                    // Trainer + meta
                    HStack(spacing: 10) {
                        TrainerAvatar(name: program.trainerName)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(program.trainerName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.9))
                            HStack(spacing: 6) {
                                MetaPill(value: "\(program.durationMinutes)", unit: "min")
                                MetaPill(value: "\(program.timesPerWeek)×", unit: "week")
                                MetaPill(value: "\(program.totalWeeks)", unit: program.totalWeeks == 1 ? "wk" : "wks")
                            }
                        }

                        Spacer()

                        // Arrow button
                        ZStack {
                            Circle()
                                .fill(Color(hex: "DA291C"))
                                .frame(width: 36, height: 36)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(16)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .clipped()
        }
        .buttonStyle(.plain)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
        )
    }
}

// Trainer avatar circle
struct TrainerAvatar: View {
    let name: String

    var initials: String {
        name.split(separator: " ")
            .compactMap(\.first).map(String.init)
            .joined()
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "DA291C"), Color(hex: "A8200D")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Text(initials)
                .font(.system(size: 11, weight: .black))
                .foregroundColor(.white)
        }
        .frame(width: 34, height: 34)
        .overlay(
            Circle()
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
    }
}

// Meta pill (45 min, 5x week, etc.)
struct MetaPill: View {
    let value: String
    let unit: String

    var body: some View {
        HStack(spacing: 2) {
            Text(value)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundColor(.white.opacity(0.9))
            Text(unit)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.white.opacity(0.4))
        }
    }
}

// Exercise row in program detail
struct ExerciseRow: View {
    let index: Int
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(hex: "DA291C").opacity(0.12))
                Text("\(index)")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(Color(hex: "DA291C"))
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 3) {
                Text(exercise.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                if exercise.isTimeBased {
                    Text("\(exercise.durationSeconds ?? 0)s")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))
                } else {
                    Text("\(exercise.sets ?? 0) sets · \(exercise.reps ?? 0) reps")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))
                }
            }

            Spacer()

            Text("\(exercise.restSeconds)s rest")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white.opacity(0.35))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color(hex: "1E1E1E"))
                .clipShape(Capsule())
        }
        .padding(14)
        .background(Color(hex: "131313"))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.06), lineWidth: 0.5)
        )
    }
}

// MARK: ─────────────────────────────────────────
// MARK: SHARED LAYOUT
// MARK: ─────────────────────────────────────────

struct SectionHeader: View {
    let title: String
    var actionLabel: String = ""
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 19, weight: .black))
                .foregroundColor(.white)
            Spacer()
            if !actionLabel.isEmpty, let action {
                Button(actionLabel, action: action)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(hex: "DA291C"))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
    }
}

// MARK: ─────────────────────────────────────────
// MARK: PROGRESS COMPONENTS
// MARK: ─────────────────────────────────────────

struct WeeklyStatBox: View {
    let value: String
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(color.opacity(0.12))
                    .frame(width: 38, height: 38)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(color)
            }
            Text(value)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(hex: "131313"))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(color.opacity(0.14), lineWidth: 0.5)
                )
        )
    }
}

struct AchievementBadge: View {
    let achievement: Achievement

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(
                        achievement.isEarned
                            ? Color(hex: "F1C40F").opacity(0.15)
                            : Color.white.opacity(0.04)
                    )
                    .frame(width: 54, height: 54)

                Image(systemName: achievement.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(
                        achievement.isEarned
                            ? Color(hex: "F1C40F")
                            : .white.opacity(0.18)
                    )
            }

            Text(achievement.title)
                .font(.system(size: 10, weight: achievement.isEarned ? .bold : .regular))
                .foregroundColor(
                    achievement.isEarned ? .white.opacity(0.9) : .white.opacity(0.25)
                )
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .background(Color(hex: "131313"))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    achievement.isEarned
                        ? Color(hex: "F1C40F").opacity(0.3)
                        : Color.white.opacity(0.05),
                    lineWidth: 0.5
                )
        )
    }
}

// MARK: ─────────────────────────────────────────
// MARK: PROFILE / SETTINGS COMPONENTS
// MARK: ─────────────────────────────────────────

struct SettingsGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(Color(hex: "131313"))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.07), lineWidth: 0.5)
        )
    }
}

struct SettingsRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(hex: "DA291C").opacity(0.15))
                        .frame(width: 32, height: 32)
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Color(hex: "DA291C"))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.38))
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.2))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .overlay(
                Rectangle()
                    .fill(Color.white.opacity(0.05))
                    .frame(height: 0.5),
                alignment: .bottom
            )
        }
        .buttonStyle(.plain)
    }
}

struct SettingsToggleRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(iconColor.opacity(0.15))
                    .frame(width: 32, height: 32)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(iconColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.38))
            }

            Spacer()

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(Color(hex: "DA291C"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
}

// MARK: ─────────────────────────────────────────
// MARK: Button Styles & Helpers
// MARK: ─────────────────────────────────────────

struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

extension View {
    func pressEvents(onPress: @escaping () -> Void, onRelease: @escaping () -> Void) -> some View {
        self.simultaneousGesture(
            DragGesture(minimumDistance: 15)
                .onChanged { _ in onPress() }
                .onEnded { _ in onRelease() }
        )
    }
}
