import SwiftUI
import AVFoundation

struct CameraAnalysisView: View {

    @ObservedObject var cameraManager: CameraManager
    var exerciseType: ExerciseType = .squat
    @State private var isSetupComplete = false
    @State private var showPermissionAlert = false
    @State private var displayedGroqTip: String? = nil
    @State private var groqTipOpacity: Double = 0

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                // ── Full-screen camera background ───────────────────────────
                if cameraManager.permissionGranted && isSetupComplete {
                    CameraPreviewLayer(session: cameraManager.captureSession)
                        .ignoresSafeArea()
                    SkeletonOverlayView(
                        landmarks: cameraManager.detectedLandmarks,
                        isBodyDetected: cameraManager.isBodyDetected,
                        formFeedback: cameraManager.formAnalysis.feedback
                    )
                    .ignoresSafeArea()
                } else {
                    CameraPlaceholderView(isSetupComplete: isSetupComplete)
                        .ignoresSafeArea()
                }

                // ── Decorative overlays (full-screen) ──────────────────────
                CornerBrackets().ignoresSafeArea()
                ScanLineView().ignoresSafeArea()

                // ── UI layer (respects safe areas) ─────────────────────────
                VStack(spacing: 0) {

                    // Top header with gradient fade into camera
                    analysisHeader

                    // Accuracy badges just below header
                    HStack {
                        Spacer()
                        VStack(spacing: 4) {
                            AccuracyBadge(accuracy: cameraManager.formAnalysis.overallAccuracy)
                            if cameraManager.mlPrediction.isReliable(threshold: 0.45) {
                                MLFormBadge(prediction: cameraManager.mlPrediction)
                            }
                        }
                        Spacer()
                    }
                    .padding(.top, 10)
                    .animation(.easeInOut(duration: 0.2), value: cameraManager.mlPrediction.label)

                    Spacer()

                    // Large rep count in center of frame
                    Text("\(cameraManager.repCount)")
                        .font(.system(size: 100, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.85), radius: 10, x: 0, y: 4)
                        .animation(.spring(response: 0.25, dampingFraction: 0.55),
                                   value: cameraManager.repCount)

                    Spacer()

                    // Rejected rep banner above stats card
                    if let rejected = cameraManager.lastRejectedLabel {
                        RejectedRepBanner(label: rejected)
                            .padding(.bottom, 8)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    // Bottom stats card (scrollable)
                    bottomCard
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.75),
                           value: cameraManager.lastRejectedLabel)
            }
            .navigationBarHidden(true)
            .task {
                await cameraManager.setup()
                isSetupComplete = true
                cameraManager.selectedExercise = exerciseType
                if cameraManager.permissionGranted {
                    cameraManager.startSession()
                } else {
                    showPermissionAlert = true
                }
            }
            .onDisappear {
                cameraManager.stopSession()
            }
            .onChange(of: cameraManager.groqCoachTip) { newTip in
                guard let tip = newTip else { return }
                displayedGroqTip = tip
                withAnimation(.easeIn(duration: 0.3)) { groqTipOpacity = 1 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.7) {
                    withAnimation(.easeOut(duration: 0.3)) { groqTipOpacity = 0 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        displayedGroqTip = nil
                    }
                }
            }
            .alert("Camera Permission Required", isPresented: $showPermissionAlert) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("FitnessCoach needs camera access to analyze your exercise form.")
            }
        }
    }

    // MARK: - Header (semi-transparent gradient over camera)

    private var analysisHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("AI Form Analysis")
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(.white)
                HStack(spacing: 6) {
                    Circle()
                        .fill(cameraManager.isAnalyzing
                              ? Color(hex: "2ECC71") : Color.gray)
                        .frame(width: 6, height: 6)
                    Text(cameraManager.isAnalyzing
                         ? "Live Analysis Active" : "Vision Framework Ready")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            Spacer()
            HStack(spacing: 14) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        cameraManager.voiceEnabled.toggle()
                    }
                } label: {
                    Image(systemName: cameraManager.voiceEnabled
                          ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 20))
                        .foregroundColor(cameraManager.voiceEnabled
                                         ? Color(hex: "ADFF2F") : Color.white.opacity(0.35))
                        .animation(.easeInOut(duration: 0.2), value: cameraManager.voiceEnabled)
                }
                Button {
                    if cameraManager.isSessionRunning {
                        cameraManager.stopSession()
                    } else {
                        cameraManager.startSession()
                    }
                } label: {
                    Image(systemName: cameraManager.isSessionRunning
                          ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundColor(Color(hex: "DA291C"))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.75), Color.clear],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        )
    }

    // MARK: - Bottom Stats Card

    private var bottomCard: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                // Drag pill indicator
                Capsule()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: 38, height: 4)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                repCounterRow
                    .padding(.top, 2)
                    .padding(.bottom, 10)

                formBreakdownSection

                tipsSection

                Spacer(minLength: 16)
            }
        }
        .frame(maxHeight: 320)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "0A0A0A").opacity(0.93))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Rep Counter Row
    private var repCounterRow: some View {
        HStack(spacing: 10) {
            RepBox(value: "\(cameraManager.repCount)",
                   label: "REPS", isHighlight: true)
            RepBox(value: "\(cameraManager.setCount)",
                   label: "SETS", isHighlight: false)
            RepBox(
                value: String(format: "%.0f%%",
                               cameraManager.formAnalysis.overallAccuracy),
                label: "ACCURACY",
                isHighlight: false,
                valueColor: accuracyColor(
                    cameraManager.formAnalysis.overallAccuracy)
            )
            Button {
                withAnimation(AppTheme.spring) {
                    cameraManager.nextSet()
                }
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(Color(hex: "DA291C"))
                    Text("NEXT SET")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white.opacity(0.4))
                        .tracking(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color(hex: "1C1C1C"))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.07), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    // MARK: - Form Breakdown
    private var formBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Form Breakdown")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
            VStack(spacing: 10) {
                ForEach(cameraManager.formAnalysis.feedback) { fb in
                    FormFeedbackRow(feedback: fb)
                }
            }
        }
        .padding(16)
        .background(Color(hex: "1C1C1C"))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.07), lineWidth: 0.5)
        )
        .padding(.horizontal, 12)
        .padding(.top, 12)
    }

    // MARK: - Tips Section
    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Coach Tips")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            // AI coaching tip — fades in after a rep with poor form
            if let tip = displayedGroqTip {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .foregroundColor(Color(hex: "ADFF2F"))
                        .font(.system(size: 14))
                    Text(tip)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: "1C1C1C"))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(hex: "ADFF2F").opacity(0.35), lineWidth: 1)
                )
                .opacity(groqTipOpacity)
            }

            let lowScoreFeedback = cameraManager.formAnalysis.feedback
                .filter { $0.accuracy < 85 }

            if lowScoreFeedback.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(Color(hex: "2ECC71"))
                        .font(.system(size: 14))
                    Text("Excellent form! Keep it up!")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: "1C1C1C"))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                ForEach(lowScoreFeedback) { fb in
                    HStack(spacing: 10) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(Color(hex: "F1C40F"))
                            .font(.system(size: 14))
                        Text(fb.suggestion)
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.75))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: "1C1C1C"))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
    }

    private func accuracyColor(_ pct: Double) -> Color {
        switch pct {
        case 85...: return Color(hex: "2ECC71")
        case 70..<85: return Color(hex: "F1C40F")
        default: return Color(hex: "DA291C")
        }
    }
}

// MARK: - Exercise Pill
struct ExercisePill: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(isSelected ? .white : .white.opacity(0.55))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(isSelected
                              ? Color(hex: "DA291C") : Color(hex: "1C1C1C"))
                        .overlay(
                            Capsule().stroke(
                                isSelected
                                    ? Color(hex: "A8200D")
                                    : Color.white.opacity(0.08),
                                lineWidth: 0.5
                            )
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - RepBox
struct RepBox: View {
    let value: String
    let label: String
    let isHighlight: Bool
    var valueColor: Color = .white

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundColor(isHighlight ? .white : valueColor)
            Text(label)
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(
                    isHighlight ? .white.opacity(0.75) : .white.opacity(0.4))
                .tracking(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isHighlight
                      ? Color(hex: "DA291C") : Color(hex: "1C1C1C"))
                .overlay(
                    RoundedRectangle(cornerRadius: 12).stroke(
                        isHighlight
                            ? Color(hex: "A8200D")
                            : Color.white.opacity(0.07),
                        lineWidth: 0.5
                    )
                )
        )
    }
}

// MARK: - FormFeedbackRow
struct FormFeedbackRow: View {
    let feedback: FormFeedback

    var barColor: Color {
        switch feedback.accuracy {
        case 85...: return Color(hex: "2ECC71")
        case 70..<85: return Color(hex: "F1C40F")
        default: return Color(hex: "DA291C")
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(feedback.bodyPart)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 110, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.08))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(barColor)
                        .frame(width: geo.size.width * (feedback.accuracy / 100))
                        .animation(AppTheme.easeOut, value: feedback.accuracy)
                }
            }
            .frame(height: 4)

            Text(String(format: "%.0f%%", feedback.accuracy))
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(barColor)
                .frame(width: 36, alignment: .trailing)
        }
    }
}

// MARK: - Accuracy Badge
struct AccuracyBadge: View {
    let accuracy: Double

    var color: Color {
        accuracy >= 80 ? Color(hex: "2ECC71") : Color(hex: "F1C40F")
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: accuracy >= 80 ? "checkmark" : "exclamationmark")
                .font(.system(size: 9, weight: .black))
            Text(String(format: "FORM ACCURACY: %.0f%%", accuracy))
                .font(.system(size: 10, weight: .black))
                .tracking(0.5)
        }
        .foregroundColor(color)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(.black.opacity(0.65))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(color.opacity(0.4), lineWidth: 0.5))
    }
}

// MARK: - ML Form Badge
// Appears on the camera overlay when MLCoach model is confident about the squat class.
struct MLFormBadge: View {
    let prediction: ActionPrediction

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: prediction.label.sfSymbol)
                .font(.system(size: 9, weight: .black))
            Text(prediction.label.displayName)
                .font(.system(size: 9, weight: .black))
                .tracking(0.4)
            Text(String(format: "%.0f%%", prediction.confidence * 100))
                .font(.system(size: 9, weight: .bold))
                .opacity(0.75)
        }
        .foregroundColor(prediction.label.badgeColor)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(.black.opacity(0.65))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(prediction.label.badgeColor.opacity(0.4), lineWidth: 0.5))
        .transition(.opacity.combined(with: .scale))
    }
}

// MARK: - Rejected Rep Banner
struct RejectedRepBanner: View {
    let label: SquatLabel

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 13, weight: .black))
            VStack(alignment: .leading, spacing: 1) {
                Text("NOT COUNTED")
                    .font(.system(size: 8, weight: .black))
                    .tracking(1.2)
                Text(label.displayName)
                    .font(.system(size: 12, weight: .bold))
            }
        }
        .foregroundColor(label.badgeColor)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.black.opacity(0.78))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(label.badgeColor.opacity(0.55), lineWidth: 1))
    }
}

// MARK: - Corner Brackets
struct CornerBrackets: View {
    let size: CGFloat = 22
    let thickness: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            ZStack {
                cornerShape(geo: geo, corner: .topLeft)
                cornerShape(geo: geo, corner: .topRight)
                cornerShape(geo: geo, corner: .bottomLeft)
                cornerShape(geo: geo, corner: .bottomRight)
            }
        }
    }

    enum Corner { case topLeft, topRight, bottomLeft, bottomRight }

    func cornerShape(geo: GeometryProxy, corner: Corner) -> some View {
        let pad: CGFloat = 14
        let w = geo.size.width
        let h = geo.size.height
        let xPos: CGFloat
        let yPos: CGFloat
        var rotation: Double

        switch corner {
        case .topLeft:     xPos = pad;           yPos = pad;           rotation = 0
        case .topRight:    xPos = w - pad - size; yPos = pad;           rotation = 90
        case .bottomLeft:  xPos = pad;           yPos = h - pad - size; rotation = 270
        case .bottomRight: xPos = w - pad - size; yPos = h - pad - size; rotation = 180
        }

        return Path { p in
            p.move(to: CGPoint(x: size, y: 0))
            p.addLine(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: 0, y: size))
        }
        .stroke(Color(hex: "DA291C"),
                style: StrokeStyle(lineWidth: thickness, lineCap: .round))
        .frame(width: size, height: size)
        .rotationEffect(.degrees(rotation))
        .offset(x: xPos, y: yPos)
    }
}

// MARK: - Scan Line
struct ScanLineView: View {
    @State private var offset: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(LinearGradient(
                    colors: [.clear, Color(hex: "DA291C").opacity(0.7), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .frame(height: 1.5)
                .offset(y: offset)
                .onAppear {
                    withAnimation(.easeInOut(duration: 2.5)
                        .repeatForever(autoreverses: true)) {
                        offset = geo.size.height - 30
                    }
                }
                .padding(.top, 30)
        }
    }
}

// MARK: - Pose Overlay
struct PoseOverlayView: View {
    let landmarks: [PoseLandmark]

    let connections: [(String, String)] = [
        ("nose", "leftShoulder"), ("nose", "rightShoulder"),
        ("leftShoulder", "rightShoulder"),
        ("leftShoulder", "leftElbow"), ("leftElbow", "leftWrist"),
        ("rightShoulder", "rightElbow"), ("rightElbow", "rightWrist"),
        ("leftShoulder", "leftHip"), ("rightShoulder", "rightHip"),
        ("leftHip", "rightHip"),
        ("leftHip", "leftKnee"), ("leftKnee", "leftAnkle"),
        ("rightHip", "rightKnee"), ("rightKnee", "rightAnkle")
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(connections.enumerated()), id: \.offset) { _, pair in
                    if let from = landmark(named: pair.0),
                       let to   = landmark(named: pair.1),
                       from.isVisible && to.isVisible {
                        Path { p in
                            p.move(to: position(from, in: geo.size))
                            p.addLine(to: position(to, in: geo.size))
                        }
                        .stroke(Color(hex: "DA291C").opacity(0.6), lineWidth: 1.5)
                    }
                }
                ForEach(landmarks.filter(\.isVisible)) { point in
                    Circle()
                        .fill(Color(hex: "DA291C"))
                        .frame(width: 8, height: 8)
                        .overlay(Circle()
                            .stroke(Color(hex: "DA291C").opacity(0.3), lineWidth: 3))
                        .position(position(point, in: geo.size))
                }
            }
        }
    }

    
    private func landmark(named name: String) -> PoseLandmark? {
        landmarks.first { $0.name.lowercased().contains(name.lowercased()) }
    }

    private func position(_ landmark: PoseLandmark, in size: CGSize) -> CGPoint {
        CGPoint(
            x: landmark.normalizedPoint.x * size.width,
            y: landmark.normalizedPoint.y * size.height
        )
    }
}

// MARK: - Camera Preview Layer
struct CameraPreviewLayer: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    class PreviewView: UIView {
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }
        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }
    }
}

// MARK: - Camera Placeholder
struct CameraPlaceholderView: View {
    let isSetupComplete: Bool

    var body: some View {
        ZStack {
            Color(hex: "1C1C1C")
            VStack(spacing: 16) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.white.opacity(0.2))
                Text(isSetupComplete
                     ? "Camera access required"
                     : "Setting up camera…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
                Text("Allow camera access to use AI form analysis")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.3))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                if !isSetupComplete {
                    // ✅ Renamed supaya tidak bentrok dengan SwiftUI ProgressView
                    SwiftUI.ProgressView()
                        .tint(Color(hex: "DA291C"))
                }
            }
        }
    }
}
