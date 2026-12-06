// ProgressAndProfileViews.swift — Full-Screen Premium
import SwiftUI

// MARK: ══════════════════════════════════
// MARK: Progress View
// MARK: ══════════════════════════════════

struct FitnessProgressView: View {

    @ObservedObject var viewModel: FitnessProgressViewModel
    @State private var animateBars = false
    @State private var animateRing = false

    var body: some View {
        ZStack(alignment: .top) {
            Color(hex: "080808").ignoresSafeArea()

            // Left-side red glow
            RadialGradient(
                colors: [Color(hex: "DA291C").opacity(0.16), .clear],
                center: .init(x: 0.12, y: 0.0),
                startRadius: 0, endRadius: 260
            )
            .ignoresSafeArea()
            .frame(maxWidth: .infinity).frame(height: 280)

            VStack(spacing: 0) {
                progressHeader

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        streakBanner.padding(.horizontal, 16)
                        weeklyRingCard.padding(.horizontal, 16)
                        barChartCard.padding(.horizontal, 16)
                        weeklyGrid.padding(.horizontal, 16)
                        achievementsSection.padding(.horizontal, 16)
                        Spacer().frame(height: 16)
                    }
                    .padding(.top, 14)
                }
            }
        }
    }

    // MARK: - Header

    private var progressHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Progress")
                    .font(.system(size: 32, weight: .black))
                    .foregroundColor(.white)
                Text("Your fitness journey")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.35))
            }
            Spacer()
            // Period picker
            HStack(spacing: 0) {
                ForEach(FitnessProgressViewModel.StatsPeriod.allCases, id: \.self) { p in
                    Button(p.rawValue) {
                        withAnimation(AppTheme.spring) { viewModel.selectedPeriod = p }
                    }
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(viewModel.selectedPeriod == p ? .white : .white.opacity(0.3))
                    .padding(.horizontal, 11).padding(.vertical, 6)
                    .background(Capsule().fill(viewModel.selectedPeriod == p ? Color(hex: "DA291C") : Color.clear))
                }
            }
            .padding(3)
            .background(Color(hex: "151515"))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.07), lineWidth: 0.5))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color(hex: "080808").ignoresSafeArea(edges: .top))
    }

    // MARK: - Streak Banner

    private var streakBanner: some View {
        HStack(spacing: 14) {
            Text("🔥").font(.system(size: 44))

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(viewModel.currentStreak)")
                        .font(.system(size: 40, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("Days")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white.opacity(0.65))
                }
                Text("Current streak — keep going! 💪")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
            }

            Spacer()

            VStack(spacing: 2) {
                Text("BEST")
                    .font(.system(size: 9, weight: .black)).tracking(1)
                    .foregroundColor(.white.opacity(0.4))
                Text("21")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(Color(hex: "F1C40F"))
                Text("days")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.35))
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(
                    colors: [Color(hex: "2D0A08"), Color(hex: "1A0604")],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color(hex: "DA291C").opacity(0.28), lineWidth: 0.5))
        )
        .shadow(color: Color(hex: "DA291C").opacity(0.18), radius: 14, y: 5)
    }

    // MARK: - Weekly Ring Card

    private var weeklyRingCard: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.06), lineWidth: 11).frame(width: 108)
                Circle()
                    .trim(from: 0, to: animateRing ? min(Double(viewModel.weeklyWorkoutsCount) / 7.0, 1) : 0)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [Color(hex: "FF6B35"), Color(hex: "DA291C"), Color(hex: "FF2D55")]),
                            center: .center, startAngle: .degrees(-90), endAngle: .degrees(270)
                        ),
                        style: StrokeStyle(lineWidth: 11, lineCap: .round)
                    )
                    .frame(width: 108)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Color(hex: "DA291C").opacity(0.45), radius: 7)
                    .animation(.easeInOut(duration: 1.4).delay(0.3), value: animateRing)
                VStack(spacing: 1) {
                    Text("\(viewModel.weeklyWorkoutsCount)/7")
                        .font(.system(size: 19, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("this week")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(.white.opacity(0.38))
                }
            }
            .onAppear { animateRing = true }

            VStack(alignment: .leading, spacing: 12) {
                ProgressStatRow(icon: "flame.fill",  color: Color(hex: "DA291C"), value: "\(viewModel.weeklyTotalCals)",            label: "Cals burned")
                ProgressStatRow(icon: "figure.walk", color: Color(hex: "5AC8FA"), value: "\(viewModel.weeklyTotalSteps / 1000)k",   label: "Steps total")
                ProgressStatRow(icon: "timer",       color: Color(hex: "F1C40F"), value: "\(viewModel.weeklyActiveMinutes)m",       label: "Active time")
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.06), lineWidth: 0.5))
        )
    }

    // MARK: - Bar Chart Card

    private var barChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Calories Burned")
                    .font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                Spacer()
                Text("This Week")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.28))
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(viewModel.weeklyCalories.enumerated()), id: \.offset) { idx, cal in
                    VStack(spacing: 5) {
                        if cal > 0 {
                            Text("\(Int(cal))")
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .foregroundColor(idx == 5 ? Color.white : .white.opacity(0.4))
                        }
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color.white.opacity(0.04)).frame(height: 100)
                            RoundedRectangle(cornerRadius: 5)
                                .fill(idx == 5
                                    ? LinearGradient(colors: [Color(hex: "FF6B35"), Color(hex: "DA291C")], startPoint: .top, endPoint: .bottom)
                                    : LinearGradient(colors: [Color(hex: "DA291C").opacity(0.45), Color(hex: "DA291C").opacity(0.12)], startPoint: .top, endPoint: .bottom)
                                )
                                .frame(height: animateBars ? max(6, (cal / max(viewModel.maxCalories, 1)) * 100) : 3)
                                .animation(.easeOut(duration: 0.65).delay(Double(idx) * 0.07), value: animateBars)
                        }
                        Text(viewModel.dayLabels[idx])
                            .font(.system(size: 9, weight: idx == 5 ? .bold : .medium))
                            .foregroundColor(idx == 5 ? Color.white : .white.opacity(0.3))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .onAppear { animateBars = true }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.06), lineWidth: 0.5))
        )
    }

    // MARK: - Weekly Stats Grid

    private var weeklyGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
            spacing: 10
        ) {
            WeeklyStatBox(value: "\(viewModel.weeklyWorkoutsCount)", label: "Workouts Done", icon: "dumbbell.fill", color: Color(hex: "DA291C"))
            WeeklyStatBox(value: "\(viewModel.weeklyTotalCals)",    label: "Cals Burned",   icon: "flame.fill",    color: Color(hex: "5AC8FA"))
            WeeklyStatBox(value: "\(viewModel.weeklyTotalSteps / 1000)k", label: "Total Steps", icon: "figure.walk", color: Color(hex: "2ECC71"))
            WeeklyStatBox(value: "\(viewModel.weeklyActiveMinutes)m",      label: "Active Time", icon: "timer",       color: Color(hex: "F1C40F"))
        }
    }

    // MARK: - Achievements

    private var achievementsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Achievements 🏆")
                    .font(.system(size: 19, weight: .black)).foregroundColor(.white)
                Spacer()
                Text("\(Achievement.all.filter(\.isEarned).count)/\(Achievement.all.count)")
                    .font(.system(size: 11, weight: .bold)).foregroundColor(.white.opacity(0.3))
            }
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3),
                spacing: 9
            ) {
                ForEach(Achievement.all) { ach in AchievementBadge(achievement: ach) }
            }
        }
    }
}

// MARK: - Progress Stat Row

struct ProgressStatRow: View {
    let icon: String
    let color: Color
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(color).frame(width: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.35))
            }
        }
    }
}

// MARK: ══════════════════════════════════
// MARK: Profile View
// MARK: ══════════════════════════════════

struct ProfileView: View {

    @ObservedObject var viewModel: UserViewModel
    @EnvironmentObject var appState: AppState
    @State private var showSignOut      = false
    @State private var showCalorieEdit  = false

    var body: some View {
        ZStack(alignment: .top) {
            Color(hex: "080808").ignoresSafeArea()

            VStack(spacing: 0) {
                profileNav
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        heroSection
                        statsBar.padding(.horizontal, 16)
                        settingsGroups.padding(.horizontal, 16)
                        signOutButton.padding(.horizontal, 16).padding(.bottom, 16)
                    }
                    .padding(.top, 8)
                }
            }
        }
        .alert("Sign Out", isPresented: $showSignOut) {
            Button("Sign Out", role: .destructive) { viewModel.signOut(appState: appState) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to sign out?")
        }
        .sheet(isPresented: $showCalorieEdit) {
            CalorieGoalSheet(currentGoal: viewModel.user.dailyCalorieGoal) { viewModel.updateCalorieGoal($0) }
        }
    }

    // MARK: - Nav Bar

    private var profileNav: some View {
        HStack {
            Text("Profile")
                .font(.system(size: 32, weight: .black))
                .foregroundColor(.white)
            Spacer()
            Button {} label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color(hex: "181818"))
                        .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 0.5)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(Color(hex: "080808").ignoresSafeArea(edges: .top))
    }

    // MARK: - Hero

    private var heroSection: some View {
        ZStack {
            Rectangle()
                .fill(LinearGradient(
                    colors: [Color(hex: "1A0604"), Color(hex: "080808")],
                    startPoint: .top, endPoint: .bottom
                ))
                .frame(height: 210)

            Circle()
                .fill(Color(hex: "DA291C").opacity(0.1))
                .frame(width: 240, height: 240)
                .blur(radius: 55)
                .offset(y: -30)

            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color(hex: "FF4D2E"), Color(hex: "DA291C"), Color(hex: "A8200D")],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                    Text(viewModel.initials)
                        .font(.system(size: 28, weight: .black))
                        .foregroundColor(.white)
                }
                .frame(width: 80, height: 80)
                .overlay(Circle().stroke(
                    LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.04)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 2
                ))
                .shadow(color: Color(hex: "DA291C").opacity(0.3), radius: 14)

                VStack(spacing: 4) {
                    Text(viewModel.user.name)
                        .font(.system(size: 22, weight: .black))
                        .foregroundColor(.white)
                    Text(viewModel.user.email)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.3))
                }

                Text(viewModel.user.fitnessLevel.rawValue.uppercased())
                    .font(.system(size: 9, weight: .black)).tracking(1.5)
                    .foregroundColor(viewModel.user.fitnessLevel.color)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(viewModel.user.fitnessLevel.color.opacity(0.1))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(viewModel.user.fitnessLevel.color.opacity(0.3), lineWidth: 0.5))
            }
            .padding(.bottom, 20)
        }
    }

    // MARK: - Stats Bar

    private var statsBar: some View {
        HStack(spacing: 0) {
            ForEach([("14", "Streak",   "🔥"),
                     ("42", "Workouts", "💪"),
                     ("18k","Cals",     "⚡️")], id: \.0) { val, lbl, emoji in
                VStack(spacing: 4) {
                    Text(emoji).font(.system(size: 16))
                    Text(val)
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundColor(Color(hex: "DA291C"))
                    Text(lbl)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(.white.opacity(0.35))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                if val != "18k" {
                    Rectangle().fill(Color.white.opacity(0.07)).frame(width: 0.5, height: 36)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 18)
            .fill(Color(hex: "111111"))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.06), lineWidth: 0.5))
        )
    }

    // MARK: - Settings

    private var settingsGroups: some View {
        VStack(spacing: 10) {
            SettingsGroup {
                SettingsRow(icon: "target",      title: "Daily Calorie Goal",
                            subtitle: "\(viewModel.user.dailyCalorieGoal) kcal") { showCalorieEdit = true }
                SettingsRow(icon: "person.fill", title: "Personal Info",
                            subtitle: "\(Int(viewModel.user.weightKg))kg · \(Int(viewModel.user.heightCm))cm") {}
                SettingsRow(icon: "trophy.fill", title: "Fitness Goal",
                            subtitle: viewModel.user.primaryGoal.rawValue) {}
            }
            SettingsGroup {
                SettingsToggleRow(icon: "heart.fill",   iconColor: Color(hex: "DA291C"),
                                  title: "Apple Health Sync",  subtitle: "Read steps, calories & workouts",
                                  isOn: $viewModel.healthSyncEnabled)
                SettingsToggleRow(icon: "bell.fill",    iconColor: Color(hex: "F1C40F"),
                                  title: "Workout Reminders",  subtitle: "Daily at 7:00 AM",
                                  isOn: $viewModel.notificationsEnabled)
                SettingsToggleRow(icon: "moon.fill",    iconColor: AppTheme.purple,
                                  title: "Dark Mode",          subtitle: "Always on for best experience",
                                  isOn: $viewModel.darkModeEnabled)
            }
            SettingsGroup {
                SettingsRow(icon: "lock.shield.fill",        title: "Privacy & Permissions", subtitle: "") {}
                SettingsRow(icon: "questionmark.circle.fill", title: "Help & Support",       subtitle: "") {}
            }
        }
    }

    // MARK: - Sign Out

    private var signOutButton: some View {
        Button { showSignOut = true } label: {
            HStack(spacing: 9) {
                Image(systemName: "arrow.backward.square.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: "DA291C"))
                Text("Sign Out")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: "DA291C"))
                Spacer()
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: "DA291C").opacity(0.18), lineWidth: 0.5))
            )
        }
        .buttonStyle(.plain)
    }
}
