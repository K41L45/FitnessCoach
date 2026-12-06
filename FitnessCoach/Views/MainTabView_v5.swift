import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var healthManager: HealthKitManager
    @EnvironmentObject var userViewModel: UserViewModel

    @StateObject private var homeVM     = HomeViewModel(healthManager: HealthKitManager())
    @StateObject private var workoutVM  = WorkoutViewModel()
    @StateObject private var progressVM = FitnessProgressViewModel(healthManager: HealthKitManager())

    @State private var selectedTab: AppTab = .home
    @State private var showActiveWorkout   = false
    @Namespace private var pill

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(viewModel: homeVM)
                .environmentObject(workoutVM)
                .tag(AppTab.home)

            WorkoutsView(viewModel: workoutVM)
                .tag(AppTab.workouts)

            CoachView()
                .tag(AppTab.coach)

            FitnessProgressView(viewModel: progressVM)
                .tag(AppTab.progress)

            ProfileView(viewModel: userViewModel)
                .tag(AppTab.profile)
        }
        // Completely hide UITabBar — removes native tab bar AND its safe area
        .toolbar(.hidden, for: .tabBar)
        // Our custom bar re-adds the correct safe area for all child ScrollViews
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomContainer
                .background(Color(hex: "0C0C0C").ignoresSafeArea(edges: .bottom))
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $showActiveWorkout) {
            ActiveWorkoutView(viewModel: workoutVM)
        }
        .onChange(of: workoutVM.isWorkoutActive) { active in
            if active {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    showActiveWorkout = true
                }
            } else {
                showActiveWorkout = false
            }
        }
    }

    // MARK: - Bottom Container

    private var bottomContainer: some View {
        VStack(spacing: 0) {
            if workoutVM.isWorkoutActive, let s = workoutVM.activeSession {
                ActiveWorkoutBar(
                    session: s,
                    elapsed: workoutVM.sessionElapsedFormatted,
                    onTap: { selectedTab = .workouts }
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .animation(AppTheme.spring, value: workoutVM.isWorkoutActive)
            }
            tabBar
        }
    }

    // MARK: - Tab Bar

    private var tabBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 0.5)
            HStack(spacing: 0) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    tabItem(tab)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .frame(height: 49)
        }
    }

    private func tabItem(_ tab: AppTab) -> some View {
        let on = selectedTab == tab
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if on {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(hex: "DA291C").opacity(0.13))
                            .frame(width: 46, height: 28)
                            .matchedGeometryEffect(id: "PILL", in: pill)
                    }
                    Image(systemName: on ? tab.icon : tab.inactiveIcon)
                        .font(.system(size: 18, weight: on ? .semibold : .regular))
                        .foregroundColor(on ? Color(hex: "DA291C") : Color(hex: "5E5E65"))
                        .animation(.spring(response: 0.22, dampingFraction: 0.7), value: on)
                }
                .frame(width: 46, height: 28)
                Text(tabName(tab))
                    .font(.system(size: 9.5, weight: on ? .semibold : .regular))
                    .foregroundColor(on ? Color(hex: "DA291C") : Color(hex: "5E5E65"))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func tabName(_ tab: AppTab) -> String {
        switch tab {
        case .home:     return "Home"
        case .workouts: return "Train"
        case .coach:    return "AI"
        case .progress: return "Progress"
        case .profile:  return "Profile"
        }
    }
}

// MARK: - Active Workout Bar

struct ActiveWorkoutBar: View {
    let session: WorkoutSession
    let elapsed: String
    let onTap: () -> Void
    @State private var pulse = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 20, height: 20)
                        .scaleEffect(pulse ? 1.5 : 0.85)
                        .animation(
                            .easeInOut(duration: 0.75).repeatForever(autoreverses: true),
                            value: pulse
                        )
                    Circle().fill(Color.white).frame(width: 7, height: 7)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(session.program.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                    Text(session.currentExercise?.name ?? "In progress")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.6))
                }

                Spacer()

                Text(elapsed)
                    .font(.system(size: 15, weight: .black, design: .monospaced))
                    .foregroundColor(.white)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.45))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 15)
                    .fill(LinearGradient(
                        colors: [Color(hex: "E8321F"), Color(hex: "C4220F")],
                        startPoint: .leading, endPoint: .trailing
                    ))
                    .shadow(color: Color(hex: "DA291C").opacity(0.4), radius: 10, y: 4)
            )
        }
        .buttonStyle(.plain)
        .onAppear { pulse = true }
    }
}
