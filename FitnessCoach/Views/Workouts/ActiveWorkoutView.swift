// ActiveWorkoutView.swift
// Full screen workout session dengan STOP button yang bekerja

import SwiftUI

struct ActiveWorkoutView: View {

    @ObservedObject var viewModel: WorkoutViewModel
    @Environment(\.dismiss) var dismiss
    @State private var isPaused = false
    @State private var showStopAlert = false

    var body: some View {
        ZStack {
            Color(hex: "0A0A0A").ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Button {
                        showStopAlert = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 22))
                            Text("Stop")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundColor(Color(hex: "DA291C"))
                    }

                    Spacer()

                    // Timer
                    Text(viewModel.sessionElapsedFormatted)
                        .font(.system(size: 20, weight: .black,
                                      design: .monospaced))
                        .foregroundColor(.white)

                    Spacer()

                    // Pause/Resume
                    Button {
                        isPaused.toggle()
                        if isPaused {
                            viewModel.pauseSession()
                        } else {
                            viewModel.resumeSession()
                        }
                    } label: {
                        Image(systemName: isPaused
                              ? "play.circle.fill"
                              : "pause.circle.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(Color(hex: "141414"))

                if let session = viewModel.activeSession {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {

                            // Program name
                            Text(session.program.title)
                                .font(.system(size: 22, weight: .black))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 20)
                                .padding(.top, 16)

                            // Progress bar
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Progress")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.5))
                                    Spacer()
                                    Text("\(session.completedExercises.count)/\(session.program.exercises.count)")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(Color(hex: "DA291C"))
                                }
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Color.white.opacity(0.08))
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Color(hex: "DA291C"))
                                            .frame(width: geo.size.width * session.progressPercent)
                                    }
                                }
                                .frame(height: 6)
                            }
                            .padding(.horizontal, 20)

                            // Current exercise card
                            if let exercise = session.currentExercise {
                                VStack(spacing: 12) {
                                    // Exercise number badge
                                    HStack {
                                        Text("CURRENT EXERCISE")
                                            .font(.system(size: 10,
                                                          weight: .black))
                                            .foregroundColor(Color(hex: "DA291C"))
                                            .tracking(2)
                                        Spacer()
                                        Text("\(session.currentExerciseIndex + 1) of \(session.program.exercises.count)")
                                            .font(.system(size: 11))
                                            .foregroundColor(.white.opacity(0.4))
                                    }

                                    Text(exercise.name)
                                        .font(.system(size: 28, weight: .black))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity,
                                               alignment: .leading)

                                    // Sets/Reps or Duration
                                    HStack(spacing: 20) {
                                        if exercise.isTimeBased {
                                            ExerciseStatPill(
                                                value: "\(exercise.durationSeconds ?? 0)s",
                                                label: "Duration")
                                        } else {
                                            ExerciseStatPill(
                                                value: "\(exercise.sets ?? 0)",
                                                label: "Sets")
                                            ExerciseStatPill(
                                                value: "\(exercise.reps ?? 0)",
                                                label: "Reps")
                                        }
                                        ExerciseStatPill(
                                            value: "\(exercise.restSeconds)s",
                                            label: "Rest")
                                    }

                                    // Instructions
                                    Text(exercise.instructions)
                                        .font(.system(size: 13))
                                        .foregroundColor(.white.opacity(0.6))
                                        .lineSpacing(4)
                                        .frame(maxWidth: .infinity,
                                               alignment: .leading)

                                    // Muscle groups
                                    ScrollView(.horizontal,
                                               showsIndicators: false) {
                                        HStack(spacing: 6) {
                                            ForEach(exercise.muscleGroups,
                                                    id: \.self) { muscle in
                                                Text(muscle)
                                                    .font(.system(size: 10,
                                                                  weight: .semibold))
                                                    .foregroundColor(Color(hex: "DA291C"))
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 4)
                                                    .background(
                                                        Color(hex: "DA291C")
                                                            .opacity(0.12))
                                                    .clipShape(Capsule())
                                            }
                                        }
                                    }
                                }
                                .padding(20)
                                .background(Color(hex: "1C1C1C"))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color(hex: "DA291C")
                                            .opacity(0.3), lineWidth: 1)
                                )
                                .padding(.horizontal, 16)
                            }

                            // Next exercise preview
                            let nextIdx = (viewModel.activeSession?.currentExerciseIndex ?? 0) + 1
                            if nextIdx < (viewModel.activeSession?.program.exercises.count ?? 0) {
                                let nextEx = viewModel.activeSession!.program.exercises[nextIdx]
                                HStack(spacing: 12) {
                                    Image(systemName: "arrow.right.circle")
                                        .foregroundColor(.white.opacity(0.3))
                                        .font(.system(size: 18))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("UP NEXT")
                                            .font(.system(size: 9,
                                                          weight: .bold))
                                            .foregroundColor(.white.opacity(0.35))
                                            .tracking(1.5)
                                        Text(nextEx.name)
                                            .font(.system(size: 13,
                                                          weight: .semibold))
                                            .foregroundColor(.white.opacity(0.6))
                                    }
                                    Spacer()
                                }
                                .padding(14)
                                .background(Color(hex: "1C1C1C"))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .padding(.horizontal, 16)
                            }

                            Spacer(minLength: 100)
                        }
                    }

                    // Bottom: Next Exercise button
                    VStack(spacing: 0) {
                        Divider().background(Color.white.opacity(0.08))
                        Button {
                            viewModel.nextExercise()
                            if !viewModel.isWorkoutActive {
                                dismiss()
                            }
                        } label: {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18))
                                Text(viewModel.activeSession?.currentExerciseIndex ==
                                     (viewModel.activeSession?.program.exercises.count ?? 1) - 1
                                     ? "Finish Workout 🎉"
                                     : "Next Exercise →")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color(hex: "DA291C"))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                    }
                    .background(Color(hex: "141414"))
                }
            }
        }
        .alert("Stop Workout?", isPresented: $showStopAlert) {
            Button("Stop & Exit", role: .destructive) {
                viewModel.endSession()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your progress will not be saved.")
        }
    }
}

// MARK: - Exercise Stat Pill
struct ExerciseStatPill: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 22, weight: .black))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(.white.opacity(0.4))
                .tracking(1)
        }
        .frame(minWidth: 60)
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(Color(hex: "242424"))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
