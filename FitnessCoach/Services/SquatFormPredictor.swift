// SquatFormPredictor.swift
//
// Wraps the trained MLCoach.mlmodel (STGCN Action Classifier).
//
// Model spec (from coremltools inspection):
//   Input  : "poses"  shape [60, 3, 18]  dataType FLOAT32
//            axis-0 = time (60 frames @ 30 fps)
//            axis-1 = channel  (0=x, 1=y, 2=confidence)
//            axis-2 = joint    (COCO-18 order, see mapping below)
//   Output : "label"              String
//            "labelProbabilities" [String: Double]
//   Labels : none · other · squat_correct · squat_too_shallow · squat_torso_lean
//
// PDF reference: pages 51-55 (pipeline) + pages 58-60 (angle rules + state machine)

import CoreML
import Vision
import Foundation

// MARK: - COCO-18 joint index constants (must match model training order)
private enum COCO18: Int, CaseIterable {
    case nose = 0, neck, rightShoulder, rightElbow, rightWrist,
         leftShoulder, leftElbow, leftWrist,
         rightHip, rightKnee, rightAnkle,
         leftHip, leftKnee, leftAnkle,
         rightEye, leftEye, rightEar, leftEar
    static let count = 18
}

// Mapping from COCO-18 index → Vision joint (nil = virtual / computed)
private let jointMapping: [(COCO18, VNHumanBodyPoseObservation.JointName?)] = [
    (.nose,           .nose),
    (.neck,           nil),              // computed as midpoint of shoulders
    (.rightShoulder,  .rightShoulder),
    (.rightElbow,     .rightElbow),
    (.rightWrist,     .rightWrist),
    (.leftShoulder,   .leftShoulder),
    (.leftElbow,      .leftElbow),
    (.leftWrist,      .leftWrist),
    (.rightHip,       .rightHip),
    (.rightKnee,      .rightKnee),
    (.rightAnkle,     .rightAnkle),
    (.leftHip,        .leftHip),
    (.leftKnee,       .leftKnee),
    (.leftAnkle,      .leftAnkle),
    (.rightEye,       .rightEye),
    (.leftEye,        .leftEye),
    (.rightEar,       .rightEar),
    (.leftEar,        .leftEar),
]

// MARK: - SquatFormPredictor
final class SquatFormPredictor {

    // MARK: Configuration (must match Create ML training parameters — PDF p.36,44)
    let windowSize      = 60   // 30 fps × 2 seconds
    let smoothingWindow = 3    // majority-vote buffer (reduced from 5: faster label response)
    let confidenceFloor = 0.45 // lowered from 0.60: squat_too_shallow overlaps correct in early frames

    // MARK: Model — initialized once (PDF p.52: "Do not initialize for every frame")
    private let classifier: MLCoach = {
        let cfg = MLModelConfiguration()
        cfg.computeUnits = .all   // uses Neural Engine on device
        return try! MLCoach(configuration: cfg)
    }()

    // MARK: State
    private var poseWindow: [VNHumanBodyPoseObservation?] = []
    private var predictionHistory: [SquatLabel] = []

    // MARK: - Public API

    // Append one observation per camera frame. Call from the capture queue.
    func append(_ observation: VNHumanBodyPoseObservation?) {
        poseWindow.append(observation)
        if poseWindow.count > windowSize { poseWindow.removeFirst() }
    }

    // Run prediction. Returns nil when: window not full, model error, or below threshold.
    // Call every N frames (e.g. every 15) — not every frame.
    func predict() -> ActionPrediction? {
        guard poseWindow.count == windowSize else { return nil }

        do {
            // Build [60, 3, 18] MLMultiArray from the pose window
            let poses = try buildPosesArray()
            let result = try classifier.prediction(poses: poses)

            guard let label = SquatLabel(rawValue: result.label) else { return nil }
            let confidence = result.labelProbabilities[result.label] ?? 0

            let pred = ActionPrediction(
                label: label,
                confidence: confidence,
                allProbabilities: result.labelProbabilities
            )
            guard pred.isReliable(threshold: confidenceFloor) else { return nil }
            return smoothed(pred)
        } catch {
            return nil
        }
    }

    func reset() {
        poseWindow.removeAll()
        predictionHistory.removeAll()
    }

    // MARK: - Build [60, 3, 18] Input

    // Constructs the full pose sequence array expected by the STGCN model.
    // Shape: [60, 3, 18]
    //   axis-0: frame index (0–59)
    //   axis-1: channel  0=x  1=y  2=confidence  (Vision coordinate system)
    //   axis-2: COCO-18 joint index
    private func buildPosesArray() throws -> MLMultiArray {
        let shape: [NSNumber] = [60, 3, 18]
        let poses = try MLMultiArray(shape: shape, dataType: .float32)

        // Zero-initialise (handles frames with no detected person)
        let total = 60 * 3 * COCO18.count
        for i in 0..<total { poses[i] = 0 }

        for (frameIdx, obs) in poseWindow.enumerated() {
            guard let obs else { continue }
            fillFrame(into: poses, frameIdx: frameIdx, from: obs)
        }
        return poses
    }

    // Fill one frame's worth of data into the big array.
    private func fillFrame(into arr: MLMultiArray,
                           frameIdx: Int,
                           from obs: VNHumanBodyPoseObservation) {
        // Cache recognised points to avoid repeated try? calls
        var pts: [COCO18: (x: Float, y: Float, conf: Float)] = [:]

        for (cocoJoint, visionJoint) in jointMapping {
            guard let visionJoint else { continue }
            guard let pt = try? obs.recognizedPoint(visionJoint),
                  pt.confidence > 0.1 else { continue }
            // Vision y=0 is bottom; STGCN training data uses image coords y=0 top.
            pts[cocoJoint] = (Float(pt.x), 1.0 - Float(pt.y), Float(pt.confidence))
        }

        // Virtual neck joint = midpoint of left and right shoulders
        if let ls = pts[.leftShoulder], let rs = pts[.rightShoulder] {
            pts[.neck] = (
                (ls.x + rs.x) / 2,
                (ls.y + rs.y) / 2,
                min(ls.conf, rs.conf)
            )
        }

        // Write to flat array: index = frameIdx * (3*18) + channel * 18 + jointIdx
        let frameStride = 3 * COCO18.count   // 54
        let base = frameIdx * frameStride

        for (joint, value) in pts {
            let j = joint.rawValue
            arr[base + 0 * COCO18.count + j] = NSNumber(value: value.x)
            arr[base + 1 * COCO18.count + j] = NSNumber(value: value.y)
            arr[base + 2 * COCO18.count + j] = NSNumber(value: value.conf)
        }
    }

    // MARK: - Smoothing (PDF p.61: majority-vote over recent predictions)
    private func smoothed(_ prediction: ActionPrediction) -> ActionPrediction {
        predictionHistory.append(prediction.label)
        if predictionHistory.count > smoothingWindow { predictionHistory.removeFirst() }

        let counts = Dictionary(grouping: predictionHistory, by: { $0 }).mapValues(\.count)
        let winner = counts.max(by: { $0.value < $1.value })?.key ?? prediction.label

        return ActionPrediction(
            label: winner,
            confidence: prediction.confidence,
            allProbabilities: prediction.allProbabilities
        )
    }
}
