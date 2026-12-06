import SwiftUI

struct HomeView: View {
    @ObservedObject var viewModel: HomeViewModel
    @EnvironmentObject var workoutVM: WorkoutViewModel
    @State private var animateRing = false
    @State private var showCalGoal = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                headerSection
                    .padding(.horizontal, 16)
                activityRingCard
                    .padding(.horizontal, 16)
                challengeCard
                    .padding(.horizontal, 16)
                healthStatsRow
                    .padding(.horizontal, 16)
                forYouSection
                Spacer().frame(height: 8)
            }
            .padding(.top, 10)
        }
        // Background as .background{} so it NEVER affects ScrollView safe area
        .background {
            ZStack {
                Color(hex: "080808")
                // Red glow top-right
                RadialGradient(
                    colors: [Color(hex: "DA291C").opacity(0.18), .clear],
                    center: .init(x: 0.9, y: 0.0),
                    startRadius: 0, endRadius: 280
                )
                .frame(height: 320)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showCalGoal) {
            CalorieGoalSheet(
                currentGoal: viewModel.calorieGoal
            ) { viewModel.calorieGoal = $0 }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(viewModel.greeting)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.42))
                HStack(alignment: .lastTextBaseline, spacing: 0) {
                    Text(viewModel.firstName)
                        .font(.system(size: 30, weight: .black))
                        .foregroundColor(.white)
                    Text(" 💪").font(.system(size: 22))
                }
                Text(viewModel.currentDate)
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(.white.opacity(0.25))
            }
            Spacer()
            ZStack(alignment: .topTrailing) {
                Button {} label: {
                    Image(systemName: "bell")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white.opacity(0.75))
                        .frame(width: 42, height: 42)
                        .background(
                            Circle().fill(Color(hex: "181818"))
                                .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 0.5))
                        )
                }
                .buttonStyle(.plain)
                Circle().fill(Color(hex: "DA291C"))
                    .frame(width: 9, height: 9)
                    .overlay(Circle().stroke(Color(hex: "080808"), lineWidth: 2))
                    .offset(x: 1, y: -1)
            }
        }
        .padding(.top, 6)
    }

    // MARK: - Activity Ring Card

    private var activityRingCard: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.06), lineWidth: 13)
                    .frame(width: 128)

                Circle()
                    .trim(from: 0, to: animateRing ? min(Double(viewModel.dailyStats.steps) / 10000.0, 1) : 0)
                    .stroke(Color(hex: "5AC8FA").opacity(0.36), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .frame(width: 112)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 1.2).delay(0.55), value: animateRing)

                Circle()
                    .trim(from: 0, to: animateRing ? min(viewModel.progressPercent, 1) : 0)
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [Color(hex: "FF6B35"), Color(hex: "DA291C"), Color(hex: "FF2D55")]),
                            center: .center,
                            startAngle: .degrees(-90), endAngle: .degrees(270)
                        ),
                        style: StrokeStyle(lineWidth: 13, lineCap: .round)
                    )
                    .frame(width: 128)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Color(hex: "DA291C").opacity(0.5), radius: 7)
                    .animation(.easeInOut(duration: 1.5).delay(0.3), value: animateRing)

                VStack(spacing: 1) {
                    Text("\(Int(viewModel.progressPercent * 100))%")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("of goal")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.38))
                }
            }
            .onAppear { animateRing = true }
            .onTapGesture { showCalGoal = true }

            VStack(alignment: .leading, spacing: 11) {
                CalStatRow(icon: "target",       color: Color(hex: "FF6B35"), value: "\(viewModel.calorieGoal)",      label: "Goal")
                CalStatRow(icon: "fork.knife",   color: Color(hex: "2ECC71"), value: "\(viewModel.calorieConsumed)",  label: "Eaten")
                CalStatRow(icon: "bolt.fill",    color: Color(hex: "5AC8FA"), value: "\(viewModel.calorieBurned)",    label: "Burned")
                CalStatRow(icon: "minus.circle", color: Color(hex: "F1C40F"), value: "\(viewModel.calorieRemaining)", label: "Left")
            }
            .frame(maxWidth: .infinity)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(
                    colors: [Color(hex: "171720"), Color(hex: "0F0F16")],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.07), lineWidth: 0.5))
        )
    }

    // MARK: - Today's Challenge Card

    private var challengeCard: some View {
        let featured = viewModel.recommendedPrograms.first(where: { $0.isFeatured })
                    ?? viewModel.recommendedPrograms.first
        return ZStack(alignment: .bottomLeading) {
            Group {
                if let f = featured {
                    WorkoutPhotoBackground(url: f.category.imageURL, category: f.category)
                } else {
                    LinearGradient(
                        colors: [Color(hex: "1A0A0A"), Color(hex: "3D0A0A")],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                }
            }
            .frame(maxWidth: .infinity).frame(height: 180).clipped()

            LinearGradient(
                colors: [.black.opacity(0.92), .black.opacity(0.22), .clear],
                startPoint: .bottom, endPoint: .top
            )

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("TODAY'S CHALLENGE")
                        .font(.system(size: 9, weight: .black)).tracking(1.8)
                        .foregroundColor(.white.opacity(0.48))
                    Text(featured?.title ?? "Start Your Journey")
                        .font(.system(size: 21, weight: .black))
                        .foregroundColor(.white).lineLimit(2)
                    if let f = featured {
                        HStack(spacing: 10) {
                            Label("\(f.durationMinutes) min", systemImage: "clock")
                            Label("\(f.caloriesBurn) cal",   systemImage: "flame.fill")
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.62))
                    }
                }
                Spacer()
                if let f = featured {
                    Button { workoutVM.startSession(for: f) } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "play.fill").font(.system(size: 11, weight: .bold))
                            Text("Start").font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Color(hex: "DA291C")).clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(15)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.07), lineWidth: 0.5))
    }

    // MARK: - Health Stats Row

    private var healthStatsRow: some View {
        HStack(spacing: 10) {
            HealthStatCard(
                icon: "figure.walk",
                value: formatSteps(viewModel.dailyStats.steps),
                label: "Steps",
                color: Color(hex: "5AC8FA")
            )
            HealthStatCard(
                icon: "heart.fill",
                value: "\(Int(viewModel.dailyStats.heartRateBPM))",
                label: "BPM",
                color: Color(hex: "DA291C")
            )
            HealthStatCard(
                icon: "moon.stars.fill",
                value: String(format: "%.1fh", viewModel.dailyStats.sleepHours),
                label: "Sleep",
                color: AppTheme.purple
            )
        }
    }

    // MARK: - For You Section

    private var forYouSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 0) {
                    Text("For ").font(.system(size: 20, weight: .black)).foregroundColor(.white)
                    Text("You").font(.system(size: 20, weight: .black)).foregroundColor(Color(hex: "DA291C"))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.22))
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.recommendedPrograms) { p in
                        WorkoutMiniCard(program: p) { workoutVM.startSession(for: p) }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
        }
    }

    private func formatSteps(_ n: Int) -> String {
        n >= 1000 ? String(format: "%.1fk", Double(n) / 1000) : "\(n)"
    }
}
