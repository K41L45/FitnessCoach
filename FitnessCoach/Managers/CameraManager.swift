// CameraManager.swift
import Foundation
import AVFoundation
import Vision
import SwiftUI

final class CameraManager: NSObject, ObservableObject {

    // MARK: - Session
    let captureSession = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.fitnesscoach.camera")
    private var videoOutput = AVCaptureVideoDataOutput()

    // MARK: - Vision
    private var poseRequest: VNDetectHumanBodyPoseRequest?
    private var frameCount: Int = 0

    // MARK: - Published
    @Published var isSessionRunning: Bool  = false
    @Published var permissionGranted: Bool = false
    @Published var errorMessage: String?   = nil
    @Published var detectedLandmarks: [PoseLandmark] = []
    @Published var formAnalysis: FormAnalysis = .placeholder
    @Published var selectedExercise: ExerciseType = .squat
    @Published var repCount: Int  = 0
    @Published var setCount: Int  = 1
    @Published var isAnalyzing: Bool = false
    @Published var isBodyDetected: Bool = false
    @Published var voiceEnabled: Bool = true {
        didSet { voiceFeedback.isEnabled = voiceEnabled }
    }

    // MARK: - Rep Tracking (PDF p.60 state machine)
    private var squatPhase: SquatPhase      = .standing
    private var repPhaseIsDown: Bool        = false
    private var minKneeAngleThisRep: Double = 180

    // MARK: - CoreML Action Classifier (PDF p.51-55)
    private let squatPredictor = SquatFormPredictor()
    @Published var mlPrediction: ActionPrediction = .unknown
    @Published var lastRejectedLabel: SquatLabel? = nil
    // Full ActionPrediction objects per squat cycle — highest confidence wins
    private var repMLPredictions: [ActionPrediction] = []
    // Run prediction every 15 frames (PDF: controlled interval)
    private var predictionFrameCounter = 0
    private let predictionInterval     = 10
    // Voice cooldown: don't repeat the same error >3 reps in a row (PDF p.61,63)
    private var lastSpokenLabel: SquatLabel?   = nil
    private var consecutiveSameError: Int      = 0
    // "No body visible" warning: throttle to once per 8 seconds
    private var lastNoBodyWarnTime: Date = .distantPast

    // MARK: - Voice
    let voiceFeedback = VoiceFeedbackManager()

    // MARK: - Groq AI Tips
    @Published var groqCoachTip: String? = nil
    private let groqService = GroqService()
    private var groqCallInFlight = false

    // MARK: - Init
    override init() {
        super.init()
    }

    // MARK: - Setup
    func setup() async {
        let granted = await requestCameraPermission()
        DispatchQueue.main.async { self.permissionGranted = granted }
        guard granted else { return }
        setupCaptureSession()
        setupVision()
    }

    private func requestCameraPermission() async -> Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .authorized { return true }
        if status == .notDetermined {
            return await AVCaptureDevice.requestAccess(for: .video)
        }
        return false
    }

    private func setupCaptureSession() {
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .hd1280x720
        guard
            let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
            let input  = try? AVCaptureDeviceInput(device: camera),
            captureSession.canAddInput(input)
        else { captureSession.commitConfiguration(); return }

        captureSession.addInput(input)
        videoOutput.setSampleBufferDelegate(self, queue: sessionQueue)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        if captureSession.canAddOutput(videoOutput) { captureSession.addOutput(videoOutput) }

        if let conn = videoOutput.connection(with: .video) {
            conn.videoOrientation = .portrait
            if conn.isVideoMirroringSupported { conn.isVideoMirrored = true }
        }
        captureSession.commitConfiguration()
    }

    private func setupVision() {
        poseRequest = VNDetectHumanBodyPoseRequest()
    }

    // MARK: - Start / Stop
    func startSession() {
        sessionQueue.async {
            if !self.captureSession.isRunning { self.captureSession.startRunning() }
            DispatchQueue.main.async {
                self.isSessionRunning = true
                self.isAnalyzing      = true
            }
        }
    }

    func stopSession() {
        sessionQueue.async {
            if self.captureSession.isRunning { self.captureSession.stopRunning() }
            DispatchQueue.main.async {
                self.isSessionRunning = false
                self.isAnalyzing      = false
            }
        }
        voiceFeedback.stop()
    }

    // MARK: - Reset
    func resetReps() {
        repCount             = 0
        repPhaseIsDown       = false
        minKneeAngleThisRep  = 180
        squatPhase           = .standing
        repMLPredictions.removeAll()
        squatPredictor.reset()
        mlPrediction         = .unknown
        lastRejectedLabel    = nil
        lastSpokenLabel      = nil
        consecutiveSameError = 0
        isBodyDetected       = false
    }

    func nextSet() {
        setCount += 1
        resetReps()
    }

    // MARK: - Zero Feedback (shown when no body detected)
    private func zeroFeedback(for exercise: ExerciseType) -> [FormFeedback] {
        switch exercise {
        case .squat:
            return [
                FormFeedback(bodyPart: "Squat Depth",   accuracy: 0, suggestion: "Step into frame to begin"),
                FormFeedback(bodyPart: "Knee Tracking",  accuracy: 0, suggestion: "Position yourself in view"),
                FormFeedback(bodyPart: "Torso Upright",  accuracy: 0, suggestion: "Stand facing camera"),
                FormFeedback(bodyPart: "Too Shallow",    accuracy: 0, suggestion: "Detecting depth..."),
                FormFeedback(bodyPart: "Torso Lean",     accuracy: 0, suggestion: "Detecting posture..."),
            ]
        default:
            return [FormFeedback(bodyPart: "Form", accuracy: 0, suggestion: "Step into frame to begin")]
        }
    }

    // MARK: - Process Observation
    private func handleObservation(_ observation: VNHumanBodyPoseObservation) {
        // ── 1. Build landmarks for skeleton overlay ──────────────────────────
        var landmarks: [PoseLandmark] = []
        let jointNameMap: [(VNHumanBodyPoseObservation.JointName, String)] = [
            (.nose, "nose"),
            (.leftEye, "leftEye"),           (.rightEye, "rightEye"),
            (.leftEar, "leftEar"),           (.rightEar, "rightEar"),
            (.leftShoulder, "leftShoulder"), (.rightShoulder, "rightShoulder"),
            (.leftElbow, "leftElbow"),       (.rightElbow, "rightElbow"),
            (.leftWrist, "leftWrist"),       (.rightWrist, "rightWrist"),
            (.leftHip, "leftHip"),           (.rightHip, "rightHip"),
            (.leftKnee, "leftKnee"),         (.rightKnee, "rightKnee"),
            (.leftAnkle, "leftAnkle"),       (.rightAnkle, "rightAnkle")
        ]
        for (joint, name) in jointNameMap {
            if let pt = try? observation.recognizedPoint(joint), pt.confidence > 0.1 {
                landmarks.append(PoseLandmark(
                    name: name,
                    normalizedPoint: CGPoint(x: pt.x, y: 1 - pt.y),
                    confidence: Float(pt.confidence)
                ))
            }
        }

        // Body detection — require ≥ 8 joints with confidence ≥ 0.3 to consider a person present
        let bodyDetected = landmarks.filter { $0.confidence >= 0.3 }.count >= 8

        // ── 2. CoreML predictor (squats only) — run BEFORE buildFeedback so ML probs are fresh ──
        squatPredictor.append(observation)
        predictionFrameCounter += 1
        var latestML: ActionPrediction? = nil
        if selectedExercise == .squat,
           predictionFrameCounter >= predictionInterval {
            predictionFrameCounter = 0
            latestML = squatPredictor.predict()
        }

        // ── 3. Angle-based + ML-based form scoring ───────────────────────────
        let feedback = buildFeedback(observation, exercise: selectedExercise, mlPred: latestML)
        let overall  = bodyDetected
            ? feedback.map(\.accuracy).reduce(0, +) / Double(max(1, feedback.count))
            : 0.0
        let analysis = FormAnalysis(
            exerciseType: selectedExercise,
            overallAccuracy: overall,
            repCount: repCount,
            setCount: setCount,
            feedback: bodyDetected ? feedback : zeroFeedback(for: selectedExercise)
        )

        // ── 4. Squat state machine rep counting ──────────────────────────────
        let kneeAngle = avgKneeAngle(observation) ?? 180
        var repCompleted = false
        if selectedExercise == .squat {
            repCompleted = squatPhase.transition(kneeAngle: kneeAngle)
            if squatPhase == .lowering || squatPhase == .bottom {
                minKneeAngleThisRep = min(minKneeAngleThisRep, kneeAngle)
            }
        } else {
            let repPhases = repPhaseSignal(observation, exercise: selectedExercise)
            if !repPhaseIsDown && repPhases.phase1     { repPhaseIsDown = true }
            else if repPhaseIsDown && repPhases.phase2 { repPhaseIsDown = false; repCompleted = true }
        }

        // Capture phase as local VALUE — eliminates race condition with main queue read
        let capturedPhase = squatPhase

        DispatchQueue.main.async {
            self.detectedLandmarks = landmarks
            self.formAnalysis      = analysis
            self.isBodyDetected    = bodyDetected

            if let pred = latestML {
                self.mlPrediction = pred
                // Collect predictions during active squat phases (tied to frame-time phase)
                if self.selectedExercise == .squat,
                   capturedPhase == .lowering || capturedPhase == .bottom || capturedPhase == .rising {
                    self.repMLPredictions.append(pred)
                }
                if pred.label == .none,
                   Date().timeIntervalSince(self.lastNoBodyWarnTime) > 8 {
                    self.lastNoBodyWarnTime = Date()
                    self.voiceFeedback.speakIfFree(SquatLabel.none.voiceMessage)
                }
            }

            if repCompleted {
                self.minKneeAngleThisRep = 180

                // Pick the highest-confidence non-negative prediction this rep cycle.
                // Using max confidence (not majority vote) avoids transition-frame noise
                // that caused torso_lean / too_shallow to be swapped.
                let hasPredictions = !self.repMLPredictions.isEmpty
                let bestPositive   = self.repMLPredictions
                    .filter { !$0.label.isNegativeClass }
                    .max(by: { $0.confidence < $1.confidence })
                self.repMLPredictions.removeAll()

                let mlLabel: SquatLabel?
                let shouldCount: Bool
                if !hasPredictions {
                    // ML window not full yet — count by angle (startup grace period)
                    mlLabel     = nil
                    shouldCount = true
                } else if let best = bestPositive {
                    mlLabel     = best.label
                    shouldCount = (best.label == .squatCorrect)
                } else {
                    // All predictions were other/none — body not readable
                    mlLabel     = .other
                    shouldCount = false
                }

                if shouldCount { self.repCount += 1 }
                let rep = self.repCount

                if let errorLabel = mlLabel, errorLabel != .squatCorrect {
                    // Not counted — speak specific correction
                    self.lastRejectedLabel = errorLabel
                    self.voiceFeedback.speak(errorLabel.voiceMessage)
                    let issues = analysis.feedback.filter { $0.accuracy < 80 }.map(\.suggestion)
                    self.requestGroqTip(exercise: analysis.exerciseType, issues: issues)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
                        if self?.lastRejectedLabel == errorLabel { self?.lastRejectedLabel = nil }
                    }
                } else {
                    // Counted — positive announcement
                    self.lastRejectedLabel = nil
                    let voiceText = self.buildRepAnnouncement(
                        rep: rep,
                        mlLabel: mlLabel,
                        worstAngleItem: analysis.feedback.min(by: { $0.accuracy < $1.accuracy }),
                        overall: overall
                    )
                    self.voiceFeedback.speakIfFree(voiceText)
                    if overall < 80 {
                        let issues = analysis.feedback.filter { $0.accuracy < 80 }.map(\.suggestion)
                        self.requestGroqTip(exercise: analysis.exerciseType, issues: issues)
                    }
                }
            }
        }
    }

    // Build what the voice should say after a rep. (PDF p.57 messages)
    // Priority: ML classification > angle-based worst item > rep count only
    private func buildRepAnnouncement(rep: Int,
                                      mlLabel: SquatLabel?,
                                      worstAngleItem: FormFeedback?,
                                      overall: Double) -> String {
        // ML-based feedback (PDF p.55-57)
        if let label = mlLabel, !label.isNegativeClass {
            let msg = label.voiceMessage
            if msg.isEmpty { return "Rep \(rep)" }

            // Cooldown logic (PDF p.63): don't repeat same error more than 3 times
            if label == lastSpokenLabel {
                consecutiveSameError += 1
                if consecutiveSameError > 3 {
                    // Vary message to avoid annoyance
                    return label == .squatCorrect
                        ? "Rep \(rep). Excellent!"
                        : "Rep \(rep). Keep working on it."
                }
            } else {
                lastSpokenLabel      = label
                consecutiveSameError = 1
            }
            return label == .squatCorrect ? "Rep \(rep). \(msg)" : msg
        }

        // Fall back to angle-based feedback
        lastSpokenLabel      = nil
        consecutiveSameError = 0
        if overall >= 92               { return "Rep \(rep). Perfect form!" }
        if let item = worstAngleItem, item.accuracy < 75 { return item.suggestion }
        return "Rep \(rep)"
    }

    // MARK: - Groq Tip Request
    private func requestGroqTip(exercise: ExerciseType, issues: [String]) {
        guard !groqCallInFlight else { return }
        groqCallInFlight = true
        let name      = exercise.rawValue
        let issueText = issues.isEmpty ? "general form issues" : issues.joined(separator: ", ")
        Task {
            do {
                let prompt = "You are a fitness coach. The user did one rep of \(name) with these issues: \(issueText). Give ONE coaching tip, max 12 words, no extra text."
                let tip = try await groqService.sendMessage(messages: [
                    GroqMessage(role: "user", content: prompt)
                ])
                await MainActor.run {
                    let cleaned = tip.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.groqCoachTip       = cleaned
                    self.groqCallInFlight   = false
                    self.voiceFeedback.speak(cleaned)
                }
            } catch {
                await MainActor.run {
                    let fallback = self.fallbackTip(for: exercise)
                    self.groqCoachTip     = fallback
                    self.groqCallInFlight = false
                    self.voiceFeedback.speak(fallback)
                }
            }
        }
    }

    private func fallbackTip(for exercise: ExerciseType) -> String {
        switch exercise {
        case .squat:       return "Drive knees out over toes"
        case .pushUp:      return "Keep core tight, body straight"
        case .sitUp:       return "Chin up, engage abs fully"
        case .plank:       return "Squeeze glutes, don't drop hips"
        case .jumpingJack: return "Land softly with bent knees"
        case .deadlift:    return "Hinge at hips, keep chest tall"
        case .lunge:       return "Front knee tracks over ankle"
        }
    }

    // MARK: - Angle Helpers

    // Angle in degrees at `vertex`, formed by jointA–vertex–jointC.
    // Returns nil if any point has confidence below threshold.
    private func angleAtJoint(
        _ obs: VNHumanBodyPoseObservation,
        jointA: VNHumanBodyPoseObservation.JointName,
        vertex: VNHumanBodyPoseObservation.JointName,
        jointC: VNHumanBodyPoseObservation.JointName,
        minConfidence: Float = 0.3
    ) -> Double? {
        guard
            let ptA = try? obs.recognizedPoint(jointA),
            let ptB = try? obs.recognizedPoint(vertex),
            let ptC = try? obs.recognizedPoint(jointC),
            ptA.confidence > minConfidence,
            ptB.confidence > minConfidence,
            ptC.confidence > minConfidence
        else { return nil }

        let ba = CGPoint(x: ptA.x - ptB.x, y: ptA.y - ptB.y)
        let bc = CGPoint(x: ptC.x - ptB.x, y: ptC.y - ptB.y)
        let dot    = ba.x * bc.x + ba.y * bc.y
        let lenBA  = sqrt(ba.x * ba.x + ba.y * ba.y)
        let lenBC  = sqrt(bc.x * bc.x + bc.y * bc.y)
        guard lenBA > 0, lenBC > 0 else { return nil }
        return acos(max(-1, min(1, Double(dot / (lenBA * lenBC))))) * 180 / .pi
    }

    private func avgKneeAngle(_ obs: VNHumanBodyPoseObservation) -> Double? {
        let L = angleAtJoint(obs, jointA: .leftHip,  vertex: .leftKnee,  jointC: .leftAnkle)
        let R = angleAtJoint(obs, jointA: .rightHip, vertex: .rightKnee, jointC: .rightAnkle)
        switch (L, R) {
        case let (l?, r?): return (l + r) / 2
        case let (l?, nil): return l
        case let (nil, r?): return r
        default: return nil
        }
    }

    // Safe point accessor; returns nil when confidence is too low
    private func point(_ obs: VNHumanBodyPoseObservation,
                       _ joint: VNHumanBodyPoseObservation.JointName,
                       minConf: Float = 0.25) -> VNRecognizedPoint? {
        guard let p = try? obs.recognizedPoint(joint), p.confidence > minConf else { return nil }
        return p
    }

    // MARK: - Exercise-specific Feedback Builder

    private func buildFeedback(_ obs: VNHumanBodyPoseObservation,
                               exercise: ExerciseType,
                               mlPred: ActionPrediction? = nil) -> [FormFeedback] {
        switch exercise {
        case .squat:       return squatFeedback(obs, mlPred: mlPred)
        case .pushUp:      return pushUpFeedback(obs)
        case .sitUp:       return sitUpFeedback(obs)
        case .lunge:       return lungeFeedback(obs)
        case .deadlift:    return deadliftFeedback(obs)
        case .plank:       return plankFeedback(obs)
        case .jumpingJack: return jumpingJackFeedback(obs)
        }
    }

    // ── SQUAT ──────────────────────────────────────────────────────────────

    private func squatFeedback(_ obs: VNHumanBodyPoseObservation,
                               mlPred: ActionPrediction? = nil) -> [FormFeedback] {

        // 1. Squat Depth — knee angle (hip-knee-ankle)
        //    Use the minimum angle tracked this rep so depth feedback persists at top.
        let depthAngle = min(minKneeAngleThisRep, avgKneeAngle(obs) ?? 180)
        let (depthScore, depthHint) = kneeDepthScore(depthAngle)

        // 2. Knee Tracking — kneeX vs ankleX (catches valgus/varus)
        let (kneeTrackScore, kneeTrackHint) = kneeTrackingScore(obs)

        // 3. Torso Upright — lateral lean (shoulder center X vs hip center X)
        let (torsoScore, torsoHint) = torsoLateralScore(obs)

        // 4 & 5. Too Shallow / Torso Lean — derived from ML model probabilities.
        //        0 until ML window is full (pred.confidence < threshold).
        //        Inverted so high bar = good (not too shallow / not leaning).
        let pred            = mlPred ?? mlPrediction
        let tooShallowProb  = pred.allProbabilities["squat_too_shallow"] ?? 0
        let torsoLeanProb   = pred.allProbabilities["squat_torso_lean"]  ?? 0
        // Show breakdown bars as soon as ML window has any prediction (confidence > 0),
        // not requiring the stricter 0.60 threshold used for rep counting.
        let mlHasData       = pred.confidence > 0

        let tooShallowScore: Double
        let tooShallowHint:  String
        if !mlHasData {
            tooShallowScore = 0
            tooShallowHint  = "Detecting depth..."
        } else {
            tooShallowScore = max(0.0, (1.0 - tooShallowProb * 2.5)) * 100
            tooShallowHint  = tooShallowProb > 0.20
                ? "Lower more — aim for parallel" : "Good squat depth!"
        }

        let torsoLeanScore: Double
        let torsoLeanHint:  String
        if !mlHasData {
            torsoLeanScore = 0
            torsoLeanHint  = "Detecting posture..."
        } else {
            torsoLeanScore = max(0.0, (1.0 - torsoLeanProb * 2.5)) * 100
            torsoLeanHint  = torsoLeanProb > 0.20
                ? "Lift chest — reduce forward lean" : "Torso upright!"
        }

        return [
            FormFeedback(bodyPart: "Squat Depth",   accuracy: depthScore,       suggestion: depthHint),
            FormFeedback(bodyPart: "Knee Tracking",  accuracy: kneeTrackScore,  suggestion: kneeTrackHint),
            FormFeedback(bodyPart: "Torso Upright",  accuracy: torsoScore,      suggestion: torsoHint),
            FormFeedback(bodyPart: "Too Shallow",    accuracy: tooShallowScore, suggestion: tooShallowHint),
            FormFeedback(bodyPart: "Torso Lean",     accuracy: torsoLeanScore,  suggestion: torsoLeanHint),
        ]
    }

    // ── PUSH-UP ────────────────────────────────────────────────────────────

    private func pushUpFeedback(_ obs: VNHumanBodyPoseObservation) -> [FormFeedback] {

        // 1. Elbow Angle — shoulder-elbow-wrist (should reach ~90° at bottom)
        let leftElbow  = angleAtJoint(obs, jointA: .leftShoulder,  vertex: .leftElbow,  jointC: .leftWrist)
        let rightElbow = angleAtJoint(obs, jointA: .rightShoulder, vertex: .rightElbow, jointC: .rightWrist)
        let elbowAngle: Double
        switch (leftElbow, rightElbow) {
        case let (l?, r?): elbowAngle = (l + r) / 2
        case let (l?, nil): elbowAngle = l
        case let (nil, r?): elbowAngle = r
        default: elbowAngle = 90
        }
        let elbowScore: Double
        let elbowHint: String
        if elbowAngle <= 95 {
            elbowScore = 100; elbowHint = "Full range of motion!"
        } else if elbowAngle <= 120 {
            elbowScore = 78; elbowHint = "Go a bit lower for full depth"
        } else if elbowAngle <= 145 {
            elbowScore = 55; elbowHint = "Lower chest closer to the ground"
        } else {
            elbowScore = 30; elbowHint = "Bend elbows much more — lower your body"
        }

        // 2. Body Alignment — shoulder, hip, ankle collinearity
        let (bodyScore, bodyHint) = bodyAlignmentScore(obs)

        // 3. Core Stability — hip sag/pike (hipY deviation from shoulder-ankle line)
        let (coreScore, coreHint) = coreSagScore(obs)

        // 4. Arm Width — wrists should be roughly shoulder-width
        let (armWidthScore, armWidthHint) = armWidthScore(obs)

        return [
            FormFeedback(bodyPart: "Elbow Depth",     accuracy: elbowScore,    suggestion: elbowHint),
            FormFeedback(bodyPart: "Body Alignment",  accuracy: bodyScore,     suggestion: bodyHint),
            FormFeedback(bodyPart: "Core Stability",  accuracy: coreScore,     suggestion: coreHint),
            FormFeedback(bodyPart: "Arm Position",    accuracy: armWidthScore, suggestion: armWidthHint)
        ]
    }

    // ── SIT-UP ─────────────────────────────────────────────────────────────

    private func sitUpFeedback(_ obs: VNHumanBodyPoseObservation) -> [FormFeedback] {

        // 1. Trunk Angle — shoulder-hip line angle from horizontal (at top: should be upright)
        let trunkAngle = angleAtJoint(obs,
                                      jointA: .leftShoulder,
                                      vertex: .leftHip,
                                      jointC: .rightHip) ?? 90
        let trunkScore: Double
        let trunkHint: String
        // At the top of sit-up, trunk should be near vertical (angle from horizontal > 70°)
        let trunkFromHoriz = abs(90 - trunkAngle)
        if trunkFromHoriz <= 20 {
            trunkScore = 100; trunkHint = "Full sit-up range!"
        } else if trunkFromHoriz <= 35 {
            trunkScore = 75; trunkHint = "Come up a bit higher"
        } else {
            trunkScore = 50; trunkHint = "Drive chest toward knees at the top"
        }

        // 2. Neck / Head Position — nose should be above shoulder level (not lagging behind)
        let neckScore: Double
        let neckHint: String
        if let nose = point(obs, .nose), let ls = point(obs, .leftShoulder), let rs = point(obs, .rightShoulder) {
            let shoulderY = (ls.y + rs.y) / 2
            // In Vision coords Y=0 bottom; nose above shoulders means nose.y > shoulderY when sitting up
            let diff = nose.y - shoulderY
            if diff >= -0.05 {
                neckScore = 100; neckHint = "Good head position!"
            } else if diff >= -0.15 {
                neckScore = 72; neckHint = "Chin up — don't let head lag behind"
            } else {
                neckScore = 45; neckHint = "Keep chin up, don't pull on your neck"
            }
        } else {
            neckScore = 80; neckHint = "Keep chin up"
        }

        // 3. Shoulder Symmetry
        let (symScore, symHint) = shoulderSymmetryScore(obs)

        // 4. Core Engagement — check that movement is vertical (X drift = momentum cheating)
        let (coreScore, coreHint) = torsoLateralScore(obs)

        return [
            FormFeedback(bodyPart: "Trunk Rise",        accuracy: trunkScore, suggestion: trunkHint),
            FormFeedback(bodyPart: "Head Position",     accuracy: neckScore,  suggestion: neckHint),
            FormFeedback(bodyPart: "Shoulder Level",    accuracy: symScore,   suggestion: symHint),
            FormFeedback(bodyPart: "Core Engagement",   accuracy: coreScore,  suggestion: coreHint)
        ]
    }

    // ── LUNGE ──────────────────────────────────────────────────────────────

    private func lungeFeedback(_ obs: VNHumanBodyPoseObservation) -> [FormFeedback] {

        // Determine which leg is forward (lower Y in Vision = lower in image = front leg)
        let lKneeY = point(obs, .leftKnee)?.y  ?? 0.5
        let rKneeY = point(obs, .rightKnee)?.y ?? 0.5
        let (frontHip, frontKnee, frontAnkle): (VNHumanBodyPoseObservation.JointName,
                                                VNHumanBodyPoseObservation.JointName,
                                                VNHumanBodyPoseObservation.JointName)
        if lKneeY < rKneeY {
            (frontHip, frontKnee, frontAnkle) = (.leftHip, .leftKnee, .leftAnkle)
        } else {
            (frontHip, frontKnee, frontAnkle) = (.rightHip, .rightKnee, .rightAnkle)
        }

        // 1. Front Knee Depth — hip-knee-ankle angle (~90° at bottom)
        let kneeAngle = angleAtJoint(obs, jointA: frontHip, vertex: frontKnee, jointC: frontAnkle) ?? 180
        let (depthScore, depthHint) = kneeDepthScore(kneeAngle)

        // 2. Knee Over Ankle — front knee X should be roughly over front ankle X
        let kneeX  = point(obs, frontKnee)?.x  ?? 0.5
        let ankleX = point(obs, frontAnkle)?.x ?? 0.5
        let kneeAheadOfAnkle = kneeX - ankleX  // positive = knee too far forward (front-facing camera)
        let kneeOverAnkleScore: Double
        let kneeOverAnkleHint: String
        if abs(kneeAheadOfAnkle) <= 0.06 {
            kneeOverAnkleScore = 100; kneeOverAnkleHint = "Knee aligned over ankle!"
        } else if kneeAheadOfAnkle > 0.06 {
            kneeOverAnkleScore = 60; kneeOverAnkleHint = "Front knee is too far forward — shorten step"
        } else {
            kneeOverAnkleScore = 70; kneeOverAnkleHint = "Step out further to align knee over ankle"
        }

        // 3. Torso Upright
        let (torsoScore, torsoHint) = torsoLateralScore(obs)

        // 4. Hip Level
        let (hipScore, hipHint) = hipSymmetryScore(obs)

        return [
            FormFeedback(bodyPart: "Lunge Depth",      accuracy: depthScore,          suggestion: depthHint),
            FormFeedback(bodyPart: "Knee Over Ankle",  accuracy: kneeOverAnkleScore,  suggestion: kneeOverAnkleHint),
            FormFeedback(bodyPart: "Torso Upright",    accuracy: torsoScore,          suggestion: torsoHint),
            FormFeedback(bodyPart: "Hip Level",        accuracy: hipScore,            suggestion: hipHint)
        ]
    }

    // ── DEADLIFT ───────────────────────────────────────────────────────────

    private func deadliftFeedback(_ obs: VNHumanBodyPoseObservation) -> [FormFeedback] {

        // 1. Hip Hinge — shoulder-hip-knee angle (proper hinge = angle ~110-140° at bottom)
        let hipHingeAngle = angleAtJoint(obs,
                                         jointA: .leftShoulder,
                                         vertex: .leftHip,
                                         jointC: .leftKnee) ?? 180
        let hingeScore: Double
        let hingeHint: String
        if hipHingeAngle >= 100 && hipHingeAngle <= 150 {
            hingeScore = 95; hingeHint = "Good hip hinge!"
        } else if hipHingeAngle > 150 {
            hingeScore = 60; hingeHint = "Hinge more at hips — push hips back further"
        } else {
            hingeScore = 65; hingeHint = "Don't squat the deadlift — hinge at hips"
        }

        // 2. Back Flatness — shoulder level (lateral view is best but front works for symmetry)
        let (backScore, backHint) = shoulderSymmetryScore(obs)

        // 3. Knee Alignment — knees track over toes during the pull
        let (kneeScore, kneeHint) = kneeTrackingScore(obs)

        // 4. Shoulder Over Bar (approximated by shoulder X vs hip X lateral alignment)
        let (shoulderScore, shoulderHint) = torsoLateralScore(obs)

        return [
            FormFeedback(bodyPart: "Hip Hinge",       accuracy: hingeScore,    suggestion: hingeHint),
            FormFeedback(bodyPart: "Back Flatness",   accuracy: backScore,     suggestion: backHint),
            FormFeedback(bodyPart: "Knee Alignment",  accuracy: kneeScore,     suggestion: kneeHint),
            FormFeedback(bodyPart: "Shoulder Level",  accuracy: shoulderScore, suggestion: shoulderHint)
        ]
    }

    // ── PLANK ──────────────────────────────────────────────────────────────

    private func plankFeedback(_ obs: VNHumanBodyPoseObservation) -> [FormFeedback] {

        // 1. Hip Position — hips should form a straight line with shoulders and ankles
        let (bodyScore, bodyHint) = bodyAlignmentScore(obs)

        // 2. Hip Sag/Pike — core sag check
        let (coreScore, coreHint) = coreSagScore(obs)

        // 3. Shoulder Stability — shoulders should be level
        let (shoulderScore, shoulderHint) = shoulderSymmetryScore(obs)

        // 4. Head / Neck — nose should be roughly above shoulder line
        let headScore: Double
        let headHint: String
        if let nose = point(obs, .nose),
           let ls = point(obs, .leftShoulder),
           let rs = point(obs, .rightShoulder) {
            let shoulderCenterX = (ls.x + rs.x) / 2
            let lateralDrift = abs(nose.x - shoulderCenterX)
            if lateralDrift < 0.05 {
                headScore = 100; headHint = "Neutral head position!"
            } else {
                headScore = 65; headHint = "Look straight down — keep neck neutral"
            }
        } else {
            headScore = 80; headHint = "Keep neck in neutral position"
        }

        return [
            FormFeedback(bodyPart: "Body Alignment",    accuracy: bodyScore,     suggestion: bodyHint),
            FormFeedback(bodyPart: "Core / Hip Level",  accuracy: coreScore,     suggestion: coreHint),
            FormFeedback(bodyPart: "Shoulder Stability",accuracy: shoulderScore, suggestion: shoulderHint),
            FormFeedback(bodyPart: "Head / Neck",       accuracy: headScore,     suggestion: headHint)
        ]
    }

    // ── JUMPING JACK ───────────────────────────────────────────────────────

    private func jumpingJackFeedback(_ obs: VNHumanBodyPoseObservation) -> [FormFeedback] {

        // 1. Arm Height — wrists should be above shoulder level at the top
        let lWristY   = point(obs, .leftWrist)?.y    ?? 0
        let rWristY   = point(obs, .rightWrist)?.y   ?? 0
        let lShoulderY = point(obs, .leftShoulder)?.y ?? 0
        let rShoulderY = point(obs, .rightShoulder)?.y ?? 0
        let avgWristAboveShoulder = ((lWristY - lShoulderY) + (rWristY - rShoulderY)) / 2
        // Vision Y: higher = higher in image. Wrists above shoulders → wristY > shoulderY
        let armScore: Double
        let armHint: String
        if avgWristAboveShoulder >= 0.10 {
            armScore = 100; armHint = "Full arm extension!"
        } else if avgWristAboveShoulder >= 0 {
            armScore = 75; armHint = "Raise arms fully overhead"
        } else {
            armScore = 45; armHint = "Extend arms all the way up and out"
        }

        // 2. Leg Spread — ankle width vs hip width ratio
        let lAnkleX = point(obs, .leftAnkle)?.x  ?? 0.3
        let rAnkleX = point(obs, .rightAnkle)?.x ?? 0.7
        let lHipX   = point(obs, .leftHip)?.x    ?? 0.4
        let rHipX   = point(obs, .rightHip)?.x   ?? 0.6
        let ankleWidth = abs(rAnkleX - lAnkleX)
        let hipWidth   = abs(rHipX - lHipX)
        let spreadRatio = hipWidth > 0 ? ankleWidth / hipWidth : 1
        let legScore: Double
        let legHint: String
        if spreadRatio >= 1.6 {
            legScore = 100; legHint = "Great leg spread!"
        } else if spreadRatio >= 1.2 {
            legScore = 78; legHint = "Jump feet out wider"
        } else {
            legScore = 50; legHint = "Spread legs much wider on the jump"
        }

        // 3. Symmetry — left vs right side balance
        let lArmRise = lWristY - lShoulderY
        let rArmRise = rWristY - rShoulderY
        let armAsymmetry = abs(lArmRise - rArmRise)
        let symScore = max(0.0, (1 - armAsymmetry / 0.15)) * 100
        let symHint  = symScore >= 80 ? "Good symmetry!" : "Keep both arms and legs moving equally"

        // 4. Landing Control — approximated by knee bend (ankle vs knee Y proximity)
        let lKneeY = point(obs, .leftKnee)?.y  ?? 0
        let rKneeY = point(obs, .rightKnee)?.y ?? 0
        let kneeAnkleGapL = abs(lKneeY - (point(obs, .leftAnkle)?.y  ?? lKneeY))
        let kneeAnkleGapR = abs(rKneeY - (point(obs, .rightAnkle)?.y ?? rKneeY))
        let avgGap = (kneeAnkleGapL + kneeAnkleGapR) / 2
        let landScore: Double
        let landHint: String
        if avgGap >= 0.15 {
            landScore = 100; landHint = "Good soft landing!"
        } else if avgGap >= 0.08 {
            landScore = 75; landHint = "Bend knees slightly on landing"
        } else {
            landScore = 55; landHint = "Land with bent knees to absorb impact"
        }

        return [
            FormFeedback(bodyPart: "Arm Height",      accuracy: armScore,   suggestion: armHint),
            FormFeedback(bodyPart: "Leg Spread",      accuracy: legScore,   suggestion: legHint),
            FormFeedback(bodyPart: "Symmetry",        accuracy: symScore,   suggestion: symHint),
            FormFeedback(bodyPart: "Landing Control", accuracy: landScore,  suggestion: landHint)
        ]
    }

    // MARK: - Shared Scoring Primitives

    // Knee depth score from angle (used by squat + lunge)
    private func kneeDepthScore(_ angle: Double) -> (score: Double, hint: String) {
        if angle <= 90 {
            return (100, "Excellent depth!")
        } else if angle <= 105 {
            return (88, "Good depth — parallel or just above")
        } else if angle <= 120 {
            return (68, "Go a little deeper — aim for parallel")
        } else if angle <= 140 {
            return (45, "Squat much deeper — bend knees more")
        } else {
            return (25, "Barely squatting — push hips back and down")
        }
    }

    // Knee X vs Ankle X alignment (catches valgus/varus) — normalized 0–100
    private func kneeTrackingScore(_ obs: VNHumanBodyPoseObservation) -> (score: Double, hint: String) {
        let lK = point(obs, .leftKnee)?.x
        let rK = point(obs, .rightKnee)?.x
        let lA = point(obs, .leftAnkle)?.x
        let rA = point(obs, .rightAnkle)?.x

        var diffs: [Double] = []
        if let lk = lK, let la = lA { diffs.append(abs(Double(lk - la))) }
        if let rk = rK, let ra = rA { diffs.append(abs(Double(rk - ra))) }
        guard !diffs.isEmpty else { return (80, "Move into full frame for knee tracking") }

        let avg = diffs.reduce(0, +) / Double(diffs.count)
        let score = max(0, (1 - avg / 0.12)) * 100
        let hint: String
        if score >= 85 { hint = "Knees tracking over toes!" }
        else if score >= 65 { hint = "Push knees slightly outward" }
        else { hint = "Knees caving in — drive them out over toes" }
        return (score, hint)
    }

    // Lateral torso lean — shoulder center X vs hip center X
    private func torsoLateralScore(_ obs: VNHumanBodyPoseObservation) -> (score: Double, hint: String) {
        guard
            let ls = point(obs, .leftShoulder),
            let rs = point(obs, .rightShoulder),
            let lh = point(obs, .leftHip),
            let rh = point(obs, .rightHip)
        else { return (80, "Keep torso upright") }

        let shoulderCX = (Double(ls.x) + Double(rs.x)) / 2
        let hipCX      = (Double(lh.x) + Double(rh.x)) / 2
        let diff       = abs(shoulderCX - hipCX)
        let score      = max(0, (1 - diff / 0.09)) * 100
        let hint: String
        if score >= 85 { hint = "Torso upright — great!" }
        else if score >= 65 { hint = "Reduce lateral lean, keep chest up" }
        else { hint = "You're leaning too much to the side — stay upright" }
        return (score, hint)
    }

    // Hip Y symmetry
    private func hipSymmetryScore(_ obs: VNHumanBodyPoseObservation) -> (score: Double, hint: String) {
        guard let lh = point(obs, .leftHip), let rh = point(obs, .rightHip) else {
            return (85, "Keep hips level")
        }
        let diff  = abs(Double(lh.y) - Double(rh.y))
        let score = max(0, (1 - diff / 0.07)) * 100
        let hint  = score >= 85 ? "Hips level — good!" : "Keep hips even — don't shift weight to one side"
        return (score, hint)
    }

    // Shoulder Y symmetry
    private func shoulderSymmetryScore(_ obs: VNHumanBodyPoseObservation) -> (score: Double, hint: String) {
        guard let ls = point(obs, .leftShoulder), let rs = point(obs, .rightShoulder) else {
            return (85, "Keep shoulders level")
        }
        let diff  = abs(Double(ls.y) - Double(rs.y))
        let score = max(0, (1 - diff / 0.06)) * 100
        let hint  = score >= 85 ? "Shoulders level!" : "Keep shoulders even — don't tilt"
        return (score, hint)
    }

    // Body alignment (shoulder-hip-ankle collinearity) — for push-up, plank
    private func bodyAlignmentScore(_ obs: VNHumanBodyPoseObservation) -> (score: Double, hint: String) {
        guard
            let ls = point(obs, .leftShoulder),
            let lh = point(obs, .leftHip),
            let la = point(obs, .leftAnkle)
        else { return (80, "Stay in full frame for body-line check") }

        // Compute perpendicular distance of hip from the shoulder-ankle line
        let ax = Double(ls.x); let ay = Double(ls.y)
        let bx = Double(la.x); let by = Double(la.y)
        let px = Double(lh.x); let py = Double(lh.y)
        let len = sqrt((bx-ax)*(bx-ax) + (by-ay)*(by-ay))
        guard len > 0 else { return (80, "Keep body in a straight line") }
        let dist = abs((by-ay)*px - (bx-ax)*py + bx*ay - by*ax) / len

        let score = max(0, (1 - dist / 0.08)) * 100
        let hint: String
        if score >= 85 { hint = "Perfect body line!" }
        else if score >= 65 { hint = "Keep hips in line with shoulders and ankles" }
        else { hint = "Body not straight — squeeze core to fix alignment" }
        return (score, hint)
    }

    // Hip sag / pike for push-up and plank
    private func coreSagScore(_ obs: VNHumanBodyPoseObservation) -> (score: Double, hint: String) {
        guard
            let ls = point(obs, .leftShoulder),
            let lh = point(obs, .leftHip),
            let la = point(obs, .leftAnkle)
        else { return (80, "Engage core throughout") }

        // Hip Y should be between shoulder Y and ankle Y (interpolated)
        let shoulderY = Double(ls.y)
        let ankleY    = Double(la.y)
        let hipY      = Double(lh.y)
        let expectedHipY = (shoulderY + ankleY) / 2
        let sag = hipY - expectedHipY  // negative = hips dropped, positive = piking

        let score = max(0, (1 - abs(sag) / 0.08)) * 100
        let hint: String
        if score >= 85 {
            hint = "Core engaged — great line!"
        } else if sag < 0 {
            hint = "Hips dropping — squeeze glutes and abs"
        } else {
            hint = "Hips too high — lower them for a flat body line"
        }
        return (score, hint)
    }

    // Arm width (wrist spread vs shoulder spread) — for push-up
    private func armWidthScore(_ obs: VNHumanBodyPoseObservation) -> (score: Double, hint: String) {
        guard
            let lw = point(obs, .leftWrist),  let rw = point(obs, .rightWrist),
            let ls = point(obs, .leftShoulder), let rs = point(obs, .rightShoulder)
        else { return (80, "Position arms shoulder-width apart") }

        let wristW   = abs(Double(rw.x) - Double(lw.x))
        let shoulderW = abs(Double(rs.x) - Double(ls.x))
        guard shoulderW > 0 else { return (80, "Position arms shoulder-width apart") }
        let ratio = wristW / shoulderW

        // Ideal: 0.9–1.4× shoulder width
        let score: Double
        let hint: String
        if ratio >= 0.9 && ratio <= 1.4 {
            score = 100; hint = "Hand position is perfect!"
        } else if ratio < 0.9 {
            score = 65; hint = "Widen hands to at least shoulder-width"
        } else {
            score = 72; hint = "Bring hands in — too wide for standard push-up"
        }
        return (score, hint)
    }

    // MARK: - Exercise-specific Rep Phase Detection
    // Returns (phase1: entered active/bottom position, phase2: returned to start)
    // Vision Y: 0 = image bottom, 1 = image top.
    private func repPhaseSignal(_ obs: VNHumanBodyPoseObservation,
                                exercise: ExerciseType) -> (phase1: Bool, phase2: Bool) {
        func y(_ j: VNHumanBodyPoseObservation.JointName) -> Double {
            (try? obs.recognizedPoint(j))?.y ?? 0
        }
        func avgY(_ j1: VNHumanBodyPoseObservation.JointName,
                  _ j2: VNHumanBodyPoseObservation.JointName) -> Double {
            (y(j1) + y(j2)) / 2
        }
        switch exercise {
        case .squat:
            // Angle-based: invariant to user's distance from camera.
            // Standing ~165-180°, squat bottom ~70-100°
            guard let angle = avgKneeAngle(obs) else { return (false, false) }
            return (angle < 120, angle > 155)

        case .lunge:
            // Use the lower knee angle (the leading leg bends to ~90°)
            let lAngle = angleAtJoint(obs, jointA: .leftHip,  vertex: .leftKnee,  jointC: .leftAnkle)
            let rAngle = angleAtJoint(obs, jointA: .rightHip, vertex: .rightKnee, jointC: .rightAnkle)
            let minAngle = [lAngle, rAngle].compactMap { $0 }.min() ?? 180
            return (minAngle < 115, minAngle > 155)

        case .deadlift:
            let hipY = avgY(.leftHip, .rightHip)
            return (hipY < 0.45, hipY > 0.55)

        case .pushUp:
            let shoulderY = avgY(.leftShoulder, .rightShoulder)
            return (shoulderY < 0.40, shoulderY > 0.52)

        case .sitUp:
            let shoulderY = avgY(.leftShoulder, .rightShoulder)
            return (shoulderY < 0.35, shoulderY > 0.50)

        case .jumpingJack:
            let wristRel = avgY(.leftWrist, .rightWrist) - avgY(.leftShoulder, .rightShoulder)
            return (wristRel > 0.05, wristRel < -0.05)

        case .plank:
            return (false, false)
        }
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate
extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        frameCount += 1
        guard
            let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer),
            let request = poseRequest
        else { return }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
            if let obs = request.results?.first { handleObservation(obs) }
        } catch {}
    }
}

// MARK: - FormAnalysis Placeholder
extension FormAnalysis {
    static var placeholder: FormAnalysis {
        FormAnalysis(
            exerciseType: .squat,
            overallAccuracy: 0,
            repCount: 0,
            setCount: 1,
            feedback: [
                FormFeedback(bodyPart: "Squat Depth",   accuracy: 0, suggestion: "Step into frame to begin"),
                FormFeedback(bodyPart: "Knee Tracking",  accuracy: 0, suggestion: "Position yourself in view"),
                FormFeedback(bodyPart: "Torso Upright",  accuracy: 0, suggestion: "Stand facing camera"),
                FormFeedback(bodyPart: "Too Shallow",    accuracy: 0, suggestion: "Detecting depth..."),
                FormFeedback(bodyPart: "Torso Lean",     accuracy: 0, suggestion: "Detecting posture..."),
            ]
        )
    }
}
